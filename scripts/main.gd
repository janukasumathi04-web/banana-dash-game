extends Control

var game: GameView
var backend: BackendClient
var screen: Control = null
var overlay: Control = null
var screen_name := ""

var user: Dictionary = {}
var pending: Dictionary = {}

# Firebase email verification
var verification_message: Label = null
var verification_resend_btn: Button = null

# banana question
var q_state := "idle"   # idle | loading | answering
var q_phase := 1
var q_total := 30.0
var q_time_left := 30.0
var q_solution := -1
var q_selected := -1
var q_solved := 0
var q_keys: Array[Button] = []
var q_timer_label: Label = null
var q_bar_fill: ColorRect = null
var q_bar_bg: Control = null
var q_source: Label = null
var q_submit: Button = null
var q_puzzle: PuzzleView = null


func _ready() -> void:
	backend = BackendClient.new()
	add_child(backend)
	game = GameView.new()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.visible = false
	game.caught.connect(_on_caught)
	add_child(game)
	call_deferred("_restore_session")


func _restore_session() -> void:
	if backend.saved_token() == "":
		go("register")
		return
	var response: Dictionary = await backend.me()
	if bool(response.get("ok", false)):
		user = response.get("user", {})
		go("lobby")
	elif int(response.get("status", 0)) == 401:
		backend.clear_session()
		go("login", {"notice": "Your saved session expired. Please log in again."})
	else:
		go("login", {"notice": "The game server is unavailable. Start the backend and try again."})


func go(name: String, arg: Dictionary = {}) -> void:
	_close_overlay()
	if screen != null:
		screen.queue_free()
		screen = null
	screen_name = name
	game.visible = false
	game.running = false
	q_state = "idle"
	match name:
		"register": screen = _build_register(arg)
		"verify_email": screen = _build_verify_email()
		"login": screen = _build_login(arg)
		"lobby": screen = _build_lobby()
		"leaderboard": screen = _build_leaderboard()
		"gameover": screen = _build_gameover(arg)
		"play":
			game.visible = true
			game.start(int(user.get("bestScore", 0)))
			q_solved = 0
	if screen != null:
		add_child(screen)


# ---------------------------------------------------------------- helpers

func _full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _page(bg: Color) -> Control:
	var p := Control.new()
	_full(p)
	var r := ColorRect.new()
	r.color = bg
	_full(r)
	p.add_child(r)
	return p


func _card(width: float, bg: Color = Color.WHITE, pad: int = 36) -> Array:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Ui.box(bg, 14, true))
	pc.custom_minimum_size = Vector2(width, 0)
	var m := MarginContainer.new()
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, pad)
	for s in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, maxi(pad - 8, 16))
	pc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	return [pc, v]


func _field(parent: Control, caption: String, edit: LineEdit) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.add_child(Ui.label(caption, 12, Ui.MUTE))
	v.add_child(edit)
	parent.add_child(v)


func _split_page(tagline: String) -> Dictionary:
	var page := _page(Ui.PAPER)
	var row := HBoxContainer.new()
	_full(row)
	row.add_theme_constant_override("separation", 0)
	page.add_child(row)
	var left := Control.new()
	left.custom_minimum_size = Vector2(510, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	var scenic := TextureRect.new()
	scenic.texture = preload("res://assets/backgrounds/jungle_night.svg")
	scenic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenic.stretch_mode = TextureRect.STRETCH_SCALE
	_full(scenic)
	left.add_child(scenic)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.12, 0.15, 0.58)
	_full(shade)
	left.add_child(shade)
	var accent := ColorRect.new()
	accent.color = Ui.BANANA
	accent.anchor_left = 1.0
	accent.anchor_right = 1.0
	accent.anchor_bottom = 1.0
	accent.offset_left = -5.0
	left.add_child(accent)
	var tv := VBoxContainer.new()
	tv.position = Vector2(54, 48)
	tv.custom_minimum_size = Vector2(420, 0)
	tv.add_theme_constant_override("separation", 10)
	tv.add_child(Ui.label("✦  THE JUNGLE RUN STARTS HERE", 13, Ui.BANANA))
	tv.add_child(Ui.label("BANANA", 34, Ui.BANANA))
	var title := Ui.label("ZOMBIE\\nDASH", 72, Color.WHITE)
	title.add_theme_constant_override("line_spacing", -3)
	tv.add_child(title)
	var tl := Ui.wrap_label(tagline, 18, Color("E6F0E0"))
	tl.custom_minimum_size = Vector2(400, 0)
	tv.add_child(tl)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 9)
	stats.add_child(Ui.tag("JUMP", Color("DDF3C9")))
	stats.add_child(Ui.tag("SOLVE", Color("FFF0B3")))
	stats.add_child(Ui.tag("SURVIVE", Color("FFD7C9")))
	tv.add_child(stats)
	left.add_child(tv)
	var art := BrandArt.new()
	art.anchor_top = 1.0
	art.anchor_bottom = 1.0
	art.anchor_right = 1.0
	art.offset_left = 0.0
	art.offset_right = 0.0
	art.offset_top = -205.0
	left.add_child(art)
	row.add_child(left)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cc)
	var cv := _card(500, Color("FFFEF7"), 40)
	cc.add_child(cv[0])
	return {"page": page, "box": cv[1]}

func _navbar(active: String) -> Control:
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Ui.INK
	bar.add_theme_stylebox_override("panel", sb)
	bar.custom_minimum_size = Vector2(0, 72)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 40)
	m.add_theme_constant_override("margin_right", 40)
	bar.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	m.add_child(h)
	var logo := Ui.label("BANANA ZOMBIE DASH", 22, Ui.BANANA)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(logo)
	var play := Ui.link_button("Play", Ui.BANANA if active == "play" else Color.WHITE, 18)
	play.pressed.connect(func() -> void: go("lobby"))
	h.add_child(play)
	var lb := Ui.link_button("Leaderboard", Ui.BANANA if active == "leaderboard" else Color.WHITE, 18)
	lb.pressed.connect(func() -> void: go("leaderboard"))
	h.add_child(lb)
	var who := Ui.label(String(user.get("username", "")), 16, Ui.INK)
	var pill := PanelContainer.new()
	var ps := Ui.box(Color.WHITE, 17)
	ps.content_margin_top = 4
	ps.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", ps)
	pill.add_child(who)
	h.add_child(pill)
	var out := Ui.link_button("Log out", Color.WHITE, 16)
	out.pressed.connect(_logout)
	h.add_child(out)
	return bar


func _error_label() -> Label:
	var l := Ui.wrap_label("", 15, Ui.DANGER)
	return l


# ---------------------------------------------------------------- register

func _build_register(arg: Dictionary) -> Control:
	var s := _split_page("Jump the zombies. Beat your best. Climb the leaderboard.")
	var box: VBoxContainer = s["box"]
	box.add_child(Ui.tag("NEW PLAYER"))
	box.add_child(Ui.label("Create your account", 30))
	box.add_child(Ui.wrap_label("Verify your email to save your scores and compete with other players.", 15, Ui.MUTE))
	if arg.has("notice"):
		box.add_child(Ui.wrap_label(String(arg["notice"]), 15, Ui.DANGER))
	var u := Ui.input("3–16 letters, numbers or _", false, 16)
	var e := Ui.input("you@example.com")
	var p := Ui.input("At least 8 characters", true, 128)
	var c := Ui.input("Repeat your password", true, 128)
	_field(box, "PLAYER NAME", u)
	_field(box, "EMAIL ADDRESS", e)
	_field(box, "PASSWORD", p)
	_field(box, "CONFIRM PASSWORD", c)
	var err := _error_label()
	box.add_child(err)
	var btn := Ui.button("Create account and send verification link")
	box.add_child(btn)
	var go_login := Ui.link_button("Already have an account? Log in")
	box.add_child(go_login)
	go_login.pressed.connect(func() -> void: go("login"))
	btn.pressed.connect(_submit_registration.bind(u, e, p, c, err, btn))
	u.grab_focus.call_deferred()
	return s["page"]


func _submit_registration(username_edit: LineEdit, email_edit: LineEdit, password_edit: LineEdit, confirm_edit: LineEdit, err: Label, btn: Button) -> void:
	var uname := username_edit.text.strip_edges()
	var mail := email_edit.text.strip_edges().to_lower()
	var message := AccountValidation.validate_registration(uname, mail, password_edit.text, confirm_edit.text)
	if message != "":
		err.text = message
		return
	btn.disabled = true
	btn.text = "Creating account..."
	var response: Dictionary = await backend.request_registration(uname, mail, password_edit.text)
	btn.disabled = false
	btn.text = "Create account and send verification link"
	if not bool(response.get("ok", false)):
		err.text = String(response.get("message", "Could not start registration."))
		return
	if response.has("token"):
		backend.save_session(String(response.get("token", "")))
		user = response.get("user", {})
		pending = {}
		go("lobby")
		return
	pending = {"email": mail, "password": password_edit.text}
	go("verify_email")


# ---------------------------------------------------------------- Firebase email verification

func _build_verify_email() -> Control:
	var page := _page(Ui.PAPER)
	var cc := CenterContainer.new()
	_full(cc)
	page.add_child(cc)
	var cv := _card(600, Color.WHITE, 44)
	cc.add_child(cv[0])
	var box: VBoxContainer = cv[1]
	box.add_theme_constant_override("separation", 14)
	box.add_child(Ui.tag("EMAIL VERIFICATION"))
	box.add_child(Ui.label("Check your inbox", 30))
	box.add_child(Ui.wrap_label("Firebase has sent a verification link to %s." % pending.get("email", "your email address"), 16, Ui.MUTE))
	box.add_child(Ui.wrap_label("Open that email and click the Verify Email link. Then return to this game and press the button below. You do not need to enter a code.", 15, Ui.MUTE))
	box.add_child(Ui.wrap_label("Also check your Spam or Junk folder if you cannot find the message.", 14, Ui.MUTE))

	verification_message = Ui.wrap_label("", 15, Ui.MUTE)
	box.add_child(verification_message)
	var verify := Ui.button("I've verified my email – continue")
	verify.pressed.connect(_verify_email)
	box.add_child(verify)

	verification_resend_btn = Ui.link_button("Resend verification email")
	verification_resend_btn.pressed.connect(_resend_verification)
	box.add_child(verification_resend_btn)
	var change := Ui.link_button("Use a different email")
	change.pressed.connect(func() -> void:
		pending = {}
		go("register"))
	box.add_child(change)
	return page


func _resend_verification() -> void:
	if not is_instance_valid(verification_resend_btn):
		return
	verification_resend_btn.disabled = true
	verification_message.text = "Requesting another verification email..."
	var response: Dictionary = await backend.resend_verification(
		String(pending.get("email", "")), String(pending.get("password", "")))
	verification_resend_btn.disabled = false
	verification_message.text = String(response.get("message", "Could not resend the verification email."))
	if bool(response.get("verified", false)):
		verification_message.text = "Your email is already verified. Press the confirmation button above."


func _verify_email() -> void:
	verification_message.text = "Checking your Firebase email verification..."
	var response: Dictionary = await backend.verify_email(
		String(pending.get("email", "")), String(pending.get("password", "")))
	if not bool(response.get("ok", false)):
		verification_message.text = String(response.get("message", "Could not check email verification."))
		return
	if not bool(response.get("verified", true)):
		verification_message.text = String(response.get("message", "Please click the verification link in your email first."))
		return
	backend.save_session(String(response.get("token", "")))
	user = response.get("user", {})
	pending = {}
	go("lobby")


func _logout() -> void:
	await backend.logout()
	user = {}
	go("login", {"notice": "You have been logged out."})


# ---------------------------------------------------------------- login

func _build_login(arg: Dictionary) -> Control:
	var s := _split_page("Welcome back. The zombies missed you.")
	var box: VBoxContainer = s["box"]
	box.add_child(Ui.label("Log in", 32))
	if arg.has("notice"):
		box.add_child(Ui.wrap_label(String(arg["notice"]), 15, Ui.OKGREEN))
	else:
		box.add_child(Ui.wrap_label("Use the email and password you registered with and verified through Firebase.", 15, Ui.MUTE))
	var e := Ui.input("you@example.com or username")
	var p := Ui.input("Your password", true)
	_field(box, "Email or username", e)
	_field(box, "Password", p)
	var err := _error_label()
	box.add_child(err)
	var btn := Ui.button("Log in and run")
	box.add_child(btn)
	var reg := Ui.link_button("New player? Create an account")
	reg.pressed.connect(func() -> void: go("register"))
	box.add_child(reg)
	btn.pressed.connect(_submit_login.bind(e, p, err, btn))
	e.grab_focus.call_deferred()
	return s["page"]


func _submit_login(identifier: LineEdit, password: LineEdit, err: Label, btn: Button) -> void:
	if identifier.text.strip_edges() == "" or password.text == "":
		err.text = "Enter your email/username and password."
		return
	btn.disabled = true
	btn.text = "Logging in..."
	var response: Dictionary = await backend.login(identifier.text, password.text)
	btn.disabled = false
	btn.text = "Log in and run"
	if not bool(response.get("ok", false)):
		err.text = String(response.get("message", "Could not log in."))
		return
	backend.save_session(String(response.get("token", "")))
	user = response.get("user", {})
	go("lobby")


# ---------------------------------------------------------------- lobby

func _stat(title: String, value: String, size: int = 30) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(Ui.label(title, 13, Ui.MUTE))
	v.add_child(Ui.label(value, size))
	return v


func _build_lobby() -> Control:
	var page := _page(Ui.PAPER)
	var col := VBoxContainer.new()
	_full(col)
	col.add_theme_constant_override("separation", 0)
	page.add_child(col)
	col.add_child(_navbar("play"))

	var m := MarginContainer.new()
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 64)
	m.add_theme_constant_override("margin_top", 36)
	m.add_theme_constant_override("margin_bottom", 24)
	col.add_child(m)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	m.add_child(body)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 32)
	body.add_child(top)
	var hero := _card(0, Color("12454A"), 40)
	hero[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hv: VBoxContainer = hero[1]
	hv.add_theme_constant_override("separation", 16)
	hv.add_child(Ui.tag("WELCOME BACK, %s" % String(user.get("username", "PLAYER")).to_upper(), Ui.BANANA))
	hv.add_child(Ui.label("READY TO RUN?", 38, Color.WHITE))
	hv.add_child(Ui.wrap_label("Jump the zombies, solve the banana puzzles and build a high score. Every completed run updates your place on the live leaderboard.", 19, Color("E5F1E5")))
	var start := Ui.button("Start running", Ui.INK, Color.WHITE, 260, 60, 22)
	start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	start.pressed.connect(func() -> void: go("play"))
	hv.add_child(start)
	hv.add_child(Ui.label("Jump with Space, Up arrow, click or tap.", 15, Color("C2D8CA")))
	top.add_child(hero[0])

	var stats := _card(320, Color.WHITE, 28)
	var sv: VBoxContainer = stats[1]
	sv.add_theme_constant_override("separation", 18)
	var best := int(user.get("bestScore", 0))
	var ph := int(user.get("farthestPhase", 0))
	sv.add_child(_stat("YOUR BEST SCORE", "%05d" % best))
	sv.add_child(_stat("LEADERBOARD RANK", "#%d" % int(user.get("rank", 0))))
	sv.add_child(_stat("FARTHEST PHASE", "Phase %d" % ph if ph > 0 else "None yet", 22))
	top.add_child(stats[0])

	body.add_child(Ui.label("Three phases, less time every time", 22))
	var phases := HBoxContainer.new()
	phases.add_theme_constant_override("separation", 24)
	body.add_child(phases)
	var info := [
		["PHASE 1", "Warm-up", "Slow zombies. 30 seconds to answer.", Color("BFE8A8")],
		["PHASE 2", "Getting hot", "Faster run. 20 seconds to answer.", Ui.BANANA],
		["PHASE 3", "Full sprint", "Very fast run. Only 10 seconds to answer.", Color("FFB4A8")],
	]
	for it in info:
		var c := _card(0, Color.WHITE, 22)
		c[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cvb: VBoxContainer = c[1]
		cvb.add_theme_constant_override("separation", 6)
		cvb.add_child(Ui.tag(it[0], it[3]))
		cvb.add_child(Ui.label(it[1], 22))
		cvb.add_child(Ui.wrap_label(it[2], 15, Ui.MUTE))
		phases.add_child(c[0])
	return page


# ---------------------------------------------------------------- leaderboard

func _build_leaderboard() -> Control:
	var page := _page(Ui.PAPER)
	var col := VBoxContainer.new()
	_full(col)
	col.add_theme_constant_override("separation", 0)
	page.add_child(col)
	col.add_child(_navbar("leaderboard"))
	var m := MarginContainer.new()
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 64)
	m.add_theme_constant_override("margin_top", 32)
	m.add_theme_constant_override("margin_bottom", 28)
	col.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	m.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	row.add_child(left)
	left.add_child(Ui.label("LEADERBOARD", 32))
	left.add_child(Ui.wrap_label("Player high scores. Keep running to move up the table.", 15, Ui.MUTE))
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", Ui.box(Color.WHITE, 14, true))
	left.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 0)
	scroll.add_child(rows)
	rows.add_child(_lb_row("RANK", "PLAYER", "BEST SCORE", "PHASE", true, false))
	rows.add_child(Ui.label("Loading real player scores...", 16, Ui.MUTE))

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(320, 0)
	right.add_theme_constant_override("separation", 20)
	row.add_child(right)
	var pos := _card(0, Ui.BANANA, 26)
	var pv: VBoxContainer = pos[1]
	pv.add_child(Ui.label("YOUR POSITION", 14))
	var rank_label := Ui.label("#%d" % int(user.get("rank", 0)), 52)
	pv.add_child(rank_label)
	var detail_label := Ui.wrap_label("Updating your place...", 16)
	pv.add_child(detail_label)
	right.add_child(pos[0])
	var again := Ui.button("Run again", Ui.INK, Color.WHITE)
	again.pressed.connect(func() -> void: go("play"))
	right.add_child(again)
	var back := Ui.button("Back to lobby", Color.WHITE)
	back.pressed.connect(func() -> void: go("lobby"))
	right.add_child(back)
	call_deferred("_load_leaderboard", rows, rank_label, detail_label)
	return page


func _load_leaderboard(rows: VBoxContainer, rank_label: Label, detail_label: Label) -> void:
	var response: Dictionary = await backend.leaderboard(100)
	if not is_instance_valid(rows) or not is_instance_valid(rank_label) or not is_instance_valid(detail_label):
		return
	if not bool(response.get("ok", false)):
		rows.get_child(rows.get_child_count() - 1).queue_free()
		rows.add_child(Ui.label(String(response.get("message", "Could not load the leaderboard.")), 16, Ui.DANGER))
		detail_label.text = "Leaderboard is unavailable."
		return
	for child in rows.get_children():
		if child != rows.get_child(0):
			child.queue_free()
	var board: Array = response.get("players", [])
	if board.is_empty():
		rows.add_child(Ui.wrap_label("No players yet. Create the first high score and claim the top spot!", 18, Ui.MUTE))
		rank_label.text = "#—"
		detail_label.text = "Your first run will put you on the board."
		return
	var my_rank := 0
	var my_score := int(user.get("bestScore", 0))
	for entry in board:
		var player: Dictionary = entry
		var is_me := String(player.get("username", "")).to_lower() == String(user.get("username", "")).to_lower()
		var player_rank := int(player.get("rank", 0))
		if is_me:
			my_rank = player_rank
			my_score = int(player.get("bestScore", 0))
		var phase_value := int(player.get("farthestPhase", 0))
		var player_name := String(player.get("username", "Player")) + ("  ·  YOU" if is_me else "")
		rows.add_child(_lb_row(str(player_rank), player_name, "%05d" % int(player.get("bestScore", 0)), "Phase %d" % phase_value if phase_value > 0 else "—", false, is_me))
	if my_rank == 0:
		var profile: Dictionary = await backend.me()
		if bool(profile.get("ok", false)):
			user = profile.get("user", user)
			my_rank = int(user.get("rank", 0))
			rank_label.text = "#%d" % my_rank if my_rank > 0 else "#—"
			detail_label.text = "Your best score is %05d. You are outside the current top 100." % int(user.get("bestScore", 0))
		else:
			rank_label.text = "#—"
			detail_label.text = "Your score is not in the top 100 yet."
		return
	rank_label.text = "#%d" % my_rank
	if my_rank > 1:
		var above: Dictionary = board[my_rank - 2] if my_rank - 2 < board.size() else {}
		if not above.is_empty():
			var gap := int(above.get("bestScore", 0)) - my_score
			detail_label.text = "%d points behind %s." % [gap, String(above.get("username", "the next player"))]
		else:
			detail_label.text = "Your best score is %05d." % my_score
	else:
		detail_label.text = "You're at the top! Keep your number-one place."


func _lb_row(a: String, b: String, c: String, d: String, head: bool, me: bool) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Ui.INK if head else (Color("FFEFA8") if me else Color.WHITE)
	sb.border_width_bottom = 2
	sb.border_color = Color("E7E2CE")
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 11
	sb.content_margin_bottom = 11
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	p.add_child(h)
	var fg := Color.WHITE if head else Ui.INK
	var size := 14 if head else 18
	var la := Ui.label(a, size, fg)
	la.custom_minimum_size = Vector2(80, 0)
	var lb := Ui.label(b, size, fg)
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lc := Ui.label(c, size, fg)
	lc.custom_minimum_size = Vector2(150, 0)
	var ld := Ui.label(d, size, fg)
	ld.custom_minimum_size = Vector2(110, 0)
	for l in [la, lb, lc, ld]:
		h.add_child(l)
	return p


# ---------------------------------------------------------------- game over

func _build_gameover(arg: Dictionary) -> Control:
	var page := _page(Ui.INK)
	var cc := CenterContainer.new()
	_full(cc)
	page.add_child(cc)
	var cv := _card(680, Color.WHITE, 48)
	cc.add_child(cv[0])
	var box: VBoxContainer = cv[1]
	box.add_theme_constant_override("separation", 16)
	var title := Ui.label("RUN COMPLETE", 40, Ui.DANGER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var why := "Time ran out on the banana puzzle" if arg["reason"] == "timeout" else "Wrong answer on the banana puzzle"
	var wl := Ui.label(why, 16)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(wl)
	var sc := Ui.label("%05d" % int(arg["score"]), 64)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sc)
	var msg := ""
	if arg["new_best"]:
		msg = "New personal best! The old one was %05d." % int(arg["best_before"])
	else:
		msg = "Your best is %05d." % int(arg["best"])
	var ml := Ui.label(msg, 17, Ui.OKGREEN if arg["new_best"] else Ui.MUTE)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ml)
	if String(arg.get("sync_error", "")) != "":
		var sync_msg := Ui.wrap_label(String(arg["sync_error"]), 14, Ui.DANGER)
		sync_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(sync_msg)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["PHASE REACHED", "Phase %d" % int(arg["phase"])], ["PUZZLES SOLVED", str(int(arg["solved"]))], ["LEADERBOARD", "#%d" % int(arg["rank"]) if int(arg["rank"]) > 0 else "Not synced"]]:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Ui.box(Color.WHITE, 10))
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_child(_stat(it[0], it[1], 24))
		stats.add_child(pc)
	box.add_child(stats)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	var again := Ui.button("Run again")
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.pressed.connect(func() -> void: go("play"))
	btns.add_child(again)
	var lb := Ui.button("View leaderboard", Color.WHITE)
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb.pressed.connect(func() -> void: go("leaderboard"))
	btns.add_child(lb)
	box.add_child(btns)
	var back := Ui.link_button("Back to lobby")
	back.pressed.connect(func() -> void: go("lobby"))
	box.add_child(back)
	again.grab_focus.call_deferred()
	return page


# ---------------------------------------------------------------- banana question

func _on_caught() -> void:
	q_phase = game.phase
	q_total = float(GameView.ANSWER_TIME[q_phase - 1])
	q_time_left = q_total
	q_selected = -1
	q_solution = -1
	q_state = "loading"
	_build_question()
	var api := BananaApi.new()
	add_child(api)
	api.finished.connect(_on_puzzle.bind(api))
	api.fetch()


func _on_puzzle(ok: bool, tex: Texture2D, solution: int, api: BananaApi) -> void:
	api.queue_free()
	if q_state != "loading":
		return
	if ok:
		q_solution = solution
		q_puzzle.show_texture(tex)
		q_source.text = "Puzzle from the Banana API"
	else:
		# Offline / API unreachable: use a banana-counting sum so the game still works.
		var op := "+" if randf() < 0.6 else "-"
		var a := randi_range(1, 9)
		var b := randi_range(1, 9 - a) if op == "+" else randi_range(1, a)
		q_solution = a + b if op == "+" else a - b
		q_puzzle.show_offline(a, b, op)
		q_source.text = "Offline puzzle (Banana API not reachable)"
	q_state = "answering"
	if OS.is_debug_build():
		print("[dbg-solution] ", q_solution)
	_update_question_ui()


func _build_question() -> void:
	_close_overlay()
	overlay = Control.new()
	_full(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.125, 0.18, 0.66)
	_full(dim)
	overlay.add_child(dim)
	var cc := CenterContainer.new()
	_full(cc)
	overlay.add_child(cc)
	var cv := _card(900, Color.WHITE, 36)
	cc.add_child(cv[0])
	var box: VBoxContainer = cv[1]
	box.add_theme_constant_override("separation", 14)

	var head := HBoxContainer.new()
	var hl := VBoxContainer.new()
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.add_child(Ui.label("CAUGHT!", 34, Ui.DANGER))
	hl.add_child(Ui.label("Solve the banana puzzle to keep running.", 18))
	head.add_child(hl)
	head.add_child(Ui.tag("PHASE %d · %d SECONDS" % [q_phase, int(q_total)], GameView.PHASE_COLORS[q_phase - 1]))
	box.add_child(head)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 28)
	box.add_child(mid)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	q_puzzle = PuzzleView.new()
	q_puzzle.custom_minimum_size = Vector2(0, 250)
	left.add_child(q_puzzle)
	left.add_child(Ui.label("What number completes the puzzle? It is a single digit (0 to 9).", 14, Ui.MUTE))
	q_source = Ui.label("Loading puzzle...", 13, Ui.MUTE)
	left.add_child(q_source)
	mid.add_child(left)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(300, 0)
	right.add_theme_constant_override("separation", 10)
	q_timer_label = Ui.label("00:%02d" % int(q_total), 44)
	q_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(q_timer_label)
	q_bar_bg = Control.new()
	q_bar_bg.custom_minimum_size = Vector2(300, 18)
	var bgr := Panel.new()
	bgr.add_theme_stylebox_override("panel", Ui.box(Color("E7E2CE"), 6))
	bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	q_bar_bg.add_child(bgr)
	q_bar_fill = ColorRect.new()
	q_bar_fill.color = Ui.BANANA
	q_bar_fill.position = Vector2(3, 3)
	q_bar_fill.size = Vector2(294, 12)
	q_bar_bg.add_child(q_bar_fill)
	right.add_child(q_bar_bg)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	q_keys.clear()
	for n in 10:
		var k := Ui.button(str(n), Color.WHITE, Ui.INK, 54, 54, 22)
		k.focus_mode = Control.FOCUS_NONE
		k.pressed.connect(_pick.bind(n))
		grid.add_child(k)
		q_keys.append(k)
	right.add_child(grid)
	mid.add_child(right)

	q_submit = Ui.button("Submit answer")
	q_submit.focus_mode = Control.FOCUS_NONE
	q_submit.pressed.connect(_submit_answer)
	box.add_child(q_submit)
	box.add_child(Ui.label("Tip: press a number key, then Enter.", 13, Ui.MUTE))
	add_child(overlay)
	_update_question_ui()


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


func _pick(n: int) -> void:
	if q_state != "answering":
		return
	q_selected = n
	_update_question_ui()


func _update_question_ui() -> void:
	if overlay == null:
		return
	for i in q_keys.size():
		var bg := Ui.BANANA if i == q_selected else Color.WHITE
		q_keys[i].add_theme_stylebox_override("normal", Ui.box(bg, 10, true))
		q_keys[i].add_theme_stylebox_override("hover", Ui.box(bg.lightened(0.18), 10, true))
	q_submit.disabled = q_state != "answering" or q_selected < 0
	q_submit.text = "Submit %d" % q_selected if q_selected >= 0 else "Pick a number"
	var secs := int(ceil(maxf(q_time_left, 0.0)))
	q_timer_label.text = "00:%02d" % secs
	q_timer_label.add_theme_color_override("font_color", Ui.DANGER if secs <= 5 and q_state == "answering" else Ui.INK)
	q_bar_fill.size.x = 294.0 * clampf(q_time_left / q_total, 0.0, 1.0)
	q_bar_fill.color = Ui.DANGER if secs <= 5 and q_state == "answering" else Ui.BANANA


func _submit_answer() -> void:
	if q_state != "answering" or q_selected < 0:
		return
	if q_selected == q_solution:
		q_solved += 1
		q_state = "idle"
		_close_overlay()
		game.resume_after_correct()
	else:
		_end_run("wrong")


func _end_run(reason: String) -> void:
	q_state = "idle"
	var res: Dictionary = await backend.submit_score(int(game.score), game.phase, q_solved)
	var best_before := int(user.get("bestScore", 0))
	var best := best_before
	var new_best := false
	var rank := int(user.get("rank", 0))
	var sync_error := ""
	if bool(res.get("ok", false)):
		best_before = int(res.get("bestBefore", best_before))
		best = int(res.get("best", best_before))
		new_best = bool(res.get("newBest", false))
		rank = int(res.get("rank", rank))
		user = res.get("user", user)
	else:
		sync_error = "Your run could not be saved because the game server is unavailable. Please reconnect before your next run."
	go("gameover", {
		"reason": reason, "score": int(game.score), "phase": game.phase, "solved": q_solved,
		"best_before": best_before, "best": best, "new_best": new_best, "rank": rank, "sync_error": sync_error,
	})


func _unhandled_input(event: InputEvent) -> void:
	if q_state != "answering" or overlay == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k >= KEY_0 and k <= KEY_9:
			_pick(k - KEY_0)
		elif k >= KEY_KP_0 and k <= KEY_KP_9:
			_pick(k - KEY_KP_0)
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			_submit_answer()


func _process(delta: float) -> void:
	if q_state == "answering":
		q_time_left -= delta
		if q_time_left <= 0.0:
			q_time_left = 0.0
			_end_run("timeout")
			return
		_update_question_ui()

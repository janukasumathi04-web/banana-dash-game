class_name PuzzleView
extends Control

var tex: Texture2D = null
var loading := true
var a := 0
var b := 0
var op := "+"


func show_texture(t: Texture2D) -> void:
	tex = t
	loading = false
	queue_redraw()


func show_offline(a_: int, b_: int, op_: String) -> void:
	tex = null
	a = a_
	b = b_
	op = op_
	loading = false
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Ui.PAPER)
	draw_rect(Rect2(Vector2.ZERO, size), Ui.INK, false, 3.0)
	if loading:
		draw_string(font, Vector2(0, size.y * 0.5), "Loading puzzle...", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Ui.INK)
		return
	if tex != null:
		var k := minf((size.x - 12.0) / tex.get_width(), (size.y - 12.0) / tex.get_height())
		var sz := Vector2(tex.get_width(), tex.get_height()) * k
		draw_texture_rect(tex, Rect2((size - sz) * 0.5, sz), false)
		return
	# offline puzzle: [bananas] op [bananas] = ?
	_group(Vector2(size.x * 0.18, size.y * 0.5), a)
	draw_string(font, Vector2(size.x * 0.34, size.y * 0.5 + 18), op, HORIZONTAL_ALIGNMENT_CENTER, 60, 56, Ui.INK)
	_group(Vector2(size.x * 0.54, size.y * 0.5), b)
	draw_string(font, Vector2(size.x * 0.70, size.y * 0.5 + 18), "=", HORIZONTAL_ALIGNMENT_CENTER, 60, 56, Ui.INK)
	var q := Rect2(Vector2(size.x * 0.80, size.y * 0.5 - 32), Vector2(64, 64))
	draw_rect(q, Color.WHITE)
	draw_rect(q, Ui.INK, false, 3.0)
	draw_string(font, q.position + Vector2(0, 46), "?", HORIZONTAL_ALIGNMENT_CENTER, 64, 40, Ui.INK)


func _group(center: Vector2, n: int) -> void:
	# up to 9 bananas in a 3 x 3 grid
	for i in n:
		var col := i % 3
		var row := i / 3
		var pos := center + Vector2((col - 1) * 52, (row - 1) * 46 + 14)
		Sprites.banana(self, pos, 0.9)

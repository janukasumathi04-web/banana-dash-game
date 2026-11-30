extends SceneTree

var _caught_events := 0


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var game := GameView.new()
	root.add_child(game)

	game.start(100)
	assert(game.running, "A new game should start in the running state.")
	assert(game.phase_for(0.0) == 1, "Scores below 100 should remain in phase 1.")
	assert(game.phase_for(100.0) == 2, "A score of 100 should enter phase 2.")
	assert(game.phase_for(300.0) == 3, "A score of 300 should enter phase 3.")
	print("PASS  game starts and phase thresholds are correct")

	game.jump()
	assert(is_equal_approx(game.vy, GameView.JUMP_V), "A grounded player should jump.")
	game.py = 10.0
	game.vy = 0.0
	game.jump()
	assert(is_zero_approx(game.vy), "A player already in the air must not jump again.")
	print("PASS  jump input only triggers while grounded")

	game.start(100)
	game.obstacles = [{"x": 250.0, "n": 1}]
	game.caught.connect(_on_caught)
	game._step(0.01)
	assert(_caught_events == 1, "Intersecting a zombie should emit the caught signal exactly once.")
	assert(not game.running, "The runner should stop when a collision occurs.")
	print("PASS  zombie collision stops the game and emits caught")

	var previous_score := game.score
	game.resume_after_correct()
	assert(game.running, "A correct puzzle answer should resume the run.")
	assert(game.score >= previous_score + 50.0, "A correct answer should award 50 points.")
	assert(is_equal_approx(game.invuln, 1.5), "A resumed player should receive temporary invulnerability.")
	assert(game.obstacles.is_empty(), "The obstacle that caught the player should be cleared.")
	print("PASS  correct puzzle recovery resumes play and awards points")

	game.queue_free()
	print("\nRESULT: All Godot gameplay smoke checks passed.")
	quit(0)


func _on_caught() -> void:
	_caught_events += 1

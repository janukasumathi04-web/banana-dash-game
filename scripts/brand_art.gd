class_name BrandArt
extends Control
## Animated character vignette for the authentication screens.

var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var gy := size.y - 30.0
	draw_rect(Rect2(0, gy, size.x, size.y - gy), Color("173A39", 0.92))
	draw_rect(Rect2(0, gy, size.x, 5), Color("E9B82F"))
	for x in [20.0, 82.0, 150.0, 232.0, 320.0, 405.0]:
		draw_rect(Rect2(x, gy + 20, 24, 3), Color("6C8762"))
	var hop := absf(sin(_t * 2.2)) * 38.0
	var runner_x := size.x * 0.30
	var zombie_x := size.x * 0.78
	draw_circle(Vector2(runner_x, gy + 1), 22.0 - hop * 0.13, Color(0.02, 0.05, 0.08, 0.30))
	Sprites.runner(self, Vector2(runner_x, gy - hop), 1.0, _t, hop > 2.0)
	Sprites.zombie(self, Vector2(zombie_x, gy), 0.92, _t, 1)
	Sprites.banana(self, Vector2(size.x * 0.55, gy - 68.0 + sin(_t * 2.0) * 5.0), 0.65)

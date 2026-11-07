class_name BrandArt
extends Control

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var gy := size.y - 54.0
	draw_rect(Rect2(0, gy, size.x, 4), Color("65718A"))
	for x in [30.0, 170.0, 300.0, 400.0]:
		draw_rect(Rect2(x, gy + 20, 28, 4), Color("65718A"))
	draw_rect(Rect2(40, 30, 56, 14), Color("3B465D"))
	draw_rect(Rect2(56, 18, 28, 14), Color("3B465D"))
	draw_rect(Rect2(size.x - 130, 70, 72, 14), Color("3B465D"))
	var hop := absf(sin(_t * 2.0)) * 70.0
	draw_ellipse_shadow(Vector2(130, gy + 2), 26.0 - hop * 0.12)
	Sprites.runner(self, Vector2(130, gy - hop), 1.3, _t, hop > 2.0, Color.WHITE)
	Sprites.zombie(self, Vector2(size.x - 120, gy), 1.3, _t)


func draw_ellipse_shadow(c: Vector2, r: float) -> void:
	draw_rect(Rect2(c - Vector2(r, 3), Vector2(r * 2.0, 6)), Color(0.0, 0.0, 0.0, 0.24))

class_name Sprites
extends RefCounted


static func _rect(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, w: float, h: float, fill: Color) -> void:
	var r := Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s)
	ci.draw_rect(r, fill)
	ci.draw_rect(r, Ui.INK, false, 3.0)


static func runner(ci: CanvasItem, p: Vector2, s: float, t: float, jumping: bool, body: Color = Ui.BANANA) -> void:
	var o := p + Vector2(-20.0, -50.0) * s
	ci.draw_polyline(PackedVector2Array([o + Vector2(18, 0) * s, o + Vector2(20, -6) * s, o + Vector2(29, -9) * s]), Color("245C20"), 4.0 * s)
	var l1 := 14.0
	var l2 := 14.0
	if not jumping:
		l1 -= 6.0 * maxf(0.0, sin(t * 14.0))
		l2 -= 6.0 * maxf(0.0, -sin(t * 14.0))
	_rect(ci, o, s, 9, 36, 7, l1, Ui.INK)
	_rect(ci, o, s, 24, 36, 7, l2, Ui.INK)
	_rect(ci, o, s, 6, 0, 28, 36, body)
	ci.draw_rect(Rect2(o + Vector2(22, 9) * s, Vector2(6, 8) * s), Ui.INK)


static func zombie(ci: CanvasItem, p: Vector2, s: float, t: float) -> void:
	var o := p + Vector2(-20.0, -56.0) * s
	var sway := sin(t * 6.0) * 2.0
	_rect(ci, o, s, 10, 44, 8, 12, Color("3A3F66"))
	_rect(ci, o, s, 22, 44, 8, 12, Color("3A3F66"))
	_rect(ci, o, s, 8, 22, 24, 22, Color("5B6A8C"))
	_rect(ci, o, s, -14, 26 + sway, 24, 7, Ui.ZOMB)
	_rect(ci, o, s, 6, 0, 28, 22, Ui.ZOMB)
	ci.draw_rect(Rect2(o + Vector2(12, 7) * s, Vector2(5, 5) * s), Ui.INK)
	ci.draw_rect(Rect2(o + Vector2(23, 7) * s, Vector2(5, 5) * s), Ui.INK)
	ci.draw_rect(Rect2(o + Vector2(14, 15) * s, Vector2(12, 3) * s), Ui.INK)


static func banana(ci: CanvasItem, c: Vector2, s: float) -> void:
	# a smile-shaped arc: dark outline underneath, yellow on top
	var a0 := deg_to_rad(25.0)
	var a1 := deg_to_rad(155.0)
	ci.draw_arc(c + Vector2(0, -8) * s, 24.0 * s, a0, a1, 16, Ui.INK, 15.0 * s)
	ci.draw_arc(c + Vector2(0, -8) * s, 24.0 * s, a0, a1, 16, Ui.BANANA, 9.0 * s)
	ci.draw_circle(c + Vector2(-22, -2) * s, 3.0 * s, Color("245C20"))

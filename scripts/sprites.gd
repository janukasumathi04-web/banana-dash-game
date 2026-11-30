class_name Sprites
extends RefCounted
## Cartoon character drawing helpers. Positions are relative to each character's feet.

const OUTLINE := Color("17252D")
const GOLD := Color("FFC928")
const LIGHT_GOLD := Color("FFF08A")
const RED := Color("E94F58")

static func _shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, width: float = 3.0) -> void:
	ci.draw_colored_polygon(pts, fill)
	var edge := pts.duplicate()
	if edge.size() > 0 and width > 0.0:
		edge.append(edge[0])
		ci.draw_polyline(edge, OUTLINE, width, true)

static func _stroke(ci: CanvasItem, a: Vector2, b: Vector2, fill: Color, width: float) -> void:
	ci.draw_line(a, b, OUTLINE, width + 3.5, true)
	ci.draw_line(a, b, fill, width, true)

static func runner(ci: CanvasItem, p: Vector2, s: float, t: float, jumping: bool, body: Color = GOLD) -> void:
	var stride := sin(t * 13.0) * (7.0 if not jumping else 2.0)
	# Running legs and oversized sneakers.
	var left_foot := p + Vector2(-15, -7 + stride) * s
	var right_foot := p + Vector2(20, -7 - stride) * s
	_stroke(ci, p + Vector2(-5, -24 + stride) * s, left_foot, Color("29435D"), 8.0 * s)
	_stroke(ci, p + Vector2(8, -24 - stride) * s, right_foot, Color("29435D"), 8.0 * s)
	_shape(ci, PackedVector2Array([left_foot + Vector2(-10,-3)*s,left_foot + Vector2(8,-5)*s,left_foot + Vector2(14,2)*s,left_foot + Vector2(10,7)*s,left_foot + Vector2(-10,7)*s]), Color("F5F1E4"), 3.0*s)
	_shape(ci, PackedVector2Array([right_foot + Vector2(-9,-4)*s,right_foot + Vector2(9,-5)*s,right_foot + Vector2(15,2)*s,right_foot + Vector2(10,7)*s,right_foot + Vector2(-9,7)*s]), RED, 3.0*s)
	# Pumping arms and gloves.
	var swing := sin(t * 13.0) * 7.0
	_stroke(ci, p + Vector2(-13,-47)*s, p + Vector2(-26-swing,-33)*s, body, 7.0*s)
	_stroke(ci, p + Vector2(13,-46)*s, p + Vector2(26+swing,-60)*s, body, 7.0*s)
	ci.draw_circle(p + Vector2(-27-swing,-33)*s, 7.0*s, Color("FFF8E8"))
	ci.draw_circle(p + Vector2(27+swing,-60)*s, 7.0*s, Color("FFF8E8"))
	# Curved banana silhouette.
	_shape(ci, PackedVector2Array([
		p+Vector2(-18,-67)*s,p+Vector2(-12,-83)*s,p+Vector2(1,-89)*s,
		p+Vector2(19,-78)*s,p+Vector2(24,-55)*s,p+Vector2(19,-30)*s,
		p+Vector2(7,-17)*s,p+Vector2(-9,-23)*s,p+Vector2(-20,-42)*s
	]), body, 4.0*s)
	ci.draw_line(p+Vector2(-9,-73)*s,p+Vector2(0,-80)*s,LIGHT_GOLD,4.0*s,true)
	# Explorer strap and red bandana tails.
	_stroke(ci,p+Vector2(-18,-67)*s,p+Vector2(-12,-35)*s,Color("46677A"),3.0*s)
	_shape(ci,PackedVector2Array([p+Vector2(-15,-74)*s,p+Vector2(19,-73)*s,p+Vector2(20,-64)*s,p+Vector2(-14,-64)*s]),RED,2.8*s)
	_shape(ci,PackedVector2Array([p+Vector2(-15,-72)*s,p+Vector2(-33,-79)*s,p+Vector2(-28,-65)*s,p+Vector2(-39,-57)*s,p+Vector2(-14,-62)*s]),Color("F36B69"),2.5*s)
	# Eyes, eyebrows and a cheeky grin.
	ci.draw_circle(p+Vector2(3,-57)*s,8*s,Color.WHITE)
	ci.draw_circle(p+Vector2(16,-56)*s,7*s,Color.WHITE)
	ci.draw_circle(p+Vector2(6,-56)*s,3.5*s,Color("342B27"))
	ci.draw_circle(p+Vector2(18,-55)*s,3.1*s,Color("342B27"))
	ci.draw_line(p+Vector2(-3,-68)*s,p+Vector2(8,-67)*s,OUTLINE,3*s,true)
	ci.draw_line(p+Vector2(10,-67)*s,p+Vector2(22,-65)*s,OUTLINE,3*s,true)
	ci.draw_ellipse(p+Vector2(10,-39)*s,Vector2(8,5)*s,Color("4A1D27"))
	ci.draw_line(p+Vector2(2,-39)*s,p+Vector2(17,-39)*s,Color("FF8290"),2*s,true)
	ci.draw_line(p+Vector2(-2,-86)*s,p+Vector2(2,-95)*s,OUTLINE,5*s,true)
	ci.draw_line(p+Vector2(-2,-87)*s,p+Vector2(2,-95)*s,Color("4F8A42"),2.5*s,true)

static func zombie(ci: CanvasItem, p: Vector2, s: float, t: float, variant: int = 0) -> void:
	var skin: Color = [Color("88C66B"),Color("75B9A4"),Color("A5BD63")][posmod(variant,3)]
	var shirt: Color = [Color("704B67"),Color("385D78"),Color("8A5D38")][posmod(variant,3)]
	var pants: Color = [Color("37435E"),Color("4B485C"),Color("3E594B")][posmod(variant,3)]
	var sway := sin(t*5.5)*3.0
	var step := sin(t*8.0)*4.0
	_stroke(ci,p+Vector2(-7,-24+step)*s,p+Vector2(-13+sway,-5)*s,pants,9*s)
	_stroke(ci,p+Vector2(8,-24-step)*s,p+Vector2(14-sway,-5)*s,pants,9*s)
	_shape(ci,PackedVector2Array([p+Vector2(-25+sway,-8)*s,p+Vector2(-7+sway,-9)*s,p+Vector2(-4+sway,-2)*s,p+Vector2(-9+sway,2)*s,p+Vector2(-29+sway,2)*s]),Color("4A3034"),2.5*s)
	_shape(ci,PackedVector2Array([p+Vector2(5-sway,-9)*s,p+Vector2(23-sway,-8)*s,p+Vector2(28-sway,-2)*s,p+Vector2(22-sway,2)*s,p+Vector2(5-sway,2)*s]),Color("4A3034"),2.5*s)
	# Stiff reaching arms and hands.
	_stroke(ci,p+Vector2(-13,-51)*s,p+Vector2(-32+sway,-41)*s,skin,9*s)
	_stroke(ci,p+Vector2(13,-51)*s,p+Vector2(30-sway,-65)*s,skin,9*s)
	ci.draw_circle(p+Vector2(-33+sway,-40)*s,7*s,skin)
	ci.draw_circle(p+Vector2(-33+sway,-40)*s,7*s,OUTLINE,false,2.5*s,true)
	ci.draw_circle(p+Vector2(31-sway,-66)*s,7*s,skin)
	ci.draw_circle(p+Vector2(31-sway,-66)*s,7*s,OUTLINE,false,2.5*s,true)
	# Torn top and stitched collar.
	_shape(ci,PackedVector2Array([p+Vector2(-15,-55)*s,p+Vector2(-10,-63)*s,p+Vector2(10,-63)*s,p+Vector2(17,-54)*s,p+Vector2(16,-29)*s,p+Vector2(8,-24)*s,p+Vector2(-13,-26)*s,p+Vector2(-18,-34)*s]),shirt,3.5*s)
	ci.draw_line(p+Vector2(-7,-54)*s,p+Vector2(-2,-45)*s,Color("D7B9A1"),2*s,true)
	ci.draw_line(p+Vector2(6,-54)*s,p+Vector2(1,-45)*s,Color("D7B9A1"),2*s,true)
	# Head, ragged hair, glowing eyes and crooked mouth.
	ci.draw_circle(p+Vector2(0,-75)*s,17*s,OUTLINE)
	ci.draw_circle(p+Vector2(0,-76)*s,14.5*s,skin)
	_shape(ci,PackedVector2Array([p+Vector2(-13,-86)*s,p+Vector2(-18,-98)*s,p+Vector2(-8,-92)*s,p+Vector2(-2,-101)*s,p+Vector2(2,-91)*s,p+Vector2(12,-96)*s,p+Vector2(10,-84)*s]),Color("33463F"),2*s)
	ci.draw_circle(p+Vector2(-6,-79)*s,5.5*s,Color("FFF4B5"))
	ci.draw_circle(p+Vector2(7,-79)*s,5.2*s,Color("FFF4B5"))
	ci.draw_circle(p+Vector2(-5,-78)*s,2.6*s,Color("C94C35"))
	ci.draw_circle(p+Vector2(8,-78)*s,2.6*s,Color("C94C35"))
	ci.draw_circle(p+Vector2(1,-66)*s,8*s,Color("38252A"))
	for tooth in 3:
		var tx := -5.0 + float(tooth)*5.0
		ci.draw_colored_polygon(PackedVector2Array([p+Vector2(tx,-69)*s,p+Vector2(tx+3,-69)*s,p+Vector2(tx+1.5,-64)*s]),Color("FFF7DD"))
	ci.draw_line(p+Vector2(-13,-87)*s,p+Vector2(-4,-88)*s,OUTLINE,2.7*s,true)
	ci.draw_line(p+Vector2(3,-88)*s,p+Vector2(13,-85)*s,OUTLINE,2.7*s,true)

static func banana(ci: CanvasItem, c: Vector2, s: float) -> void:
	var center := c + Vector2(0,-8)*s
	ci.draw_arc(center,24*s,deg_to_rad(25),deg_to_rad(155),20,OUTLINE,16*s,true)
	ci.draw_arc(center,24*s,deg_to_rad(25),deg_to_rad(155),20,GOLD,10*s,true)
	ci.draw_arc(center+Vector2(-1,-2)*s,20*s,deg_to_rad(55),deg_to_rad(125),16,LIGHT_GOLD,2*s,true)
	ci.draw_circle(c+Vector2(-22,-2)*s,3*s,Color("4C873C"))

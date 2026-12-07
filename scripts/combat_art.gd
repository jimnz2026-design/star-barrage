extends RefCounted
## Small geometric icons and rockets stay crisp and need no additional textures.
const MODULES = preload("res://assets/power-modules.png")
const MODULE_ORDER := ["laser","missile","clone","health","stealth","twin"]
## (sf90) Repair glows mint like every other recovery (palette.gd); it was red, the colour of danger.
const MODULE_GLOW := {"laser": Color("60d6f0"), "missile": Color("ecb054"), "clone": Color("80e296"), "health": Color("8ee6d8"), "stealth": Color("9c98e8"), "twin": Color("6ee8c4")}

## Armored pickup module in the style of the original twin capsule; glass tint and icon name the power.
## A boss's glowing core turned to grey stone while the boss cannot be hurt (sf68, its super
## attack): a dull grey disc, lighter to the upper left, with a dark rim and a glint.
const STONE := Color(0.5, 0.51, 0.54)
static func stone_core(n, p: Vector2, r: float, amount: float) -> void:
	if amount <= 0.01: return
	n.draw_circle(p, r, Color(0.3, 0.31, 0.34, amount))
	n.draw_circle(p + Vector2(-0.12, -0.12) * r, r * 0.8, Color(STONE, amount))
	n.draw_circle(p + Vector2(-0.3, -0.32) * r, r * 0.3, Color(0.7, 0.71, 0.74, amount))
	n.draw_arc(p, r, 0, TAU, 32, Color(0.2, 0.21, 0.24, amount), maxf(1.5, r * 0.08))

static func pickup(n: Node2D, kind: String, age: float) -> void:
	var index := maxi(0, MODULE_ORDER.find(kind))
	var frame := Vector2(MODULES.get_size().x/6.0, MODULES.get_size().y)
	var glow: Color = MODULE_GLOW.get(kind, Color("6ee8c4"))
	var pulse := 0.5+0.5*sin(age*4.0)
	n.draw_circle(Vector2.ZERO, 46, Color(glow, 0.07+0.05*pulse))
	n.draw_circle(Vector2.ZERO, 33, Color(glow, 0.08+0.06*pulse))
	n.draw_set_transform(Vector2.ZERO, sin(age*2.3)*0.07)
	var size := Vector2(74, 60)
	n.draw_texture_rect_region(MODULES, Rect2(-size*0.5, size), Rect2(Vector2(index*frame.x, 0), frame))
	# A glint sweeps across the glass every couple of seconds.
	var sweep := fposmod(age*0.55, 1.0)
	if sweep < 0.35:
		var x := lerpf(-18.0, 18.0, sweep/0.35)
		n.draw_line(Vector2(x-4, 14), Vector2(x+4, -14), Color(1, 1, 1, 0.45), 3.0)
	n.draw_set_transform(Vector2.ZERO)

const ROCKET := {"body": Color("b6d6d5"), "shine": Color("edfff3"), "nose": Color("63c9c5"), "fin": Color("4d8494"), "band": Color("427383"), "flame": Color("f49d60"), "hot": Color("fff0af")}
## (sf109) `c`: the hull's missile paint (ship_art.gd ARSENAL "missile"); the stock teal without.
static func rocket(n, p: Vector2, velocity: Vector2, age: float, scale: float = 1.0, c: Dictionary = {}) -> void:
	if c.is_empty(): c = ROCKET
	n.draw_set_transform(p, velocity.angle(), Vector2(scale, scale))
	var flame := 14+5*sin(age*35)
	n.draw_colored_polygon(PackedVector2Array([Vector2(-19,-5),Vector2(-19-flame,0),Vector2(-19,5)]),c.flame)
	n.draw_colored_polygon(PackedVector2Array([Vector2(-19,-2),Vector2(-26-flame*0.4,0),Vector2(-19,2)]),c.hot)
	for side in [-1,1]:
		n.draw_colored_polygon(PackedVector2Array([Vector2(-4,side*5),Vector2(-19,side*13),Vector2(-16,side*4)]),c.fin)
	n.draw_colored_polygon(PackedVector2Array([Vector2(24,0),Vector2(11,-6),Vector2(-18,-6),Vector2(-18,6),Vector2(11,6)]),Color("17313f"))
	n.draw_rect(Rect2(-16,-4,27,8),c.body)
	n.draw_rect(Rect2(-13,-4,23,2),c.shine)
	n.draw_colored_polygon(PackedVector2Array([Vector2(24,0),Vector2(10,-5),Vector2(10,5)]),c.nose)
	n.draw_rect(Rect2(-9,-4,3,8),c.band)
	n.draw_rect(Rect2(-19,-3,3,6),(c.fin as Color).darkened(0.2))
	n.draw_set_transform(Vector2.ZERO)

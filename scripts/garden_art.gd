extends RefCounted
## World 13 (The Thorn Garden) creatures and projectiles (sf105): raymarched sprites (scratchpad
## w13/cre13.py) with their moving parts drawn live:
##   Dartfly (small): a jewelled damselfly; four glassy wings buzz; it glints before it darts.
##   Puffbloom (medium): a floating orchid; it closes into a glowing bud, then bursts open and puffs
##                       a ring of pollen.
##   Pitcher (medium): a pitcher plant on the ground; its lid lifts before it lobs three seeds.
## Plus the Thornmantis's petal blades and thorn pods, the pitcher's seeds and the pollen.
const DARTFLY = preload("res://assets/garden-dartfly.png")
const BLOOM = preload("res://assets/garden-puffbloom.png")
const BUD = preload("res://assets/garden-bud.png")
const PITCHER = preload("res://assets/garden-pitcher.png")
const LID = preload("res://assets/garden-lid.png")
const POLLEN := Color(1.0, 0.86, 0.3)
const PETAL := Color(1.0, 0.5, 0.75)
## How long a puffbloom closes before it puffs, a pitcher's lid lifts before it spits, a dartfly
## hovers before it darts (s).
const BLOOM_TELL := 0.55
const LID_TELL := 0.6
const DART_TELL := 0.4

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func dartfly(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(DARTFLY.get_size())
	var tell: float = clampf(n.windup / DART_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Four glassy wings over its thorax, a blur of beats (faster while it hovers to dart).
	var beat := sin(t * (38.0 if tell > 0.0 else 26.0))
	for w in range(4):
		var root := Vector2(-12.0 + (w % 2) * 5.0, -3.0)
		var a := -1.9 + 0.35 * float(w % 2) + beat * 0.45 * (1.0 if w < 2 else -1.0)
		var tip := root + Vector2.from_angle(a) * 20.0
		n.draw_line(root, tip, Color(0.75, 0.95, 1.0, 0.35), 6.0)
		n.draw_line(root, tip, Color(0.9, 1.0, 1.0, 0.55), 2.0)
	n.draw_texture(DARTFLY, -s * 0.5, tint(n))
	if tell > 0.0:
		# A glint on its eyes: it is about to dart.
		n.draw_circle(Vector2(-22, -2), 3.0 + 6.0 * tell, Color(0.7, 0.95, 1.0, 0.6 * tell))

static func puffbloom(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(BLOOM.get_size())
	# Closing (0 open .. 1 a shut bud), then it bursts open again as it puffs.
	var shut: float = clampf(1.0 - n.windup / BLOOM_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var sway := sin(t * 1.5) * 0.08
	n.draw_circle(Vector2(0, -6), 22.0 + 10.0 * shut, Color(POLLEN, 0.08 + 0.3 * shut))
	n.draw_set_transform(Vector2.ZERO, sway, Vector2.ONE)
	if shut < 1.0: n.draw_texture(BLOOM, -s * 0.5, Color(tint(n), 1.0 - shut))
	if shut > 0.0: n.draw_texture(BUD, -s * 0.5, Color(tint(n), shut))
	n.draw_set_transform(Vector2.ZERO)
	if shut > 0.3:
		for i in range(5):
			var a := t * 2.0 + i * TAU / 5.0
			n.draw_circle(Vector2(0, -6) + Vector2.from_angle(a) * (26.0 - 10.0 * shut), 2.5, Color(POLLEN, 0.8 * shut))

static func pitcher(n: Node2D) -> void:
	var s := Vector2(PITCHER.get_size())
	var lift: float = clampf(1.0 - n.windup / LID_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	n.draw_texture(PITCHER, -s * 0.5, tint(n))
	# The lid, hinged at the back of the rim, swings up; a glow in the mouth.
	var hinge := Vector2(12, -s.y * 0.5 + 10.0)
	if lift > 0.0: n.draw_circle(Vector2(0, -s.y * 0.5 + 12.0), 8.0 + 6.0 * lift, Color(0.85, 1.0, 0.4, 0.45 * lift))
	n.draw_set_transform(hinge, -1.3 * lift, Vector2.ONE)
	n.draw_texture(LID, Vector2(-30, -6), tint(n))
	n.draw_set_transform(Vector2.ZERO)

## A petal blade from the Thornmantis: a spinning pink crescent with a white edge.
static func petal(fx, p: Vector2, age: float, spin: float) -> void:
	var a := age * 9.0 * signf(spin)
	var d := Vector2.from_angle(a)
	var side := Vector2(-d.y, d.x)
	fx.glow(p, 30.0, Color(PETAL, 0.45))
	var pts := PackedVector2Array()
	for i in range(9):
		var u := -1.0 + i / 4.0
		pts.append(p + d * u * 22.0 + side * (1.0 - u * u) * 11.0)
	for i in range(7, 0, -1):
		var u2 := -1.0 + i / 4.0
		pts.append(p + d * u2 * 19.0 + side * (1.0 - u2 * u2) * 2.0)
	fx.poly(pts, Color(1.0, 0.5, 0.76))
	var edge := PackedVector2Array()
	for i in range(9):
		var u3 := -1.0 + i / 4.0
		edge.append(p + d * u3 * 22.0 + side * (1.0 - u3 * u3) * 11.0)
	fx.polyline(edge, 2.5, Color(1.0, 0.97, 0.99))

## A pitcher's seed: a dark husk with a pale stripe, tumbling.
static func seed(fx, p: Vector2, age: float) -> void:
	var d := Vector2.from_angle(age * 8.0)
	fx.ellipse(p, 8.0, 5.0, d.angle(), Color(0.32, 0.2, 0.1), Color(0.98, 0.9, 0.7))
	fx.line(p - d * 4.0, p + d * 4.0, 1.5, Color(0.9, 0.8, 0.55))

## A mote of pollen: a soft gold glow round a bright speck.
static func pollen(fx, p: Vector2, age: float) -> void:
	var pulse := 0.85 + 0.15 * sin(age * 9.0)
	fx.glow(p, 16.0 * pulse, Color(POLLEN, 0.45))
	fx.disc(p, 6.0, Color(1.0, 0.82, 0.25))
	fx.disc(p, 2.8, Color(1.0, 1.0, 0.85))

## A thorn pod in flight: a dark green husk bristling with thorns.
static func thornpod(fx, p: Vector2, age: float) -> void:
	for i in range(6):
		var d := Vector2.from_angle(age * 5.0 + i * TAU / 6.0)
		fx.line(p + d * 8.0, p + d * 19.0, 3.0, Color(0.9, 0.8, 0.62))
	fx.disc(p, 13.0, Color(0.24, 0.36, 0.14))
	fx.disc(p + Vector2(-3, -3), 7.0, Color(0.48, 0.66, 0.28))

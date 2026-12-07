extends RefCounted
## World 18 (The Glass Sea) creatures and projectiles (sf130): raymarched sprites (scratchpad
## w18/cre18.py) with their moving parts drawn live:
##   Ember scarab (small): a flying beetle with molten seams; its horn glows (it charges), then it
##                         spits a fast fire dart at the ship.
##   Lamp wisp (medium): a little brass lantern with a flame inside; its flame flares, then it
##                       lobs a fire orb at the ship. Shoot the orb and it flies back (it teaches the
##                       Pyre Djinn's return fire).
##   Kiln beast (medium): a squat clay kiln on four legs on the glass crust; its mouth glows, then it
##                        lobs a glob of molten glass in an arc onto the ship.
const SCARAB = preload("res://assets/pyre-scarab.png")
const LAMPWISP = preload("res://assets/pyre-lamp.png")
const KILN = preload("res://assets/pyre-kiln.png")
## How long a scarab's horn glows, a wisp's flame flares, a kiln's mouth glows before it fires (s).
const HORN_TELL := 0.45
const FLARE_TELL := 0.7
const MOUTH_TELL := 0.6
## A wisp's orb: speed, size, and what it deals once shot back.
const ORB_SPEED := 190.0
const ORB_R := 12.0
const ORB_RETURN := 560.0
const ORB_DAMAGE := 10.0
const FIRE := Color(1.0, 0.55, 0.15)
const GOLDEN := Color(1.0, 0.86, 0.45)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func scarab(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(SCARAB.get_size())
	var glow: float = clampf(1.0 - n.windup / HORN_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Its wings buzzing over its back.
	var beat := sin(t * 40.0)
	for side in [-1.0, 1.0]:
		var root := Vector2(2, -6)
		var tip := root + Vector2(14.0 * side, -12.0 - 6.0 * beat)
		n.draw_colored_polygon(PackedVector2Array([root, tip + Vector2(-4, 0), tip + Vector2(4, 6)]), Color(1.0, 0.8, 0.5, 0.35))
	n.draw_set_transform(Vector2.ZERO, sin(t * 6.0) * 0.06, Vector2.ONE)
	n.draw_texture(SCARAB, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if glow > 0.0:
		var hp := Vector2(-27, -6)
		n.draw_circle(hp, 3.0 + 7.0 * glow, Color(FIRE, 0.45 * glow))
		n.draw_circle(hp, 2.0, Color(1, 0.95, 0.7, 0.9))

static func lamp(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(LAMPWISP.get_size())
	var flare: float = clampf(1.0 - n.windup / FLARE_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var bob := sin(t * 1.5) * 0.08
	n.draw_set_transform(Vector2.ZERO, bob, Vector2.ONE)
	n.draw_texture(LAMPWISP, -s * 0.5, tint(n))
	# The flame inside its panes, flaring as it readies an orb.
	var h := 9.0 + 3.0 * sin(t * 9.0) + 8.0 * flare
	n.draw_circle(Vector2(0, 4), 9.0 + 6.0 * flare, Color(FIRE, 0.35 + 0.3 * flare))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-5, 8), Vector2(sin(t * 7.0) * 2.0, 8.0 - h), Vector2(5, 8)]), Color(1.0, 0.75, 0.3))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-2, 8), Vector2(0, 8.0 - h * 0.6), Vector2(2, 8)]), Color(1.0, 0.97, 0.8))
	n.draw_set_transform(Vector2.ZERO)

static func kiln(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(KILN.get_size())
	var glow: float = clampf(1.0 - n.windup / MOUTH_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var plod := Vector2(0, absf(sin(t * 5.0)) * -1.2)
	n.draw_texture(KILN, -s * 0.5 + Vector2(0, -8) + plod, tint(n))
	# Smoke from its chimney.
	for i in range(3):
		var u := fposmod(t * 0.8 + i / 3.0, 1.0)
		n.draw_circle(Vector2(8 + u * 10.0, -42 - u * 30.0) + plod, 4.0 + u * 6.0, Color(0.25, 0.2, 0.2, 0.45 * (1.0 - u)))
	if glow > 0.0:
		var m := Vector2(-20, -4) + plod
		n.draw_circle(m, 5.0 + 9.0 * glow, Color(FIRE, 0.5 * glow))
		n.draw_circle(m, 3.5, Color(1.0, 0.95, 0.7, 0.9 * glow))

## A scarab's fire dart: a short bright streak.
static func dart(fx, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	fx.glow(p, 12.0, Color(FIRE, 0.4))
	fx.line(p - d * 16.0, p + d * 5.0, 3.0, Color(1.0, 0.85, 0.5, 0.95))

## A wisp's fire orb: red-orange flying at the ship, gold once shot back.
static func orb(fx, p: Vector2, age: float, friendly: bool) -> void:
	var c := GOLDEN if friendly else FIRE
	fx.glow(p, ORB_R * 2.2, Color(c, 0.35))
	fx.disc(p, ORB_R, c)
	fx.disc(p + Vector2.from_angle(age * 6.0) * 4.0, ORB_R * 0.45, Color(1.0, 0.95, 0.75))

## A kiln's glob of molten glass: an orange drop with a bright core.
static func glob(fx, p: Vector2, age: float) -> void:
	fx.glow(p, 18.0, Color(FIRE, 0.3))
	fx.disc(p, 8.0, Color(1.0, 0.5, 0.15))
	fx.disc(p + Vector2(-2, -2), 3.0 + sin(age * 12.0) * 0.6, Color(1.0, 0.95, 0.8))

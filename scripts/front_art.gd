extends RefCounted
## World 11 (The Iron Front) creatures and projectiles: raymarched sprites (scratchpad
## w11/cre11.py) with their moving parts drawn live:
##   Scrap hornet (small): a rusty drone; its two rotors blur as it zig-zags in.
##   Flak pod (medium): an armoured floating sphere; it lobs flak shells that burst into a ring of
##                      shrapnel where the ship was.
##   Strider (medium): a small two-legged walker striding along the ground; it crouches, then
##                     fires a burst up at the ship.
## Plus the Colossus's tracer rounds, the flak shells and their shrapnel.
const HORNET = preload("res://assets/front-hornet.png")
const FLAK = preload("res://assets/front-flak.png")
const STRIDER = preload("res://assets/front-strider.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A hornet's rotors drawn in one batch (fewer draw calls in swarms).
static var fm: RefCounted = null
const HOT := Color(1.0, 0.9, 0.55)
const FIRE := Color(1.0, 0.55, 0.2)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func hornet(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(HORNET.get_size())
	n.draw_set_transform(Vector2.ZERO, sin(t * 7.0) * 0.12, Vector2.ONE * 0.9)
	n.draw_texture(HORNET, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	# Two blurred rotors over the booms.
	if fm == null: fm = FlatMesh.new()
	fm.draw_set_transform(Vector2.ZERO, sin(t * 7.0) * 0.12, Vector2.ONE * 0.9)
	for x in [-10.0, 12.0]:
		var w := 13.0 * absf(sin(t * 60.0 + x))
		fm.draw_line(Vector2(x - w, -14), Vector2(x + w, -14), Color(0.8, 0.8, 0.8, 0.55), 2.0)
		fm.draw_circle(Vector2(x, -14), 12.0, Color(0.8, 0.8, 0.85, 0.12))
	fm.flush(n)

static func flak(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(FLAK.get_size())
	# A thruster glow under it as it hovers.
	n.draw_circle(Vector2(6, 26), 9.0 + sin(t * 20.0), Color(FIRE, 0.25))
	n.draw_set_transform(Vector2(0, sin(t * 1.6) * 3.0), sin(t * 0.9) * 0.06, Vector2.ONE * 0.9)
	n.draw_texture(FLAK, -s * 0.5, tint(n))
	# The muzzle flares just before it fires.
	if n.cooldown < 0.4:
		# (Its cooldown runs below zero while it waits to come into range.)
		var w: float = clampf(1.0 - n.cooldown / 0.4, 0.0, 1.0)
		n.draw_circle(Vector2(-28, -4), 4.0 + 6.0 * w, Color(FIRE, 0.5 * w))
	n.draw_set_transform(Vector2.ZERO)

static func strider(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(STRIDER.get_size())
	var crouch: float = clampf(1.0 - n.windup / 0.6, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var walking := 0.0 if n.windup > 0.0 else 1.0
	var hip := Vector2(0, 6 + 8 * crouch)
	# Two legs, knees bending forward, feet planted in turn.
	if fm == null: fm = FlatMesh.new()
	for leg in [1.0, -1.0]:
		var ph: float = t * 7.0 + (0.0 if leg > 0.0 else PI)
		var foot := Vector2(sin(ph) * 14.0 * walking, 36.0 - maxf(0.0, cos(ph)) * 7.0 * walking)
		var knee := (hip + foot) * 0.5 + Vector2(-9.0 - 4.0 * crouch, 0)
		var col := Color(0.18, 0.17, 0.18) if leg > 0.0 else Color(0.12, 0.11, 0.12)
		fm.draw_polyline(PackedVector2Array([hip, knee, foot]), col, 5.0)
		fm.draw_circle(knee, 3.5, Color(0.45, 0.4, 0.35))
		fm.draw_line(foot + Vector2(-8, 1), foot + Vector2(7, 1), col, 4.0)
	fm.flush(n)
	n.draw_set_transform(Vector2(0, 8 * crouch - 6.0), 0.0, Vector2.ONE * 0.85)
	n.draw_texture(STRIDER, -s * 0.5, tint(n))
	if crouch > 0.0:
		n.draw_circle(Vector2(-30, 6), 3.0 + 5.0 * crouch, Color(FIRE, 0.5 * crouch))
	n.draw_set_transform(Vector2.ZERO)

## A tracer round: a hot streak.
static func tracer(n, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	n.draw_line(p - d * 22.0, p, Color(1.0, 0.7, 0.25, 0.35), 6.0)
	n.draw_line(p - d * 14.0, p, HOT, 2.5)

## A flak shell, blinking faster as its fuse runs down.
static func flak_shell(n, p: Vector2, age: float, fuse: float) -> void:
	var left := maxf(0.0, fuse - age)
	var blink := 0.5 + 0.5 * sin(age * (10.0 + 30.0 / maxf(0.2, left)))
	n.draw_circle(p, 9.0, Color(0.15, 0.14, 0.13))
	n.draw_circle(p, 5.0, Color(1.0, 0.35 + 0.4 * blink, 0.15))
	n.draw_circle(p, 16.0, Color(FIRE, 0.12 + 0.12 * blink))

## A shard of shrapnel.
static func shrapnel(n, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	n.draw_line(p - d * 8.0, p + d * 3.0, Color(0.8, 0.75, 0.65), 3.0)
	n.draw_circle(p, 3.0, Color(FIRE, 0.6))

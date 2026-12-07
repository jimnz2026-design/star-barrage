extends RefCounted
## World 9 (The Abyssal Trench) creatures and projectiles, raymarched sprites animated in code:
##   Viperfish (small): darts along in a wave, tail beating, its photophores pulsing.
##   Nautilus (medium): bobs on its jet, tentacles trailing and curling; it releases bubble mines
##                      that drift up and away.
##   Isopod (medium): an armoured woodlouse that swims with rippling legs; it hunches, then flings
##                    three spines at the ship.
## Plus the Leviathan's glowing orbs and the nautilus bubbles.
const VIPER = preload("res://assets/trench-viper.png")
const NAUTILUS = preload("res://assets/trench-nautilus.png")
const ISOPOD = preload("res://assets/trench-isopod.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A nautilus's tentacles in one batch (each was its own draw call).
static var fm: RefCounted = null
const GLOW := Color(0.35, 1.0, 0.9)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func viper(n: Node2D) -> void:
	var beat := sin(n.age * 14.0)
	n.draw_circle(Vector2(4, 4), 16.0, Color(GLOW, 0.06 + 0.04 * sin(n.age * 5.0)))
	# The body flexes: squash along its length with the tail beat.
	n.draw_set_transform(Vector2.ZERO, beat * 0.05, Vector2(1.0 + 0.03 * beat, 1.0))
	n.draw_texture(VIPER, -Vector2(VIPER.get_size()) * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)

static func nautilus(n: Node2D) -> void:
	var s := Vector2(NAUTILUS.get_size())
	var jet := 0.5 + 0.5 * sin(n.age * 2.4)
	# Tentacles trailing from the hood (left), curling as it jets.
	if fm == null: fm = FlatMesh.new()
	for i in range(7):
		var pts := PackedVector2Array()
		var a0 := PI + (i - 3) * 0.16
		var p := Vector2(-20, 6) + Vector2.from_angle(a0) * 4.0
		for j in range(7):
			pts.append(p)
			var a := a0 + sin(n.age * 3.0 + i + j * 0.6) * 0.25 + j * 0.06 * (i - 3) * (1.0 - jet)
			p += Vector2.from_angle(a) * (4.2 + 1.2 * jet)
		fm.draw_polyline(pts, Color(0.72, 0.52, 0.5, 0.9), 2.0)
	fm.flush(n)
	n.draw_set_transform(Vector2(0, sin(n.age * 2.4) * 2.0), sin(n.age * 1.2) * 0.06, Vector2.ONE * (0.92 + 0.03 * jet))
	n.draw_texture(NAUTILUS, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	# A pale eye under the hood.
	n.draw_circle(Vector2(-14, 2), 3.0, Color(0.1, 0.08, 0.1))
	n.draw_circle(Vector2(-14.6, 1.4), 1.0, Color(0.9, 0.9, 1.0))

static func isopod(n: Node2D) -> void:
	var s := Vector2(ISOPOD.get_size())
	var hunch: float = clampf(1.0 - n.windup / 0.7, 0.0, 1.0) if n.windup > 0.0 else 0.0
	n.draw_set_transform(Vector2(0, -4.0 * hunch), sin(n.age * 1.1) * 0.05 - 0.12 * hunch, Vector2(0.9 - 0.08 * hunch, 0.9 + 0.1 * hunch))
	n.draw_texture(ISOPOD, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if hunch > 0.0:
		n.draw_circle(Vector2(-30, -2), 5.0 + 4.0 * hunch, Color(1.0, 0.5, 0.4, 0.35 * hunch))

## The Leviathan's glowing orbs: a bright core in a soft halo, flickering.
static func bioorb(n, p: Vector2, age: float) -> void:
	var f := 0.85 + 0.15 * sin(age * 18.0)
	n.draw_circle(p, 17.0 * f, Color(GLOW, 0.18))
	n.draw_circle(p, 10.0 * f, Color(GLOW, 0.5))
	n.draw_circle(p, 5.5, Color(0.9, 1.0, 1.0))

## A nautilus bubble mine: a wobbling bubble with a highlight.
static func bubble(n, p: Vector2, age: float) -> void:
	var r := 9.0 + sin(age * 6.0) * 0.8
	n.draw_circle(p, r, Color(0.5, 0.85, 1.0, 0.18))
	n.draw_arc(p, r, 0.0, TAU, 16, Color(0.75, 0.95, 1.0, 0.8), 1.6)
	n.draw_circle(p + Vector2(-3, -3), 2.2, Color(1, 1, 1, 0.85))

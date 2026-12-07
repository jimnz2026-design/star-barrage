extends RefCounted
## World 6 (The Mirror Reach) creatures and projectiles, painted in parts and animated in code:
##   Mite   — small; a chrome drone with a red eye that zips along in a jittering wave.
##   Prism  — medium; a floating glass crystal that slowly turns, flares and fires a fan of
##            light bolts.
##   Relay  — medium; a chrome hub whose four petals open to launch seeking darts.
## Plus light bolts (prisms and the Mirror Swarm's eyes), darts (relays and its mouth).
const DRONE = preload("res://assets/mirror-drone.png")
const PRISM = preload("res://assets/mirror-prism.png")
const RELAY = preload("res://assets/mirror-relay.png")
const PETAL = preload("res://assets/mirror-petal.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A mite's trail and eye drawn in batches (fewer draw calls in swarms).
static var fm: RefCounted = null
const CYAN := Color(0.45, 0.95, 1.0)
const VIOLET := Color(0.62, 0.5, 1.0)
const RED := Color(1.0, 0.3, 0.3)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color(1.3, 1.3, 1.4)

static func mite(n: Node2D) -> void:
	var col := tint(n)
	var s := Vector2(DRONE.get_size())
	# A flickering thrust trail behind it.
	if fm == null: fm = FlatMesh.new()
	for i in range(3):
		fm.draw_circle(Vector2(14 + i * 7, 0), 4.0 - i, Color(VIOLET, 0.3 - i * 0.08))
	fm.flush(n)
	n.draw_set_transform(Vector2.ZERO, sin(n.age * 9.0) * 0.25, Vector2.ONE * 1.05)
	n.draw_texture(DRONE, -s * 0.5, col)
	n.draw_set_transform(Vector2.ZERO)
	fm.draw_circle(Vector2.ZERO, 5.0, Color(RED, 0.3))
	fm.draw_circle(Vector2.ZERO, 2.4, Color(1.0, 0.6, 0.55))
	fm.flush(n)

## The prism turns: its width swells and shrinks as its faces come round, a highlight sweeps
## across it, and it flares before it fires.
static func prism(n: Node2D) -> void:
	var col := tint(n)
	var s := Vector2(PRISM.get_size())
	var turn := 0.75 + 0.25 * cos(n.age * 1.6)
	var charge: float = clampf(n.windup / 0.7, 0.0, 1.0) if n.windup > 0.0 else 0.0
	n.draw_circle(Vector2.ZERO, 36.0, Color(CYAN, 0.08 + 0.3 * (1.0 - charge) * float(n.windup > 0.0)))
	n.draw_set_transform(Vector2.ZERO, sin(n.age * 0.9) * 0.12, Vector2(1.15 * turn, 1.15))
	n.draw_texture(PRISM, -s * 0.5, col)
	n.draw_set_transform(Vector2.ZERO)
	var sweep := fposmod(n.age * 0.7, 1.0) * 2.0 - 1.0
	n.draw_line(Vector2(sweep * 12.0 - 5, -22), Vector2(sweep * 12.0 + 5, 22), Color(1, 1, 1, 0.35), 2.0)
	if n.windup > 0.0:
		var f := 1.0 - charge
		n.draw_circle(Vector2(-4, 0), 6.0 + 10.0 * f, Color(CYAN, 0.5 * f))
		n.draw_circle(Vector2(-4, 0), 3.0 + 3.0 * f, Color(1, 1, 1, 0.9 * f))

## The relay's petals swing open on their hinges to launch its darts.
static func relay(n: Node2D) -> void:
	var col := tint(n)
	var open: float = n.gape
	var ps := Vector2(PETAL.get_size())
	for i in range(4):
		var a: float = i * TAU / 4.0 + n.age * 0.6 + PI / 4.0
		var hinge := Vector2.from_angle(a) * 12.0
		n.draw_set_transform(hinge, a + PI * 0.5 + open * 0.9, Vector2.ONE * 1.15)
		n.draw_texture(PETAL, Vector2(-ps.x * 0.5, -ps.y + 4), col)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 1.15)
	n.draw_texture(RELAY, -Vector2(RELAY.get_size()) * 0.5, col)
	n.draw_set_transform(Vector2.ZERO)
	n.draw_circle(Vector2.ZERO, 6.0, Color(RED if open > 0.3 else VIOLET, 0.5 + 0.4 * open))
	n.draw_circle(Vector2.ZERO, 2.5, Color(1, 0.9, 0.9, 0.9))

static func lightbolt(n, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized() * 11.0
	n.draw_line(p - d * 1.6, p + d * 0.5, Color(CYAN, 0.25), 9.0)
	n.draw_line(p - d, p + d * 0.5, Color(CYAN, 0.9), 4.0)
	n.draw_line(p - d * 0.4, p + d * 0.4, Color(1, 1, 1), 2.0)
	n.draw_circle(p, 8.0 + sin(age * 30.0), Color(VIOLET, 0.18))

static func dart(n: Node2D, p: Vector2, v: Vector2, age: float) -> void:
	var s := Vector2(DRONE.get_size())
	n.draw_set_transform(p, age * 12.0, Vector2.ONE * 0.6)
	n.draw_texture(DRONE, -s * 0.5, Color(1.1, 1.0, 1.1))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_circle(p, 5.0, Color(RED, 0.35))
	n.draw_circle(p, 2.2, Color(1, 0.7, 0.65))
	var back := -v.normalized() * 10.0
	n.draw_line(p + back * 0.6, p + back * 2.0, Color(VIOLET, 0.35), 3.0)

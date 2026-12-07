extends RefCounted
## World 8 (The Frozen Waste) creatures and projectiles, painted with volume and animated in code:
##   Flurry       — small; a spinning snowflake of faceted ice trailing glitter.
##   Frost Wisp   — medium; a frosted ice-jelly whose bell pulses as it drifts, trailing icicle
##                  tendrils; an icicle grows under it, then drops.
##   Ice Sentinel — medium; a cluster of ice prisms around an eye that flares before it fires a fan
##                  of ice shards at the ship.
## Plus Grimfrost's snowballs and their chunks, falling icicles and ice shards.
const FLURRY = preload("res://assets/frost-flurry.png")
const WISP = preload("res://assets/frost-wisp.png")
const SENTINEL = preload("res://assets/frost-sentinel.png")
const BALL = preload("res://assets/snow-ball.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A wisp's tendrils and glow, and a sentinel's motes, in one batch each (they were 13 and
## 8 draw calls).
static var fm: RefCounted = null
const FROST := Color(0.62, 0.95, 1.0)
const ICE := Color(0.8, 0.95, 1.0)
const ICE_DARK := Color(0.3, 0.55, 0.85)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func flurry(n: Node2D) -> void:
	# Glitter peeling off behind it.
	for i in range(6):
		var t := fposmod(n.age * 2.6 + i / 6.0, 1.0)
		var p := Vector2(12.0 + t * 46.0, sin(i * 2.7 + n.age * 4.0) * 10.0 * t)
		var s := 2.4 * (1.0 - t) + 0.6
		n.draw_line(p - Vector2(s, 0), p + Vector2(s, 0), Color(ICE, 0.8 * (1.0 - t)), 1.0)
		n.draw_line(p - Vector2(0, s), p + Vector2(0, s), Color(ICE, 0.8 * (1.0 - t)), 1.0)
	n.draw_circle(Vector2.ZERO, 22.0, Color(FROST, 0.12 + 0.05 * sin(n.age * 6.0)))
	n.draw_set_transform(Vector2.ZERO, n.age * 3.2, Vector2.ONE * (0.85 + 0.05 * sin(n.age * 5.0)))
	n.draw_texture(FLURRY, -Vector2(FLURRY.get_size()) * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)

## The wisp's bell squeezes and relaxes; its tendrils trail and sway, icicle-tipped. An icicle grows
## under the bell as its drop comes (n.cooldown counts down to it).
static func wisp(n: Node2D) -> void:
	if fm == null: fm = FlatMesh.new()
	var pulse := sin(n.age * 3.2)
	var squash := 1.0 + 0.08 * pulse
	var rim_y := 8.0 * (2.0 - squash)
	for i in range(5):
		var x0 := -22.0 + i * 11.0
		var pts := PackedVector2Array()
		for j in range(7):
			var t := j / 6.0
			var sway := sin(n.age * 2.4 - j * 0.7 + i * 1.3) * (2.0 + 6.0 * t)
			pts.append(Vector2(x0 * (1.0 - 0.25 * t) + sway + t * 10.0, rim_y + t * (34.0 + 4.0 * sin(i * 1.9))))
		fm.draw_polyline(pts, Color(0.7, 0.92, 1.0, 0.55), 2.0)
		var tip: Vector2 = pts[6]
		fm.draw_colored_polygon(PackedVector2Array([tip + Vector2(-2.5, -2), tip + Vector2(2.5, -2), tip + Vector2(0.5, 7)]), ICE)
	var grow: float = clampf(1.0 - n.cooldown / 0.5, 0.0, 1.0) if n.on_screen() else 0.0
	if grow > 0.0:
		var origin := Vector2(-14, 12)
		var side: Vector2 = n.eye_look.orthogonal() * 4.0
		fm.tri(origin + side, origin - side, origin + n.eye_look * 24.0 * grow, ICE)
	var core := 0.6 + 0.4 * sin(n.age * 3.2 + 1.2)
	fm.draw_circle(Vector2(0, -8), 24.0, Color(FROST, 0.12 * core))
	fm.flush(n)
	n.draw_set_transform(Vector2(0, -6), sin(n.age * 1.1) * 0.06, Vector2(1.0 / squash, squash) * 0.95)
	n.draw_texture(WISP, Vector2(-37, -38), tint(n))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_circle(Vector2(0, -12), 5.0 + 2.0 * core, Color(0.9, 1.0, 1.0, 0.5 * core))

static func sentinel(n: Node2D) -> void:
	var heat: float = clampf(1.0 - n.windup / 0.7, 0.0, 1.0) if n.windup > 0.0 else 0.15 + 0.1 * sin(n.age * 2.0)
	var shiver: float = sin(n.age * 70.0) * 1.5 * heat if n.windup > 0.0 else 0.0
	# Frost motes circle it.
	if fm == null: fm = FlatMesh.new()
	for i in range(4):
		var a: float = n.age * 1.6 + i * TAU / 4.0
		var p := Vector2(cos(a) * 44.0, sin(a) * 14.0 + 10.0)
		fm.draw_circle(p, 2.0, Color(ICE, 0.35 + 0.35 * sin(a)))
	fm.draw_circle(Vector2(0, 0), 30.0 + 10.0 * heat, Color(FROST, 0.08 + 0.2 * heat))
	fm.flush(n)
	n.draw_set_transform(Vector2(shiver, 0), sin(n.age * 0.8) * 0.05, Vector2.ONE * 0.95)
	n.draw_texture(SENTINEL, -Vector2(SENTINEL.get_size()) * 0.5, tint(n))
	var eye := Vector2(0, -2)
	n.draw_circle(eye, 8.0 + 5.0 * heat, Color(FROST, 0.25 + 0.4 * heat))
	n.draw_circle(eye, 3.5 + 2.0 * heat, Color(0.9, 1.0, 1.0, 0.6 + 0.4 * heat))
	n.draw_set_transform(Vector2.ZERO)

## Grimfrost's snowball, tumbling, shedding a trail of powder.
static func snowball(n: Node2D, p: Vector2, v: Vector2, age: float, scale: float) -> void:
	var back := -v.normalized()
	for i in range(5):
		n.draw_circle(p + back * (10.0 + i * 9.0) * scale, (13.0 - i * 2.0) * scale, Color(0.9, 0.96, 1.0, 0.22 - i * 0.04))
	n.draw_set_transform(p, age * 6.0, Vector2.ONE * scale * 1.1)
	n.draw_texture(BALL, -Vector2(BALL.get_size()) * 0.5)
	n.draw_set_transform(Vector2.ZERO)

static func snowfrag(n, p: Vector2, age: float) -> void:
	n.draw_circle(p, 8.0, Color(0.9, 0.97, 1.0, 0.18))
	n.draw_circle(p, 5.0, Color(0.78, 0.88, 1.0))
	n.draw_circle(p + Vector2(-1.5, -1.5), 3.2, Color(0.97, 1.0, 1.0))

static func icicle(n, p: Vector2, v: Vector2) -> void:
	var d: Vector2 = v.normalized() if v.length() > 1.0 else Vector2.DOWN
	var o := d.orthogonal() * 4.0
	n.draw_circle(p, 9.0, Color(FROST, 0.15))
	n.draw_colored_polygon(PackedVector2Array([p - d * 12.0 + o, p + d * 10.0, p - d * 12.0]), ICE)
	n.draw_colored_polygon(PackedVector2Array([p - d * 12.0, p + d * 10.0, p - d * 12.0 - o]), ICE_DARK)

static func iceshard(n, p: Vector2, v: Vector2, age: float, scale: float = 1.0) -> void:
	var d: Vector2 = (v.normalized() if v.length() > 1.0 else Vector2.LEFT) * scale
	var w := d.orthogonal() * (3.5 + 1.5 * absf(sin(age * 12.0)))
	n.draw_circle(p, 10.0 * scale, Color(FROST, 0.18 + 0.1 * (scale - 1.0)))
	n.draw_colored_polygon(PackedVector2Array([p + d * 11.0, p + w, p - d * 9.0]), ICE)
	n.draw_colored_polygon(PackedVector2Array([p + d * 11.0, p - d * 9.0, p - w]), ICE_DARK)
	n.draw_line(p - d * 6.0, p + d * 8.0, Color(1, 1, 1, 0.8), 1.0)

extends RefCounted
## World 10 (The Ember Sky) creatures and projectiles: raymarched sprites (scratchpad
## w10/cre10.py) with their fire drawn live:
##   Emberling (small): a sparrow of living flame; its wings are two flickering flames that beat
##                      as it swoops, and it sheds sparks.
##   Ash kite (medium): a diamond-winged glider of basalt veined with fire, its tail a streamer of
##                      flame; it drops burning cinders that fall on whatever is below.
##   Cinder drake (medium): a small winged drake; its bat wings beat, its throat glows as it draws
##                      breath, then it spits three fireballs at the ship.
## Plus the Phoenix's burning feathers and the kite's falling cinders.
const EMBERLING = preload("res://assets/ember-emberling.png")
const KITE = preload("res://assets/ember-kite.png")
const DRAKE = preload("res://assets/ember-drake.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) An emberling's glow and flames drawn in batches (fewer draw calls in swarms).
static var fm: RefCounted = null
const HOT := Color(1.0, 0.92, 0.6)
const FIRE := Color(1.0, 0.55, 0.15)
const DEEP := Color(0.85, 0.18, 0.05)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

## A flame: a teardrop from `base` out along `dir` (its length), flickering.
static func flame(n, base: Vector2, dir: Vector2, width: float, t: float, col: Color) -> void:
	var side := dir.orthogonal().normalized() * width
	var tip := base + dir * (1.0 + 0.15 * sin(t * 23.0))
	var mid := base + dir * 0.45 + side * 0.25 * sin(t * 17.0)
	n.draw_colored_polygon(PackedVector2Array([base - side * 0.6, mid - side, tip, mid + side, base + side * 0.6]), col)

## How much bigger each creature is drawn than it was first painted (its sprite is rendered at
## that size, scratchpad w10/cre10.py ZOOM; its hitbox and shots grow to match in game.gd).
const GROW_EMBERLING := 1.45
const GROW_KITE := 1.4
const GROW_DRAKE := 1.8
## The sprites' original sizes: each is drawn at this size in the growth transform.
const EMBERLING_SIZE := Vector2(50, 38)
const KITE_SIZE := Vector2(68, 68)
const DRAKE_SIZE := Vector2(96, 64)

static func xf(n: Node2D, g: float, pos: Vector2 = Vector2.ZERO, rot: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
	n.draw_set_transform(pos * g, rot, scale * g)

static func emberling(n: Node2D) -> void:
	var t: float = n.age
	var g := GROW_EMBERLING
	var beat := sin(t * 16.0)
	if fm == null: fm = FlatMesh.new()
	fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * g)
	fm.draw_circle(Vector2(2, 0), 20.0, Color(FIRE, 0.1 + 0.05 * sin(t * 7.0)))
	# Wings of flame beating over its back (behind the body), then the body.
	for s in [1.0, 0.7]:
		var up: Vector2 = Vector2(10.0, -22.0 - 6.0 * beat) * s
		flame(fm, Vector2(2, -2), up, 7.0 * s, t + s, Color(DEEP, 0.8))
		flame(fm, Vector2(2, -2), up * 0.75, 4.5 * s, t * 1.3 + s, Color(FIRE, 0.9))
	fm.flush(n)
	xf(n, g, Vector2.ZERO, sin(t * 5.0) * 0.06, Vector2.ONE * 0.9)
	n.draw_texture_rect(EMBERLING, Rect2(-EMBERLING_SIZE * 0.5, EMBERLING_SIZE), false, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	# Its tail streams fire.
	fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * g)
	flame(fm, Vector2(16, 3), Vector2(22, 3 + 4.0 * sin(t * 9.0)), 4.0, t * 1.7, Color(FIRE, 0.75))
	flame(fm, Vector2(16, 3), Vector2(13, 2), 2.2, t * 2.1, Color(HOT, 0.8))
	fm.flush(n)

static func kite(n: Node2D) -> void:
	var t: float = n.age
	var g := GROW_KITE
	xf(n, g)
	# The tail streamer of flame, rippling behind.
	var pts := PackedVector2Array()
	for j in range(10):
		pts.append(Vector2(26 + j * 6.0, sin(t * 5.0 - j * 0.7) * j * 0.9))
	for j in range(pts.size() - 1):
		var f := j / 9.0
		n.draw_line(pts[j], pts[j + 1], FIRE.lerp(DEEP, f) * Color(1, 1, 1, 0.85 - 0.5 * f), 5.0 * (1.0 - f) + 1.0)
	var glow := 0.5 + 0.5 * sin(t * 3.0)
	n.draw_circle(Vector2.ZERO, 34.0, Color(FIRE, 0.06 + 0.05 * glow))
	xf(n, g, Vector2.ZERO, sin(t * 1.3) * 0.08, Vector2(0.95, 0.95 + 0.04 * sin(t * 2.6)))
	n.draw_texture_rect(KITE, Rect2(-KITE_SIZE * 0.5, KITE_SIZE), false, tint(n))
	xf(n, g)
	# The cinders it is about to drop glow under its belly.
	if n.cooldown < 0.5:
		var w: float = clampf(1.0 - n.cooldown / 0.5, 0.0, 1.0)
		n.draw_circle(Vector2(4, 8), 3.0 + 4.0 * w, Color(FIRE, 0.55 * w))
		n.draw_circle(Vector2(4, 8), 2.0 + 1.5 * w, Color(HOT, 0.7 * w))
	n.draw_set_transform(Vector2.ZERO)

static func drake(n: Node2D) -> void:
	var t: float = n.age
	var breath: float = clampf(1.0 - n.windup / 0.7, 0.0, 1.0) if n.windup > 0.0 else 0.0
	if fm == null: fm = FlatMesh.new()
	fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * GROW_DRAKE * 0.85)
	# Its bat wings beating: the far one behind (darker), the near one over its back, each with
	# arm and finger bones and a membrane veined with fire.
	for w in [0, 1]:
		var lag := 0.35 if w == 0 else 0.0
		var b2 := sin(t * 6.0 - lag)
		var sh := Vector2(2, -6) if w == 0 else Vector2(6, -3)
		var el := sh + Vector2(16, -32 - 12 * b2)
		var wr := el + Vector2(30, 2 - 14 * b2)
		var f1 := wr + Vector2(-6, 30 - 4 * b2)
		var f2 := wr + Vector2(14, 20 - 8 * b2)
		var back := sh + Vector2(34, 6)
		var dark := 0.62 if w == 0 else 1.0
		var memb := Color(0.46 * dark, 0.09 * dark, 0.05 * dark) if n.flash <= 0 else Color(1, 1, 1)
		fm.draw_colored_polygon(PackedVector2Array([sh, el, wr, f2, f1, back]), memb)
		var bone := Color(0.1, 0.07, 0.07)
		fm.draw_polyline(PackedVector2Array([sh, el, wr]), bone, 3.5)
		fm.draw_line(wr, f1, bone, 2.0)
		fm.draw_line(wr, f2, bone, 2.0)
		fm.draw_line(el, back, Color(1.0, 0.45, 0.12, 0.55 * dark), 1.2)
		fm.draw_line(wr, (f1 + back) * 0.5, Color(1.0, 0.45, 0.12, 0.45 * dark), 1.0)
		if w == 0:
			# (sf144: the shapes so far in one batch, under its body)
			fm.flush(n)
			xf(n, GROW_DRAKE * 0.85)
			n.draw_texture_rect(DRAKE, Rect2(-DRAKE_SIZE * 0.5, DRAKE_SIZE), false, tint(n))
			n.draw_set_transform(Vector2.ZERO)
			fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * GROW_DRAKE * 0.85)
	# Its throat and jaws glow as it draws breath.
	if breath > 0.0:
		fm.draw_circle(Vector2(-33, -6), 5.0 + 9.0 * breath, Color(FIRE, 0.35 * breath))
		fm.draw_circle(Vector2(-33, -6), 3.0 + 4.0 * breath, Color(HOT, 0.8 * breath))
	fm.flush(n)

## The Phoenix's burning feather: a quill with a vane, trailing fire.
static func feather(n, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	var side := d.orthogonal()
	var tail := p - d * 26.0
	n.draw_line(tail - d * 14.0, p, Color(DEEP, 0.35), 12.0)
	n.draw_colored_polygon(PackedVector2Array([p + d * 6.0, p - d * 6.0 + side * 6.0, tail + side * 3.0, tail - d * 4.0, tail - side * 3.0, p - d * 6.0 - side * 6.0]), Color(1.0, 0.45 + 0.1 * sin(age * 20.0), 0.1))
	n.draw_line(tail - d * 6.0, p + d * 6.0, HOT, 1.6)
	n.draw_circle(p, 4.5, Color(HOT, 0.9))

## A burning cinder dropped by a kite: an ember in a flickering halo.
static func cinder(n, p: Vector2, age: float) -> void:
	var f := 0.85 + 0.15 * sin(age * 21.0)
	n.draw_circle(p, 14.0 * f, Color(FIRE, 0.22))
	n.draw_circle(p, 8.0 * f, Color(1.0, 0.6, 0.2, 0.7))
	n.draw_circle(p, 4.0, HOT)
	n.draw_line(p, p - Vector2(0, 14.0 * f), Color(FIRE, 0.4), 4.0)

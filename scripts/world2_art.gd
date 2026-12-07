extends RefCounted
## World 2 (The Drowned Moon) creature sprites, spine projectiles and ink clouds.
const NIBBLER = preload("res://assets/w2-nibbler.png")
const URCHIN = preload("res://assets/w2-urchin.png")
const ANGLER_HEAD = preload("res://assets/angler-head.png")
const ANGLER_JAW = preload("res://assets/angler-jaw.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) Its glow, gullet, fangs and lure gathered into two batches round its two sprites (an
## angler was ~40 draw calls: every fang two).
static var fm: RefCounted = null
const BONE := Color("ded6b8")
const BONE_DARK := Color("0a0c0c")
const NIBBLER_SCALE := 1.7
const URCHIN_SCALE := 1.5
const ANGLER_SCALE := 1.45
## Angler sprite landmarks (sprite pixels). The entity origin is the sprite centre.
const ANGLER_CENTER := Vector2(50, 35)
const ANGLER_HINGE := Vector2(50, 40)
const ANGLER_UPPER := [Vector2(10, 31), Vector2(18, 33), Vector2(28, 36), Vector2(40, 39), Vector2(50, 40)]
const ANGLER_LOWER := [Vector2(3, 38), Vector2(14, 37), Vector2(28, 39), Vector2(42, 41), Vector2(50, 40)]
## The glowing lure bulb dangles at the end of the stalk; touching it bites.
const LURE_PIXEL := Vector2(6, 8)
const NEEDLE := Color(0.86, 0.9, 0.86, 0.92)
const NEEDLE_DARK := Color(0.35, 0.38, 0.34, 0.9)
static var NEEDLE_COLS := PackedColorArray([NEEDLE])
static var NO_UV := PackedVector2Array()

static func lure_offset() -> Vector2:
	return (LURE_PIXEL-ANGLER_CENTER)*ANGLER_SCALE

## The front of the jaws, where a lunge bites.
static func mouth_offset() -> Vector2:
	return (Vector2(8, 37)-ANGLER_CENTER)*ANGLER_SCALE

static func centered(n: Node2D, texture: Texture2D, scale: float, tint: Color) -> void:
	var size := Vector2(texture.get_size())*scale
	n.draw_texture_rect(texture, Rect2(-size*0.5, size), false, tint)

static func nibbler(n: Node2D, age: float, flash: float) -> void:
	# Quick tail beats and a snapping bob.
	n.draw_set_transform(Vector2.ZERO, sin(age*9.0)*0.08, Vector2(1.0, 1.0+0.06*sin(age*14.0)))
	centered(n, NIBBLER, NIBBLER_SCALE, Color(1.7, 1.7, 1.7) if flash > 0 else Color.WHITE)
	n.draw_set_transform(Vector2.ZERO)

static func urchin(n: Node2D, age: float, flash: float) -> void:
	var pulse := 0.5+0.5*sin(age*5.0)
	n.draw_circle(Vector2.ZERO, 26.0, Color(0.48, 0.94, 0.81, 0.06+0.08*pulse))
	n.draw_set_transform(Vector2.ZERO, age*0.8, Vector2.ONE*(1.0+0.05*pulse))
	centered(n, URCHIN, URCHIN_SCALE, Color(1.7, 1.7, 1.7) if flash > 0 else Color.WHITE)
	n.draw_set_transform(Vector2.ZERO)

static func angler_head_point(p: Vector2, gape: float) -> Vector2:
	return (ANGLER_HINGE-ANGLER_CENTER+(p-ANGLER_HINGE).rotated(0.18*gape))*ANGLER_SCALE

static func angler_jaw_point(p: Vector2, gape: float) -> Vector2:
	return (ANGLER_HINGE-ANGLER_CENTER+(p-ANGLER_HINGE).rotated(-0.95*gape))*ANGLER_SCALE

## Deep-sea anglerfish. `gape` 0 = resting (lips parted, fangs showing), 1 = fully agape.
static func angler(n: Node2D, age: float, flash: float, gape: float = 0.1, enraged: bool = false) -> void:
	if fm == null: fm = FlatMesh.new()
	var tint := Color(1.7, 1.7, 1.7) if flash > 0 else (Color(1.35, 0.78, 0.74) if enraged else Color.WHITE)
	var s := ANGLER_SCALE
	var lure := lure_offset()
	var glow := 0.5+0.5*sin(age*(9.0 if enraged else 3.0))
	# The lure glows like a power-up capsule to draw the player in; it burns red once enraged.
	var lure_col := Color(1.0, 0.3, 0.25) if enraged else Color(0.48, 0.94, 0.81)
	fm.draw_circle(lure, 22.0, Color(lure_col, 0.08+0.1*glow))
	fm.draw_circle(lure, 12.0, Color(lure_col, 0.12+0.12*glow))
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for p in ANGLER_UPPER: top.append(angler_head_point(p, gape))
	for p in ANGLER_LOWER: bottom.append(angler_jaw_point(p, gape))
	if gape > 0.04:
		# Black gullet between the jaws.
		var cavity := PackedVector2Array(top)
		for i in range(bottom.size()-1, -1, -1): cavity.append(bottom[i])
		fm.draw_colored_polygon(cavity, Color("140406"))
		var inner := PackedVector2Array()
		for q in cavity: inner.append(q.lerp(top[-1], 0.45))
		fm.draw_colored_polygon(inner, Color("050102"))
	fm.flush(n)
	# Lower jaw swings down about the hinge; the skull tilts back slightly.
	n.draw_set_transform(angler_jaw_point(ANGLER_HINGE, gape), -0.95*gape, Vector2(s, s))
	n.draw_texture(ANGLER_JAW, -ANGLER_HINGE, tint)
	n.draw_set_transform(angler_head_point(ANGLER_HINGE, gape), 0.18*gape, Vector2(s, s))
	n.draw_texture(ANGLER_HEAD, -ANGLER_HINGE, tint)
	n.draw_set_transform(Vector2.ZERO)
	# Long, translucent, inward-curving needle fangs; the lower ones are the biggest.
	var spread := 0.35+0.65*clampf(gape, 0.0, 1.0)
	var edges := PackedVector2Array()
	for i in range(top.size()-1):
		for k in range(2):
			var t := (k+0.3)/2.0
			var root := top[i].lerp(top[i+1], t)
			var down := -(top[i+1]-top[i]).orthogonal().normalized()
			needle(n, root, down.rotated(-0.05), (7.0+(i*5+k*3)%5)*spread*s*0.9, edges)
	for i in range(bottom.size()-1):
		for k in range(2):
			var t := (k+0.6)/2.0
			var root := bottom[i].lerp(bottom[i+1], t)
			var up := (bottom[i+1]-bottom[i]).orthogonal().normalized()
			needle(n, root, up.rotated(0.3), (10.0+(i*7+k*4)%6)*spread*s*(1.2 if i == 0 else 1.0), edges)
	if not edges.is_empty(): n.draw_multiline(edges, NEEDLE_DARK, 1.0)
	# The glowing lure bulb itself.
	fm.draw_circle(lure, 4.2, Color("0a1a18"))
	fm.draw_circle(lure, 3.2, Color(1.0, 0.45, 0.35, 0.75+0.25*glow) if enraged else Color(0.55, 1.0, 0.86, 0.75+0.25*glow))
	fm.draw_circle(lure+Vector2(-1, -1), 1.2, Color(0.95, 1, 0.98))
	fm.flush(n)

static func needle(n, root: Vector2, dir: Vector2, length: float, edges: PackedVector2Array) -> void:
	if length < 2.0: return
	# A slight hook: the tip curves back into the mouth.
	var mid := root+dir*length*0.6
	var tip := root+dir.rotated(0.45)*length
	var side := dir.orthogonal()*1.6
	# (sf144) As a quad and a triangle (primitives, which the renderer batches), its dark edge
	# gathered into `edges` (one multi-line for all): a polygon each was a draw call per fang.
	n.draw_primitive(PackedVector2Array([root-side, root+side, mid+side*0.5, mid-side*0.5]), NEEDLE_COLS, NO_UV)
	n.draw_primitive(PackedVector2Array([mid-side*0.5, mid+side*0.5, tip, tip]), NEEDLE_COLS, NO_UV)
	edges.append(root+side)
	edges.append(tip)

## A bone needle flung by the Bloatmaw or a bursting urchin.
static func spine(n, p: Vector2, velocity: Vector2) -> void:
	var d := velocity.normalized()
	n.draw_line(p-d*13.0, p+d*7.0, BONE_DARK, 5.0)
	n.draw_line(p-d*11.0, p+d*6.0, BONE, 2.5)
	n.draw_line(p+d*3.0, p+d*7.0, Color("fff6dc"), 1.5)

## Ink bombs bloom into a drifting black cloud that hides part of the playfield.
static func ink(n: Node2D, cloud: Dictionary) -> void:
	var grow: float = smoothstep(0.0, 0.5, cloud.age)
	var fade: float = 1.0-smoothstep(3.2, 4.2, cloud.age)
	var p: Vector2 = cloud.p
	for k in range(9):
		var a: float = k*TAU/9.0+cloud.age*0.3
		var r: float = (58.0+18.0*sin(k*2.1))*grow
		n.draw_circle(p+Vector2.from_angle(a)*r*0.7, r, Color(0.01, 0.02, 0.05, 0.55*fade))
	n.draw_circle(p, 96.0*grow, Color(0.0, 0.01, 0.03, 0.8*fade))

## A pufferfish from the Bloatmaw's vortex: a speckled sandy fish that swims at the ship, swelling
## into a spiky ball (`inflate` 0..1). `warn`: it shivers and flushes red just before it bursts.
const PUFFER_BODY := Color("d9b865")
const PUFFER_BELLY := Color("f6ecc4")
const PUFFER_SPOT := Color("6b4f25")
const PUFFER_EDGE := Color("2a1c0c")
static func puffer(n, p: Vector2, velocity: Vector2, age: float, inflate: float, warn: bool) -> void:
	var dir := velocity.normalized() if velocity.length() > 1.0 else Vector2.LEFT
	if warn: p += Vector2(sin(age * 70.0), cos(age * 63.0)) * 1.6
	var r := lerpf(9.0, 19.0, inflate)
	# Body squashed into a fish shape when deflated, round when puffed.
	var stretch := lerpf(1.35, 1.0, inflate)
	# Facing its swim direction, belly always down.
	var xf := Transform2D(dir.angle(), Vector2(1.0, -1.0 if dir.x < 0.0 else 1.0), 0.0, p)
	n.draw_set_transform_matrix(xf)
	# Tail fin, flicking.
	var flick := sin(age * 16.0) * 0.35
	var tail := Vector2(-r * stretch * 0.95, 0)
	n.draw_colored_polygon(PackedVector2Array([tail, tail + Vector2(-9, -7).rotated(flick), tail + Vector2(-9, 7).rotated(flick)]), PUFFER_EDGE)
	n.draw_colored_polygon(PackedVector2Array([tail + Vector2(1, 0), tail + Vector2(-7, -5).rotated(flick), tail + Vector2(-7, 5).rotated(flick)]), PUFFER_BODY.darkened(0.15))
	# Spines bristle as it swells.
	if inflate > 0.2:
		var spike := 6.0 * inflate
		for k in range(14):
			var a := k * TAU / 14.0 + 0.2
			var d := Vector2(cos(a) * stretch, sin(a))
			n.draw_line(d * (r - 1.0), d * (r + spike), PUFFER_EDGE, 2.2)
			n.draw_line(d * (r - 1.0), d * (r + spike - 1.5), PUFFER_BELLY, 1.0)
	# Body: dark rim, sandy back, pale belly.
	var body := PackedVector2Array()
	for k in range(20):
		var a := k * TAU / 20.0
		body.append(Vector2(cos(a) * r * stretch, sin(a) * r))
	var col := PUFFER_BODY
	if warn: col = col.lerp(Color(1.0, 0.35, 0.25), 0.5 + 0.5 * sin(age * 30.0))
	n.draw_colored_polygon(body, PUFFER_EDGE)
	var inner := PackedVector2Array()
	for v in body: inner.append(v * 0.88)
	n.draw_colored_polygon(inner, col)
	var belly := PackedVector2Array()
	for k in range(11):
		var a := k * PI / 10.0
		belly.append(Vector2(cos(a) * r * stretch * 0.8, sin(a) * r * 0.78))
	n.draw_colored_polygon(belly, PUFFER_BELLY)
	# Speckles on its back.
	for sp in [Vector2(-0.3, -0.45), Vector2(0.1, -0.6), Vector2(-0.55, -0.15), Vector2(0.35, -0.3), Vector2(-0.1, -0.2)]:
		n.draw_circle(Vector2(sp.x * r * stretch, sp.y * r), 1.2 + 0.08 * r, PUFFER_SPOT)
	# Little pectoral fin, fluttering.
	var fin := Vector2(r * stretch * 0.1, r * 0.35)
	n.draw_colored_polygon(PackedVector2Array([fin, fin + Vector2(-6, 5 + 2.0 * sin(age * 22.0)), fin + Vector2(-2, 7)]), PUFFER_BODY.darkened(0.25))
	# Big worried eye near the front, and a small round mouth.
	var eye := Vector2(r * stretch * 0.5, -r * 0.3)
	n.draw_circle(eye, 3.4 + 0.08 * r, Color.WHITE)
	n.draw_circle(eye + Vector2(0.8, 0.3), 1.9 + 0.05 * r, Color.BLACK)
	n.draw_circle(Vector2(r * stretch * 0.97, r * 0.12), 1.8, PUFFER_EDGE)
	n.draw_set_transform(Vector2.ZERO)

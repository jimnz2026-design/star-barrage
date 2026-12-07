extends RefCounted
## World 5 (The Silk Deep) creatures and projectiles, painted in parts and animated in code:
##   Silk Grub    — small; a pale segmented grub that wriggles through the air.
##   Weaver       — medium; a cave spider that rides its silk line down to the ship and spits webs.
##   Spore Pod    — medium; a hanging husk that splits open and puffs spores.
## Plus spores (the pods' and the Chrysalis's), webs and the Chrysalis's web nets, and the
## Veilwing's glowing scales.
const GRUB = preload("res://assets/silk-grub.png")
const WEAVER = preload("res://assets/silk-weaver.png")
const POD = preload("res://assets/silk-sporepod.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A weaver's thread and legs in one batch (it was ~26 draw calls).
static var fm: RefCounted = null
const CYAN := Color(0.47, 0.93, 0.93)
const SILK := Color(0.8, 0.86, 0.9)
const FLESH := Color("3a2a58")
const SMALL := 1.3
const MEDIUM := 1.5

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color(1.2, 1.25, 1.3)

## The grub wriggles: its body is drawn in vertical strips that ripple.
static func grub(n: Node2D) -> void:
	var col := tint(n)
	var size := Vector2(GRUB.get_size())
	var strips := 8
	var w := size.x / strips
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * SMALL)
	for i in range(strips):
		var x0 := i * w
		var dy := sin(n.age * 9.0 - i * 0.8) * 2.5 * (float(i) / strips)
		n.draw_texture_rect_region(GRUB, Rect2(Vector2(x0 - size.x * 0.5, -size.y * 0.5 + dy), Vector2(w + 0.5, size.y)), Rect2(Vector2(x0, 0), Vector2(w, size.y)), col)
	n.draw_set_transform(Vector2.ZERO)

## Spider on its line: the thread runs up to the ceiling; eight legs step in pairs.
static func weaver(n: Node2D) -> void:
	var col := tint(n)
	var top := Vector2(14, -n.position.y + 80.0)
	if fm == null: fm = FlatMesh.new()
	fm.draw_line(Vector2(14, -14), top, Color(SILK, 0.45), 1.5)
	fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * MEDIUM)
	for side in [-1.0, 1.0]:
		for i in range(4):
			var root := Vector2(-12 + i * 5, 2 * side)
			var step := sin(n.age * 8.0 + i * 1.6 + (0.0 if side > 0 else PI)) * 0.25
			var knee := root + Vector2.from_angle(-PI * 0.5 * side - 0.9 + i * 0.35 + step) * 17.0
			var foot := knee + Vector2.from_angle(PI * 0.5 * side * 0.6 - 0.5 + i * 0.3 + step) * 17.0
			fm.draw_polyline(PackedVector2Array([root, knee, foot]), Color("0c0a16"), 3.5)
			fm.draw_polyline(PackedVector2Array([root, knee, foot]), Color("9a93ac"), 1.5)
			fm.draw_circle(knee, 1.5, Color(0.47, 0.93, 0.93, 0.8))
	fm.flush(n)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * MEDIUM)
	n.draw_texture(WEAVER, -Vector2(WEAVER.get_size()) * 0.5, col)
	if n.windup > 0.0:
		n.draw_circle(Vector2(-22, 10), 4.0 + 6.0 * (1.0 - n.windup / 0.5), Color(SILK, 0.7))
	n.draw_set_transform(Vector2.ZERO)

## A hanging husk on its thread; it splits along its seam and puffs spores.
static func sporepod(n: Node2D) -> void:
	var col := tint(n)
	var top := Vector2(0, -n.position.y + 80.0)
	n.draw_line(Vector2(0, -50), top, Color(SILK, 0.45), 2.0)
	var open: float = n.gape
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * MEDIUM)
	var size := Vector2(POD.get_size())
	n.draw_circle(Vector2(-10, 2), 10.0 + 8.0 * open, Color(FLESH, 0.9))
	n.draw_circle(Vector2(-10, 2), 5.0 + 5.0 * open, Color(CYAN, 0.3 + 0.6 * open))
	# The husk parts along its facing seam: the front half swings aside.
	n.draw_texture_rect_region(POD, Rect2(Vector2(-size.x * 0.5 + 18, -size.y * 0.5), Vector2(size.x - 18, size.y)), Rect2(Vector2(18, 0), Vector2(size.x - 18, size.y)), col)
	n.draw_set_transform(Vector2(-8, -30) * MEDIUM, 0.5 * open, Vector2.ONE * MEDIUM)
	n.draw_texture_rect_region(POD, Rect2(Vector2(-size.x * 0.5 + 8, -size.y * 0.5 + 30), Vector2(18, size.y)), Rect2(Vector2(0, 0), Vector2(18, size.y)), col)
	n.draw_set_transform(Vector2.ZERO)

## --- projectiles ----------------------------------------------------------------------------
static func spore(n, p: Vector2, age: float) -> void:
	var pulse := 0.8 + 0.2 * sin(age * 10.0)
	n.draw_circle(p, 10.0 * pulse, Color(0.55, 0.35, 0.8, 0.22))
	n.draw_circle(p, 6.0, Color(0.42, 0.3, 0.62))
	n.draw_circle(p, 3.0 * pulse, Color(CYAN, 0.9))

static func web(n, p: Vector2, age: float) -> void:
	var spin := age * 3.0
	n.draw_circle(p, 9.0, Color(SILK, 0.18))
	for i in range(4):
		var d := Vector2.from_angle(spin + i * PI * 0.25) * 9.0
		n.draw_line(p - d, p + d, Color(SILK, 0.8), 1.0)
	n.draw_arc(p, 5.0, 0, TAU, 12, Color(SILK, 0.8), 1.0)

static func glim(n, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized().rotated(sin(age * 12.0) * 0.5) * 8.0
	var s := d.orthogonal() * 0.55
	n.draw_circle(p, 9.0, Color(CYAN, 0.2))
	n.draw_colored_polygon(PackedVector2Array([p + d, p + s, p - d * 0.6, p - s]), Color("7fd9d0"))
	n.draw_colored_polygon(PackedVector2Array([p + d * 0.7, p + s * 0.5, p - d * 0.2]), Color(0.92, 1.0, 1.0))

## A shard of the Chrysalis's shell: a dark, glossy splinter with a glowing edge, tumbling.
static func shard(n, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized().rotated(age * 9.0) * 9.0
	var s := d.orthogonal() * 0.45
	n.draw_circle(p, 10.0, Color(CYAN, 0.14))
	var body := PackedVector2Array([p + d, p + s, p - d * 0.7, p - s * 0.8])
	n.draw_colored_polygon(body, Color("26343a"))
	n.draw_polyline(PackedVector2Array([p + d, p + s, p - d * 0.7]), Color(CYAN, 0.9), 1.5)
	n.draw_line(p + d * 0.6, p - d * 0.3, Color("6f8a90"), 1.0)

## The Chrysalis's web net: an orb web (spokes and a spiral) that spins slowly as it flies.
static func webnet(n, p: Vector2, age: float, r: float, twist: float) -> void:
	var spin := twist + age * 1.5
	n.draw_circle(p, r * 1.05, Color(SILK, 0.07))
	var spokes := 10
	var tips := PackedVector2Array()
	for i in range(spokes):
		var d := Vector2.from_angle(spin + i * TAU / spokes) * r
		tips.append(d)
		n.draw_line(p, p + d, Color(SILK, 0.75), 1.3)
	for ring in range(1, 5):
		var f := ring / 4.5
		for i in range(spokes):
			var a := p + tips[i] * f
			var b := p + tips[(i + 1) % spokes] * f
			var mid := (a + b) * 0.5 + (p - (a + b) * 0.5) * 0.08
			n.draw_polyline(PackedVector2Array([a, mid, b]), Color(SILK, 0.6), 1.0)
	for i in range(spokes):
		n.draw_circle(p + tips[i], 2.0, Color(0.9, 1.0, 1.0, 0.8))
	n.draw_circle(p, 3.5, Color(CYAN, 0.8))

## The Veilwing's tornado: a big twisting funnel of wind and glowing wing dust, wide at the top and
## narrow at the base, bending as it travels. It spins up from nothing over its first 0.4 s.
const TORNADO_HALF := 112.0
const TORNADO_TOP := 64.0
const TORNADO_BASE := 12.0
static func tornado_grow(age: float) -> float:
	return smoothstep(0.0, 0.4, age)

## Half-width of the funnel at a height `local_y` (relative to its centre, negative is up).
static func tornado_width(local_y: float, grow: float) -> float:
	var up := clampf((TORNADO_HALF * grow - local_y) / (2.0 * TORNADO_HALF * maxf(grow, 0.01)), 0.0, 1.0)
	return lerpf(TORNADO_BASE, TORNADO_TOP, pow(up, 1.3)) * grow

## Sideways bend of the funnel at height fraction `t` (0 base, 1 top): it snakes as it spins.
static func tornado_bend(age: float, seed: float, t: float) -> float:
	return sin(age * 2.6 + t * 3.2 + seed) * 16.0 * t + sin(age * 5.1 + t * 7.0 + seed * 2.0) * 4.0 * t

static func tornado(n, p: Vector2, age: float, seed: float) -> void:
	var g := tornado_grow(age)
	if g < 0.02: return
	var h := TORNADO_HALF * g
	var rings := 18
	# The funnel: soft layers of dusty air, denser toward its core.
	for layer in range(3):
		var widen: float = [1.12, 0.85, 0.5][layer]
		var alpha: float = [0.1, 0.13, 0.16][layer]
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for k in range(rings + 1):
			var t := float(k) / rings
			var y := lerpf(h, -h, t)
			var w := tornado_width(y, g) * widen * (1.0 + 0.06 * sin(age * 11.0 + t * 9.0 + layer))
			var x := tornado_bend(age + layer * 0.07, seed, t)
			left.append(p + Vector2(x - w, y))
			right.append(p + Vector2(x + w, y))
		right.reverse()
		left.append_array(right)
		n.draw_colored_polygon(left, Color(0.62, 0.68, 0.86, alpha))
	# Streaks of wind whipping round it and spiralling upward.
	for i in range(26):
		var t := fposmod(i * 0.618 + age * 0.45, 1.0)
		var y := lerpf(h, -h, t)
		var w := tornado_width(y, g) * (0.75 + 0.35 * fposmod(i * 0.37, 1.0))
		var c := p + Vector2(tornado_bend(age, seed, t), y)
		var spin := age * (10.0 + 3.0 * fposmod(i * 0.29, 1.0)) + i * 2.4
		var span := 0.9 + 0.8 * fposmod(i * 0.53, 1.0)
		var a0 := fposmod(spin, TAU)
		var arc := PackedVector2Array()
		for j in range(8):
			var a := a0 + span * j / 7.0
			arc.append(c + Vector2(cos(a) * w, sin(a) * w * 0.22 - j * 1.2))
		var front := sin(a0 + span * 0.5) > 0.0
		var fade := sin(t * PI)
		n.draw_polyline(arc, Color(0.9, 0.96, 1.0, (0.55 if front else 0.2) * (0.4 + 0.6 * fade)), 2.4 if front else 1.4)
	# Curls of wind flaring off the top.
	for i in range(4):
		var side := -1.0 if i % 2 == 0 else 1.0
		var top := p + Vector2(tornado_bend(age, seed, 1.0), -h)
		var curl := PackedVector2Array()
		for j in range(7):
			var u := j / 6.0
			var a := age * 4.0 + i * 1.3 + u * 2.2
			curl.append(top + Vector2(side * (TORNADO_TOP * g * (0.7 + 0.5 * u)), -6.0 - 14.0 * u + sin(a) * 6.0))
		n.draw_polyline(curl, Color(0.85, 0.92, 1.0, 0.3), 1.6)
	# Glowing wing dust whirling round it.
	for i in range(16):
		var t := fposmod(i * 0.382 + age * 0.35, 1.0)
		var y := lerpf(h, -h, t)
		var w := tornado_width(y, g) * 1.05
		var a := age * (7.0 + i % 3) + i * 1.7
		var depth := sin(a)
		var at := p + Vector2(tornado_bend(age, seed, t) + cos(a) * w, y + depth * w * 0.22)
		n.draw_circle(at, 2.8 if depth > 0.0 else 1.8, Color(CYAN, 0.9 if depth > 0.0 else 0.3))
	# A swirling cloud of dust round its base.
	for i in range(7):
		var a := age * 6.0 + i * 0.9
		var r := 26.0 + 8.0 * sin(age * 3.0 + i)
		n.draw_circle(p + Vector2(tornado_bend(age, seed, 0.0) + cos(a) * r * g, h + 2.0 + sin(a) * 6.0), (9.0 + 3.0 * (i % 3)) * g, Color(0.6, 0.64, 0.8, 0.14))

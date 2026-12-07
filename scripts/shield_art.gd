extends RefCounted
## (sf147, Jim: "Improve shield animation and make it depend on hull too") The ARMORY shield round
## the ship, in the hull's own colours (ship_art.gd ARSENAL: its bolts' colours) and pattern:
##   hex     — the human hulls: a dome of hexagonal panels.
##   comb    — the Hive drone: big honeycomb cells, some filled.
##   facets  — the Crystal seraph: cut-crystal facets in shifting prism colours.
##   ripple  — the Saucer, Star koi, Star whale and Void squid: rings of energy rolling outward
##             from the ship over a wobbling rim.
##   ribs    — the Bone reaper: a ribcage of bone light.
##   flame   — the Ember wyrm: a ring of flame tongues over faint embers.
## Its moments: it RISES (grows from the ship with an overshoot, its pattern sweeping out from the
## middle, a flash ring); it HOLDS (a bright rim and a soft fill, the pattern turning slowly, a sheen
## gliding round); a HIT flares the pattern and rim where the shot struck, a ripple runs out from
## there, the dome flinches, and it CRACKS (a crack per hit taken); in its last 2 s it FLICKERS and
## panels drop out; when it BREAKS (its last hit, or time) it shatters into shards in its colours.
## The patterns are worked out once (unit dome) and drawn as one multi-line under a transform.
## (Cracks are unit polylines too.)
## It is an oval round the ship (the hulls are long): RX wide, RY tall.
const R := 50.0
const RX := 72.0
const RY := 50.0
const RISE_T := 0.35
const HIT_T := 0.45
const BREAK_T := 0.6
## (sf148) Which pattern a hull's shield has is the hull's own (hulls/<id>.gd: armory.shield.style).
const KINDS := ["hex", "comb", "facets", "ripple", "ribs", "flame"]

## Points round the oval (rx, ry) from angle a0 to a1.
static func oval(at: Vector2, rx: float, ry: float, a0: float, a1: float, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(count + 1):
		var th := lerpf(a0, a1, float(k) / count)
		out.append(at + Vector2(cos(th) * rx, sin(th) * ry))
	return out

## The shield's colours from the hull's arsenal: [main, light, hit].
static func colours(ars: Dictionary) -> Array:
	var bolt: Array = ars.get("bolt", [Color(0.56, 0.9, 1.0), Color(0.9, 1.0, 1.0)])
	var main: Color = Color(bolt[0], 1.0)
	return [main, Color(bolt[1], 1.0), Color(ars.get("hit", main), 1.0)]

## --- patterns (unit dome, radius 1): segment pairs, each segment's middle and its distance out ---
static var patterns := {}

## A flat point on the unit disc pushed onto the dome (it bunches towards the rim).
static func dome(p: Vector2) -> Vector2:
	var l := p.length()
	if l < 0.0001: return p
	return p / l * sin(minf(l, 1.0) * PI * 0.5)

static func pattern(kind: String) -> Dictionary:
	if patterns.has(kind): return patterns[kind]
	var segs := PackedVector2Array()
	var fills: Array = []
	match kind:
		"hex", "comb":
			var s := 0.2 if kind == "hex" else 0.34
			var h := s * sqrt(3.0)
			for row in range(-6, 7):
				for col in range(-6, 7):
					var c := Vector2(col * h + (h * 0.5 if row % 2 != 0 else 0.0), row * s * 1.5)
					if c.length() > 1.05: continue
					var corners: Array[Vector2] = []
					for k in range(6): corners.append(c + Vector2.from_angle(PI / 6.0 + k * PI / 3.0) * s * 0.92)
					for k in range(6):
						var a: Vector2 = corners[k]
						var b: Vector2 = corners[(k + 1) % 6]
						if a.length() > 0.98 or b.length() > 0.98: continue
						segs.append(dome(a))
						segs.append(dome(b))
					if kind == "comb" and (row + col * 2) % 3 == 0 and c.length() < 0.75:
						var poly := PackedVector2Array()
						for q in corners: poly.append(dome(q))
						fills.append(poly)
		"facets":
			var rings := [[0.0, 1], [0.38, 6], [0.72, 9], [0.97, 12]]
			var pts: Array = []
			for ri in range(rings.size()):
				var ring: Array = []
				for k in range(int(rings[ri][1])):
					ring.append(Vector2.from_angle(k * TAU / rings[ri][1] + ri * 0.4) * float(rings[ri][0]))
				pts.append(ring)
			for ri in range(1, pts.size()):
				var inner: Array = pts[ri - 1]
				var outer: Array = pts[ri]
				for k in range(outer.size()):
					var a: Vector2 = outer[k]
					var b: Vector2 = outer[(k + 1) % outer.size()]
					if ri < pts.size() - 1:
						segs.append(dome(a))
						segs.append(dome(b))
					var near: Vector2 = inner[int(round(float(k) / outer.size() * inner.size())) % inner.size()]
					segs.append(dome(a))
					segs.append(dome(near))
		"ribs":
			# A spine down the middle and five ribs curving out from it.
			segs.append(Vector2(0, -0.95))
			segs.append(Vector2(0, 0.95))
			for i in range(5):
				var y := -0.7 + i * 0.35
				for side in [-1.0, 1.0]:
					var prev := Vector2(0, y)
					for k in range(1, 7):
						var t := k / 6.0
						var p := Vector2(side * t * sqrt(maxf(0.0, 1.0 - y * y)) * 0.96, y + t * t * 0.18)
						segs.append(prev)
						segs.append(p)
						prev = p
	var mids := PackedVector2Array()
	var dist := PackedFloat32Array()
	for i in range(0, segs.size(), 2):
		var m: Vector2 = (segs[i] + segs[i + 1]) * 0.5
		mids.append(m)
		dist.append(m.length())
	var out := {"segs": segs, "mids": mids, "dist": dist, "fills": fills}
	patterns[kind] = out
	return out

## Cracks: one jagged line per hit taken (unit dome), worked out once.
static var cracks: Array = []
static func crack_lines() -> Array:
	if not cracks.is_empty(): return cracks
	var r := RandomNumberGenerator.new()
	r.seed = 4711
	for c in range(3):
		var a := -0.9 + c * 2.1
		var line := PackedVector2Array()
		var p := Vector2.from_angle(a) * 0.98
		line.append(p)
		for k in range(5):
			p = p.lerp(Vector2.ZERO, 0.17) + Vector2(r.randf_range(-0.09, 0.09), r.randf_range(-0.09, 0.09))
			line.append(p)
		cracks.append(line)
	return cracks

## The unit circle (closed, RING_N points + 1), the fill's fan (centre + ring), worked out once.
const RING_N := 40
static var ring := PackedVector2Array()
static var fan_pts := PackedVector2Array()
static var fan_idx := PackedInt32Array()
static func unit_shapes() -> void:
	if not ring.is_empty(): return
	for k in range(RING_N + 1): ring.append(Vector2.from_angle(k * TAU / RING_N))
	fan_pts.append(Vector2.ZERO)
	for k in range(RING_N): fan_pts.append(ring[k])
	for k in range(RING_N):
		fan_idx.append(0)
		fan_idx.append(1 + k)
		fan_idx.append(1 + (k + 1) % RING_N)

## A pattern's colour per segment for a hull (main → light outward; the seraph's a rainbow).
static var seg_cols := {}
static var last_cols := []
static func pattern_colours(kind: String, main: Color, light: Color) -> PackedColorArray:
	if not last_cols.is_empty() and last_cols[0] == kind and last_cols[1] == main and last_cols[2] == light: return last_cols[3]
	var key := kind + str(main) + str(light)
	if seg_cols.has(key):
		last_cols = [kind, main, light, seg_cols[key]]
		return seg_cols[key]
	var pat := pattern(kind)
	var mids: PackedVector2Array = pat.mids
	var dist: PackedFloat32Array = pat.dist
	var out := PackedColorArray()
	for i in range(mids.size()):
		var d: float = dist[i]
		var c: Color = main.lerp(light, d * 0.5)
		if kind == "facets": c = Color.from_hsv(fposmod(mids[i].x * 0.35 + mids[i].y * 0.2, 1.0), 0.45, 1.0)
		out.append(Color(c, 0.55 + 0.45 * d))
	seg_cols[key] = out
	last_cols = [kind, main, light, out]
	return out

## Draws the shield on `n` (most of it straight onto n, under a transform that stretches the unit
## shapes to the oval; flares and flames into `fx`, a FlatMesh). s: {"at", "hits" (taken), "age"
## (since raised), "left" (time left), "clock", "impacts" [[angle, age]], "low"}; ars: the hull's
## arsenal; kind: its pattern (KINDS). (Cheap: while it just holds, a handful of draw calls and no loop
## over its pattern.)
static func draw(n: CanvasItem, fx, s: Dictionary, ars: Dictionary, kind: String) -> void:
	unit_shapes()
	var cols := colours(ars)
	var main: Color = cols[0]
	var light: Color = cols[1]
	var at: Vector2 = s.at
	var clock: float = s.clock
	var age: float = s.age
	var left: float = s.left
	var low: bool = s.get("low", false)
	var impacts: Array = s.impacts
	# Rising: grows with an overshoot; the pattern sweeps out from the middle.
	var rise := clampf(age / RISE_T, 0.0, 1.0)
	var grow := 1.0 + 2.70158 * pow(rise - 1.0, 3.0) + 1.70158 * pow(rise - 1.0, 2.0)
	var flinch := 0.0
	for im in impacts: flinch = maxf(flinch, 1.0 - float(im[1]) / HIT_T)
	var k_size := (0.2 + 0.8 * grow) * (1.0 - 0.06 * flinch * flinch)
	var rx := RX * k_size
	var ry := RY * k_size
	var scale := Vector2(rx, ry)
	var px := 1.0 / ry
	# The last 2 s: it flickers.
	var flick := 1.0
	if left < 2.0: flick = 0.45 + 0.55 * absf(sin(clock * (10.0 + (2.0 - left) * 8.0)))
	var hits: int = s.hits
	if not low: fx.glow(at, ry + 14.0, Color(main, 0.1 * flick))
	n.draw_set_transform(at, 0.0, scale)
	# Soft fill, brighter at the rim (a bubble seen edge-on).
	var fan_cols := PackedColorArray()
	fan_cols.resize(RING_N + 1)
	fan_cols.fill(Color(main, 0.2 * flick))
	fan_cols[0] = Color(main, 0.02 * flick)
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), fan_idx, fan_pts, fan_cols)
	# The pattern: one multi-line, plain while it holds; worked segment by segment only while it
	# rises, is struck or runs down.
	if kind in ["hex", "comb", "facets", "ribs"]:
		var pat := pattern(kind)
		var segs: PackedVector2Array = pat.segs
		var base := (0.42 if kind != "ribs" else 0.55) * flick * (1.0 - 0.15 * hits)
		# A slow wave of light: the pattern breathes.
		base *= 0.85 + 0.15 * sin(clock * 2.2)
		if rise >= 1.0 and impacts.is_empty() and left >= 2.0:
			n.draw_multiline(segs, Color(main.lerp(light, 0.25), base * 0.8), 1.6 * px)
		else:
			var base_cols := pattern_colours(kind, main, light)
			var mids: PackedVector2Array = pat.mids
			var dist: PackedFloat32Array = pat.dist
			var segcols := PackedColorArray()
			segcols.resize(mids.size())
			var sweep := rise * 1.15
			for i in range(mids.size()):
				var c: Color = base_cols[i]
				var a := c.a * base * clampf((sweep - dist[i]) * 6.0, 0.0, 1.0)
				# Panels drop out as it runs down.
				if left < 2.0 and fposmod(float(i) * 0.618 + 0.13, 1.0) > left / 2.0 + 0.25: a *= 0.15
				for im in impacts:
					var f: float = 1.0 - float(im[1]) / HIT_T
					var near := maxf(0.0, 1.0 - mids[i].distance_to(Vector2.from_angle(float(im[0]))) / (0.4 + 0.9 * (1.0 - f)))
					a = minf(1.0, a + near * f * 0.9)
					c = c.lerp(Color.WHITE, near * f * 0.6)
				segcols[i] = Color(c, a)
			n.draw_multiline_colors(segs, segcols, 1.6 * px)
		if kind == "comb":
			for poly in pat.fills: n.draw_colored_polygon(poly, Color(main, 0.1 * flick * rise))
	elif kind == "ripple":
		# Rings rolling out from the ship.
		for k in range(3):
			var u := fposmod(clock * 0.45 + k / 3.0, 1.0)
			var kk := (0.25 + 0.72 * u) * rise
			n.draw_set_transform(at, 0.0, scale * kk)
			n.draw_polyline(ring, Color(light, 0.28 * flick * sin(u * PI)), 1.5 * px / maxf(kk, 0.05))
		n.draw_set_transform(at, 0.0, scale)
	# Cracks, one per hit taken.
	var cl := crack_lines()
	for c in range(mini(hits, cl.size())):
		n.draw_polyline(cl[c], Color(Color.WHITE.lerp(light, 0.3), 0.75 * flick), 1.6 * px)
	# A sheen gliding round.
	var sh := clock * 1.4
	var sheen := PackedVector2Array()
	for k in range(9): sheen.append(Vector2.from_angle(sh + k * 0.11) * (1.0 - 4.0 * px))
	n.draw_polyline(sheen, Color(1, 1, 1, 0.4 * flick * rise), 1.6 * px)
	# The rim: a clean oval, wobbling for the ripple hulls and dented where it was struck.
	var rim_col := Color(main.lerp(light, 0.4), 0.85 * flick)
	if kind != "ripple" and impacts.is_empty():
		n.draw_polyline(ring, rim_col, 2.4 * px)
	else:
		var rim := PackedVector2Array()
		for k in range(RING_N + 1):
			var th := k * TAU / RING_N
			var dent := 0.0
			if kind == "ripple": dent -= 1.6 * sin(th * 6.0 + clock * 4.0)
			for im in impacts:
				var f: float = 1.0 - float(im[1]) / HIT_T
				dent += 7.0 * f * pow(maxf(0.0, cos(th - float(im[0]))), 6.0)
			rim.append(Vector2(cos(th) * (1.0 - dent / rx), sin(th) * (1.0 - dent / ry)))
		n.draw_polyline(rim, rim_col, 2.4 * px)
	# Its rising flash.
	if rise < 1.0:
		var kr := (0.3 + 1.2 * rise) / k_size
		n.draw_set_transform(at, 0.0, scale * kr)
		n.draw_polyline(ring, Color(light, 1.0 - rise), (6.0 * (1.0 - rise) + 1.0) * px / kr)
	n.draw_set_transform(Vector2.ZERO)
	if kind == "flame":
		# Embers drifting up inside it, and a ring of flame tongues.
		for k in range(8 if not low else 4):
			var u := fposmod(clock * 0.6 + k * 0.137, 1.0)
			var p := at + Vector2(sin(k * 2.3 + clock) * rx * 0.6, ry * 0.6 - u * ry * 1.2)
			fx.dot(p, 2.2 * (1.0 - u), Color(light, 0.8 * (1.0 - u) * flick))
		for k in range(18):
			var th := k * TAU / 18.0 + clock * 0.5
			var tl := 7.0 + 6.0 * absf(sin(clock * 9.0 + k * 2.1))
			var bp := at + Vector2(cos(th) * rx, sin(th) * ry)
			var d := Vector2(cos(th) / rx, sin(th) / ry).normalized()
			var side := d.orthogonal() * 5.0
			fx.tri(bp - side, bp + d * tl, bp + side, Color(main, 0.75 * flick))
			fx.tri(bp - side * 0.5, bp + d * tl * 0.6, bp + side * 0.5, Color(light, 0.85 * flick))
	# Where it was struck: a flare on the rim and a ripple spreading from there.
	for im in impacts:
		var f: float = 1.0 - float(im[1]) / HIT_T
		var a := float(im[0])
		var hp := at + Vector2(cos(a) * rx, sin(a) * ry)
		fx.polyline(oval(at, rx + 2.0, ry + 2.0, a - 0.7, a + 0.7, 12), 5.0 * f + 1.0, Color(Color.WHITE.lerp(light, 0.4), f))
		fx.arc(hp, 6.0 + 34.0 * (1.0 - f), 0.0, TAU, 20, 2.5 * f + 0.5, Color(light, 0.8 * f))
		if not low: fx.glow(hp, 22.0, Color(light, 0.6 * f))

## The time left: an arc round its bottom that shrinks (sf127; blinks in its last 2 s).
static func draw_time(n: CanvasItem, at: Vector2, frac: float, col: Color) -> void:
	unit_shapes()
	var pts := PackedVector2Array()
	for k in range(17): pts.append(Vector2.from_angle(PI * 0.5 + PI * 0.6 * frac * (k / 8.0 - 1.0)))
	var sc := Vector2(RX + 7.0, RY + 7.0)
	n.draw_set_transform(at, 0.0, sc)
	n.draw_polyline(pts, col, 2.5 / sc.y)
	n.draw_set_transform(Vector2.ZERO)

## It breaks: shards of the dome flying out and fading (t 0..BREAK_T), in its colours.
static func draw_break(fx, at: Vector2, t: float, ars: Dictionary, kind: String) -> void:
	var k := clampf(t / BREAK_T, 0.0, 1.0)
	var cols := colours(ars)
	var main: Color = cols[0]
	var light: Color = cols[1]
	var prism := kind == "facets"
	fx.polyline(oval(at, RX + 40.0 * k, RY + 40.0 * k, 0.0, TAU, 32), 5.0 * (1.0 - k) + 0.5, Color(light, 1.0 - k))
	for i in range(16):
		var a := i * TAU / 16.0 + 0.2 * sin(i * 3.7)
		var d := Vector2.from_angle(a)
		var p := at + Vector2(d.x * RX, d.y * RY) + d * (60.0 + 25.0 * sin(i * 1.3)) * k
		var spin := a + k * (4.0 + i % 3)
		var size := 9.0 * (1.0 - 0.6 * k)
		var c: Color = Color.from_hsv(fposmod(i / 16.0, 1.0), 0.45, 1.0) if prism else (main if i % 2 == 0 else light)
		fx.tri(p + Vector2.from_angle(spin) * size, p + Vector2.from_angle(spin + 2.3) * size * 0.7, p + Vector2.from_angle(spin + 4.1) * size * 0.8, Color(c, 0.9 * (1.0 - k)))

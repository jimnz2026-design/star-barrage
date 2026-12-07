extends RefCounted
## (sf149, Jim: "make skills animations depend on the hull") The shapes a hull's skills take, by its
## family (hull.gd motif), in its colours (hull.gd pal). `n` is anything with CanvasItem's draw_*
## calls: the game itself, or its batch g.fx (flat_mesh.gd).
##   drone(...)  — one small companion: an Orbiter, a Tesla node.
##   ring(...)   — a ring round something: a Deflector, the cold round the ship, a pick, a pulse.
##   badge(...)  — a small mount: the Point Defence turret's base.
##   speck(...)  — one small mote: what the skills shed.
const Quality = preload("res://scripts/quality.gd")
const DARK := Color(0.07, 0.08, 0.1)

## Points round an outline of radius r, `count` of them, through `shape(a) -> radius`.
static func _outline(at: Vector2, count: int, rot: float, radius: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(count + 1):
		var a := rot + TAU * i / count
		out.append(at + Vector2.from_angle(a) * float(radius.call(a, i)))
	return out

## Polygon of `count` corners, radius r, turned by rot.
static func gon(at: Vector2, r: float, count: int, rot: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(count):
		out.append(at + Vector2.from_angle(rot + TAU * i / count) * r)
	return out

## An oval along `fwd` (rx along it, ry across).
static func oval(at: Vector2, fwd: Vector2, rx: float, ry: float, count: int = 10) -> PackedVector2Array:
	var side := fwd.orthogonal()
	var out := PackedVector2Array()
	for i in range(count):
		var a := TAU * i / count
		out.append(at + fwd * cos(a) * rx + side * sin(a) * ry)
	return out

## (sf150) Drones drawn 30% bigger than their shapes below, to read on a phone.
const DRONE_SCALE := 1.3

## (sf154) Each family's drone animates on a loop (wings, tentacles, spin, flicker): its shape is
## worked out once per hull at PHASES points of that loop (PERIODS, s; "hex" is still) and kept on
## the hull (hull.gd stamps); a prism hull's also per hue (HUES). Drawing one is then a transform
## and one native command, not ~40 vertices of script (20–50 µs a drone).
const PHASES := {"hex": 1, "comb": 6, "facets": 24, "ripple": 24, "ribs": 12, "flame": 8}
const PERIODS := {"hex": 1.0, "comb": TAU / 55.0, "facets": TAU / 3.0, "ripple": PI, "ribs": TAU / 9.0, "flame": TAU / 27.0}
const HUES := 16
const FlatMeshScript = preload("res://scripts/flat_mesh.gd")

## One drone at `at` flying along `fwd` (unit), radius about 9; alpha fades it. On a CanvasItem
## at full alpha it is drawn from the hull's kept shapes (above); otherwise built afresh.
static func drone(n, at: Vector2, fwd: Vector2, motif: String, pal: Dictionary, clock: float, hull: RefCounted, alpha: float = 1.0) -> void:
	if alpha >= 1.0 and n is CanvasItem and PHASES.has(motif):
		var count: int = PHASES[motif]
		var period: float = PERIODS[motif]
		var ph := int(fposmod(clock, period) / period * count) % count
		var hue := -1
		if hull.prism(): hue = int(fposmod(at.x * 0.0021 + at.y * 0.0013 + clock * 0.35, 1.0) * HUES) % HUES
		var key := "%s/%d/%d" % [motif, ph, hue]
		var st: Array = hull.stamps.get(key, [])
		if st.is_empty():
			var t := (ph + 0.5) / count * period
			var tint := Color.from_hsv((hue + 0.5) / HUES, 0.5, 1.0) if hue >= 0 else Color.WHITE
			var fm = FlatMeshScript.new()
			shape(fm, Vector2.ZERO, Vector2.RIGHT, motif, pal, t, Color(pal.main * tint, 1.0), Color(pal.light * tint, 1.0), 1.0)
			st = [fm.idx.duplicate(), fm.pts.duplicate(), fm.cols.duplicate()]
			hull.stamps[key] = st
		var item: RID = n.get_canvas_item()
		RenderingServer.canvas_item_add_set_transform(item, Transform2D(fwd.angle(), Vector2(DRONE_SCALE, DRONE_SCALE), 0.0, at))
		RenderingServer.canvas_item_add_triangle_array(item, st[0], st[1], st[2])
		RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
		return
	var main: Color = hull.tint(pal.main, at, clock)
	var light: Color = hull.tint(pal.light, at, clock)
	# (Drawn round the origin, scaled and moved into place.)
	n.draw_set_transform(at, 0.0, Vector2(DRONE_SCALE, DRONE_SCALE))
	shape(n, Vector2.ZERO, fwd, motif, pal, clock, main, light, alpha)
	n.draw_set_transform(Vector2.ZERO)

## A drone's shapes round `at` (unscaled), in colours main and light.
static func shape(n, at: Vector2, fwd: Vector2, motif: String, pal: Dictionary, clock: float, main: Color, light: Color, alpha: float) -> void:
	var side := fwd.orthogonal()
	match motif:
		"comb":
			# A wasp: flickering wings, a banded abdomen, a stinger.
			var flap := 0.55 + 0.45 * sin(clock * 55.0)
			for s in [-1.0, 1.0]:
				n.draw_colored_polygon(oval(at + side * s * 5.5 + fwd * 1.0, fwd.rotated(s * 0.5), 5.0, 2.6 * flap + 0.6, 8), Color(light, 0.5 * alpha))
			n.draw_colored_polygon(oval(at - fwd * 1.5, fwd, 7.0, 4.2), Color(main, alpha))
			for k in [-0.5, -3.5]:
				n.draw_line(at + fwd * k + side * 3.9, at + fwd * k - side * 3.9, Color(DARK, 0.85 * alpha), 1.6)
			n.draw_line(at - fwd * 8.0, at - fwd * 11.5, Color(DARK, alpha), 1.4)
			n.draw_circle(at + fwd * 5.8, 2.6, Color(DARK, alpha))
		"facets":
			# A crystal shard turning on its own axis, a facet line down its middle.
			n.draw_circle(at, 12.0, Color(main, 0.16 * alpha))
			var spin: Vector2 = fwd.rotated(clock * 3.0)
			var across := spin.orthogonal() * (3.0 + 2.5 * absf(sin(clock * 3.0)))
			var tip := at + spin * 9.5
			var tail := at - spin * 9.5
			n.draw_colored_polygon(PackedVector2Array([tip, at + across, tail, at - across]), Color(light, alpha))
			n.draw_colored_polygon(PackedVector2Array([tip, at + across, tail]), Color(main, 0.75 * alpha))
			n.draw_line(tip, tail, Color(1, 1, 1, 0.85 * alpha), 1.2)
		"ripple":
			# A jelly: a translucent bell, a bright rim and a highlight, tentacles trailing.
			for k in [-1.0, 0.0, 1.0]:
				var root: Vector2 = at - fwd * 4.0 + side * k * 3.0
				var mid: Vector2 = root - fwd * 6.0 + side * sin(clock * 8.0 + k * 1.7) * 2.2
				n.draw_polyline(PackedVector2Array([root, mid, mid - fwd * 6.0 + side * sin(clock * 8.0 + k * 1.7 + 1.2) * 2.6]), Color(light, 0.6 * alpha), 1.4)
			var pulse := 1.0 + 0.08 * sin(clock * 6.0)
			n.draw_circle(at, 7.5 * pulse, Color(main, 0.38 * alpha))
			n.draw_arc(at, 7.5 * pulse, 0.0, TAU, 16, Color(light, 0.9 * alpha), 1.5)
			n.draw_circle(at + fwd * 2.0 - side * 2.5, 1.8, Color(1, 1, 1, 0.9 * alpha))
		"ribs":
			# A soul wisp: a ghostly tail, a small skull with dark eyes.
			var sway := sin(clock * 9.0) * 3.5
			n.draw_colored_polygon(PackedVector2Array([at + side * 5.0, at - fwd * 17.0 + side * sway, at - side * 5.0]), Color(main, 0.45 * alpha))
			n.draw_circle(at, 11.0, Color(main, 0.18 * alpha))
			n.draw_circle(at, 5.8, Color(pal.body, alpha))
			n.draw_colored_polygon(PackedVector2Array([at + fwd * 3.0 + side * 3.2, at + fwd * 6.5 + side * 2.0, at + fwd * 6.5 - side * 2.0, at + fwd * 3.0 - side * 3.2]), Color(pal.body, alpha))
			for s in [-1.0, 1.0]:
				n.draw_circle(at + fwd * 1.0 + side * s * 2.3, 1.5, Color(light, alpha))
		"flame":
			# A fireball: a flickering tail, a hot core.
			var flick := 1.0 + 0.25 * sin(clock * 27.0)
			n.draw_colored_polygon(PackedVector2Array([at + side * 6.5, at - fwd * 18.0 * flick, at - side * 6.5]), Color(pal.fire, 0.6 * alpha))
			n.draw_colored_polygon(PackedVector2Array([at + side * 3.8, at - fwd * 11.0 * flick, at - side * 3.8]), Color(pal.fire_hot, 0.8 * alpha))
			n.draw_circle(at, 6.8, Color(pal.fire, alpha))
			n.draw_circle(at + fwd * 1.0, 3.6, Color(pal.fire_hot, alpha))
		_:
			# Built by people: a little drone in the hull's livery, its eye in the bolts' colour.
			n.draw_circle(at, 11.0, Color(main, 0.18 * alpha))
			for s in [-1.0, 1.0]:
				n.draw_line(at - fwd * 2.0 + side * s * 5.0, at - fwd * 6.0 + side * s * 8.5, Color(pal.fin, alpha), 2.4)
			n.draw_colored_polygon(gon(at, 6.5, 6, fwd.angle()), Color(pal.body, alpha))
			n.draw_line(at + side * 5.4 - fwd * 1.5, at - side * 5.4 - fwd * 1.5, Color(pal.band, alpha), 1.6)
			n.draw_circle(at + fwd * 1.5, 2.6, Color(light, alpha))

## A ring of radius r round `at` in the family's shape: width w, colour col.
static func ring(n, at: Vector2, r: float, motif: String, w: float, col: Color, clock: float) -> void:
	var seg := 28 if Quality.low else 44
	match motif:
		"comb":
			# A hexagon, a cell at each corner.
			var pts := gon(at, r, 6, clock * 0.3)
			pts.append(pts[0])
			n.draw_polyline(pts, col, w)
			for i in range(6): n.draw_colored_polygon(gon(pts[i], w * 1.6 + 1.5, 6, 0.0), col)
		"facets":
			# A crystal crown: twelve facets, every other one set in.
			n.draw_polyline(_outline(at, 12, clock * 0.25, func(_a, i): return r if i % 2 == 0 else r * 0.9), col, w)
		"ripple":
			# A ring that ripples, a fainter one rippling the other way inside it.
			var many := seg + 20
			n.draw_polyline(_outline(at, many, 0.0, func(a, _i): return r * (1.0 + 0.03 * sin(a * 10.0 + clock * 5.0))), col, w)
			if not Quality.low: n.draw_polyline(_outline(at, many, 0.0, func(a, _i): return r * (0.88 + 0.025 * sin(a * 10.0 - clock * 4.0))), Color(col, col.a * 0.45), maxf(w * 0.6, 1.0))
		"ribs":
			# A ring with ribs curving in from it.
			n.draw_arc(at, r, 0.0, TAU, seg, col, w)
			for i in range(12):
				var a := TAU * i / 12.0 + clock * 0.2
				var o := Vector2.from_angle(a)
				n.draw_line(at + o * r, at + o.rotated(0.12) * r * 0.84, col, maxf(w * 0.8, 1.0))
		"flame":
			# A ring of fire licking outward.
			n.draw_polyline(_outline(at, seg + 28, 0.0, func(a, _i): return r * (1.0 + 0.11 * pow(absf(sin(a * 7.0 + clock * 6.0)), 4.0) * (0.75 + 0.25 * sin(a * 3.0 - clock * 11.0)))), col, w)
		_:
			# Built by people: six panels with gaps between them, turning slowly.
			for j in range(6):
				var a0 := j * TAU / 6.0 + clock * 0.4
				n.draw_arc(at, r, a0 + 0.07, a0 + TAU / 6.0 - 0.07, 8, col, w)

## A small mount of radius r (a turret's base): fill, with a rim of `rim`.
static func badge(n, at: Vector2, r: float, motif: String, fill: Color, rim: Color) -> void:
	var pts: PackedVector2Array
	match motif:
		"comb", "hex": pts = gon(at, r, 6, PI / 6.0)
		"facets": pts = gon(at, r * 1.15, 4, 0.0)
		"flame": pts = PackedVector2Array([at + Vector2(-r, r * 0.6), at + Vector2(-r * 0.5, -r * 1.1), at + Vector2(0, -r * 0.5), at + Vector2(r * 0.5, -r * 1.1), at + Vector2(r, r * 0.6)])
		_: pts = gon(at, r, 12, 0.0)
	n.draw_colored_polygon(pts, fill)
	var edge := pts.duplicate()
	edge.append(pts[0])
	n.draw_polyline(edge, rim, 1.5)

## One small mote of size s: a hex fleck, a cell, a shard, a bubble, a wisp, an ember.
static func speck(n, at: Vector2, s: float, motif: String, col: Color) -> void:
	match motif:
		"facets": n.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 1.5), at + Vector2(s * 0.7, 0), at + Vector2(0, s * 1.5), at + Vector2(-s * 0.7, 0)]), col)
		"ripple": n.draw_arc(at, s, 0.0, TAU, 8, col, 1.2)
		"flame": n.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.8, s * 0.4), at + Vector2(0, -s * 1.8), at + Vector2(s * 0.8, s * 0.4), at + Vector2(0, s)]), col)
		"ribs": n.draw_colored_polygon(PackedVector2Array([at + Vector2(-s, 0), at + Vector2(0, -s * 1.6), at + Vector2(s, 0), at + Vector2(0, s * 0.9)]), col)
		_: n.draw_colored_polygon(gon(at, s, 6, 0.0), col)

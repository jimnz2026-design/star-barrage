extends RefCounted
## A batch of flat-coloured triangles (discs, soft puffs, lines, strips, ribbons, polygons) sent
## to the renderer in one command. Bosses gather their shapes into one per layer between their
## painted sprites, so a detailed boss costs a handful of draw calls instead of hundreds.
var pts := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var ring := PackedVector2Array()
var ring8 := PackedVector2Array()
## Coal-lump outlines by seed (unit radius), worked out once.
var lumps := {}
## Soft glows as textured quads (a radial fade), batched separately and drawn after the flat
## shapes: 4 vertices a glow instead of 17 (see glow()).
var g_pts := PackedVector2Array()
var g_uvs := PackedVector2Array()
var g_cols := PackedColorArray()
var g_idx := PackedInt32Array()
static var fade: GradientTexture2D = null

func _init() -> void:
	for j in range(16):
		ring.append(Vector2.from_angle(j * TAU / 16.0))
	for j in range(8):
		ring8.append(Vector2.from_angle(j * TAU / 8.0))

func tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var i := pts.size()
	pts.append(a)
	pts.append(b)
	pts.append(c)
	cols.append(col)
	cols.append(col)
	cols.append(col)
	idx.append(i)
	idx.append(i + 1)
	idx.append(i + 2)

## A triangle shaded across its corners.
func tri3(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	var i := pts.size()
	pts.append(a)
	pts.append(b)
	pts.append(c)
	cols.append(ca)
	cols.append(cb)
	cols.append(cc)
	idx.append(i)
	idx.append(i + 1)
	idx.append(i + 2)

## A quad shaded across its corners.
func quad4(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var i := pts.size()
	pts.append(a)
	pts.append(b)
	pts.append(c)
	pts.append(d)
	cols.append(ca)
	cols.append(cb)
	cols.append(cc)
	cols.append(cd)
	idx.append(i)
	idx.append(i + 1)
	idx.append(i + 2)
	idx.append(i)
	idx.append(i + 2)
	idx.append(i + 3)

func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var i := pts.size()
	pts.append(a)
	pts.append(b)
	pts.append(c)
	pts.append(d)
	cols.append(col)
	cols.append(col)
	cols.append(col)
	cols.append(col)
	idx.append(i)
	idx.append(i + 1)
	idx.append(i + 2)
	idx.append(i)
	idx.append(i + 2)
	idx.append(i + 3)

## Any simple polygon (triangulated).
func poly(p: PackedVector2Array, col: Color) -> void:
	var t := Geometry2D.triangulate_polygon(p)
	if t.is_empty(): return
	var i := pts.size()
	pts.append_array(p)
	for _j in range(p.size()): cols.append(col)
	for v in t: idx.append(i + v)

## A filled ellipse (rx, ry, turned by rot); `edge` is the rim colour (soft puffs fade out).
## Small ones use 8 rim points, big ones 16.
func ellipse(c: Vector2, rx: float, ry: float, rot: float, col: Color, edge: Color) -> void:
	var i := pts.size()
	var r: PackedVector2Array = ring if maxf(rx, ry) > 9.0 else ring8
	var count := r.size()
	pts.append(c)
	cols.append(col)
	var ax := Vector2(cos(rot), sin(rot)) * rx
	var ay := Vector2(-sin(rot), cos(rot)) * ry
	for u in r:
		pts.append(c + ax * u.x + ay * u.y)
		cols.append(edge)
	for j in range(count - 1):
		idx.append(i)
		idx.append(i + 1 + j)
		idx.append(i + 2 + j)
	idx.append(i)
	idx.append(i + count)
	idx.append(i + 1)

func disc(c: Vector2, r: float, col: Color) -> void:
	ellipse(c, r, r, 0.0, col, col)

## A small solid dot: a hexagon (6 corners, 4 triangles), for specks a few pixels across where
## a rounder disc is never seen.
const HEX := [Vector2(1, 0), Vector2(0.5, 0.866), Vector2(-0.5, 0.866), Vector2(-1, 0), Vector2(-0.5, -0.866), Vector2(0.5, -0.866)]
func dot(c: Vector2, r: float, col: Color) -> void:
	var i := pts.size()
	for u: Vector2 in HEX:
		pts.append(c + u * r)
		cols.append(col)
	idx.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3, i, i + 3, i + 4, i, i + 4, i + 5]))

func soft(c: Vector2, r: float, col: Color) -> void:
	ellipse(c, r, r, 0.0, col, Color(col, 0.0))

## --- The CanvasItem drawing calls, so art code written for a node can draw into a batch instead
## (the HUD's skill icons, XP gems, monster shots): pass the FlatMesh where the node would go.
## draw_set_transform works as on a node (line widths are not scaled).
var xf := Transform2D.IDENTITY
var has_xf := false

func draw_set_transform(pos: Vector2, rot: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
	xf = Transform2D(rot, scale, 0.0, pos)
	has_xf = xf != Transform2D.IDENTITY

func draw_set_transform_matrix(m: Transform2D) -> void:
	xf = m
	has_xf = xf != Transform2D.IDENTITY

func _xf(i0: int) -> void:
	if not has_xf: return
	for j in range(i0, pts.size()): pts[j] = xf * pts[j]

func draw_line(a: Vector2, b: Vector2, col: Color, w: float = -1.0, _aa: bool = false) -> void:
	var i0 := pts.size()
	line(a, b, maxf(w, 1.0), col)
	_xf(i0)

func draw_polyline(p: PackedVector2Array, col: Color, w: float = -1.0, _aa: bool = false) -> void:
	var i0 := pts.size()
	polyline(p, maxf(w, 1.0), col)
	_xf(i0)

func draw_circle(c: Vector2, r: float, col: Color, filled: bool = true, w: float = -1.0, _aa: bool = false) -> void:
	var i0 := pts.size()
	if filled: disc(c, r, col)
	else: arc(c, r, 0.0, TAU, 24, maxf(w, 1.0), col)
	_xf(i0)

func draw_arc(c: Vector2, r: float, a0: float, a1: float, seg: int, col: Color, w: float = -1.0, _aa: bool = false) -> void:
	var i0 := pts.size()
	arc(c, r, a0, a1, seg, maxf(w, 1.0), col)
	_xf(i0)

func draw_rect(r: Rect2, col: Color, filled: bool = true, w: float = -1.0, _aa: bool = false) -> void:
	var i0 := pts.size()
	var a := r.position
	var b := r.position + Vector2(r.size.x, 0)
	var c := r.end
	var d := r.position + Vector2(0, r.size.y)
	if filled:
		quad(a, b, c, d, col)
	else:
		var h := maxf(w, 1.0) * 0.5
		quad(a - Vector2(h, h), b + Vector2(h, -h), b + Vector2(-h, h), a + Vector2(h, h), col)
		quad(d + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), d + Vector2(-h, h), col)
		quad(a + Vector2(-h, h), a + Vector2(h, h), d + Vector2(h, -h), d + Vector2(-h, -h), col)
		quad(b + Vector2(-h, h), b + Vector2(h, h), c + Vector2(h, -h), c + Vector2(-h, -h), col)
	_xf(i0)

func draw_colored_polygon(p: PackedVector2Array, col: Color, _uvs: PackedVector2Array = PackedVector2Array(), _tex: Texture2D = null) -> void:
	var i0 := pts.size()
	poly(p, col)
	_xf(i0)

## A polygon shaded per point.
func draw_polygon(p: PackedVector2Array, c: PackedColorArray, _uvs: PackedVector2Array = PackedVector2Array(), _tex: Texture2D = null) -> void:
	var t := Geometry2D.triangulate_polygon(p)
	if t.is_empty(): return
	var i := pts.size()
	pts.append_array(p)
	for j in range(p.size()): cols.append(c[j] if j < c.size() else c[c.size() - 1])
	for v in t: idx.append(i + v)
	_xf(i)

## A rounded rectangle (HUD panels): a fill and an optional 1 px border.
func round_rect(r: Rect2, radius: float, fill: Color, border: Color = Color(0, 0, 0, 0)) -> void:
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var p := PackedVector2Array()
	var corners := [[r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), PI * 0.5], [r.position + Vector2(rad, rad), PI], [Vector2(r.end.x - rad, r.position.y + rad), PI * 1.5]]
	for c in corners:
		for j in range(4):
			p.append((c[0] as Vector2) + Vector2.from_angle(float(c[1]) + j * PI / 6.0) * rad)
	if fill.a > 0.0:
		var i := pts.size()
		pts.append(r.get_center())
		cols.append(fill)
		for q in p:
			pts.append(q)
			cols.append(fill)
		var count := p.size()
		for j in range(count):
			idx.append(i)
			idx.append(i + 1 + j)
			idx.append(i + 1 + (j + 1) % count)
	if border.a > 0.0:
		p.append(p[0])
		strip(p, 1.0, border)

## A soft glow (like soft(), fading to nothing at radius r) as one textured quad. Glows are drawn
## after all the flat shapes in the batch, so use them where their order does not matter (an
## additive layer).
func glow(c: Vector2, r: float, col: Color) -> void:
	var i := g_pts.size()
	g_pts.append(c + Vector2(-r, -r))
	g_pts.append(c + Vector2(r, -r))
	g_pts.append(c + Vector2(r, r))
	g_pts.append(c + Vector2(-r, r))
	g_uvs.append(Vector2(0, 0))
	g_uvs.append(Vector2(1, 0))
	g_uvs.append(Vector2(1, 1))
	g_uvs.append(Vector2(0, 1))
	g_cols.append(col)
	g_cols.append(col)
	g_cols.append(col)
	g_cols.append(col)
	g_idx.append(i)
	g_idx.append(i + 1)
	g_idx.append(i + 2)
	g_idx.append(i)
	g_idx.append(i + 2)
	g_idx.append(i + 3)

static func fade_texture() -> GradientTexture2D:
	if fade == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		fade = GradientTexture2D.new()
		fade.gradient = g
		fade.fill = GradientTexture2D.FILL_RADIAL
		fade.fill_from = Vector2(0.5, 0.5)
		fade.fill_to = Vector2(1.0, 0.5)
		fade.width = 64
		fade.height = 64
	return fade

## A lump of coal: an irregular 8-sided fan and a glossy glint on its upper left.
func lump(c: Vector2, r: float, seed: float, col: Color, glint: Color) -> void:
	var shape: PackedVector2Array = lumps.get(seed, PackedVector2Array())
	if shape.is_empty():
		for j in range(8):
			var a := j * TAU / 8.0
			shape.append(Vector2.from_angle(a) * (0.82 + 0.2 * sin(a * 3.0 + seed)))
		lumps[seed] = shape
	var i := pts.size()
	pts.append(c)
	cols.append(col)
	for u in shape:
		pts.append(c + u * r)
		cols.append(col)
	for j in range(7):
		idx.append(i)
		idx.append(i + 1 + j)
		idx.append(i + 2 + j)
	idx.append(i)
	idx.append(i + 8)
	idx.append(i + 1)
	line(c + Vector2(-0.62, -0.25) * r, c + Vector2(-0.2, -0.62) * r, maxf(1.0, r * 0.18), glint)

## A strip of joined quads along `p` (cheaper than separate lines).
func strip(p: PackedVector2Array, w: float, col: Color) -> void:
	var count := p.size()
	if count < 2: return
	var i := pts.size()
	for j in range(count):
		var d: Vector2 = (p[mini(j + 1, count - 1)] - p[maxi(j - 1, 0)]).normalized().orthogonal() * (w * 0.5)
		pts.append(p[j] + d)
		pts.append(p[j] - d)
		cols.append(col)
		cols.append(col)
	for j in range(count - 1):
		var a := i + j * 2
		idx.append(a)
		idx.append(a + 2)
		idx.append(a + 3)
		idx.append(a)
		idx.append(a + 3)
		idx.append(a + 1)

func line(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := (b - a).normalized().orthogonal() * (w * 0.5)
	quad(a + d, b + d, b - d, a - d, col)

func polyline(p: PackedVector2Array, w: float, col: Color) -> void:
	strip(p, w, col)

## A ribbon along `p` with a half-width and a colour at every point (shading blends along it).
func ribbon(p: PackedVector2Array, half: PackedFloat32Array, col: PackedColorArray) -> void:
	var count := p.size()
	var i := pts.size()
	for j in range(count):
		var d: Vector2 = (p[mini(j + 1, count - 1)] - p[maxi(j - 1, 0)]).normalized().orthogonal() * half[j]
		pts.append(p[j] + d)
		pts.append(p[j] - d)
		cols.append(col[j])
		cols.append(col[j])
	for j in range(count - 1):
		var a := i + j * 2
		idx.append(a)
		idx.append(a + 2)
		idx.append(a + 3)
		idx.append(a)
		idx.append(a + 3)
		idx.append(a + 1)

func arc(c: Vector2, r: float, a0: float, a1: float, seg: int, w: float, col: Color) -> void:
	var p := PackedVector2Array()
	for j in range(seg + 1): p.append(c + Vector2.from_angle(lerpf(a0, a1, float(j) / seg)) * r)
	polyline(p, w, col)

func flush(n: CanvasItem) -> void:
	xf = Transform2D.IDENTITY
	has_xf = false
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, pts, cols)
		pts.clear()
		cols.clear()
		idx.clear()
	if not g_idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), g_idx, g_pts, g_cols, g_uvs, PackedInt32Array(), PackedFloat32Array(), fade_texture().get_rid())
		g_pts.clear()
		g_uvs.clear()
		g_cols.clear()
		g_idx.clear()

## A band between two polylines of equal length (fins, membranes), coloured per point.
func band(a: PackedVector2Array, b: PackedVector2Array, ca: PackedColorArray, cb: PackedColorArray) -> void:
	var count := a.size()
	if count < 2: return
	var i := pts.size()
	for j in range(count):
		pts.append(a[j])
		pts.append(b[j])
		cols.append(ca[j])
		cols.append(cb[j])
	for j in range(count - 1):
		var q := i + j * 2
		idx.append(q)
		idx.append(q + 2)
		idx.append(q + 3)
		idx.append(q)
		idx.append(q + 3)
		idx.append(q + 1)

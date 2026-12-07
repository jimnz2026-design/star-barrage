extends RefCounted
## (sf100) Small procedural mesh builders for the hangar's close-up models (kestrel_3d.gd,
## manta_3d.gd): lofts, extruded slabs, cylinders, tori, ellipsoids and patches that hug a loft.
## Everything is built once, when the 3D viewer opens, and freed with it.

## A closed loft along +x through `rings` (each a PackedVector3Array of the same length, going
## round the section), smooth-shaded, with caps at both ends when `caps` is set.
static func loft(rings: Array, caps: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = (rings[0] as PackedVector3Array).size()
	for r in range(rings.size() - 1):
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		for i in range(n):
			var j := (i + 1) % n
			quad(st, a[i], a[j], b[j], b[i])
	if caps:
		for end in [0, rings.size() - 1]:
			var ring: PackedVector3Array = rings[end]
			var c := Vector3.ZERO
			for p in ring: c += p
			c /= float(n)
			for i in range(n):
				var j := (i + 1) % n
				if end == 0: tri(st, c, ring[j], ring[i])
				else: tri(st, c, ring[i], ring[j])
	st.generate_normals()
	return st.commit()

static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

## A quad a-b-c-d (counter-clockwise seen from outside).
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri(st, a, b, c)
	tri(st, a, c, d)

## A ring round the x axis at `x`: a superellipse of half-height `h` and half-width `w` centred at
## height `yc` (exponent `e`: 2 is an ellipse, higher is boxier).
static func section(x: float, yc: float, h: float, w: float, segs: int = 20, e: float = 2.6) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in range(segs):
		var a := TAU * i / segs
		var c := cos(a)
		var s := sin(a)
		var y := signf(c) * pow(absf(c), 2.0 / e) * h
		var z := signf(s) * pow(absf(s), 2.0 / e) * w
		ring.append(Vector3(x, yc + y, z))
	return ring

## A flat polygon (x, y) extruded through z0..z1, flat-shaded.
static func slab(poly: PackedVector2Array, z0: float, z1: float, st: SurfaceTool = null) -> ArrayMesh:
	var own := st == null
	if own:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var idx := Geometry2D.triangulate_polygon(poly)
	for k in range(0, idx.size(), 3):
		var a := poly[idx[k]]
		var b := poly[idx[k + 1]]
		var c := poly[idx[k + 2]]
		tri(st, Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(c.x, c.y, z1))
		tri(st, Vector3(a.x, a.y, z0), Vector3(c.x, c.y, z0), Vector3(b.x, b.y, z0))
	for i in range(poly.size()):
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		quad(st, Vector3(p.x, p.y, z0), Vector3(q.x, q.y, z0), Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1))
	if not own: return null
	st.generate_normals()
	return st.commit()

## A cylinder (or cone) along +x from x0 to x1, radius r0 → r1, centred on (y, z).
static func cyl(x0: float, x1: float, r0: float, r1: float, y: float = 0.0, z: float = 0.0, segs: int = 14, caps: bool = true) -> ArrayMesh:
	return loft([section(x0, y, r0, r0, segs, 2.0), section(x1, y, r1, r1, segs, 2.0)].map(func(r): return _shift_z(r, z)), caps)

static func _shift_z(ring: PackedVector3Array, z: float) -> PackedVector3Array:
	if z == 0.0: return ring
	var out := PackedVector3Array()
	for p in ring: out.append(p + Vector3(0, 0, z))
	return out

## A torus round the y axis (in the x-z plane): ring radius R, tube radius r.
static func torus(R: float, r: float, segs: int = 32, tube: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		for j in range(tube):
			var p := [_tp(R, r, i, j, segs, tube), _tp(R, r, i + 1, j, segs, tube), _tp(R, r, i + 1, j + 1, segs, tube), _tp(R, r, i, j + 1, segs, tube)]
			quad(st, p[0], p[3], p[2], p[1])
	st.generate_normals()
	return st.commit()

static func _tp(R: float, r: float, i: int, j: int, segs: int, tube: int) -> Vector3:
	var a := TAU * i / segs
	var b := TAU * j / tube
	var d := R + r * cos(b)
	return Vector3(cos(a) * d, r * sin(b), sin(a) * d)

## An ellipsoid with radii (rx, ry, rz).
static func ellipsoid(rad: Vector3, segs: int = 18, rings: int = 10) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = segs
	sm.rings = rings
	var arrays := sm.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in range(v.size()):
		v[i] = v[i] * rad
		nn[i] = (nn[i] / rad).normalized()
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nn
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

## A plate that hugs a surface: the polygon (x, y) is triangulated, each point lifted to
## `surface_z.call(x, y) + lift` and a skirt runs down `depth` to the surface; on side `sgn` (+1
## near, -1 far). Smooth inside, so the plate keeps the hull's curve.
static func patch(poly: PackedVector2Array, surface_z: Callable, lift: float, depth: float, sgn: float, st: SurfaceTool) -> void:
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	# Subdivide the outline so the plate bends with the hull.
	var fine := PackedVector2Array()
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var steps := maxi(1, int(a.distance_to(b) / 0.18))
		for k in range(steps): fine.append(a.lerp(b, float(k) / steps))
	var idx := Geometry2D.triangulate_polygon(fine)
	var top := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, sgn * (float(surface_z.call(p.x, p.y)) + lift))
	var low := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, sgn * (float(surface_z.call(p.x, p.y)) + lift - depth))
	for k in range(0, idx.size(), 3):
		var a: Vector2 = fine[idx[k]]
		var b: Vector2 = fine[idx[k + 1]]
		var c: Vector2 = fine[idx[k + 2]]
		if sgn > 0: tri(st, top.call(a), top.call(b), top.call(c))
		else: tri(st, top.call(a), top.call(c), top.call(b))
	for i in range(fine.size()):
		var p: Vector2 = fine[i]
		var q: Vector2 = fine[(i + 1) % fine.size()]
		if sgn > 0: quad(st, low.call(p), low.call(q), top.call(q), top.call(p))
		else: quad(st, low.call(p), top.call(p), top.call(q), low.call(q))

## A mesh instance with a material, added under `parent`.
static func add(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## --- looks --------------------------------------------------------------------------------------
## Unshaded materials that light themselves in view space (a key light from the upper left, a
## cool fill, a highlight and a fresnel rim): no scene lights, no shadows. Double-sided.
const SOLID := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 albedo : source_color = vec3(0.2);
uniform vec3 emit : source_color = vec3(0.0);
uniform float gloss = 40.0;
uniform float spec = 0.5;
uniform vec3 rimc : source_color = vec3(0.35, 0.85, 0.8);
uniform float rim = 0.22;
uniform float flash = 0.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 l = normalize(vec3(-0.45, 0.7, 0.55));
	vec3 f = normalize(vec3(0.6, -0.45, 0.45));
	vec3 col = albedo * (0.17 + 1.0 * max(dot(n, l), 0.0)) + albedo * max(dot(n, f), 0.0) * vec3(0.12, 0.3, 0.36);
	col += vec3(0.85, 1.0, 1.0) * pow(max(dot(n, normalize(l + v)), 0.0), gloss) * spec;
	col += rimc * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0) * rim;
	ALBEDO = col + emit * (1.0 + flash);
}
"""
## Additive light (exhaust, scans, charge, the halo): `glow` along local -x fades (a flame from
## x 0 to -1, with shock diamonds), or a fresnel shell when `shell` is set.
const GLOW := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 col : source_color = vec3(0.2, 0.85, 0.8);
uniform vec3 hot : source_color = vec3(0.85, 1.0, 0.98);
uniform float power = 1.0;
uniform float flame = 1.0;
uniform float shell = 0.0;
uniform float speed = 14.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	if (shell > 0.5) {
		float f = pow(1.0 - edge, 2.5);
		ALBEDO = col * (0.08 + f) * power;
	} else {
		float t = clamp(-lp.x, 0.0, 1.0);
		float a = mix(1.0, pow(1.0 - t, 1.6), flame);
		float diamonds = 0.75 + 0.25 * sin(t * 26.0 - TIME * speed);
		vec3 c = mix(hot, col, smoothstep(0.0, 0.35, t * flame + 0.1));
		ALBEDO = c * a * diamonds * pow(edge, 0.7) * power;
	}
}
"""
## A camera-facing round glow (muzzle flashes, the manta's eye halo): a quad, additive.
const SPOT := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 col : source_color = vec3(0.6, 1.0, 0.95);
uniform float power = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	ALBEDO = col * a * power;
}
"""
static var _shaders := {}
static func _shader(code: String) -> Shader:
	var s: Shader = _shaders.get(code)
	if s == null:
		s = Shader.new()
		s.code = code
		_shaders[code] = s
	return s

static func solid(albedo: Color, gloss: float = 40.0, spec: float = 0.45, emit: Color = Color.BLACK, rim: float = 0.22) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(SOLID)
	m.set_shader_parameter("albedo", albedo)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("emit", emit)
	m.set_shader_parameter("rim", rim)
	return m

static func glow(col: Color, power: float = 1.0, flame: float = 1.0, shell: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(GLOW)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("flame", flame)
	m.set_shader_parameter("shell", 1.0 if shell else 0.0)
	return m

static func spot(col: Color, size: float, power: float = 1.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := ShaderMaterial.new()
	m.shader = _shader(SPOT)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("power", power)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

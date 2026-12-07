extends "res://scripts/view_3d.gd"
## The Colossus in real 3D. The fight logic stays in colossus_rig.gd (its footing, legs, aim,
## hatch and attacks); this renders the machine from that state.
##   - Hard-surface parts (boxes, cylinders and spheres) are merged once, when it is built, into
##     one mesh per moving part: hull, cannon, gatling arm and barrels, pod lids, chest hatch
##     doors, and each leg's thigh, shin and foot. Each frame only their transforms change.
##   - One metal shader paints them all: armour plates with panel seams and rivets, worn paint
##     and rust, hazard stripes, brass hydraulics, dark frame metal, lit by a key light with
##     a specular glint and a rim. Glowing parts (knee actuators, visor, reactor core, missile
##     tubes, hot barrel) are driven by uniforms.
##   - Legs use two-bone IK from the rig (the knees bend toward the ship); the hull crouches,
##     kneels and pitches; the cannon swings and recoils; the gatling barrels spin.
## About 18 meshes in its viewport; no per-frame mesh building.
const Rig = preload("res://scripts/colossus_rig.gd")
## Part materials (vertex colour red channel).
const ARMOR := 0.0
const FRAME := 0.1
const HAZARD := 0.2
const BRASS := 0.3
const GLOWM := 0.4
const ACCENT := 0.5
## Glow channels (vertex colour green channel).
const G_NONE := 0.0
const G_KNEE0 := 0.1
const G_KNEE1 := 0.2
const G_CORE := 0.3
const G_VISOR := 0.4
const G_TUBES := 0.5
const G_HEAT := 0.6

const MECH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 armor_col : source_color = vec3(0.3, 0.32, 0.34);
uniform vec3 accent_col : source_color = vec3(0.5, 0.16, 0.1);
uniform vec3 frame_col : source_color = vec3(0.13, 0.14, 0.15);
uniform vec3 stripe_a : source_color = vec3(0.95, 0.72, 0.12);
uniform vec3 brass_col : source_color = vec3(0.78, 0.6, 0.3);
uniform vec3 knee0_col : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 knee1_col : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 core_col : source_color = vec3(0.4, 0.9, 1.0);
uniform vec3 visor_col : source_color = vec3(1.0, 0.2, 0.15);
uniform vec3 tube_col : source_color = vec3(1.0, 0.5, 0.2);
uniform float knee0 = 1.0;
uniform float knee1 = 1.0;
uniform float core = 0.0;
// 0..1: the core turned to grey stone (while it cannot be hurt).
uniform float stone = 0.0;
uniform float visor = 1.0;
uniform float tubes = 0.0;
uniform float heat = 0.0;
uniform float flash = 0.0;
uniform float tm = 0.0;
varying vec3 n_w;
varying vec3 p_o;
varying vec3 n_o;
varying vec4 vc;
const vec3 L = normalize(vec3(-0.45, 0.75, 0.5));
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void vertex() {
	n_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	p_o = VERTEX;
	n_o = NORMAL;
	vc = COLOR;
}
void fragment() {
	vec3 n = normalize(n_w);
	float mat = vc.r;
	float gid = vc.g;
	// The plane the surface mostly faces, for panel seams, rivets and wear.
	vec3 an = abs(normalize(n_o));
	vec2 q = an.x > an.y && an.x > an.z ? p_o.yz : (an.y > an.z ? p_o.xz : p_o.xy);
	vec2 cell = q / vec2(78.0, 56.0);
	vec2 fc = fract(cell);
	float seam = max(smoothstep(0.018, 0.0, min(fc.x, 1.0 - fc.x)), smoothstep(0.024, 0.0, min(fc.y, 1.0 - fc.y))) * 0.7;
	vec2 rv = fract(cell * vec2(6.0, 1.0)) - 0.5;
	float rivet = smoothstep(0.14, 0.07, length(rv * vec2(1.0, 6.0))) * step(min(fc.y, 1.0 - fc.y), 0.08) * step(0.05, min(fc.x, 1.0 - fc.x));
	float grime = vnoise(q * 0.03) * 0.65 + vnoise(q * 0.09 + 7.0) * 0.35;
	float scratch = smoothstep(0.78, 0.8, vnoise(q * vec2(0.25, 0.08))) * smoothstep(0.4, 0.7, vnoise(q * 0.02 + 3.0));
	vec3 alb = armor_col;
	float spec = 0.35;
	if (mat > 0.05 && mat < 0.15) { alb = frame_col; spec = 0.25; }
	else if (mat > 0.15 && mat < 0.25) {
		// Hazard stripes, worn.
		float s = step(0.5, fract((q.x + q.y) / 22.0));
		alb = mix(vec3(0.07), stripe_a, s);
		spec = 0.3;
	} else if (mat > 0.25 && mat < 0.35) { alb = brass_col; spec = 0.9; }
	else if (mat > 0.35 && mat < 0.45) { alb = vec3(0.05); spec = 0.1; }
	else if (mat > 0.45) { alb = accent_col; spec = 0.4; }
	// Rust and grime pooling, bright scratches through the paint.
	alb *= 0.88 + 0.2 * grime;
	alb = mix(alb, vec3(0.3, 0.15, 0.07), smoothstep(0.7, 0.9, grime) * 0.4 * (step(mat, 0.05) + step(0.45, mat)));
	alb = mix(alb, vec3(0.6, 0.6, 0.58), scratch * 0.3 * step(mat, 0.25));
	alb *= 1.0 - 0.55 * seam;
	alb = mix(alb, vec3(0.55, 0.55, 0.52), rivet * 0.6);
	float ndl = max(dot(n, L), 0.0);
	// A cold key light from the upper left, warm firelight from the battlefield behind and below.
	vec3 col = alb * (0.16 + 1.05 * ndl) * vec3(0.95, 0.97, 1.0);
	col += alb * max(dot(n, normalize(vec3(0.7, -0.35, -0.2))), 0.0) * vec3(0.55, 0.3, 0.16);
	col += vec3(1.0, 0.95, 0.85) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 30.0) * spec * (1.0 - seam);
	col += vec3(1.0, 0.55, 0.25) * pow(1.0 - clamp(abs(n.z), 0.0, 1.0), 3.0) * 0.3 * step(0.0, n.x);
	// Darker low down (grime and shadow from the hull above).
	col *= mix(0.75, 1.0, smoothstep(-120.0, 60.0, p_o.y));
	// Glowing parts.
	vec3 g = vec3(0.0);
	if (gid > 0.05 && gid < 0.15) g = knee0_col * knee0;
	else if (gid > 0.15 && gid < 0.25) g = knee1_col * knee1;
	else if (gid > 0.25 && gid < 0.35) g = mix(core_col * core * (0.8 + 0.2 * sin(tm * 9.0)), vec3(0.34, 0.35, 0.38), stone);
	else if (gid > 0.35 && gid < 0.45) g = visor_col * visor * (0.85 + 0.15 * sin(tm * 3.0));
	else if (gid > 0.45 && gid < 0.55) g = tube_col * tubes;
	else if (gid > 0.55) g = vec3(1.0, 0.35, 0.1) * heat;
	if (gid > 0.05) col = mix(col, g * 1.4, clamp(length(g), 0.0, 1.0));
	col = mix(col, vec3(1.4, 1.35, 1.3), flash * 0.4);
	ALBEDO = col;
}
"""

var rig: RefCounted = null
var mat: ShaderMaterial
var parts := {}
var form := -1
var flash := 0.0
## The additive overlay (beam, blasts, glows), under `top`.
var fire := Node2D.new()
## Parts being built: name -> [pos, nor, col, idx].
var build := {}

func _init() -> void:
	super()
	name = "Colossus3D"
	mat = shader_mat(MECH_SHADER)
	make_parts()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = add
	fire.name = "Fire"
	fire.draw.connect(_draw_fire)
	add_child(fire)
	move_child(fire, top.get_index())

## --- building the parts (once) --------------------------------------------------------------
func add_prim(part: String, arrays: Array, xf: Transform3D, m: float, g: float = 0.0) -> void:
	if not build.has(part): build[part] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var b: Array = build[part]
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var base: int = (b[0] as PackedVector3Array).size()
	var nb := xf.basis.inverse().transposed()
	var c := Color(m, g, 0.0, 1.0)
	for i in range(pos.size()):
		b[0].append(xf * pos[i])
		b[1].append((nb * nor[i]).normalized())
		b[2].append(c)
	for i in idx: b[3].append(base + i)

func box(part: String, at: Vector3, size: Vector3, m: float, g: float = 0.0, rot: Vector3 = Vector3.ZERO) -> void:
	add_prim(part, chamfer_box(size, minf(7.0, minf(size.x, minf(size.y, size.z)) * 0.22)), Transform3D(Basis.from_euler(rot), at), m, g)

## A box with chamfered edges (the bevels catch the light): 6 inset faces, 12 edge strips and
## 8 corner triangles, each with its own normal. (Drawn two-sided, so winding does not matter.)
static func chamfer_box(size: Vector3, c: float) -> Array:
	var h := size * 0.5
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	var quad := func(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, n: Vector3) -> void:
		var i := pos.size()
		pos.append_array(PackedVector3Array([a, b, cc, d]))
		for j in range(4): nor.append(n)
		idx.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))
	var axes := [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]
	for a in range(3):
		var b := (a + 1) % 3
		var d := (a + 2) % 3
		var ea: Vector3 = axes[a]
		var eb: Vector3 = axes[b]
		var ed: Vector3 = axes[d]
		var ha: float = h[a]
		var hb: float = h[b] - c
		var hd: float = h[d] - c
		for sgn in [-1.0, 1.0]:
			# The face across axis a.
			var o: Vector3 = ea * ha * sgn
			quad.call(o - eb * hb - ed * hd, o + eb * hb - ed * hd, o + eb * hb + ed * hd, o - eb * hb + ed * hd, ea * sgn)
		# The four edges running along axis a.
		for sb in [-1.0, 1.0]:
			for sd in [-1.0, 1.0]:
				var l: float = h[a] - c
				var p1: Vector3 = eb * h[b] * sb + ed * (h[d] - c) * sd
				var p2: Vector3 = eb * (h[b] - c) * sb + ed * h[d] * sd
				quad.call(p1 - ea * l, p1 + ea * l, p2 + ea * l, p2 - ea * l, (eb * sb + ed * sd).normalized())
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var i := pos.size()
				pos.append(Vector3(sx * h.x, sy * (h.y - c), sz * (h.z - c)))
				pos.append(Vector3(sx * (h.x - c), sy * h.y, sz * (h.z - c)))
				pos.append(Vector3(sx * (h.x - c), sy * (h.y - c), sz * h.z))
				var n := Vector3(sx, sy, sz).normalized()
				for j in range(3): nor.append(n)
				idx.append_array(PackedInt32Array([i, i + 1, i + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays

## A cylinder along `axis` (x, y or z) centred at `at`.
func cyl(part: String, at: Vector3, r: float, length: float, axis: String, m: float, g: float = 0.0, r2: float = -1.0, seg: int = 16) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r if r2 < 0.0 else r2
	cm.height = length
	cm.radial_segments = seg
	cm.rings = 1
	var b := Basis.IDENTITY
	if axis == "x": b = Basis(Vector3(0, 0, 1), PI * 0.5)
	elif axis == "z": b = Basis(Vector3(1, 0, 0), PI * 0.5)
	add_prim(part, cm.get_mesh_arrays(), Transform3D(b, at), m, g)

func ball(part: String, at: Vector3, r: float, m: float, g: float = 0.0) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	add_prim(part, sm.get_mesh_arrays(), Transform3D(Basis.IDENTITY, at), m, g)

func make_parts() -> void:
	var th: float = Rig.THIGH
	var sh: float = Rig.SHIN
	# --- the hull (origin at the pelvis) ---
	box("hull", Vector3(0, 10, 0), Vector3(96, 52, 150), FRAME)
	cyl("hull", Vector3(0, 48, 0), 42, 40, "y", FRAME)
	# A wedge of armour: the main block, a sloped glacis over the chest, a chin plate below it,
	# a raised spine and an engine block at the back.
	box("hull", Vector3(14, 120, 0), Vector3(176, 108, 160), ARMOR)
	box("hull", Vector3(-58, 166, 0), Vector3(100, 20, 150), ARMOR, 0.0, Vector3(0, 0, 0.42))
	box("hull", Vector3(-70, 70, 0), Vector3(70, 20, 140), ARMOR, 0.0, Vector3(0, 0, -0.5))
	box("hull", Vector3(34, 182, 0), Vector3(120, 18, 40), ACCENT)
	box("hull", Vector3(108, 128, 0), Vector3(40, 90, 130), FRAME)
	for s in [1.0, -1.0]:
		box("hull", Vector3(-92, 110, 52 * s), Vector3(26, 90, 56), ARMOR, 0.0, Vector3(0, 0, -0.18))
		box("hull", Vector3(4, 22, 86 * s), Vector3(76, 56, 12), ARMOR)
		box("hull", Vector3(4, 46, 93 * s), Vector3(60, 8, 4), HAZARD)
		box("hull", Vector3(30, 150, 82 * s), Vector3(96, 30, 8), ACCENT)
	box("hull", Vector3(-86, 80, 0), Vector3(22, 70, 44), FRAME)
	ball("hull", Rig.CORE_M - Vector3(8, Rig.HIP_Y, 0), 24, GLOWM, G_CORE)
	# The head, sunk between the shoulders, with a V visor.
	box("hull", Vector3(-104, 150, 0), Vector3(58, 40, 70), ARMOR)
	box("hull", Vector3(-100, 172, 0), Vector3(46, 8, 54), ACCENT)
	for s in [1.0, -1.0]:
		box("hull", Vector3(-134, 150 + 3 * s, 16 * s), Vector3(5, 10, 34), GLOWM, G_VISOR, Vector3(0.35 * s, 0, 0))
	box("hull", Vector3(-124, 132, 0), Vector3(22, 12, 50), FRAME)
	# The cannon's shoulder turret, the missile pods and their tubes, exhaust stacks.
	cyl("hull", Rig.CANNON_PIVOT - Vector3(8, Rig.HIP_Y, 0), 40, 44, "z", FRAME)
	cyl("hull", Rig.CANNON_PIVOT - Vector3(8, Rig.HIP_Y, 0) + Vector3(0, 0, 24), 30, 6, "z", ACCENT)
	for pod in Rig.POD_M:
		var pc: Vector3 = (pod as Vector3) - Vector3(8, Rig.HIP_Y, 0)
		box("hull", pc, Vector3(64, 50, 68), ARMOR)
		box("hull", pc + Vector3(-33, 0, 0), Vector3(4, 36, 60), HAZARD)
		box("hull", pc + Vector3(0, -30, 0), Vector3(58, 10, 60), FRAME)
		for i in range(3):
			for j in range(2):
				cyl("hull", pc + Vector3(-18 + i * 18, 26, -14 + j * 28), 7, 4, "y", GLOWM, G_TUBES, -1.0, 10)
	for s in [1.0, -1.0]:
		cyl("hull", Vector3(122, 206, 22 * s), 10, 70, "y", FRAME)
		cyl("hull", Vector3(122, 243, 22 * s), 12, 6, "y", ACCENT)
	# The gatling arm's shoulder under a big pauldron.
	cyl("hull", Rig.GUN_PIVOT - Vector3(8, Rig.HIP_Y, 0), 28, 30, "z", FRAME)
	box("hull", Rig.GUN_PIVOT - Vector3(8, Rig.HIP_Y, 0) + Vector3(0, 30, -8), Vector3(90, 22, 50), ACCENT, 0.0, Vector3(0.3, 0, 0.12))
	box("hull", Rig.GUN_PIVOT - Vector3(8, Rig.HIP_Y, 0) + Vector3(-40, 22, -8), Vector3(8, 18, 50), HAZARD, 0.0, Vector3(0.3, 0, 0.12))
	cyl("hull", Vector3(-40, 206, -36), 2.5, 70, "y", FRAME)
	# --- the chest hatch doors (origin at each hinge) ---
	for s in [1.0, -1.0]:
		var part := "hatch0" if s > 0.0 else "hatch1"
		box(part, Vector3(-4, 0, -22 * s), Vector3(10, 74, 46), ACCENT)
		box(part, Vector3(-10, 0, -40 * s), Vector3(4, 60, 8), HAZARD)
	# --- the cannon (origin at its pivot, barrel along -x) ---
	box("cannon", Vector3(-6, 0, 0), Vector3(84, 44, 44), ARMOR)
	box("cannon", Vector3(-6, 24, 0), Vector3(70, 6, 36), ACCENT)
	cyl("cannon", Vector3(-125, 0, 0), 11, 250, "x", FRAME)
	cyl("cannon", Vector3(-95, 0, 0), 17, 100, "x", ARMOR)
	cyl("cannon", Vector3(-150, 0, 0), 18, 10, "x", HAZARD)
	box("cannon", Vector3(-244, 0, 0), Vector3(28, 28, 28), FRAME)
	cyl("cannon", Vector3(-205, 0, 0), 12, 70, "x", GLOWM, G_HEAT)
	cyl("cannon", Vector3(-40, -26, 0), 5, 70, "x", BRASS)
	# --- the gatling arm (origin at its shoulder, pointing along -x) ---
	box("gun", Vector3(-40, 0, 0), Vector3(84, 36, 36), ARMOR)
	cyl("gun", Vector3(-92, 0, 0), 22, 40, "x", FRAME)
	cyl("gun", Vector3(-40, 22, 0), 4, 60, "x", BRASS)
	cyl("gun", Vector3(-72, 0, 0), 23, 6, "x", HAZARD)
	cyl("barrels", Vector3(-20, 0, 0), 8, 44, "x", FRAME)
	for i in range(6):
		var a := i * TAU / 6.0
		cyl("barrels", Vector3(-30, cos(a) * 11.0, sin(a) * 11.0), 3.6, 60, "x", FRAME, 0.0, -1.0, 8)
	# --- the pod lids (origin at their back hinge) ---
	for i in range(2):
		box("lid%d" % i, Vector3(-32, 3, 0), Vector3(64, 6, 70), ACCENT)
	# --- the legs (thigh from the hip, shin from the knee: both along -y; foot from the ankle) ---
	for leg in range(2):
		var kg := G_KNEE0 if leg == 0 else G_KNEE1
		var tp := "thigh%d" % leg
		ball(tp, Vector3.ZERO, 30, FRAME)
		box(tp, Vector3(0, -th * 0.5, 0), Vector3(50, th * 0.95, 46), ARMOR)
		box(tp, Vector3(-26, -th * 0.4, 0), Vector3(10, th * 0.55, 42), ACCENT)
		cyl(tp, Vector3(24, -th * 0.5, 0), 6, th * 0.8, "y", BRASS)
		var sp := "shin%d" % leg
		cyl(sp, Vector3.ZERO, 27, 58, "z", FRAME)
		cyl(sp, Vector3(-26, 0, 0), 17, 10, "x", GLOWM, kg)
		cyl(sp, Vector3(-21, 0, 0), 21, 5, "x", FRAME)
		box(sp, Vector3(0, -sh * 0.5, 0), Vector3(40, sh, 40), ARMOR)
		box(sp, Vector3(-25, -sh * 0.45, 0), Vector3(10, sh * 0.6, 46), ACCENT)
		box(sp, Vector3(-31, -sh * 0.2, 0), Vector3(3, 10, 40), HAZARD)
		cyl(sp, Vector3(20, -sh * 0.5, 0), 5, sh * 0.8, "y", BRASS)
		ball(sp, Vector3(0, -sh, 0), 19, FRAME)
		var fp := "foot%d" % leg
		box(fp, Vector3(-10, -12, 0), Vector3(96, 24, 62), FRAME)
		box(fp, Vector3(-4, 4, 0), Vector3(50, 16, 44), ARMOR)
		for t in range(3):
			box(fp, Vector3(-72, -14, -22 + t * 22), Vector3(44, 16, 16), ARMOR, 0.0, Vector3(0, 0, 0.15))
		box(fp, Vector3(46, -14, 0), Vector3(30, 14, 22), ARMOR)
	for name_ in build:
		var b: Array = build[name_]
		var mesh := ArrayMesh.new()
		set_surface(mesh, b[0], b[3], b[1], PackedVector2Array(), b[2])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		vp.add_child(mi)
		parts[name_] = mi
	build.clear()

func _process(_delta: float) -> void:
	var e := get_parent()
	if e == null or e.get("colossus") == null: return
	rig = e.colossus
	flash = 1.0 if e.flash > 0.0 else 0.0
	sync()
	queue_redraw()
	top.queue_redraw()
	fire.queue_redraw()

func _draw_top() -> void:
	if rig != null: Rig.draw_top(top, rig)

func _draw_fire() -> void:
	if rig != null: Rig.draw_glow(fire, rig)

## --- posing it from the rig's state -------------------------------------------------------------
## A bone frame whose local -y runs from `a` to `b` (z stays the side axis).
static func along(a: Vector3, b: Vector3) -> Basis:
	var y := (a - b).normalized()
	var z := Vector3(0, 0, 1)
	var x := y.cross(z).normalized()
	return Basis(x, y, x.cross(y))

func sync() -> void:
	if form != rig.form:
		form = rig.form
		if form == 1:
			mat.set_shader_parameter("armor_col", Color(0.2, 0.19, 0.2))
			mat.set_shader_parameter("accent_col", Color(0.55, 0.08, 0.06))
			mat.set_shader_parameter("stripe_a", Color(0.9, 0.2, 0.12))
			mat.set_shader_parameter("core_col", Color(1.0, 0.35, 0.2))
			mat.set_shader_parameter("visor_col", Color(1.0, 0.1, 0.1))
		else:
			mat.set_shader_parameter("armor_col", Color(0.3, 0.32, 0.34))
			mat.set_shader_parameter("accent_col", Color(0.5, 0.16, 0.1))
			mat.set_shader_parameter("stripe_a", Color(0.95, 0.72, 0.12))
			mat.set_shader_parameter("core_col", Color(0.4, 0.9, 1.0))
			mat.set_shader_parameter("visor_col", Color(1.0, 0.25, 0.15))
	mat.set_shader_parameter("tm", rig.clock)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("core", rig.hatch)
	mat.set_shader_parameter("stone", rig.stone)
	mat.set_shader_parameter("visor", rig.visor)
	mat.set_shader_parameter("tubes", rig.pods)
	mat.set_shader_parameter("heat", rig.heat)
	for leg in range(2):
		var hp: float = rig.knee_hp[leg] / rig.knee_max
		var c := Color(1.0, 0.6, 0.2).lerp(Color(1.0, 0.15, 0.1), 1.0 - hp)
		if rig.knee_crack[leg] > 0.0: c = Color(1.0, 1.0, 0.8)
		mat.set_shader_parameter("knee%d_col" % leg, c if hp > 0.0 else Color(0.2, 0.05, 0.02))
		mat.set_shader_parameter("knee%d" % leg, (0.7 + 0.3 * sin(rig.clock * 6.0 + leg) if hp > 0.0 else 0.3) * rig.knee_lit)
	var root := Transform3D(rig.basis, Vector3(rig.pos.x, -(rig.pos.y - rig.lift), 0.0))
	var pelvis := Vector3(8.0 + rig.sway * 6.0, Rig.HIP_Y - rig.crouch * 70.0 - rig.kneel * 92.0, 0.0)
	var hull := root * Transform3D(Basis(Vector3(1, 0, 0), rig.sway * 0.03), pelvis)
	parts.hull.transform = hull
	var off := Vector3(8, Rig.HIP_Y, 0)
	# The chest hatch swings open on hinges either side of the reactor.
	for i in range(2):
		var s := 1.0 if i == 0 else -1.0
		var hinge := Rig.CORE_M - off + Vector3(-14, 0, 44 * s)
		parts["hatch%d" % i].transform = hull * Transform3D(Basis(Vector3(0, 1, 0), -s * rig.hatch * 1.35), hinge)
	# The cannon swings (elevation) and recoils.
	var cp := Rig.CANNON_PIVOT - off
	parts.cannon.transform = hull * Transform3D(Basis(Vector3(0, 0, 1), -rig.cannon_aim), cp) * Transform3D(Basis.IDENTITY, Vector3(rig.recoil * 30.0, 0, 0))
	var gp := Rig.GUN_PIVOT - off
	var gun := hull * Transform3D(Basis(Vector3(0, 0, 1), -rig.gun_aim), gp)
	parts.gun.transform = gun
	parts.barrels.transform = gun * Transform3D(Basis(Vector3(1, 0, 0), rig.gun_spin), Vector3(-110, 0, 0))
	for i in range(2):
		var pod: Vector3 = Rig.POD_M[i]
		var hinge2 := pod - off + Vector3(32, 26, 0)
		parts["lid%d" % i].transform = hull * Transform3D(Basis(Vector3(0, 0, 1), -rig.pods * 1.3), hinge2)
	# The legs, from the rig's IK (hip → knee → ankle), the feet level on the ground.
	for leg in range(2):
		var h: Vector3 = rig.hip_m(leg)
		var kn: Vector3 = rig.knee_m(leg)
		var an: Vector3 = rig.ankle_m(leg)
		parts["thigh%d" % leg].transform = root * Transform3D(along(h, kn), h)
		parts["shin%d" % leg].transform = root * Transform3D(along(kn, an), kn)
		parts["foot%d" % leg].transform = root * Transform3D(Basis.IDENTITY, an)
	for mi in parts.values(): mi.visible = rig.lift < 1100.0

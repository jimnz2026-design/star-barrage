extends "res://scripts/view_3d.gd"
## The Phoenix in real 3D. The fight logic stays in phoenix_rig.gd (its pose, wing angles, trail
## and attacks); this renders the bird from that state:
##   - its body, head and lower beak: sculpted meshes (scratchpad w10/bird3d.py) with fierce
##     brows, a hooked beak, fluffy thighs and curled talons; plumage scallops are drawn on them in
##     the shader, crimson on its back to gold on its breast; its heart glows through its breast;
##   - its wings: built each frame from about 110 feathers (primaries, secondaries and two rows of
##     coverts) on a two-jointed wing that flaps, folds, sweeps and lags at the wrist;
##   - its tail: a fan of feathers and three long streamers that flow along the path it has flown,
##     each ending in a flame-eyed plume; a crest of feathers sways on its head;
##   - fire: every feather burns away at its tip (a moving, glowing burn edge), and flames lick up
##     from its wing tips, crest and tail (additive, animated in the shader);
##   - ember eyes. When it is reborn it burns into being (the meshes dissolve in).
## Four meshes are rebuilt each frame (about 1,300 vertices); the rest only move.
const Rig = preload("res://scripts/phoenix_rig.gd")
const BODY = preload("res://assets/phx-body.res")
const HEAD = preload("res://assets/phx-head.res")
const JAW = preload("res://assets/phx-jaw.res")
const JAW_HINGE := Vector3(16.0, -4.0, 0.0)
const EYE_AT := Vector3(18.0, 8.0, 12.2)
const EYE_R := 4.0
const PRIMARY_LEN := [168.0, 186.0, 190.0, 182.0, 170.0, 156.0, 144.0, 134.0, 126.0, 120.0]
## Plumage by form: back, breast, feather root, feather mid, feather tip, fire.
const COLOURS := [
	[Color(0.62, 0.07, 0.04), Color(1.0, 0.62, 0.16), Color(0.45, 0.03, 0.03), Color(0.95, 0.24, 0.05), Color(1.0, 0.78, 0.2), Color(1.0, 0.5, 0.1)],
	[Color(0.95, 0.62, 0.16), Color(1.0, 0.93, 0.7), Color(0.72, 0.36, 0.1), Color(1.0, 0.8, 0.35), Color(0.85, 0.95, 1.0), Color(0.45, 0.7, 1.0)],
]

const FIRE_LIGHT := """
const vec3 L = normalize(vec3(-0.3, 0.75, 0.6));
float hash1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), u.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm2(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1 + 7.3) * 0.3 + vnoise(p * 4.3 + 3.1) * 0.15; }
vec3 lit(vec3 alb, vec3 n, float emis, vec3 fire, float rim) {
	float ndl = max(dot(n, L), 0.0);
	vec3 col = alb * (0.42 + 0.8 * ndl) + alb * emis;
	col += fire * pow(1.0 - clamp(abs(n.z), 0.0, 1.0), 2.5) * rim;
	col += vec3(1.0, 0.9, 0.7) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 24.0) * 0.25;
	return col;
}
"""
const BODY_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 back_col : source_color;
uniform vec3 breast_col : source_color;
uniform vec3 fire_col : source_color;
uniform vec3 gold_col : source_color = vec3(1.0, 0.84, 0.42);
uniform vec2 heart_w = vec2(0.0);
uniform float heart_r = 26.0;
uniform float heart = 0.0;
// 0..1: the heart turned to grey stone (while it cannot be hurt).
uniform float stone = 0.0;
uniform float heat = 0.0;
uniform float flash = 0.0;
uniform float appear = 1.0;
uniform float tm = 0.0;
uniform float plume_k = 1.0;
uniform float tip_x = 999.0;
varying vec3 n_w;
varying vec3 p_o;
varying vec3 p_w;
varying vec4 vc;
%s
void vertex() {
	n_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	p_o = VERTEX;
	p_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = COLOR;
}
void fragment() {
	if (appear < 1.0 && fbm2(p_o.xy * 0.06 + p_o.z * 0.03) > appear * 1.15 - 0.05) discard;
	vec3 n = normalize(n_w);
	// Plumage scallops pointing back along the body (seen from the side and from above).
	vec2 q = vec2(p_o.x / 6.5, (p_o.y + p_o.z * 0.5) / 4.2) * plume_k;
	float rowi = floor(q.y);
	q.x += 0.5 * mod(rowi, 2.0);
	float d = length(vec2(fract(q.x) * 0.85, (fract(q.y) - 0.5) * 1.9));
	float edge = smoothstep(0.62, 0.95, d);
	float plume = 1.0 - step(0.25, vc.g);
	vec3 alb = mix(back_col, breast_col, vc.r);
	alb *= 1.0 - 0.22 * edge * plume;
	alb += fire_col * (1.0 - smoothstep(0.0, 0.35, fract(q.x))) * 0.18 * plume;
	alb = mix(alb, gold_col * mix(1.0, 0.55, smoothstep(tip_x, tip_x + 16.0, p_o.x)), step(0.75, vc.g));
	alb = mix(alb, vec3(0.12, 0.05, 0.04), step(0.25, vc.g) * (1.0 - step(0.75, vc.g)));
	vec3 col = lit(alb * vc.b, n, 0.25 + 0.3 * heat, fire_col, 0.9);
	// The heart, white-hot through its breast.
	float hd = length(p_w.xy - heart_w) / heart_r;
	float beat = 0.8 + 0.2 * sin(tm * 10.0);
	float h = exp(-hd * hd * 2.6) * heart * smoothstep(-0.2, 0.4, n.z);
	// Veins of fire spreading from it.
	float vein = 0.0;
	if (heart > 0.01 && hd < 3.0) vein = smoothstep(0.1, 0.0, abs(fbm2(p_o.xy * 0.12 + tm * 0.2) - 0.5)) * exp(-hd * hd * 0.5) * heart * (1.0 - stone);
	col = mix(col, mix(vec3(1.25, 1.1, 0.8) * beat, vec3(0.5, 0.51, 0.54) * (0.7 + 0.4 * max(n.z, 0.0)), stone), clamp(h * 1.3, 0.0, 1.0));
	col += fire_col * vein * 0.9 * beat;
	if (appear < 1.0) col += fire_col * 2.0 * smoothstep(appear * 1.15 - 0.2, appear * 1.15 - 0.05, fbm2(p_o.xy * 0.06 + p_o.z * 0.03));
	col = mix(col, vec3(1.4, 1.3, 1.2), flash * 0.45);
	ALBEDO = col;
}
"""
const FEATHER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 root_col : source_color;
uniform vec3 mid_col : source_color;
uniform vec3 tip_col : source_color;
uniform vec3 fire_col : source_color;
uniform float heat = 0.0;
uniform float flash = 0.0;
uniform float appear = 1.0;
uniform float tm = 0.0;
varying vec3 n_w;
varying vec4 vc;
%s
void vertex() {
	n_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR;
}
void fragment() {
	float x = UV.x;
	float y = UV.y;
	float seed = vc.g * 37.0;
	float streamer = step(0.5, vc.b);
	// The vane's outline: broad, rounding to its tip; a streamer is a bare shaft ending in a plume.
	float w = 0.42 + 0.58 * smoothstep(0.0, 0.18, y);
	w *= sqrt(clamp(1.0 - pow(max(y - 0.72, 0.0) / 0.28, 2.0), 0.0, 1.0));
	float sw = mix(0.2, 1.0, smoothstep(0.62, 0.78, y)) * sqrt(clamp(1.0 - pow(max(y - 0.86, 0.0) / 0.14, 2.0), 0.0, 1.0));
	w = mix(w, sw, streamer);
	if (abs(x) > w) discard;
	// Its tip burns away: a flickering edge that eats down the feather, glowing where it burns.
	float n = fbm2(vec2(x * 2.0 + seed, y * 5.0 - tm * 2.2 + seed));
	float burn = y + (n - 0.5) * 0.3 - (0.95 - 0.1 * heat - 0.04 * vc.r);
	if (burn > 0.0) discard;
	if (appear < 1.0 && fbm2(vec2(x * 3.0 + seed, y * 6.0)) > appear * 1.15 - 0.05) discard;
	vec3 n0 = normalize(n_w);
	if (!FRONT_FACING) n0 = -n0;
	float t = clamp(y * (0.8 + 0.4 * vc.r), 0.0, 1.0);
	vec3 alb = mix(root_col, mid_col, smoothstep(0.0, 0.55, t));
	alb = mix(alb, tip_col, smoothstep(0.5, 1.0, t));
	// Coverts are brighter and more golden.
	alb = mix(alb, tip_col, (1.0 - vc.r) * 0.35);
	// The shaft, and barbs raking out from it.
	float shaft = smoothstep(0.07, 0.02, abs(x)) * (1.0 - streamer * smoothstep(0.7, 0.8, y) * 0.0);
	float barbs = 0.5 + 0.5 * sin((y * 42.0 - abs(x) * 16.0) + seed);
	alb *= 0.82 + 0.25 * barbs;
	alb = mix(alb, tip_col * 1.1, shaft * 0.6);
	// A dark edge along the vane.
	alb *= 1.0 - 0.3 * smoothstep(w * 0.75, w, abs(x));
	// The streamer's flame-eye.
	if (streamer > 0.5) {
		float e = length(vec2(x * 1.3, (y - 0.9) * 5.0));
		alb = mix(alb, fire_col * 1.2, smoothstep(0.55, 0.35, e));
		alb = mix(alb, vec3(0.08, 0.02, 0.02), smoothstep(0.3, 0.2, e));
		alb = mix(alb, vec3(1.2, 1.1, 0.8), smoothstep(0.14, 0.05, e));
	}
	vec3 col = lit(alb, n0, 0.18 + 0.5 * smoothstep(0.5, 1.0, y) + 0.2 * heat, fire_col, 0.4);
	// Glowing burn edge.
	col += fire_col * 1.3 * smoothstep(-0.14, 0.0, burn);
	col += vec3(1.0, 0.75, 0.35) * 0.7 * smoothstep(-0.04, 0.0, burn);
	if (appear < 1.0) col += fire_col * 1.5 * smoothstep(appear * 1.15 - 0.2, appear * 1.15 - 0.05, fbm2(vec2(x * 3.0 + seed, y * 6.0)));
	col = mix(col, vec3(1.4, 1.3, 1.2), flash * 0.45);
	ALBEDO = col;
}
"""
const FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 hot_col : source_color = vec3(1.0, 0.95, 0.7);
uniform vec3 fire_col : source_color;
uniform vec3 cool_col : source_color = vec3(0.8, 0.12, 0.02);
uniform float tm = 0.0;
uniform float appear = 1.0;
varying vec4 vc;
%s
void vertex() { vc = COLOR; }
void fragment() {
	float seed = vc.g * 50.0;
	float y = UV.y;
	float n = fbm2(vec2(UV.x * 1.6 + seed, y * 2.4 - tm * 3.2 + seed));
	float x = UV.x + (n - 0.5) * 0.9 * y;
	float width = (1.0 - y) * (0.7 + 0.5 * n) + 0.05;
	float body = smoothstep(width, width * 0.25, abs(x)) * smoothstep(0.0, 0.08, y);
	float core = smoothstep(0.55, 0.0, y + abs(x) * 1.4 - n * 0.3);
	float f = body * (0.35 + 0.65 * smoothstep(1.0, 0.2, y + (n - 0.5) * 0.5));
	vec3 c = mix(cool_col, fire_col, smoothstep(0.1, 0.6, f));
	c = mix(c, hot_col, core);
	float a = clamp(f * vc.a * appear, 0.0, 1.0);
	ALBEDO = c * a * 1.4;
	ALPHA = a;
}
"""
const EYE_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 iris : source_color;
uniform float side = 1.0;
varying vec3 d_o;
void vertex() { d_o = normalize(VERTEX); }
void fragment() {
	vec3 d = d_o * vec3(1.0, 1.0, side);
	float front = clamp(d.z, 0.0, 1.0);
	// A fiery iris, brightest round the pupil, and a slit pupil.
	float r = length(d.xy);
	vec3 col = mix(iris * 1.6, iris * 0.5, smoothstep(0.1, 0.8, r));
	float slit = smoothstep(0.16, 0.08, abs(d.x - 0.05)) * smoothstep(0.75, 0.5, abs(d.y));
	col = mix(col, vec3(0.03, 0.0, 0.0), slit * smoothstep(0.3, 0.6, front));
	col *= mix(0.2, 1.0, smoothstep(0.1, 0.5, front));
	col += vec3(1.0) * smoothstep(0.95, 0.99, dot(d, normalize(vec3(-0.35, 0.5, 0.8))));
	ALBEDO = col;
}
"""

var rig: RefCounted = null
var body := MeshInstance3D.new()
var head := MeshInstance3D.new()
var jaw := MeshInstance3D.new()
var feathers := MeshInstance3D.new()
var streamers := MeshInstance3D.new()
var flames := MeshInstance3D.new()
var eyes: Array = []
var mats := {}
var feather_mesh := ArrayMesh.new()
var streamer_mesh := ArrayMesh.new()
var flame_mesh := ArrayMesh.new()
var form := -1
var flash := 0.0
## The additive overlay (its fires in the world, embers, the heart's halo), under `top`.
var fire := Node2D.new()
## Feather geometry being built this frame (model space).
var f_pos := PackedVector3Array()
var f_nor := PackedVector3Array()
var f_uv := PackedVector2Array()
var f_col := PackedColorArray()
var f_idx := PackedInt32Array()
## Flame anchors this frame: [model point, size, seed].
var flame_at: Array = []

func _init() -> void:
	super()
	name = "Phoenix3D"
	for mi in [streamers, body, head, jaw, feathers, flames]:
		vp.add_child(mi)
	body.mesh = BODY
	head.mesh = HEAD
	jaw.mesh = JAW
	feathers.mesh = feather_mesh
	streamers.mesh = streamer_mesh
	flames.mesh = flame_mesh
	mats.body = shader_mat(BODY_SHADER % FIRE_LIGHT)
	mats.head = shader_mat(BODY_SHADER % FIRE_LIGHT)
	mats.head.set_shader_parameter("plume_k", 2.2)
	mats.head.set_shader_parameter("tip_x", 44.0)
	mats.feather = shader_mat(FEATHER_SHADER % FIRE_LIGHT)
	mats.flame = shader_mat(FLAME_SHADER % FIRE_LIGHT)
	body.material_override = mats.body
	head.material_override = mats.head
	jaw.material_override = mats.head
	feathers.material_override = mats.feather
	streamers.material_override = mats.feather
	flames.material_override = mats.flame
	for side in [1.0, -1.0]:
		var e := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = EYE_R
		sphere.height = EYE_R * 2.0
		sphere.radial_segments = 16
		sphere.rings = 8
		e.mesh = sphere
		var m := shader_mat(EYE_SHADER)
		m.set_shader_parameter("side", side)
		e.material_override = m
		vp.add_child(e)
		eyes.append(e)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = add
	fire.name = "Fire"
	fire.draw.connect(_draw_fire)
	add_child(fire)
	move_child(fire, top.get_index())

func _process(_delta: float) -> void:
	var e := get_parent()
	if e == null or e.get("phoenix") == null: return
	rig = e.phoenix
	flash = 1.0 if e.flash > 0.0 else 0.0
	sync()
	queue_redraw()
	top.queue_redraw()
	fire.queue_redraw()

func _draw_top() -> void:
	if rig != null: Rig.draw_top(top, rig)

func _draw_fire() -> void:
	if rig != null: Rig.draw_glow(fire, rig)

## --- building the bird from the rig's state -------------------------------------------------
func sync() -> void:
	if form != rig.form:
		form = rig.form
		var c: Array = COLOURS[form]
		for key in ["body", "head"]:
			mats[key].set_shader_parameter("back_col", c[0])
			mats[key].set_shader_parameter("breast_col", c[1])
			mats[key].set_shader_parameter("fire_col", c[5])
		mats.feather.set_shader_parameter("root_col", c[2])
		mats.feather.set_shader_parameter("mid_col", c[3])
		mats.feather.set_shader_parameter("tip_col", c[4])
		mats.feather.set_shader_parameter("fire_col", c[5])
		mats.flame.set_shader_parameter("fire_col", c[5])
		mats.flame.set_shader_parameter("hot_col", Color(1.0, 0.95, 0.7) if form == 0 else Color(0.9, 0.97, 1.0))
		mats.flame.set_shader_parameter("cool_col", Color(0.8, 0.12, 0.02) if form == 0 else Color(0.25, 0.25, 0.9))
		for eye in eyes: eye.material_override.set_shader_parameter("iris", Color(1.0, 0.55, 0.1) if form == 0 else Color(0.45, 0.75, 1.0))
	var t: float = rig.clock
	var appear: float = rig.shown if rig.phase == "reform" else 1.0
	for key in ["body", "head", "feather", "flame"]:
		mats[key].set_shader_parameter("tm", t)
		mats[key].set_shader_parameter("appear", appear)
	for key in ["body", "head", "feather"]:
		mats[key].set_shader_parameter("flash", flash)
		mats[key].set_shader_parameter("heat", rig.heat)
	var hp: Vector2 = rig.heart_point()
	mats.body.set_shader_parameter("heart_w", Vector2(hp.x, -hp.y))
	mats.body.set_shader_parameter("heart_r", 26.0 * rig.k)
	mats.body.set_shader_parameter("heart", rig.heart)
	mats.body.set_shader_parameter("stone", rig.stone)
	var vis: bool = rig.shown > 0.01
	for mi in [body, head, jaw, feathers, streamers, flames]: mi.visible = vis
	var xf := Transform3D(rig.basis, Vector3(rig.pos.x, -rig.pos.y, 0.0))
	body.transform = xf
	var hx := head_local()
	head.transform = xf * hx
	var jx := Transform3D(Basis.IDENTITY, JAW_HINGE) * Transform3D(Basis(Vector3(0, 0, 1), -rig.beak * 0.55), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -JAW_HINGE)
	jaw.transform = xf * hx * jx
	for i in range(2):
		var s := 1.0 if i == 0 else -1.0
		eyes[i].transform = xf * hx * Transform3D(Basis.IDENTITY, Vector3(EYE_AT.x, EYE_AT.y, EYE_AT.z * s))
		eyes[i].visible = vis
	f_pos.clear()
	f_nor.clear()
	f_uv.clear()
	f_col.clear()
	f_idx.clear()
	flame_at.clear()
	build_wings()
	build_tail_fan()
	build_crest(hx)
	commit(feather_mesh)
	feathers.transform = xf
	build_streamers()
	build_flames(xf)

## The head on its neck: it tips up and down a little as it flaps and screeches.
func head_local() -> Transform3D:
	var tip: float = rig.head_aim + 0.06 * sin(rig.flap + 0.6) - 0.25 * rig.beak * float(rig.phase in ["screech", "pillars_tell", "pillars"])
	return Transform3D(Basis(Vector3(0, 0, 1), tip), Rig.HEAD_M)

func commit(mesh: ArrayMesh) -> void:
	set_surface(mesh, f_pos, f_idx, f_nor, f_uv, f_col)
	f_pos.clear()
	f_nor.clear()
	f_uv.clear()
	f_col.clear()
	f_idx.clear()

## One feather: a tapered, drooping quad strip (4 rows) from `root` along `dir` in a plane.
## The plane `pl` is [origin, u axis, v axis] (model space): a feather-2D point p lands at
## origin + u * p.x + v * p.y.
func feather(pl: Array, root: Vector2, dir: Vector2, length: float, width: float, normal: Vector3, droop: float, lift: float, kind: float, seed: float) -> void:
	var o: Vector3 = pl[0]
	var au: Vector3 = pl[1]
	var av: Vector3 = pl[2]
	var side := dir.orthogonal() * width
	var base := f_pos.size()
	var col := Color(kind, seed, 0.0, 1.0)
	for r in range(4):
		var y := r / 3.0
		var c2: Vector2 = root + dir * (length * y)
		var mid: Vector3 = o + au * c2.x + av * c2.y + normal * (lift - droop * length * y * y)
		var off: Vector3 = au * side.x + av * side.y
		f_pos.append(mid - off)
		f_pos.append(mid + off)
		f_nor.append(normal)
		f_nor.append(normal)
		f_uv.append(Vector2(-1.05, y))
		f_uv.append(Vector2(1.05, y))
		f_col.append(col)
		f_col.append(col)
	for r in range(3):
		var q := base + r * 2
		f_idx.append(q)
		f_idx.append(q + 2)
		f_idx.append(q + 3)
		f_idx.append(q)
		f_idx.append(q + 3)
		f_idx.append(q + 1)

static func on_plane(pl: Array, p: Vector2) -> Vector3:
	return (pl[0] as Vector3) + (pl[1] as Vector3) * p.x + (pl[2] as Vector3) * p.y

func build_wings() -> void:
	var lay: Array = rig.wing_layout()
	var elbow: Vector2 = lay[0]
	var wrist: Vector2 = lay[1]
	var hand: Vector2 = lay[2]
	var uw := wrist.x
	var sp: float = rig.spread
	var wk: float = Rig.WING_K
	var th: float = rig.theta
	var thh: float = rig.theta_hand
	for s in [1.0, -1.0]:
		var sh := Vector3(Rig.SHOULDER.x, Rig.SHOULDER.y, Rig.SHOULDER.z * s)
		var o1 := Vector3(0.0, sin(th), s * cos(th))
		var o2 := Vector3(0.0, sin(thh), s * cos(thh))
		var arm: Array = [sh, o1, Vector3(1, 0, 0)]
		var handf: Array = [sh + (o1 - o2) * uw, o2, Vector3(1, 0, 0)]
		var dors_arm := Vector3(0.0, cos(th), -s * sin(th))
		var dors_hand := Vector3(0.0, cos(thh), -s * sin(thh))
		# Primaries, outermost first, fanning from pointing out to pointing back.
		for i in range(10):
			var f := i / 9.0
			var root := hand.lerp(wrist, f * 0.9)
			var a := lerpf(lerpf(-1.5, -0.08, sp), lerpf(-1.62, -1.3, sp), f)
			var dir: Vector2 = rig.rot_uv(Vector2(cos(a), sin(a)))
			var ln: float = PRIMARY_LEN[i] * wk * lerpf(0.85, 1.0, sp)
			feather(handf, root, dir, ln, ln * 0.13, dors_hand, 0.05, -0.4 * i * 0.1, 1.0, fposmod(i * 0.37 + s, 1.0))
			flame_at.append([on_plane(handf, root + dir * ln * 0.9), 40.0 + 14.0 * (1.0 - f), fposmod(i * 0.61 + s * 0.3, 1.0)])
		# Primary coverts over their roots.
		for i in range(8):
			var f := i / 7.0
			var root: Vector2 = hand.lerp(wrist, f * 0.95) + rig.rot_uv(Vector2(0.0, 6.0)) * wk
			var a := lerpf(lerpf(-1.5, -0.5, sp), lerpf(-1.6, -1.25, sp), f)
			var dir: Vector2 = rig.rot_uv(Vector2(cos(a), sin(a)))
			feather(handf, root, dir, 62.0 * wk, 12.0 * wk, dors_hand, 0.03, 1.2, 0.35, fposmod(i * 0.53 + s, 1.0))
		# Secondaries along the forearm, pointing back.
		for i in range(11):
			var f := i / 10.0
			var root := arm_point(elbow, wrist, 0.12 + 0.88 * (1.0 - f))
			var a := lerpf(-1.42, -1.66, f)
			var dir: Vector2 = rig.rot_uv(Vector2(cos(a), sin(a)))
			var ln := lerpf(132.0, 112.0, f) * wk
			feather(arm, root, dir, ln, ln * 0.17, dors_arm, 0.05, -0.3 + 0.05 * i, 0.9, fposmod(i * 0.29 + s * 0.5, 1.0))
			if i % 2 == 0: flame_at.append([on_plane(arm, root + dir * ln * 0.88), 36.0, fposmod(i * 0.43 + s * 0.7, 1.0)])
		# Two rows of coverts over the arm.
		for row in range(2):
			var n := 10 - row * 2
			for i in range(n):
				var f := i / float(n - 1)
				var root: Vector2 = arm_point(elbow, wrist, 0.05 + 0.95 * (1.0 - f)) + rig.rot_uv(Vector2(0.0, 8.0 + row * 9.0)) * wk
				var a := lerpf(-1.4, -1.62, f)
				var dir: Vector2 = rig.rot_uv(Vector2(cos(a), sin(a)))
				var ln := (62.0 - row * 26.0) * wk
				feather(arm, root, dir, ln, ln * 0.24, dors_arm, 0.03, 1.0 + row * 1.0, 0.3 - row * 0.2, fposmod(i * 0.71 + row * 0.2 + s, 1.0))

## A point along the arm (shoulder → elbow → wrist) at fraction f.
static func arm_point(elbow: Vector2, wrist: Vector2, f: float) -> Vector2:
	var l1 := elbow.length()
	var l2 := elbow.distance_to(wrist)
	var s := f * (l1 + l2)
	if s <= l1: return elbow * (s / maxf(l1, 0.001))
	return elbow.lerp(wrist, (s - l1) / maxf(l2, 0.001))

## A fan of tail feathers, spreading as it spreads its wings.
func build_tail_fan() -> void:
	var sp: float = rig.spread
	var t: float = rig.clock
	var root3: Vector3 = Rig.TAIL_M
	var tilt := 0.9
	var n_fan := Vector3(0.0, cos(tilt), -sin(tilt))
	var map: Array = [root3, Vector3(0.0, sin(tilt), cos(tilt)), Vector3(1, 0, 0)]
	for i in range(7):
		var f := (i - 3) / 3.0
		var a := PI + f * lerpf(0.25, 0.6, sp) + sin(t * 2.0 + i) * 0.04
		# (x = across the fan's plane, y = along the body)
		var dir := Vector2(sin(a - PI), cos(a))
		var ln := (120.0 - absf(f) * 22.0)
		feather(map, Vector2.ZERO, dir, ln, ln * 0.12, n_fan, 0.04, (3 - absf(i - 3)) * 0.4, 1.0, fposmod(i * 0.41, 1.0))
		if i % 2 == 0: flame_at.append([on_plane(map, dir * ln * 0.95), 30.0, fposmod(i * 0.77, 1.0)])

## A crest of feathers sweeping up and back from its crown, swaying.
func build_crest(hx: Transform3D) -> void:
	var t: float = rig.clock
	for i in range(7):
		var root3 := hx * Vector3(6.0 - i * 4.0, 19.0 - i * 1.6, 0.0)
		var a := 1.2 + i * 0.17 + sin(t * 3.0 + i * 0.7) * 0.08 - hx.basis.get_euler().z
		var map: Array = [root3, Vector3(0, 1, 0), Vector3(1, 0, 0)]
		# (feather 2D: x = up, y = forward in the side plane)
		var dir := Vector2(sin(a), cos(a))
		var ln := 58.0 + 16.0 * sin(i * 1.3 + 1.0) - i * 2.0
		feather(map, Vector2.ZERO, dir, ln, ln * 0.1, Vector3(0, 0, 1), 0.0, 2.0 - i * 0.3, 0.1, fposmod(i * 0.31 + 0.5, 1.0))
		if i % 2 == 0: flame_at.append([on_plane(map, dir * ln * 0.92), 32.0, fposmod(i * 0.19 + 0.2, 1.0)])

## Three long streamers flowing along the path its tail has taken (world space).
func build_streamers() -> void:
	var tr: PackedVector2Array = rig.trail
	var k: float = rig.k
	var t: float = rig.clock
	if tr.size() < 3 or rig.shown < 0.5:
		streamer_mesh.clear_surfaces()
		return
	for sidx in range(3):
		var off := (sidx - 1) * 9.0 * k
		var total := (230.0 + 50.0 * (1 - absi(sidx - 1))) * k
		var width := 22.0 * k
		var base := f_pos.size()
		var acc := 0.0
		var rows := 0
		var i := tr.size() - 1
		var prev: Vector2 = rig.point(Rig.TAIL_M)
		var pts := PackedVector2Array([prev])
		while i >= 0 and acc < total:
			var p: Vector2 = tr[i]
			var seg := p.distance_to(prev)
			if seg > 0.5:
				acc += seg
				pts.append(p)
				prev = p
			i -= 1
		# Extend straight back if the trail is too short.
		if pts.size() >= 2 and acc < total:
			var d := (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()
			pts.append(pts[pts.size() - 1] + d * (total - acc))
			acc = total
		if pts.size() < 2: continue
		var run := 0.0
		for j in range(pts.size()):
			if j > 0: run += pts[j].distance_to(pts[j - 1])
			var y := run / maxf(acc, 1.0)
			var tv: Vector2 = (pts[mini(j + 1, pts.size() - 1)] - pts[maxi(j - 1, 0)]).normalized()
			var nv := tv.orthogonal()
			var wob := sin(t * 4.0 - y * 7.0 + sidx * 2.1) * 14.0 * k * y
			var c: Vector2 = pts[j] + nv * (off * (1.0 + y * 2.5) + wob)
			for cc in [-1.0, 1.0]:
				var p2: Vector2 = c + nv * width * cc
				f_pos.append(Vector3(p2.x, -p2.y, -40.0 - sidx))
				f_nor.append(Vector3(0.0, 0.0, 1.0))
				f_uv.append(Vector2(cc * 1.05, y))
				f_col.append(Color(1.0, 0.2 + sidx * 0.3, 1.0, 1.0))
			if j > 0:
				var q := base + (j - 1) * 2
				f_idx.append_array(PackedInt32Array([q, q + 2, q + 3, q, q + 3, q + 1]))
			rows += 1
		var tip: Vector2 = pts[pts.size() - 1]
		flame_at.append([Vector3(tip.x, -tip.y, -38.0), 36.0, 0.3 * sidx + 0.1, true])
	commit(streamer_mesh)

## Flames licking up from its wing tips, crest and tail: quads facing the camera, leaning back
## from the way it flies.
func build_flames(xf: Transform3D) -> void:
	var k: float = rig.k
	var lean := Vector2.from_angle(rig.heading + PI) * 0.8 + Vector2(0.0, -1.0)
	lean = lean.normalized()
	var up3 := Vector3(lean.x, -lean.y, 0.0)
	var side3 := Vector3(-up3.y, up3.x, 0.0)
	var heat: float = rig.heat
	for f in flame_at:
		var at: Vector3 = f[0]
		var world: Vector3 = at if f.size() > 3 else xf * at
		var sz: float = float(f[1]) * k * (0.8 + 0.5 * heat)
		var seed: float = f[2]
		var ln := sz * (1.6 + 0.3 * sin(rig.clock * 7.0 + seed * 20.0))
		var base := f_pos.size()
		var w := world + Vector3(0.0, 0.0, 6.0)
		for r in [[-1.0, 0.0], [1.0, 0.0], [1.0, 1.0], [-1.0, 1.0]]:
			f_pos.append(w + side3 * sz * 0.5 * float(r[0]) + up3 * (ln * float(r[1]) - sz * 0.25))
			f_nor.append(Vector3(0, 0, 1))
			f_uv.append(Vector2(r[0], r[1]))
			f_col.append(Color(1.0, seed, 0.0, 0.85))
		f_idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	commit(flame_mesh)

## Where a model point lands on screen (entity-local 2D).
func model_point(m: Vector3) -> Vector2:
	return rig.point(m)

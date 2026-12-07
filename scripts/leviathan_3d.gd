extends "res://scripts/view_3d.gd"
## The Leviathan in real 3D. The fight logic stays in leviathan_rig.gd (its path, spine, plates,
## jaw and so on); this renders the serpent from that state in its own small 3D world and shows
## it as a texture over the playfield:
##   - the head and the hinged jaw: sculpted 3D meshes (scratchpad w9/head3d.py) with fangs, brow
##     horns, a crest of spines, cheek spines, gill slits and photophores; it rolls through the
##     turn when it changes direction, so you see the top or underside of its skull swing round;
##   - glowing eyes with slit pupils, set in their sockets on both sides;
##   - the body: a lit tube along its spine with a scale texture, countershaded (dark back, pale
##     belly), two rows of photophores down its flanks with a pulse running along them;
##   - raised armour plates wrapped round it that crack (glowing cracks) and break to bare the
##     glowing flesh beneath;
##   - a translucent dorsal fin, a forked tail fin, rowing pectoral fins, webbed frills behind the
##     skull that flare as it attacks. Its mouth simply opens (the water shows through the gape).
## Each frame only the body, plates, fins and frills are rebuilt (about 1,600 vertices);
## the head and jaw are fixed meshes that just move. All materials use one light worked out in the
## shader (no scene lights, no shadows), so it costs about nine draw calls in its viewport.
## The 2D overlays (warnings, halos, bubbles) are drawn above it by `top` (see LeviathanRig).
const Rig = preload("res://scripts/leviathan_rig.gd")
const HEADS := [preload("res://assets/lev3d-head0.res"), preload("res://assets/lev3d-head1.res")]
const JAWS := [preload("res://assets/lev3d-jaw0.res"), preload("res://assets/lev3d-jaw1.res")]
const SCALES = preload("res://assets/lev-scales.png")
## Model-space points (x forward, y up).
const HINGE := Vector3(-22.0, -26.0, 0.0)
const EYE_AT := Vector3(54.0, 13.0, 26.0)
const EYE_R := 9.0
## The head is modelled a little small for the body; it is drawn this much larger.
const HEAD_SCALE := 1.3
const ACROSS := 13
## (sf98) cos and sin of each angle across the tube, worked out once (they were per vertex).
static var ACROSS_CS := PackedFloat32Array()
static var ACROSS_SN := PackedFloat32Array()
static func across_tables() -> void:
	if ACROSS_CS.size() == ACROSS: return
	ACROSS_CS.resize(ACROSS)
	ACROSS_SN.resize(ACROSS)
	for a in range(ACROSS):
		ACROSS_CS[a] = cos(PI * a / (ACROSS - 1))
		ACROSS_SN[a] = sin(PI * a / (ACROSS - 1))
const Z_STEP := 1.6

var rig: RefCounted = null
var body := MeshInstance3D.new()
var plates := MeshInstance3D.new()
var fins := MeshInstance3D.new()
var head := MeshInstance3D.new()
var jaw := MeshInstance3D.new()
var frills := MeshInstance3D.new()
var eyes: Array = []
var mats := {}
var body_mesh := ArrayMesh.new()
var plate_mesh := ArrayMesh.new()
var fin_mesh := ArrayMesh.new()
var frill_mesh := ArrayMesh.new()
var tube_idx := PackedInt32Array()
## (sf98) The plates' rings (along the plate, radius), and their index pattern for n plates.
const PLATE_RINGS := [Vector2(-1.0, 0.99), Vector2(-0.7, 1.08), Vector2(0.0, 1.11), Vector2(0.7, 1.08), Vector2(1.0, 0.99)]
var plate_idx := PackedInt32Array()
var plate_idx_n := -1
var tube_rings := -1
var form := -1
var flash := 0.0

## The lighting (key, fill, gloss, rim and caustics) is view_3d.gd's LIGHT.
const BODY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D scales : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 back_col : source_color;
uniform vec3 belly_col : source_color;
uniform vec3 glow_col : source_color;
uniform vec3 fog_col : source_color;
uniform vec3 flesh_col : source_color = vec3(1.0, 0.45, 0.6);
uniform float flesh_hit = 0.0;
uniform float flash = 0.0;
uniform float dim = 0.0;
uniform float boost = 0.0;
uniform float t = 0.0;
varying vec3 n_w;
varying vec4 vc;
%s
void vertex() { n_w = NORMAL; vc = COLOR; }
void fragment() {
	vec3 n0 = normalize(n_w);
	float up = n0.y;
	vec3 alb = mix(belly_col, back_col, smoothstep(-0.55, 0.5, up));
	// A darker stripe down the spine and mottled bands across it.
	alb *= 1.0 - 0.35 * smoothstep(0.55, 0.95, up);
	alb *= 0.85 + 0.15 * sin(UV.x * 5.0 + sin(UV.x * 1.7) * 2.0) * smoothstep(-0.2, 0.6, up);
	vec3 sc = texture(scales, UV * vec2(1.0, 1.25)).rgb;
	float lum = dot(sc, vec3(0.333));
	alb *= 0.45 + 0.8 * lum;
	vec3 n = bump(n0, VERTEX, lum, 1.3);
	vec3 col = shade_px(alb, n, VERTEX, t, 30.0, 0.12 + 0.3 * lum, glow_col, 0.45 * clamp(0.9 - up, 0.2, 1.0));
	col *= 1.0 - dim;
	// Two rows of photophores down the flanks, a pulse running along them.
	float u = UV.x * 1.6;
	float pulse = 0.5 + 0.5 * sin(t * 4.0 - UV.x * 2.5);
	float spot = 0.0;
	for (int r = 0; r < 2; r++) {
		float v = r == 0 ? 0.27 : 0.73;
		float d = length(vec2((fract(u) - 0.5) * 2.2, (UV.y - v) * 8.0));
		spot = max(spot, smoothstep(0.3, 0.06, d));
	}
	col += glow_col * spot * (0.45 + 0.75 * pulse + 1.6 * boost) * vc.a;
	// Bared flesh: the body lit up along its open plates, warm and throbbing, flaring when hit
	// (sf89: the only mark of its weak point, no overlay; it was 1.15 + 0.35 at 0.9).
	vec3 fc = flesh_col * (0.9 + 0.2 * sin(t * 9.0)) + vec3(0.55, 0.5, 0.5) * flesh_hit;
	col = mix(col, fc, clamp(vc.g, 0.0, 1.0) * 0.75);
	col = mix(col, fog_col, vc.b);
	col = mix(col, vec3(1.25, 1.35, 1.4), flash * 0.4);
	ALBEDO = col;
}
"""
const PLATE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 plate_col : source_color;
uniform vec3 crack_col : source_color = vec3(1.0, 0.5, 0.7);
uniform vec3 rune_col : source_color;
uniform float runes = 0.0;
uniform vec3 fog_col : source_color;
uniform float flash = 0.0;
uniform float dim = 0.0;
uniform float t = 0.0;
varying vec3 n_w;
varying vec4 vc;
%s
void vertex() { n_w = NORMAL; vc = COLOR; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 n0 = normalize(n_w);
	if (UV.x < -0.5) {
		// A bony spike on the plate's crest.
		vec3 bone = vec3(0.86, 0.82, 0.7) * (0.55 + 0.45 * UV.y);
		vec3 bc = shade_px(bone, n0, VERTEX, t, 50.0, 0.8, vec3(0.3, 0.8, 0.85), 0.2);
		ALBEDO = mix(mix(bc * (1.0 - dim), fog_col, vc.b), vec3(1.3, 1.35, 1.4), flash * 0.4);
	} else {
	// Bevelled edges front and back, growth ridges across it, pitted grain.
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float ridges = 0.5 + 0.5 * sin(UV.x * 18.0);
	float pits = hash(floor(UV * vec2(10.0, 34.0)));
	float h = ridges * 0.6 + pits * 0.25 + (1.0 - edge) * -0.6;
	vec3 n = bump(n0, VERTEX, h, 3.0);
	vec3 alb = plate_col * (0.55 + 0.45 * edge) * (0.85 + 0.25 * ridges) * (0.9 + 0.2 * pits);
	vec3 col = shade_px(alb, n, VERTEX, t, 30.0, 0.35 * edge + 0.1, vec3(0.3, 0.8, 0.85), 0.3);
	col += vec3(0.4, 0.9, 0.95) * (1.0 - edge) * 0.1;
	col *= 1.0 - dim;
	// Cracks spreading as it is hit, glowing pink.
	float dmg = vc.r;
	float cr = abs(fract(UV.y * 3.0 + sin(UV.x * 9.0 + UV.y * 5.0) * 0.35) - 0.5);
	float crack = smoothstep(0.05 * dmg, 0.0, cr - 0.02) * step(0.01, dmg) * step(hash(floor(UV * vec2(3.0, 6.0))), dmg + 0.2);
	col = mix(col, crack_col * 1.3, crack);
	// The Sovereign's glowing runes.
	vec2 cellp = fract(UV * vec2(4.0, 9.0)) - 0.5;
	float rune = step(0.8, hash(floor(UV * vec2(4.0, 9.0)))) * edge * runes * smoothstep(0.3, 0.15, length(cellp));
	col += rune_col * rune * (0.35 + 0.35 * sin(t * 3.0 + UV.y * 6.0));
	col = mix(col, fog_col, vc.b);
	col = mix(col, vec3(1.3, 1.35, 1.4), flash * 0.4);
	ALBEDO = col;
	}
}
"""
const HEAD_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D scales : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 glow_col : source_color;
uniform vec3 fog_col : source_color;
uniform float fog = 0.0;
uniform float flash = 0.0;
uniform float dim = 0.0;
uniform float boost = 0.0;
uniform float t = 0.0;
varying vec3 n_w;
varying vec3 p_o;
varying vec3 n_o;
varying vec4 vc;
varying vec2 masks;
%s
void vertex() {
	n_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	p_o = VERTEX;
	n_o = NORMAL;
	vc = COLOR;
	masks = UV2;
}
void fragment() {
	vec3 n0 = normalize(n_w);
	// Scales, projected on the skull from three sides (triplanar), finer on the snout.
	vec3 w = pow(abs(normalize(n_o)), vec3(4.0));
	w /= w.x + w.y + w.z;
	float s = 1.0 / 46.0;
	float lum = dot(texture(scales, p_o.yz * s).rgb * w.x + texture(scales, p_o.xz * s).rgb * w.y + texture(scales, p_o.xy * s).rgb * w.z, vec3(0.333));
	float shine = masks.y;
	float bone = shine > 0.5 ? 1.0 : 0.0;
	vec3 alb = pow(vc.rgb, vec3(2.2));
	alb *= mix(0.7 + 1.1 * lum, 1.0, bone);
	vec3 n = bump(n0, VERTEX, lum * (1.0 - bone), 2.0);
	vec3 col = shade_px(alb * 1.15, n, VERTEX, t, mix(34.0, 60.0, shine), mix(0.45, 0.95, shine), glow_col, 0.45);
	col *= 1.0 - dim;
	float g = masks.x;
	col += glow_col * g * (0.55 + 0.45 * sin(t * 2.5) + 1.6 * boost);
	col = mix(col, fog_col, fog);
	col = mix(col, vec3(1.25, 1.35, 1.4), flash * 0.4);
	ALBEDO = col;
}
"""
const EYE_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 iris : source_color;
uniform vec3 fog_col : source_color;
uniform float fog = 0.0;
uniform float side = 1.0;
varying vec3 d_o;
void vertex() { d_o = normalize(VERTEX); }
void fragment() {
	vec3 d = d_o * vec3(1.0, 1.0, side);
	float front = clamp(d.z, 0.0, 1.0);
	vec3 col = iris * (0.35 + 0.9 * front) + vec3(1.0) * pow(front, 18.0) * 0.4;
	// A slit pupil and a dark rim round the iris.
	float slit = smoothstep(0.2, 0.1, abs(d.x) / max(0.15, 1.0 - abs(d.y)));
	col = mix(col, vec3(0.01, 0.01, 0.02), slit * smoothstep(0.2, 0.5, front));
	col *= mix(0.25, 1.0, smoothstep(0.0, 0.35, front));
	// A wet glint.
	col += vec3(1.0) * smoothstep(0.96, 0.99, dot(d, normalize(vec3(-0.35, 0.5, 0.8))));
	col = mix(col, fog_col, fog * 0.8);
	ALBEDO = col;
}
"""
const VC_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float flash = 0.0;
uniform float dim = 0.0;
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(c * (1.0 - dim * 0.7), vec3(1.2, 1.3, 1.35), flash * 0.3);
	ALPHA = COLOR.a;
}
"""

func _init() -> void:
	super()
	name = "Leviathan3D"
	for mi in [body, plates, fins, head, jaw, frills]:
		vp.add_child(mi)
	body.mesh = body_mesh
	plates.mesh = plate_mesh
	fins.mesh = fin_mesh
	frills.mesh = frill_mesh
	mats.body = shader_mat(BODY_SHADER % LIGHT)
	mats.body.set_shader_parameter("scales", SCALES)
	mats.plate = shader_mat(PLATE_SHADER % LIGHT)
	mats.head = shader_mat(HEAD_SHADER % LIGHT)
	mats.head.set_shader_parameter("scales", SCALES)
	mats.fin = shader_mat(VC_SHADER)
	body.material_override = mats.body
	plates.material_override = mats.plate
	head.material_override = mats.head
	jaw.material_override = mats.head
	fins.material_override = mats.fin
	frills.material_override = mats.fin
	for side in [1.0, -1.0]:
		var e := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = EYE_R
		sphere.height = EYE_R * 2.0
		sphere.radial_segments = 20
		sphere.rings = 10
		e.mesh = sphere
		var m := shader_mat(EYE_SHADER)
		m.set_shader_parameter("side", side)
		e.material_override = m
		vp.add_child(e)
		eyes.append(e)

func _process(_delta: float) -> void:
	var e := get_parent()
	if e == null or e.get("leviathan") == null: return
	rig = e.leviathan
	flash = 1.0 if e.flash > 0.0 else 0.0
	if mats.has("body"): mats.body.set_shader_parameter("flesh_hit", clampf(float(e.get("core_flash")) / 0.1, 0.0, 1.0))
	sync()
	queue_redraw()
	top.queue_redraw()

func _draw_top() -> void:
	if rig != null: Rig.draw_top(top, rig, self)

## --- building the serpent from the rig's state ------------------------------------------------
func sync() -> void:
	var sp: PackedVector2Array = rig.spine
	var count := sp.size()
	if count < 3: return
	across_tables()
	# (sf98) Wholly out of sight (diving round in its AMBUSH): nothing to rebuild.
	var box: Rect2 = rig.get("hit_box") if rig.get("hit_box") != null else Rect2()
	var twin_out: bool = get_parent() != null and get_parent().get("lev_twin") != null and is_instance_valid(get_parent().lev_twin)
	if not shared and not twin_out and box.has_area() and not box.intersects(Rect2(-W * 0.5 - 200.0, -H * 0.5 - 200.0, W + 400.0, H + 400.0)):
		if not asleep:
			asleep = true
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if asleep:
		asleep = false
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if form != rig.form:
		form = rig.form
		head.mesh = HEADS[form]
		jaw.mesh = JAWS[form]
		mats.body.set_shader_parameter("back_col", rig.BACKS[form])
		mats.body.set_shader_parameter("belly_col", rig.BELLIES[form])
		mats.body.set_shader_parameter("glow_col", rig.GLOWS[form])
		mats.body.set_shader_parameter("fog_col", rig.FOG)
		mats.head.set_shader_parameter("glow_col", rig.GLOWS[form])
		mats.head.set_shader_parameter("fog_col", rig.FOG)
		mats.plate.set_shader_parameter("plate_col", Color(0.28, 0.4, 0.45) if form == 0 else Color(0.25, 0.23, 0.46))
		mats.plate.set_shader_parameter("rune_col", rig.GLOWS[1])
		mats.plate.set_shader_parameter("runes", 1.0 if form == 1 else 0.0)
		mats.plate.set_shader_parameter("fog_col", rig.FOG)
		for e in eyes: e.material_override.set_shader_parameter("fog_col", rig.FOG)
	var t: float = rig.clock
	var dim: float = rig.dark * 0.55
	for key in ["body", "plate", "head", "fin"]:
		mats[key].set_shader_parameter("flash", flash)
		mats[key].set_shader_parameter("dim", dim)
	for key in ["body", "plate", "head"]:
		mats[key].set_shader_parameter("t", t)
	mats.body.set_shader_parameter("boost", rig.glow_boost)
	mats.head.set_shader_parameter("boost", rig.glow_boost)
	# Spine frames.
	var sd: PackedFloat32Array = rig.spine_d
	var tang := PackedVector2Array()
	var nrm := PackedVector2Array()
	var hw := PackedFloat32Array()
	tang.resize(count)
	nrm.resize(count)
	hw.resize(count)
	for i in range(count):
		var tv: Vector2 = sp[maxi(i - 1, 0)] - sp[mini(i + 1, count - 1)]
		tv = tv.normalized() if tv.length() > 0.001 else Vector2.from_angle(rig.heading)
		tang[i] = tv
		nrm[i] = tv.orthogonal()
		var f := float(i) / (count - 1)
		hw[i] = maxf(rig.half_width(f) * rig.depth_scale(sd[i]) * (1.0 + 0.035 * sin(t * 3.0 - f * 12.0)), 1.5)
	build_body(sp, sd, nrm, hw)
	build_plates(sp, sd, tang, nrm, hw)
	build_fins(sp, sd, tang, nrm, hw)
	place_head(count)

## The tube: rings across its front half (the half the camera sees), neck on top of tail.
func build_body(sp: PackedVector2Array, sd: PackedFloat32Array, nrm: PackedVector2Array, hw: PackedFloat32Array) -> void:
	var count := sp.size()
	if tube_rings != count:
		tube_rings = count
		tube_idx = PackedInt32Array()
		for i in range(count - 1):
			for a in range(ACROSS - 1):
				var q := i * ACROSS + a
				tube_idx.append_array(PackedInt32Array([q, q + ACROSS, q + ACROSS + 1, q, q + ACROSS + 1, q + 1]))
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var n := count * ACROSS
	pos.resize(n)
	nor.resize(n)
	uv.resize(n)
	col.resize(n)
	# Flesh glows round every broken plate.
	var flesh := PackedFloat32Array()
	flesh.resize(count)
	for p in range(rig.PLATE_COUNT):
		var left: float = float(rig.exposed[p])
		if left <= 0.0: continue
		var j: int = rig.plate_index(p)
		var fade := 1.0 if left > 1.0 else 0.5 + 0.5 * sin(rig.clock * 30.0)
		# (A band along the body, one with its open neighbours': no spots.)
		for dj in range(-3, 4):
			var jj := j + dj
			if jj >= 0 and jj < count: flesh[jj] = maxf(flesh[jj], (1.0 - pow(absf(dj) / 3.6, 2.0)) * fade)
	for i in range(count):
		var f := float(i) / (count - 1)
		var c: Vector2 = sp[i]
		var nn: Vector2 = nrm[i]
		var r: float = hw[i]
		var z := (count - i) * Z_STEP
		var u: float = i * rig.SPINE_STEP / rig.TEX_LEN
		var fog: float = (1.0 - sd[i]) * 0.9
		var cc := Color(0.0, flesh[i], fog, 1.0 - 0.75 * smoothstep(0.5, 0.95, f))
		for a in range(ACROSS):
			var cs: float = ACROSS_CS[a]
			var sn: float = ACROSS_SN[a]
			var k := i * ACROSS + a
			pos[k] = Vector3(c.x + nn.x * r * cs, -(c.y + nn.y * r * cs), z + r * sn)
			nor[k] = Vector3(nn.x * cs, -nn.y * cs, sn)
			uv[k] = Vector2(u, float(a) / (ACROSS - 1))
			col[k] = cc
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = tube_idx
	body_mesh.clear_surfaces()
	body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## Armour plates: raised, bevelled bands wrapped round the body; they swell back in as they
## regrow and crack as they are hit.
func build_plates(sp: PackedVector2Array, sd: PackedFloat32Array, tang: PackedVector2Array, nrm: PackedVector2Array, hw: PackedFloat32Array) -> void:
	# (sf98) Written into arrays sized once (they were appended to vertex by vertex), with the
	# index pattern shared by every plate: the same mesh in about a third of the time.
	var count := sp.size()
	var k: float = rig.k
	var shown: Array[int] = []
	for p in range(rig.PLATE_COUNT):
		if float(rig.exposed[p]) > 0.0 or float(rig.regrow[p]) <= 0.02: continue
		shown.append(p)
	plate_mesh.clear_surfaces()
	if shown.is_empty(): return
	var rings := PLATE_RINGS.size()
	var per := rings * ACROSS + 9
	var nv := shown.size() * per
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	pos.resize(nv)
	nor.resize(nv)
	uv.resize(nv)
	col.resize(nv)
	if plate_idx_n != shown.size():
		plate_idx_n = shown.size()
		plate_idx = PackedInt32Array()
		for s_i in range(shown.size()):
			var base0 := s_i * per
			for ri in range(rings - 1):
				for a in range(ACROSS - 1):
					var q := base0 + ri * ACROSS + a
					plate_idx.append_array(PackedInt32Array([q, q + ACROSS, q + ACROSS + 1, q, q + ACROSS + 1, q + 1]))
			var qs := base0 + rings * ACROSS
			plate_idx.append_array(PackedInt32Array([qs, qs + 1, qs + 2, qs + 3, qs + 4, qs + 5, qs + 6, qs + 7, qs + 8]))
	for s_i in range(shown.size()):
		var p: int = shown[s_i]
		var j: int = rig.plate_index(p)
		var g: float = float(rig.regrow[p])
		var dmg: float = 1.0 - float(rig.plate_hp[p]) / rig.plate_max if g > 0.99 else 0.0
		var c: Vector2 = sp[j]
		var tv: Vector2 = tang[j]
		var nn: Vector2 = nrm[j]
		var ds: float = rig.depth_scale(sd[j])
		var half_len: float = 17.0 * k * ds * g
		var z := (count - j) * Z_STEP + 0.5
		var fog: float = (1.0 - sd[j]) * 0.8
		var cplate := Color(dmg, 0.0, fog, 1.0)
		var tv3 := Vector3(tv.x, -tv.y, 0.0)
		var o := s_i * per
		for ri in range(rings):
			var ring: Vector2 = PLATE_RINGS[ri]
			var rr: float = hw[j] * lerpf(1.0, ring.y, g)
			var cc: Vector2 = c + tv * (ring.x * half_len)
			var bev: float = -ring.x * 0.55 if absf(ring.x) > 0.9 else 0.0
			var uvx := float(ri) / (rings - 1)
			for a in range(ACROSS):
				var cs: float = ACROSS_CS[a]
				var sn: float = ACROSS_SN[a]
				pos[o] = Vector3(cc.x + nn.x * rr * cs, -(cc.y + nn.y * rr * cs), z + rr * sn)
				# Tilt the normals of the bevelled rims along the body.
				var nv3 := Vector3(nn.x * cs, -nn.y * cs, sn)
				nor[o] = (nv3 + tv3 * bev).normalized() if bev != 0.0 else nv3
				uv[o] = Vector2(uvx, float(a) / (ACROSS - 1))
				col[o] = cplate
				o += 1
		# A bony spike on the plate's crest, on whichever edge faces up, raking back.
		var side := -signf(nn.y) if absf(nn.y) > 0.01 else 1.0
		var rr0: float = hw[j] * lerpf(1.0, 1.11, g)
		var root2: Vector2 = c + nn * side * rr0 * 0.92
		var zr := z + rr0 * 0.38
		var out3 := Vector3(nn.x * side, -nn.y * side, 0.25).normalized()
		var back3 := Vector3(-tv.x, tv.y, 0.0)
		var sl: float = 20.0 * k * ds * g
		var tip := Vector3(root2.x, -root2.y, zr) + out3 * sl + back3 * sl * 0.55
		var sw: float = 5.5 * k * ds * g
		var b0 := Vector3(root2.x, -root2.y, zr) + tv3 * sw
		var b1 := Vector3(root2.x, -root2.y, zr) - tv3 * sw + Vector3(0, 0, sw)
		var b2 := Vector3(root2.x, -root2.y, zr) - tv3 * sw - Vector3(0, 0, sw)
		var cfog := Color(0.0, 0.0, fog, 1.0)
		for tri in [[b0, b1], [b1, b2], [b2, b0]]:
			var fn: Vector3 = (tri[0] - tip).cross(tri[1] - tip).normalized()
			if fn.z < 0.0: fn = -fn
			pos[o] = tri[0]
			pos[o + 1] = tri[1]
			pos[o + 2] = tip
			for q in range(3):
				nor[o + q] = fn
				col[o + q] = cfog
			uv[o] = Vector2(-1.0, 0.0)
			uv[o + 1] = Vector2(-1.0, 0.0)
			uv[o + 2] = Vector2(-1.0, 1.0)
			o += 3
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = plate_idx
	plate_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## Translucent fins: the dorsal fin rippling along whichever edge faces up (behind the body so
## its root tucks under), a forked tail fin and two rowing pectoral fins.
func build_fins(sp: PackedVector2Array, sd: PackedFloat32Array, tang: PackedVector2Array, nrm: PackedVector2Array, hw: PackedFloat32Array) -> void:
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var count := sp.size()
	var k: float = rig.k
	var t: float = rig.clock
	var i0 := int(count * 0.06)
	var i1 := int(count * 0.9)
	var prev := -1
	for i in range(i0, i1, 2):
		var f := float(i) / (count - 1)
		var up: float = -nrm[i].y
		var side := 1.0 if up >= 0.0 else -1.0
		var out: Vector2 = nrm[i] * side
		var prof: float = sin(clampf((f - 0.06) / 0.84, 0.0, 1.0) * PI) * (1.0 + 0.3 * sin(f * 30.0))
		var h: float = 44.0 * k * rig.depth_scale(sd[i]) * pow(absf(up), 0.5) * prof * (0.85 + 0.15 * sin(t * 6.0 - f * 22.0))
		var z := (count - i) * Z_STEP - hw[i] * 0.3
		var b: Vector2 = sp[i] + out * hw[i] * 0.7
		var tip: Vector2 = b + out * h + tang[i] * h * 0.25
		var fog: float = 1.0 - sd[i]
		var q := pos.size()
		pos.append(Vector3(b.x, -b.y, z))
		pos.append(Vector3(tip.x, -tip.y, z))
		col.append(Color(0.08, 0.36, 0.42, 0.95).lerp(Color(rig.FOG, 0.9), fog * 0.85))
		col.append(Color(0.4, 1.0, 0.95, 0.4).lerp(Color(rig.FOG, 0.2), fog * 0.85))
		if prev >= 0: idx.append_array(PackedInt32Array([prev, q, q + 1, prev, q + 1, prev + 1]))
		prev = q
		# Spines through the membrane.
		if (i / 2) % 2 == 0:
			var s := tang[i].orthogonal() * 1.1
			var q2 := pos.size()
			pos.append(Vector3(b.x + s.x, -(b.y + s.y), z + 0.5))
			pos.append(Vector3(b.x - s.x, -(b.y - s.y), z + 0.5))
			pos.append(Vector3(tip.x, -tip.y, z + 0.5))
			for m in range(3): col.append(Color(0.55, 1.0, 1.0, 0.35 * (1.0 - fog)))
			idx.append_array(PackedInt32Array([q2, q2 + 1, q2 + 2]))
	# Tail fin.
	var e := count - 1
	var back: Vector2 = -tang[e]
	var tail_len: float = 78.0 * k * rig.depth_scale(sd[e])
	var sway := sin(t * 5.0) * 0.25
	var zt := Z_STEP - 2.0
	for side in [-1.0, 1.0]:
		var a: Vector2 = sp[e] + back.rotated(side * (0.55 + sway * side)) * tail_len
		var c: Vector2 = sp[e] + back.rotated(side * 0.12) * tail_len * 0.55
		var r: Vector2 = sp[e] + nrm[e] * side * hw[e]
		var q := pos.size()
		pos.append(Vector3(r.x, -r.y, zt))
		pos.append(Vector3(a.x, -a.y, zt))
		pos.append(Vector3(c.x, -c.y, zt))
		col.append(Color(0.1, 0.4, 0.46, 0.85))
		col.append(Color(0.4, 1.0, 0.95, 0.45))
		col.append(Color(0.15, 0.55, 0.6, 0.6))
		idx.append_array(PackedInt32Array([q, q + 1, q + 2]))
	# Pectoral fins, rowing below the neck.
	var pi_ := int(count * 0.05)
	for side in [-1.0, 1.0]:
		var down: Vector2 = nrm[pi_] * (1.0 if -nrm[pi_].y < 0.0 else -1.0)
		var ang: float = down.angle() + side * 0.5 + sin(t * 4.0 + side) * 0.35
		var at: Vector2 = sp[pi_] + down * hw[pi_] * 0.55
		var zp := (count - pi_) * Z_STEP + hw[pi_] * (0.6 if side > 0.0 else -0.4)
		var q := pos.size()
		pos.append(Vector3(at.x, -at.y, zp))
		for s in range(7):
			var a := ang + (s - 3) * 0.16
			var fin_len := 58.0 * k * (0.75 + 0.25 * cos((s - 3) * 0.5))
			var p: Vector2 = at + Vector2.from_angle(a) * fin_len
			pos.append(Vector3(p.x, -p.y, zp))
		col.append(Color(0.1, 0.38, 0.44, 0.75))
		for s in range(7): col.append(Color(0.35, 0.9, 0.9, 0.15))
		for s in range(6): idx.append_array(PackedInt32Array([q, q + 1 + s, q + 2 + s]))
	fin_mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	fin_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## The head: turned along its heading and rolled through its turns (so it is always right way
## up when it swims straight); the jaw swings open about its hinge; the frills and eyes.
func head_basis() -> Basis:
	var fl: float = clampf(rig.flip, -1.0, 1.0)
	var roll := (1.0 - fl) * 0.5 * PI
	var hs: float = rig.k * rig.depth_scale(rig.depth) * HEAD_SCALE
	return (Basis(Vector3(0, 0, 1), -rig.heading) * Basis(Vector3(1, 0, 0), roll)).scaled(Vector3(hs, hs, hs))

func head_xf(count: int) -> Transform3D:
	return Transform3D(head_basis(), Vector3(rig.head_pos.x, -rig.head_pos.y, count * Z_STEP + 30.0))

func place_head(count: int) -> void:
	var xf := head_xf(count)
	head.transform = xf
	var jaw_a: float = rig.jaw * 0.62
	var jx := Transform3D(Basis.IDENTITY, HINGE) * Transform3D(Basis(Vector3(0, 0, 1), -jaw_a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -HINGE)
	jaw.transform = xf * jx
	var fog: float = (1.0 - rig.depth) * 0.9
	mats.head.set_shader_parameter("fog", fog)
	# Eyes: they burn red while it hunts.
	var hunting: bool = rig.phase.ends_with("_tell") or rig.phase in ["sweep", "lunge", "constrict"]
	var iris: Color = Color(1.0, 0.35, 0.2) if hunting else rig.GLOWS[form]
	for i in range(2):
		var s := 1.0 if i == 0 else -1.0
		eyes[i].transform = xf * Transform3D(Basis.IDENTITY, Vector3(EYE_AT.x, EYE_AT.y, EYE_AT.z * s))
		eyes[i].material_override.set_shader_parameter("iris", iris)
		eyes[i].material_override.set_shader_parameter("fog", fog)
	build_frills(xf)

## Webbed frills fanning back from each side of the skull, flaring when it attacks.
func build_frills(xf: Transform3D) -> void:
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var fr: float = rig.frill
	var t: float = rig.clock
	# Seen from above or below (mid-roll) the webbing is edge-on: fade it.
	var side_on := smoothstep(0.2, 0.8, absf(clampf(rig.flip, -1.0, 1.0)))
	for s in [1.0, -1.0]:
		for spec in [[Vector3(-60, 22, 30), 0.5, 58.0], [Vector3(-68, 4, 34), 0.0, 68.0], [Vector3(-60, -14, 30), -0.45, 52.0]]:
			var root: Vector3 = spec[0] * Vector3(1, 1, s)
			var base_a: float = PI - float(spec[1]) * (0.6 + 0.6 * fr)
			var q := pos.size()
			pos.append(root)
			col.append(Color(0.08, 0.32, 0.4, 0.7 * side_on))
			for r in range(5):
				var a := base_a + (r - 2) * (0.1 + 0.12 * fr) + sin(t * 5.0 + r) * 0.05
				var ln: float = float(spec[2]) * (0.75 + 0.25 * fr) * (0.8 + 0.2 * sin(r * 1.7))
				# Swept back and out to the side.
				pos.append(root + Vector3(cos(a) * ln, sin(a) * ln, s * ln * (0.1 + 0.15 * fr)))
				col.append(Color(0.3, 0.85, 0.85, 0.12 * side_on))
			for r in range(4): idx.append_array(PackedInt32Array([q, q + 1 + r, q + 2 + r]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	frill_mesh.clear_surfaces()
	frill_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	frills.transform = xf

## Where a head-model point lands on screen (entity-local 2D), for the 2D overlays.
func head_point(model: Vector3) -> Vector2:
	var p := head_xf(rig.spine.size()) * model
	return Vector2(p.x, -p.y)

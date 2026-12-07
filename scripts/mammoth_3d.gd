extends "res://scripts/view_3d.gd"
## RIMETUSK in real 3D. The fight logic stays in mammoth_rig.gd (its footing, gait, head, trunk,
## crust and attacks); this renders the mammoth from that state:
##   - its body, head and legs: sculpted meshes (scratchpad w12/mammoth3d.py): a high shoulder
##     hump, a shaggy fringe hanging from its flanks and belly, a domed head with small ears and a
##     frost crystal set in its forehead, crystals of ice grown out of its back;
##   - four legs (upper and lower parts) posed by the rig's two-bone IK as it walks;
##   - its tusks: long curling tubes of ivory, built once;
##   - its trunk: a tube rebuilt each frame along the rig's trunk (it hangs, trumpets, aims);
##   - the ice crust over its crystal: two jagged shards, swung open all fight and closed over it
##     for its super attack.
## One shader paints it all: hanging fur in strands with frosted tips and snow on its back,
## faceted glassy ice, ivory with growth rings, dark skin and nails, and the glowing crystal.
const Rig = preload("res://scripts/mammoth_rig.gd")
const BODY = preload("res://assets/mam-body.res")
const HEAD = preload("res://assets/mam-head.res")
const LEG_UP = preload("res://assets/mam-leg-up.res")
const LEG_LOW = preload("res://assets/mam-leg-low.res")
const NOISE = preload("res://assets/mam-noise.png")
## Materials (vertex colour red channel).
const M_FUR := 0.0
const M_TRUNK := 0.1
const M_ICE := 0.2
const M_SLATE := 0.32
const M_DARK := 0.4
const M_CORE := 0.6
const M_EYE := 0.8
const M_IVORY := 1.0

const MAM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
// Tiling value noise (three seeds in r, g, b; a lattice cell is 1/16 of the texture): cheaper
// than working it out per pixel.
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec3 fur_col : source_color = vec3(0.34, 0.22, 0.15);
uniform vec3 tip_col : source_color = vec3(0.78, 0.72, 0.66);
uniform vec3 ice_col : source_color = vec3(0.55, 0.82, 0.97);
uniform vec3 glow_col : source_color = vec3(0.55, 0.92, 1.0);
uniform vec3 ivory_col : source_color = vec3(0.92, 0.86, 0.72);
uniform float core = 0.3;
// 0..1: the crystal turned to grey stone (while it cannot be hurt).
uniform float stone = 0.0;
uniform float eyes = 0.3;
uniform float ice_tusk = 0.0;
uniform float flash = 0.0;
uniform float tm = 0.0;
varying vec3 n_w;
varying vec3 p_w;
varying vec3 p_o;
varying vec4 vc;
varying vec2 uvv;
const vec3 L = normalize(vec3(-0.45, 0.8, 0.45));
float vnoise(vec2 p) { return texture(noise_tex, p / 16.0).r; }
vec3 vnoise3(vec2 p) { return texture(noise_tex, p / 16.0).rgb; }
void vertex() {
	n_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	p_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p_o = VERTEX;
	vc = COLOR;
	uvv = UV;
}
void fragment() {
	vec3 n = normalize(n_w);
	float mat = vc.r;
	float shag = vc.g;
	float ao = vc.b;
	vec3 col;
	if (mat < 0.15) {
		// Fur: strands hanging down (streaks stretched along y), wavy, lighter frosted tips on
		// the long fringe, snow on its back.
		vec3 big = vnoise3(p_o.xz * 0.035 + p_o.y * 0.01);
		float clump = big.r;
		vec2 q = vec2(p_o.x * 0.2 + p_o.z * 0.2 + big.g * 4.0, p_o.y * 0.03 + clump * 2.0);
		vec3 sq = vnoise3(q);
		vec3 sq2 = vnoise3(q * vec2(2.7, 1.5) + 5.0);
		float strand = sq.r * 0.55 + sq2.g * 0.3 + sq2.b * 0.15;
		// Group the small strands into broad tapered locks that survive phone scaling.
		float fine = smoothstep(0.33, 0.72, strand + 0.12 * sin(p_o.y * 0.055 + big.g * 5.0));
		vec3 alb = mix(fur_col, tip_col, 0.05 + 0.21 * fine) * (0.76 + 0.28 * clump);
		alb = mix(alb, tip_col, smoothstep(0.45, 1.0, shag) * (0.35 + 0.65 * smoothstep(0.3, 0.8, strand)) * 0.85);
		// Three wind-scoured stripes follow the shoulder and break up at their frosted tips.
		// Body-local coordinates keep them rooted to the coat throughout a charge.
		float stripe_y = p_o.y - 270.0;
		float stripe_x = p_o.x - stripe_y*0.48 + 0.003*stripe_y*stripe_y + 5.0*(clump-0.5);
		float band_id = clamp(floor((stripe_x+110.0)/52.0),0.0,2.0);
		float band_dist = abs(stripe_x - (-84.0+band_id*52.0));
		float taper = clamp(1.0-abs(stripe_y+band_id*8.0)/65.0,0.0,1.0);
		float stripe = (1.0-smoothstep(8.0*taper,12.0*taper+0.8,band_dist))*smoothstep(0.0,0.20,taper)*smoothstep(40.0,70.0,abs(p_o.z));
		alb = mix(alb, mix(vec3(0.22,0.45,0.53),tip_col,fine)*0.9, stripe*(0.55+0.32*fine));
		if (mat > 0.05) {
			// The trunk: shorter hair and skin creased in rings.
			float ring = 0.5 + 0.5 * sin(uvv.y * 90.0);
			alb = fur_col * (0.6 + 0.35 * fine) * (0.8 + 0.25 * ring);
		}
		float snow = smoothstep(0.45, 0.85, n.y) * smoothstep(0.35, 0.65, vnoise(p_w.xz * 0.05 + p_w.y * 0.01));
		alb = mix(alb, vec3(0.92, 0.96, 1.0), snow * 0.85);
		float ndl = max(dot(n, L), 0.0);
		col = alb * (0.43 + 0.55 * smoothstep(0.05, 0.46, ndl) + 0.30 * smoothstep(0.55, 0.86, ndl)) * mix(0.67, 1.0, ao);
		col += alb * max(n.y, 0.0) * vec3(0.14, 0.2, 0.3);
		// Soft fuzzy edges: fur catches the light at the silhouette.
		float rim = pow(1.0 - clamp(abs(n.z), 0.0, 1.0), 2.2);
		col += mix(tip_col, vec3(0.9, 0.75, 0.85), 0.35) * rim * 0.35 * (0.6 + 0.4 * strand);
	} else if (mat < 0.3) {
		// Ice: faceted, glassy, lit from within.
		vec3 nf = normalize(cross(dFdx(p_w), dFdy(p_w)));
		if (dot(nf, n) < 0.0) nf = -nf;
		float f = pow(1.0 - clamp(abs(nf.z), 0.0, 1.0), 2.0);
		float crack = smoothstep(0.84, 0.9, vnoise(p_w.xy * 0.09 + p_w.z * 0.05));
		col = ice_col * (0.45 + 0.6 * max(dot(nf, L), 0.0));
		col += glow_col * (0.25 + 0.2 * sin(tm * 2.0 + p_w.y * 0.03)) * (1.0 - f);
		col += vec3(1.0) * pow(max(dot(nf, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 40.0) * 0.9;
		col = mix(col, vec3(0.95, 1.0, 1.0), f * 0.55 + crack * 0.4);
	} else if (mat < 0.36) {
		// Frost on the upper planes of heavy slate scutes, dark at the overlapping edges.
		float light = clamp(dot(n,L) * 0.65 + 0.4, 0.0, 1.0);
		col = mix(vec3(0.045,0.09,0.15), vec3(0.37,0.59,0.66), light) * mix(0.48,1.0,ao);
		col += vec3(0.14,0.24,0.26) * smoothstep(0.76,0.97,ao);
	} else if (mat < 0.5) {
		vec3 alb = vec3(0.12, 0.1, 0.1);
		col = alb * (0.4 + 0.8 * max(dot(n, L), 0.0)) + vec3(0.6) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 20.0) * 0.3;
	} else if (mat < 0.7) {
		// The frost crystal.
		float pulse = 0.8 + 0.2 * sin(tm * 8.0);
		float plane = clamp(dot(n,L)*0.6+0.5,0.0,1.0);
		col = mix(vec3(0.04,0.23,0.32), glow_col * (1.0 + 0.3*core*pulse), plane);
		col = mix(col, vec3(0.5, 0.51, 0.54) * (0.55 + 0.6 * max(dot(n, L), 0.0)), stone);
	} else if (mat < 0.9) {
		col = mix(vec3(0.23,0.09,0.03),vec3(1.0,0.63,0.23),0.62+0.38*eyes);
		col += vec3(1.0) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 30.0) * 0.6;
	} else {
		// Ivory, banded with growth rings along its length, cracked at the root; the final form's
		// tusks turn to ice at the tips.
		float t = shag;
		float ringb = 0.5 + 0.5 * sin(t * 70.0 + vnoise(p_o.xy * 0.2) * 3.0);
		vec3 alb = ivory_col * (0.82 + 0.18 * ringb) * mix(0.7, 1.0, smoothstep(0.0, 0.2, t));
		alb = mix(alb, ice_col * 1.1, smoothstep(0.55, 0.9, t) * ice_tusk);
		float collar = 1.0 - smoothstep(0.010,0.024,min(abs(t-0.18),abs(t-0.27)));
		alb = mix(alb, vec3(0.26,0.36,0.40), collar*0.8);
		col = alb * (0.49 + 0.78 * max(dot(n, L), 0.0));
		col += vec3(1.0, 0.97, 0.9) * pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 26.0) * 0.45;
	}
	// Dusk light from the pink horizon behind it.
	col += vec3(0.5, 0.32, 0.45) * pow(1.0 - clamp(abs(n.z), 0.0, 1.0), 3.0) * 0.25 * step(0.0, n.x);
	col = mix(col, vec3(1.4, 1.45, 1.5), flash * 0.4);
	ALBEDO = col;
}
"""

## The ice it summons, as real 3D ice: faceted, glassy and translucent (premultiplied blending,
## so the viewport composites it correctly), lit from within, with frosted patches.
const ICE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_always;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec3 deep : source_color = vec3(0.05, 0.18, 0.42);
uniform vec3 body : source_color = vec3(0.52, 0.8, 0.97);
uniform vec3 glow : source_color = vec3(0.55, 0.95, 1.0);
uniform float tm = 0.0;
varying vec3 p_w;
varying vec4 vc;
void vertex() {
	p_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = COLOR;
}
void fragment() {
	// Flat facets from the surface's own slope.
	vec3 nf = normalize(cross(dFdx(p_w), dFdy(p_w)));
	if (nf.z < 0.0) nf = -nf;
	float facing = clamp(nf.z, 0.0, 1.0);
	float fres = pow(1.0 - facing, 2.0);
	vec3 L = normalize(vec3(-0.45, 0.8, 0.45));
	float ndl = max(dot(nf, L), 0.0);
	vec3 nz = texture(noise_tex, p_w.xy * 0.006).rgb;
	vec3 col = mix(deep, body, clamp(0.08 + 0.4 * facing + 0.6 * ndl + 0.15 * (nz.r - 0.5), 0.0, 1.0));
	// Light caught inside, cracks, a frosted skin in places, a glint, a bright rim.
	col += glow * 0.22 * (1.0 - facing) * (0.7 + 0.3 * sin(tm * 2.0 + p_w.x * 0.02));
	float crack = smoothstep(0.84, 0.88, texture(noise_tex, p_w.xy * 0.03 + p_w.z * 0.01).g);
	col = mix(col, vec3(0.92, 0.98, 1.0), crack * 0.45);
	col = mix(col, vec3(0.9, 0.95, 1.0), clamp(vc.r * (0.6 + 0.8 * (nz.b - 0.5)), 0.0, 1.0) * 0.7);
	col += vec3(1.0) * pow(max(dot(nf, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 90.0) * 0.8;
	col = mix(col, vec3(0.88, 0.96, 1.0), fres * 0.35);
	float a = vc.a * mix(0.8, 0.98, fres);
	ALBEDO = col * a;
	ALPHA = a;
}
"""

var rig: RefCounted = null
var mat: ShaderMaterial
var ice_mat: ShaderMaterial
## Spikes and icicles (rebuilt while there are any).
var ice := MeshInstance3D.new()
var ice_mesh := ArrayMesh.new()
var i_pos := PackedVector3Array()
var i_nor := PackedVector3Array()
var i_col := PackedColorArray()
var i_idx := PackedInt32Array()
var body := MeshInstance3D.new()
var head := MeshInstance3D.new()
var tusks := MeshInstance3D.new()
var trunk := MeshInstance3D.new()
var trunk_mesh := ArrayMesh.new()
var shards: Array = []
var uppers: Array = []
var lowers: Array = []
var form := -1
var flash := 0.0
## The additive overlay (core glow, frost blast), under `top`.
var fire := Node2D.new()
var t_pos := PackedVector3Array()
var t_nor := PackedVector3Array()
var t_uv := PackedVector2Array()
var t_col := PackedColorArray()
var t_idx := PackedInt32Array()

func _init() -> void:
	super()
	name = "Mammoth3D"
	mat = shader_mat(MAM_SHADER)
	mat.set_shader_parameter("noise_tex", NOISE)
	for mi in [body, head, tusks, trunk]:
		(mi as MeshInstance3D).material_override = mat
		vp.add_child(mi)
	body.mesh = BODY
	head.mesh = HEAD
	add_brow(head)
	tusks.mesh = make_tusks()
	trunk.mesh = trunk_mesh
	for i in range(4):
		var u := MeshInstance3D.new()
		u.mesh = LEG_UP
		u.material_override = mat
		vp.add_child(u)
		uppers.append(u)
		var l := MeshInstance3D.new()
		l.mesh = LEG_LOW
		l.material_override = mat
		vp.add_child(l)
		lowers.append(l)
	for i in range(2):
		var s := MeshInstance3D.new()
		s.mesh = make_shard(1.0 if i == 0 else -1.0)
		s.material_override = mat
		vp.add_child(s)
		shards.append(s)
	ice_mat = shader_mat(ICE_SHADER)
	ice_mat.set_shader_parameter("noise_tex", NOISE)
	ice.mesh = ice_mesh
	ice.material_override = ice_mat
	vp.add_child(ice)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = add
	fire.name = "Fire"
	fire.draw.connect(_draw_fire)
	add_child(fire)
	move_child(fire, top.get_index())

## --- building (once) ----------------------------------------------------------------------
## A tube along a centreline (points, radii); `g` per point goes to the colour's green channel.
static func tube(pts: PackedVector3Array, radii: PackedFloat32Array, sides: int, m: float, gs: PackedFloat32Array, pos: PackedVector3Array, nor: PackedVector3Array, uv: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> void:
	var base := pos.size()
	var n := pts.size()
	var along := 0.0
	for i in range(n):
		var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := d.cross(Vector3(0, 0, 1))
		if side.length() < 0.01: side = d.cross(Vector3(0, 1, 0))
		side = side.normalized()
		var up := side.cross(d).normalized()
		if i > 0: along += pts[i].distance_to(pts[i - 1])
		for j in range(sides + 1):
			var a := TAU * j / sides
			var o := side * cos(a) + up * sin(a)
			pos.append(pts[i] + o * radii[i])
			nor.append(o)
			uv.append(Vector2(float(j) / sides, along / 200.0))
			col.append(Color(m, gs[i], 1.0, 1.0))
	for i in range(n - 1):
		for j in range(sides):
			var a0 := base + i * (sides + 1) + j
			var b0 := a0 + sides + 1
			# (Both windings: the parts built in code are drawn from either side.)
			idx.append_array(PackedInt32Array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1, a0, a0 + 1, b0, a0 + 1, b0 + 1, b0]))

## Sweep the brow up and back from the eye; the roots sit inside the sculpt.
## Both sides and their amber eyes share one static mesh on the head bone.
func add_brow(bone: MeshInstance3D) -> void:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	# x, y and z locate the plate on the sculpt; w is its half-length.
	var layout := [Vector4(-120,43,64,29),Vector4(-80,55,71,25),Vector4(-116,30,70,12)]
	for side in [-1.0,1.0]:
		for i in layout.size():
			var plate: Vector4 = layout[i]
			var eye := i == 2
			var w := plate.w
			var h := w * (0.40 if eye else 0.32)
			var center := Vector3(plate.x,plate.y,plate.z*side)
			var ridge := center + Vector3(-0.18*w,0.28*h,side*(3.0 if eye else 8.0))
			var rim := PackedVector2Array([Vector2(-w,0),Vector2(-0.47*w,h),Vector2(0.35*w,0.72*h),Vector2(w,-0.72*h),Vector2(0.14*w,-h),Vector2(-0.63*w,-0.5*h)])
			for j in rim.size():
				var slope := 0.08 if eye else 0.35
				var a := center + Vector3(rim[j].x,rim[j].y+slope*rim[j].x,0)
				var end := rim[(j+1)%rim.size()]
				var b := center + Vector3(end.x,end.y+slope*end.x,0)
				var normal := (a-ridge).cross(b-ridge).normalized()
				if normal.z*side < 0.0: normal = -normal
				var base := pos.size()
				pos.append_array(PackedVector3Array([ridge,a,b]))
				for shade in [1.0,0.62,0.82]:
					nor.append(normal)
					col.append(Color(M_EYE if eye else M_SLATE,0.0,shade))
				idx.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+1]))
	var scutes := MeshInstance3D.new()
	var surface := ArrayMesh.new()
	set_surface(surface,pos,idx,nor,PackedVector2Array(),col)
	scutes.mesh = surface
	scutes.material_override = mat
	bone.add_child(scutes)

func make_tusks() -> ArrayMesh:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for side in [1.0, -1.0]:
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		var gs := PackedFloat32Array()
		for i in range(19):
			var t := i / 18.0
			pts.append(Rig.tusk_h(t, side))
			radii.append(lerpf(12.5, 2.0, pow(t, 1.3)))
			gs.append(t)
		tube(pts, radii, 12, M_IVORY, gs, pos, nor, uv, col, idx)
	var m := ArrayMesh.new()
	set_surface(m, pos, idx, nor, uv, col)
	return m

## A jagged shard of ice covering half its crystal (side 1 upper, -1 lower), head-local around
## its hinge (the shard's outer edge).
func make_shard(side: float) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	# Outline in (y, z) from the hinge line (y = 0) to a jagged edge at the crystal's middle.
	var outline: Array = [Vector2(0, -26), Vector2(0, 26), Vector2(-12, 24), Vector2(-21, 11), Vector2(-27, 3), Vector2(-19, -7), Vector2(-26, -16), Vector2(-14, -24)]
	var front := -7.0
	var back := 5.0
	var c := Color(M_ICE, 0.0, 1.0, 1.0)
	var n := outline.size()
	var centre := Vector3(front - 4.0, -14.0 * side, 0.0)
	# Front face (a fan to a raised centre point, so it reads faceted) and back face.
	for i in range(n):
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % n]
		var pa := Vector3(front, a.x * side, a.y)
		var pb := Vector3(front, b.x * side, b.y)
		var fn := (pb - pa).cross(centre - pa).normalized()
		if fn.x > 0.0: fn = -fn
		var base := pos.size()
		pos.append_array(PackedVector3Array([pa, pb, centre]))
		for j in range(3):
			nor.append(fn)
			col.append(c)
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 1]))
		# The side wall.
		var qa := Vector3(back, a.x * side, a.y)
		var qb := Vector3(back, b.x * side, b.y)
		var sn := (pb - pa).cross(qa - pa).normalized()
		base = pos.size()
		pos.append_array(PackedVector3Array([pa, pb, qb, qa]))
		for j in range(4):
			nor.append(sn)
			col.append(c)
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3, base, base + 2, base + 1, base, base + 3, base + 2]))
	var m := ArrayMesh.new()
	set_surface(m, pos, idx, nor, PackedVector2Array(), col)
	return m

## --- ice -----------------------------------------------------------------------------------
static func hash1(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 4.1) * 43758.5453, 1.0)

## A hexagonal crystal of ice from `base` along `dir`: a slightly irregular prism ending in a
## point (`tipf` of its length). `frost` whitens it (colour red), `a` its opacity.
static func crystal(pos: PackedVector3Array, nor: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array, base: Vector3, dir: Vector3, length: float, radius: float, seed: float, tipf: float = 0.35, frost: float = 0.1, a: float = 0.92) -> void:
	if length < 1.0: return
	var d := dir.normalized()
	var u := d.cross(Vector3(0, 0, 1))
	if u.length() < 0.1: u = d.cross(Vector3(1, 0, 0))
	u = u.normalized()
	var v := d.cross(u).normalized()
	var c := Color(frost, 0.0, 0.0, a)
	var i0 := pos.size()
	var shoulder := base + d * length * (1.0 - tipf)
	for ring in range(2):
		var at := base if ring == 0 else shoulder
		var r := radius * (1.0 if ring == 0 else 0.88)
		for j in range(6):
			var ang := j * TAU / 6.0 + seed * 3.0
			var rr := r * (0.82 + 0.3 * hash1(seed * 7.0 + j))
			var o := u * cos(ang) + v * sin(ang)
			pos.append(at + o * rr)
			nor.append(o)
			col.append(c)
	pos.append(base + d * length)
	nor.append(d)
	col.append(c)
	var apex := i0 + 12
	for j in range(6):
		var j2 := (j + 1) % 6
		idx.append_array(PackedInt32Array([i0 + j, i0 + j2, i0 + 6 + j2, i0 + j, i0 + 6 + j2, i0 + 6 + j]))
		idx.append_array(PackedInt32Array([i0 + 6 + j, i0 + 6 + j2, apex]))

## The spikes and icicles now, as crystals.
func sync_ice() -> void:
	var fl: float = Rig.FLOOR
	var kk: float = rig.k
	i_pos.clear()
	i_nor.clear()
	i_col.clear()
	i_idx.clear()
	for s in rig.spikes:
		var h: float = rig.spike_height(s)
		if h < 2.0: continue
		var x: float = s.x
		var seed := x * 0.37
		var g := Vector3(x, -(fl + 10.0), 70.0)
		# A main crystal, two smaller ones splayed either side, and rubble at the foot.
		crystal(i_pos, i_nor, i_col, i_idx, g, Vector3((hash1(seed) - 0.5) * 0.25, 1.0, 0.1), h + 10.0, 21.0 * kk, seed, 0.32, 0.12)
		crystal(i_pos, i_nor, i_col, i_idx, g + Vector3(-15.0 * kk, 0.0, 10.0), Vector3(-0.5, 1.0, 0.2), h * 0.62, 13.0 * kk, seed + 1.0, 0.4, 0.2)
		crystal(i_pos, i_nor, i_col, i_idx, g + Vector3(14.0 * kk, 0.0, -8.0), Vector3(0.42, 1.0, -0.1), h * 0.46, 11.0 * kk, seed + 2.0, 0.4, 0.2)
		crystal(i_pos, i_nor, i_col, i_idx, g + Vector3(-4.0, 6.0, 26.0), Vector3(-1.0, 0.25, 0.6), minf(h, 30.0) * 0.7, 8.0, seed + 3.0, 0.5, 0.4)
	for c in rig.icicles:
		var tip: float = rig.icicle_now(c)
		if is_nan(tip): continue
		var cx: float = c.x
		if float(c.t) > 0.0: cx += sin(float(c.t) * 90.0) * 2.0
		var seed2 := cx * 0.29
		# A long tapering icicle and two smaller ones beside it, hanging point down.
		crystal(i_pos, i_nor, i_col, i_idx, Vector3(cx, -(tip - 160.0), 250.0), Vector3(0, -1, 0), 160.0, 25.0, seed2, 0.75, 0.25)
		crystal(i_pos, i_nor, i_col, i_idx, Vector3(cx - 18.0, -(tip - 150.0), 238.0), Vector3(-0.08, -1, 0), 100.0, 13.0, seed2 + 1.0, 0.7, 0.3)
		crystal(i_pos, i_nor, i_col, i_idx, Vector3(cx + 17.0, -(tip - 150.0), 262.0), Vector3(0.06, -1, 0), 72.0, 11.0, seed2 + 2.0, 0.7, 0.3)
	ice.visible = not i_idx.is_empty()
	if ice.visible: set_surface(ice_mesh, i_pos, i_idx, i_nor, PackedVector2Array(), i_col)

func _process(_delta: float) -> void:
	var e := get_parent()
	if e == null or e.get("mammoth") == null: return
	rig = e.mammoth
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
			mat.set_shader_parameter("fur_col", Color(0.16, 0.17, 0.24))
			mat.set_shader_parameter("tip_col", Color(0.72, 0.85, 1.0))
			mat.set_shader_parameter("ice_col", Color(0.45, 0.72, 1.0))
			mat.set_shader_parameter("glow_col", Color(0.5, 0.8, 1.0))
			mat.set_shader_parameter("ice_tusk", 1.0)
			mat.set_shader_parameter("eyes", 0.9)
		else:
			mat.set_shader_parameter("fur_col", Color(0.34, 0.22, 0.15))
			mat.set_shader_parameter("tip_col", Color(0.78, 0.72, 0.66))
			mat.set_shader_parameter("ice_col", Color(0.55, 0.82, 0.97))
			mat.set_shader_parameter("glow_col", Color(0.55, 0.92, 1.0))
			mat.set_shader_parameter("ice_tusk", 0.0)
			mat.set_shader_parameter("eyes", 0.35)
	mat.set_shader_parameter("tm", rig.clock)
	ice_mat.set_shader_parameter("tm", rig.clock)
	sync_ice()
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("core", 0.25 + 0.75 * rig.crust)
	mat.set_shader_parameter("stone", rig.stone)
	var v: Transform3D = rig.view_t
	var bt: Transform3D = rig.body_t
	var ht: Transform3D = rig.head_t
	body.transform = v * bt
	head.transform = v * ht
	tusks.transform = v * ht
	trunk.transform = v * ht
	# The crust's shards swing apart on hinges above and below the crystal.
	for i in range(2):
		var s := 1.0 if i == 0 else -1.0
		var hinge := Rig.CORE_H + Vector3(-5.0, 26.0 * s, 0.0)
		(shards[i] as MeshInstance3D).transform = v * ht * Transform3D(Basis(Vector3(0, 0, 1), -s * rig.crust * 1.2), hinge)
	for i in range(4):
		var h: Vector3 = rig.hip_w[i]
		var kn: Vector3 = rig.knee_m[i]
		var an: Vector3 = rig.ankle_m[i]
		(uppers[i] as MeshInstance3D).transform = v * Transform3D(along(h, kn), h)
		(lowers[i] as MeshInstance3D).transform = v * Transform3D(along(kn, an), kn)
	# The trunk, rebuilt along the rig's centreline.
	t_pos.clear()
	t_nor.clear()
	t_uv.clear()
	t_col.clear()
	t_idx.clear()
	var pts: PackedVector3Array = rig.trunk_h
	var radii := PackedFloat32Array()
	var gs := PackedFloat32Array()
	var n := pts.size()
	for i in range(n):
		var t := float(i) / (n - 1)
		radii.append(lerpf(21.0, 8.5, t) + (3.0 if i == n - 1 else 0.0))
		gs.append(0.2)
	tube(pts, radii, 10, M_TRUNK, gs, t_pos, t_nor, t_uv, t_col, t_idx)
	set_surface(trunk_mesh, t_pos, t_idx, t_nor, t_uv, t_col)

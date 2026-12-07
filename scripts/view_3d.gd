extends Node2D
## A boss rendered in real 3D (the Leviathan, the Phoenix). The fight logic stays in the boss's
## rig; a subclass builds and moves the 3D model from the rig's state each frame. The model lives
## in a small 3D world of its own, in a transparent viewport over the whole playfield (the entity
## sits at the screen's centre), seen by an orthographic camera so 3D units are screen pixels
## (x right, y UP, z toward the viewer). Materials light themselves in the shader (LIGHT below):
## no scene lights, no shadows, 2× MSAA. `top` draws 2D overlays (warnings, halos) above it.
const Quality = preload("res://scripts/quality.gd")
const W := 1280.0
const H := 720.0

## Shared lighting: a key light from above left, a cool fill from below right, glossy highlights,
## a fresnel rim, and caustics (rippling light) playing over upward-facing surfaces. Relief bends
## the normals per pixel (bump). Shaders include it with `%s`.
const LIGHT := """
const vec3 L = normalize(vec3(-0.35, 0.8, 0.5));
const vec3 F = normalize(vec3(0.5, -0.6, 0.6));
const vec3 HV = normalize(vec3(-0.35, 0.8, 1.5));
float caustic(vec2 p, float tm) {
	p *= 0.016;
	float a = sin(p.x * 3.1 + tm * 1.3 + sin(p.y * 2.3 + tm * 0.7) * 1.4);
	float b = sin(p.y * 2.7 - tm * 1.1 + sin(p.x * 1.9 - tm * 0.9) * 1.6);
	float c = sin((p.x + p.y) * 2.2 + tm * 0.8 + sin(p.x * 1.3 - tm) * 0.8);
	float v = (a + b + c) / 3.0;
	return pow(1.0 - abs(v), 7.0);
}
vec3 bump(vec3 n, vec3 p, float h, float strength) {
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - strength * grad);
}
vec3 shade_px(vec3 alb, vec3 n, vec3 p, float tm, float gloss, float spec, vec3 rimc, float rim) {
	float ndl = dot(n, L);
	float c = caustic(p.xy, tm) * smoothstep(-0.3, 0.7, n.y);
	vec3 col = alb * (0.14 + 1.05 * max(ndl, 0.0) * (0.8 + 0.8 * c));
	col += alb * max(dot(n, F), 0.0) * vec3(0.1, 0.26, 0.36);
	col += vec3(0.8, 1.0, 1.0) * pow(max(dot(n, HV), 0.0), gloss) * spec * (0.7 + 0.8 * c);
	col += rimc * pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0) * rim;
	return col;
}
"""

var vp: SubViewport
var cam: Camera3D
## The overlay above the 3D model (warnings, glows).
var top := Node2D.new()

func _init() -> void:
	material = CanvasItemMaterial.new()
	(material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	vp.msaa_3d = Quality.msaa()
	vp.size = Vector2i(int(W * Quality.view_scale()), int(H * Quality.view_scale()))
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = H
	cam.near = 1.0
	cam.far = 4000.0
	cam.position = Vector3(0.0, 0.0, 2000.0)
	vp.add_child(cam)
	add_child(vp)
	top.name = "Top"
	top.draw.connect(_draw_top)
	add_child(top)

## Shaders are shared by every instance (and kept for the session), so each is compiled once:
## see warm_up().
static var shaders := {}
static func shader_mat(code: String) -> ShaderMaterial:
	var s: Shader = shaders.get(code)
	if s == null:
		s = Shader.new()
		s.code = code
		shaders[code] = s
	var m := ShaderMaterial.new()
	m.shader = s
	return m

## Warm views parked for the next boss of each kind (key: "phoenix", ...).
static var spare := {}

## Renders a boss view out of sight for half a second, so its shaders are compiled and its
## meshes, buffers and render target are on the GPU, then parks it (hidden, not rendering) for
## the boss to take: see take(). The boss then shows the very view that was warmed, so nothing is
## compiled or allocated when it arrives (phone GPU drivers could still stall on a fresh view).
## `rig` is a configured rig posed in view. Does nothing if a view is already parked.
static func warm_up(parent: Node, view: Node2D, rig: RefCounted, key: String) -> void:
	# (Untyped: a parked view is freed along with the game that held it.)
	var parked = spare.get(key)
	if parked != null and is_instance_valid(parked):
		view.free()
		return
	spare[key] = view
	view.set("rig", rig)
	# (Nearly transparent rather than hidden: a fully transparent item is skipped, and its canvas
	# materials would not be warmed up. At the screen's centre, like a boss.)
	view.modulate = Color(1, 1, 1, 0.004)
	view.position = Vector2(W * 0.5, H * 0.5)
	view.set_process(false)
	parent.add_child(view)
	view.call("sync")
	# Several real frames (drivers can finish compiling on later draws), then park it.
	parent.get_tree().create_timer(0.5).timeout.connect(park.bind(key))

## Parks the warm view for `key` (unless a boss has taken it meanwhile).
static func park(key: String) -> void:
	var view = spare.get(key)
	if view != null and is_instance_valid(view) and view.modulate.a < 0.01:
		view.visible = false
		view.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

## The parked warm view for `key` (ready to add to a boss), or null if there is none.
static func take(key: String) -> Node2D:
	var view = spare.get(key)
	spare.erase(key)
	if view == null or not is_instance_valid(view): return null
	if view.get_parent() != null: view.get_parent().remove_child(view)
	view.visible = true
	view.modulate = Color.WHITE
	view.position = Vector2.ZERO
	view.set_process(true)
	view.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return view

## A dynamic mesh surface from arrays (the arrays are indexed by Mesh.ARRAY_*).
static func set_surface(mesh: ArrayMesh, pos: PackedVector3Array, idx: PackedInt32Array, nor: PackedVector3Array = PackedVector3Array(), uv: PackedVector2Array = PackedVector2Array(), col: PackedColorArray = PackedColorArray()) -> void:
	mesh.clear_surfaces()
	if idx.is_empty(): return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	if not nor.is_empty(): arrays[Mesh.ARRAY_NORMAL] = nor
	if not uv.is_empty(): arrays[Mesh.ARRAY_TEX_UV] = uv
	if not col.is_empty(): arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## The 3D is rendered at the playfield's own size (like the rest of the game, which is 1280×720
## scaled to the screen): rendering it sharper on big screens cost laptops' GPUs dearly.
## On LOW graphics quality it renders at a lower resolution (Quality.view_scale) without
## antialiasing.
const QUALITY := 1.0
func _ready() -> void:
	apply_quality()

func apply_quality() -> void:
	var q := QUALITY * Quality.view_scale()
	vp.size = Vector2i(int(W * q), int(H * q))
	vp.msaa_3d = Quality.msaa()

## After the quality setting changes: the parked warm views follow it too.
static func apply_quality_all() -> void:
	for key in spare:
		var view = spare[key]
		if view != null and is_instance_valid(view): view.apply_quality()

## (sf98) Out of sight: its viewport stops rendering and nothing is drawn (its overlay still is).
var asleep := false
func _draw() -> void:
	if shared or asleep: return
	draw_texture_rect(vp.get_texture(), Rect2(-W * 0.5, -H * 0.5, W, H), false)

## (sf98) Renders this model in another view's 3D world (the Leviathan's twin in its AMBUSH): its
## own viewport never renders, so a second boss costs no second full-screen 3D pass. Call before
## adding it to the tree. Both views must sit at the same place (the twin sits on the boss).
var shared := false
func share_world(main: Node2D) -> void:
	shared = true
	for c in vp.get_children():
		if c is WorldEnvironment:
			vp.remove_child(c)
			c.free()
	vp.own_world_3d = false
	vp.world_3d = main.vp.find_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

## A 3D point (model units = screen px, y up) as an entity-local 2D point.
static func to_2d(p: Vector3) -> Vector2:
	return Vector2(p.x, -p.y)

func _draw_top() -> void:
	pass

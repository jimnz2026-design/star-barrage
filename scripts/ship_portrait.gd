extends Node
## (sf106) Crisp pictures of the Kestrel for the menus — the home screen's portrait, the loadout's
## ship and part thumbnails, the results panel's next purchase — rendered from the 3D model
## (kestrel_3d.gd) once each, off screen, copied to a plain texture, and the 3D scene freed at
## once. No 3D view stays alive: each picture costs one frame of 3D the first time it is asked for
## and nothing after (the cache keeps them for the session). A loadout change asks for a new
## portrait; the old ones stay cached, so switching back is free.
##
## Callers ask with `get_pic(key-ish args)`: they get the picture if it is ready, or null (and it
## is queued) and draw a stand-in meanwhile; `changed` fires when a picture arrives. Headless runs
## (the tests) never render: they always get null and draw the stand-in.
signal changed
const Kestrel3D = preload("res://scripts/kestrel_3d.gd")
const Progression = preload("res://scripts/progression.gd")
const Art = preload("res://scripts/ship_art.gd")

## [yaw, pitch, distance] per view; the target is the part's focus point (or the body's middle).
const VIEWS := {
	"hero": [0.5, 0.2, 7.4],
	"side": [0.0, 0.05, 9.8],
	"weapon": [0.62, 0.16, 4.3],
	"hull": [0.45, 0.22, 9.0],
	"utility": [0.5, 0.42, 4.6],
}

static var _inst: Node = null
var cache := {}
var queue: Array = []
var busy := false

## The shared renderer (made on first use, a child of the scene root, so it outlives screens).
static func service(from: Node) -> Node:
	if _inst == null or not is_instance_valid(_inst):
		if from == null or not from.is_inside_tree(): return null
		_inst = (load("res://scripts/ship_portrait.gd") as GDScript).new()
		_inst.name = "ShipPortraits"
		from.get_tree().root.add_child.call_deferred(_inst)
	return _inst

static func can_render() -> bool:
	return DisplayServer.get_name() != "headless"

## The key for a loadout seen from `view` at `px` pixels.
static func key_for(gear: Dictionary, view: String, px: Vector2i) -> String:
	return "%s/%s/%s/%dx%d" % [view, gear.get("hull", "standard"), gear.get("utility", "salvage"), px.x, px.y]

## {"tex": Texture2D, "anchors": {slot: Vector2 in 0..1 of the picture}} or {} while not ready.
func get_pic(gear: Dictionary, view: String, px: Vector2i, urgent: bool = false) -> Dictionary:
	if not can_render(): return {}
	var k := key_for(gear, view, px)
	if cache.has(k): return cache[k]
	if view in ["hero", "hull", "side", "weapon"]:
		cache[k] = _fleet_portrait(gear, view, px)
		return cache[k]
	for job in queue:
		if job[0] == k: return {}
	# A screen's main picture jumps the queue (the thumbnails can wait a frame or two).
	if urgent: queue.push_front([k, gear.duplicate(), view, px])
	else: queue.append([k, gear.duplicate(), view, px])
	if not busy: _next.call_deferred()
	return {}

func _next() -> void:
	if busy or queue.is_empty() or not is_inside_tree(): return
	busy = true
	var job: Array = queue.pop_front()
	var entry := await _render(job[1], job[2], job[3])
	if not entry.is_empty(): cache[job[0]] = entry
	busy = false
	changed.emit()
	if not queue.is_empty(): _next.call_deferred()

func _render(gear: Dictionary, view: String, px: Vector2i) -> Dictionary:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = px
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.05
	cam.far = 100.0
	vp.add_child(cam)
	var model: Kestrel3D = Kestrel3D.new(gear)
	model.set_process(false)
	vp.add_child(model)
	add_child(vp)
	await get_tree().process_frame
	if not is_instance_valid(model): return {}
	var v: Array = VIEWS.get(view, VIEWS.hero)
	var part := view if view in ["weapon", "utility"] else ""
	var target := Kestrel3D.d3(241, 124)
	var dist: float = v[2]
	var aspect := float(px.x) / float(px.y)
	if part != "":
		# A part's close-up: framed on the part's own bounds.
		var box := bounds(model.weapon_node if part == "weapon" else model.utility_node)
		target = box.get_center()
		var radius := maxf(box.size.length() * 0.5, 0.3)
		dist = radius / sin(deg_to_rad(cam.fov * 0.5) * minf(1.0, aspect)) * 0.95
	elif aspect < 1.7:
		# Narrow pictures back off so the whole ship fits across.
		dist *= 1.7 / aspect
	var b := Basis(Vector3.UP, v[0]) * Basis(Vector3.RIGHT, -v[1])
	cam.position = target + b * Vector3(0, 0, dist)
	cam.look_at(target, Vector3.UP)
	model.clock = 0.35
	model._process(0.0)
	# (Idle muzzle flashes are dark quads: on a clear background they would show as squares.)
	for f in model.parts.get("flashes", []): (f as Node3D).visible = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var anchors := {}
	for s in ["weapon", "hull", "utility"]:
		anchors[s] = cam.unproject_position(model.focus_point(s)) / Vector2(px)
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty(): return {}
	return {"tex": ImageTexture.create_from_image(img), "anchors": anchors}

## The same painted hull and gun used in flight, with a transparent margin fitted to the UI.
## An AtlasTexture shares the sheet on the GPU, including when the shop lists every hull.
func _fleet_portrait(gear: Dictionary, view: String, px: Vector2i) -> Dictionary:
	var paint := Art.paint_of(gear)
	var content := Rect2(paint.bounds)
	var muzzle := (Art.CELL * 0.5 + Art.MUZZLE) * 4.0
	if view == "weapon":
		content = content.intersection(Rect2(muzzle - Vector2(140, 65), Vector2(158, 130)))
	var fit := minf(px.x / content.size.x, px.y / content.size.y) * 0.94
	var canvas := Vector2(px) / fit
	var padding := (canvas - content.size) * 0.5
	var texture := AtlasTexture.new()
	texture.atlas = paint.get("portrait", Art.BIG)
	var origin := Vector2.ZERO
	if paint.has("big"):
		var index := int(paint.big)
		origin = Vector2(index % Art.PORTRAIT_COLUMNS, floori(float(index) / Art.PORTRAIT_COLUMNS)) * Art.BIG_CELL
	texture.region = Rect2(origin + content.position, content.size)
	texture.margin = Rect2(padding, padding * 2.0)
	texture.filter_clip = true
	return {"tex": texture, "anchors": {"weapon": (muzzle - content.position + padding) / canvas,
		"hull": Vector2(0.5, 0.5), "utility": Vector2(0.4, 0.3)}}

## The world-space bounds of every mesh under `n`.
static func bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible or mi.mesh == null: continue
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

## A part's thumbnail: the ship with `id` fitted in place of what `base` has, seen at that part.
func part_pic(base: Dictionary, id: String, px: Vector2i) -> Dictionary:
	var g := base.duplicate()
	var slot: String = Progression.GEAR[id].slot
	g[slot] = id
	return get_pic(g, slot, px)

## What to draw until a picture is ready (or always, headless): the flight sprite, fitted with the
## same parts, as large as fits `box` on whole pixels.
static func stand_in(n: CanvasItem, box: Rect2, gear: Dictionary) -> void:
	var k := clampf(floorf(minf(box.size.x / 140.0, box.size.y / 84.0)), 1.0, 4.0)
	Art.player_ship(n, box.get_center(), 26.0 * k, {}, Color.WHITE, 0.35, "kestrel", false, gear)

extends Node2D
## (sf100) The hangar's close-up viewer: the Kestrel (and the companion) as detailed 3D models.
## Opened from LOADOUT's 3D VIEW and COMPANION buttons (hangar.gd), over the whole screen.
## (sf107: those buttons are gone, as the loadout now shows the ship and its companion itself; the
## viewer is kept, unused by the menus.)
##   Drag to turn the model, pinch (or the mouse wheel) to zoom, RESET for the gameplay side view.
##   WEAPON / HULL / UTILITY swing the camera to that part; ◀ ▶ preview the slot's other parts —
##   bought or not — without spending shards or changing the saved loadout (buying stays in
##   LOADOUT, which opens on the last part previewed here).
##   The run button (sf106: named for what is in view — TEST FIRE, LIFT PLATES, RUN SCANNER, TEST
##   DASH, RAISE SHIELD, TEST ATTACK; it was ACTIVATE) runs the mechanisms: the weapon cycles, the utility runs, the engine opens up and,
##   with the hull focused, the plates lift off the frame.
##   COMPANION: the Wingman or the baby void manta for the companion slot, and the manta's unlock.
## Nothing of it exists while it is closed: the game creates it on open and frees it on close, so
## its 3D viewport only ever renders while it is on screen.
signal closed
const Unlocks = preload("res://scripts/unlocks.gd")
const Progression = preload("res://scripts/progression.gd")
const Kestrel3D = preload("res://scripts/kestrel_3d.gd")
const Manta3D = preload("res://scripts/manta_3d.gd")
const Quality = preload("res://scripts/quality.gd")
const Kit = preload("res://scripts/mesh_kit.gd")
const Ui = preload("res://scripts/ui_style.gd")
const UiButton = preload("res://scripts/ui_button.gd")
const VIEW := Rect2(60, 165, 820, 455)
const SIDE_DIST := 10.5
## Camera presets: [yaw, pitch, distance, target part].
const PRESETS := {
	"reset": [0.0, 0.0, SIDE_DIST, ""],
	"weapon": [0.5, 0.12, 4.4, "weapon"],
	"hull": [-0.55, 0.32, 8.6, "hull"],
	"utility": [0.65, 0.5, 4.8, "utility"],
	"manta": [-0.3, 0.75, 7.6, ""],
}

var profile: RefCounted
var tab := "kestrel"
## The loadout shown (the pilot's, with previewed parts swapped in) and the slot last focused.
var preview := {}
var slot := "weapon"
var comp_preview := "wingman"
var active := false
var notice := ""
var font := ThemeDB.fallback_font
var controls: Array[Button] = []

var vp: SubViewport
var cam: Camera3D
var model: Node3D
## The camera: current and wanted yaw, pitch, distance and target.
var yaw := 0.0
var pitch := 0.0
var dist := SIDE_DIST
var target := Vector3.ZERO
var want := [0.0, 0.0, SIDE_DIST, Vector3.ZERO]
var touches := {}
var tap_from := Vector2.ZERO
var tap_moved := 0.0

func _init() -> void:
	z_index = 40

## Opens on the hangar's slot and part (`part` is previewed even if not owned).
func setup(pilot: RefCounted, hangar_slot: String, part: String, start_tab: String = "kestrel") -> void:
	profile = pilot
	preview = profile.equipment.duplicate()
	slot = hangar_slot if Progression.SLOTS.has(hangar_slot) else "weapon"
	if Progression.GEAR.has(part) and Progression.GEAR[part].slot == slot: preview[slot] = part
	comp_preview = profile.companion
	tab = start_tab
	build_view()
	show_tab(tab)

func build_view() -> void:
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# (A still close-up: it can afford 4× antialiasing; LOW keeps 2×.)
	vp.msaa_3d = Viewport.MSAA_2X if Quality.low else Viewport.MSAA_4X
	var k := 1.0
	if is_inside_tree(): k = clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 2.0)
	vp.size = Vector2i((VIEW.size * k * Quality.view_scale()).round())
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c1821")
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.05
	cam.far = 100.0
	vp.add_child(cam)
	vp_root()
	add_child(vp)

func vp_root() -> Node3D:
	var root: Node3D = vp.get_node_or_null("Stage")
	if root == null:
		root = Node3D.new()
		root.name = "Stage"
		vp.add_child(root)
	return root

## --- tabs and models ------------------------------------------------------------------------------
func show_tab(value: String) -> void:
	tab = value
	active = false
	if model != null:
		model.queue_free()
		model = null
	var showing_manta := tab == "companion" and comp_preview == "manta"
	if showing_manta:
		model = Manta3D.new(profile.manta_markings())
		model.scale = Vector3.ONE * 1.6
		vp_root().add_child(model)
		preset("manta", true)
	else:
		model = Kestrel3D.new(preview if tab == "kestrel" else profile.equipment)
		vp_root().add_child(model)
		preset("reset", true)
	refresh()

func preset(id: String, snap: bool = false) -> void:
	var p: Array = PRESETS[id]
	var tgt := Vector3.ZERO
	if model is Kestrel3D:
		tgt = (model as Kestrel3D).focus_point(p[3]) if p[3] != "" else Kestrel3D.d3(241, 124)
		(model as Kestrel3D).focus = p[3]
	want = [p[0], p[1], p[2], tgt]
	if snap:
		yaw = p[0]
		pitch = p[1]
		dist = p[2]
		target = tgt

func focus_slot(value: String) -> void:
	slot = value
	preset(value)
	refresh()

## Previews the slot's previous / next part (owned or not): nothing is bought or saved.
func cycle(step: int) -> void:
	var ids: Array = []
	for id in Progression.GEAR:
		if Progression.GEAR[id].slot == slot: ids.append(id)
	var i := ids.find(preview[slot])
	preview[slot] = ids[posmod(i + step, ids.size())]
	(model as Kestrel3D).set_gear(preview)
	(model as Kestrel3D).active = active
	preset(slot)
	refresh()

func toggle_active() -> void:
	active = not active
	if model != null: model.set("active", active)
	refresh()

func pick_companion(id: String) -> void:
	comp_preview = id
	show_tab("companion")

## The companion slot's button: unlock the manta (one-time) or fly with the previewed companion.
func companion_action() -> void:
	if comp_preview == "manta" and not profile.manta_unlocked():
		notice = ("Locked: " + Unlocks.text("manta")) if Unlocks.earned("manta") else ("The void manta is yours." if profile.buy_manta() else "Unlock unavailable.")
	elif profile.set_companion(comp_preview):
		notice = "The %s takes the companion slot." % ("void manta" if comp_preview == "manta" else "Wingman")
	else:
		notice = "Could not save the companion."
	refresh()

func close() -> void:
	closed.emit()

## --- buttons ---------------------------------------------------------------------------------------
func button(at: Vector2, size_: Vector2, caption: String, action: Callable, on: bool = false, glyph: String = "") -> Button:
	var b := UiButton.new()
	b.position = at
	b.size = size_
	b.text = caption
	# (sf106) The shared menu style: the chosen tab or slot is "selected".
	Ui.style_button(b, "selected" if on else "secondary", 19)
	if glyph != "":
		b.glyph = glyph
		b.glyph_col = Ui.MINT
		b.centre_glyph = true
		Ui.pad_left(b, b.glyph_size * 2.0 + 12.0)
	b.pressed.connect(action)
	add_child(b)
	controls.append(b)
	return b

## (sf106) What the run button does, said plainly for what is in view.
func action_label() -> String:
	if active: return "STOP"
	if tab == "companion": return "TEST ATTACK" if comp_preview == "manta" else "TEST FIRE"
	match slot:
		"hull": return "LIFT PLATES"
		"utility":
			return {"salvage": "RUN SCANNER", "dash": "TEST DASH", "halo": "RAISE SHIELD"}.get(String(preview.get("utility", "")), "RUN")
	return "TEST FIRE"

func refresh() -> void:
	for b in controls:
		b.hide()
		b.queue_free()
	controls.clear()
	button(Vector2(60, 100), Vector2(200, 52), "KESTREL", show_tab.bind("kestrel"), tab == "kestrel")
	button(Vector2(270, 100), Vector2(220, 52), "COMPANION", show_tab.bind("companion"), tab == "companion", "companion")
	var x := 905.0
	if tab == "kestrel":
		for i in range(Progression.SLOTS.size()):
			var key: String = Progression.SLOTS[i]
			button(Vector2(x, 186 + i * 62), Vector2(315, 54), key.to_upper(), focus_slot.bind(key), key == slot, key)
		button(Vector2(x, 380), Vector2(60, 54), "<", cycle.bind(-1))
		button(Vector2(x + 255, 380), Vector2(60, 54), ">", cycle.bind(1))
	else:
		button(Vector2(x, 186), Vector2(315, 54), "WINGMAN", pick_companion.bind("wingman"), comp_preview == "wingman")
		button(Vector2(x, 248), Vector2(315, 54), "VOID MANTA", pick_companion.bind("manta"), comp_preview == "manta")
		var caption := "IN THE SLOT"
		var enabled := false
		if comp_preview != profile.companion:
			if comp_preview == "manta" and not profile.manta_unlocked():
				caption = "UNLOCK / %d SHARDS" % Progression.MANTA_COST
				enabled = profile.credits >= Progression.MANTA_COST
			else:
				caption = "FLY WITH THE %s" % ("MANTA" if comp_preview == "manta" else "WINGMAN")
				enabled = true
		var act := button(Vector2(x, 310), Vector2(315, 54), caption, companion_action)
		act.disabled = not enabled or not profile.save_error.is_empty()
	button(Vector2(x, 446), Vector2(120, 54), "RESET", func(): preset("manta" if model is Manta3D else "reset"))
	var run := button(Vector2(x + 130, 446), Vector2(185, 54), action_label(), toggle_active, active, "fire" if not active else "pause")
	run.add_theme_font_size_override("font_size", 17)
	button(Vector2(60, 640), Vector2(200, 56), "CLOSE", close, false, "back")
	queue_redraw()

## --- input: drag to turn, pinch / wheel to zoom, tap the manta ---------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if not visible: return
	var local := make_input_local(event)
	var at: Vector2 = local.get("position") if (local is InputEventMouseButton or local is InputEventScreenTouch or local is InputEventScreenDrag) else Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and VIEW.has_point(at):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom(1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom(1.0 / 1.12)
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed and VIEW.has_point(at):
			touches[event.index] = at
			if touches.size() == 1:
				tap_from = at
				tap_moved = 0.0
			get_viewport().set_input_as_handled()
		elif not event.pressed and touches.has(event.index):
			touches.erase(event.index)
			if touches.is_empty() and tap_moved < 12.0: tap(at)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and touches.has(event.index):
		var before: Vector2 = touches[event.index]
		touches[event.index] = at
		if touches.size() >= 2:
			# Pinch: the distance between the first two fingers.
			var keys := touches.keys()
			var other: Vector2 = touches[keys[1] if keys[0] == event.index else keys[0]]
			var d0 := before.distance_to(other)
			var d1 := at.distance_to(other)
			if d0 > 4.0: zoom(d1 / d0)
			tap_moved = 99.0
		else:
			var rel := at - before
			tap_moved += rel.length()
			want[0] = float(want[0]) - rel.x * 0.009
			want[1] = clampf(float(want[1]) + rel.y * 0.007, -1.25, 1.25)
			yaw = want[0]
			pitch = want[1]
		get_viewport().set_input_as_handled()

func zoom(factor: float) -> void:
	want[2] = clampf(float(want[2]) / factor, 1.6, 12.0)

func tap(at: Vector2) -> void:
	if model is Manta3D:
		var p := cam.unproject_position((model as Node3D).global_position)
		var s := VIEW.size / Vector2(vp.size)
		if (VIEW.position + p * s).distance_to(at) < 150.0: (model as Manta3D).poke()

## --- the camera and drawing -----------------------------------------------------------------------
func _process(delta: float) -> void:
	if not visible or cam == null: return
	var k := 1.0 - exp(-8.0 * delta)
	yaw = lerp_angle(yaw, float(want[0]), k)
	pitch = lerpf(pitch, float(want[1]), k)
	dist = lerpf(dist, float(want[2]), k)
	target = target.lerp(want[3], k)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	cam.position = target + b * Vector3(0, 0, dist)
	cam.look_at(target, Vector3.UP)
	queue_redraw()

func text(at: Vector2, message: String, size_: int = 18, color: Color = Color("c8e6e5")) -> void:
	draw_string(font, at, message, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, color)

## (sf106) "equipped", "owned" (previewed, not fitted) or "preview" (not owned).
func part_state(id: String, s: String) -> String:
	if profile.equipment[s] == id: return "equipped"
	if profile.gear_owned.has(id): return "owned"
	return "preview"

## (sf131) A look not owned: its goal's tag (looks are earned), or its price.
func not_owned_label(id: String) -> String:
	if Unlocks.earned(id): return "%s  ·  LOCKED" % Unlocks.tag(id)
	return "%d  ·  NOT OWNED" % Progression.GEAR[id].cost

## A part's state as a compact badge (mint: equipped; outlined: owned; gold: its price).
func state_badge(at: Vector2, id: String, s: String) -> void:
	match part_state(id, s):
		"equipped": Ui.badge(self, at, "EQUIPPED", Ui.MINT, 15, "check")
		"owned": Ui.badge(self, at, "OWNED", Ui.SUB, 15, "", false)
		_: Ui.badge(self, at, not_owned_label(id), Ui.GOLD, 15, "lock" if Unlocks.earned(id) else "shard", false)

func _draw() -> void:
	if profile == null: return
	draw_rect(Rect2(0, 0, 1280, 720), Color("07131e"))
	Ui.text(self, Vector2(60, 40), "SHIP", 15, Ui.SUB, true)
	Ui.text(self, Vector2(60, 76), "CLOSE-UP", 30, Ui.TEXT, true)
	var shards := "%d" % profile.credits
	var pill := Rect2(Vector2(1220 - Ui.width(shards, 24, true) - 64, 30), Vector2(Ui.width(shards, 24, true) + 64, 48))
	Ui.panel(self, pill, Color(0.03, 0.08, 0.12, 0.85), Color(Ui.GOLD, 0.45), 24)
	Ui.icon(self, "shard", pill.position + Vector2(26, 24), 10.0, Ui.GOLD)
	Ui.text(self, pill.position + Vector2(46, 33), shards, 24, Ui.GOLD, true)
	if vp != null:
		draw_texture_rect(vp.get_texture(), VIEW, false)
	Ui.panel(self, VIEW.grow(1.0), Color(0, 0, 0, 0), Color(Ui.OUTLINE, 0.6), 4)
	var x := 905.0
	if tab == "kestrel":
		Ui.text(self, Vector2(x, 172), "FOCUS AND PREVIEW", 15, Ui.SUB, true)
		Ui.centered(self, x + 157, 414, Progression.GEAR[preview[slot]].name.to_upper(), 17, Ui.TEXT, true)
		# Each slot: the part shown, and a badge saying whether it is equipped, owned or not yet.
		var y := 534.0
		for s in Progression.SLOTS:
			var id: String = preview[s]
			Ui.text(self, Vector2(x, y), Progression.GEAR[id].name, 16, Ui.MINT if s == slot else Ui.TEXT, s == slot)
			var bw := 0.0
			match part_state(id, s):
				"equipped": bw = Ui.width("EQUIPPED", 15, true) + 37.25
				"owned": bw = Ui.width("OWNED", 15, true) + 20.0
				_: bw = Ui.width(not_owned_label(id), 15, true) + 37.25
			state_badge(Vector2(1220 - bw, y - 21), id, s)
			y += 36.0
		# The preview badge over the view.
		var previewing := false
		for s in Progression.SLOTS: previewing = previewing or preview[s] != profile.equipment[s]
		if previewing: badge("PREVIEW — NOT YOUR SAVED SHIP")
	else:
		Ui.text(self, Vector2(x, 172), "COMPANION SLOT", 15, Ui.SUB, true)
		var lines: Array
		if comp_preview == "manta":
			lines = ["The baby void manta swims behind", "and above the ship. Same damage", "and fire rate as the Wingman skill.",
				"Markings: %d of 3 (worlds cleared)." % profile.manta_markings()]
			if not profile.manta_unlocked(): lines.append("Or clear World %d to unlock it." % Progression.MANTA_WORLD)
			else: lines.append("Tap it to say hello.")
		else:
			lines = ["The mechanical Wingman: a small", "copy of your Kestrel. It joins with", "the Wingman skill, as before."]
		for i in range(lines.size()):
			text(Vector2(x, 532 + i * 21), lines[i], 15, Ui.SUB)
		if comp_preview != profile.companion: badge("PREVIEW — NOT IN THE SLOT")
	text(Vector2(280, 676), notice if not notice.is_empty() else "Drag to turn · pinch or scroll to zoom · RESET for the side view", 17, Ui.GOLD if not notice.is_empty() else Ui.SUB)

func badge(message: String) -> void:
	Ui.badge(self, VIEW.position + Vector2(14, 15), message, Ui.GOLD, 15, "", false)

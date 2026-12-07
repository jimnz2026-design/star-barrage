extends Control
## Only the chosen encounter is loaded here. Gameplay and its art load behind it.
const Ui = preload("res://scripts/ui_style.gd")
const Scenery = preload("res://scripts/background.gd")
const MapData = preload("res://scripts/star_map_data.gd")
const MAIN := "res://scenes/main.tscn"
const DISPLAY_TIME := 1.7
const INKS := [Color("efb65e"), Color("76dbd5"), Color("c4a6ff"), Color("f4ac78"), Color("ff955a"), Color("a3e3ff")]
var feature: int
var planet: Dictionary
var ink: Color
var background: Texture2D
var portrait: Texture2D
var shade: GradientTexture2D
var title_font: FontVariation
var elapsed := 0.0
var loading := false
var skip := false

func _ready() -> void:
	if OS.has_feature("surge_test") or "--surge-test" in OS.get_cmdline_user_args():
		set_process(false)
		get_tree().change_scene_to_file.call_deferred("res://scenes/surge_test.tscn")
		return
	var picker := RandomNumberGenerator.new()
	picker.randomize()
	feature = picker.randi_range(1, MapData.BOSSES.size())
	for index in MapData.PLANETS.size():
		var candidate: Dictionary = MapData.PLANETS[index]
		if candidate.regions.any(func(r): return r.world == feature):
			planet = candidate
			ink = INKS[index]
			break
	portrait = load("res://assets/encounters/boss-%02d.webp" % feature)
	background = load(Scenery.REGION_SCENERY.get(feature, "res://assets/w2-sector-1.png"))
	title_font = FontVariation.new()
	title_font.base_font = ThemeDB.fallback_font
	title_font.variation_embolden = 0.9
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.68, 1.0])
	gradient.colors = PackedColorArray([Color("05101bfa"), Color("08111eea"), Color("0a182037"), Color("09141e60")])
	shade = GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 256
	shade.height = 1
	shade.fill_to = Vector2.RIGHT
	queue_redraw()
	await get_tree().process_frame
	if not is_inside_tree(): return
	var error := ResourceLoader.load_threaded_request(MAIN, "PackedScene")
	if error == OK:
		loading = true
	else:
		get_tree().change_scene_to_file.call_deferred(MAIN)

func _process(delta: float) -> void:
	elapsed += delta
	if not loading or (not skip and elapsed < DISPLAY_TIME): return
	match ResourceLoader.load_threaded_get_status(MAIN):
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(MAIN))
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			set_process(false)
			get_tree().change_scene_to_file(MAIN)

func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		skip = true
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if portrait == null or background == null: return
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1280, 720))
	var screen := Rect2(0, 0, 1280, 720)
	var scene_size := background.get_size()
	var crop := Vector2(1280, 720) * minf(scene_size.x / 1280.0, scene_size.y / 720.0)
	draw_texture_rect_region(background, screen, Rect2((scene_size - crop) * 0.5, crop), Color("b8c5ca"))
	draw_texture_rect(shade, screen, false)
	var extent := portrait.get_size()
	extent *= minf(685.0 / extent.x, 515.0 / extent.y)
	var hero := Rect2(Vector2(896, 354) - extent * 0.5, extent)
	draw_texture_rect(portrait, Rect2(hero.position + Vector2(6, 12), extent), false, Color(0.02, 0.03, 0.05, 0.42))
	draw_texture_rect(portrait, hero, false)
	draw_rect(Rect2(0, 0, 1280, 34), Color("07101a"))
	draw_rect(Rect2(0, 654, 1280, 66), Color("07101a"))
	Ui.text(self, Vector2(62, 92), "STAR BARRAGE", 25, Ui.TEXT, true)
	draw_line(Vector2(63, 353), Vector2(112, 353), ink, 3)
	Ui.text(self, Vector2(63, 391), planet.name + "   /   " + MapData.WORLD_NAMES[feature - 1], 19, ink, true)
	var boss_name: String = "VEILWING" if feature == 5 else MapData.BOSSES[feature - 1]
	var font_size := 76
	while title_font.get_string_size(boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 570:
		font_size -= 2
	draw_string(title_font, Vector2(59, 483), boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff7eb"))
	Ui.text(self, Vector2(63, 697), "Same ship. Same mission.", 20, Color("b5c6d0"))
	draw_string(Ui.bold(), Vector2(984, 697), "LOADING", HORIZONTAL_ALIGNMENT_RIGHT, 232, 16, ink)

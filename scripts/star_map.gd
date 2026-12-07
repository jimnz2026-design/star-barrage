extends Node2D
## The star map. Galaxy view: six themed planets; pick one and land on it. Planet view: its
## surface map, 10 regions separated by terrain; pick a region and launch its world. Uncharted
## regions are dimmed and cannot be launched yet. Keyboard: arrows choose, ENTER lands/launches,
## ESC (or M) goes back. Pointer/touch: tap to choose, tap the chosen one again (or the button).
signal launch_requested(world: int)
signal back_requested
const Data = preload("res://scripts/star_map_data.gd")
## (sf111) What orbits each globe, and each planet map's weather (planet_moons.gd).
const Moons = preload("res://scripts/planet_moons.gd")
var galaxy_texture: Texture2D
const WORLD_NAMES := Data.WORLD_NAMES
const BOSSES := Data.BOSSES
## A picture of each region's boss stands over its beacon, so the player knows what waits there
## (World 5 shows the Veilwing, its final boss). Rendered from the game by scratchpad icons/make.py.
const STATUES := [preload("res://assets/map-boss-warden.png"), preload("res://assets/map-boss-bloat.png"), preload("res://assets/map-boss-orrery.png"), preload("res://assets/map-boss-harvester.png"), preload("res://assets/map-boss-veilwing.png"), preload("res://assets/map-boss-mirror.png"), preload("res://assets/map-boss-golem.png"), preload("res://assets/map-boss-snowman.png"), preload("res://assets/map-boss-leviathan.png"), preload("res://assets/map-boss-phoenix.png"), preload("res://assets/map-boss-colossus.png"), preload("res://assets/map-boss-mammoth.png"), preload("res://assets/map-boss-mantis.png"), preload("res://assets/map-boss-keelsaw.png"), preload("res://assets/map-boss-cantor.png"), preload("res://assets/map-boss-kilnray.png"), preload("res://assets/map-boss-strix.png"), preload("res://assets/map-boss-djinn.png")]
const STATUE_SCALE := 0.7
## Where each planet floats in the galaxy view.
const SPOTS := [Vector2(170, 300), Vector2(390, 430), Vector2(610, 290), Vector2(830, 440), Vector2(1050, 300), Vector2(1165, 470)]
const PLANET_RADIUS := 72.0
const REGION_SHADER := """
shader_type canvas_item;
uniform sampler2D ids : filter_nearest;
uniform float selected = 0.0;
uniform float charted[10];
uniform float pulse = 0.0;
float region_at(vec2 uv) { return floor(texture(ids, uv).r * 255.0 / 20.0 + 0.5); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float id = region_at(UV);
	if (id < 10.0) {
		int i = int(id);
		if (charted[i] < 0.5) {
			float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
			c.rgb = mix(c.rgb, vec3(g), 0.3) * 0.72;
		}
		if (abs(id - selected) < 0.5) c.rgb *= 1.15 + 0.1 * pulse;
		// A bright rim around the chosen region.
		vec2 px = vec2(3.0) / vec2(textureSize(ids, 0)) * 0.5;
		bool rim = false;
		for (int k = 0; k < 4; k++) {
			vec2 o = vec2(float(k == 0) - float(k == 1), float(k == 2) - float(k == 3)) * px;
			float n = region_at(UV + o);
			if (n < 10.0 && n != id && (abs(n - selected) < 0.5 || abs(id - selected) < 0.5)) rim = true;
		}
		if (rim) c.rgb = mix(c.rgb, vec3(1.0, 0.86, 0.5), 0.7 + 0.3 * pulse);
	}
	COLOR = c;
}
"""
var mobile_mode := false
var font := ThemeDB.fallback_font
var view := "galaxy"
var planet := 0
var region := 0
var clock := 0.0
var map_sprite: Sprite2D
var map_material: ShaderMaterial
var loaded_planet := -1
var region_ids: Texture2D
var hit_image: Image
var go_button: Button
## Region under the mouse pointer (-1: none) and time since the region was picked.
var hover := -1
var picked := 1.0
## (sf114, Jim: "Highlight planet first after first click") Whether the player has picked the
## chosen planet on this visit to the galaxy view (a tap, or the arrow keys), and how long ago.
## Until then it is only where the map opened (drawn bigger, no ring), so a first tap on it
## highlights it with a ring that pops in; only a tap on the highlighted planet lands.
var planet_armed := false
var planet_picked := 1.0
## (sf115) One finger press arrives twice: as a touch and as the mouse click Godot emulates from it
## (and a mouse click on desktop as a click plus an emulated touch). The copy is dropped, or the
## first tap both highlighted the planet and landed on it. (ticks in ms, map position)
var last_press_ms := -1000
var last_press_at := Vector2(-999, -999)
const PRESS_TWIN_MS := 250
var back_button: Button
## (sf128, Jim: "give each region three levels of difficulty and on the map, show an indicator what
## level the player already finished") The pilot's profile (levels cleared and picked; set by the
## game), and the level chosen for the region picked. Each charted beacon wears a ring for the
## highest level cleared there: bronze, silver, gold. Above the info card, three level buttons
## (keys 1, 2, 3 or TAB): a level opens once the one before it is cleared.
var profile: RefCounted
var level := 1
const LEVEL_NAMES := ["NORMAL", "VETERAN", "ELITE"]
const LEVEL_COLORS := [Color("d08a52"), Color("cfdbe4"), Color("ffcf5a")]
const LEVEL_ROW := Vector2(318, 592)
const LEVEL_PILL := Vector2(176, 32)
const LEVEL_GAP := 10.0
## (sf179, Jim: "Make players choose what level to play after choosing a world") Choosing a region
## (CHOOSE LEVEL, or ENTER) opens a level chooser over the map: three cards, NORMAL, VETERAN and
## ELITE; a tap on an open one flies the region at that level (keys 1, 2, 3; or LEFT/RIGHT and
## ENTER). BACK, ESC or a tap outside closes it. The small level row under the map is gone.
var choosing := false
const CHOOSER := Rect2(170, 128, 940, 452)
const CARD := Vector2(280, 270)
const CARD_GAP := 20.0
const LEVEL_LINES := ["The standard fight", "Faster foes, harder hits", "Fastest foes, hardest hits"]
const LEVEL_PAY := ["Shards  ×1", "Shards  ×1.5", "Shards  ×2"]
## (sf111) The turning globes (planet_globe.gd), and the layer over them: what passes in front of
## each planet (its moon, swarm, shards, phoenix, aurora), the names and the info card.
const Globe = preload("res://scripts/planet_globe.gd")
var globes: Array[Node2D] = []
var front: Node2D

func _ready() -> void:
	z_index = 20
	front = Node2D.new()
	add_child(front)
	front.draw.connect(draw_galaxy_front)
	map_sprite = Sprite2D.new()
	map_sprite.centered = false
	map_material = ShaderMaterial.new()
	map_material.shader = Shader.new()
	map_material.shader.code = REGION_SHADER
	map_sprite.material = map_material
	map_sprite.show_behind_parent = true
	add_child(map_sprite)
	go_button = make_button(Vector2(930, 640), Vector2(310, 60))
	go_button.pressed.connect(confirm)
	back_button = make_button(Vector2(40, 640), Vector2(220, 60))
	back_button.pressed.connect(back)
	visible = false
	set_process(false)

func make_button(at: Vector2, dimensions: Vector2) -> Button:
	var button := Button.new()
	button.position = at
	button.size = dimensions
	button.add_theme_font_size_override("font_size", 18)
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("163b46") if state_name in ["hover", "pressed"] else Color(0.06, 0.14, 0.2, 0.92)
		style.border_color = Color("76d9cd") if state_name != "disabled" else Color("294050")
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		button.add_theme_stylebox_override(state_name, style)
	add_child(button)
	return button

## Opens on the planet and region of the world currently chosen.
func open(world: int) -> void:
	if globes.is_empty():
		galaxy_texture = load("res://assets/map-galaxy.png")
		for p in Data.PLANETS:
			var globe := Globe.new()
			globe.setup(String(p.id), PLANET_RADIUS)
			add_child(globe)
			move_child(globe, front.get_index())
			globes.append(globe)
	var at := find_world(world)
	planet = at.x
	region = at.y
	view = "galaxy"
	planet_armed = false
	visible = true
	set_process(true)
	refresh()

func close() -> void:
	visible = false
	set_process(false)
	release_planet_map()
	galaxy_texture = null
	for globe in globes:
		globe.hide()
		globe.queue_free()
	globes.clear()

func load_planet_map() -> void:
	if loaded_planet == planet: return
	var id: String = Data.PLANETS[planet].id
	map_sprite.texture = load("res://assets/map-%s.png" % id)
	region_ids = load("res://assets/map-%s-ids.png" % id)
	map_material.set_shader_parameter("ids", region_ids)
	hit_image = null
	loaded_planet = planet

func release_planet_map() -> void:
	if loaded_planet < 0: return
	map_sprite.texture = null
	map_material.set_shader_parameter("ids", null)
	region_ids = null
	hit_image = null
	loaded_planet = -1

## Planet and region index of a world (World 1 if it is on none).
static func find_world(world: int) -> Vector2i:
	for p in range(Data.PLANETS.size()):
		var regions: Array = Data.PLANETS[p].regions
		for r in range(regions.size()):
			if int(regions[r].world) == world: return Vector2i(p, r)
	return Vector2i(0, 0)

func world_at(p: int, r: int) -> int:
	return int(Data.PLANETS[p].regions[r].world)

func charted_count(p: int) -> int:
	return Data.PLANETS[p].regions.filter(func(g): return int(g.world) > 0).size()

func _process(delta: float) -> void:
	clock += delta
	picked += delta
	planet_picked += delta
	if view == "planet": map_material.set_shader_parameter("pulse", 0.5 + 0.5 * sin(clock * 4.0))
	update_globes()
	queue_redraw()
	front.queue_redraw()

## (sf111) Places the globes (the chosen one a little bigger) and turns them.
func update_globes() -> void:
	for p in range(globes.size()):
		var g: Node2D = globes[p]
		g.visible = view == "galaxy"
		if not g.visible: continue
		var size := 1.12 if p == planet else 0.9
		g.position = SPOTS[p] + Vector2(0, sin(clock * 0.8 + p * 1.3) * 3.0)
		g.scale = Vector2(size, size)
		g.set_time(clock + p * 7.0, 1.0 if p == planet else 0.85)

## --- levels --------------------------------------------------------------------------------
func cleared_level(w: int) -> int:
	return profile.world_level(w) if profile != null and w > 0 else 0

func open_level(w: int) -> int:
	return profile.level_open(w) if profile != null and w > 0 else 1

## The level shown for the region picked: the one last picked there (else the highest open).
func sync_level() -> void:
	var w := world_at(planet, region)
	level = profile.level_pick(w) if profile != null and w > 0 else 1

func pick_level(l: int) -> void:
	var w := world_at(planet, region)
	if w <= 0 or l < 1 or l > open_level(w): return
	level = l
	if profile != null: profile.set_level_pick(w, l)
	queue_redraw()

## (sf179) Level l's card in the chooser.
func level_rect(l: int) -> Rect2:
	var x0 := CHOOSER.position.x + (CHOOSER.size.x - 3.0 * CARD.x - 2.0 * CARD_GAP) * 0.5
	return Rect2(Vector2(x0 + (l - 1) * (CARD.x + CARD_GAP), CHOOSER.position.y + 132.0), CARD)

## (sf179) Opens the level chooser for the region picked (a charted one).
func open_chooser() -> void:
	if view != "planet" or world_at(planet, region) <= 0: return
	choosing = true
	sync_level()
	refresh()

func close_chooser() -> void:
	choosing = false
	refresh()

## (sf179) A level chosen in the chooser: if it is open, fly the region at it.
func choose_level(l: int) -> void:
	var w := world_at(planet, region)
	if not choosing or w <= 0 or l < 1 or l > open_level(w): return
	pick_level(l)
	choosing = false
	launch_requested.emit(w)

## --- choosing ------------------------------------------------------------------------------
func move(step: Vector2i) -> void:
	if view == "galaxy":
		planet = wrapi(planet + step.x + step.y, 0, Data.PLANETS.size())
		if step != Vector2i.ZERO or not planet_armed: planet_picked = 0.0
		planet_armed = true
		var first := 0
		for r in range(10):
			if world_at(planet, r) > 0:
				first = r
				break
		region = first
	else:
		# Left/right step through the regions; up/down jump between the rows.
		if step.y != 0: region = wrapi(region + 5 * step.y, 0, 10)
		else: region = wrapi(region + step.x, 0, 10)
		picked = 0.0
	refresh()

func confirm() -> void:
	if view == "galaxy":
		view = "planet"
	elif world_at(planet, region) > 0:
		# (sf179) The region picked: now its level (ENTER again flies the level highlighted).
		if choosing: choose_level(level)
		else: open_chooser()
		return
	refresh()

func back() -> void:
	if choosing:
		close_chooser()
	elif view == "planet":
		view = "galaxy"
		planet_armed = false
		refresh()
	else:
		back_requested.emit()

func key(event: InputEvent) -> bool:
	if choosing:
		# (sf179) In the level chooser: LEFT/RIGHT move between the open levels, 1/2/3 fly one.
		var w := world_at(planet, region)
		if event.is_action_pressed("left"): pick_level(maxi(1, level - 1))
		elif event.is_action_pressed("right"): pick_level(mini(open_level(w), level + 1))
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_1, KEY_2, KEY_3]:
			choose_level(event.physical_keycode - KEY_1 + 1)
		elif event.is_action_pressed("start"): confirm()
		elif event.is_action_pressed("pause_game") or event.is_action_pressed("map"): back()
		else: return false
		return true
	if event.is_action_pressed("left"): move(Vector2i(-1, 0))
	elif event.is_action_pressed("right"): move(Vector2i(1, 0))
	elif event.is_action_pressed("up"): move(Vector2i(0, -1) if view == "planet" else Vector2i(-1, 0))
	elif event.is_action_pressed("down"): move(Vector2i(0, 1) if view == "planet" else Vector2i(1, 0))
	elif event.is_action_pressed("start"): confirm()
	elif event.is_action_pressed("pause_game") or event.is_action_pressed("map"): back()
	else: return false
	return true

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventMouseMotion and view == "planet":
		var over := region_hit(get_global_transform_with_canvas().affine_inverse() * event.position)
		if over != hover:
			hover = over
			queue_redraw()
		return
	var at := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: at = event.position
	elif event is InputEventScreenTouch and event.pressed: at = event.position
	if at.x < 0: return
	at = get_global_transform_with_canvas().affine_inverse() * at
	var now := Time.get_ticks_msec()
	if now - last_press_ms < PRESS_TWIN_MS and at.distance_to(last_press_at) < 24.0:
		get_viewport().set_input_as_handled()
		return
	last_press_ms = now
	last_press_at = at
	# Buttons handle their own presses.
	for b in [go_button, back_button]:
		if b.visible and Rect2(b.position, b.size).has_point(at): return
	if tap(at): get_viewport().set_input_as_handled()

## A tap highlights a planet (tapping the highlighted planet again lands on it; sf114: the planet
## the map opened on needs its own first tap too) or highlights a region.
## A region is only entered with ENTER or the LAUNCH button, never by a tap, so the player can
## look at what waits there first.
func tap(at: Vector2) -> bool:
	if view == "galaxy":
		for p in range(SPOTS.size()):
			if at.distance_to(SPOTS[p]) < PLANET_RADIUS + 10.0:
				if p == planet and planet_armed: confirm()
				else:
					planet = p
					move(Vector2i.ZERO)
				return true
		return false
	# (sf179) The level chooser: a tap on an open level flies it; outside the panel closes it.
	if choosing:
		for l in range(1, 4):
			if level_rect(l).grow(4.0).has_point(at):
				choose_level(l)
				return true
		if not CHOOSER.has_point(at): close_chooser()
		return true
	var r := region_hit(at)
	if r < 0: return false
	if r != region:
		region = r
		picked = 0.0
		refresh()
	return true

func region_hit(at: Vector2) -> int:
	if at.y < 70.0 or at.x < 0.0 or at.x >= 1280.0 or at.y >= 720.0: return -1
	load_planet_map()
	if hit_image == null: hit_image = region_ids.get_image()
	if hit_image != null and not hit_image.is_empty():
		var v: int = int(round(hit_image.get_pixel(int(at.x / 2.0), int(at.y / 2.0)).r * 255.0 / 20.0))
		if v >= 0 and v < 10: return v
	# Fallback: the nearest label point.
	var best := 0
	var regions: Array = Data.PLANETS[planet].regions
	for r in range(regions.size()):
		if at.distance_to(regions[r].at) < at.distance_to(regions[best].at): best = r
	return best

func refresh() -> void:
	if view != "planet": hover = -1
	map_sprite.visible = view == "planet"
	update_globes()
	if view == "planet":
		sync_level()
		load_planet_map()
		map_material.set_shader_parameter("selected", float(region))
		var charted := PackedFloat32Array()
		for r in range(10): charted.append(1.0 if world_at(planet, r) > 0 else 0.0)
		map_material.set_shader_parameter("charted", charted)
		var w := world_at(planet, region)
		go_button.text = ("CHOOSE LEVEL" if mobile_mode else "ENTER  /  CHOOSE LEVEL") if w > 0 else "UNCHARTED"
		go_button.disabled = w <= 0
		go_button.visible = not choosing
		back_button.text = ("BACK" if mobile_mode else "ESC  /  BACK") if choosing else ("PLANETS" if mobile_mode else "ESC  /  PLANETS")
	else:
		release_planet_map()
		choosing = false
		go_button.text = "LAND ON %s" % Data.PLANETS[planet].name if mobile_mode else "ENTER  /  LAND ON %s" % Data.PLANETS[planet].name
		go_button.disabled = false
		go_button.visible = true
		back_button.text = "BACK" if mobile_mode else "ESC  /  BACK"
	queue_redraw()

## --- drawing -------------------------------------------------------------------------------
func text(at: Vector2, value: String, size: int = 18, color: Color = Color("dceaf0"), align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, at, value, align, width, size, color)

func centered(at: Vector2, value: String, size: int, color: Color) -> void:
	var w := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# A dark outline keeps names readable on bright ground (the snowfields of Boreas).
	draw_string_outline(font, at - Vector2(w * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, 5, Color(0.02, 0.04, 0.08, 0.75))
	text(at - Vector2(w * 0.5, 0), value, size, color)

func _draw() -> void:
	if view == "galaxy": draw_galaxy()
	else: draw_planet()

func draw_galaxy() -> void:
	draw_texture(galaxy_texture, Vector2.ZERO)
	text(Vector2(40, 46), "STAR MAP", 30, Color("e0edf4"))
	text(Vector2(210, 46), "CHOOSE A PLANET", 16, Color("88a5b6"))
	# Faint routes between neighbouring planets.
	for p in range(SPOTS.size() - 1):
		var a: Vector2 = SPOTS[p]
		var b: Vector2 = SPOTS[p + 1]
		var steps := int(a.distance_to(b) / 14.0)
		for i in range(steps):
			if i % 2 == 0: draw_line(a.lerp(b, float(i) / steps), a.lerp(b, float(i + 1) / steps), Color(0.6, 0.8, 0.9, 0.18), 2.0)
	# (sf111) What passes behind each globe (the far half of its orbit); the globes are children,
	# drawn over this, and draw_galaxy_front draws the near half over them.
	for p in range(SPOTS.size()): Moons.draw(self, String(Data.PLANETS[p].id), globes[p].position, PLANET_RADIUS * globes[p].scale.x, clock + p * 7.0, false)

## (sf111) Over the globes: the near half of what orbits them, the names and the info card.
func draw_galaxy_front() -> void:
	if view != "galaxy": return
	var n := front
	for p in range(SPOTS.size()):
		var at: Vector2 = globes[p].position
		var chosen := p == planet
		var size: float = globes[p].scale.x
		Moons.draw(n, String(Data.PLANETS[p].id), at, PLANET_RADIUS * size, clock + p * 7.0, true)
		var info: Dictionary = Data.PLANETS[p]
		var charted := charted_count(p)
		if chosen and planet_armed:
			# A pop when it is picked, then a steady pulse (as a picked region's ring).
			var pop := 1.0 - smoothstep(0.0, 0.35, planet_picked)
			n.draw_circle(at, PLANET_RADIUS * size * 1.25, Color(1.0, 0.86, 0.5, 0.06 + 0.1 * pop))
			n.draw_arc(at, PLANET_RADIUS * size + 14.0 + 3.0 * sin(clock * 4.0) + 26.0 * pop, 0, TAU, 48, Color(1.0, 0.86, 0.5, 0.85), 2.5 + 2.0 * pop)
		centered_on(n, SPOTS[p] + Vector2(0, PLANET_RADIUS * size + 32.0), info.name, 20 if chosen else 17, Color("ffdb91") if chosen else Color("dceaf0"))
		centered_on(n, SPOTS[p] + Vector2(0, PLANET_RADIUS * size + 52.0), "%d / 10 REGIONS" % charted, 13, Color("8ee6d8") if charted > 0 else Color("6a8494"))
	var info: Dictionary = Data.PLANETS[planet]
	n.draw_rect(Rect2(300, 632, 610, 76), Color(0.03, 0.07, 0.1, 0.85))
	n.draw_string(font, Vector2(318, 660), "%s  /  %s" % [info.name, info.theme], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffdb91"))
	n.draw_string(font, Vector2(318, 688), info.blurb, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("96b2c2"))

func centered_on(n: CanvasItem, at: Vector2, value: String, size: int, color: Color) -> void:
	var w := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	n.draw_string_outline(font, at - Vector2(w * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, 5, Color(0.02, 0.04, 0.08, 0.75))
	n.draw_string(font, at - Vector2(w * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## The boss's picture, standing on the beacon (a little bigger and brighter when the region is chosen).
## (sf167) The three level stars of a region: gold for each level cleared, dark for the rest.
const STAR_GOLD := Color("ffcf5a")
func draw_level_stars(c: Vector2, done: int) -> void:
	for k in range(3):
		var p := c + Vector2((k - 1) * 17.0, 0.0 if k == 1 else 2.0)
		draw_star(p, 9.0, Color(0.02, 0.04, 0.08, 0.8))
		draw_star(p, 7.0, STAR_GOLD if k < done else Color(0.55, 0.65, 0.72, 0.35))

func draw_star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in range(10):
		pts.append(c + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)

func draw_statue(at: Vector2, w: int, chosen: bool) -> void:
	var tex: Texture2D = STATUES[w - 1]
	var k := STATUE_SCALE * (1.2 if chosen else 1.0)
	var size := Vector2(tex.get_size()) * k
	var rect := Rect2(at + Vector2(-size.x * 0.5, -size.y - 4.0), size)
	draw_set_transform(Vector2(0, 3), 0.0, Vector2.ONE)
	draw_texture_rect(tex, rect, false, Color(0, 0, 0, 0.35))   # soft shadow
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(tex, rect, false, Color(1.1, 1.1, 1.1) if chosen else Color(0.88, 0.88, 0.92))

func draw_planet() -> void:
	var info: Dictionary = Data.PLANETS[planet]
	# (sf111) The planet's weather over its map: embers, snow, bubbles, glints, steam, fireflies.
	Moons.weather(self, String(info.id), clock)
	text(Vector2(40, 46), info.name, 30, Color("e0edf4"))
	text(Vector2(60 + font.get_string_size(info.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, 46), "%s  /  CHOOSE A REGION" % info.theme, 16, Color("88a5b6"))
	var regions: Array = info.regions
	for r in range(regions.size()):
		var at: Vector2 = regions[r].at
		var w: int = int(regions[r].world)
		var chosen := r == region
		if w > 0:
			# A beacon and the region's name.
			var beat := 0.6 + 0.4 * sin(clock * 3.0 + r)
			draw_circle(at, 16.0, Color(1.0, 0.86, 0.5, 0.18 * beat))
			draw_circle(at, 7.0, Color(1.0, 0.9, 0.6, 0.95))
			draw_circle(at, 3.0, Color(1, 1, 1))
			draw_statue(at, w, chosen)
			centered(at + Vector2(0, 32), WORLD_NAMES[w - 1], 18 if chosen else 15, Color("ffdb91") if chosen else Color("f0f4f6"))
			# (sf167, Jim: "Change rings to stars") The levels cleared here (NORMAL, VETERAN, ELITE):
			# three stars under its name, gold for each one cleared (was a bronze, silver or gold ring).
			draw_level_stars(at + Vector2(0, 48), cleared_level(w))
		else:
			draw_arc(at, 9.0, 0, TAU, 20, Color(0.8, 0.85, 0.9, 0.35), 1.5)
			centered(at + Vector2(0, 6), "?", 14, Color(0.8, 0.85, 0.9, 0.45))
		if chosen:
			# A pop when it is picked, then a steady pulse.
			var pop := 1.0 - smoothstep(0.0, 0.35, picked)
			draw_arc(at, 24.0 + 3.0 * sin(clock * 5.0) + 22.0 * pop, 0, TAU, 32, Color(1.0, 0.86, 0.5, 0.9), 2.5 + 2.0 * pop)
		elif r == hover:
			draw_arc(at, 22.0, 0, TAU, 32, Color(0.85, 0.95, 1.0, 0.55), 1.5)
	var w := world_at(planet, region)
	draw_rect(Rect2(300, 632, 610, 76), Color(0.03, 0.07, 0.1, 0.88))
	if w > 0:
		text(Vector2(318, 660), "REGION %d  /  %s" % [region + 1, WORLD_NAMES[w - 1]], 20, Color("ffdb91"))
		text(Vector2(318, 688), "WORLD %d  /  BOSS: %s" % [w, BOSSES[w - 1]], 15, Color("96b2c2"))
		# Picking only highlights the region; its level is chosen next (CHOOSE LEVEL or ENTER).
		var glow := 0.65 + 0.35 * sin(clock * 4.0)
		text(Vector2(620, 688), "THEN CHOOSE ITS LEVEL  >", 15, Color(0.56, 0.9, 0.85, glow), HORIZONTAL_ALIGNMENT_RIGHT, 272.0)
	else:
		text(Vector2(318, 660), "REGION %d  /  UNCHARTED" % (region + 1), 20, Color("8a9aa6"))
		text(Vector2(318, 688), "No one has flown here yet.", 15, Color("6a8494"))
	if choosing and w > 0: draw_chooser(w)

## (sf179) The level chooser, over the dimmed map: the region's name and boss, then a card per
## level. An open card (the highlighted one edged in gold) says what it changes and what it pays; a
## locked one says what opens it; (sf167) a cleared level's star is gold.
func draw_chooser(w: int) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.03, 0.06, 0.72))
	draw_rect(CHOOSER, Color(0.03, 0.07, 0.11, 0.97))
	draw_rect(CHOOSER, Color("76d9cd"), false, 2.0)
	text(CHOOSER.position + Vector2(36, 50), "CHOOSE A LEVEL", 28, Color("ffdb91"))
	text(CHOOSER.position + Vector2(36, 84), "%s  /  BOSS: %s" % [WORLD_NAMES[w - 1], BOSSES[w - 1]], 17, Color("96b2c2"))
	var open := open_level(w)
	var done := cleared_level(w)
	for l in range(1, 4):
		var r := level_rect(l)
		var locked := l > open
		var chosen := l == level and not locked
		draw_rect(r, Color(0.05, 0.11, 0.16, 0.95) if not locked else Color(0.04, 0.07, 0.1, 0.9))
		draw_rect(r, Color("ffdb91") if chosen else (Color(0.3, 0.42, 0.5, 0.5) if locked else Color("76d9cd")), false, 3.0 if chosen else 1.5)
		var mid := r.position.x + r.size.x * 0.5
		draw_star(Vector2(mid, r.position.y + 52), 24.0, Color(0.02, 0.04, 0.08, 0.8))
		draw_star(Vector2(mid, r.position.y + 52), 20.0, STAR_GOLD if l <= done else Color(0.6, 0.7, 0.78, 0.18 if locked else 0.4))
		var name_col := Color(0.55, 0.62, 0.68, 0.6) if locked else (Color("ffdb91") if chosen else Color("e0edf4"))
		centered(Vector2(mid, r.position.y + 118), "%d  %s" % [l, LEVEL_NAMES[l - 1]], 24, name_col)
		if locked:
			centered(Vector2(mid, r.position.y + 168), "LOCKED", 16, Color(0.6, 0.66, 0.72, 0.75))
			centered(Vector2(mid, r.position.y + 196), "Clear %s first" % LEVEL_NAMES[l - 2], 15, Color(0.55, 0.62, 0.68, 0.7))
		else:
			centered(Vector2(mid, r.position.y + 162), LEVEL_LINES[l - 1], 16, Color("b8ccd8"))
			centered(Vector2(mid, r.position.y + 190), LEVEL_PAY[l - 1], 16, Color("ffcf5a"))
			centered(Vector2(mid, r.position.y + 238), "CLEARED" if l <= done else ("TAP TO FLY" if mobile_mode else "PRESS %d" % l), 14, Color("8ee6d8") if l <= done else Color(0.56, 0.9, 0.85, 0.8 + 0.2 * sin(clock * 4.0)))

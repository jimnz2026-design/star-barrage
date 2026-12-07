extends "res://scripts/game_draw.gd"
const UiStyle = preload("res://scripts/ui_style.gd")
## The game (the main scene's script). Since sf98 it is the top of a chain of layers, each
## extending the one below (all one object: every function and variable is game.x as before):
##   game_base.gd  <  game_sectors.gd  <  game_bosses.gd  <  game_combat.gd  <  game_draw.gd  <  game.gd
## This layer: setting up, input, the main loop and the menus.
## Music per world (by planet): Khepri, Thalassa, Prismara, Ferrum, Khepri, Prismara, Pyrrha.
const WORLD_MUSIC := ["khepri", "thalassa", "prismara", "ferrum", "khepri", "prismara", "pyrrha", "thalassa", "thalassa", "pyrrha", "ferrum", "thalassa", "khepri", "thalassa", "prismara", "ferrum", "thalassa", "pyrrha"]
## World 2 swaps each World 1 creature role for a sea creature.
const DARKNESS_SHADER := """
shader_type canvas_item;
uniform vec2 ship;
uniform vec2 lure;
uniform float lure_glow = 0.0;
uniform float strength = 0.82;
// Other lights in the trench: anglers' lures and the Bloatmaw's glowing body (xy, radius, strength).
uniform vec4 lights[8];
uniform int light_count = 0;
// (sf93) Drawn at 1/px of the playfield's size: its coordinates are scaled back up here.
uniform float px = 1.0;
varying vec2 local;
void vertex() { local = VERTEX * px; }
void fragment() {
	vec2 d = local - ship;
	float r = length(d);
	float halo = 1.0 - smoothstep(70.0, 150.0, r);
	float cone = (1.0 - smoothstep(0.30, 0.42, abs(atan(d.y, d.x)))) * (1.0 - smoothstep(420.0, 640.0, r)) * step(0.0, d.x);
	// The Bloatmaw's glowing eye is the only other light in the trench.
	float lamp = (1.0 - smoothstep(30.0, 200.0, length(local - lure))) * lure_glow;
	for (int i = 0; i < 8; i++) {
		if (i >= light_count) break;
		vec4 l = lights[i];
		lamp = max(lamp, (1.0 - smoothstep(l.z * 0.35, l.z, length(local - l.xy))) * l.w);
	}
	COLOR = vec4(0.0, 0.01, 0.03, strength * (1.0 - max(max(halo, cone * 0.9), lamp)));
}
"""
var saved_credits := -1
var profile_path := "user://pilot.cfg"
var hangar_return := "title"
## The star map: planets and their regions (each charted region is one of the worlds).
var star_map: Node2D
var map_return := "title"
## QUIT REGION: shown on the pause screen. The first press arms it; a second press within
## QUIT_CONFIRM seconds quits the region back to the star map (shards collected are kept).
const QUIT_CONFIRM := 3.0
var quit_button: Button
## (sf109) The pause screen's SAVE & EXIT, and the sector start it saves (a RunCheckpoint: the last
## sector's results, or stage 0 for the expedition's start).
var pause_save_button: Button
var sector_start := {}
## (sf110, Jim: "Make players able to buy from armory while playing") The pause screen's ARMORY:
## a button per supply, bought straight into this flight.
var pause_shop: Array[Button] = []
## (sf121, Jim: "Create a suggestion button to purchase armory when the player is dying") While the
## hull is low in flight, a SHIELD offer under the hull card: one tap buys it straight into the
## flight (no pause). Shown only while it can be bought and no shield is up.
var rescue_button: Button
const RESCUE_HULL := 0.34
## (sf90) The sector results panel: CONTINUE (also ENTER or SPACE) starts the next sector. A player
## must press it; the autopilot goes on by itself after `transition` runs out.
const RESULTS_MIN := 0.6
var continue_button: Button
const RunCheckpoint = preload("res://scripts/run_checkpoint.gd")
var save_exit_button: Button
var checkpoint_active := false
const DASH_SPEED := 1100.0
## (sf93) The Lantern Trench's darkness is drawn at a quarter of the playfield's size in its own
## viewport and stretched over it (smoothly: it is all soft gradients). Full size, its shader ran on
## every pixel of a phone's screen each frame, with up to eight lights, under the sector 4 swarm:
## Jim's "a lot of fps drops on drowned moon sector 4 swarm". DARK_ORIGIN is where it sits.
const DARK_ORIGIN := Vector2(0, 79)
const DARK_DOWN := 4
## (sf90) The LOADOUT/ARMORY preview (upgrade_preview.gd) flies a silent copy of the game: it fires
## on its own and ignores the keyboard (its ship is moved by the preview).
var preview_sim := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 9402
	profile.path = profile_path
	# Older test builds set the genuine campaign aside while Test Pilot was enabled.
	if not internal_tools and TestPilot.on(profile): profile.path = TestPilot.backup_path(profile)
	profile.load_profile()
	# (sf100) Screens that draw the ship without a loadout (the title) show the pilot's own.
	if not preview_sim: Art.fitted = profile.equipment
	hull_hp = max_hull_hp()
	hull_lag = 1.0
	world = profile.world
	backdrop = Background.new()
	backdrop.world = world
	add_child(backdrop)
	# Drawing this node appears behind children; background must be behind our HUD/art.
	backdrop.z_index = -10
	# Graphics quality and the frame stats overlay, as the pilot left them.
	if profile.graphics == "auto" and profile.auto_low < 0: profile.auto_low = 1 if device_guess(mobile_mode, RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", 0))) else 0
	set_quality(graphics_low())
	show_frame_stats = internal_tools and profile.frame_stats
	# Phones: 60 fps at most. Their 120 Hz screens would otherwise have the game draw twice as
	# often, heating the phone until it slows down (sf66).
	if mobile_mode: Engine.max_fps = 60
	# The renderer's CPU and GPU time for the frame stats.
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Lantern Trench: darkness everywhere except a halo and a forward light cone around the ship.
	dark_vp = SubViewport.new()
	dark_vp.size = Vector2i(1280 / DARK_DOWN, 584 / DARK_DOWN)
	dark_vp.transparent_bg = true
	dark_vp.disable_3d = true
	dark_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(dark_vp)
	darkness = ColorRect.new()
	darkness.size = Vector2(dark_vp.size)
	darkness.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark_material := ShaderMaterial.new()
	dark_material.shader = Shader.new()
	dark_material.shader.code = DARKNESS_SHADER
	dark_material.set_shader_parameter("px", float(DARK_DOWN))
	darkness.material = dark_material
	darkness.visible = false
	dark_vp.add_child(darkness)
	dark_view = TextureRect.new()
	dark_view.texture = dark_vp.get_texture()
	dark_view.position = DARK_ORIGIN
	dark_view.size = Vector2(1280, 584)
	dark_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dark_view.stretch_mode = TextureRect.STRETCH_SCALE
	dark_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	dark_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark_view.z_index = 1
	dark_view.visible = false
	add_child(dark_view)
	# WHITEOUT's fog: over the boss (which draws behind the game), under everything the game draws.
	storm_rect = ColorRect.new()
	storm_rect.position = Vector2(0, 79)
	storm_rect.size = Vector2(1280, 584)
	storm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	storm_rect.show_behind_parent = true
	var storm_material := ShaderMaterial.new()
	storm_material.shader = preload("res://scripts/whiteout.gdshader")
	storm_rect.material = storm_material
	storm_rect.visible = false
	add_child(storm_rect)
	# The HUD bars' own layer (over the playfield's darkness, under the touch controls and menus).
	hud_layer = HudLayer.new()
	hud_layer.game = self
	hud_layer.z_index = 2
	add_child(hud_layer)
	# (sf154) The skills' rings in their hull's shapes, traced by a shader (ring_batch.gd): over the
	# playfield, under the blast bombs' fireballs and the HUD.
	ring_layer = Node2D.new()
	ring_layer.material = RingBatch.material()
	add_child(ring_layer)
	# (sf135b) The blast bombs' fireballs, over the monsters, coloured by the hull (game_draw).
	blast_layer = Node2D.new()
	blast_layer.material = blast_material()
	blast_layer.draw.connect(func() -> void: draw_blasts(blast_layer))
	add_child(blast_layer)
	live_layer = Node2D.new()
	live_layer.z_index = 3
	live_layer.draw.connect(func() -> void: draw_live_hud(live_layer))
	add_child(live_layer)
	# (sf102) The final boss's entrance: over the monsters, under the HUD.
	intro_layer = Node2D.new()
	intro_layer.z_index = 1
	intro_layer.draw.connect(draw_intro)
	add_child(intro_layer)
	warm_shaders()
	setup_inputs()
	hangar = Hangar.new()
	hangar.mobile_mode = mobile_mode
	add_child(hangar)
	hangar.launch_requested.connect(hangar_launch)
	hangar.route_check = look_route
	hangar.unlock_requested.connect(unlock_look)
	hangar.back_requested.connect(close_hangar)
	hangar.viewer_requested.connect(open_viewer)
	# (sf131) The supporter pack (Google Play Billing, when the build has it), and the looks already earned.
	if not preview_sim:
		store = Store.new()
		add_child(store)
		store.changed.connect(func() -> void:
			grant_unlocks()
			if not String(store.message).is_empty(): hangar.set("notice", store.message)
			if hangar.visible: hangar.refresh()
			# (sf134) The DONATE page shows the price, then the thanks.
			if dashboard_node != null and dashboard_node.page in ["settings", "donate"]:
				if dashboard_node.page == "donate" and not store.can_purchase() and store.status != "buying" and not Store.is_supporter():
					dashboard_node.navigate("settings")
				else: dashboard_node.rebuild())
		hangar.set("store", store)
		grant_unlocks()
		# (sf133) Rewarded ads (only where the AdMob plugin is: an Android build).
		ads = Ads.new()
		add_child(ads)
	audio = Audio.new()
	add_child(audio)
	# (sf162, Jim: "Remove sounds on the armory page") The ARMORY's and the loadout's previews fly a
	# copy of the game; it stays silent (its sound setting would come from the player's).
	if preview_sim: audio.mode = 2
	draft = SkillDraft.new()
	draft.mobile_mode = mobile_mode
	add_child(draft)
	# (sf98) First-flight hints.
	coach = Coach.new()
	coach.game = self
	add_child(coach)
	draft.picked.connect(on_skill_picked)
	star_map = StarMap.new()
	star_map.mobile_mode = mobile_mode
	add_child(star_map)
	star_map.launch_requested.connect(launch_from_map)
	star_map.back_requested.connect(close_map)
	if mobile_mode:
		mobile_controls = preload("res://scripts/mobile_controls.gd").new()
		mobile_controls.game = self
		add_child(mobile_controls)
	var dashboard := preload("res://scripts/dashboard.gd").new()
	dashboard.game = self
	add_child(dashboard)
	dashboard_node = dashboard
	get_tree().quit_on_go_back = false
	quit_button = Button.new()
	quit_button.position = Vector2(648, 336) if mobile_mode else Vector2(145, 390)
	quit_button.size = Vector2(300, 64)
	quit_button.z_index = 40
	quit_button.focus_mode = Control.FOCUS_NONE
	UiStyle.style_button(quit_button, "secondary", 22)
	quit_button.visible = false
	quit_button.pressed.connect(press_quit)
	add_child(quit_button)
	# (sf109, Jim: "give players some option to save and exit the game after they pause") SAVE &
	# EXIT beside QUIT REGION: the shards so far are banked and the sector starts again on resume.
	pause_save_button = Button.new()
	pause_save_button.size = Vector2(300, 64)
	pause_save_button.z_index = 40
	pause_save_button.focus_mode = Control.FOCUS_NONE
	pause_save_button.text = "SAVE & EXIT"
	UiStyle.style_button(pause_save_button, "secondary", 22)
	pause_save_button.visible = false
	pause_save_button.pressed.connect(pause_save_and_exit)
	add_child(pause_save_button)
	settings_button = (load("res://scripts/ui_button.gd") as GDScript).new()
	settings_button.size = Vector2(196, 64) if mobile_mode else Vector2(300, 56)
	settings_button.z_index = 40
	settings_button.focus_mode = Control.FOCUS_NONE
	settings_button.text = "SETTINGS"
	settings_button.set("glyph", "settings")
	settings_button.set("glyph_size", 11.0)
	UiStyle.style_button(settings_button, "secondary", 22)
	UiStyle.pad_left(settings_button, 40)
	settings_button.visible = false
	settings_button.pressed.connect(open_pause_settings)
	add_child(settings_button)
	for kind in (["sound", "graphics", "touch", "back"] if mobile_mode else ["sound", "graphics", "back"]):
		var b := Button.new()
		b.z_index = 41
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(480, 72)
		UiStyle.style_button(b, "primary" if kind == "back" else "secondary", 24)
		b.visible = false
		b.set_meta("kind", kind)
		b.pressed.connect(pause_setting.bind(kind))
		add_child(b)
		settings_controls.append(b)
	for i in range(settings_controls.size()): settings_controls[i].position = Vector2(400, 236 + i * 86)
	for i in range(SHOP_ITEMS.size()):
		var ab: Button = (load("res://scripts/ui_button.gd") as GDScript).new()
		ab.z_index = 41
		ab.focus_mode = Control.FOCUS_NONE
		ab.set("glyph", "shard")
		ab.set("glyph_size", 10.0)
		UiStyle.style_button(ab, "primary", 22)
		UiStyle.pad_left(ab, 40)
		ab.position = Vector2(flight_armory_x(i), 404)
		ab.size = Vector2(FLIGHT_ARMORY_W, 70)
		ab.visible = false
		ab.pressed.connect(buy_in_flight.bind(SHOP_ITEMS[i]))
		add_child(ab)
		armory_buys.append(ab)
	armory_back = (load("res://scripts/ui_button.gd") as GDScript).new()
	armory_back.z_index = 41
	armory_back.focus_mode = Control.FOCUS_NONE
	armory_back.text = "BACK"
	armory_back.set("glyph", "back")
	armory_back.set("glyph_size", 11.0)
	UiStyle.style_button(armory_back, "secondary", 24)
	UiStyle.pad_left(armory_back, 44)
	armory_back.position = Vector2(520, 560)
	armory_back.size = Vector2(240, 72)
	armory_back.visible = false
	armory_back.pressed.connect(close_flight_armory)
	add_child(armory_back)
	label_pause_settings()
	place_pause_buttons()
	for i in range(SHOP_ITEMS.size()):
		var sb: Button = (load("res://scripts/ui_button.gd") as GDScript).new()
		sb.z_index = 40
		sb.focus_mode = Control.FOCUS_NONE
		sb.set("glyph", SHOP_ITEMS[i])
		sb.set("glyph_size", 10.0)
		UiStyle.style_button(sb, "secondary", 17)
		UiStyle.pad_left(sb, 34)
		sb.visible = false
		sb.pressed.connect(buy_in_flight.bind(SHOP_ITEMS[i]))
		add_child(sb)
		pause_shop.append(sb)
	place_pause_shop()
	rescue_button = (load("res://scripts/ui_button.gd") as GDScript).new()
	rescue_button.z_index = 40
	rescue_button.focus_mode = Control.FOCUS_NONE
	rescue_button.set("glyph", "shield")
	rescue_button.set("glyph_size", 11.0)
	rescue_button.set("glyph_col", UiStyle.GOLD)
	style_rescue(rescue_button)
	rescue_button.position = rescue_spot(0)
	rescue_button.size = RESCUE_SIZE
	rescue_button.text = "BUY SHIELD   %d" % int(Progression.ITEMS["shield"].cost)
	rescue_button.visible = false
	rescue_button.pressed.connect(rescue_buy)
	add_child(rescue_button)
	# (sf133) The two ad offers: a free shield when the hull is low, and +50% on a payout.
	ad_shield_button = make_ad_button("shield", ad_shield_take)
	ad_bonus_button = make_ad_button("play", ad_bonus_take)
	# (sf171) REVIVE on the defeat screen: gold-edged, the screen's main offer.
	revive_button = (load("res://scripts/ui_button.gd") as GDScript).new()
	revive_button.z_index = 40
	revive_button.focus_mode = Control.FOCUS_NONE
	revive_button.set("glyph", "play")
	revive_button.set("glyph_size", 11.0)
	revive_button.set("glyph_col", UiStyle.GOLD)
	style_rescue(revive_button)
	revive_button.add_theme_font_size_override("font_size", 22)
	revive_button.position = REVIVE_RECT.position
	revive_button.size = REVIVE_RECT.size
	revive_button.visible = false
	revive_button.pressed.connect(revive_take)
	add_child(revive_button)
	boss_tips_button = Button.new()
	boss_tips_button.text = "Boss tips" if mobile_mode else "Boss tips  ·  F1"
	boss_tips_button.size = Vector2(240,70)
	boss_tips_button.z_index = 40
	boss_tips_button.focus_mode = Control.FOCUS_NONE
	UiStyle.style_button(boss_tips_button,"secondary",24)
	boss_tips_button.hide()
	boss_tips_button.pressed.connect(open_boss_tips)
	add_child(boss_tips_button)
	# (sf138) FLY THERE: the next region suggested on the end screen.
	next_button = (load("res://scripts/ui_button.gd") as GDScript).new()
	next_button.z_index = 40
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.set("glyph", "arrow")
	next_button.set("glyph_size", 11.0)
	UiStyle.style_button(next_button, "primary", 26)
	next_button.set("glyph_col", UiStyle.MINT_INK)
	next_button.set("glyph_size", 13.0)
	UiStyle.pad_left(next_button, 52)
	next_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	next_button.text = "FLY THERE"
	next_button.position = NEXT_BUTTON.position
	next_button.size = NEXT_BUTTON.size
	next_button.visible = false
	next_button.pressed.connect(fly_next)
	add_child(next_button)
	continue_button = Button.new()
	continue_button.position = RESULTS_BUTTON.position
	continue_button.size = RESULTS_BUTTON.size
	continue_button.z_index = 40
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.text = "CONTINUE"
	# (sf106) The style shared by every menu: CONTINUE solid mint, SAVE & EXIT outlined.
	UiStyle.style_button(continue_button, "primary", 26)
	continue_button.visible = false
	continue_button.pressed.connect(continue_sector)
	add_child(continue_button)
	save_exit_button = continue_button.duplicate(0)
	save_exit_button.text = "SAVE & EXIT"
	save_exit_button.position = Vector2(650, 574)
	save_exit_button.size = Vector2(280, 62)
	save_exit_button.pressed.connect(save_sector_and_exit)
	UiStyle.style_button(save_exit_button, "secondary", 24)
	add_child(save_exit_button)
	if "--boss-fights" in OS.get_cmdline_user_args():
		set_autopilot(true, true, true)
		set_world(1)
		start_game()

## (sf77) Shader warm-up: for its first second the game draws a faint speck (under the top bar)
## with each 2D material a fight brings in (the cores' added glow, the 3D bosses' blending, the
## Warden's eye), so their shaders compile at launch, not the moment a boss appears (a hitch on
## phones).
func warm_shaders() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var premult := CanvasItemMaterial.new()
	premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	var eye := ShaderMaterial.new()
	eye.shader = BossArt.EYE_SHADER
	for m in [add, premult, eye]:
		var speck := Node2D.new()
		speck.material = m
		speck.draw.connect(func() -> void: speck.draw_rect(Rect2(4, 4, 1, 1), Color(1, 1, 1, 0.004)))
		add_child(speck)
		get_tree().create_timer(1.0).timeout.connect(speck.queue_free)

func setup_inputs() -> void:
	var bindings := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "shoot": [KEY_SPACE, KEY_Z], "missile": [KEY_X], "laser": [KEY_C], "bomb": [KEY_B], "shield": [KEY_F], "ice": [KEY_I], "start": [KEY_ENTER], "pause_game": [KEY_ESCAPE, KEY_P], "restart": [KEY_R], "hangar": [KEY_H], "autopilot": [KEY_T], "dash": [KEY_SHIFT, KEY_V], "map": [KEY_M], "sound": [KEY_N], "quit": [KEY_Q]}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if state == "boss_tips":
		if event is InputEventKey:
			if event.is_action_pressed("pause_game"): close_boss_tips()
			elif event.is_action_pressed("left"): tips_page.browse(-1)
			elif event.is_action_pressed("right"): tips_page.browse(1)
			get_viewport().set_input_as_handled()
		return
	if state == "lost" and event is InputEventKey and event.pressed and event.physical_keycode == KEY_F1:
		open_boss_tips()
		get_viewport().set_input_as_handled()
		return
	if state == "hangar" and viewer != null:
		# (sf100) The 3D viewer is open: ESC / H closes it; other keys do nothing under it.
		if event is InputEventKey:
			if event.is_action_pressed("pause_game") or event.is_action_pressed("hangar"): close_viewer()
			get_viewport().set_input_as_handled()
		return
	if state == "hangar":
		if hangar.turn_input(event):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("start"):
			start_game()
		elif event.is_action_pressed("pause_game") or event.is_action_pressed("hangar"):
			close_hangar()
		elif event is InputEventKey and event.pressed and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_4:
			hangar.buy(Progression.TRACKS[event.physical_keycode - KEY_1])
		elif event.is_action_pressed("left") or event.is_action_pressed("right"):
			hangar.browse(-1 if event.is_action_pressed("left") else 1)
		elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_B:
			hangar.buy_ship()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if state == "map":
		if star_map.key(event): get_viewport().set_input_as_handled()
		return
	if drafting:
		# T still switches the autopilot while a card screen is up.
		if event.is_action_pressed("autopilot"):
			cycle_autopilot()
			return
		if draft.key(event): get_viewport().set_input_as_handled()
		return
	if state == "transition" and not paused and (event.is_action_pressed("start") or event.is_action_pressed("shoot")):
		# The results panel's CONTINUE (sf90).
		if results_age >= RESULTS_MIN: continue_sector()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("sound"):
		audio.cycle_mode()
		queue_redraw()
	# (sf143) An end screen answers only ENTER (AGAIN) and H (HANGAR): no world, map, tower or graphics keys.
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_G and state == "title":
		cycle_graphics()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F3:
		toggle_frame_stats()
	elif event.is_action_pressed("map") and state == "title":
		open_map()
	elif event.is_action_pressed("autopilot"):
		cycle_autopilot()
	elif event.is_action_pressed("hangar") and state in ["won", "lost"]:
		go_home()
	elif event.is_action_pressed("hangar") and state != "playing":
		open_hangar()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_B and state == "title":
		start_tower()
	elif event.is_action_pressed("start") and state in ["title", "won", "lost"]:
		if state == "title" and dashboard_node.page == "convoy run": start_convoy()
		elif state == "title" and has_saved_sector(): resume_saved_sector()
		elif state == "title": start_game()
		else: play_again()
	elif event.is_action_pressed("restart"):
		relaunch()
	elif (event.is_action_pressed("left") or event.is_action_pressed("right")) and state == "title":
		set_world(wrapi(world + (-1 if event.is_action_pressed("left") else 1),1,WORLDS+1))
	elif event.is_action_pressed("quit") and state == "playing" and paused:
		press_quit()
	elif event.is_action_pressed("pause_game") and state == "playing":
		if armory_open: close_flight_armory()
		elif pause_settings: close_pause_settings()
		else: paused = not paused
		queue_redraw()

## Keeps the pause screen's QUIT REGION button in step with the game (runs while paused too).
func _process(delta: float) -> void:
	update_cover()
	if not preview_sim: Art.fitted = profile.equipment
	if state == "playing" and not paused and not drafting:
		frame_stats.tick(frame_context())
		last_cost = frame_cost()
		frame_stats.add_cost(frame_context(), last_cost)
		check_auto_graphics()
	else:
		frame_stats.skip()
		# (AUTO looks only at unbroken stretches of flight.)
		auto_frames = 0
	auto_note = maxf(0.0, auto_note - delta)
	last_autopilot_us = autopilot_us
	logic_us = 0
	autopilot_us = 0
	logic_steps = 0
	FrameStats.draw_us = 0
	if show_frame_stats and state == "playing": queue_redraw()
	var show: bool = state == "playing" and paused and not drafting
	if not show:
		quit_armed = 0.0
		pause_settings = false
		if armory_open: close_flight_armory(false)
	quit_armed = maxf(0.0, quit_armed - delta)
	if quit_button == null: return
	var page := pause_settings or armory_open
	quit_button.visible = show and not page
	update_pause_shop(show and not preview_sim and not page and not duel)
	if settings_button != null:
		settings_button.visible = show and not page and not preview_sim
		for b in settings_controls: b.visible = show and pause_settings
	update_flight_armory(show and armory_open)
	if rescue_button != null:
		var offer := rescue_offer()
		rescue_button.visible = offer
		rescue_button.position = rescue_spot(0)
		# (sf171) On touch, mobile_controls.gd takes its taps with any finger.
		rescue_button.mouse_filter = Control.MOUSE_FILTER_IGNORE if mobile_mode else Control.MOUSE_FILTER_STOP
		if offer: rescue_button.modulate = Color(1, 1, 1, 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.008))
	update_ad_buttons()
	if pause_save_button != null:
		var can_save := show and can_pause_save() and not pause_settings and not armory_open
		if pause_save_button.visible != can_save:
			pause_save_button.visible = can_save
			place_pause_buttons()
	var caption := ("TAP AGAIN TO QUIT" if mobile_mode else "Q AGAIN  /  CONFIRM QUIT") if quit_armed > 0.0 else ("QUIT REGION" if mobile_mode else "Q  /  QUIT REGION")
	if convoy != null and quit_armed <= 0.0: caption = "QUIT ESCORT" if mobile_mode else "Q  /  QUIT ESCORT"
	if duel and quit_armed <= 0.0: caption = "QUIT DUEL" if mobile_mode else "Q  /  QUIT DUEL"
	if quit_button.text != caption: quit_button.text = caption
	quit_button.modulate = Color(1.0, 0.72, 0.62) if quit_armed > 0.0 else Color.WHITE
	if continue_button != null:
		continue_button.visible = state == "transition" and not drafting and not paused
		continue_button.disabled = results_age < RESULTS_MIN
		var can_save := continue_button.visible and not tower and not daily and stage < 5
		save_exit_button.visible = can_save
		save_exit_button.disabled = results_age < RESULTS_MIN or (skills_enabled and build.pending > 0)
		continue_button.position.x = 350 if can_save else RESULTS_BUTTON.position.x

## Does a touch land on the pause screen's QUIT REGION or SAVE & EXIT button? (A touch anywhere
## else resumes.)
func quit_button_hit(at: Vector2) -> bool:
	for sb in pause_shop:
		if sb.visible and Rect2(sb.position, sb.size).has_point(at): return true
	if pause_save_button != null and pause_save_button.visible and Rect2(pause_save_button.position, pause_save_button.size).has_point(at): return true
	for b in [settings_button, armory_back] + settings_controls + armory_buys:
		if b != null and b.visible and Rect2(b.position, b.size).has_point(at): return true
	return quit_button != null and quit_button.visible and Rect2(quit_button.position, quit_button.size).has_point(at)

## (sf109) The pause screen's buttons: SAVE & EXIT then QUIT REGION side by side (QUIT REGION alone
## where a sector cannot be saved: the Boss Tower and the daily run).
func place_pause_buttons() -> void:
	var both := pause_save_button != null and pause_save_button.visible
	if mobile_mode:
		# (sf162) SAVE & EXIT, SETTINGS, QUIT REGION across (SETTINGS and QUIT REGION when a sector
		# cannot be saved).
		quit_button.size = Vector2(196, 64)
		if pause_save_button != null:
			pause_save_button.size = Vector2(196, 64)
			pause_save_button.position = Vector2(330, 336)
		if settings_button != null: settings_button.position = Vector2(542, 336) if both else Vector2(436, 336)
		quit_button.position = Vector2(754, 336) if both else Vector2(648, 336)
	else:
		quit_button.position = Vector2(465, 500) if both else Vector2(145, 500)
		if pause_save_button != null: pause_save_button.position = Vector2(145, 500)
		if settings_button != null: settings_button.position = Vector2(145, 580)

## (sf162) SETTINGS on the pause screen: its buttons replace the pause screen's until BACK (or ESC,
## P, the phone's back button). Taps elsewhere do not resume the flight while it is open.
func open_pause_settings() -> void:
	if state != "playing" or not paused or drafting: return
	pause_settings = true
	quit_armed = 0.0
	label_pause_settings()
	queue_redraw()

func close_pause_settings() -> void:
	pause_settings = false
	queue_redraw()

func pause_setting(kind: String) -> void:
	match kind:
		"sound": audio.cycle_mode()
		"graphics": cycle_graphics()
		"touch": cycle_touch()
		"back":
			close_pause_settings()
			return
	label_pause_settings()
	queue_redraw()

func label_pause_settings() -> void:
	for b in settings_controls:
		match String(b.get_meta("kind")):
			"sound": b.text = "SOUND: " + audio.mode_name()
			"graphics": b.text = "GRAPHICS: " + graphics_label()
			"touch": b.text = "TOUCH: %d%%" % profile.touch_sens
			"back": b.text = "BACK"

## (sf110) The pause screen's ARMORY: a row under the flight card on touch, a 2×2 block beside
## it on the keyboard layout.
func place_pause_shop() -> void:
	for i in range(pause_shop.size()):
		var sb := pause_shop[i]
		if mobile_mode:
			# (sf135) Five across; (sf163) at the top, the flight card gone.
			sb.position = Vector2(330 + i * 128, 130)
			sb.size = Vector2(120, 46)
		else:
			sb.position = Vector2(780 + (i % 2) * 210, 368 + (i / 2) * 64)
			sb.size = Vector2(200, 56)

## Where a supply stands for this flight: "ok" to buy, "full" (carrying the most), or "poor".
func flight_buy_state(item: String) -> String:
	var full := false
	match item:
		"missile": full = missiles >= T.MISSILE_CAP
		"laser": full = laser >= MAX_LASERS
		"shield": full = shields >= FLIGHT_SHIELD_CAP
		"bomb": full = bombs >= FLIGHT_BOMB_CAP
		"ice": full = ices >= FLIGHT_ICE_CAP
	if full: return "full"
	if profile.credits < int(Progression.ITEMS[item].cost) or not profile.save_error.is_empty(): return "poor"
	return "ok"

## Buys a supply straight into this flight (paused): +3 missiles (to the cap), +1 laser, +1 shield
## to raise (sf127), +1 bomb. The shards are spent and saved at once.
func buy_in_flight(item: String) -> void:
	if state != "playing" or not paused or preview_sim: return
	flight_buy(item)

## (sf121) Is the low-hull SHIELD offer up? In flight (not paused or picking skills), the hull at a
## third or less, no shield up or carried, and the shards to pay for it.
func rescue_offer() -> bool:
	return state == "playing" and not paused and not drafting and not preview_sim and hull_hp > 0 and float(hull_hp) <= max_hull_hp() * RESCUE_HULL and armor_shield <= 0 and shields <= 0 and flight_buy_state("shield") == "ok"

## The offer taken: the shield is bought and goes up at once, mid-flight.
func rescue_buy() -> void:
	if not rescue_offer(): return
	if flight_buy("shield"):
		raise_shield()
		burst(player, Color("8ee6d8"), 16)

## --- (sf133) rewarded ad offers (ads.gd) ---------------------------------------------------------
var ad_shield_button: Button
var ad_bonus_button: Button

func make_ad_button(glyph: String, action: Callable) -> Button:
	var b: Button = (load("res://scripts/ui_button.gd") as GDScript).new()
	b.z_index = 40
	b.focus_mode = Control.FOCUS_NONE
	b.set("glyph", glyph)
	b.set("glyph_size", 11.0)
	UiStyle.style_button(b, "secondary", 17)
	UiStyle.pad_left(b, 38)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.visible = false
	b.pressed.connect(action)
	add_child(b)
	return b

## What the screen now showing just paid: the sector's tally, plus the daily's or the rush's reward.
func ad_payout() -> int:
	var paid := int(tally.get("total", 0))
	if state == "won" and daily: paid += daily_reward
	if state == "won" and boss_rush: paid += rush_reward
	return paid

func ad_ready() -> bool:
	return ads != null and not preview_sim and not autopilot_on and ads.can_offer()

## +50% on a payout: on the results panel (sectors 1-4, tower floors) and the end screens (a world,
## a daily run, a Boss Rush), once each.
func ad_bonus_offer() -> bool:
	if not ad_ready() or paused or drafting or ad_bonus > 0 or ad_payout() <= 0: return false
	return (state == "transition" and results_age >= RESULTS_MIN) or state == "won"

func ad_bonus_take() -> void:
	if ad_bonus_offer(): ads.watch(ad_bonus_pay)

func ad_bonus_pay() -> void:
	if ad_bonus > 0 or not state in ["transition", "won"]: return
	ad_bonus = Ads.bonus_for(ad_payout())
	profile.credits += ad_bonus
	run_credits += ad_bonus
	if state == "transition" and checkpoint_active:
		save_sector_checkpoint()
	else:
		profile.save_profile()
	audio.play("coin")
	queue_redraw()

## A free shield, once a sector, when the hull is down to a third with no shield up or carried
## (beside the BUY SHIELD offer, which needs shards). Not in the Boss Rush (its times are a race).
func ad_shield_offer() -> bool:
	return ad_ready() and state == "playing" and not paused and not drafting and not ad_shield_used and not boss_rush and hull_hp > 0 and float(hull_hp) <= max_hull_hp() * RESCUE_HULL and armor_shield <= 0 and shields <= 0

func ad_shield_take() -> void:
	if not ad_shield_offer(): return
	ad_shield_used = true
	ads.watch(ad_shield_pay)

func ad_shield_pay() -> void:
	if state != "playing": return
	shields += 1
	raise_shield()
	burst(player, Color("8ee6d8"), 16)

## --- (sf171) REVIVE and the low-hull offers' place --------------------------------------------
var revive_button: Button
const BossTips = preload("res://scripts/boss_tips.gd")
var boss_tips_button: Button
var tips_page: BossTips

func open_boss_tips() -> void:
	if state != "lost" or duel or defeated_by.is_empty(): return
	if tips_page == null:
		tips_page = BossTips.new()
		tips_page.closed.connect(close_boss_tips)
		add_child(tips_page)
	state = "boss_tips"
	tips_page.open_for(defeated_by,defeated_by_title,stage,SUPER_NAMES)
	if mobile_controls != null: mobile_controls.sync()
	update_ad_buttons()
	queue_redraw()

func close_boss_tips() -> void:
	if state != "boss_tips": return
	tips_page.hide()
	state = "lost"
	if mobile_controls != null: mobile_controls.sync()
	update_ad_buttons()
	queue_redraw()

## The low-hull offers' slots under the top bar's right end (row 0, then 1), clear of a cutout.
func rescue_spot(row: int) -> Vector2:
	return Vector2(RESCUE_RIGHT - RESCUE_SIZE.x - hud_inset.z, RESCUE_TOP + hud_inset.y + row * (RESCUE_SIZE.y + 6.0))

## A touch at `at` on a low-hull offer takes it (any finger: the pad's thumb keeps flying).
func rescue_touch(at: Vector2) -> bool:
	if rescue_button != null and rescue_button.visible and Rect2(rescue_button.position, rescue_button.size).grow(6.0).has_point(at):
		rescue_buy()
		return true
	if ad_shield_button != null and ad_shield_button.visible and Rect2(ad_shield_button.position, ad_shield_button.size).grow(6.0).has_point(at):
		ad_shield_take()
		return true
	return false

## At a defeat, before it sets them aside: the save to resume and SAVE & EXIT's start.
func keep_for_revive() -> void:
	revive_keep = {"checkpoint": profile.checkpoint.duplicate(true), "active": checkpoint_active, "sector_start": sector_start.duplicate(true)}

## REVIVE: once a run, on the defeat screen, while an ad (or a supporter's free reward) is ready.
func revive_offer() -> bool:
	return convoy == null and ad_ready() and state == "lost" and not paused and not revive_used and not revive_keep.is_empty()

func revive_take() -> void:
	if revive_offer(): ads.watch(revive_pay)

## The ad watched: the flight goes on from where the ship fell, the hull full, a moment's grace,
## and the shots that were about to land cleared.
func revive_pay() -> void:
	if state != "lost" or revive_keep.is_empty(): return
	revive_used = true
	if bool(revive_keep.get("active", false)):
		profile.checkpoint = revive_keep.get("checkpoint", {}).duplicate(true)
		profile.checkpoint.revive_used = true
		checkpoint_active = true
	sector_start = revive_keep.get("sector_start", {})
	if not sector_start.is_empty(): sector_start.revive_used = true
	revive_keep = {}
	state = "playing"
	paused = false
	hull_hp = max_hull_hp()
	hull_lag = 1.0
	invincible = REVIVE_GRACE
	bullets = bullets.filter(func(b): return b.friendly)
	profile.save_profile()
	if mobile_controls != null: mobile_controls.reset()
	audio.play("shield_up")
	burst(player, Color("8ee6d8"), 24)
	queue_redraw()

var next_button: Button
## (sf138) FLY THERE: the suggested world, at the suggested level.
func fly_next() -> void:
	if not next_shown(): return
	var w := int(next_suggest.world)
	profile.set_level_pick(w, int(next_suggest.level))
	next_suggest = {}
	set_world(w)
	start_game()

func update_ad_buttons() -> void:
	if boss_tips_button != null:
		boss_tips_button.visible = state == "lost" and not duel and not defeated_by.is_empty() and not paused
		if boss_tips_button.visible:
			boss_tips_button.position = Vector2(755,470) if revive_offer() else REVIVE_RECT.position
	if next_button != null: next_button.visible = next_shown()
	if ad_shield_button == null: return
	var supporter := Store.is_supporter()
	var shield_on := ad_shield_offer()
	ad_shield_button.visible = shield_on
	if shield_on:
		ad_shield_button.position = rescue_spot(1 if rescue_button.visible else 0)
		ad_shield_button.size = RESCUE_SIZE
	ad_shield_button.mouse_filter = Control.MOUSE_FILTER_IGNORE if mobile_mode else Control.MOUSE_FILTER_STOP
	if revive_button != null:
		var rv := revive_offer()
		revive_button.visible = rv
		if rv:
			revive_button.text = "REVIVE WITH FULL HULL" + ("  ·  FREE" if supporter else "  ·  WATCH AD")
			revive_button.modulate = Color(1, 1, 1, 0.86 + 0.14 * sin(Time.get_ticks_msec() * 0.006))
		ad_shield_button.text = "FREE SHIELD" + ("" if supporter else "  ·  AD")
	var bonus_on := ad_bonus_offer()
	ad_bonus_button.visible = bonus_on
	if bonus_on:
		var r := AD_BONUS_RESULTS if state == "transition" else ad_end_rect()
		ad_bonus_button.position = r.position
		ad_bonus_button.size = r.size
		ad_bonus_button.text = "+%d" % Ads.bonus_for(ad_payout()) + ("  ·  FREE" if supporter else "  ·  WATCH AD")
		ad_bonus_button.set("glyph", "shard")
		ad_bonus_button.set("glyph_col", UiStyle.GOLD)

## The offer's look: a dark card with a gold edge and gold text (gold is for shards).
func style_rescue(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_font_override("font", UiStyle.bold())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, UiStyle.GOLD)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.anti_aliasing = true
		box.bg_color = Color(0.05, 0.08, 0.12, 0.88) if st != "pressed" else Color(0.18, 0.15, 0.06, 0.95)
		box.border_color = UiStyle.GOLD
		box.set_border_width_all(2)
		box.content_margin_left = 40
		b.add_theme_stylebox_override(st, box)

## Spends the shards on a supply and puts it in this flight; false if it could not be bought.
func flight_buy(item: String) -> bool:
	if state != "playing" or preview_sim or flight_buy_state(item) != "ok": return false
	var cost: int = int(Progression.ITEMS[item].cost)
	profile.credits -= cost
	if not profile.save_profile():
		profile.credits += cost
		return false
	match item:
		"missile": missiles = mini(T.MISSILE_CAP, missiles + T.MISSILES_PER_PICKUP)
		"laser": laser = mini(MAX_LASERS, laser + 1)
		"shield": shields += 1
		"bomb": bombs += 1
		"ice": ices += 1
	audio.play("pickup")
	queue_redraw()
	return true

## (sf166) The in-flight ARMORY: opened by BUY ARMORY (the flight pauses under it), its previews
## made the first time; BACK (or ESC, P, the phone's back button) closes it and the flight resumes.
func open_flight_armory() -> void:
	if state != "playing" or drafting or preview_sim: return
	paused = true
	pause_settings = false
	quit_armed = 0.0
	armory_open = true
	if armory_previews.is_empty():
		for i in range(SHOP_ITEMS.size()):
			var w: Node2D = (load("res://scripts/upgrade_preview.gd") as GDScript).new()
			w.rect = Rect2(flight_armory_x(i), 226, FLIGHT_ARMORY_W, 164)
			w.source = profile
			w.z_index = 41
			add_child(w)
			armory_previews.append(w)
	for i in range(SHOP_ITEMS.size()):
		armory_previews[i].show_part("item", SHOP_ITEMS[i])
		armory_previews[i].visible = true
	update_flight_armory(true)
	queue_redraw()

func close_flight_armory(resume: bool = true) -> void:
	armory_open = false
	for w in armory_previews: w.visible = false
	update_flight_armory(false)
	if resume and state == "playing": paused = false
	if mobile_controls != null: mobile_controls.sync()
	queue_redraw()

func update_flight_armory(show: bool) -> void:
	if armory_back == null: return
	armory_back.visible = show
	for w in armory_previews: w.visible = show
	for i in range(armory_buys.size()):
		var b := armory_buys[i]
		b.visible = show
		if not show: continue
		var item: String = SHOP_ITEMS[i]
		var st := flight_buy_state(item)
		var caption := "FULL" if st == "full" else "BUY  %d" % int(Progression.ITEMS[item].cost)
		if b.text != caption: b.text = caption
		b.disabled = st != "ok"

func update_pause_shop(show: bool) -> void:
	for i in range(pause_shop.size()):
		var sb := pause_shop[i]
		sb.visible = show
		if not show: continue
		var item: String = SHOP_ITEMS[i]
		var st := flight_buy_state(item)
		var caption := "FULL" if st == "full" else "%d" % int(Progression.ITEMS[item].cost)
		if sb.text != caption: sb.text = caption
		sb.disabled = st != "ok"

## (sf109) Can this flight be saved from the pause screen? A campaign sector, with its start kept.
func can_pause_save() -> bool:
	return state == "playing" and paused and not drafting and not tower and not daily and not boss_rush and not duel and not preview_sim and RunCheckpoint.valid(sector_start, profile)

## (sf109) SAVE & EXIT from the pause screen: the shards collected in this sector are banked now
## (like QUIT REGION), and the checkpoint is the sector's start (the hull, skills, missiles and
## score it began with): RESUME on the home screen starts this sector again.
func pause_save_and_exit() -> void:
	if not can_pause_save(): return
	pay_sector(false)
	var previous: Dictionary = profile.checkpoint
	profile.checkpoint = sector_start.duplicate(true)
	if not profile.save_profile():
		profile.checkpoint = previous
		return
	end_flight()
	state = "title"
	queue_redraw()

## (sf109) The flight's monsters, shots and effects cleared away (QUIT REGION, SAVE & EXIT).
func end_flight() -> void:
	convoy = null
	for enemy in enemies:
		enemy.queue_free()
	enemies.clear()
	bullets.clear()
	sparks.clear()
	clear_shot_fx()
	inks.clear()
	core_lanes.clear()
	reset_open_core()
	columns.clear()
	shards.clear()
	gems.clear()
	beams.clear()
	arcs.clear()
	volley_queue.clear()
	deferred_hits.clear()
	boss = null
	boss_spawned = false
	drafting = false
	if draft != null: draft.close()
	set_darkness(false)
	quit_armed = 0.0
	paused = false
	set_autopilot(false)
	checkpoint_active = false
	if mobile_controls != null: mobile_controls.reset()

## First press arms QUIT REGION, a second one (within QUIT_CONFIRM seconds) quits.
func press_quit() -> void:
	if state != "playing" or not paused: return
	if quit_armed > 0.0: quit_region()
	else: quit_armed = QUIT_CONFIRM
	queue_redraw()

## Leaves the region mid-flight: the run ends and the star map opens so another region can be
## picked. Shards already collected stay banked.
func quit_region() -> void:
	if convoy != null:
		pay_sector(false)
		profile.save_profile()
		end_flight()
		state = "title"
		start_title_world()
		dashboard_node.navigate("challenges")
		return
	# (sf188) A duel quits to the LASER WARS page.
	if duel:
		leave_duel()
		return
	if not clear_active_checkpoint(): return
	pay_sector(false)
	for enemy in enemies:
		enemy.queue_free()
	enemies.clear()
	bullets.clear()
	sparks.clear()
	clear_shot_fx()
	inks.clear()
	core_lanes.clear()
	reset_open_core()
	columns.clear()
	shards.clear()
	gems.clear()
	beams.clear()
	arcs.clear()
	volley_queue.clear()
	deferred_hits.clear()
	boss = null
	boss_spawned = false
	drafting = false
	if draft != null: draft.close()
	set_darkness(false)
	quit_armed = 0.0
	paused = false
	set_autopilot(false)
	state = "title"
	profile.save_profile()
	if mobile_controls != null: mobile_controls.reset()
	open_map()

func set_autopilot(on: bool, tour: bool = false, bosses: bool = false) -> void:
	autopilot_on = on
	autopilot_tour = on and (tour or bosses)
	autopilot_bosses = on and bosses
	if on and state == "playing": paused = false
	queue_redraw()

## OFF → THIS WORLD → ALL WORLDS → BOSS FIGHTS → OFF. Choosing ALL WORLDS or BOSS FIGHTS before
## launch starts from World 1.
func cycle_autopilot() -> void:
	if not autopilot_on:
		set_autopilot(true)
	elif not autopilot_tour:
		set_autopilot(true, true)
		if state in ["title", "won", "lost"]: set_world(1)
	elif not autopilot_bosses:
		set_autopilot(true, true, true)
		if state in ["title", "won", "lost"]: set_world(1)
	else:
		set_autopilot(false)

func set_world(value: int) -> void:
	world = clampi(value, 1, WORLDS)
	profile.world = world
	profile.save_profile()
	backdrop.world = world
	backdrop.stage = 1
	queue_redraw()

## --- LASER WARS (sf188): the game side of a duel (start and finish: game_sectors.gd) -------------
## A duel step: the pilot's stick and laser (C, SPACE or the touch button) into laser_wars.gd, then
## its sounds and sparks.
func duel_step(delta: float) -> void:
	var move := Vector2.ZERO if preview_sim else Input.get_vector("left", "right", "up", "down")
	if mobile_controls != null: move = (move + mobile_controls.direction).limit_length()
	var fire: bool = duel_fire or (not preview_sim and (Input.is_action_just_pressed("laser") or Input.is_action_just_pressed("shoot")))
	var dash_press: bool = duel_dash or (not preview_sim and Input.is_action_just_pressed("dash"))
	duel_fire = false
	duel_dash = false
	var speed: float = LaserWars.SPEED * (LaserWars.TOUCH_BOOST if mobile_mode else 1.0)
	lw.step(delta, move, speed, fire, dash_press)
	# (sf192) The touch DASH button's ring reads the duel's dash.
	dash_cooldown = float(lw.me.dash_cool)
	dash_time = float(lw.me.dash_t)
	player = Vector2(lw.me.p)
	elapsed += delta
	backdrop.distance += delta * 25.0
	# (sf190) The duel's sparks fly (the flight's own update is skipped in a duel: they used to hang).
	for i in range(sparks.size() - 1, -1, -1):
		sparks[i].life -= delta
		sparks[i].p += sparks[i].v * delta
		if sparks[i].life <= 0: sparks.remove_at(i)
	# (sf190) The duel's own sounds (audio.gd duel_*).
	for e in lw.events:
		match e:
			"tick": audio.play("duel_tick")
			"fight": audio.play("duel_fight")
			"beam_me": audio.play("laser_beam")
			"beam_cpu": audio.play("laser_beam", 0.85, -1.0)
			"clash":
				audio.play("duel_clash")
				burst(lw.clash_at, Color.WHITE, 24)
			"hit_cpu":
				audio.play("duel_strike")
				burst(Vector2(lw.cpu.p), LaserWars.CPU_COL, 30)
			"hit_me":
				audio.play("duel_strike", 0.85)
				burst(Vector2(lw.me.p), LaserWars.ME_COL, 30)
			"round_me": audio.play("duel_round")
			"round_cpu": audio.play("duel_round", 0.75, -3.0)
			"match_point": audio.play("duel_fight", 0.7, -4.0)
			"dash_me", "dash_cpu": audio.play("comet", 1.25 if e == "dash_me" else 1.05, -6.0)
			# (sf191) A power-up on the middle line, and one taken.
			"power": audio.play("duel_tick", 1.5, -2.0)
			"power_me", "power_cpu":
				audio.play("shield_up", 1.35 if e == "power_me" else 1.05, -2.0)
				burst(lw.power_at_taken, Color("ffd36b"), 20)
			"won", "lost": finish_duel(e == "won")

## QUIT from a paused duel: back to the LASER WARS page.
func leave_duel() -> void:
	end_flight()
	state = "title"
	start_title_world()
	if dashboard_node != null: dashboard_node.navigate("laser wars")
	queue_redraw()

## The pilot's own world again on the title screen.
func start_title_world() -> void:
	duel = false
	lw = null
	if profile.world != world: set_world(profile.world)
	backdrop.world = world

## (sf141, Jim: "Hangar should be the homescreen") HANGAR on an end screen: back to the home screen.
func go_home() -> void:
	if state not in ["won", "lost"]: return
	end_flight()
	state = "title"
	# (sf188) Out of a duel (its sky was DUEL_WORLD's; the line below brings the pilot's back).
	duel = false
	lw = null
	# (sf167) A world won picked the next expedition (profile.world): home flies it.
	if profile.world != world: set_world(profile.world)
	profile.save_profile()
	# (sf181) HANGAR is the home screen itself, whatever page a run was launched from.
	if dashboard_node != null and dashboard_node.page != "home": dashboard_node.navigate("home")
	queue_redraw()

## (sf181) After a tower re-fight (its end screen's BOSS TOWER): the tower page.
func open_tower_page() -> void:
	go_home()
	if dashboard_node != null: dashboard_node.navigate("tower")

func open_hangar() -> void:
	if state in ["playing", "hangar", "transition"]:
		return
	hangar_return = state
	state = "hangar"
	hangar.continue_saved = has_saved_sector()
	hangar.open(profile)
	queue_redraw()

## (sf168, Jim: "change the disabled lock button to unlock and it will lead the player to the
## region/challenge") Where a run can win look `id` (a hull or companion not owned, its goal not
## met): {"world", "level"}, or
## {"challenge": "tower" | "daily" | "rush"}; {} when it is owned, has no goal, or nothing can win
## it now (today's daily run already flown).
func look_route(id: String) -> Dictionary:
	if not Unlocks.GOALS.has(id) or Unlocks.owned(profile, id) or Unlocks.met(profile, id): return {}
	var g: Dictionary = Unlocks.GOALS[id]
	var n := int(g.n)
	match String(g.kind):
		"world": return {} if profile.cleared.has(n) else {"world": n, "level": 1}
		"worlds": return route_new()
		"planets": return route_planet()
		"veteran": return route_level(2)
		"elite": return route_level(3)
		"tower": return {"challenge": "tower"}
		"daily": return {} if daily_cleared_today() else {"challenge": "daily"}
		"rush": return {"challenge": "rush"}
	return {}

## The planets' worlds, the pilot's own planet first.
func planets_by_home() -> Array:
	var home := NextRegion.planet_worlds(clampi(int(profile.world), 1, WORLDS))
	var out: Array = [home]
	for planet in NextRegion.StarMapData.PLANETS:
		var ws: Array = []
		for r in planet.regions:
			if int(r.world) > 0 and int(r.world) <= WORLDS: ws.append(int(r.world))
		if ws != home: out.append(ws)
	return out

## A world not yet cleared: on the pilot's planet first, then the lowest anywhere.
func route_new() -> Dictionary:
	for ws in planets_by_home():
		for w in ws:
			if not profile.cleared.has(w): return {"world": w, "level": 1}
	return {}

## Toward a planet with every world cleared: the one with the fewest left (the pilot's first).
func route_planet() -> Dictionary:
	var best: Array = []
	var left := 99
	for ws in planets_by_home():
		var open: Array = ws.filter(func(w): return not profile.cleared.has(w))
		if not open.is_empty() and open.size() < left:
			left = open.size()
			best = open
	return {"world": best[0], "level": 1} if not best.is_empty() else {}

## A world to clear on level `l`: one already cleared on the level below (the pilot's planet first,
## the lowest world); else a step toward it (the level below, or a world not yet cleared).
func route_level(l: int) -> Dictionary:
	for ws in planets_by_home():
		for w in ws:
			if profile.world_level(w) == l - 1: return {"world": w, "level": l}
	return route_level(l - 1) if l > 2 else route_new()

## (sf168) The SHIP page's UNLOCK: flies look `id`'s route (a world on its level, the Boss Tower,
## today's daily run or this week's Boss Rush).
func unlock_look(id: String) -> void:
	var route := look_route(id)
	if route.is_empty(): return
	match String(route.get("challenge", "")):
		"tower": start_tower()
		"daily": start_daily()
		"rush": start_boss_rush()
		_:
			var w := int(route.world)
			profile.set_level_pick(w, int(route.level))
			set_world(w)
			start_game()

## (sf164, Jim: "Change launch button to continue if there is a saved game") The SHIP page's
## button: with a saved expedition it is CONTINUE and resumes it, flying the hull and companion
## just chosen (looks only); otherwise LAUNCH starts a new one, as before.
func hangar_launch() -> void:
	if has_saved_sector():
		profile.checkpoint.equipment = profile.checkpoint.equipment.duplicate()
		profile.checkpoint.equipment.hull = profile.equipment.hull
		profile.checkpoint.companion = profile.companion
		if has_saved_sector():
			resume_saved_sector()
			return
	start_game()

func open_map() -> void:
	if state not in ["title", "won", "lost"]:
		return
	map_return = state
	state = "map"
	star_map.profile = profile
	star_map.open(profile.world if tower else world)
	queue_redraw()

func close_map() -> void:
	star_map.close()
	state = map_return
	queue_redraw()

## A charted region was chosen on the star map: fly its world.
func launch_from_map(chosen: int) -> void:
	# (sf128) The level picked on the map is the one flown (start_game reads it).
	profile.set_level_pick(chosen, star_map.level)
	star_map.close()
	state = map_return
	set_world(chosen)
	start_game()

## (sf100) The hangar's 3D close-up viewer: built when opened (on the hangar's slot and part, or
## the companion tab), freed when closed, so it only renders while it is on screen. The hangar
## (and its live preview) is hidden meanwhile, and reopens on the last part previewed.
func open_viewer(tab: String = "kestrel") -> void:
	if state != "hangar" or viewer != null: return
	viewer = HangarViewer.new()
	add_child(viewer)
	viewer.setup(profile, hangar.slot, hangar.selection, tab)
	viewer.closed.connect(close_viewer)
	hangar.visible = false

func close_viewer() -> void:
	if viewer == null: return
	var shown_slot: String = viewer.slot
	var shown_part: String = viewer.preview.get(shown_slot, hangar.selection)
	var viewer_part_hull: String = viewer.preview.get("hull", profile.equipment.hull)
	viewer.queue_free()
	viewer = null
	if state == "hangar":
		hangar.visible = true
		# (sf109: the close-up still has a weapon focus; LOADOUT has no WEAPON tab.)
		if not shown_slot in hangar.TABS:
			shown_slot = "hull"
			shown_part = String(viewer_part_hull)
		hangar.select_slot(shown_slot)
		hangar.select_part(shown_part)

func close_hangar() -> void:
	close_viewer()
	hangar.hide()
	state = hangar_return
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == "title" and dashboard_node != null and dashboard_node.page != "home":
			dashboard_node.back()
		elif state == "boss_tips":
			close_boss_tips()
		elif state == "hangar" and viewer != null:
			close_viewer()
		elif state == "hangar":
			close_hangar()
		elif state == "map":
			star_map.back()
		elif state == "playing" and armory_open:
			close_flight_armory()
		elif state == "playing":
			if pause_settings: close_pause_settings()
			paused = true
		queue_redraw()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "playing":
		profile.save_profile()
		paused = true
		if mobile_controls != null:
			mobile_controls.release_all()
		queue_redraw()
var autopilot_us := 0
## (The last frame's costs, for benchmarks: frame_cost(), and the autopilot's share of its logic.)
var last_cost := {}
var last_autopilot_us := 0
func _physics_process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	simulate(delta)
	logic_us += Time.get_ticks_usec() - t0
	logic_steps += 1

func simulate(delta: float) -> void:
	if audio != null:
		# (sf160) The world's planet's track, its boss track while a boss is up; the title screen
		# plays the chosen world's track.
		var track: String = WORLD_MUSIC[clampi(world, 1, WORLD_MUSIC.size()) - 1]
		if state in ["playing", "transition"] and is_instance_valid(boss): track += "-boss"
		audio.music(track)
	# (sf133) Under a full-screen ad the flight holds still.
	if ads != null and ads.showing(): return
	if autopilot_on:
		autopilot.after_run(self, delta)
	if paused:
		# (The pause is a quiet moment to save what was banked in flight.)
		if state == "playing" and profile.credits != saved_credits:
			profile.save_profile()
			saved_credits = profile.credits
		return
	# (sf188) LASER WARS runs on its own rules (laser_wars.gd): no waves, skills or supplies.
	if duel:
		if state == "playing" and lw != null: duel_step(delta)
		queue_redraw()
		return
	if drafting:
		# The flight waits while a skill is chosen (the autopilot takes its favourite).
		draft_wait += delta
		if autopilot_on and draft_wait > 0.6:
			var choice: String = Skills.autopick(draft.choices, build)
			draft.close()
			on_skill_picked(choice)
		queue_redraw()
		return
	if skills_enabled and build.pending > 0 and state in ["playing", "transition"]:
		open_draft()
		return
	if state == "transition":
		transition -= delta
		results_age += delta
		if transition <= 0 and (autopilot_on or sector_continue): next_stage()
		queue_redraw()
		return
	if state == "playing":
		if autopilot_bosses: skip_to_boss()
		# (sf135) An ice bomb's freeze: the world's clock (wd) stands still; the ship's runs on.
		var wd := world_delta(delta)
		ice_time = maxf(0.0, ice_time - delta)
		elapsed += wd
		if is_instance_valid(boss): boss_clock += delta
		# (sf116) The Boss Rush's clock: the fight itself, from the boss's arrival.
		if boss_rush and is_instance_valid(boss) and boss.boss_arrived(): rush_time += delta
		invincible = maxf(0, invincible - delta)
		upgrade = maxf(0, upgrade - delta)
		clones = maxf(0,clones-delta)
		stealth = maxf(0,stealth-delta)
		beam_flash = maxf(0,beam_flash-delta)
		bomb_flash = maxf(0.0, bomb_flash - delta)
		shield_flash = maxf(0.0, shield_flash - delta * 2.0)
		# (sf147) The shield's look: its age, its hits fading, its shards flying.
		shield_age += delta
		for im in shield_impacts: im[1] = float(im[1]) + delta
		shield_impacts = shield_impacts.filter(func(im): return float(im[1]) < ShieldArt.HIT_T)
		if shield_break >= 0.0:
			shield_break += delta
			if shield_break > ShieldArt.BREAK_T: shield_break = -1.0
		hull_flash = maxf(0.0, hull_flash - delta * 2.5)
		if invincible <= 0.0: hull_lag = move_toward(hull_lag, hull_fraction(), delta * 0.5)
		# (sf77) No saving in flight: a disk write stutters on phones, and one came every 5 s while
		# shards were being banked. The pilot is saved at every sector's end, on defeat, when the
		# flight is paused and when the app goes to the background.
		shot_timer -= delta
		dash_cooldown = maxf(0.0, dash_cooldown - delta)
		halo_timer = maxf(0.0, halo_timer - delta)
		# (sf127) A raised ARMORY shield lasts SHIELD_TIME.
		if armor_shield > 0:
			shield_time -= delta
			if shield_time <= 0.0:
				armor_shield = 0
				shield_flash = 0.6
				shatter_shield()
		var movement := Vector2.ZERO if preview_sim else Input.get_vector("left", "right", "up", "down")
		if mobile_controls != null:
			movement = (movement + mobile_controls.direction).limit_length()
		if autopilot_on:
			# (Timed apart: the autopilot is not part of the game a player runs.)
			var ta := Time.get_ticks_usec()
			movement = autopilot.steer(self, delta)
			autopilot_us += Time.get_ticks_usec() - ta
		var move_speed := profile.move_speed() * (1.22 if mobile_mode else 1.0) * build.speed_mult()
		if movement.length() > 0.2 and (convoy == null or dash_time <= 0.0): dash_dir = movement.normalized()
		if not preview_sim and Input.is_action_just_pressed("dash"): dash()
		if dash_time > 0.0:
			dash_time -= delta
			var dash_from := player
			player += dash_dir * DASH_SPEED * delta
			if convoy != null:
				player = player.clamp(Vector2(48, 112), Vector2(PLAYER_MAX_X, 608))
				convoy.rescue_sweep(self, dash_from, player)
			if build.fusion("comet"): comet_step(delta, dash_from)
		else:
			player += movement * move_speed * delta
		if wd > 0.0 and is_instance_valid(boss) and boss.species == "bloat" and boss.bloat.inhale > 0.0:
			# The Bloatmaw's inhale drags the ship toward its maw.
			var maw: Vector2 = boss.position + boss.bloat.ext(boss.bloat.mouth_offset())
			player += (maw - player).normalized() * boss.bloat.pull_speed() * boss.bloat.inhale * delta
		player = player.clamp(Vector2(48, 112), Vector2(PLAYER_MAX_X, 608))
		if (mobile_mode or autopilot_on or preview_sim or Input.is_action_pressed("shoot")) and shot_timer <= 0:
			# (The leftover time carries over, so the fire rate is exact rather than rounded up to
			# whole frames: Rapid Fire's third level used to change nothing.)
			shot_timer = maxf(shot_timer + fire_interval(), 0.0)
			volley_count += 1
			var first := bullets.size()
			fire_all(1.0)
			record_volley(first)
			audio.play("shot", 0.97 + randf() * 0.08)
			# Multishot repeats the volley a moment later (level 1: every other volley); wingmen
			# fire with every other volley.
			for k in range(build.extra_volleys(volley_count)): volley_queue.append(0.075 * (k + 1))
			if volley_count % 2 == 1:
				# (sf100) The manta, if it fills the companion slot, fires the very same shots
				# (looks only: its bolts are drawn as the manta's).
				var manta: bool = profile.companion == "manta"
				# (sf107) The other companions likewise: the same shots, drawn as their own bolts.
				var pet: bool = CompanionArt.has(profile.companion)
				var flags := {"wing": true, "manta": true} if manta else ({"wing": true, "pet": profile.companion} if pet else {"wing": true})
				for wp in build.wing_points(player): add_shot(wp + Vector2(18, 0), Vector2(900, 0), flags.duplicate(), T.WING_SHARE)
				if (manta or pet) and build.wingmen() > 0: manta_shot_at = elapsed
		for k in range(volley_queue.size() - 1, -1, -1):
			volley_queue[k] -= delta
			if volley_queue[k] <= 0.0:
				volley_queue.remove_at(k)
				# (Multishot's repeat volley deals a share of a volley.)
				fire_all(T.MULTI_SHARE)
		if not preview_sim and Input.is_action_just_pressed("missile"):
			fire_missile()
		if not preview_sim and Input.is_action_just_pressed("laser"):
			activate_laser()
		if not preview_sim and Input.is_action_just_pressed("bomb"):
			blast_bomb()
		if not preview_sim and Input.is_action_just_pressed("shield"):
			raise_shield()
		if not preview_sim and Input.is_action_just_pressed("ice"):
			ice_bomb()
			if ice_time > 0.0: wd = 0.0
		update_bombs(delta)
		update_level(wd)
		# Cryo-slowed monsters move and act at 55% speed.
		var chilled := {}
		for e in enemies:
			if is_instance_valid(e) and e.chill > 0.0 and e.kind != "boss": chilled[e] = e.position
		update_enemies(wd)
		if wd <= 0.0:
			# (Hit flashes still fade on frozen monsters.)
			for e in enemies:
				if is_instance_valid(e):
					e.flash = maxf(0.0, e.flash - delta)
					e.hurt = maxf(0.0, e.hurt - delta)
		# (sf99, sf102) The final boss's entrance: its own animation, hurried after its first
		# FinalIntro.RUSH_AFTER s; the sequence round it (final_intro.gd) runs on intro_t.
		if intro_t >= 0.0 and wd > 0.0:
			intro_t += delta
			if is_instance_valid(boss):
				if not boss.boss_arrived():
					final_entry += delta
					var solar_rebirth: bool = boss.species == "phoenix" and boss.stage == 5
					if final_entry > FinalIntro.RUSH_AFTER and not solar_rebirth:
						update_enemies(delta * (FinalIntro.RUSH - 1.0))
				elif intro_arrived < 0.0:
					intro_arrived = 0.0
				else:
					intro_arrived += delta
			if not FinalIntro.active(intro_t, intro_arrived): intro_t = -1.0
		for e in chilled:
			if is_instance_valid(e):
				e.position = chilled[e] + (e.position - chilled[e]) * T.CHILL_SPEED
				e.age -= wd * (1.0 - T.CHILL_SPEED)
				e.cooldown += wd * (1.0 - T.CHILL_SPEED)
		update_bullets(delta)
		apply_deferred_hits()
		update_skills(delta)
		update_gems(delta)
		for i in range(inks.size() - 1, -1, -1):
			inks[i].age += wd
			inks[i].p.x -= 30 * wd
			if inks[i].age > 4.2: inks.remove_at(i)
		if state == "playing": update_shards(delta)
		if state == "playing" and convoy != null and elapsed >= Convoy.DURATION: finish_convoy()
		if state == "playing":
			backdrop.distance += delta * 95 * (FinalIntro.scroll(intro_t, intro_arrived) if intro_t >= 0.0 else 1.0)
	elif state == "title":
		backdrop.distance += delta * 25
	for i in range(sparks.size() - 1, -1, -1):
		sparks[i].life -= delta
		sparks[i].p += sparks[i].v * delta
		if sparks[i].life <= 0:
			sparks.remove_at(i)
	update_shot_fx(delta)
	# (sf106) Under a full-screen menu (home, loadout, close-up) nothing of the playfield shows:
	# it is not redrawn until the menu goes.
	var covered := menu_covers()
	if not covered: backdrop.queue_redraw()
	set_darkness(world == 2 and backdrop.stage == 4 and state == "playing")
	if darkness.visible:
		darkness.material.set_shader_parameter("ship", player - DARK_ORIGIN)
		var lit: bool = is_instance_valid(boss) and boss.species == "bloat"
		darkness.material.set_shader_parameter("lure_glow", minf(1.0, boss.bloat.core_light()) * 0.85 if lit else 0.0)
		if lit: darkness.material.set_shader_parameter("lure", boss.eye_position() - DARK_ORIGIN)
		# Anglers' lures light up the fish around them, and the Bloatmaw glows faintly all over.
		var lights: Array = []
		for e in enemies:
			if not is_instance_valid(e) or lights.size() >= 8: continue
			if e.kind == "angler":
				var glow := 0.75 + 0.2 * sin(e.age * 5.0)
				lights.append(Vector4(e.lure_position().x - DARK_ORIGIN.x, e.lure_position().y - DARK_ORIGIN.y, 150.0, glow))
				lights.append(Vector4(e.position.x - DARK_ORIGIN.x, e.position.y - DARK_ORIGIN.y, 110.0, 0.6))
			elif e.kind == "boss" and e.species == "bloat":
				var c: Vector2 = e.position + e.bloat.ext(e.bloat.body_center()) - DARK_ORIGIN
				lights.append(Vector4(c.x, c.y, e.bloat.body_radius() * 1.35, 0.5))
		while lights.size() < 8: lights.append(Vector4.ZERO)
		darkness.material.set_shader_parameter("lights", PackedVector4Array(lights.slice(0, 8)))
		darkness.material.set_shader_parameter("light_count", mini(8, lights.filter(func(l): return l.w > 0.0).size()))
	if not covered: queue_redraw()
## (sf106) The home screen, or the loadout / its close-up, covers the whole screen right now (they
## are opaque): the playfield under it needs no drawing.
var dashboard_node: Node2D
var was_covered := false
## Going under a menu: one last (empty) draw and the backdrop hidden; coming out: all back.
func update_cover() -> void:
	var covered := menu_covers()
	if covered == was_covered: return
	was_covered = covered
	backdrop.visible = not covered
	queue_redraw()

func menu_covers() -> bool:
	if state == "boss_tips": return true
	if state == "title": return dashboard_node != null and dashboard_node.visible
	if state == "hangar": return (hangar != null and hangar.visible) or viewer != null
	return false

const FINAL_RUSH_AFTER := FinalIntro.RUSH_AFTER
const FINAL_RUSH := FinalIntro.RUSH
## (sf90) The top bar's centre (the boss's or the swarm's bar, or the sector's approach), redrawn
## every frame on its own small layer over the HUD layer.
var live_layer: Node2D
var blast_layer: Node2D
var ring_layer: Node2D
var blast_shown := false

func _draw() -> void:
	# (sf106) Under a full-screen menu the playfield draws nothing (see menu_covers).
	if was_covered:
		if hud_layer != null: hud_layer.visible = false
		if live_layer != null: live_layer.visible = false
		if ring_layer != null: rings.send(ring_layer.get_canvas_item())
		return
	var t0 := Time.get_ticks_usec()
	hud_seen = false
	# (sf109) The shots, hits and missiles drawn are the equipped hull's.
	# (sf148) The hull flown and its looks (hulls/hull.gd).
	var h := hull_now()
	arsenal = h.arsenal
	ShotFx.ars = arsenal
	prism_shots = h.prism()
	shot_trail = h.shots.trail_length()
	draw_everything()
	# (sf154) This frame's rings, all in one command.
	if ring_layer != null: rings.send(ring_layer.get_canvas_item())
	if bare_end(): hud_seen = false
	if hud_layer != null and hud_layer.visible != hud_seen: hud_layer.visible = hud_seen
	if live_layer != null:
		live_layer.visible = hud_seen and state == "playing"
		if live_layer.visible: live_layer.queue_redraw()
		if intro_layer != null: intro_layer.queue_redraw()
	if blast_layer != null and (not bomb_blasts.is_empty() or blast_shown):
		blast_layer.queue_redraw()
		blast_shown = not bomb_blasts.is_empty()
	# (Last, so nothing covers it.)
	if show_frame_stats and state == "playing": draw_frame_stats()
	FrameStats.draw_us += Time.get_ticks_usec() - t0
	FrameStats.section("game_total", t0)

## Checkpoints live at settled campaign results, after rewards and before next-sector healing.
## Resuming never consumes supplies, replays a payout, or restores an older shard balance.
func has_saved_sector() -> bool:
	return RunCheckpoint.valid(profile.checkpoint, profile)

func save_sector_checkpoint() -> bool:
	if preview_sim or tower or daily or boss_rush or duel or state != "transition" or stage >= 5: return false
	return write_checkpoint(RunCheckpoint.capture(self))

func write_checkpoint(data: Dictionary) -> bool:
	var previous: Dictionary = profile.checkpoint
	profile.checkpoint = data
	if not profile.save_profile():
		profile.checkpoint = previous
		return false
	checkpoint_active = true
	return true

func enter_results() -> void:
	super.enter_results()
	if state == "won" and checkpoint_active:
		# The victory save commits this together with the payout and the world clear.
		profile.checkpoint = {}
		checkpoint_active = false
		sector_start = {}
	else:
		save_sector_checkpoint()

func on_skill_picked(id: String) -> void:
	super.on_skill_picked(id)
	if state == "transition": save_sector_checkpoint()

func start_game(consume_supplies: bool = true, campaign: bool = true) -> void:
	defeated_by = ""
	checkpoint_active = false
	sector_start = {}
	var packed: Dictionary = profile.items.duplicate()
	super.start_game(consume_supplies, campaign)
	build.hive_builds = campaign and world == 1 and not preview_sim
	if campaign and not preview_sim and not save_sector_entry():
		profile.items = packed
		end_flight()
		state = "title"
		push_error("Could not save the expedition. Packed supplies were kept.")

## (sf139, Jim: "Remove all skills gained when player dies and decides to play again") A defeat ends
## the run: a sector resumed from a checkpoint (or saved and resumed) is not offered again, so the
## next flight starts from scratch, with no skills.
func on_defeat() -> void:
	defeated_by = ""
	if not duel and is_instance_valid(boss) and boss.hp > 0 and BossTips.PAGES.has(boss.species):
		defeated_by = boss.species
		defeated_by_title = boss_name()
	if checkpoint_active: clear_active_checkpoint()
	sector_start = {}

func clear_active_checkpoint() -> bool:
	if not checkpoint_active: return true
	var previous: Dictionary = profile.checkpoint
	profile.checkpoint = {}
	if not profile.save_profile():
		profile.checkpoint = previous
		return false
	checkpoint_active = false
	return true

func continue_sector() -> void:
	if state != "transition" or drafting or (skills_enabled and build.pending > 0): return
	super.continue_sector()

func next_stage() -> void:
	var entering_campaign := state == "transition" and not (preview_sim or tower or daily or boss_rush or duel)
	super.next_stage()
	if entering_campaign and not save_sector_entry():
		push_error("Could not save sector entry. The previous sector results are still saved.")

func save_sector_entry() -> bool:
	sector_start = RunCheckpoint.capture(self)
	sector_start.stage = stage - 1
	sector_start["entry"] = true
	return write_checkpoint(sector_start)

func save_sector_and_exit() -> void:
	if drafting or (skills_enabled and build.pending > 0) or results_age < RESULTS_MIN: return
	if not save_sector_checkpoint(): return
	for e in enemies: e.queue_free()
	enemies.clear()
	bullets.clear()
	sparks.clear()
	beams.clear()
	clear_shot_fx()
	boss = null
	set_darkness(false)
	set_autopilot(false)
	if mobile_controls != null: mobile_controls.reset()
	checkpoint_active = false
	paused = false
	state = "title"
	queue_redraw()

func resume_saved_sector() -> void:
	if not has_saved_sector(): return
	var data: Dictionary = profile.checkpoint.duplicate(true)
	var old_equipment: Dictionary = profile.equipment.duplicate()
	var old_companion: String = profile.companion
	var old_world: int = profile.world
	profile.equipment = data.equipment.duplicate()
	profile.companion = data.companion
	profile.world = data.world
	if not profile.save_profile():
		profile.equipment = old_equipment
		profile.companion = old_companion
		profile.world = old_world
		return
	set_autopilot(false)
	world = data.world
	start_game(false, false)
	build.hive_builds = world == 1 and not preview_sim
	checkpoint_active = true
	if data.get("entry", false) or int(data.stage) == 0:
		if int(data.stage) > 0:
			stage = data.stage
			difficulty = data.get("difficulty", 1)
			super.next_stage()
		RunCheckpoint.restore_loadout(self, data)
		sector_start = data
	else:
		RunCheckpoint.restore(self, data)
		# Older pause saves describe the results immediately before the sector.
		if data.get("restart", false): next_stage()
	if not preview_sim: Art.fitted = profile.equipment

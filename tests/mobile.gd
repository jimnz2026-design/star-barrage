extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("PASS: " + message)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.mobile_mode = true
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	var ui = game.mobile_controls
	var touch := InputEventScreenTouch.new()
	# The launching finger goes down on LAUNCH; flight starts on touch-down.
	touch.index = 0
	touch.pressed = true
	touch.position = ui.launch.position + Vector2(40, 30)
	ui._input(touch)
	ui.launch.pressed.emit()
	ui.sync()
	check(game.state == "playing" and ui.active, "Touch launch starts flight")
	check(ui.launch.action_mode == BaseButton.ACTION_MODE_BUTTON_PRESS, "Launch fires on touch-down so the launching finger holds the flight")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = ui.center + Vector2(75, 0)
	ui._input(drag)
	check(ui.finger == 0 and ui.direction.x > 0.9, "Launching finger can slide straight onto the thumb pad")
	game._physics_process(0.1)
	check(game.player.x > 220 and game.bullets.size() > 0, "Thumb pad moves and ship automatically fires")
	touch.index = 3
	touch.position = ui.MISSILE_CENTER
	game.missiles = 3
	ui._input(touch)
	check(game.missiles == 2 and ui.direction.x > 0, "Second finger launches missile without interrupting movement")
	touch.pressed = false
	ui._input(touch)
	check(ui.direction.x > 0, "Second finger release does not stop movement")
	# (sf127) The ARMORY shield has its own button: shown while one is carried, a tap raises it.
	game.shields = 1
	game.armor_shield = 0
	touch.index = 4
	touch.pressed = true
	touch.position = ui.shield_at()
	ui._input(touch)
	check(game.armor_shield == game.SHIELD_HITS and game.shields == 0 and ui.direction.x > 0, "SHIELD button: a tap raises the carried shield, movement goes on")
	touch.pressed = false
	ui._input(touch)
	check(not ui.hits_shield(ui.shield_at()), "…and the button goes once none is carried")
	check(ui.shield_at().distance_to(ui.bomb_at()) > ui.SHIELD_RADIUS + ui.BOMB_RADIUS and ui.shield_at().distance_to(ui.laser_at()) > ui.SHIELD_RADIUS + ui.LASER_RADIUS, "…clear of the bomb and laser buttons")
	# (sf157, Jim: "Fix the arrangement of the armories") Round the missile, one arc: the laser,
	# shield, blast bomb, ice bomb and dash in fixed slots, evenly spaced, none touching another or
	# the missile, all inside the picture.
	var slots := [[ui.LASER_CENTER, ui.LASER_RADIUS], [ui.SHIELD_CENTER, ui.SHIELD_RADIUS], [ui.BOMB_CENTER, ui.BOMB_RADIUS], [ui.ICE_CENTER, ui.ICE_RADIUS], [ui.DASH_CENTER, ui.DASH_RADIUS]]
	var arc_ok := true
	for i in range(slots.size()):
		var c: Vector2 = slots[i][0]
		var r: float = slots[i][1]
		var want: Vector2 = ui.MISSILE_CENTER + Vector2.from_angle(deg_to_rad(ui.ARC_FROM + ui.ARC_STEP * i)) * ui.ARC_RADIUS
		if c.distance_to(want) > 1.0: arc_ok = false
		if c.distance_to(ui.MISSILE_CENTER) < r + ui.MISSILE_RADIUS + 20.0: arc_ok = false
		if c.x + r > 1270.0 or c.y + r > 663.0 or c.x - r < 900.0: arc_ok = false
		if i > 0:
			var p: Vector2 = slots[i - 1][0]
			if c.distance_to(p) < r + float(slots[i - 1][1]) + 6.0: arc_ok = false
	check(arc_ok, "The supply buttons sit evenly on an arc round the missile, apart and on screen")
	ui._process(1.0)
	check(not game.paused, "Flight keeps running while a finger stays on the screen")
	touch.index = 0
	ui._input(touch)
	check(ui.direction == Vector2.ZERO, "Captured finger release stops movement")
	# (sf73) No automatic pause: lifting every finger leaves the flight running.
	ui._process(2.0)
	ui.sync()
	var before: float = game.elapsed
	game._physics_process(0.1)
	check(not game.paused and game.elapsed > before, "Lifting every finger does not pause the flight")
	# The PAUSE button pauses it.
	touch.index = 6
	touch.pressed = true
	touch.position = ui.PAUSE_CENTER
	ui._input(touch)
	touch.pressed = false
	ui._input(touch)
	ui.sync()
	before = game.elapsed
	game._physics_process(0.1)
	check(game.paused and game.elapsed == before, "The PAUSE button pauses the flight")
	check(not ui.launch.visible, "No resume button clutters the pause")
	# The pause screen's QUIT REGION button: tapping it does not resume the flight.
	game._process(0.016)
	touch.index = 5
	touch.pressed = true
	touch.position = game.quit_button.position + game.quit_button.size * 0.5
	ui._input(touch)
	touch.pressed = false
	ui._input(touch)
	check(game.paused and game.quit_button.visible and game.quit_button.text == "QUIT REGION", "While paused a QUIT REGION button shows; tapping it does not resume the flight")
	# (sf162) SETTINGS on the pause screen, beside QUIT REGION: its page covers the pause screen's
	# buttons, a tap elsewhere does not resume, SOUND cycles the sound, BACK returns to the pause.
	var sb: Button = game.settings_button
	check(sb.visible and Rect2(sb.position, sb.size).intersects(Rect2(game.quit_button.position, game.quit_button.size)) == false and absf(sb.position.y - game.quit_button.position.y) < 1.0, "While paused, SETTINGS shows beside QUIT REGION")
	sb.pressed.emit()
	game._process(0.016)
	var ctl: Array = game.settings_controls
	check(game.pause_settings and not game.quit_button.visible and not sb.visible and ctl.size() == 4 and ctl.all(func(b): return b.visible), "SETTINGS opens SOUND, GRAPHICS, TOUCH and BACK over the pause screen")
	touch.index = 4
	touch.pressed = true
	touch.position = Vector2(200, 300)
	ui._input(touch)
	touch.pressed = false
	ui._input(touch)
	check(game.paused and game.pause_settings, "…a tap beside them does not resume the flight")
	var mode0: int = game.audio.mode
	ctl[0].pressed.emit()
	check(game.audio.mode == (mode0 + 1) % 3 and ctl[0].text == "SOUND: " + game.audio.mode_name(), "…SOUND cycles the sound and shows it")
	game.audio.mode = mode0
	var sens0: int = game.profile.touch_sens
	ctl[2].pressed.emit()
	check(game.profile.touch_sens != sens0 and ctl[2].text == "TOUCH: %d%%" % game.profile.touch_sens, "…TOUCH cycles the sensitivity")
	game.profile.touch_sens = sens0
	ctl[3].pressed.emit()
	game._process(0.016)
	check(game.paused and not game.pause_settings and game.quit_button.visible and sb.visible and not ctl[0].visible, "…and BACK returns to the pause screen, still paused")
	game.open_pause_settings()
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(game.paused and not game.pause_settings, "…the phone's back button closes it too, the flight still paused")
	# (sf162) The pause screen lists the run's skills, fusions first.
	game.build.levels = {"orbiters": 1, "chain": 2, "rapid": 1}
	var items: Array = game.pause_skill_items()
	check(items.size() == 4 and items[0][0] == "tesla" and items.slice(1).map(func(it): return it[0]) == ["rapid", "orbiters", "chain"] and int(items[3][3]) == 2, "The pause screen lists the fusion, then each skill with its level")
	game.build.levels = {}
	touch.index = 4
	touch.pressed = true
	touch.position = Vector2(640, 300)
	ui._input(touch)
	check(not game.paused and ui.active, "Touching anywhere resumes the flight")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.paused and ui.direction == Vector2.ZERO and ui.touches.is_empty(), "App interruption pauses and forgets fingers")
	# (sf165) Nothing from the ARMORY aboard: BUY ARMORY in the missile's corner pauses on the ARMORY row.
	game.paused = false
	ui.sync()
	game.missiles = 0
	game.laser = 0
	game.shields = 0
	game.bombs = 0
	game.ices = 0
	check(ui.no_armory() and ui.hits_buy(ui.missile_at()), "No supplies aboard: BUY ARMORY takes the missile's corner")
	var bt := InputEventScreenTouch.new()
	bt.index = 7
	bt.pressed = true
	bt.position = ui.missile_at()
	ui._input(bt)
	game._process(0.016)
	# (sf166) It opens the in-flight ARMORY: a card per supply with its live preview and BUY.
	check(game.paused and game.armory_open and game.armory_buys.all(func(b): return b.visible) and game.armory_previews.size() == 5 and game.armory_previews.all(func(w): return w.visible) and game.armory_back.visible and not game.quit_button.visible, "…a tap on it opens the ARMORY: five supplies, each with its live preview and BUY, and BACK")
	bt.index = 8
	bt.position = Vector2(640, 540)
	ui._input(bt)
	check(game.paused and game.armory_open, "…a tap beside them does not resume the flight")
	game.profile.credits = 500
	game.armory_buys[0].pressed.emit()
	game._process(0.016)
	check(game.missiles == 3 and game.profile.credits == 500 - int(game.Progression.ITEMS["missile"].cost), "…BUY puts the supply straight into this flight")
	game.armory_back.pressed.emit()
	game._process(0.016)
	check(not game.paused and not game.armory_open and not game.armory_back.visible and not game.armory_previews.any(func(w): return w.visible), "…and BACK closes it and the flight resumes")
	game.paused = false
	ui.sync()
	game.missiles = 1
	check(not ui.no_armory() and not ui.hits_buy(ui.missile_at()), "…and with a missile aboard the missile button is back")
	# (sf165) The shards to spend show in the top bar, redrawn when they change.
	var sig: Array = game.hud_signature()
	game.profile.credits += 40
	check(game.hud_signature() != sig, "The top bar's shard count follows the shards")
	game.paused = false
	game.state = "lost"
	ui.sync()
	ui.hangar_button.pressed.emit()
	check(game.state == "title" and not game.hangar.visible, "Touch HANGAR after a defeat: the home screen (sf141)")
	# (sf141) The daily run's end screen: DAILY AGAIN, HANGAR and the ad offer only.
	game.daily = true
	game.state = "won"
	ui.sync()
	check(game.bare_end() and ui.launch.visible and ui.launch.text == "DAILY AGAIN" and ui.hangar_button.visible, "Daily clear: DAILY AGAIN and HANGAR")
	check(not ui.world_button.visible and not ui.tower_button.visible and not ui.autopilot_button.visible and not ui.quality_button.visible and not ui.touch_button.visible and not ui.stats_button.visible, "…and no map, tower or settings")
	# (sf143) Every end screen is the same: AGAIN and HANGAR.
	game.daily = false
	for st in ["won", "lost"]:
		game.state = st
		ui.sync()
		check(ui.launch.visible and ui.launch.text == "FLY AGAIN" and ui.hangar_button.visible and not ui.world_button.visible and not ui.tower_button.visible and not ui.autopilot_button.visible and not ui.stats_button.visible, "Campaign %s: FLY AGAIN and HANGAR only" % st)
	game.tower = true
	ui.sync()
	check(ui.launch.text == "TOWER AGAIN" and not ui.tower_button.visible, "Tower: TOWER AGAIN and HANGAR only")
	game.tower = false
	game.state = "title"
	ui.launch.pressed.emit()
	check(game.state == "playing" and game.hull_hp > 0, "Touch retry resets flight")
	# Touch sensitivity: 50% (the original thumb pad) is the default again (sf73).
	# (sf119) The pad fades when the ship flies over it, so it never hides the ship.
	var keep: Vector2 = game.player
	game.player = Vector2(700, 300)
	check(ui.pad_cover() == 0.0, "Ship far from the pad: the pad is drawn normally")
	game.player = ui.center + Vector2(20, -10)
	check(ui.pad_cover() == 1.0, "Ship over the pad: the pad fades to an outline")
	game.player = ui.center + Vector2(ui.PAD_RADIUS + 35, 0)
	check(ui.pad_cover() > 0.4 and ui.pad_cover() < 0.6, "Ship near the pad: it fades in step (%.2f)" % ui.pad_cover())
	game.player = keep
	check(game.profile.touch_sens == 50, "Touch sensitivity starts at 50%, the original pad")
	ui.steer(Vector2(75, 0))
	check(ui.direction.x > 0.99, "Original pad: 75 px of thumb is full speed (%.2f)" % ui.direction.x)
	ui.steer(Vector2(37.5, 0))
	check(absf(ui.direction.x - 0.5) < 0.01, "Original pad: half of that is half speed (%.2f)" % ui.direction.x)
	ui.steer(Vector2(8, 0))
	check(ui.direction == Vector2.ZERO, "A wobble inside the 10 px dead zone does not move the ship")
	ui.steer(Vector2(200, 0))
	check(ui.knob.length() <= 60.0 and ui.direction.length() <= 1.0, "The knob shows the direction (60 px at full speed) and speed never exceeds full")
	game.cycle_touch()
	check(game.profile.touch_sens == 75, "TOUCH cycles 50 → 75")
	game.cycle_touch()
	check(game.profile.touch_sens == 100, "…→ 100")
	ui.steer(Vector2(24, 0))
	check(ui.direction.x > 0.99, "100%%: 24 px is full speed (%.2f)" % ui.direction.x)
	game.cycle_touch()
	check(game.profile.touch_sens == 50, "…→ 50")
	var P = load("res://scripts/progression.gd")
	var pilot = P.new()
	pilot.path = "user://test_touch_pilot.cfg"
	pilot.touch_sens = 75
	pilot.save_profile()
	var again = P.new()
	again.path = pilot.path
	again.load_profile()
	check(again.touch_sens == 75, "Touch sensitivity is saved with the pilot")
	# A save from before sf73 (touch 100 under the old key) comes back on the original pad.
	var cfg := ConfigFile.new()
	cfg.load(ProjectSettings.globalize_path(pilot.path))
	cfg.erase_section_key("settings", "touch2")
	cfg.set_value("settings", "touch", 100)
	cfg.save(ProjectSettings.globalize_path(pilot.path))
	var old_save = P.new()
	old_save.path = pilot.path
	old_save.load_profile()
	check(old_save.touch_sens == 50, "An older save's touch setting resets to the original pad")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pilot.path))
	quit(1 if failures else 0)

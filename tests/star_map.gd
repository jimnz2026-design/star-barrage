extends SceneTree
## The star map: six themed planets, 10 terrain-separated regions each; the ten worlds are
## charted regions, the rest are uncharted. Keyboard and touch navigation.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func press(game, action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	game._input(e)

func run_checks() -> void:
	var Data = load("res://scripts/star_map_data.gd")
	check(Data.PLANETS.size() == 6, "Six planets")
	var names := []
	var worlds := []
	var tens := true
	for p in Data.PLANETS:
		names.append(p.name)
		if p.regions.size() != 10: tens = false
		for r in p.regions:
			if int(r.world) > 0: worlds.append(int(r.world))
	check(tens, "Every planet has 10 regions")
	check(names == ["KHEPRI", "THALASSA", "PRISMARA", "FERRUM", "PYRRHA", "BOREAS"], "Planet names %s" % str(names))
	worlds.sort()
	check(worlds == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18], "Each of the eighteen worlds is exactly one charted region")
	check(Data.PLANETS[3].regions.filter(func(r): return int(r.world) in [4, 11]).size() == 2, "Ferrum (machine) holds The Foundry and The Iron Front")
	check(Data.PLANETS[1].regions.filter(func(r): return int(r.world) in [2, 9]).size() == 2, "Thalassa (ocean) holds The Drowned Moon and The Abyssal Trench")
	check(Data.PLANETS[0].regions.filter(func(r): return int(r.world) in [1, 5]).size() == 2, "Khepri (insect) holds The Hive and The Silk Deep")
	check(Data.PLANETS[4].regions.filter(func(r): return int(r.world) in [7, 10, 18]).size() == 3, "Pyrrha (fire) holds The Molten Crag, The Ember Sky and (sf130) The Glass Sea")
	check(Data.PLANETS[5].regions.filter(func(r): return int(r.world) in [8, 12, 17]).size() == 3 and Data.PLANETS[5].regions.filter(func(r): return int(r.world) > 0).size() == 3, "Boreas (ice) holds The Frozen Waste, The White Steppe and (sf129) The Rime Forest")
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var sm = game.star_map
	# Picking regions by pointer: each label point lies in its own region.
	var own := true
	for p in range(6):
		sm.planet = p
		for r in range(10):
			if sm.region_hit(Data.PLANETS[p].regions[r].at) != r: own = false
	check(own, "The region map picks the right region under every label")
	sm.planet = 0
	# Keyboard: M opens the map on the current world's planet.
	game.state = "title"
	game.set_world(6)
	press(game, "map")
	check(game.state == "map" and sm.visible and sm.view == "galaxy" and sm.planet == 2, "M opens the star map at the current world's planet (Prismara)")
	press(game, "right")
	check(sm.planet == 3, "RIGHT picks the next planet")
	press(game, "start")
	check(sm.view == "planet" and sm.planet == 3 and sm.world_at(3, sm.region) == 4, "ENTER lands on Ferrum, on its charted region (The Foundry)")
	press(game, "right")
	check(sm.world_at(3, sm.region) == 11, "RIGHT picks Ferrum's next region (The Iron Front)")
	press(game, "right")
	check(sm.world_at(3, sm.region) == 16, "RIGHT picks Ferrum's third region (The Glassworks)")
	press(game, "right")
	var uncharted: bool = sm.world_at(3, sm.region) == 0
	press(game, "start")
	check(uncharted and game.state == "map", "An uncharted region cannot be launched")
	check(sm.go_button.disabled, "…its launch button is disabled")
	press(game, "pause_game")
	check(sm.view == "galaxy", "ESC returns to the planets")
	press(game, "pause_game")
	check(game.state == "title" and not sm.visible, "…and ESC again closes the map")
	press(game, "map")
	press(game, "left")
	press(game, "left")
	press(game, "start")
	press(game, "start")
	check(game.state == "map" and game.star_map.choosing, "Choosing Khepri, then The Hive: ENTER opens the level chooser (sf179)")
	press(game, "start")
	check(game.state == "playing" and game.world == 1, "…ENTER again flies World 1 at the level highlighted")
	# Tapping a region only highlights it — even tapping the highlighted one again. Entering
	# takes ENTER or the LAUNCH button.
	game.paused = false
	game.state = "title"
	game.open_map()
	# (sf114) The planet the map opened on is only highlighted by the first tap; the second lands.
	check(not sm.planet_armed, "The map opens with no planet highlighted")
	sm.tap(sm.SPOTS[sm.planet])
	check(sm.view == "galaxy" and sm.planet_armed, "The first tap on a planet highlights it")
	var other: int = (sm.planet + 1) % sm.SPOTS.size()
	sm.tap(sm.SPOTS[other])
	check(sm.view == "galaxy" and sm.planet == other and sm.planet_armed, "Tapping another planet moves the highlight")
	sm.tap(sm.SPOTS[other - 1])
	sm.tap(sm.SPOTS[sm.planet])
	check(sm.view == "planet", "Tapping the highlighted planet lands on it")
	# (sf115) A finger tap arrives as a touch and an emulated mouse click: still only a highlight.
	var home_planet: int = sm.planet
	var home_region: int = sm.region
	sm.back()
	var spot: int = (sm.planet + 2) % sm.SPOTS.size()
	var screen: Vector2 = sm.get_global_transform_with_canvas() * sm.SPOTS[spot]
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = screen
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen
	sm.last_press_ms = -1000
	sm._input(touch)
	sm._input(click)
	check(sm.view == "galaxy" and sm.planet == spot and sm.planet_armed, "One finger tap (touch + emulated click) only highlights the planet")
	sm.last_press_ms = -1000
	sm._input(click)
	sm._input(touch)
	check(sm.view == "planet", "A second tap on it lands")
	sm.back()
	sm.planet = home_planet
	sm.planet_armed = true
	sm.confirm()
	sm.region = home_region
	sm.refresh()
	var hive: Vector2 = Data.PLANETS[sm.planet].regions[sm.region].at
	sm.region = (sm.region + 1) % 10
	sm.refresh()
	sm.tap(hive)
	check(game.state == "map" and sm.world_at(sm.planet, sm.region) == 1, "Tapping a region highlights it without entering")
	sm.tap(hive)
	sm.tap(hive)
	check(game.state == "map", "Tapping the highlighted region again still does not enter it")
	sm.go_button.pressed.emit()
	check(game.state == "map" and sm.choosing, "CHOOSE LEVEL opens the level chooser for the highlighted region (sf179)")
	sm.tap(sm.level_rect(1).get_center())
	check(game.state == "playing" and game.world == 1, "…and its level flies the region")
	# QUIT REGION on the pause screen: the first press arms it, the second quits to the map.
	game.elapsed = 20.0
	game.spawn("scout", Vector2(900, 300))
	check(not game.quit_button.visible, "No quit button while flying")
	press(game, "pause_game")
	game._process(0.016)
	check(game.paused and game.quit_button.visible, "The pause screen shows a QUIT REGION button")
	var credits: int = game.profile.credits
	game.quit_button.pressed.emit()
	game._process(0.016)
	check(game.state == "playing" and game.quit_armed > 0.0, "The first press only arms it (%s)" % game.quit_button.text)
	for i in range(int(game.QUIT_CONFIRM * 60) + 10): game._process(1.0 / 60)
	check(game.quit_armed == 0.0 and game.state == "playing", "Left alone, it disarms again")
	press(game, "quit")
	press(game, "quit")
	game._process(0.016)
	check(game.state == "map" and sm.visible and game.enemies.is_empty() and not game.quit_button.visible and game.profile.credits == credits, "Q twice quits the region to the star map; the battlefield is cleared and shards kept")
	sm.back()
	sm.back()
	check(game.state == "title", "Leaving the map after quitting goes to the title screen")
	game.queue_free()
	await process_frame
	print("Star map checks finished: %d failures" % failures)
	quit(failures)

extends SceneTree

var failures := 0

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	var bg = game.backdrop
	var map = game.star_map
	var last_path: String = bg.scenery.resource_path
	check(last_path.ends_with("/cavern-pixel.png"), "Home prepares the selected pilot's cavern")
	for path in bg.REGION_SCENERY.values():
		check(path == last_path or not ResourceLoader.has_cached(path), "Unused scenery loaded at home: " + path)
	check(not ResourceLoader.has_cached("res://assets/map-khepri.png") and map.globes.is_empty(), "A closed map owns no planet charts or globes")
	for world in range(2, 19):
		game.set_world(world)
		for sector in range(1, 6) if world == 2 else [1]:
			bg.stage = sector
			await process_frame
			var expected: String = "res://assets/w2-sector-%d.png" % sector if world == 2 else bg.REGION_SCENERY[world]
			check(bg.scenery.resource_path == expected, "Incorrect backdrop in world %d, sector %d" % [world, sector])
			check(not ResourceLoader.has_cached(last_path), "Previous scenery still held: " + last_path)
			last_path = expected
	game.open_map()
	map.confirm()
	var chart: String = map.map_sprite.texture.resource_path
	check(map.region_hit(map.Data.PLANETS[map.planet].regions[map.region].at) == map.region, "Opened planet has a working touch map")
	game.close_map()
	await process_frame
	check(map.globes.is_empty() and not ResourceLoader.has_cached(chart) and map.hit_image == null, "Closing the map releases the chart and hit map")
	game.start_tower()
	await process_frame
	check(bg.scenery.resource_path == bg.ARENA_PATH and not ResourceLoader.has_cached(last_path), "Tower owns its arena backdrop")
	game.start_game(false)
	await process_frame
	check(bg.scenery.resource_path == last_path and not ResourceLoader.has_cached(bg.ARENA_PATH), "Campaign restores its region after the tower")
	game.free()
	print("Region artwork checks: %d failures" % failures)
	quit(1 if failures else 0)

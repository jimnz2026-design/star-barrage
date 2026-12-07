extends SceneTree
## Uses an in-memory pilot, so dashboard checks never spend the player's shards.
func _initialize() -> void:
	call_deferred("check_dashboard")

func check_dashboard() -> void:
	var game = load("res://scripts/game.gd").new()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	await process_frame
	var dashboard = null
	for child in game.get_children():
		if child.get_script() == load("res://scripts/dashboard.gd"): dashboard = child
	assert(dashboard != null)
	assert(dashboard.visible)
	assert(not game.mobile_controls.launch.visible)
	assert(dashboard.controls.size() == 7)
	dashboard.navigate("settings")
	assert(dashboard.controls.size() == 5)
	dashboard.navigate("testing")
	assert(dashboard.controls.size() == 4)  # (sf152: + TEST PILOT)
	game.profile.credits = 100
	dashboard.navigate("armory")
	dashboard.purchase("missile")
	assert(game.profile.items.missile == 1)
	assert(game.profile.credits == 60)
	assert(dashboard.controls[1].disabled)
	dashboard.navigate("home")
	game.open_hangar()
	await process_frame
	assert(not dashboard.visible)
	game.close_hangar()
	await process_frame
	assert(dashboard.visible)
	game.open_map()
	await process_frame
	assert(not dashboard.visible)
	game.close_map()
	await process_frame
	assert(dashboard.visible)
	game.start_game()
	for weapon in ["pulse", "needle", "shell", "wave", "lance"]:
		game.profile.equipment.weapon = weapon
		game.fire_volley(Vector2(200, 350))
	await process_frame
	assert(not dashboard.visible)
	print("Dashboard: navigation, settings, armory transaction and mobile visibility passed.")
	quit()

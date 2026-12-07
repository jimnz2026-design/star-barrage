extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	game.player = Vector2(220, 300)
	game.invincible = 999.0
	for world in range(1, 19):
		var e = game.spawn(game.monster_of(world, "scout"), Vector2(710, 300))
		if e.scout_row != world - 1 or e.SCOUT_SHEET.get_size() != e.SCOUT_CELL * Vector2(2 * e.SCOUT_FRAMES, 18):
			push_error("Wrong scout artwork for world %d" % world)
			quit(1)
			return
		for frame in 90:
			game.update_enemies(1.0 / 60.0)
		if e.position.x >= 710 or not e.position.is_finite():
			push_error("Scout stalled in world %d" % world)
			quit(1)
			return
		game.remove_enemy(e)
		game.bullets.clear()
	# Dodge the shrimp after its claw opens. The bubble still crosses the original lane.
	var shrimp = game.spawn("shrimp", Vector2(745, 300))
	game.update_enemies(1.0 / 60.0)
	game.player.y = 590
	for frame in 90:
		game.update_enemies(1.0 / 60.0)
	var snaps: Array = game.bullets.filter(func(b): return b.get("snapbubble", false))
	if snaps.size() != 1 or absf(snaps[0].v.y) > 45.0:
		push_error("The pistol shrimp retargeted a committed snap")
		quit(1)
		return
	print("PASS: all 18 scout rows, flight paths and the shrimp's dodgeable snap.")
	quit()

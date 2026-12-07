extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(14)
	game.start_game()
	var boss = game.spawn("boss", Vector2(900, 370))
	var rig = boss.crab
	for attack in ["raise", "listen", "lodged", "keel_pass"]:
		rig.launch = Vector2(850, 360)
		rig.target = Vector2(280, 330)
		rig.change(attack)
		rig.step(0.38, rig.target, false)
		var before := [rig.pos, rig.tip(), rig.target, rig.angle, rig.clock, rig.timer, rig.phase]
		game.ices = 1
		game.ice_time = 0.0
		game.ice_bomb()
		for side in [Vector2(700, 125), Vector2(70, 595)]:
			game.player = side
			for frame in 8:
				game.update_keelsaw(boss, game.world_delta(1.0 / 60.0))
		if before != [rig.pos, rig.tip(), rig.target, rig.angle, rig.clock, rig.timer, rig.phase] or rig.event != "":
			push_error("Keelsaw moved or retargeted while frozen during " + attack)
			quit(1)
			return
		game.ice_time = 0.0
		game.update_keelsaw(boss, game.world_delta(1.0 / 60.0))
		if rig.clock <= float(before[4]) or (attack == "raise" and rig.pos.distance_to(before[0]) > 15.0):
			push_error("Keelsaw jumped or failed to resume during " + attack)
			quit(1)
			return
	print("PASS: Keelsaw holds position, aim, and blade through ice in four attacks and resumes on thaw.")
	quit()

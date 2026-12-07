extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error(label)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.skills_enabled = false
	await process_frame
	game.set_world(1)
	game.start_game()
	check(not game.hive_trial(), "Normal export uses the original approach")
	game.hive_trial_enabled = true
	check(game.hive_trial(), "Trial uses the new campaign opening")
	for flag in ["daily", "tower", "duel", "boss_rush", "preview_sim"]:
		game.set(flag, true)
		check(not game.hive_trial(), flag + " keeps its original encounters")
		game.set(flag, false)
	game.stage = 2
	check(not game.hive_trial(), "Sector 2 keeps its original encounters")
	game.stage = 1
	game.set_world(2)
	check(not game.hive_trial(), "World 2 keeps its original encounters")
	game.set_world(1)
	game.elapsed = 1.0
	game.update_level(0.016)
	check(game.enemies.size() == 4 and game.enemies.all(func(e): return e.kind == "scout" and e.position.y < 360), "Four scouts fly in the upper lane")
	game.elapsed = 7.1
	game.update_level(0.016)
	check(game.enemies.size() == 5 and game.enemies.back().kind == "sentry" and game.enemies.back().position.y > 360, "The next sentry enters low")
	game.elapsed = 19.0
	game.update_level(0.016)
	check(game.enemies.size() == 10 and not game.surge_active(), "Split formation enters before the surge")
	var center := Vector2(715, 359)
	for offset in [-125, 0, 125]:
		game.fire(center + Vector2(0, offset), Vector2(800, 0), true)
	game.update_bullets(1.0 / 60)
	check(game.bullets.size() == 3, "Shots pass through the upper, center, and lower lanes")
	game.player = center
	game.invincible = 0.0
	var hp: int = game.hull_hp
	game.update_level(0.016)
	check(game.hull_hp == hp, "The ship can cross the old asteroid path without terrain damage")
	game.player = Vector2(200, 360)
	game.elapsed = 26.0
	for i in range(5 * 60):
		game.elapsed += 1.0 / 60
		game.update_level(1.0 / 60)
	var leaders: Array = game.enemies.filter(func(e): return e.elite)
	check(game.surge_active() and leaders.size() == 1 and leaders[0].kind == "sentry", "The short swarm has one Sentry leader")
	if not leaders.is_empty():
		leaders[0].position.x = 950
		game.hurt_enemy(leaders[0], 9999.0)
	game.update_level(0.016)
	var early: float = game.approach_end()
	check(game.surge_done and early < 35.0, "Destroying the leader brings the boss forward")
	game.elapsed = early + 0.01
	game.update_level(0.016)
	check(game.boss_spawned and is_instance_valid(game.boss), "The trial reaches the campaign boss")
	var boss_kind: String = game.boss.species if is_instance_valid(game.boss) else ""
	game.start_game()
	check(game.hive_pass.beat == 0, "Retry resets the formations")
	game.invincible = 999
	for i in range(42 * 60):
		game.elapsed += 1.0 / 60
		game.update_level(1.0 / 60)
		game.update_enemies(1.0 / 60)
	check(game.surge_done and game.boss_spawned, "Surviving the timed swarm reaches the boss too")
	game.hive_trial_enabled = false
	game.start_game()
	game.elapsed = game.BOSS_TIME
	game.update_level(0.016)
	check(is_instance_valid(game.boss) and game.boss.species == boss_kind, "Both openings use the same boss")
	print("Hive trial failures: ", failures)
	quit(1 if failures else 0)

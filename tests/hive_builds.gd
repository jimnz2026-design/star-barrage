extends SceneTree

var failures := 0

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func equip(game, pair: String, seed_value: int) -> void:
	game.start_game(false)
	game.rng.seed = seed_value
	for id in game.build.FUSIONS[pair].parts: game.on_skill_picked(id)
	game.sparks.clear()

# The same eight seconds of live gunfire against either a fixed formation or an exposed core.
func fire_range(game, pair: String, seed_value: int, boss_target: bool) -> int:
	equip(game, pair, seed_value)
	if boss_target:
		game.boss = game.spawn("boss", Vector2(920, 360))
		game.boss.super_count = 1
		game.boss.max_hp = 5000
		game.boss.hp = 5000
		game.player.y = game.boss.eye_position().y
	else:
		for col in 6:
			for row in 7:
				var unit = game.spawn("scout", Vector2(490 + col * 48, 360 + (row - 3) * 27))
				unit.hp = 4
	var next_shot := 0.0
	for frame in 540:
		if frame < 480 and frame / 60.0 >= next_shot:
			game.fire_all(1.0)
			next_shot += game.fire_interval()
		game.update_bullets(1.0 / 60.0)
		game.apply_deferred_hits()
	if boss_target: return 5000 - game.boss.hp
	return 42 - game.enemies.filter(func(e): return e.kind == "scout").size()

func hits_to_defeat(game, pair: String) -> int:
	equip(game, pair, 1)
	var hits := 0
	while game.state == "playing" and hits < 50:
		game.invincible = 0
		game.build.tick(1.5)
		game.damage_player(game.HIT_NORMAL)
		hits += 1
	return hits

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.start_game(false)
	for seed_value in 32:
		game.rng.seed = seed_value
		game.build.reset()
		var offers: Array = game.build.offer(game.rng)
		for i in 3:
			var pair: String = game.build.HIVE_PAIRS[i]
			check(offers[i] in game.build.FUSIONS[pair].parts, "First draft includes each role")
			game.build.reset()
			game.build.take(offers[i])
			var second: Array = game.build.offer(game.rng)
			check(game.build.completes(second[0]) == pair and second.count(second[0]) == 1 and second[1] != second[2], "Second draft can complete the pair or branch out")
	var packs := []
	var cores := []
	var survival := []
	for pair in game.build.HIVE_PAIRS:
		var kills := 0
		var damage := 0
		for trial in 6:
			kills += fire_range(game, pair, 100 + trial, false)
			damage += fire_range(game, pair, 100 + trial, true)
		packs.append(kills / 6.0)
		cores.append(damage / 6.0)
		survival.append(hits_to_defeat(game, pair))
		print("%s: pack kills %.1f, core damage %.1f, hits survived until defeat %d" % [pair, packs.back(), cores.back(), survival.back()])
	check(packs[0] > packs[1] and packs[0] > packs[2], "Forked Arc leads on clustered monsters")
	check(cores[1] > cores[0] and cores[0] > cores[2], "Core Breaker leads against one core and Bulwark trades damage")
	check(survival[2] > survival[0] and survival[2] > survival[1], "Bulwark can hold position for longer")
	equip(game, "core_breaker", 1)
	game.on_skill_picked("plating")
	game.on_skill_picked("deflector")
	game.state = "transition"
	game.enter_results()
	game.resume_saved_sector()
	check(game.build.fusion("core_breaker") and not game.build.fusion("bulwark") and game.build.has("deflector"), "Resuming keeps one specialty and ordinary off-role skills")
	game.start_daily()
	check(not game.build.hive_builds, "The daily challenge retains its existing rules")
	game.set_world(2)
	game.start_game(false)
	check(not game.build.hive_builds, "Other worlds retain their existing draft")
	game.free()
	print("Hive builds failures: %d" % failures)
	quit(1 if failures else 0)

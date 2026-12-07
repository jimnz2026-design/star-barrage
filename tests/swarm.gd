extends SceneTree
## THE SWARM (sf83): sectors 2 and 4 end in a barrage fought like a boss.
##   - a bar like a boss's: a kill takes a point off (a medium monster three);
##   - it keeps the sky full until the bar is empty, fiercer at two thirds and one third;
##   - the sister world's monsters (the other world on the same planet) join from a third in;
##   - some of each swarm spit one aimed shot; when the bar runs out the rest burst;
##   - after BARRAGE_CAP seconds it stops coming and clears once the sky is empty.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

const StarMapData = preload("res://scripts/star_map_data.gd")

func new_game(world: int, stage: int):
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(world)
	game.start_game()
	game.stage = stage - 1
	game.next_stage()
	game.invincible = 999
	return game

func monsters(game) -> Array:
	return game.enemies.filter(func(e): return is_instance_valid(e) and e.kind != "power" and e.kind != "boss")

func run_checks() -> void:
	# The worlds of each planet on the star map join each other's swarms (sf86: from the regions, so
	# a world added to a region joins its neighbours' swarms with no code change).
	var game = new_game(1, 2)
	var pairs := 0
	for planet in StarMapData.PLANETS:
		var ws: Array = planet.regions.map(func(r): return int(r.world)).filter(func(w): return w > 0)
		if ws.size() == 2:
			pairs += 1
			game.world = ws[0]
			var a: int = game.sister_world()
			game.world = ws[1]
			var b: int = game.sister_world()
			check(a == ws[1] and b == ws[0] and game.barrage_guests(ws[0]) == [ws[1]], "%s: worlds %d and %d join each other's swarms" % [planet.name, ws[0], ws[1]])
	check(pairs == 0, "No planet has only two worlds (sf118–sf130: each has three)")
	# (sf130) Pyrrha has three: The Molten Crag, The Ember Sky and The Glass Sea.
	check(game.barrage_guests(7) == [10, 18] and game.barrage_guests(18) == [7, 10], "Pyrrha: worlds 7, 10 and 18 join each other's swarms")
	# (sf129) Boreas has three: The Frozen Waste, The White Steppe and The Rime Forest.
	check(game.barrage_guests(8) == [12, 17] and game.barrage_guests(17) == [8, 12], "Boreas: worlds 8, 12 and 17 join each other's swarms")
	# (sf126) Ferrum has three: The Foundry, The Iron Front and The Glassworks.
	check(game.barrage_guests(4) == [11, 16] and game.barrage_guests(16) == [4, 11], "Ferrum: worlds 4, 11 and 16 join each other's swarms")
	# (sf118) Thalassa has three: The Drowned Moon, The Abyssal Trench and The Wreck Shoals.
	game.world = 2
	check(game.barrage_guests(2) == [9, 14] and game.barrage_guests(14) == [2, 9], "Thalassa: worlds 2, 9 and 14 join each other's swarms")
	# (sf120) Prismara has three: The Hollow Moon, The Mirror Reach and The Singing Fen.
	check(game.barrage_guests(3) == [6, 15] and game.barrage_guests(15) == [3, 6], "Prismara: worlds 3, 6 and 15 join each other's swarms")
	# (sf105) Khepri has three: The Hive, The Silk Deep and The Thorn Garden join each other's swarms.
	game.world = 1
	check(game.barrage_guests(1) == [5, 13] and game.barrage_guests(13) == [1, 5], "Khepri: worlds 1, 5 and 13 join each other's swarms")
	# A third world on a planet: its guests are both others, and the home world keeps half the waves.
	game.world = 1
	game.barrage_pool.assign([5, 9])
	game.barrage = 0.0
	game.barrage_goal = 300
	game.barrage_points = 150
	var froms: Array = []
	for k in range(8): froms.append(game.barrage_world(k))
	check(froms == [1, 5, 1, 9, 1, 5, 1, 9], "With more worlds on a planet, they take turns (%s), the home world every other wave" % [froms])
	game.barrage = -1.0
	# Every world in the monster table can be spawned, and its medium roles are medium monsters.
	var table_ok := true
	for w in game.WORLD_MONSTERS:
		for role in game.MONSTER_ROLES:
			var kind: String = game.monster_of(w, role)
			var e = game.spawn(kind, Vector2(1100, 300))
			table_ok = table_ok and is_instance_valid(e) and e.hp > 0
			# (The Drowned Moon's urchin, its "sentry", is small: it bursts into spines instead.)
			if role != "scout" and kind != "urchin": table_ok = table_ok and kind in game.MEDIUM_KINDS
			if role == "scout": table_ok = table_ok and not kind in game.MEDIUM_KINDS
			game.remove_enemy(e)
	check(table_ok, "Every world's monsters in the table spawn, small and medium as their roles say")
	game.queue_free()
	await process_frame

	# Every world's monsters work in every other world (spawned, moved, drawn, killed).
	for w in range(1, 19):
		game = new_game(w, 4)
		var sister: int = game.sister_world()
		var ok := true
		for role in ["scout", "jelly", "sentry"]:
			var e = game.spawn(game.monster_of(sister, role), Vector2(1100, 300))
			ok = ok and is_instance_valid(e) and e.hp > 0
		for i in range(90):
			game.update_enemies(1.0 / 60)
		await process_frame
		for e in monsters(game):
			game.hurt_enemy(e, 999)
		check(ok and monsters(game).is_empty(), "W%d: world %d's monsters fly, draw and die here" % [w, sister])
		game.queue_free()
		await process_frame

	for setup in [[1, 2], [4, 4], [12, 4]]:
		var w: int = setup[0]
		var st: int = setup[1]
		game = new_game(w, st)
		check(not game.boss_sector(), "W%d S%d ends in the swarm" % [w, st])
		game.elapsed = game.BOSS_TIME + 0.01
		game.update_level(1.0 / 60)
		check(game.barrage >= 0.0 and game.barrage_goal == game.BARRAGE_QUOTA[st - 1] and game.barrage_left() == 1.0 and game.barrage_phase() == 0, "W%d S%d: the swarm's bar starts full (%d points)" % [w, st, game.barrage_goal])
		check(game.centre_title() == "THE SWARM", "The top bar's centre reads THE SWARM")
		# It keeps the sky full: a weak ship that kills nothing still faces a steady crowd.
		var home := {}
		for role in ["scout", "jelly", "sentry"]: home[game.monster_of(w, role)] = true
		var sister := {}
		for g in game.barrage_guests():
			for role in ["scout", "jelly", "sentry"]: sister[game.monster_of(g, role)] = true
		var peak := 0
		var foreign := false
		var spitters := 0
		for i in range(60 * 12):
			game.invincible = 999
			game.update_level(1.0 / 60)
			game.update_enemies(1.0 / 60)
			peak = maxi(peak, monsters(game).size())
			for e in monsters(game):
				if not home.has(e.kind): foreign = true
				if e.spit >= 0.0: spitters += 1
		var crowd: int = game.barrage_crowd()
		check(peak >= crowd - 2 and peak <= crowd + 10 and game.barrage_left() == 1.0, "W%d S%d: it keeps about %d on screen (up to %d) while the bar is full" % [w, st, crowd, peak])
		check(not foreign, "W%d S%d: only this world's monsters in the first third" % [w, st])
		check(spitters > 0, "W%d S%d: some of the swarm spit aimed shots" % [w, st])
		# A kill takes a point (a medium monster three).
		var small = game.spawn(game.monster_of(w, "scout"), Vector2(900, 300))
		game.hurt_enemy(small, 999)
		check(game.barrage_points == 1, "A small monster's kill takes 1 point off the bar")
		var medium = game.spawn(game.monster_of(w, "jelly"), Vector2(900, 300))
		game.hurt_enemy(medium, 999)
		check(game.barrage_points == (4 if game.monster_of(w, "jelly") in game.MEDIUM_KINDS else 2), "…a medium one's 3")
		# Two thirds left: fiercer, and the sister world's monsters join in.
		game.barrage_points = int(ceil(game.barrage_goal / 3.0)) + 1
		check(game.barrage_phase() == 1 and game.barrage_crowd() > crowd, "W%d S%d: at two thirds it grows fiercer (%d on screen)" % [w, st, game.barrage_crowd()])
		var seen_sister := false
		var strangers := {}
		for i in range(60 * 10):
			game.invincible = 999
			game.update_level(1.0 / 60)
			game.update_enemies(1.0 / 60)
			for e in monsters(game):
				if sister.has(e.kind) and not home.has(e.kind): seen_sister = true
				if not (home.has(e.kind) or sister.has(e.kind)): strangers[e.kind] = true
		check(strangers.is_empty(), "W%d S%d: only this planet's monsters %s" % [w, st, strangers.keys()])
		check(seen_sister, "W%d S%d: world %d's monsters join from a third of the way in" % [w, st, game.sister_world()])
		game.barrage_points = int(ceil(game.barrage_goal * 2.0 / 3.0)) + 1
		check(game.barrage_phase() == 2 and game.barrage_crowd() > game.BARRAGE_CROWD[1] + (game.BARRAGE_MORE if st >= 4 else 0), "…and fiercer again at one third")
		# The bar runs out: the rest of the swarm bursts and the sector is clear, with a pick.
		var boss_picks: int = game.build.pending_boss
		var left_on_screen := monsters(game).filter(func(e): return e.on_screen()).size()
		game.barrage_points = game.barrage_goal
		game.update_level(1.0 / 60)
		check(game.state == "transition" and game.barrage < 0.0 and monsters(game).is_empty() and game.build.pending_boss == boss_picks + 1, "W%d S%d: the empty bar bursts the other %d and clears the sector with a skill pick" % [w, st, left_on_screen])
		game.queue_free()
		await process_frame

	# The cap: after BARRAGE_CAP seconds it stops coming and clears once the sky is empty.
	game = new_game(2, 2)
	game.elapsed = game.BOSS_TIME + 0.01
	game.update_level(1.0 / 60)
	game.barrage = game.BARRAGE_CAP + 0.01
	for e in monsters(game): game.remove_enemy(e)
	game.update_level(1.0 / 60)
	check(game.state == "transition", "After %d s the swarm stops; once the sky is clear the sector is too" % int(game.BARRAGE_CAP))
	game.queue_free()
	await process_frame

	# A swarm member spits once, aimed at the ship.
	game = new_game(1, 2)
	game.elapsed = game.BOSS_TIME + 0.01
	game.update_level(1.0 / 60)
	for e in monsters(game): game.remove_enemy(e)
	game.player = Vector2(200, 360)
	var s = game.spawn("scout", Vector2(1000, 360))
	s.spit = 0.1
	var hostile := func() -> int: return game.bullets.filter(func(b): return not b.friendly).size()
	var before: int = hostile.call()
	for i in range(30): game.update_enemies(1.0 / 60)
	var after: int = hostile.call()
	var shot = game.bullets.filter(func(b): return not b.friendly).back() if after > before else null
	check(after == before + 1 and shot != null and shot.v.x < 0.0 and absf(shot.v.y) < 30.0, "A spitting scout fires one aimed shot")
	for i in range(120): game.update_enemies(1.0 / 60)
	check(hostile.call() <= after, "…only one")
	game.queue_free()
	await process_frame
	quit(failures)

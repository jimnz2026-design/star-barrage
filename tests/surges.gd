extends SceneTree
## (sf93) Surges: a fixed-rate stream of fragile fodder with tougher elites, in every campaign
## sector's approach. Plus the Lantern Trench's darkness drawn at a quarter size.
const T = preload("res://scripts/tuning.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func fresh(game, w: int, st: int) -> void:
	game.set_world(w)
	game.start_game()
	game.stage = st
	game.backdrop.stage = st
	game.invincible = 999.0
	game.bullets.clear()
	for e in game.enemies.duplicate(): game.remove_enemy(e)
	game.player = Vector2(200, 360)
## Steps the level and the monsters only (no shooting), the ship kept safe.
func run(game, seconds: float) -> void:
	for i in range(int(seconds * 60.0)):
		game.invincible = 999.0
		game.hull_hp = game.max_hull_hp()
		game.elapsed += 1.0 / 60
		game.update_level(1.0 / 60)
		game.update_enemies(1.0 / 60)
		game.apply_deferred_hits()
func fodder(game) -> Array:
	return game.enemies.filter(func(e): return is_instance_valid(e) and e.fragile)
func elites(game) -> Array:
	return game.enemies.filter(func(e): return is_instance_valid(e) and e.elite)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.skills_enabled = false
	await process_frame
	# --- it starts in the approach and pauses the ordinary waves ---
	fresh(game, 1, 1)
	game.elapsed = T.SURGE_START - 0.5
	run(game, 0.4)
	check(not game.surge_active() and fodder(game).is_empty(), "No surge before %d s" % int(T.SURGE_START))
	run(game, 0.3)
	check(game.surge_active() and game.centre_title() == "SURGE", "The surge starts at %d s and the top bar shows it" % int(T.SURGE_START))
	run(game, 3.0)
	var stream: Array = fodder(game)
	check(stream.size() >= 10, "Fodder pours in (%d after 3 s)" % stream.size())
	var all_ok := true
	for f in stream:
		if f.hp != 1 or f.kind != game.monster("scout") or f.scale.x > 0.8: all_ok = false
	check(all_ok, "Fodder is the world's small monster, smaller, with 1 HP")
	check(game.enemies.filter(func(e): return not e.fragile and not e.elite and e.kind != "power").is_empty(), "Ordinary waves pause during the surge")
	# --- fixed rate: it keeps coming whatever is killed ---
	fresh(game, 1, 3)
	game.elapsed = T.SURGE_START
	var kills := 0
	var early := 0
	for i in range(int(8.0 * 60.0)):
		game.elapsed += 1.0 / 60
		game.update_level(1.0 / 60)
		for f in fodder(game):
			# (sf97: only once it is in; one still coming in cannot be hurt.)
			if not f.on_screen():
				var hp0: int = f.hp
				game.hurt_enemy(f, 5.0)
				if f.hp != hp0: early += 1
				f.position.x = 1000.0
			game.hurt_enemy(f, 0.2)
			kills += 1
		game.apply_deferred_hits()
	var rate: float = float(game.surge_spawned) / 8.0
	check(absf(rate - T.SURGE_RATE[2]) < 1.2, "A steady stream: %.1f a second in sector 3 (target %.1f), killing them all at once" % [rate, T.SURGE_RATE[2]])
	check(early == 0, "Fodder still coming in cannot be hurt (sf97)")
	check(game.surge_downed == kills and kills > 0, "Any hit downs fodder, even 0.2 of a shot (%d downed)" % kills)
	check(game.salvage >= kills * T.SHARDS_FODDER, "Fodder pays %d shards each" % T.SHARDS_FODDER)
	# --- elites: they come, hold their ground, and downing them all breaks the surge ---
	fresh(game, 1, 3)
	game.elapsed = T.SURGE_START
	run(game, T.SURGE_TIME * 0.7)
	var els: Array = elites(game)
	check(els.size() == game.surge_elites() and game.surge_elites() == T.SURGE_ELITES[2], "Sector 3 brings %d elites by 70%% of the surge" % els.size())
	var held := true
	for e in els:
		if e.position.x < T.SURGE_HOLD_X - 1.0: held = false
		if e.kind != game.monster("jelly") or e.max_hp < 20: held = false
	check(held, "Elites are the world's medium monster, tougher, holding at x %d" % int(T.SURGE_HOLD_X))
	var on_screen: Array = fodder(game).filter(func(e): return e.on_screen())
	check(on_screen.size() >= 5, "Fodder crowds the screen meanwhile (%d)" % on_screen.size())
	# (sf97: a slow elite still coming in cannot be hurt yet: wait until all are in.)
	var waited := 0.0
	while els.any(func(e): return not e.on_screen()) and waited < 8.0:
		run(game, 0.25)
		waited += 0.25
	check(els.all(func(e): return e.on_screen()), "…all in play %.1f s later" % waited)
	var powers_before: int = game.enemies.filter(func(e): return e.kind == "power").size()
	for e in els: game.hurt_enemy(e, 9999)
	check(game.surge_done and not game.surge_active(), "Downing every elite breaks the surge")
	check(game.enemies.filter(func(e): return e.kind == "power" and e.power_type != "health").size() == 0, "(sf109) Elites drop no power-ups (shards only; at most the odd repair)")
	check(game.fusion_rings.any(func(r): return r.kind == "clear"), "…with a sweep across the screen")
	run(game, 1.5)
	check(fodder(game).filter(func(e): return e.on_screen()).is_empty(), "The fodder on screen bursts in the sweep")
	var spawned: int = game.surge_spawned
	run(game, 2.0)
	check(game.surge_spawned == spawned, "No more fodder comes once it is broken")
	# --- time up: the stream stops, the elites stop holding ---
	fresh(game, 1, 1)
	game.elapsed = T.SURGE_START
	run(game, T.SURGE_TIME + 0.5)
	check(game.surge_done, "After %d s the surge is over" % int(T.SURGE_TIME))
	var left: Array = elites(game)
	run(game, 6.0)
	var drifted := true
	for e in left:
		if is_instance_valid(e) and e.position.x >= T.SURGE_HOLD_X - 1.0: drifted = false
	check(drifted, "Elites left over drift on (none hold during a boss)")
	# --- fodder touching the ship: a light hit, and it is gone ---
	fresh(game, 1, 1)
	game.elapsed = T.SURGE_START
	run(game, 1.0)
	var f0 = fodder(game)[0]
	f0.position = game.player
	game.invincible = 0.0
	var hp: int = game.hull_hp
	game.update_enemies(1.0 / 60)
	check(game.hull_hp == hp - game.HIT_LIGHT and (not is_instance_valid(f0) or f0.is_queued_for_deletion()), "Fodder hitting the ship is a light hit and is gone")
	# --- (sf97) a monster still coming in cannot be hurt: shots fly past, fire does not catch ---
	fresh(game, 1, 2)
	game.wave_timer = 999.0
	game.surge_done = true
	var comer: Node2D = game.spawn(game.monster("jelly"), Vector2(1300, 360))
	comer.cooldown = 99.0
	var hp_c: int = comer.hp
	check(not comer.on_screen(), "A monster at x 1300 is still coming in")
	game.hurt_enemy(comer, 5.0)
	game.fire(Vector2(1180, 360), Vector2(900, 0), true)
	for i in range(20):
		game.update_bullets(1.0 / 60)
		game.apply_deferred_hits()
	game.wildfire_queue.append(Vector2(1240, 360))
	game.build.reset()
	game.build.take("burn")
	game.build.take("ricochet")
	game.wildfire_bursts()
	check(comer.hp == hp_c and comer.burn <= 0.0, "…shots fly past it, nothing hurts it and fire does not catch it")
	comer.position.x = 1150.0
	game.fire(Vector2(1000, 360), Vector2(900, 0), true)
	for i in range(20):
		game.update_bullets(1.0 / 60)
		game.apply_deferred_hits()
	check(comer.hp < hp_c, "Once it is all the way in it can be hurt")
	game.build.reset()
	# --- no surge in the tower ---
	game.start_tower()
	game.elapsed = T.SURGE_START + 1.0
	game.update_level(1.0 / 60)
	check(not game.surge_active(), "The Boss Tower has no surges")
	# --- the results tally counts them ---
	check(game.has_method("draw_surge_bar") and game.has_method("surge_elite_down"), "The top bar and the results know the surge")
	# --- the Lantern Trench's darkness: a quarter-size viewport, only drawn while shown ---
	fresh(game, 2, 4)
	game._physics_process(1.0 / 60)
	check(game.darkness.visible and game.dark_view.visible and game.dark_vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "World 2 sector 4: the darkness shows")
	check(game.dark_vp.size == Vector2i(1280 / game.DARK_DOWN, 584 / game.DARK_DOWN) and game.darkness.material.get_shader_parameter("px") == float(game.DARK_DOWN), "…drawn at 1/%d size and scaled back up" % game.DARK_DOWN)
	fresh(game, 2, 3)
	game._physics_process(1.0 / 60)
	check(not game.dark_view.visible and game.dark_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Elsewhere it is off and not drawn")
	print("Surges: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Surge checks passed.")
	quit(1 if failures > 0 else 0)

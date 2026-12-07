extends SceneTree
## Autopilot: it flies a real sector of every world (no invincibility) and beats the boss;
## ALL WORLDS mode flies World 1 to 10 in a row.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(3)
	check(not game.autopilot_on, "Autopilot starts off")
	var toggle := InputEventKey.new()
	toggle.physical_keycode = KEY_T
	toggle.pressed = true
	game._input(toggle)
	check(game.autopilot_on, "T turns the autopilot on")
	# It flies sector 1 of every world, boss included, without invincibility.
	for w in [1, 2, 3, 4, 5, 6, 7]:
		game.set_world(w)
		game.start_game()
		var start_hull: int = game.hull_hp
		var t := 0.0
		var moved := 0.0
		var last: Vector2 = game.player
		while t < 110.0 and game.stage == 1 and game.state == "playing":
			game._physics_process(1.0/60)
			game.mobile_controls._process(1.0/60)
			moved += game.player.distance_to(last)
			last = game.player
			t += 1.0/60
		if w == 1:
			check(moved > 500.0, "It steers the ship around on its own")
			check(not game.paused, "It never auto-pauses while flying itself")
		check(game.state in ["transition", "won"] or game.stage > 1, "World %d: it clears sector 1, boss %s included (%.0fs)" % [w, game.boss_name(), t])
		# (sf69: repair capsules are rarer and early picks weaker, so the bar is a quarter of the hull left.)
		check(game.hull_hp >= start_hull - 75, "World %d: it dodges well, at least a quarter of its hull left (%d → %d)" % [w, start_hull, game.hull_hp])
	# A lost run relaunches by itself.
	game.state = "lost"
	for i in range(200): game._physics_process(1.0/60)
	check(game.state == "playing", "After a loss it flies again on its own")
	# THIS WORLD mode stays on the won screen; ALL WORLDS flies on to the next world.
	game.set_world(1)
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.state == "won" and game.world == 1, "THIS WORLD mode stops after the win")
	game._input(toggle)
	check(game.autopilot_on and game.autopilot_tour and game.autopilot_mode() == "ALL WORLDS" and game.world == 1, "T again picks ALL WORLDS, starting from World 1")
	game.mobile_controls._process(1.0/60)
	check(game.mobile_controls.autopilot_button.text == "AUTOPILOT: ALL WORLDS", "The touch button shows the ALL WORLDS mode")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.state == "playing" and game.world == 2 and game.stage == 1, "ALL WORLDS: after winning World 1 it launches World 2")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 3 and game.state == "playing", "ALL WORLDS: then World 3")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 4 and game.state == "playing", "ALL WORLDS: then World 4")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 5 and game.state == "playing", "ALL WORLDS: then World 5")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 6 and game.state == "playing", "ALL WORLDS: then World 6")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 7 and game.state == "playing", "ALL WORLDS: then World 7")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 8 and game.state == "playing", "ALL WORLDS: then World 8")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 9 and game.state == "playing", "ALL WORLDS: then World 9")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 10 and game.state == "playing", "ALL WORLDS: then World 10")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 11 and game.state == "playing", "ALL WORLDS: then World 11")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 12 and game.state == "playing", "ALL WORLDS: then World 12")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 13 and game.state == "playing", "ALL WORLDS: then World 13")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 14 and game.state == "playing", "ALL WORLDS: then World 14")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 15 and game.state == "playing", "ALL WORLDS: then World 15")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 16 and game.state == "playing", "ALL WORLDS: then World 16")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 17 and game.state == "playing", "ALL WORLDS: then World 17")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 18 and game.state == "playing", "ALL WORLDS: then World 18")
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 18 and game.state == "won", "ALL WORLDS: it stops once all eighteen worlds are clear")
	# BOSS FIGHTS: waves and barrage sectors are skipped; it goes straight to each boss.
	game._input(toggle)
	check(game.autopilot_on and game.autopilot_bosses and game.autopilot_mode() == "BOSS FIGHTS" and game.world == 1, "A third T picks BOSS FIGHTS, starting from World 1")
	game.start_game()
	for i in range(3): game._physics_process(1.0/60)
	check(game.stage == 1 and game.elapsed >= game.BOSS_TIME - 0.1 and game.enemies.filter(func(e): return e.kind != "boss" and e.kind != "power").is_empty(), "BOSS FIGHTS: it skips the waves and goes straight to the boss")
	game.state = "transition"
	game.transition = 0.0
	for i in range(3): game._physics_process(1.0/60)
	for i in range(240): game._physics_process(1.0/60)
	check(game.stage == 3 and (is_instance_valid(game.boss) or game.drafting or game.build.pending > 0 or game.elapsed >= game.BOSS_TIME - 0.1), "BOSS FIGHTS: it skips the sector 2 barrage for the sector 3 boss")
	game.set_world(18)
	game.state = "won"
	for i in range(300): game._physics_process(1.0/60)
	check(game.world == 1 and game.state == "playing", "BOSS FIGHTS: after World 18 it loops back to World 1")
	game._input(toggle)
	check(not game.autopilot_on and not game.autopilot_tour and not game.autopilot_bosses, "A fourth T switches it off")
	game.set_autopilot(true)
	game.mobile_controls.autopilot_button.pressed.emit()
	check(game.autopilot_tour, "Tapping the touch button cycles the mode too")
	game.set_autopilot(false)
	check(not game.autopilot_on, "It can be switched off")
	game.queue_free()
	quit(failures)

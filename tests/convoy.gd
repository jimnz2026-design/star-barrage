extends SceneTree

var failures := 0
var game

func check(ok: bool, message: String) -> void:
	if ok: print("PASS ", message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

func button(menu, caption: String) -> Button:
	for b in menu.controls:
		if b.text == caption: return b
	return null

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	var checkpoint: Dictionary = game.profile.checkpoint.duplicate(true)
	game.end_flight()
	game.state = "title"
	game.profile.items.ice = 1
	var menu = game.dashboard_node
	menu.navigate("challenges")
	button(menu, "CONVOY RUN").pressed.emit()
	check(menu.page == "convoy run", "Challenge opens mission briefing")
	button(menu, "GUIDE PIP HOME").pressed.emit()
	check(game.convoy != null and game.ices == 1 and game.profile.items.ice == 1, "Flight lends its own ice bomb")
	var start: Vector2 = game.convoy.position
	game.paused = true
	game.simulate(1.0)
	check(game.elapsed == 0 and game.convoy.position == start and not game.can_pause_save(), "Pause holds the convoy")
	game.paused = false
	game.ice_bomb()
	game.simulate(0.1)
	check(game.ices == 0 and game.elapsed == 0 and game.convoy.position == start, "Ice holds the convoy clock")
	game.relaunch()
	# A body block costs real ship HP and protects Pip.
	game.player = Vector2(500, 330)
	game.invincible = 0.0
	var hp: int = game.hull_hp
	game.spawn("drone", game.player)
	game.update_enemies(0.016)
	check(game.convoy.intercepted == 1 and game.convoy.hearts == 5 and game.hull_hp < hp, "Interception trades ship hull to protect Pip")
	game.relaunch()
	check_touch_rescue()
	game.relaunch()
	check_turrets()
	game.relaunch()
	await fly(false)
	check(game.state == "lost" and game.convoy.hearts == 0, "Ignoring Pip loses the escort")
	game.relaunch()
	await fly(true)
	check(game.state == "won" and game.convoy.hearts > 0 and game.convoy.wave == 4, "Defender survives all five ambushes")
	check(game.run_credits >= 20 + 4 * game.convoy.hearts, "Rescue pays for the remaining hearts")
	var paid: int = game.profile.credits
	game.finish_convoy()
	check(game.profile.credits == paid, "Delivery pays only once")
	var front_hearts: int = game.convoy.hearts
	game.relaunch()
	await fly(true, true)
	check(game.state == "won" and game.convoy.hearts > front_hearts and game.convoy.rescues > 0, "Responding to rear approaches with the dash saves more hearts")
	check(game.profile.checkpoint == checkpoint and game.profile.items.ice == 1, "Campaign checkpoint and packed supplies survive")
	game.relaunch()
	game.hurt_hull(10000)
	check(game.state == "lost" and game.convoy.hearts == 5, "Losing the escort ship also ends the mission")
	game.relaunch()
	game.paused = true
	game.quit_region()
	check(game.state == "title" and game.convoy == null and menu.page == "challenges" and game.world == game.profile.world, "Quitting returns to Challenges and restores the selected world")
	game.resume_saved_sector()
	check(game.state == "playing" and game.checkpoint_active and game.convoy == null, "Campaign resumes normally afterwards")
	check(not game.can_dash(), "The borrowed dash stays in Convoy Run")
	print("Convoy checks finished: %d failures" % failures)
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

func touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	game.mobile_controls._input(event)

func check_touch_rescue() -> void:
	var m = game.mobile_controls
	m.sync()
	check(m.has_dash() and m.hits_dash(m.dash_at()), "Stock ship gets the rescue dash button")
	game.player = game.convoy.position + Vector2(130, 124)
	var drone = game.spawn("drone", game.convoy.position + Vector2(130, 0))
	var distant = game.spawn("drone", Vector2(850, 360))
	var hp: int = game.hull_hp
	game.invincible = 0
	touch(1, m.center + Vector2(0, -55), true)
	touch(2, m.dash_at(), true)
	check(game.dash_time > 0 and game.dash_dir.y < -0.95 and m.finger == 1, "Second thumb dashes in the held direction")
	for i in 10: game.simulate(1.0 / 60.0)
	check(not game.enemies.has(drone) and game.convoy.rescues == 1 and game.convoy.thanks > 0, "Dash through the marked drone makes Pip respond")
	check(game.hull_hp == hp and game.convoy.hearts == 5 and game.convoy.intercepted == 0, "A rescue protects both ships without a body-block charge")
	game.convoy.rescue_sweep(game, distant.position - Vector2(90, 0), distant.position + Vector2(90, 0))
	check(game.enemies.has(distant), "Distant boarders are outside the rescue field")
	var left: float = game.dash_time
	touch(2, m.dash_at(), false)
	touch(2, m.dash_at(), true)
	check(game.dash_time == left, "Repeated tap respects the cooldown")
	touch(2, m.dash_at(), false)
	touch(1, m.center, false)

func check_turrets() -> void:
	game.player = Vector2(160, 140)
	game.convoy.position = Vector2(260, 470)
	var enemy = game.spawn("bristleback", Vector2(920, 220))
	var rig = enemy.gunner
	var initial: float = rig.bearings[0]
	game.update_enemies(0.12)
	check(absf(angle_difference(initial, rig.bearings[0])) > 0.05, "Top turret visibly slews off its resting angle")
	var before: float = rig.bearings[0]
	game.update_enemies(0.0)
	check(rig.bearings[0] == before, "Frozen turret holds its bearing")
	for pod in 2:
		for tick in 240:
			game.update_enemies(1.0 / 60.0)
			if rig.fired > pod: break
		var shell: Dictionary = game.bullets.back()
		var origin: Vector2 = enemy.position + rig.muzzle(pod)
		check(shell.get("convoy_shell", false) and origin.distance_to(shell.p) < 0.1 and shell.v.normalized().dot(origin.direction_to(game.convoy.position)) > 0.999,
			"Barrel %d fires from its visible muzzle toward Pip" % (pod + 1))
		game.bullets.clear()
	game.add_bullet({"p": game.convoy.position + Vector2(75, 0), "v": Vector2(-370, 0), "friendly": false, "damage": 1, "convoy_shell": true})
	game.update_bullets(0.1)
	check(game.convoy.hearts == 4 and game.bullets.is_empty(), "A shell costs Pip exactly one heart")
	game.player = game.convoy.position + Vector2(130, 0)
	game.invincible = 0.0
	var hp: int = game.hull_hp
	game.add_bullet({"p": game.player + Vector2(28, 0), "v": Vector2(-370, 0), "friendly": false, "damage": 1, "convoy_shell": true})
	game.update_bullets(0.1)
	check(game.convoy.hearts == 4 and game.hull_hp < hp and game.bullets.is_empty(), "Ship can take a turret shell for Pip")

func fly(defend: bool, watch_rear: bool = false) -> void:
	var hull_min: int = game.hull_hp
	var dt := 1.0 / 60.0
	var pair := {}
	for frame in 5200:
		if game.state != "playing": break
		if game.drafting:
			var id = game.draft.choices[0]
			game.draft.close()
			game.on_skill_picked(id)
		var goal := Vector2(65, 122)
		var rear = null
		if defend:
			var threat = null
			var gunner = null
			var nearest := INF
			for e in game.enemies:
				if e.kind == "bristleback" and e.gunner.fired < 2: gunner = e
				if e.kind != "drone": continue
				if watch_rear and e.position.x < game.convoy.position.x:
					if e.position.distance_to(game.convoy.position) < 240.0: rear = e
					continue
				var distance: float = e.position.distance_to(game.convoy.position)
				if distance < nearest:
					nearest = distance
					threat = e
			goal = game.convoy.position + Vector2(112, -32)
			if gunner != null and nearest > 480.0: goal.y = gunner.position.y
			elif threat != null: goal.y = threat.position.y
			for b in game.bullets:
				if b.get("convoy_shell", false) and b.p.x > goal.x and b.p.x < goal.x + 220.0:
					goal.y = b.p.y + b.v.y * (goal.x - b.p.x) / b.v.x
					break
				if not b.friendly and game.player.distance_to(b.p) < 110:
					goal.y += 85 if game.player.y > b.p.y else -85
					break
			if rear != null:
				goal = game.convoy.position + game.convoy.position.direction_to(rear.position) * 95.0
		game.mobile_controls.direction = ((goal - game.player) / 30.0).limit_length()
		if rear != null and game.convoy.in_rescue_range(rear.position) and game.player.distance_to(rear.position) < 145.0:
			game.mobile_controls.direction = game.player.direction_to(rear.position)
			game.dash()
		game.simulate(dt)
		for e in game.enemies:
			if e.has_meta(&"pincer") and not pair.has(e.base_y):
				pair[e.base_y] = game.elapsed
		hull_min = mini(hull_min, game.hull_hp)
		if frame % 120 == 0: await process_frame
	game.mobile_controls.direction = Vector2.ZERO
	if defend:
		check(pair.size() == 2 and pair.has(208.0) and pair.has(536.0), "Final ambush spawns both marked lanes")
		check(pair.size() == 2 and absf(pair[536.0] - pair[208.0] - game.Convoy.PINCER_GAP) < 0.03, "Low drone follows the high drone on the world clock")
	print("Flight defend=", defend, " rear=", watch_rear, " outcome=", game.state, " seconds=", snappedf(game.elapsed, 0.1), " hearts=", game.convoy.hearts, " hull=", hull_min, " rescues=", game.convoy.rescues)

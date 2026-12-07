extends SceneTree
const Rig = preload("res://scripts/tentacle_attack.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: " + message)
	else:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var origin := Vector2(1120, 370)
	var player := Vector2(220, 360)
	var rig = Rig.new()
	var old_tip: Vector2 = rig.curves[0][-1]
	rig.step(0.5, origin, player, false, false)
	check(rig.curves[0][-1] != old_tip, "Tentacles move independently while idle")
	check(rig.timer == 3 and rig.phase == "idle", "Entry animation cannot start an offscreen attack")
	rig.timer = 0
	rig.step(0, origin, player, false, true)
	var locked: Vector2 = rig.target
	check(rig.phase == "windup" and rig.timer >= 1 and not rig.dangerous(), "Wind-up gives a harmless one-second warning")
	rig.step(0.5, origin, Vector2(400, 590), false, true)
	check(rig.target == locked, "Target stays locked when player moves")
	var hit := false
	var missed := true
	for i in range(90):
		rig.step(1.0 / 60, origin, player, false, true)
		hit = hit or rig.hits(player, origin)
		missed = missed and not rig.hits(player + Vector2(0, 160), origin)
	check(hit, "Lunge reaches and collides with player corridor")
	check(missed, "Moving away from the marked lane avoids damage")
	for i in range(100):
		rig.step(1.0 / 60, origin, player, false, true)
	check(rig.phase == "recover" and not rig.hits(player, origin), "Retraction ends in harmless recovery")
	check(rig.mesh.get_surface_count() == 1, "Animation reuses one mesh surface")
	var prior_arm: int = rig.arm
	rig.phase = "idle"
	rig.timer = 0
	rig.attack_count = 2  # (the next attack is a thrust, not the lash)
	rig.step(0, origin, player, true, true)
	check(rig.arm != prior_arm and rig.timer >= 1.1, "Phase two rotates arms without shortening the warning")
	rig.phase = "recover"
	rig.timer = 0
	rig.step(0, origin, player, true, true)
	check(rig.timer < 2.8, "Enraged boss has shorter spacing between attacks")
	var frenzy = Rig.new()
	frenzy.timer = 0
	frenzy.step(0, origin, player, true, true, 0.3)
	check(frenzy.secondary_arm == -1, "Exactly 30 percent HP still attacks with one tentacle")
	frenzy.step(0.1, origin, player, true, true, 0.29)
	check(frenzy.secondary_arm == -1, "Crossing threshold never adds an unannounced mid-attack tentacle")
	frenzy.phase = "idle"
	frenzy.timer = 0
	frenzy.attack_count = 2
	frenzy.step(0, origin, player, true, true, 0.29)
	check(frenzy.secondary_arm >= 0 and frenzy.secondary_arm != frenzy.arm and frenzy.timer >= 1.1, "Below 30 percent HP telegraphs two distinct tentacles")
	var second_lock: Vector2 = frenzy.secondary_target
	frenzy.step(0.2, origin, player + Vector2(40, -80), true, true, 0.29)
	check(frenzy.secondary_target == second_lock, "Second attack target stays locked during warning")
	frenzy.phase = "hold"
	frenzy.extension = 1
	frenzy.rebuild()
	frenzy.previous.clear()
	check(frenzy.hits(frenzy.target, origin) and frenzy.hits(frenzy.secondary_target, origin), "Both fully extended tentacles deal contact damage")
	check(not frenzy.hits(player + Vector2(0, -160), origin), "Dual strike leaves a reachable safe lane")
	# Exercise every arm at the corners of the player's allowed corridor.
	for arm_index in range(Rig.ORDER.size()):
		for y in [112, 608]:
			var edge = Rig.new()
			edge.sequence = arm_index
			edge.timer = 0
			var victim := Vector2(48, y)
			edge.step(0, origin, victim, false, true)
			var reached := false
			for i in range(115):
				edge.step(1.0 / 60, origin, victim, false, true)
				reached = reached or edge.hits(victim, origin)
			check(reached, "Arm %d reaches edge lane %d" % [arm_index, y])
	# --- The lash: every other attack, a tentacle whips across a marked wedge.
	var lash = Rig.new()
	lash.timer = 0
	lash.step(0, origin, player, false, true)
	check(lash.phase == "windup", "The first attack is a thrust")
	lash.phase = "idle"
	lash.timer = 0
	lash.step(0, origin, player, false, true)
	check(lash.phase == "lash_tell" and lash.timer >= 1.0 and not lash.dangerous() and lash.active_arms.size() == 1, "The second is a lash, with a harmless tell over a second long")
	check(lash.lash_danger(player) > 0.0 and lash.lash_danger(player + Vector2(0, -240)) == 0.0, "Lash: its wedge is marked through the ship, not past the end of the sweep")
	var told_safe := true
	var lashed := false
	var past_safe := true
	var moved := player + Vector2(0, 90)
	for i in range(160):
		# The ship moves during the tell: the lash stays locked where it was marked.
		lash.step(1.0 / 60, origin, moved, false, true)
		if lash.phase == "lash_tell" and lash.hits(player, origin): told_safe = false
		if lash.phase in ["lash", "lash_hold"] and lash.hits(player, origin): lashed = true
		if lash.hits(player + Vector2(0, -240), origin): past_safe = false
	check(told_safe, "Lash: nothing hits the ship while it rears up")
	check(lashed, "Lash: it sweeps through the marked wedge")
	check(past_safe, "Lash: past the end of the sweep is safe")
	var jaws = Rig.new()
	jaws.configure(3)
	jaws.attack_count = 1
	jaws.timer = 0
	jaws.step(0, origin, player, false, true)
	var gap: Vector2 = (jaws.targets[0] + jaws.targets[1]) * 0.5
	check(jaws.phase == "lash_tell" and jaws.active_arms.size() == 2 and absf(gap.y - player.y) > 100.0, "Sector 3: two tentacles lash like jaws, closing on a gap beside the ship")
	check(jaws.lash_danger(gap) == 0.0 and jaws.lash_danger(player) > 0.0, "Jaws: the gap is left unmarked")
	var bitten := false
	var gap_safe := true
	for i in range(160):
		jaws.step(1.0 / 60, origin, player, false, true)
		if jaws.hits(player, origin): bitten = true
		if jaws.hits(gap, origin): gap_safe = false
	check(bitten and gap_safe, "Jaws: they close through the ship but never touch the gap")
	check(jaws.phase == "recover", "The lash ends in recovery")
	var edge_lash = Rig.new()
	edge_lash.attack_count = 1
	edge_lash.timer = 0
	var corner := Vector2(48, 600)
	edge_lash.step(0, origin, corner, false, true)
	var corner_hit := false
	for i in range(160):
		edge_lash.step(1.0 / 60, origin, corner, false, true)
		corner_hit = corner_hit or edge_lash.hits(corner, origin)
	check(corner_hit, "The lash reaches the far left corner")
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	game.invincible = 0
	game.boss = game.spawn("boss", origin)
	game.boss_spawned = true
	game.boss.tentacles.timer = 0
	for i in range(110):
		game.update_enemies(1.0 / 60)
	check(game.hull_hp == 80, "Real tentacle contact costs a normal hit (20), with invulnerability")
	game.boss.tentacles.phase = "idle"
	game.boss.tentacles.timer = 0
	game.boss.tentacles.attack_count = 2
	game.boss.hp = int(game.boss.max_hp * 0.25)
	# (sf89: past its first super attack, with the next not yet due; below 50% before its first it
	# would be held for that super attack instead.)
	game.boss.super_count = 1
	game.boss.super_wait = 999.0
	game.boss.tentacles.special_cooldown = 8 # Isolate the ordinary low-health strike from the random special.
	game.update_enemies(0)
	check(game.boss.tentacles.secondary_arm >= 0, "Game forwards actual boss health to dual-strike logic")
	check(game.bullets.is_empty(), "Boss does not fire during tentacle wind-up and lunge")
	game.paused = true
	var stopped: float = game.boss.tentacles.clock
	game._physics_process(0.5)
	check(game.boss.tentacles.clock == stopped, "Pause freezes tentacle attacks")
	game.paused = false
	# Its eye stays open while the tentacles attack (it shuts only for its frenzy).
	for i in range(30): game.update_enemies(1.0 / 60)
	game.boss.hp = game.boss.max_hp
	var open_hp: int = game.boss.hp
	game.fire(game.boss.eye_position() - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0 / 60)
	game.update_bullets(1.0 / 60)
	check(not game.boss.eye_shut() and game.boss.lid < 0.1 and game.boss.hp < open_hp and game.boss.weak_open(), "The Warden keeps its eye open during a tentacle attack: it can be hurt")
	var was: String = game.boss.tentacles.phase
	game.boss.tentacles.phase = "lash_tell"
	check(not game.boss.eye_shut(), "…and during a lash")
	game.boss.tentacles.special_active = true
	check(game.boss.eye_shut(), "…it shuts its eye only for its frenzy (its super attack)")
	game.boss.tentacles.special_active = false
	game.boss.tentacles.phase = was
	game.bullets.clear()
	game.boss.super_count = 1  # (its super attack has run)
	game.boss.hp = 1
	game.boss.lid = 0.0
	game.fire(game.boss.position, Vector2.ZERO, true)
	game.update_bullets(0)
	check(game.state == "transition" and game.enemies.is_empty(), "Boss death removes active tentacle hitboxes")
	game.start_game()
	game.boss = game.spawn("boss", origin)
	check(game.boss.tentacles.phase == "idle" and game.boss.tentacles.sequence == 0, "Restart gives a fresh attack cycle")
	game.queue_free()
	await process_frame
	print("Tentacle checks finished: %d failures" % failures)
	quit(1 if failures else 0)


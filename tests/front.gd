extends SceneTree
## World 11 (The Iron Front): its creatures and the Colossus (the stride-in entrance, the knees
## that bring it down and bare its core, its armour, the cannon's locked line and blast, the
## missile marks, the stomp's shock wave, the gatling, the leap and its landing zone, the Omega
## form).
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func shoot_at(game, boss, at: Vector2, lead: float = 30.0) -> int:
	var hp: int = boss.hp
	game.bullets = game.bullets.filter(func(x): return not x.friendly)
	game.fire(at - Vector2(lead, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return hp - boss.hp
func fresh_boss(game, sector: int):
	game.start_game()
	game.stage = sector
	game.player = Vector2(300, 400)
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.boss_spawned = true
	for i in range(60 * 12):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if b.colossus.phase == "idle": break
	game.bullets.clear()
	return b
## Makes `attack` its next attack and runs frames until `each` returns true.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.colossus
	rig.begin("idle")
	rig.timer = 0.0
	for i in range(12):
		rig.attack_index = i
		var pick: String = rig.next_attack()
		rig.attack_index = i
		if pick == attack: break
	for f in range(frames):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if each.call(f): break

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(10)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 11 and game.backdrop.world == 11, "World select reaches World 11, The Iron Front")
	game._input(right)
	check(game.world == 12, "…then World 12")
	game.set_world(11)
	game.start_game()
	check(game.monster("scout") == "hornet" and game.monster("jelly") == "flak" and game.monster("sentry") == "strider", "Iron Front roles: Scrap hornet, Flak pod, Strider")
	check(game.stage_name(1) == "RUST FLATS" and game.stage_name(5) == "COLOSSUS YARD", "Iron Front sectors are named")
	# --- Creatures.
	var hornet = game.spawn("hornet", Vector2(900, 300))
	for i in range(60): game.update_enemies(1.0/60)
	check(hornet.position.x < 800, "Scrap hornets zig-zag in")
	game.bullets.clear()
	game.player = Vector2(300, 400)
	var flak = game.spawn("flak", Vector2(1000, 300))
	flak.cooldown = 0.0
	game.update_enemies(1.0/60)
	var shells: Array = game.bullets.filter(func(b): return b.get("flak", false))
	check(shells.size() == 1, "A Flak pod lobs a flak shell")
	game.player = Vector2(300, 120)  # (the ship moves off; the shell flies on to where it was)
	var bursted := false
	for i in range(240):
		game.update_bullets(1.0/60)
		if game.bullets.filter(func(b): return b.get("shrapnel", false)).size() == 8: bursted = true
	check(bursted, "…which bursts into eight shards of shrapnel")
	game.bullets.clear()
	var strider = game.spawn("strider", Vector2(1000, 300))
	check(strider.position.y > 560.0, "Striders walk along the ground")
	strider.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var rounds: Array = game.bullets.filter(func(b): return b.get("tracer", false))
	check(rounds.size() == 3, "A Strider crouches, then fires a three-round burst")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("flak", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("strider", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("hornet", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Flak pods and Striders drop power-ups; hornets add shards to the salvage tally")
	# --- The Colossus: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.colossus
	check(boss.species == "colossus" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[10]) and game.boss_name() == "COLOSSUS", "The boss is the Colossus (100 base HP × the sector multiplier)")
	check(boss.view3d != null and boss.view3d.get_parent() == boss, "It is rendered in 3D")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.pos.x > 600.0, "Entrance: it strides in from the right")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var steps := 0
	for i in range(60 * 12):
		if rig.phase == "enter": game.player = boss.position + rig.hull_point(rig.HULL_C)
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if rig.events.has("step"): steps += 1
		if rig.phase == "idle": break
	check(harmless, "Entrance: walking into it does no damage")
	check(steps >= 3 and rig.phase == "idle", "Entrance: it walks in step by step (%d steps)" % steps)
	game.player = Vector2(300, 400)
	game.invincible = 999
	# --- Armour, knees and the core.
	for i in range(30): game.update_enemies(1.0/60)
	# (sf89) Its knees are its weak points while it stands; its chest stays shut.
	check(boss.weak_open() and rig.knees_open() and not rig.core_open() and rig.hatch < 0.1, "Standing, its knees are its weak points and its chest stays shut")
	var chest: Vector2 = boss.position + rig.core_point()
	check(shoot_at(game, boss, chest, 6.0) == 0, "A shot at its shut chest does nothing")
	var body_at: Vector2 = boss.position + rig.hull_point(rig.HULL_C + Vector3(40, 0, 0))
	check(rig.shoot(body_at - boss.position - Vector2(60, 0), body_at - boss.position, 1.0) == 3, "Its armour stops shots")
	var knee_at: Vector2 = boss.position + rig.knee_point(0)
	var hp0: int = boss.hp
	var before: float = rig.knee_hp[0]
	shoot_at(game, boss, knee_at, 6.0)
	check(rig.knee_hp[0] < before and hp0 - boss.hp >= 1, "A shot at a knee does full damage (%d) and cracks it" % (hp0 - boss.hp))
	for i in range(200):
		if rig.phase == "down": break
		shoot_at(game, boss, boss.position + rig.knee_point(0), 6.0)
	check(rig.phase == "down", "Enough shots break the knee: it drops onto it")
	for i in range(40): game.update_enemies(1.0/60)
	check(rig.hatch > 0.6 and boss.weak_open() and rig.core_open() and not rig.knees_open(), "Down on one knee, its chest hatch opens (its knees shut)")
	var dmg := shoot_at(game, boss, boss.eye_position(), 6.0)
	check(dmg >= 1, "Its bare core takes damage (%d)" % dmg)
	rig.super_on = true
	check(not rig.knees_open() and not rig.core_open() and not boss.weak_open(), "During its super attack (or while it waits for its first) both are shut")
	rig.super_on = false
	for i in range(60 * 5): game.update_enemies(1.0/60)
	check(rig.phase in ["idle", "recover", "rise"] or rig.phase.ends_with("_tell") or rig.phase in ["missiles", "cannon_fire"], "It stands again after a while (%s)" % rig.phase)
	for i in range(60): game.update_enemies(1.0/60)
	check(absf(rig.knee_hp[0] - rig.knee_max) < 0.01 and absf(rig.knee_hp[1] - rig.knee_max) < 0.01 and rig.knees_open() and not rig.core_open(), "…with both knees repaired, its chest shut again and its knees open")
	# --- Cannon: the line locks on the ship, then a blast down it.
	game.player = Vector2(300, 300)
	var cn := {"sight": 0, "locked": Vector2.ZERO, "blast": false, "hits_ship": false}
	run_attack(game, boss, "cannon", 600, func(f):
		if rig.sight_on:
			cn.sight += 1
			cn.locked = rig.sight_dir
		if rig.beam_t > 0.0:
			cn.blast = true
			if rig.hurts(Vector2(300, 300) - boss.position, 0.0): cn.hits_ship = true
		return rig.phase == "recover")
	check(cn.sight > 30, "Cannon: a sight line shows first")
	check(cn.blast and cn.hits_ship, "Cannon: the blast runs down the locked line, through the ship's spot")
	# --- Missiles: marks, then blasts on them.
	game.player = Vector2(300, 400)
	var ms := {"marks": 0, "blast_at_mark": false, "outside_safe": true}
	run_attack(game, boss, "missiles", 900, func(f):
		ms.marks = maxi(ms.marks, rig.marks.size())
		for m in rig.marks:
			if float(m.t) <= 0.0 and float(m.t) > -0.2:
				if rig.hurts(m.p, 0.0): ms.blast_at_mark = true
				if rig.hurts(m.p + Vector2(float(m.r) + 30.0, 0), 0.0) and rig.marks.size() == 1: ms.outside_safe = false
		return rig.phase == "recover")
	check(ms.marks >= 4, "Missiles: at least four marks (%d)" % ms.marks)
	check(ms.blast_at_mark and ms.outside_safe, "Missiles: they burst on their marks")
	# --- Stomp (sector 2): a band marked, then a shock wave rolls along the ground.
	var b2 = fresh_boss(game, 2)
	var r2 = b2.colossus
	var st := {"band": false, "wave": false, "low_hurts": false, "high_safe": true}
	run_attack(game, b2, "stomp", 900, func(f):
		if r2.stomp_band: st.band = true
		for w in r2.waves:
			st.wave = true
			var at := Vector2(float(w.x), r2.FLOOR - 20.0)
			if r2.hurts(at, 0.0): st.low_hurts = true
			if r2.hurts(Vector2(float(w.x), r2.FLOOR - 200.0), 0.0): st.high_safe = false
		return r2.phase == "recover" and r2.waves.is_empty())
	check(st.band, "Stomp: the ground ahead is marked first")
	check(st.wave and st.low_hurts and st.high_safe, "Stomp: a shock wave rolls along the ground; above it is safe")
	# --- Gatling (sector 3): bursts of tracers.
	var b3 = fresh_boss(game, 3)
	var gt := {"rounds": 0}
	run_attack(game, b3, "gatling", 900, func(f):
		gt.rounds = maxi(gt.rounds, game.bullets.filter(func(x): return x.get("tracer", false)).size())
		return b3.colossus.phase == "recover")
	check(gt.rounds >= 10, "Gatling: bursts of tracer rounds (%d in the air)" % gt.rounds)
	# --- Sector 5: the Omega form and the leap.
	var b5 = fresh_boss(game, 5)
	var r5 = b5.colossus
	check(game.boss_name() == "OMEGA COLOSSUS" and r5.form == 1, "Sector 5: it becomes the OMEGA COLOSSUS")
	game.player = Vector2(400, 300)
	var lp := {"air": false, "zone": 0.0, "landed_x": 0.0, "waves": 0}
	run_attack(game, b5, "leap", 900, func(f):
		if r5.airborne(): lp.air = true
		if r5.phase == "leap_track": lp.zone = r5.zone_x
		if r5.events.has("land"):
			lp.landed_x = r5.pos.x
			lp.waves = r5.waves.size()
		return r5.phase == "recover")
	check(lp.air, "Leap: it leaps off the top of the screen")
	check(absf(lp.zone - (400.0 - 640.0)) < 30.0 and absf(lp.landed_x - lp.zone) < 1.0, "Leap: the landing zone follows the ship, and it lands in it")
	check(lp.waves == 2, "Leap: it lands with shock waves both ways")
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[10]), "Sector 5: 220 base HP × the sector multiplier")
	check(absf(r5.knee_max - b5.max_hp * r5.KNEE_SHARE) < 0.5, "Its knees are tough in proportion to its HP (%.0f)" % r5.knee_max)
	# A later super attack does not heal it: damage during one does nothing.
	b5.super_count = 1
	b5.super_active = true
	b5.hp = 10
	game.hurt_enemy(b5, 3)
	check(b5.hp == 10, "During a later super attack it takes no damage, and is not healed to 50%")
	b5.super_active = false
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 99999)
	check(game.state == "won" and game.profile.cleared.has(11), "Beating the OMEGA COLOSSUS in sector 5 clears World 11")
	game.queue_free()
	# (sf89 fix) A knee shot as it leaps cannot drop it onto its knee in mid-air: it lands.
	var gl = load("res://scenes/main.tscn").instantiate()
	gl.profile_path = ""
	root.add_child(gl)
	gl.set_physics_process(false)
	gl.set_world(11)
	gl.start_game()
	gl.stage = 5
	gl.boss_spawned = true
	gl.elapsed = 48
	var bl = gl.spawn("boss", Vector2(1420, 360))
	gl.boss = bl
	bl.super_wait = 999.0
	for i in range(60 * 8):
		gl.invincible = 999
		gl.update_enemies(1.0 / 60)
	var rl = bl.colossus
	rl.start("leap")
	var tried := false
	var broke := false
	for i in range(60 * 3):
		gl.invincible = 999
		gl.update_enemies(1.0 / 60)
		if not tried and rl.phase == "leap_up" and rl.lift > 0.0:
			rl.knee_hp[0] = 0.5
			var kc: Vector2 = rl.knee_point(0)
			broke = rl.knee_strike(kc - Vector2(5, 0), kc + Vector2(5, 0), 1.0) == 2
			tried = true
	for i in range(60 * 6):
		gl.invincible = 999
		gl.update_enemies(1.0 / 60)
	check(tried and not broke and rl.lift == 0.0 and rl.phase != "down", "A knee shot as it leaps off does not break it in mid-air; it lands (phase %s, lift %.0f)" % [rl.phase, rl.lift])
	rl.lift = 120.0
	rl.begin("recover")
	for i in range(30): gl.update_enemies(1.0 / 60)
	check(rl.lift == 0.0, "Out of a leap it always settles back onto the ground")
	gl.queue_free()
	await process_frame
	quit(failures)

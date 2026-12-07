extends SceneTree
## World 2 (The Drowned Moon): world select, sea creatures and the Bloatmaw's powers.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func step(game, seconds: float) -> void:
	for i in range(int(seconds * 60)):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		game.update_bullets(1.0 / 60)
func run_checks() -> void:
	var path := "user://world-two-test-%d.cfg" % Time.get_ticks_usec()
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = path
	root.add_child(game)
	game.set_physics_process(false)
	check(game.world == 1, "World 1 (The Hive) is the default")
	game._input(_right_event())
	check(game.world == 2 and game.backdrop.world == 2, "Left/right on the title screen switches to World 2")
	var reload = load("res://scripts/progression.gd").new()
	reload.path = path
	reload.load_profile()
	check(reload.world == 2, "Chosen world is remembered in the pilot save")
	game.start_game()
	check(game.stage_name(1) == "FROST SHELF" and game.boss_name() == "BLOATMAW", "World 2 uses its own sector names and boss")
	check(game.monster("scout") == "nibbler" and game.monster("jelly") == "angler" and game.monster("sentry") == "urchin", "Sea creatures replace the World 1 roles")
	game.elapsed = 20
	game.wave = 0
	game.surge_done = true  # (sf93: the ordinary waves, without the surge)
	for w in range(6):
		game.wave_timer = 0
		game.update_level(0.016)
	var kinds := {}
	for e in game.enemies: kinds[e.kind] = true
	check(kinds.has("nibbler") and kinds.has("angler") and kinds.has("urchin") and not kinds.has("scout"), "World 2 waves spawn nibblers, anglers and urchins")
	# Urchins burst into spines when the ship gets close.
	game.start_game()
	game.player = Vector2(600, 360)
	var urchin = game.spawn("urchin", Vector2(680, 360))
	game.update_enemies(0.016)
	var spines: Array = game.bullets.filter(func(b): return b.get("spine", false))
	check(not game.enemies.has(urchin) and spines.size() == 8, "Urchin mine bursts into 8 spines when approached")
	# Angler lure bites.
	game.start_game()
	game.invincible = 0
	var angler = game.spawn("angler", Vector2(900, 300))
	game.player = angler.lure_position()
	var lives_before: int = game.hull_hp
	game.update_enemies(0.0)
	check(game.hull_hp == lives_before - 20, "Touching the angler's glowing lure bites")
	# Angler: resting lips parted, gapes wide as a warning, lunges maw-first, snaps shut.
	game.start_game()
	game.player = Vector2(500, 300)
	var hunter = game.spawn("angler", Vector2(900, 300))
	hunter.cooldown = 0
	var resting_gape: float = hunter.gape
	var warned := false
	var lunged := false
	var gape_at_lunge := 0.0
	var x_before: float = hunter.position.x
	for i in range(90):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if hunter.windup > 0 and hunter.gape > 0.7: warned = true
		if hunter.lunge > 0:
			lunged = true
			gape_at_lunge = maxf(gape_at_lunge, hunter.gape)
	check(resting_gape < 0.3 and warned, "Angler gapes its jaws wide before it attacks")
	check(lunged and gape_at_lunge > 1.0 and hunter.position.x < x_before - 100, "Angler lunges with its mouth fully open")
	for i in range(30): game.update_enemies(1.0 / 60)
	check(hunter.gape < 0.3, "Angler snaps its jaws shut after the lunge")
	# Its open mouth bites during a lunge.
	game.start_game()
	game.invincible = 0
	var biter = game.spawn("angler", Vector2(900, 300))
	biter.lunge = 0.5
	biter.gape = 1.1
	biter.velocity = Vector2(-400, 0)
	game.player = biter.mouth_position() + Vector2(-6, 0)
	var hull: int = game.hull_hp
	game.update_enemies(1.0 / 60)
	check(game.hull_hp == hull - 20, "A lunging angler's open jaws bite the ship")
	# Below 30% HP it attacks straight away, even when the ship is far off.
	game.start_game()
	game.player = Vector2(200, 650)
	var raging = game.spawn("angler", Vector2(1000, 250))
	raging.cooldown = 5.0
	game.hurt_enemy(raging, 6)
	check(raging.enraged and raging.windup > 0, "Angler at 30% HP attacks immediately")
	var attacks := 0
	var start_distance: float = raging.position.distance_to(game.player)
	var closest := start_distance
	for i in range(150):
		game.invincible = 999
		var was: bool = raging.lunge > 0
		game.update_enemies(1.0 / 60)
		if raging.lunge > 0 and not was: attacks += 1
		closest = minf(closest, raging.position.distance_to(game.player))
	check(attacks >= 2 and closest < start_distance - 300, "An enraged angler charges the ship again and again")
	# Medium monsters drop power-ups, small monsters add to the salvage tally; lasers stack.
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	var medium = game.spawn("angler", Vector2(700, 300))
	game.hurt_enemy(medium, 99)
	var dropped: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(dropped.size() == 1 and game.shards.is_empty() and game.salvage == int(game.T.SHARDS_MEDIUM), "Medium monsters drop a power-up (when they drop one) and %d shards" % int(game.T.SHARDS_MEDIUM))
	var small = game.spawn("nibbler", Vector2(700, 400))
	game.hurt_enemy(small, 99)
	dropped = game.enemies.filter(func(x): return x.kind == "power")
	check(dropped.size() == 1 and game.shards.is_empty() and game.salvage == int(game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL), "Small monsters add shards to the salvage tally, not power-ups")
	game.start_game()
	for i in range(40):
		game.elapsed = i
		game.update_level(0.25)
	check(game.enemies.filter(func(x): return x.kind == "power").is_empty(), "Power-ups no longer float in on a timer")
	game.laser = 0
	game.apply_power("laser")
	game.apply_power("laser")
	game.apply_power("laser")
	check(game.laser == 3, "Laser charges stack")
	game.activate_laser()
	check(game.laser == 2, "Firing the laser spends one stacked charge")
	# The Bloatmaw.
	for stage in [1, 3, 5]:
		game.start_game()
		game.stage = stage
		game.player = Vector2(300, 360)
		var boss = game.spawn("boss", Vector2(1420, 360))
		game.boss = boss
		check(boss.species == "bloat" and boss.tentacles == null, "Sector %d boss is the Bloatmaw" % stage)
		step(game, 3.0)
		check(is_equal_approx(boss.position.x, boss.resting_x()), "Bloatmaw swims into position")
	# --- The Bloatmaw (armoured puffer head; its weak point is its great glowing horn) ---------
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 360)
	var bloat = game.spawn("boss", Vector2(1420, 360))
	game.boss = bloat
	var rig = bloat.bloat
	# Its entrance is harmless: the ship right in its path is not hurt while it swims in.
	var hull_in: int = game.hull_hp
	var entered := false
	for i in range(240):
		game.invincible = 0
		game.player = bloat.position + rig.body_center()
		var before_in: int = game.hull_hp
		var entering: bool = rig.phase == "enter"
		game.update_enemies(1.0 / 60)
		if entering and not rig.active() and game.hull_hp < before_in: hull_in = -1
		if rig.active():
			entered = true
			break
	check(hull_in > 0 and entered, "The Bloatmaw's entrance is harmless")
	game.player = Vector2(260, 360)
	bloat.super_wait = 99.0
	# Shots at its horn hurt it; shots at its armour (and its eye) do nothing.
	rig.timer = -10.0
	for i in range(20): game.update_enemies(1.0 / 60)
	var hp: int = bloat.hp
	var eye: Vector2 = bloat.eye_position()
	game.bullets.clear()
	game.fire(eye - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0 / 30)
	check(bloat.hp < hp, "Shots at the Bloatmaw's great horn hurt it")
	var tip: Vector2 = bloat.position + rig.horn_point(rig.HORN_LINE[5])
	check(bloat.weak_hit(tip - Vector2(30, 0), tip + Vector2(30, 0)), "…anywhere along it, out to its tip")
	var its_eye: Vector2 = bloat.position + rig.eye_offset()
	check(not bloat.weak_hit(its_eye - Vector2(0, 30), its_eye + Vector2(0, 30)), "Its eye is no longer a weak point")
	check(rig.core_light() > 0.5, "Its core glows through the horn's cracks")
	var hp_armour: int = bloat.hp
	var plate: Vector2 = bloat.position + rig.warp(Vector2(300, 330))
	check(not bloat.weak_hit(plate - Vector2(30, 0), plate + Vector2(30, 0)), "Its stone plates are not a weak point")
	check(bloat.eye_radius() > 25.0, "The horn is a big target (%.0f px thick)" % bloat.eye_radius())
	# It blinks every few seconds (a blink does not shield the horn).
	var blinks := 0
	var was_shut := false
	var blocked_by_blink := false
	for i in range(60 * 10):
		rig.timer = minf(rig.timer, -1.0)
		game.update_enemies(1.0 / 60)
		var shut: bool = rig.lid() > 0.95
		if shut and not was_shut: blinks += 1
		if shut and rig.squint < 0.1 and bloat.weak_hit(bloat.eye_position() - Vector2(30, 0), bloat.eye_position() + Vector2(30, 0)) == false: blocked_by_blink = true
		was_shut = shut
	check(blinks >= 2 and not blocked_by_blink, "It blinks every few seconds (%d blinks in 10 s); a blink doesn't shield its horn" % blinks)
	# The charge: its jaws creak open and its row is marked, it squints (the eye cannot be hurt)
	# and charges right across the screen, then comes back round from the right.
	rig.attack_index = rig.order().find("charge")
	rig.timer = 0.0
	var told := false
	var squinted := false
	var aimed := false
	var tilted := false
	var left_edge := INF
	var came_back := false
	for i in range(60 * 8):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if rig.phase == "charge_tell" and rig.timer > 0.5: told = told or rig.rage > 0.9
		if rig.phase == "charge_tell" and rig.timer > 0.8:
			var horn_dir: float = (rig.HORN_TIP - rig.HORN_PIVOT).angle() + rig.horn_turn
			aimed = aimed or absf(wrapf(horn_dir - rig.look.angle(), -PI, PI)) < 0.2
			# The whole fish tilts: its eye has swung round with the horn.
			var eye_turn: float = (rig.warp(rig.EYE) - rig.warp(rig.CENTER)).angle() - (rig.EYE - rig.CENTER).angle()
			tilted = tilted or (absf(rig.tilt) > 0.3 and absf(wrapf(eye_turn - rig.tilt, -PI, PI)) < 0.05)
		if rig.phase == "charge" and rig.timer > 0.2:
			squinted = squinted or not bloat.weak_hit(bloat.eye_position() - Vector2(30, 0), bloat.eye_position() + Vector2(30, 0))
		left_edge = minf(left_edge, bloat.position.x + rig.shift.x + (rig.SIZE.x - rig.CENTER.x) * rig.k)
		if rig.phase == "idle" and left_edge < 0.0:
			came_back = is_equal_approx(rig.shift.x, 0.0)
			break
	check(told, "Its eye turns red as it winds up the charge")
	check(aimed, "Its horn points at the ship as it winds up the charge")
	check(tilted, "…because its whole body tilts, not just the horn")
	check(not squinted, "Its horn stays open even as it charges (open all fight)")
	check(left_edge < 0.0 and came_back, "It charges right off the left of the screen and comes back round")
	check(rig.CHARGE_TELL >= 0.9, "The charge is telegraphed for %.1f s" % rig.CHARGE_TELL)
	# Out of the marked band is safe; inside it the charge hits.
	for inside in [false, true]:
		game.start_game()
		game.stage = 3
		var ch = game.spawn("boss", Vector2(1420, 360))
		game.boss = ch
		ch.super_wait = 99.0
		for i in range(300):
			game.update_enemies(1.0 / 60)
			if ch.bloat.active(): break
		ch.bloat.attack_index = ch.bloat.order().find("charge")
		ch.bloat.timer = 0.0
		var hull_c: int = game.hull_hp
		var hit_c := false
		for i in range(60 * 6):
			game.invincible = 0
			if ch.bloat.phase == "charge":
				var bnd: Vector2 = ch.bloat.band()
				var y: float = ch.position.y + (bnd.x + bnd.y) * 0.5 if inside else (ch.position.y + bnd.x - 60.0 if ch.position.y + bnd.x - 60.0 > 130.0 else ch.position.y + bnd.y + 60.0)
				game.player = Vector2(300, y)
			else:
				game.player = Vector2(300, 125)
			game.bullets.clear()
			game.update_enemies(1.0 / 60)
			if game.hull_hp < hull_c: hit_c = true
			if ch.bloat.phase in ["return", "back_tell"]: break
		check(hit_c == inside, "The charge hits a ship inside its band (%s) and misses one outside it" % str(inside))
		game.remove_enemy(ch)
	# (sf93) From sector 3 it turns round off the left and charges back from behind along the
	# ship's new row: marked first, mirrored, its horn and hide where they are drawn.
	for inside2 in [false, true]:
		game.start_game()
		game.stage = 3
		var cb = game.spawn("boss", Vector2(1420, 360))
		game.boss = cb
		cb.super_wait = 99.0
		for i in range(300):
			game.update_enemies(1.0 / 60)
			if cb.bloat.active(): break
		cb.bloat.attack_index = cb.bloat.order().find("charge")
		cb.bloat.timer = 0.0
		var seen_back := false
		var tell_t := 0.0
		var mirrored := false
		var rightward := false
		var horn_ok := false
		var hit_b := false
		var last_x := -INF
		var back_y := 300.0
		for i in range(60 * 8):
			game.invincible = 0
			game.hull_hp = game.max_hull_hp()
			game.bullets.clear()
			var ph: String = cb.bloat.phase
			if ph == "back_tell":
				seen_back = true
				tell_t += 1.0 / 60
				# It follows a ship at y 300 until its row locks.
				game.player = Vector2(500, back_y)
			elif ph == "back":
				mirrored = mirrored or (cb.scale.x < 0.0 and cb.bloat.facing < 0.0)
				var bx: float = cb.position.x - cb.bloat.shift.x
				rightward = rightward or (last_x > -INF and bx > last_x + 5.0)
				last_x = bx
				# A shot at the horn where it is shown hurts it.
				var horn_at: Vector2 = cb.eye_position()
				horn_ok = horn_ok or cb.weak_hit(horn_at - Vector2(0, 30), horn_at + Vector2(0, 30))
				var bnd: Vector2 = cb.bloat.band()
				game.player = Vector2(640, cb.position.y + (bnd.x + bnd.y) * 0.5) if inside2 else Vector2(640, (cb.position.y + bnd.x - 70.0) if cb.position.y + bnd.x - 70.0 > 130.0 else cb.position.y + bnd.y + 70.0)
			else:
				game.player = Vector2(300, 125) if not seen_back else game.player
			var hb: int = game.hull_hp
			game.update_enemies(1.0 / 60)
			if ph == "back" and game.hull_hp < hb: hit_b = true
			if seen_back and cb.bloat.phase == "return": break
		check(seen_back and absf(tell_t - cb.bloat.BACK_TELL) < 0.1, "Sector 3: it turns round and its row is marked %.2f s before it charges back" % tell_t)
		check(mirrored and rightward, "…then charges from the left, facing right (mirrored)")
		check(horn_ok, "…its horn can be shot where it is shown")
		check(hit_b == inside2, "…it hits a ship in its band (%s) and misses one outside it" % str(inside2))
		check(cb.bloat.facing > 0.0 and cb.scale.x > 0.0, "…and it comes back round from the right facing left again")
		game.remove_enemy(cb)
	# Sectors 1–2 keep the single charge.
	game.start_game()
	game.stage = 1
	var c1 = game.spawn("boss", Vector2(1420, 360))
	game.boss = c1
	c1.super_wait = 99.0
	for i in range(300):
		game.update_enemies(1.0 / 60)
		if c1.bloat.active(): break
	c1.bloat.attack_index = c1.bloat.order().find("charge")
	c1.bloat.timer = 0.0
	var back1 := false
	for i in range(60 * 5):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if c1.bloat.phase == "back_tell": back1 = true
		if c1.bloat.phase == "return": break
	check(not back1, "Sector 1: a single charge (no charge back)")
	game.remove_enemy(c1)
	# The volley: crown spikes light up, marks appear round the ship, spikes drop onto them.
	for pair in [[1, 3], [5, 5]]:
		game.start_game()
		game.stage = pair[0]
		game.player = Vector2(300, 360)
		var vb = game.spawn("boss", Vector2(1420, 360))
		game.boss = vb
		vb.super_wait = 99.0
		for i in range(300):
			game.update_enemies(1.0 / 60)
			if vb.bloat.active(): break
		vb.bloat.attack_index = vb.bloat.order().find("volley")
		vb.bloat.timer = 0.0
		game.update_enemies(1.0 / 60)
		var marked: int = vb.bloat.marks.size()
		var near_ship: bool = vb.bloat.marks.any(func(m): return m.p.distance_to(Vector2(300, 360)) < 80.0)
		var lit := false
		for i in range(40):
			game.update_enemies(1.0 / 60)
			lit = lit or vb.bloat.crown_glow[0] > 0.5
		check(marked == pair[1] and near_ship and lit, "Sector %d volley: its crown lights up and %d spots are marked round the ship" % pair)
		game.remove_enemy(vb)
	# A spike lands on its mark: a ship standing there is hit, one off the marks is not.
	for on_mark in [true, false]:
		game.start_game()
		game.stage = 2
		game.player = Vector2(300, 360)
		var vb2 = game.spawn("boss", Vector2(1420, 360))
		game.boss = vb2
		vb2.super_wait = 99.0
		for i in range(300):
			game.update_enemies(1.0 / 60)
			if vb2.bloat.active(): break
		vb2.bloat.attack_index = vb2.bloat.order().find("volley")
		vb2.bloat.timer = 0.0
		vb2.cooldown = 99.0
		game.update_enemies(1.0 / 60)
		var spot: Vector2 = vb2.bloat.marks[0].p
		var hull_v: int = game.hull_hp
		var landed := false
		for i in range(60 * 3):
			game.invincible = 0
			game.player = spot if on_mark else Vector2(spot.x, 600.0 if spot.y < 380.0 else 130.0)
			vb2.cooldown = 99.0
			game.update_enemies(1.0 / 60)
			game.update_bullets(1.0 / 60)
			if vb2.bloat.marks.is_empty():
				landed = true
				break
		check(landed and (game.hull_hp < hull_v) == on_mark, "A volley spike %s a ship %s its mark" % (["hits", "on"] if on_mark else ["misses", "off"]))
		game.remove_enemy(vb2)
	# The puff: it swells into a spiny ball, bursts a ring of spikes with gaps, then a second ring
	# (sector 5: a third) filling them, and deflates straight back to its rest (sf93: no dizzy).
	for st in [1, 5]:
		game.start_game()
		game.stage = st
		var pb = game.spawn("boss", Vector2(1420, 360))
		game.boss = pb
		pb.super_wait = 99.0
		for i in range(300):
			game.update_enemies(1.0 / 60)
			if pb.bloat.active(): break
		pb.bloat.attack_index = pb.bloat.order().find("puff")
		pb.bloat.timer = 0.0
		pb.cooldown = 99.0
		game.bullets.clear()
		var swollen := 0.0
		var rings := 0
		var shards_out := 0
		var rested := false
		var was_puffing := false
		for i in range(60 * 5):
			game.invincible = 999
			pb.cooldown = 99.0
			game.update_enemies(1.0 / 60)
			swollen = maxf(swollen, pb.bloat.puff())
			if pb.bloat.events.has("burst") or pb.bloat.events.has("burst2"):
				rings += 1
				shards_out = game.bullets.filter(func(x): return x.get("shard", false)).size()
			if pb.bloat.phase in ["puff_tell", "puff_hold", "deflate"]: was_puffing = true
			if was_puffing and pb.bloat.phase == "idle":
				rested = true
				break
		var n_needles: int = pb.bloat.needle_angles().size()
		var gap_px: float = TAU / pb.bloat.ring_count() * 420.0
		check(swollen > 0.99 and shards_out >= 12 and gap_px > 110.0, "Sector %d: it puffs up and bursts %d spikes, gaps %.0f px wide at the ship" % [st, shards_out, gap_px])
		check(rings == (3 if st == 5 else 2), "Sector %d: %d rings of spikes" % [st, rings])
		check(rested and not pb.bloat.exhausted(), "Then it deflates straight back to its rest (no dizzy)")
		var hp_d: int = pb.hp
		game.hurt_enemy(pb, 4)
		check(hp_d - pb.hp == 4, "It never takes double damage")
		game.remove_enemy(pb)
	# The gulp (sector 3+) drags the ship toward its mouth.
	game.start_game()
	game.stage = 3
	var gb = game.spawn("boss", Vector2(1420, 360))
	game.boss = gb
	gb.super_wait = 99.0
	for i in range(300):
		game.update_enemies(1.0 / 60)
		if gb.bloat.active(): break
	gb.bloat.attack_index = gb.bloat.order().find("gulp")
	gb.bloat.timer = 0.0
	var inhale_seen := false
	for i in range(240):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if gb.bloat.inhale > 0.9:
			inhale_seen = true
			break
	check(inhale_seen, "Sector 3 Bloatmaw gulps")
	var before := Vector2(300, 360)
	game.player = before
	game.paused = false
	game.state = "playing"
	game._physics_process(0.1)
	check(game.player.x > before.x, "The gulp drags the ship toward its mouth")
	# (sf93) …spitting spikes at the ship along the pull.
	var spat := 0
	for i in range(90):
		game.invincible = 999
		var n0: int = game.bullets.size()
		game.update_enemies(1.0 / 60)
		if gb.bloat.events.has("spit"):
			spat += 1
			var sp: Dictionary = game.bullets[-1]
			if spat == 1: check(sp.get("shard", false) and (sp.v as Vector2).normalized().dot((game.player - sp.p).normalized()) > 0.95, "A gulp spike flies at the ship")
	check(spat >= 2, "It spits spikes while it gulps (%d in 1.5 s)" % spat)
	game.remove_enemy(gb)
	# It grows every sector; its HP rises; no monsters join the fight.
	var sizes := []
	var hps := []
	for st in range(1, 6):
		game.start_game()
		game.stage = st
		var grown = game.spawn("boss", Vector2(1420, 360))
		sizes.append(grown.bloat.size())
		hps.append(grown.max_hp)
		game.remove_enemy(grown)
	check(sizes[4] > sizes[3] and sizes[3] > sizes[0], "Bloatmaw grows every sector")
	check(hps[4] > hps[0], "Bloatmaw's HP rises every sector")
	game.start_game()
	game.stage = 5
	var tough = game.spawn("boss", Vector2(1420, 360))
	game.boss = tough
	tough.super_wait = 99.0
	check(tough.max_hp <= int(230 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[1]), "Sector 5 Bloatmaw HP is eased (230)")
	# There is always a wide strip above or below its hide (even puffed up).
	var worst_gap := INF
	for i in range(60 * 20):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		# (The charge, and its tell while it lines up on your row, have their own marked band.)
		if tough.bloat.phase in ["charge_tell", "charge", "back_tell", "back", "return", "enter"]: continue
		var bnd2: Vector2 = tough.bloat.band()
		var gap: float = maxf(tough.position.y + bnd2.x - 112.0, 608.0 - (tough.position.y + bnd2.y))
		worst_gap = minf(worst_gap, gap)
	check(worst_gap > 140.0 and game.enemies.size() == 1, "There is always a %.0f px strip clear of its hide, and no monsters join the fight" % worst_gap)
	tough.queue_free()
	game.enemies.erase(tough)
	# Waves that have not reached the screen are called off when the boss arrives.
	game.start_game()
	game.spawn("nibbler", Vector2(1360, 300))
	var visible_one = game.spawn("nibbler", Vector2(900, 400))
	game.elapsed = game.BOSS_TIME
	game.update_level(0.0)
	check(game.enemies.size() == 2 and game.enemies.has(visible_one) and game.boss != null, "Boss fights start without new monsters on the way")
	# Lantern Trench is dark except around the ship.
	game.start_game()
	game.next_stage(); game.next_stage(); game.next_stage()
	game.paused = false
	game._physics_process(0.016)
	check(game.stage == 4 and game.backdrop.stage == 4 and game.darkness.visible, "Lantern Trench darkness is active in World 2 sector 4")
	# Anglers and the Bloatmaw light up the trench around them.
	game.spawn("angler", Vector2(700, 300))
	var lit_boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = lit_boss
	game._physics_process(0.016)
	var lamps: int = game.darkness.material.get_shader_parameter("light_count")
	check(lamps == 3, "Lantern Trench: each angler (lure and body) and the Bloatmaw's body are lit (%d lights)" % lamps)
	game.boss = null
	lit_boss.queue_free()
	game.enemies.clear()
	game.set_world(1)
	game.start_game()
	game._physics_process(0.016)
	check(not game.darkness.visible, "World 1 is never dark")
	# Touch players pick the world with the WORLD button on the title screen.
	var touch_game = load("res://scenes/main.tscn").instantiate()
	touch_game.profile_path = ""
	touch_game.mobile_mode = true
	root.add_child(touch_game)
	touch_game.set_physics_process(false)
	touch_game.world = 1
	touch_game.mobile_controls.sync()
	touch_game.mobile_controls.world_button.pressed.emit()
	check(touch_game.state == "map" and touch_game.star_map.visible, "The touch STAR MAP button opens the star map")
	# Tap Thalassa, tap it again to land, tap The Drowned Moon to highlight it, then LAUNCH.
	var sm = touch_game.star_map
	sm.tap(sm.SPOTS[1])
	sm.tap(sm.SPOTS[1])
	check(sm.view == "planet" and sm.planet == 1, "Tapping a planet twice lands on it")
	sm.tap(sm.Data.PLANETS[1].regions[0].at)
	check(touch_game.state == "map", "Tapping the region only highlights it")
	sm.go_button.pressed.emit()
	sm.tap(sm.level_rect(1).get_center())
	check(touch_game.world == 2 and touch_game.state == "playing", "CHOOSE LEVEL, then NORMAL, enters the highlighted region: World 2")
	touch_game.mobile_controls.sync()
	check(touch_game.mobile_controls.world_button.text.contains("DROWNED MOON"), "The map button shows the chosen world")
	touch_game.queue_free()
	DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _right_event() -> InputEvent:
	var e := InputEventAction.new()
	e.action = "right"
	e.pressed = true
	return e

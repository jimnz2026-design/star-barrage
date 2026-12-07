extends SceneTree
## World 15 (The Singing Fen, sf120): its creatures and the Cantor (the entrance; its throat sac
## (open all fight; stone for its super); the tongue's locked lane and stuck tongue
## (double damage); the leap's marked ground, floor waves and winded rest (double damage); the
## echo's numbered lanes and beams in order; the rings and their gaps; the hail's columns; GRAND
## CHORUS, the duet whose loud bands hurt on the beat and whose quiet lines are safe; the High
## Cantor).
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
	game.player = Vector2(300, 300)
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.boss_spawned = true
	for i in range(60 * 6):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if b.cantor.phase == "idle": break
	game.bullets.clear()
	b.super_wait = 999.0
	return b
## Makes `attack` its next attack and runs frames until `each` returns true.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.cantor
	rig.begin("idle")
	rig.timer = 0.0
	for i in range(12):
		rig.attack_index = i
		var pick: String = rig.next_attack()
		rig.attack_index = i
		if pick == attack: break
	for f in range(frames):
		game.invincible = 999
		b.hp = b.max_hp
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if each.call(f): break
func settle(game, b) -> int:
	var rig = b.cantor
	rig.begin("idle")
	rig.timer = -99.0
	for i in range(60): game.update_enemies(1.0/60)
	b.hp = b.max_hp
	return shoot_at(game, b, b.eye_position(), 6.0)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(14)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 15 and game.backdrop.world == 15, "World select reaches World 15, The Singing Fen")
	game._input(right)
	check(game.world == 16, "…and goes on to World 16")
	game.set_world(15)
	game.start_game()
	check(game.monster("scout") == "glassfly" and game.monster("jelly") == "chimebell" and game.monster("sentry") == "geodesnail", "Singing Fen roles: Glass dragonfly, Chime bell, Geode snail")
	check(game.stage_name(1) == "CHIME MARSH" and game.stage_name(5) == "CANTOR'S THRONE", "Singing Fen sectors are named")
	var planet: Dictionary = game.StarMapData.PLANETS[2]
	check(planet.id == "prismara" and int(planet.regions[2].world) == 15, "It is Prismara's third region on the star map")
	# --- Creatures.
	game.player = Vector2(300, 420)
	game.bullets.clear()
	var fly = game.spawn("glassfly", Vector2(1000, 300))
	var curled := false
	var needles := 0
	for i in range(200):
		game.update_enemies(1.0/60)
		if fly.windup > 0.0 and game.bullets.is_empty(): curled = true
		needles = game.bullets.filter(func(b): return b.get("needle", false)).size()
		if needles > 0: break
	check(curled and needles == 1, "Glass dragonflies curl their glowing tail first (a tell), then flick one needle")
	var nd: Dictionary = game.bullets.filter(func(b): return b.get("needle", false))[0] if needles > 0 else {}
	check(not nd.is_empty() and (nd.v as Vector2).normalized().dot((Vector2(300, 420) - (nd.p as Vector2)).normalized()) > 0.8 and (nd.v as Vector2).length() > 450.0, "…fast, at the ship")
	game.bullets.clear()
	var bell = game.spawn("chimebell", Vector2(1000, 300))
	bell.cooldown = 0.0
	game.update_enemies(1.0/60)
	check(bell.windup > 0.0 and game.bullets.is_empty(), "A Chime bell swings and rings first (a tell)")
	for i in range(50): game.update_enemies(1.0/60)
	var notes: Array = game.bullets.filter(func(b): return b.get("fennote", false))
	check(notes.size() == 7 and is_instance_valid(bell) and game.enemies.has(bell), "…then a ring of seven notes flies out, and it keeps floating")
	game.bullets.clear()
	var sn = game.spawn("geodesnail", Vector2(1000, 300))
	check(sn.position.y > 560.0, "Geode snails creep along the bank")
	sn.cooldown = 0.0
	for i in range(50): game.update_enemies(1.0/60)
	var lob: Array = game.bullets.filter(func(b): return b.get("fenshard", false))
	check(lob.size() == 1 and lob[0].has("g"), "A Geode snail's geode glows, then it spits a crystal shard")
	var land := false
	for i in range(80):
		game.update_bullets(1.0/60)
		for s in lob:
			if (s.p as Vector2).distance_to(game.player) < 60.0: land = true
	check(land, "…in an arc onto the ship")
	game.start_game()
	game.force_drops = true
	game.hurt_enemy(game.spawn("chimebell", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("geodesnail", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("glassfly", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Chime bells and Geode snails drop power-ups; dragonflies add shards to the salvage tally")
	# --- The Cantor: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.cantor
	check(boss.species == "cantor" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[14]) and game.boss_name() == "CANTOR", "The boss is the Cantor (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.waist.x > rig.REST.x + 300.0, "Entrance: it leaps in from the right")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var landed := false
	var display := false
	for i in range(60 * 6):
		if not rig.active(): game.player = boss.position + rig.sac_point()
		game.update_enemies(1.0/60)
		if not rig.active() and game.hull_hp != hull: harmless = false
		if rig.events.has("land"): landed = true
		if rig.events.has("display"): display = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: flying into it does no damage")
	check(landed and display and rig.phase == "idle" and rig.waist.distance_to(rig.rest()) < 2.0, "Entrance: it lands on its spot and sings a note")
	var lg: Array = rig.legs(rig, 0)
	check(lg[0][2].y >= rig.GROUND - 1.0 and lg[0][1].y < lg[0][2].y, "It sits propped on its front legs")
	game.player = Vector2(300, 400)
	game.invincible = 999
	boss.super_wait = 999.0
	# --- (sf121) The core is its near chameleon eye, open all fight; the rest lets shots through.
	check(boss.eye_position().distance_to(boss.position + rig.eye_point()) < rig.EYE_RADIUS * rig.k, "Its weak point is its chameleon eye (the pupil at the turret's tip)")
	check(not ("far_eye_point" in rig), "One eye only: it is seen side on")
	check(boss.weak_open() and shoot_at(game, boss, boss.eye_position(), 6.0) >= 1, "The eye is open from the start, and a shot on it hurts")
	var hps: int = boss.hp
	shoot_at(game, boss, boss.position + rig.sac_point(), 6.0)
	check(boss.hp == hps, "Its throat sac is no longer a weak point")
	for i in range(40): game.update_enemies(1.0/60)
	var look: Vector2 = (game.player - boss.position - rig.eye_point()).normalized()
	check(rig.eye_dir.dot(look) > 0.95, "The eye turret swivels to follow the ship")
	# --- (sf123) Its tongue is inside its mouth until it strikes: not drawn, harmless.
	check(rig.unroll == 0.0 and not rig.tongue_out(), "At rest its tongue is inside its closed mouth (out of sight)")
	var hp0: int = boss.hp
	shoot_at(game, boss, boss.position + rig.body_xf() * Vector2(60, -110), 40.0)
	check(boss.hp == hp0, "Shots on its body do no harm")
	# --- Tongue: the lane follows the ship and locks; the tongue lashes through its spot and sticks.
	game.player = Vector2(420, 330)
	var tg := {"tell": 0, "aimed": false, "stuck": false, "reach": false, "dmg": 0, "hurts": false, "coiled_in_tell": true, "straight": false, "rolled_back": false, "tilted": false, "shows": false, "rolled_in": false, "throat": false, "aligned": false, "dropped": false}
	run_attack(game, boss, "tongue", 60 * 4, func(f):
		if rig.phase == "tongue_tell":
			tg.tell += 1
			if rig.unroll > 0.0: tg.coiled_in_tell = false
			if rig.rear > 0.05: tg.tilted = true
			if rig.timer > 0.4 and rig.tongue_out(): tg.shows = true
			# Rolled up inside its mouth: all of it behind its lips, the roll wound more than once.
			var rp: Dictionary = rig.tongue_path()
			if int(rp.lips) >= rp.pts.size() and float(rp.rolled) > 0.99 and rp.pts.size() - int(rp.coil) > 20: tg.rolled_in = true
			var m: Vector2 = boss.position + rig.tongue_base()
			tg.aimed = (Vector2(420, 330) - m).normalized().dot(rig.lane_dir) > 0.995
		if rig.phase == "lash" and rig.unroll > 0.15 and rig.unroll < 0.55:
			# Unrolling like a yo-yo from its throat: the tongue starts deep in its mouth, runs out
			# between its lips, and the rest is still rolled up at its end.
			var up: Dictionary = rig.tongue_path()
			var p0: Vector2 = up.pts[0]
			if p0.distance_to(rig.throat_point()) < 0.5 and p0.distance_to(rig.tongue_base()) > 90.0 * rig.k and int(up.lips) < int(up.coil) and up.pts.size() - int(up.coil) > 20: tg.throat = true
		if rig.phase == "drop": tg.dropped = true
		if rig.phase == "stuck" and not tg.stuck:
			tg.stuck = true
			var tip: Vector2 = boss.position + rig.tongue_tip()
			var m2: Vector2 = boss.position + rig.tongue_base()
			tg.reach = m2.distance_to(tip) > m2.distance_to(Vector2(420, 330))
			tg.hurts = rig.hurts(Vector2(420, 330) - boss.position, 0.0)
			var spd: Dictionary = rig.tongue_path()
			# (From just past the bend at its lips to its tip: one straight line down the lane.)
			var sp: PackedVector2Array = spd.pts.slice(int(spd.lips) + 1)
			tg.straight = float(spd.rolled) < 0.01 and sp.size() >= 2
			# Its head is tilted so its mouth points down the lane: no bend at its lips.
			tg.aligned = absf(angle_difference((rig.tongue_base() - rig.throat_point()).angle(), rig.lane_dir.angle())) < 0.05
			for i in range(sp.size() - 1):
				if (sp[i + 1] - sp[i]).normalized().dot(rig.lane_dir) < 0.999: tg.straight = false
			boss.hp = boss.max_hp
			tg.dmg = shoot_at(game, boss, boss.eye_position(), 6.0)
		if rig.phase == "recover": tg.rolled_back = rig.unroll == 0.0 and rig.jaw < 0.12 and absf(rig.rear) < 0.08
		return rig.phase == "recover")
	check(tg.tell > 30 and tg.aimed and tg.coiled_in_tell, "Tongue: the lane follows the ship and locks onto it (the tongue still rolled up in its mouth)")
	check(tg.tilted and tg.shows and tg.rolled_in, "Tongue: it tilts its head after the ship and opens its mouth, the tongue rolled up inside")
	check(tg.throat, "Tongue: it unrolls like a yo-yo from its throat, out between its lips")
	check(tg.aligned, "Tongue: it tilts its head so its mouth points down the lane; the tongue does not bend at its lips")
	check(tg.straight and tg.dropped and tg.rolled_back, "Tongue: fully out it is straight; it rolls back in, its mouth closes and its head levels")
	check(tg.stuck and tg.reach and tg.hurts, "Tongue: it lashes down the lane through the ship's spot and sticks (%s)" % [tg])
	var single: int = settle(game, boss)
	check(tg.dmg == 2 * single and single >= 1, "Tongue: stuck, it takes double damage (%d vs %d)" % [tg.dmg, single])
	# --- Leap: the ground is marked under the ship; it lands there; a wave rolls along the floor;
	# it sits winded (double damage), then hops home.
	game.player = Vector2(520, 560)
	var lp := {"marked": false, "shut": false, "landed_on": false, "wave": false, "high_safe": true, "winded": false, "dmg": 0, "home": false}
	run_attack(game, boss, "leap", 60 * 6, func(f):
		if rig.phase == "leap_tell" and rig.timer > 0.5:
			lp.marked = rig.footprint(rig.leap_to).has_point(Vector2(520, 560) - boss.position)
		if rig.phase == "leap" and rig.timer > 0.2: lp.shut = boss.weak_open()
		if rig.phase == "land" and rig.timer < 0.05:
			lp.landed_on = rig.body_hit(Vector2(520, 560) - boss.position, 0.0) or rig.footprint(rig.waist).has_point(Vector2(520, 560) - boss.position)
		if not rig.waves.is_empty():
			var w = rig.waves[0]
			var x: float = float(w.x) - float(w.t) * rig.WAVE_SPEED
			if x > rig.left_x + 20.0:
				if rig.hurts(Vector2(x, rig.GROUND - 30.0), 0.0): lp.wave = true
				if rig.hurts(Vector2(x, rig.GROUND - 300.0), 0.0) and not rig.body_hit(Vector2(x, rig.GROUND - 300.0), 0.0): lp.high_safe = false
		if rig.phase == "winded" and not lp.winded:
			lp.winded = true
			boss.hp = boss.max_hp
			lp.dmg = shoot_at(game, boss, boss.eye_position(), 6.0)
		if rig.phase == "recover": lp.home = rig.waist.distance_to(rig.rest()) < 2.0
		return rig.phase == "recover")
	check(lp.marked and lp.shut, "Leap: the ground under the ship is marked; its sac stays open in the air")
	check(lp.landed_on, "Leap: it lands on the marked ground")
	check(lp.wave and lp.high_safe, "Leap: a wave rolls along the floor; high up is safe")
	var single2: int = settle(game, boss)
	check(lp.winded and lp.dmg == 2 * single2 and lp.home, "Leap: winded, it takes double damage (%d vs %d), then hops home" % [lp.dmg, single2])
	game.remove_enemy(boss)
	# --- Echo (sector 2+): numbered lanes, one at the ship's height; beams fill them in order.
	boss = fresh_boss(game, 3)
	rig = boss.cantor
	game.player = Vector2(300, 360)
	var ec := {"lanes": 0, "covers": false, "spaced": true, "order": [], "hurts": false, "between": true}
	run_attack(game, boss, "echo", 60 * 5, func(f):
		if rig.phase == "echo_call": ec.lanes = rig.lanes.size()
		if rig.phase == "echo_call" and rig.lanes.size() == rig.echo_n:
			var ys: Array = rig.lanes.map(func(l): return float(l.y) + boss.position.y)
			ec.covers = absf(ys[0] - 360.0) < 30.0
			for i in range(ys.size()):
				for j in range(i):
					if absf(ys[i] - ys[j]) < 90.0: ec.spaced = false
		for l in rig.lanes:
			if float(l.t) >= 0.0 and not ec.order.has(int(l.n)):
				ec.order.append(int(l.n))
				if rig.hurts(Vector2(300 - boss.position.x, float(l.y)), 0.0): ec.hurts = true
				if rig.hurts(Vector2(300 - boss.position.x, float(l.y) + rig.LANE_H * 0.5 + 12.0), 0.0) and not rig.lanes.any(func(q): return absf(float(q.y) - float(l.y) - rig.LANE_H * 0.5 - 12.0) < rig.LANE_H): ec.between = false
		return rig.phase == "recover")
	check(ec.lanes == 3 and ec.covers and ec.spaced, "Echo: three notes mark three lanes, the first at the ship's height, well apart (%s)" % [ec])
	check(ec.order == [0, 1, 2] and ec.hurts and ec.between, "Echo: beams fill them back in the same order; the space between is safe (%s)" % [ec.order])
	# --- Rings (sector 3+): rings of sound, each with a gap; the first gap toward the ship.
	game.player = Vector2(300, 300)
	var rg := {"n": 0, "first_gap": false, "outside_hurts": false, "gap_safe": true}
	run_attack(game, boss, "rings", 60 * 6, func(f):
		rg.n = maxi(rg.n, rig.rings.size())
		for r in rig.rings:
			var from: Vector2 = r.from
			var to_ship: float = (Vector2(300, 300) - boss.position - from).angle()
			if r == rig.rings[0] and absf(angle_difference(float(r.gap), to_ship)) < 0.12: rg.first_gap = true
			var p_gap: Vector2 = from + Vector2.from_angle(float(r.gap)) * float(r.r)
			var p_wall: Vector2 = from + Vector2.from_angle(float(r.gap) + PI * 0.5) * float(r.r)
			if float(r.r) > 200.0 and float(r.r) < 600.0:
				if rig.hurts(p_wall, 0.0): rg.outside_hurts = true
				var others: Array = rig.rings.filter(func(q): return q != r and absf(float(q.r) - float(r.r)) < 60.0)
				if others.is_empty() and rig.hurts(p_gap, 0.0) and not rig.body_hit(p_gap, 0.0): rg.gap_safe = false
		return rig.phase == "recover" and rig.rings.is_empty())
	check(rg.n == 3 and rg.first_gap, "Rings: three rings spread, the first gap toward the ship (%d)" % rg.n)
	check(rg.outside_hurts and rg.gap_safe, "Rings: a ring hurts; its gap is safe")
	game.remove_enemy(boss)
	# --- GRAND CHORUS: the duet. Loud bands hurt on the beat; quiet lines are safe; they drift.
	boss = fresh_boss(game, 3)
	rig = boss.cantor
	game.player = Vector2(300, 360)
	game.update_enemies(1.0/60)
	boss.super_wait = 0.0
	boss.super_count = 1
	var gc := {"started": false, "stone": false, "verses": 0, "fork_far": true, "tune_safe": true, "beats": 0, "loud_hurts": false, "quiet_safe": true, "drift": false, "v0": 9.0}
	var probe := Vector2(240, 300)
	for i in range(60 * 16):
		game.invincible = 999
		boss.hp = boss.max_hp
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if boss.super_active: gc.started = true
		if boss.super_active and rig.stone > 0.9 and not boss.weak_open(): gc.stone = true
		if rig.chorus.size() > gc.verses:
			gc.verses = rig.chorus.size()
			if (rig.fork_to + boss.position).distance_to(game.player) < 200.0: gc.fork_far = false
		if not rig.chorus.is_empty():
			var lp2: Vector2 = probe - boss.position
			if rig.verse_t > rig.FORK_FLY and rig.verse_t < rig.FORK_FLY + rig.TUNE_T - 0.05 and rig.hurts(lp2, 0.0) and not rig.body_hit(lp2, 0.0): gc.tune_safe = false
			if rig.events.has("beat"): gc.beats += 1
			if rig.beat_sounding():
				# Sample the field: wherever it is loud it hurts, wherever it is quiet it does not.
				for x in range(120, 700, 60):
					for y in range(140, 600, 60):
						var q: Vector2 = Vector2(x, y) - boss.position
						if rig.body_hit(q, 0.0): continue
						var v: float = rig.loudness(q)
						if v > 0.6 and rig.hurts(q, 0.0): gc.loud_hurts = true
						if v < -0.2 and rig.hurts(q, 0.0) and rig.lanes.is_empty() and rig.rings.is_empty() and rig.waves.is_empty() and rig.tongue_len <= 0.0: gc.quiet_safe = false
			if rig.tuned() >= 1.0:
				var v2: float = rig.loudness(lp2)
				if gc.v0 > 5.0: gc.v0 = v2
				elif absf(v2 - gc.v0) > 0.5: gc.drift = true
		if gc.started and not boss.super_active: break
	check(gc.started and gc.stone, "GRAND CHORUS: it runs, its sac turned to stone")
	check(gc.verses == 2 and gc.fork_far, "GRAND CHORUS: two verses, the fork flung each time to a spot away from the ship")
	check(gc.beats == 8, "GRAND CHORUS: four beats a verse in sector 3 (%d)" % gc.beats)
	check(gc.tune_safe, "GRAND CHORUS: while the voices tune (the bands fading in) nothing hurts")
	check(gc.loud_hurts and gc.quiet_safe, "GRAND CHORUS: on the beat, the loud bands hurt and the quiet lines are safe")
	check(gc.drift, "GRAND CHORUS: the bands drift between beats")
	check(rig.chorus.is_empty() and not boss.super_active, "GRAND CHORUS: the fork is gone when it ends")
	game.remove_enemy(boss)
	# --- The High Cantor (sector 5): hail.
	boss = fresh_boss(game, 5)
	rig = boss.cantor
	check(game.boss_name() == "HIGH CANTOR", "Sector 5: the High Cantor")
	game.player = Vector2(400, 400)
	game.bullets.clear()
	var hl := {"cols": 0, "at_ship": false, "shards": 0, "in_cols": true}
	run_attack(game, boss, "hail", 60 * 4, func(f):
		if rig.phase == "hail_tell":
			hl.cols = rig.columns.size()
			hl.at_ship = rig.columns.any(func(c): return absf(float(c.x) + boss.position.x - 400.0) < 20.0)
		var sh: Array = game.bullets.filter(func(x): return x.get("fenhail", false))
		hl.shards = maxi(hl.shards, sh.size())
		for s in sh:
			if not rig.columns.is_empty() and not rig.columns.any(func(c): return absf(float(c.x) + boss.position.x - (s.p as Vector2).x) < rig.HAIL_W * 0.5): hl.in_cols = false
		return rig.phase == "recover")
	check(hl.cols == 3 and hl.at_ship, "Hail: three columns are marked, one at the ship")
	check(hl.shards == 9 and hl.in_cols, "Hail: crystal shards fall down them, three each (%d)" % hl.shards)
	check(game.backdrop.world == 15, "The Singing Fen backdrop is drawn")
	game.queue_free()
	await process_frame
	print("Fen checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

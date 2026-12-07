extends SceneTree
## World 13 (The Thorn Garden, sf105): its creatures and the Thornmantis (the fly-in entrance, its
## gem (open all fight; stone for its super), the slash's lane and blade, the strike's reticle and
## stuck scythes (double damage), the petal blades that come back, the pounce's zone and hover
## (double damage), the thorn pods, SCYTHE DANCE with its clear lane each wave, the Thorn Empress).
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
	for i in range(60 * 6):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if b.mantis.phase == "idle": break
	game.bullets.clear()
	b.super_wait = 999.0
	return b
## Makes `attack` its next attack and runs frames until `each` returns true.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.mantis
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

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(12)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 13 and game.backdrop.world == 13, "World select reaches World 13, The Thorn Garden")
	game._input(right)
	check(game.world == 14, "…and on to World 14 (sf118)")
	game.set_world(13)
	game.start_game()
	check(game.monster("scout") == "dartfly" and game.monster("jelly") == "puffbloom" and game.monster("sentry") == "pitcher", "Thorn Garden roles: Dartfly, Puffbloom, Pitcher")
	check(game.stage_name(1) == "AMBER MEADOW" and game.stage_name(5) == "ORCHID THRONE", "Thorn Garden sectors are named")
	var planet: Dictionary = game.StarMapData.PLANETS[0]
	check(planet.id == "khepri" and planet.regions.any(func(r): return int(r.world) == 13), "It is Khepri's third region on the star map")
	# --- Creatures.
	game.player = Vector2(300, 420)
	var fly = game.spawn("dartfly", Vector2(1000, 200))
	var darted := false
	var tell_seen := false
	for i in range(150):
		game.update_enemies(1.0/60)
		if fly.windup > 0.0: tell_seen = true
		if fly.get_meta("darting", false): darted = true
	check(tell_seen and darted and fly.velocity.length() > 500.0, "Dartflies hover a moment (their eyes glint), then dart")
	check(fly.velocity.normalized().dot((Vector2(300, 420) - fly.position).normalized()) > 0.5 or fly.position.x < 400.0, "…toward the ship")
	game.bullets.clear()
	var bloom = game.spawn("puffbloom", Vector2(1000, 300))
	bloom.cooldown = 0.0
	game.update_enemies(1.0/60)
	check(bloom.windup > 0.0 and game.bullets.is_empty(), "A Puffbloom closes into a bud first (a tell)")
	for i in range(40): game.update_enemies(1.0/60)
	var pollen: Array = game.bullets.filter(func(b): return b.get("pollen", false))
	check(pollen.size() == 6, "…then puffs a ring of six pollen motes")
	var v0: float = (pollen[0].v as Vector2).length() if not pollen.is_empty() else 0.0
	for i in range(60): game.update_bullets(1.0/60)
	check(not pollen.is_empty() and (pollen[0].v as Vector2).length() < v0 * 0.7, "…which slow as they drift out")
	game.bullets.clear()
	var pit = game.spawn("pitcher", Vector2(1000, 300))
	check(pit.position.y > 560.0, "Pitchers grow on the ground")
	pit.cooldown = 0.0
	for i in range(50): game.update_enemies(1.0/60)
	var seeds: Array = game.bullets.filter(func(b): return b.get("pitseed", false))
	check(seeds.size() == 3, "A Pitcher lifts its lid and lobs three seeds")
	var land := false
	for i in range(70):
		game.update_bullets(1.0/60)
		for s in seeds:
			if (s.p as Vector2).distance_to(game.player) < 60.0: land = true
	check(land, "…in arcs onto the ship")
	game.start_game()
	game.force_drops = true
	game.hurt_enemy(game.spawn("puffbloom", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("pitcher", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("dartfly", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Puffblooms and Pitchers drop power-ups; dartflies add shards to the salvage tally")
	# --- The Thornmantis: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.mantis
	check(boss.species == "mantis" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[12]) and game.boss_name() == "THORNMANTIS", "The boss is the Thornmantis (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.waist.y < rig.rest_waist().y - 100.0, "Entrance: it flies in from above")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var landed := false
	var display := false
	for i in range(60 * 6):
		if not rig.active(): game.player = boss.position + rig.gem_point()
		game.update_enemies(1.0/60)
		if not rig.active() and game.hull_hp != hull: harmless = false
		if rig.events.has("land"): landed = true
		if rig.events.has("display"): display = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: flying into it does no damage")
	check(landed and display and rig.phase == "idle", "Entrance: it lands and rears up, scythes raised")
	var lg: Array = rig.leg(0, 0)
	check(lg[2].y >= rig.GROUND - 1.0 and lg[1].y < (lg[0].y + lg[2].y) * 0.5 - 20.0, "It stands on its legs, knees bent up")
	game.player = Vector2(300, 400)
	game.invincible = 999
	boss.super_wait = 999.0
	# --- The gem: open all fight; the rest of it lets shots through.
	check(boss.weak_open() and shoot_at(game, boss, boss.eye_position(), 6.0) >= 1, "Its gem is open from the start, and a shot on it hurts")
	var hp0: int = boss.hp
	shoot_at(game, boss, boss.position + rig.abdomen_xf() * Vector2(120, -6), 40.0)
	check(boss.hp == hp0, "Shots on the rest of it do no harm")
	# --- Slash: a lane at the ship's height, locked before the swing; a blade flies down it.
	game.player = Vector2(300, 330)
	var sl := {"tell": 0, "covers": false, "blade": false, "lane_y": 0.0, "hit_lane": false, "off_safe": true}
	run_attack(game, boss, "slash", 60 * 4, func(f):
		if rig.phase == "slash_tell":
			sl.tell += 1
			sl.covers = absf(rig.lane_y + boss.position.y - 330.0) < 30.0
		if not rig.blades.is_empty() and not sl.blade:
			sl.blade = true
			sl.lane_y = rig.blades[0].p.y + boss.position.y
		for b in rig.blades:
			var at: Vector2 = b.p + Vector2(-20, 0)
			if rig.hurts(at, 0.0): sl.hit_lane = true
			if rig.hurts(at + Vector2(0, 90), 0.0): sl.off_safe = false
		return rig.phase == "recover")
	check(sl.tell > 30 and sl.covers, "Slash: a lane is marked at the ship's height first")
	check(sl.blade and absf(sl.lane_y - 330.0) < 30.0 and sl.hit_lane, "Slash: then a blade flies down that lane")
	check(sl.off_safe, "Slash: off the lane is safe")
	# --- Strike: a reticle locks on the ship; it snaps there and sticks (double damage).
	game.player = Vector2(600, 420)
	var st := {"aim": Vector2.ZERO, "stuck": false, "dmg": 0, "single": 0, "hits_mark": false}
	run_attack(game, boss, "strike", 60 * 4, func(f):
		if rig.phase == "strike_tell": st.aim = rig.aim + boss.position
		if rig.phase == "stuck" and not st.stuck:
			st.stuck = true
			st.hits_mark = rig.hurts(rig.aim, 0.0) and rig.tip(0).distance_to(rig.aim) < 60.0
			boss.hp = boss.max_hp
			st.dmg = shoot_at(game, boss, boss.eye_position(), 6.0)
		return rig.phase == "retract")
	check(st.aim.distance_to(Vector2(600, 420)) < 30.0, "Strike: the reticle locks onto the ship")
	check(st.stuck and st.hits_mark, "Strike: its scythes snap out to the mark and stick there")
	rig.begin("idle")
	rig.timer = -99.0
	for i in range(30): game.update_enemies(1.0/60)
	boss.hp = boss.max_hp
	var single: int = shoot_at(game, boss, boss.eye_position(), 6.0)
	check(st.dmg == 2 * single and single >= 1, "Strike: stuck, it takes double damage (%d vs %d)" % [st.dmg, single])
	# (sf169) Past its reach it hops a little forward first, strikes the ship, then hops home.
	game.player = Vector2(560, 420)
	var nh := {"hop": false}
	run_attack(game, boss, "strike", 60 * 4, func(f):
		if rig.phase == "hop": nh.hop = true
		return rig.phase == "retract")
	check(not nh.hop and rig.spot_x == 0.0, "Strike: in reach, it strikes from its spot (no hop)")
	game.player = Vector2(70, 470)
	var hp := {"hop": false, "far": 0.0, "aim": Vector2.ZERO, "hits": false, "home": false, "flew": false}
	run_attack(game, boss, "strike", 60 * 6, func(f):
		if rig.phase == "hop" and rig.hop_then == "strike_tell":
			hp.hop = true
			if rig.airborne > 0.5: hp.flew = true
		hp.far = minf(hp.far, rig.spot_x)
		if rig.phase == "strike_tell":
			hp.aim = rig.aim + boss.position
		if rig.phase == "stuck": hp.hits = rig.hurts(game.player - boss.position, 0.0)
		if hp.hits and rig.phase == "idle" and rig.spot_x == 0.0: hp.home = true
		return hp.home)
	check(hp.hop and hp.flew and hp.far < -40.0 and hp.far >= -rig.HOP_MAX * rig.k - 1.0, "Strike: out of reach, it hops a little forward first (%.0f px)" % hp.far)
	check(hp.aim.distance_to(Vector2(70, 470)) < 30.0 and hp.hits, "Strike: after the hop its scythes reach the ship (%s)" % hp.aim)
	check(hp.home, "Strike: then it hops back to its own spot")
	# --- Petals: wings flare, then petal blades fly out and come back.
	game.player = Vector2(300, 400)
	game.bullets.clear()
	var pe := {"tell": 0, "n": 0, "back": false}
	run_attack(game, boss, "petals", 60 * 5, func(f):
		if rig.phase == "petal_tell": pe.tell += 1
		var ps: Array = game.bullets.filter(func(x): return x.get("petal", false))
		pe.n = maxi(pe.n, ps.size())
		for p in ps:
			if p.age > 1.2 and (p.v as Vector2).x > 0.0: pe.back = true
		return pe.n > 0 and ps.is_empty())
	check(pe.tell > 20, "Petals: its wings flare open first")
	check(pe.n == 5 and pe.back, "Petals: five petal blades fly out, then come back to it (%d)" % pe.n)
	# --- Pounce (sector 3): a zone on the ship, locked; it drops there and hovers (double damage).
	game.remove_enemy(boss)
	await process_frame
	boss = fresh_boss(game, 3)
	rig = boss.mantis
	game.player = Vector2(400, 300)
	var po := {"zone": Vector2.ZERO, "off": false, "hover": false, "near": false, "home": false, "outside_safe": true}
	run_attack(game, boss, "pounce", 60 * 8, func(f):
		if rig.phase == "aim":
			po.zone = rig.zone + boss.position
			po.off = rig.waist.y + boss.position.y < 0.0
		if rig.phase == "hover" and not po.hover:
			po.hover = true
			po.near = (rig.gem_point() + boss.position).distance_to(po.zone) < 200.0
		if rig.impact > 0.0 and rig.hurts(rig.zone + Vector2(-rig.POUNCE_R - 40.0, 0), 0.0): po.outside_safe = false
		return rig.phase == "recover")
	check(po.zone.distance_to(Vector2(400, 300)) < 30.0 and po.off, "Pounce: it leaps off screen and a zone is marked on the ship")
	check(po.hover and po.near, "Pounce: it drops onto the zone and hovers there")
	check(po.outside_safe, "Pounce: outside the zone is safe from its impact")
	check(rig.waist.distance_to(rig.rest_waist()) < 20.0, "Pounce: then it flies home")
	# --- SCYTHE DANCE: every lane of a wave but one marked; the clear lane is safe; the last wave crosses.
	game.player = Vector2(500, 380)
	boss.super_wait = 0.0
	var da := {"waves": 0, "safe_ok": true, "lanes": 0, "both": false, "stone": false, "hurt": false}
	for f in range(60 * 10):
		game.invincible = 999
		boss.hp = boss.max_hp
		game.update_enemies(1.0/60)
		da.waves = rig.dance_waves
		if boss.super_active and rig.stone > 0.9: da.stone = true
		var fams := {}
		for lane in rig.dance:
			fams[lane.n] = true
			if lane.safe: continue
			da.lanes += 1
		if fams.size() == 2: da.both = true
		# The clear spot each wave: the ship's spot for the first wave.
		if da.waves == 1 and rig.hurts(Vector2(500, 380) - boss.position, 0.0): da.safe_ok = false
		if boss.super_count >= 1 and not boss.super_active: break
	check(boss.super_name == "SCYTHE DANCE" and da.waves == 4, "SCYTHE DANCE: four waves in sector 3 (%d)" % da.waves)
	check(da.safe_ok, "SCYTHE DANCE: the first wave's clear lane runs through the ship")
	check(da.both, "SCYTHE DANCE: the last wave crosses both ways")
	check(da.stone, "SCYTHE DANCE: its gem turns to stone while it dances")
	# Every wave leaves a lane clear: a ship there is never touched by that wave's blades.
	var lanes_ok := true
	for fam in [1, -1]:
		for trial in range(20):
			var gap := Vector2(200 + trial * 30, 200 + (trial * 53) % 360)
			rig.dance.clear()
			rig.dance_wave(fam, gap - boss.position, false)
			for t in range(90):
				for lane in rig.dance: lane.t += 1.0 / 60.0
				if rig.hurts(gap - boss.position, 10.0) and not rig.body_hit(gap - boss.position, 10.0): lanes_ok = false
	rig.dance.clear()
	check(lanes_ok, "SCYTHE DANCE: the clear lane is always safe from its blades")
	# --- Thorns and the Thorn Empress (sector 5).
	game.remove_enemy(boss)
	await process_frame
	boss = fresh_boss(game, 5)
	rig = boss.mantis
	check(game.boss_name() == "THORN EMPRESS", "Sector 5: the Thorn Empress")
	game.player = Vector2(400, 360)
	var th := {"marks": 0, "pods": 0, "thorns": 0, "last": 0}
	run_attack(game, boss, "thorns", 60 * 4, func(f):
		th.marks = maxi(th.marks, rig.thorn_aim.size())
		th.pods = maxi(th.pods, game.bullets.filter(func(x): return x.get("thornpod", false)).size())
		var now: int = game.bullets.filter(func(x): return x.get("thorn", false)).size()
		if now > th.last: th.thorns += now - th.last
		th.last = now
		return th.thorns >= 18 or f > 200)
	check(th.marks == 3 and th.pods == 3, "Thorns: three spots are marked, then three pods are lobbed")
	check(th.thorns >= 12, "Thorns: each pod bursts into thorns where it lands (%d)" % th.thorns)
	game.queue_free()
	await process_frame
	quit(failures)

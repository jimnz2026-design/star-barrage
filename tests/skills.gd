extends SceneTree
## In-run skills: XP gems, level-ups and boss kills open the 3-card pick, every skill's effect,
## the autopilot's picks, tougher sectors, and the sound hooks.
const Skills = preload("res://scripts/skills.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func fresh(game) -> void:
	game.set_world(1)
	game.start_game()
	game.invincible = 0.0
	game.bullets.clear()
	for e in game.enemies.duplicate(): game.remove_enemy(e)
func key(game, code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	game._input(e)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var b = Skills.new()
	check(Skills.SKILLS.size() >= 20, "%d skills" % Skills.SKILLS.size())
	# Crowded-wave collisions: a short sweep across a column boundary and a
	# long sweep across several columns both preserve the original spawn order.
	for start_x in [310.0, 80.0]:
		fresh(game)
		var front = game.spawn("jelly", Vector2(351, 350))
		var behind = game.spawn("jelly", Vector2(351, 350))
		for i in 8: game.spawn("scout", Vector2(100 + 140*i, 530))
		var initial: int = front.hp
		game.add_shot(Vector2(start_x,350), Vector2((334.0-start_x)*60.0,0), {})
		game.update_bullets(1.0/60.0)
		check(front.hp < initial and behind.hp == initial, "Spread shot at x=%.0f hits the first overlapping monster" % start_x)
	# --- XP and levels ---------------------------------------------------------------------
	fresh(game)
	var scout = game.spawn("scout", Vector2(600, 360))
	game.hurt_enemy(scout, 99)
	check(game.gems.size() == 1 and int(game.gems[0].value) == 1, "A small monster drops a 1-XP gem")
	var jelly = game.spawn("jelly", Vector2(600, 300))
	game.hurt_enemy(jelly, 99)
	check(game.gems.size() == 2 and int(game.gems[1].value) == 3, "A medium monster drops a 3-XP gem")
	for i in range(90): game.update_gems(1.0/60)
	check(game.gems.is_empty() and game.build.xp == 4, "Gems streak to the ship and add XP")
	check(game.build.next_xp() == 10, "Level 2 needs 10 XP")
	game.build.add_xp(6)
	check(game.build.level == 2 and game.build.pending == 1 and game.build.next_xp() == 18, "Reaching it queues a pick (level 3 needs 18)")
	game._physics_process(1.0/60)
	check(game.drafting and game.draft.visible and game.draft.choices.size() == 3, "A level-up pauses the flight and offers 3 cards")
	var unique := {}
	for c in game.draft.choices: unique[c] = true
	check(unique.size() == 3, "…all different")
	var t0: float = game.elapsed
	game._physics_process(0.5)
	check(is_equal_approx(game.elapsed, t0), "The flight waits while a card is open")
	game.draft.clock = 1.0
	var second: String = game.draft.choices[1]
	key(game, KEY_2)
	check(not game.drafting and game.build.lv(second) == 1 and game.build.pending == 0, "Key 2 takes the second card (%s)" % second)
	# Tap/click path: a card button.
	game.build.pending = 1
	game._physics_process(1.0/60)
	game.draft.clock = 1.0
	var first: String = game.draft.choices[0]
	game.draft.cards[0].pressed.emit()
	check(not game.drafting and game.build.lv(first) >= 1, "Tapping a card takes it")
	# Boss kills give a pick before the next sector.
	fresh(game)
	game.boss = game.spawn("boss", Vector2(1120, 360))
	game.boss.super_count = 1  # (its super attack has run)
	game.hurt_enemy(game.boss, game.boss.max_hp)
	check(game.state == "transition" and game.build.pending == 1 and game.build.pending_boss == 1, "Killing a boss queues a pick")
	game._physics_process(1.0/60)
	check(game.drafting and game.draft.boss_pick, "…shown as BOSS DOWN")
	game._physics_process(5.0)
	check(game.stage == 1 and game.state == "transition", "The next sector waits for the pick")
	game.draft.clock = 1.0
	key(game, KEY_1)
	game._physics_process(3.1)
	game.continue_sector()
	game._physics_process(1.0/60)
	check(game.stage == 2 and game.state == "playing", "…then starts (after the results panel's CONTINUE)")
	# Offers never include maxed skills.
	b.reset()
	for i in range(3): b.take("rapid")
	var rng := RandomNumberGenerator.new()
	var seen_rapid := false
	for i in range(200):
		if b.offer(rng, 3).has("rapid"): seen_rapid = true
	check(not seen_rapid, "Maxed skills are not offered again")
	# --- effects ------------------------------------------------------------------------------
	fresh(game)
	game.mobile_mode = true
	var base_interval: float = game.profile.shot_interval(false)
	game.build.take("rapid")
	game.build.take("rapid")
	game._physics_process(1.0/60)
	check(game.shot_timer > 0.0 and game.shot_timer < base_interval * 0.75 + 0.02, "Rapid Fire shortens the gap between volleys")
	fresh(game)
	game.build.take("multishot")
	game._physics_process(1.0/60)
	var first_volley: int = game.bullets.size()
	for i in range(6): game._physics_process(1.0/60)
	check(first_volley == 1 and game.bullets.filter(func(x): return x.friendly).size() >= 2, "Multishot repeats each volley")
	game.mobile_mode = false
	fresh(game)
	game.build.take("spread")
	game.fire_volley(game.player)
	var angled: Array = game.bullets.filter(func(x): return x.get("spread", false))
	check(angled.size() == 2 and absf(angled[0].v.y) > 50.0 and angled.all(func(x): return is_equal_approx(float(x.damage), 0.5)), "Spread Shot adds angled shots, each at half a shot")
	fresh(game)
	game.build.take("twin")
	game.volley_count = 1
	game.fire_volley(game.player)
	var with_twin: int = game.bullets.size()
	game.bullets.clear()
	game.volley_count = 2
	game.fire_volley(game.player)
	check(with_twin == 2 and game.bullets.size() == 1, "Twin Cannons: a second cannon fires with every other volley")
	fresh(game)
	for i in range(3): game.build.take("crit")
	var crits := 0
	for i in range(200):
		game.bullets.clear()
		game.add_shot(Vector2(100, 300), Vector2(900, 0), {})
		if game.bullets[0].get("crit", false) and is_equal_approx(float(game.bullets[0].damage), 2.0 * game.profile.shot_damage()): crits += 1
	check(crits > 85 and crits < 130, "Critical Hits: about 54%% of shots deal double damage (%d/200)" % crits)
	fresh(game)
	game.build.take("pierce")
	var m1 = game.spawn("jelly", Vector2(600, 300))
	var m2 = game.spawn("jelly", Vector2(760, 300))
	m1.hp = 50
	m2.hp = 50
	game.add_shot(Vector2(540, 300), Vector2(900, 0), {})
	for i in range(30): game.update_bullets(1.0/60)
	check(m1.hp < 50 and m2.hp < 50, "Piercing Rounds pass through monsters")
	fresh(game)
	game.build.take("ricochet")
	var r1 = game.spawn("jelly", Vector2(600, 300))
	var r2 = game.spawn("jelly", Vector2(640, 520))
	r1.hp = 50
	r2.hp = 50
	game.add_shot(Vector2(540, 300), Vector2(900, 0), {})
	for i in range(40): game.update_bullets(1.0/60)
	check(r1.hp < 50 and (r2.hp < 50 or r2.dmg_frac > 0.6), "Ricochet bounces a shot on to another monster (at 70%)")
	fresh(game)
	game.build.take("burn")
	var burning = game.spawn("jelly", Vector2(600, 300))
	burning.hp = 50
	game.add_shot(Vector2(560, 300), Vector2(900, 0), {})
	for i in range(10): game.update_bullets(1.0/60)
	var after_hit: int = burning.hp
	for i in range(90): game.update_skills(1.0/60)
	check(burning.burn > 0.0 or after_hit - burning.hp >= 2, "Incendiary: hits keep burning (%d → %d)" % [after_hit, burning.hp])
	fresh(game)
	game.build.take("freeze")
	var cold = game.spawn("scout", Vector2(900, 300))
	var warm = game.spawn("scout", Vector2(900, 450))
	cold.hp = 50
	game.add_shot(Vector2(860, 300), Vector2(900, 0), {})
	for i in range(3): game.update_bullets(1.0/60)
	check(cold.chill > 0.0, "Cryo Rounds chill a monster")
	game.set_physics_process(false)
	var cx: float = cold.position.x
	var wx: float = warm.position.x
	for i in range(30):
		game.invincible = 99
		game._physics_process(1.0/60)
	check((cx - cold.position.x) < (wx - warm.position.x) * 0.7, "…and slow it down")
	fresh(game)
	game.build.take("chain")
	game.build.take("chain")
	var hub = game.spawn("jelly", Vector2(700, 300))
	var n1 = game.spawn("jelly", Vector2(760, 380))
	hub.hp = 999
	n1.hp = 999
	var zapped := false
	for i in range(40):
		game.add_shot(Vector2(660, 300), Vector2(900, 0), {})
		for k in range(4): game.update_bullets(1.0/60)
		game.apply_deferred_hits()
		if n1.hp < 999: zapped = true
	check(zapped, "Arc Lightning jumps to nearby monsters")
	fresh(game)
	game.build.take("orbiters")
	var orb: Vector2 = game.build.orbit_points(game.player)[0]
	game.bullets.append({"p": orb, "v": Vector2(-10, 0), "friendly": false, "damage": 1})
	var target = game.spawn("scout", orb)
	target.hp = 9
	game.update_skills(1.0/60)
	check(game.bullets.filter(func(x): return not x.friendly).is_empty() and target.hp < 9, "Orbiters swallow shots and hit monsters")
	fresh(game)
	game.build.take("wingman")
	game.shot_timer = 0.0
	game.set_physics_process(false)
	game.mobile_mode = true
	game._physics_process(1.0/60)
	check(game.bullets.filter(func(x): return x.get("wing", false)).size() == 1, "The Wingman fires with the ship")
	game.mobile_mode = false
	fresh(game)
	game.build.take("seekers")
	game.build.seeker_timer = 0.01
	game.update_skills(0.02)
	check(game.bullets.filter(func(x): return x.get("seeker", false)).size() == 1, "The Seeker Pod launches homing missiles")
	fresh(game)
	var hull: int = game.max_hull_hp()
	game.hull_hp = hull - 20
	game.build.pending = 0
	game.on_skill_picked("plating")
	check(game.max_hull_hp() == hull + 20 and game.hull_hp == hull, "Hull Plating: +20 max hull and a 20 repair")
	fresh(game)
	game.on_skill_picked("deflector")
	game.invincible = 0.0
	var lives: int = game.hull_hp
	game.damage_player()
	check(game.hull_hp == lives and not game.build.shield_ready, "The Deflector blocks a hit")
	game.build.tick(12.1)
	check(game.build.shield_ready, "…and recharges")
	fresh(game)
	game.on_skill_picked("repair")
	game.hull_hp = 40
	game.boss = game.spawn("boss", Vector2(1120, 360))
	game.boss.super_count = 1  # (its super attack has run)
	game.hurt_enemy(game.boss, game.boss.max_hp)
	check(game.hull_hp == 65, "The Repair Drone repairs 25 after a boss")
	fresh(game)
	check(not game.can_dash(), "The Kestrel cannot dash…")
	game.on_skill_picked("thrusters")
	game.dash()
	check(game.can_dash() and game.dash_time > 0.0, "…until it has Dash Thrusters")
	fresh(game)
	game.on_skill_picked("rockets")
	check(game.missiles == 3, "Rocket Rack: +3 missiles (sf109: on top of none)")
	game.fire_missile()
	check(int(game.bullets[0].damage) == 8, "Missile pack gives standard homing missiles")
	fresh(game)
	game.on_skill_picked("capacitor")
	check(game.laser == 1, "Laser Capacitor: +1 laser charge")
	# Supply cards refill inventory at its normal strength.
	fresh(game)
	game.state = "playing"
	game.on_skill_picked("shieldcell")
	check(game.shields == 1, "Shield Cell: +1 shield")
	game.raise_shield()
	check(game.armor_shield == game.SHIELD_HITS and game.shield_full == game.SHIELD_HITS, "The supplied shield blocks the usual hits")
	game.on_skill_picked("shieldcell")
	check(game.shields == 1 and game.shield_hits() == game.SHIELD_HITS, "A repeat card grants a fresh shield")
	game.shields = game.FLIGHT_SHIELD_CAP
	game.on_skill_picked("shieldcell")
	check(game.shields == game.FLIGHT_SHIELD_CAP and "shieldcell" in game.unavailable_supplies(), "A full shield hold excludes another supply card")
	check(is_equal_approx(game.bomb_radius(), game.BOMB_RADIUS), "A blast's normal reach…")
	game.on_skill_picked("bombbay")
	check(game.bombs == 1 and is_equal_approx(game.bomb_radius(), game.BOMB_RADIUS), "Blast bomb supplied at normal radius")
	game.on_skill_picked("bombbay")
	check(game.bombs == 2 and is_equal_approx(game.bomb_radius(), game.BOMB_RADIUS), "A repeat card grants another bomb")
	var far = game.spawn("scout", Vector2(700, 360))
	far.hp = 999
	game.bomb_burst(Vector2(700 - game.BOMB_RADIUS * 1.4 - far.radius, 360))
	check(game.enemies.has(far), "A repeat card does not extend the blast")
	game.on_skill_picked("cryocharge")
	check(game.ices == 1, "Cryo Charge: +1 ice bomb")
	game.ice_bomb()
	check(is_equal_approx(game.ice_time, game.ICE_TIME) and is_equal_approx(game.ice_full, game.ice_time), "An ice bomb keeps its normal duration")
	game.ice_time = 0.0
	game.on_skill_picked("cryocharge")
	check(is_equal_approx(game.ice_length(), game.ICE_TIME), "A repeat ice bomb is still standard")
	for id in Skills.SUPPLIES:
		check(not game.build.levels.has(id) and Skills.SKILLS[id].max == 0, "%s stays out of the passive list" % Skills.SKILLS[id].name)
	fresh(game)
	check(is_equal_approx(game.build.speed_mult(), 1.0), "Normal speed…")
	game.on_skill_picked("afterburner")
	check(game.build.speed_mult() > 1.05, "…Afterburner is faster")
	game.on_skill_picked("magnet")
	check(game.build.shard_mult() == 1.5, "The Salvage Rig adds half again to each sector's salvage")
	# --- runs reset, the autopilot picks, sectors toughen ----------------------------------
	game.start_game()
	check(game.build.picks_taken() == 0 and game.build.level == 1, "A new run starts with no skills")
	fresh(game)
	game.autopilot_on = true
	game.build.pending = 1
	for i in range(60): game._physics_process(1.0/60)
	check(not game.drafting and game.build.picks_taken() == 1, "The autopilot picks a card on its own")
	game.autopilot_on = false
	var mults: Array = game.BOSS_HP_MULT
	var mm: Array = game.MONSTER_HP_MULT
	check(mults[0] < mults[4] and mm[0] <= mm[4], "Later sectors' bosses and monsters are tougher")
	fresh(game)
	game.stage = 5
	var late = game.spawn("jelly", Vector2(900, 300))
	check(late.max_hp == int(round(5 * mm[4])), "A sector-5 Brood Jelly has %d HP" % late.max_hp)
	# --- balance (sf58) -------------------------------------------------------------------------
	# Volleys per second over 3 s, by build (the fire rate is exact, not rounded to whole frames).
	var volleys_per := func(levels: Dictionary) -> float:
		fresh(game)
		game.build.levels = levels
		game.mobile_mode = true
		game.player = Vector2(200, 360)
		var n := 0
		for i in range(180):
			var before: int = game.volley_count
			game._physics_process(1.0/60)
			n += game.volley_count - before
			game.bullets.clear()
		game.mobile_mode = false
		return n / 3.0
	var rate2: float = volleys_per.call({"rapid": 2})
	var rate3: float = volleys_per.call({"rapid": 3})
	check(rate3 > rate2 * 1.1, "Rapid Fire's third level fires faster than its second (%.1f vs %.1f volleys/s)" % [rate3, rate2])
	fresh(game)
	game.build.take("multishot")
	var extras := 0
	for n in range(1, 9): extras += game.build.extra_volleys(n)
	game.build.take("multishot")
	var extras2 := 0
	for n in range(1, 9): extras2 += game.build.extra_volleys(n)
	check(extras == 4 and extras2 == 8, "Multishot repeats every other volley, then every volley")
	fresh(game)
	game.build.take("afterburner")
	check(is_equal_approx(game.build.speed_mult(), 1.15), "Afterburner: 15% faster")
	fresh(game)
	game.apply_power("stealth")
	check(game.stealth == 5.0, "Stealth lasts 5 s")
	fresh(game)
	game.build.take("freeze")
	game.player = Vector2(300, 360)
	game.bullets.clear()
	game.add_bullet({"p": Vector2(380, 360), "v": Vector2(-200, 0), "friendly": false, "damage": 1})
	game.add_bullet({"p": Vector2(900, 360), "v": Vector2(-200, 0), "friendly": false, "damage": 1})
	game.update_bullets(0.1)
	var near_moved: float = 380.0 - game.bullets[0].p.x
	var far_moved: float = 900.0 - game.bullets[1].p.x
	check(absf(near_moved - 14.0) < 0.5 and absf(far_moved - 20.0) < 0.5, "Cryo Rounds: monster shots near the ship fly 30%% slower (%.1f vs %.1f px)" % [near_moved, far_moved])
	# --- sf69: extra projectiles deal a share of a shot, and damage adds up in fractions -------------
	var T = load("res://scripts/tuning.gd")
	fresh(game)
	game.build.levels = {"twin": 1}
	game.volley_count = 1
	game.fire_volley(game.player)
	var dmg: Array = game.bullets.map(func(x): return float(x.damage))
	check(dmg.size() == 2 and dmg.has(1.0) and dmg.has(T.TWIN_SKILL_SHARE), "Twin Cannons' second cannon deals %.0f%% of a shot" % (T.TWIN_SKILL_SHARE * 100))
	game.bullets.clear()
	game.upgrade = 5.0
	game.fire_volley(game.player)
	dmg = game.bullets.map(func(x): return float(x.damage))
	check(dmg.size() == 3 and dmg.has(T.TWIN_PICKUP_SHARE), "TWIN FIRE with Twin Cannons: a third stream (%s)" % str(dmg))
	game.bullets.clear()
	game.build.levels = {}
	game.volley_count = 2
	game.fire_volley(game.player)
	dmg = game.bullets.map(func(x): return float(x.damage))
	check(dmg.size() == 2 and dmg.has(T.TWIN_PICKUP_SHARE), "TWIN FIRE alone: a second stream on every volley")
	game.upgrade = 0.0
	fresh(game)
	game.fire_all(T.MULTI_SHARE)
	check(game.bullets.size() == 1 and is_equal_approx(float(game.bullets[0].damage), T.MULTI_SHARE), "Multishot's repeat volley deals %.0f%% of a volley" % (T.MULTI_SHARE * 100))
	game.bullets.clear()
	game.clones = 5.0
	game.fire_all(1.0)
	dmg = game.bullets.map(func(x): return float(x.damage))
	check(dmg.size() == 3 and dmg.count(T.CLONE_SHARE) == 2, "Clones copy the volley at %.0f%% each" % (T.CLONE_SHARE * 100))
	game.bullets.clear()
	game.missiles = 3
	game.fire_missile()
	check(game.bullets.size() == 1, "Clones fire no missiles of their own")
	game.bullets.clear()
	var lboss = game.spawn("boss", Vector2(1120, 360))
	game.boss = lboss
	game.boss_spawned = true
	for i in range(60 * 10):
		game.invincible = 99
		game.update_enemies(1.0/60)
		if lboss.boss_arrived(): break
	lboss.super_count = 1
	var mon = game.spawn("jelly", Vector2(700, game.player.y + 64.0))
	mon.position = Vector2(700, game.firing_positions()[2].y)
	mon.hp = 100
	var bhp: int = lboss.hp
	game.player.y = lboss.eye_position().y
	game.laser = 1
	game.activate_laser()
	check(bhp - lboss.hp == game.laser_damage(lboss), "A laser hits a boss once, from the ship's beam only (%d)" % (bhp - lboss.hp))
	check(100 - mon.hp == int(floor(40 * T.CLONE_SHARE * T.CHILL_VULN if mon.chill > 0.0 else 40 * T.CLONE_SHARE)), "A clone's beam hits a monster at %.0f%% (%d)" % [T.CLONE_SHARE * 100, 100 - mon.hp])
	game.clones = 0.0
	fresh(game)
	var frail = game.spawn("scout", Vector2(700, 300))
	frail.hp = 1
	game.hurt_enemy(frail, 0.4)
	game.hurt_enemy(frail, 0.4)
	var alive_after_two: bool = frail.hp == 1
	game.hurt_enemy(frail, 0.4)
	check(alive_after_two and not game.enemies.has(frail), "Fractional damage adds up: three 40% hits kill a 1-HP monster")
	# Arc Lightning: a chain through monsters, weaker each jump, never back to one it struck.
	fresh(game)
	game.build.levels = {"chain": 2}
	var row := []
	for i in range(5):
		var m = game.spawn("jelly", Vector2(600 + i * 120, 300))
		m.hp = 999
		row.append(m)
	var seen_ok := true
	var falls := true
	for trial in range(60):
		game.deferred_hits.clear()
		game.on_hit(row[0], {"damage": 1.0})
		var ids := {}
		var last_d := 99.0
		for h in game.deferred_hits:
			if ids.has(h[0].get_instance_id()) or h[0] == row[0]: seen_ok = false
			ids[h[0].get_instance_id()] = true
			if float(h[1]) > last_d + 0.0001: falls = false
			last_d = float(h[1])
		if game.deferred_hits.size() > 0: break
	check(game.deferred_hits.size() == 4 and seen_ok and falls, "Arc Lightning: a chain through 4 monsters, weaker each jump, each struck once (%d)" % game.deferred_hits.size())
	game.deferred_hits.clear()
	# Incendiary: capped stacks; more stacks burn harder.
	fresh(game)
	game.build.levels = {"burn": 1}
	var tough = game.spawn("jelly", Vector2(700, 300))
	tough.hp = 999
	for i in range(10): game.on_hit(tough, {"damage": 1.0})
	check(tough.burn_stacks == 4, "Incendiary: stacks cap at 4 (%d)" % tough.burn_stacks)
	game.build.levels = {"burn": 2}
	for i in range(10): game.on_hit(tough, {"damage": 1.0})
	check(tough.burn_stacks == 6, "…6 at level 2")
	var hp0: int = tough.hp
	for i in range(60): game.update_skills(1.0/60)
	# (Six stacks: 27% of the Kestrel's 6.7 damage a second, about 1.8 a second.)
	check(hp0 - tough.hp >= 1 and hp0 - tough.hp <= 3, "…six stacks burn 27%% of the ship's damage a second (%d in 1 s)" % (hp0 - tough.hp))
	# Cryo Rounds: chilled monsters take 20% more.
	fresh(game)
	var ice = game.spawn("jelly", Vector2(700, 300))
	ice.hp = 100
	ice.chill = 1.0
	game.hurt_enemy(ice, 10.0)
	check(ice.hp == 88, "Cryo Rounds: a chilled monster takes 20%% more (%d)" % (100 - ice.hp))
	# Point Defence (replaced Rear Gun).
	fresh(game)
	game.build.levels = {"turret": 1}
	game.player = Vector2(300, 360)
	game.add_bullet({"p": Vector2(380, 380), "v": Vector2(-200, 0), "friendly": false, "damage": 1})
	game.update_skills(1.0/60)
	check(game.bullets.filter(func(x): return not x.friendly).is_empty(), "Point Defence shoots down a shot near the ship")
	var foe = game.spawn("scout", Vector2(200, 250))
	foe.position = Vector2(200, 250)
	game.build.turret_timer = 0.0
	game.update_skills(1.0/60)
	var tshots: Array = game.bullets.filter(func(x): return x.get("turret", false))
	check(tshots.size() == 1 and (tshots[0].v as Vector2).x < 0.0 and is_equal_approx(float(tshots[0].damage), T.TURRET_SHARE), "…otherwise it turns and fires at the nearest monster, behind too")
	# Hull Plating softens big blows; the Deflector blocks any; the Repair Drone mends between fights.
	fresh(game)
	game.build.levels = {"plating": 1}
	var h0: int = game.hull_hp
	game.invincible = 0.0
	game.damage_player(game.HIT_NORMAL)
	var normal_cost: int = h0 - game.hull_hp
	h0 = game.hull_hp
	game.invincible = 0.0
	game.damage_player(game.HIT_LIGHT)
	check(normal_cost == 17 and h0 - game.hull_hp == 10, "Hull Plating: a normal hit costs 17, a light one still 10")
	fresh(game)
	game.build.levels = {"repair": 1}
	game.hull_hp = 20
	game.last_hurt = game.elapsed
	for i in range(60 * 5): game.update_skills(1.0/60)
	var early: int = game.hull_hp
	for i in range(60 * 40):
		game.elapsed += 1.0/60
		game.update_skills(1.0/60)
	check(early == 20 and game.hull_hp == int(game.max_hull_hp() * 0.6), "Repair Drone: after 6 s without a hit it mends the hull, up to 60%% (%d)" % game.hull_hp)
	# Salvage Rig: XP too.
	fresh(game)
	game.build.levels = {"magnet": 1}
	for i in range(4): game.build.add_xp(1)
	check(game.build.xp == 5, "Salvage Rig: +25%% XP (4 gems → %d XP)" % game.build.xp)
	# Offers: never a maxed skill; one offensive and one defensive card when both exist.
	fresh(game)
	game.build.levels = {"multishot": 2, "rapid": 3}
	var both := 0
	var bad := false
	for i in range(200):
		var o: Array = game.build.offer(game.rng, 3)
		if o.has("multishot") or o.has("rapid"): bad = true
		var off: bool = o.any(func(id): return Skills.SKILLS[id].kind in Skills.OFFENCE)
		var dfn: bool = o.any(func(id): return not Skills.SKILLS[id].kind in Skills.OFFENCE)
		if off and dfn: both += 1
	check(not bad and both == 200, "Skill offers: never a maxed skill, always one offensive and one defensive card")
	game.build.levels.clear()
	var cap_seen := false
	for i in range(200):
		if game.build.offer(game.rng, 3, {"unavailable": ["capacitor"]}).has("capacitor"): cap_seen = true
	check(not cap_seen, "…and no Laser Capacitor upgrade while the lasers are full")
	# --- sound ---------------------------------------------------------------------------------
	check(game.audio != null and game.audio.SFX.size() >= 18 and game.audio.MUSIC.size() >= 7, "Sound: %d effects, %d music tracks" % [game.audio.SFX.size(), game.audio.MUSIC.size()])
	game.audio.play("shoot")
	# (sf158) The ship's own weapons and ARMORY supplies have their new sounds; the old chiptune
	# ones stay off; rapid shots never take the voice of a longer sound.
	var au = game.audio
	var modern_ok := true
	for id in au.MODERN:
		if not au.SFX.has(id) or not au.LEVELS.has(id): modern_ok = false
	check(modern_ok, "Every new weapon and supply sound is loaded, with its level")
	fresh(game)
	au.mode = 1
	au.last.clear()
	game.state = "playing"
	game.missiles = 1
	game.fire_missile()
	game.laser = 1
	game.activate_laser()
	game.shields = 1
	game.raise_shield()
	game.bombs = 1
	game.blast_bomb()
	game.ices = 1
	game.ice_bomb()
	var heard := ["missile_launch", "laser_beam", "shield_up", "bomb_throw", "ice"].filter(func(id): return au.last.has(id))
	check(heard.size() == 5, "Missile, laser, shield, blast bomb and ice bomb each play their own sound (%s)" % ", ".join(heard))
	au.play("super_warn")
	check(not au.last.has("super_warn"), "Boss super warnings are silent")
	au.play("alarm")
	check(not au.last.has("alarm"), "…and the old chiptune sounds stay off")
	# (sf162) The Seeker Pod's missiles sound as they launch.
	game.build.levels["seekers"] = 1
	game.build.seeker_timer = 0.0
	au.last.erase("seeker")
	game._physics_process(1.0 / 60)
	check(au.last.has("seeker") and game.bullets.any(func(b): return b.get("seeker", false)), "Each Seeker Pod missile sounds as it launches (sf162)")
	game.build.levels.erase("seekers")
	# (sf172) The fusions sound: one forming, and each one's signature moment.
	game.build.levels = {"thrusters": 1}
	au.last.erase("pick")
	game.on_skill_picked("afterburner")
	check(au.last.has("fusion") and not au.last.has("pick"), "A pick that completes a fusion plays the fusion sound (sf172)")
	game.dash_cooldown = 0.0
	game.dash()
	check(au.last.has("comet"), "…COMET's dash has its own sound")
	game.reflect_pulse()
	check(au.last.has("reflect"), "…REFLECTOR's pulse too")
	game.wildfire_queue.append(game.player + Vector2(300, 0))
	game.wildfire_bursts()
	check(au.last.has("wildfire"), "…and WILDFIRE's burst")
	game.build.levels = {"orbiters": 1, "chain": 1}
	var tz = game.spawn("scout", game.player + Vector2(220, 0))
	game.build.tesla_timer = 0.0
	game.update_tesla(1.0 / 60)
	check(au.last.has("tesla"), "…and the TESLA RING's arc")
	game.remove_enemy(tz)
	# (sf173) Arc Lightning's leap has its shock.
	game.build.levels = {"chain": 2}
	var c1 = game.spawn("scout", Vector2(600, 360))
	var c2 = game.spawn("scout", Vector2(660, 360))
	au.last.erase("shock")
	var leapt := false
	for i in range(60):
		au.clock += 0.2
		game.on_hit(c1, {"damage": 1.0, "p": c1.position})
		if au.last.has("shock"):
			leapt = true
			break
	check(leapt, "Arc Lightning's leap plays its shock (sf173)")
	game.remove_enemy(c1)
	game.remove_enemy(c2)
	game.build.levels = {}
	au.play("shot")
	check(not au.last.has("shot"), "…and firing makes no sound (sf159)")
	au.play("shot_hit")
	check(not au.last.has("shot_hit"), "…nor do bullets hitting monsters (sf175)")
	for i in range(30):
		au.clock += 0.1
		au.play("shot")
		au.play("shot_hit")
	var laser_kept := false
	for v in au.voices:
		if v.stream == au.SFX["laser_beam"]: laser_kept = true
	check(laser_kept, "…a volley of shots and hits never takes the laser's voice")
	# (Stopped here, so no playback still holds a sound when the test quits.)
	for v in au.voices + au.rapid_voices:
		v.stop()
		v.stream = null
	for f in range(3): await process_frame
	au.mode = 2
	fresh(game)
	game._physics_process(1.0/60)
	check(game.audio.track == "khepri", "The Hive plays Khepri's track")
	game.boss = game.spawn("boss", Vector2(1120, 360))
	game._physics_process(1.0/60)
	check(game.audio.track == "khepri-boss", "…its boss track once a boss arrives (sf160)")
	game.state = "title"
	game._physics_process(1.0/60)
	check(game.audio.track == "khepri", "…and the chosen world's track on the title screen")
	var loops_ok := true
	for k in game.audio.MUSIC:
		var st = game.audio.MUSIC[k]
		if not st.loop or st.loop_offset <= 0.0 or st.loop_offset >= st.get_length(): loops_ok = false
		if not game.audio.MUSIC.has(k.trim_suffix("-boss")) or not game.audio.MUSIC.has(k.trim_suffix("-boss") + "-boss"): loops_ok = false
	for w in game.WORLD_MUSIC:
		if not game.audio.MUSIC.has(w): loops_ok = false
	check(loops_ok, "Every planet has a region and a boss track, each looping after its intro (sf160)")
	game.queue_free()
	await process_frame
	print("Skill checks finished: %d failures" % failures)
	quit(failures)

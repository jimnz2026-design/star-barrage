extends SceneTree
## World 18 (The Glass Sea, sf130): its creatures and the Pyre Djinn (the entrance; its ruby heart
## (open all fight; shut for its super); RETURN FIRE: its fire orbs (marked, following then locking),
## shot back home to its heart (a blow, then it reels: double damage), swatted back again from
## sector 2 (a rally), two at once from sector 3, bursting on a ship that does not return them; the
## scimitar's bands; the cinders; the geysers; THREE WISHES (only its own wishes, sent home, hurt
## it); the autopilot lining up on its orbs; the Inferno Djinn).
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func check_wish_crossing() -> void:
	for sector in range(1, 6):
		var rig = preload("res://scripts/djinn_rig.gd").new()
		rig.configure(sector)
		rig.ship = Vector2(-780, -170)
		rig.throw_orb(Vector2(-140, -170), rig.ship, true)
		var wish: Dictionary = rig.orbs[0]
		rig.ship.y = 235
		var visible_gold_frames := 0
		for frame in 240:
			rig.update_orbs(1.0 / 60.0)
			if wish.p.x < rig.left_x + rig.WISH_R: break
			if rig.ripe(wish): visible_gold_frames += 1
		check(visible_gold_frames >= 30, "Sector %d: a wish crossing a vacated lane shows solid gold on screen for at least half a second (%d frames)" % [sector, visible_gold_frames])
		check(rig.parry(wish.p - Vector2(10, 0), wish.p) and wish.state == "back" and not wish.dead, "Sector %d: that gold wish can still be returned from the vacated lane" % sector)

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
	var b = game.spawn("boss", Vector2(1420, 318))
	game.boss = b
	game.boss_spawned = true
	for i in range(60 * 6):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if b.djinn.phase == "idle": break
	game.bullets.clear()
	b.super_wait = 999.0
	return b
## Makes `attack` its next attack.
func set_next(b, attack: String) -> void:
	var rig = b.djinn
	rig.begin("idle")
	rig.timer = 0.0
	for i in range(12):
		rig.attack_index = i
		var pick: String = rig.next_attack()
		rig.attack_index = i
		if pick == attack: break
## Runs frames with the ship held at `at` (if given); `each` returns true to stop. With `shooting`,
## the ship fires straight ahead every few frames (as a pilot holding fire does).
func run(game, b, frames: int, each: Callable, at: Vector2 = Vector2.INF, shooting: bool = false, keep_hp: bool = true) -> void:
	for f in range(frames):
		game.invincible = 999
		if keep_hp: b.hp = b.max_hp
		if at != Vector2.INF: game.player = at
		if shooting and f % 4 == 0: game.fire(game.player + Vector2(30, 0), Vector2(900, 0), true)
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if each.call(f): break
func settle(game, b) -> int:
	var rig = b.djinn
	rig.begin("idle")
	rig.timer = -99.0
	for i in range(60): game.update_enemies(1.0/60)
	b.hp = b.max_hp
	return shoot_at(game, b, b.eye_position(), 6.0)
## Starts THREE WISHES (its super): one step with a long wait first, so its super clock is armed.
func start_wishes(game, b) -> void:
	b.super_wait = 999.0
	game.update_enemies(1.0/60)
	b.super_wait = 0.0
	b.super_count = 1

func run_checks() -> void:
	check_wish_crossing()
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(17)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 18 and game.backdrop.world == 18, "World select reaches World 18, The Glass Sea")
	game._input(right)
	check(game.world == 1, "…and wraps back to World 1")
	game.set_world(18)
	game.start_game()
	check(game.monster("scout") == "flamescarab" and game.monster("jelly") == "lampwisp" and game.monster("sentry") == "kilnbeast", "Glass Sea roles: Ember scarab, Lamp wisp, Kiln beast")
	check(game.stage_name(1) == "SLAG SHORE" and game.stage_name(5) == "THE DJINN'S LAMP", "Glass Sea sectors are named")
	var planet: Dictionary = game.StarMapData.PLANETS[4]
	check(planet.id == "pyrrha" and int(planet.regions[2].world) == 18, "It is Pyrrha's third region on the star map")
	check(game.barrage_guests(18) == [7, 10] and game.barrage_guests(7).has(18), "Pyrrha: worlds 7, 10 and 18 join each other's swarms")
	var all_three := true
	for p in game.StarMapData.PLANETS:
		if p.regions.filter(func(r): return int(r.world) > 0).size() != 3: all_three = false
	check(all_three, "Every planet now has three worlds (three bosses)")
	# --- Creatures.
	game.player = Vector2(300, 420)
	game.bullets.clear()
	var sc = game.spawn("flamescarab", Vector2(1000, 300))
	var glowed := false
	var darts := 0
	for i in range(200):
		game.update_enemies(1.0/60)
		if sc.windup > 0.0 and game.bullets.is_empty(): glowed = true
		darts = game.bullets.filter(func(b): return b.get("firedart", false)).size()
		if darts > 0: break
	check(glowed and darts == 1, "Ember scarabs' horns glow first (a tell), then they spit one fire dart")
	var dt: Dictionary = game.bullets.filter(func(b): return b.get("firedart", false))[0] if darts > 0 else {}
	check(not dt.is_empty() and (dt.v as Vector2).normalized().dot((Vector2(300, 420) - (dt.p as Vector2)).normalized()) > 0.8 and (dt.v as Vector2).length() > 450.0, "…fast, at the ship")
	game.bullets.clear()
	game.remove_enemy(sc)
	game.player = Vector2(300, 300)
	var lw = game.spawn("lampwisp", Vector2(1000, 300))
	lw.cooldown = 0.0
	game.update_enemies(1.0/60)
	check(lw.windup > 0.0 and game.bullets.is_empty(), "A Lamp wisp's flame flares first (a tell)")
	for i in range(60): game.update_enemies(1.0/60)
	var orbs: Array = game.bullets.filter(func(b): return b.get("pyreorb", false))
	check(orbs.size() == 1 and not orbs[0].friendly and (orbs[0].v as Vector2).normalized().dot((game.player - (orbs[0].p as Vector2)).normalized()) > 0.95, "…then lobs a fire orb at the ship")
	# Shoot it: it flies back (friendly) and hurts the wisp.
	var wisp_hp: int = lw.hp
	var sent := false
	for i in range(240):
		if i % 4 == 0: game.fire(Vector2(game.player.x + 30, (orbs[0].p as Vector2).y if orbs.size() > 0 else 300.0), Vector2(900, 0), true)
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if orbs.size() > 0 and orbs[0].friendly: sent = true
		if not is_instance_valid(lw) or lw.hp < wisp_hp: break
	check(sent, "A shot sends the wisp's orb back, gold (a friendly shot)")
	check(not is_instance_valid(lw) or lw.hp < wisp_hp or not game.enemies.has(lw), "…and it scorches the wisp")
	game.bullets.clear()
	game.player = Vector2(300, 420)
	var kb = game.spawn("kilnbeast", Vector2(1000, 300))
	check(kb.position.y > 560.0, "Kiln beasts plod along the glass crust")
	kb.cooldown = 0.0
	for i in range(50): game.update_enemies(1.0/60)
	var glob: Array = game.bullets.filter(func(b): return b.get("glassglob", false))
	check(glob.size() == 1 and glob[0].has("g"), "A Kiln beast's mouth glows, then it lobs a glob of molten glass")
	var land := false
	for i in range(80):
		game.update_bullets(1.0/60)
		for s in glob:
			if (s.p as Vector2).distance_to(game.player) < 60.0: land = true
	check(land, "…in an arc onto the ship")
	game.start_game()
	game.force_drops = true
	game.hurt_enemy(game.spawn("lampwisp", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("kilnbeast", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("flamescarab", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Lamp wisps and Kiln beasts drop power-ups; scarabs add shards to the salvage tally")
	# --- The Pyre Djinn: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 318))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.djinn
	check(boss.species == "djinn" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[17]) and game.boss_name() == "PYRE DJINN", "The boss is the Pyre Djinn (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.lamp_slide() > 300.0 and rig.emerged() == 0.0, "Entrance: its lamp drifts in, the djinn not yet risen")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var smoke := false
	for i in range(60 * 6):
		if not rig.active(): game.player = boss.position + rig.heart_point()
		game.update_enemies(1.0/60)
		if not rig.active() and game.hull_hp != hull: harmless = false
		if rig.events.has("smoke"): smoke = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: flying into it does no damage")
	check(smoke and rig.phase == "idle" and rig.emerged() == 1.0 and rig.waist.distance_to(rig.rest()) < 8.0, "Entrance: smoke pours from the spout and it rises out of it")
	game.player = Vector2(300, 400)
	game.invincible = 999
	boss.super_wait = 999.0
	# --- The ruby heart: open all fight; shots elsewhere do no harm.
	check(boss.eye_position().distance_to(boss.position + rig.heart_point()) < 1.0, "Its weak point is its ruby heart")
	check(boss.weak_open() and shoot_at(game, boss, boss.eye_position(), 6.0) >= 1, "The heart is open from the start, and a shot on it hurts")
	var hps: int = boss.hp
	shoot_at(game, boss, boss.position + rig.body_xf() * Vector2(0, -150), 6.0)
	shoot_at(game, boss, boss.position + rig.body_xf() * Vector2(-60, 50), 6.0)
	check(boss.hp == hps, "Shots on its head and body do no harm")
	check(rig.body_hit(rig.heart_point(), 0.0) and rig.body_hit(rig.eye_point(0), 0.0) and not rig.body_hit(rig.heart_point() + Vector2(-240, 120), 0.0), "Its body hurts to touch; the air beside it does not")
	# --- Orb: it swells on its palm while its line follows the ship, then locks; it is hurled at
	# the ship; a ship that does not shoot it takes the hit.
	game.player = Vector2(360, 260)
	set_next(boss, "orb")
	var ob := {"followed": false, "locked": true, "lock": Vector2.INF, "thrown": false, "at_ship": false, "a0": Vector2.ZERO, "hit": false, "last": Vector2.INF}
	game.hull_hp = game.max_hull_hp()
	run(game, boss, 60 * 6, func(f):
		if rig.phase == "orb_tell":
			if rig.timer > 0.1 and ob.a0 == Vector2.ZERO:
				ob.a0 = rig.aim
				game.player = Vector2(360, 420)
			if rig.timer > rig.orb_tell() - rig.ORB_LOCK - 0.05 and rig.aim.distance_to(ob.a0) > 60.0: ob.followed = true
			if rig.timer > rig.orb_tell() - rig.ORB_LOCK + 0.02:
				if ob.lock == Vector2.INF: ob.lock = rig.aim
				elif rig.aim.distance_to(ob.lock) > 0.5: ob.locked = false
		if rig.events.has("throw"):
			ob.thrown = true
			var o: Dictionary = rig.orbs[0]
			ob.at_ship = Vector2(o.v).normalized().dot((ob.lock - Vector2(o.p)).normalized()) > 0.99
		# (It bursts on the ship: gone, last seen on top of it.)
		if not rig.orbs.is_empty(): ob.last = Vector2(rig.orbs[0].p)
		elif ob.thrown: ob.hit = ob.last.distance_to(game.player - boss.position) < rig.ORB_R + 40.0
		return ob.thrown and rig.orbs.is_empty(), Vector2.INF, false)
	check(ob.followed and ob.locked, "Orb: its line follows the ship, then locks")
	check(ob.thrown and ob.at_ship, "Orb: it hurls the orb down the locked line")
	check(ob.hit and rig.orbs.is_empty(), "Orb: one the ship does not shoot back bursts on it")
	# Return fire: shot, it flies home gold, strikes its heart (a blow of RETURN_FRAC of its health)
	# and it reels (double damage).
	game.player = Vector2(360, 300)
	game.invincible = 999
	set_next(boss, "orb")
	boss.hp = boss.max_hp
	var rf := {"parried": false, "home": false, "struck": false, "dmg": 0, "hp0": boss.max_hp}
	run(game, boss, 60 * 6, func(f):
		if rig.events.has("parry"): rf.parried = true
		for o in rig.orbs:
			if o.state == "back" and Vector2(o.v).normalized().dot((rig.heart_point() - Vector2(o.p)).normalized()) > 0.9: rf.home = true
		if rig.events.has("struck"):
			rf.struck = true
			return false
		if rf.struck:
			rf.dmg = rf.hp0 - boss.hp
			return true
		return false, Vector2(360, 300), true, false)
	var blow := int(ceil(boss.max_hp * rig.RETURN_FRAC[0]))
	check(rf.parried and rf.home, "Return fire: a shot that meets its orb sends it home, to its heart")
	check(rf.struck and rf.dmg >= blow, "Return fire: it strikes its heart for %d (at least %d)" % [rf.dmg, blow])
	check(rig.dazed(), "Return fire: it reels, scorched by its own fire")
	boss.hp = boss.max_hp
	var reel: int = shoot_at(game, boss, boss.eye_position(), 6.0)
	rig.scorch = 0.0
	boss.hp = boss.max_hp
	var single: int = shoot_at(game, boss, boss.eye_position(), 6.0)
	check(reel == 2 * single and single >= 1, "…and takes double damage while it reels (%d vs %d)" % [reel, single])
	game.remove_enemy(boss)
	# --- Sector 2: a returned orb is swatted back once, faster; returned again, it strikes.
	boss = fresh_boss(game, 2)
	rig = boss.djinn
	game.player = Vector2(360, 300)
	set_next(boss, "orb")
	var ra := {"parries": 0, "swats": 0, "struck": false, "faster": false, "v0": 0.0}
	run(game, boss, 60 * 9, func(f):
		if rig.events.has("throw"): ra.v0 = Vector2(rig.orbs[0].v).length()
		if rig.events.has("parry"): ra.parries += 1
		if rig.events.has("swat"):
			ra.swats += 1
			ra.faster = Vector2(rig.orbs[0].v).length() > ra.v0 * 1.2
		if rig.events.has("struck"): ra.struck = true
		return ra.struck, Vector2(360, 300), true)
	check(ra.swats == 1 and ra.faster, "Sector 2: it swats the returned orb back once, faster (a rally)")
	check(ra.parries == 2 and ra.struck, "…returned again, it strikes home")
	# --- Cinders (sector 2): a spiral of embers pours from its heart; they hurt.
	game.player = Vector2(360, 300)
	set_next(boss, "cinders")
	var ci := {"n": 0, "hurt": false}
	run(game, boss, 60 * 3, func(f):
		ci.n = maxi(ci.n, rig.cinders.size())
		for c in rig.cinders:
			if rig.hurts(Vector2(c.p), 0.0) and not rig.body_hit(Vector2(c.p), 0.0): ci.hurt = true
		return rig.phase == "recover", Vector2(360, 300))
	check(ci.n >= rig.CINDERS and ci.hurt, "Cinders: a spiral of embers pours from its heart, and hurts")
	game.remove_enemy(boss)
	# --- Sector 3: two orbs, one from each hand; scimitar with a second band; geysers.
	boss = fresh_boss(game, 3)
	rig = boss.djinn
	game.player = Vector2(360, 300)
	set_next(boss, "orb")
	var two := {"throws": 0}
	run(game, boss, 60 * 3, func(f):
		if rig.events.has("throw"): two.throws += 1
		return rig.phase == "recover", Vector2(360, 300))
	check(two.throws == 2, "From sector 3 it hurls two orbs, one from each hand")
	rig.orbs.clear()
	game.player = Vector2(360, 260)
	set_next(boss, "scimitar")
	var sm := {"bands": 0, "followed": false, "y0": INF, "first_burns": false, "second_after": false, "safe": false, "sec_marked": false}
	run(game, boss, 60 * 4, func(f):
		sm.bands = maxi(sm.bands, rig.bands.size())
		if rig.phase == "slash_tell":
			if sm.y0 == INF and rig.timer > 0.1:
				sm.y0 = float(rig.bands[0].y)
				game.player = Vector2(360, 420)
			if absf(float(rig.bands[0].y) - sm.y0) > 60.0: sm.followed = true
		if rig.phase == "slash" and rig.bands.size() > 0:
			var lead: Array = rig.bands.filter(func(b): return bool(b.lead))
			var sec: Array = rig.bands.filter(func(b): return not bool(b.lead))
			if not lead.is_empty() and float(lead[0].t) >= 0.0:
				var y: float = lead[0].y
				if rig.hurts(Vector2(-500, y), 0.0): sm.first_burns = true
				if not rig.hurts(Vector2(-500, y + rig.BAND_HALF + 40.0 if y < 0.0 else y - rig.BAND_HALF - 40.0), 0.0) or not sec.is_empty(): sm.safe = true
				if not sec.is_empty() and float(sec[0].t) < 0.0: sm.sec_marked = true
			if not sec.is_empty() and float(sec[0].t) >= 0.0 and rig.hurts(Vector2(-500, float(sec[0].y)), 0.0): sm.second_after = true
		return rig.phase == "recover", Vector2.INF)
	check(sm.followed, "Scimitar: its band follows the ship, then locks")
	check(sm.first_burns, "Scimitar: it slashes the band with fire")
	check(sm.bands == 2 and sm.sec_marked and sm.second_after, "From sector 3 a second band, marked with the first, burns just after it")
	game.player = Vector2(360, 300)
	set_next(boss, "geysers")
	var gy := {"n": 0, "at_ship": false, "erupt": false}
	run(game, boss, 60 * 3, func(f):
		gy.n = maxi(gy.n, rig.geysers.size())
		for g in rig.geysers:
			if float(g.t) < 0.0 and Vector2(g.p).distance_to(game.player - boss.position) < 20.0: gy.at_ship = true
			if float(g.t) > 0.1 and rig.hurts(Vector2(g.p), 0.0): gy.erupt = true
		return rig.phase == "recover", Vector2(360, 300))
	check(gy.n == rig.GEYSERS and gy.at_ship and gy.erupt, "Geysers: %d rings, one at the ship; molten glass erupts there" % gy.n)
	game.remove_enemy(boss)
	# --- The autopilot lines up on an orb and shoots it back.
	boss = fresh_boss(game, 1)
	rig = boss.djinn
	game.autopilot_on = true
	game.player = Vector2(300, 520)
	set_next(boss, "orb")
	var ap := {"parried": false}
	for f in range(60 * 6):
		game.invincible = 999
		boss.hp = boss.max_hp
		game.player += game.autopilot.steer(game, 1.0/60) * game.profile.move_speed() / 60.0
		if f % 4 == 0: game.fire(game.player + Vector2(30, 0), Vector2(900, 0), true)
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if rig.events.has("parry"):
			ap.parried = true
			break
	game.autopilot_on = false
	check(ap.parried, "The autopilot lines up on its orb and shoots it back")
	game.remove_enemy(boss)
	# --- THREE WISHES: its heart turns to stone (shots do nothing); three wishes, swatted back;
	# only a wish sent home hurts it; a wish that reaches the ship hits hard.
	boss = fresh_boss(game, 1)
	rig = boss.djinn
	game.player = Vector2(320, 470)
	start_wishes(game, boss)
	boss.hp = boss.max_hp
	var tw := {"started": false, "shut": false, "shots_nothing": true, "wishes": 0, "struck": 0, "dmg": false, "ended": false, "swats": 0}
	for f in range(60 * 16):
		game.invincible = 999
		# (sf137) Below its heart, so its wishes come in at an angle and miss the stream; once a wish
		# is close enough (its ring blazing), it steps into its line and fires.
		game.player = Vector2(320, 470)
		var ripe_wish: Array = rig.orbs.filter(func(o): return bool(o.wish) and o.state == "out" and rig.ripe(o))
		if not ripe_wish.is_empty(): game.player = Vector2(320, boss.position.y + Vector2(ripe_wish[0].p).y)
		# (It holds its fire only while its stream would meet a wish still too far off.)
		var sy: float = game.player.y - boss.position.y
		var early: bool = rig.orbs.any(func(o): return bool(o.wish) and o.state == "out" and not rig.ripe(o) and absf(Vector2(o.p).y - sy) < float(o.r) + 24.0)
		if f % 4 == 0 and not early: game.fire(game.player + Vector2(30, 0), Vector2(900, 0), true)
		var hp0: int = boss.hp
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if boss.super_active: tw.started = true
		if boss.super_active and not boss.weak_open() and rig.stone > 0.9: tw.shut = true
		if rig.events.has("wish"): tw.wishes += 1
		if rig.events.has("swat"): tw.swats += 1
		if rig.events.has("struck"):
			tw.struck += 1
			if boss.hp < hp0: tw.dmg = true
		elif boss.super_active and rig.stone > 0.9 and boss.hp < hp0: tw.shots_nothing = false
		if tw.started and not boss.super_active:
			tw.ended = rig.wishes == 0 and rig.orbs.filter(func(o): return bool(o.wish)).is_empty()
			break
	check(tw.started and tw.shut, "THREE WISHES: its heart turns to stone (shut)")
	check(tw.wishes == 3, "THREE WISHES: it grants three wishes, great orbs hurled in turn")
	check(tw.shots_nothing, "THREE WISHES: shots on it do nothing")
	check(tw.swats >= 2 and tw.struck >= 2 and tw.dmg, "THREE WISHES: struck close to the ship, wishes are swatted back, but sent home they strike it, through its shield (%d swats, %d struck)" % [tw.swats, tw.struck])
	check(tw.ended, "THREE WISHES ends: its wishes are spent")
	game.remove_enemy(boss)
	boss = fresh_boss(game, 3)
	rig = boss.djinn
	game.player = Vector2(320, 300)
	start_wishes(game, boss)
	game.hull_hp = game.max_hull_hp()
	var hit := {"n": 0}
	for f in range(60 * 6):
		game.invincible = 0.0
		var h0: int = game.hull_hp
		game.player = Vector2(320, 300)
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if game.hull_hp < h0:
			hit.n = h0 - game.hull_hp
			break
	check(hit.n >= game.HIT_HEAVY, "THREE WISHES: a wish that reaches the ship hits hard (%d)" % hit.n)
	game.remove_enemy(boss)
	# (sf137) A wish struck too soon (far from the ship) shatters into cinders, a fan of them at the
	# ship, and is lost: it never reaches its heart.
	boss = fresh_boss(game, 3)
	rig = boss.djinn
	start_wishes(game, boss)
	boss.hp = boss.max_hp
	var sh := {"shattered": false, "fan": 0, "struck": false, "far": 0.0}
	for f in range(60 * 5):
		game.invincible = 999
		# Level with where the wish is thrown from: the stream meets it far out.
		game.player = Vector2(320, boss.position.y + rig.wish_point().y)
		if f % 3 == 0: game.fire(game.player + Vector2(30, 0), Vector2(900, 0), true)
		var n0: int = rig.cinders.size()
		var wish_far: Array = rig.orbs.filter(func(o): return bool(o.wish) and o.state == "out")
		if not wish_far.is_empty(): sh.far = Vector2(wish_far[0].p).distance_to(rig.ship)
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if rig.shattered > 0.3 and not sh.shattered:
			sh.shattered = true
			var toward := 0
			for c in rig.cinders.slice(n0):
				if Vector2(c.v).normalized().dot((rig.ship - Vector2(c.p)).normalized()) > 0.95: toward += 1
			sh.fan = toward
		if rig.events.has("struck"): sh.struck = true
		if sh.shattered and f > 60 * 2: break
	check(sh.shattered and sh.fan >= rig.SHATTER_FAN - 1 and not sh.struck, "THREE WISHES: a wish struck far from the ship shatters into cinders, a fan of them at the ship, and is lost (%d aimed at it)" % sh.fan)
	game.remove_enemy(boss)
	boss = fresh_boss(game, 5)
	check(game.boss_name() == "INFERNO DJINN", "Sector 5: the Inferno Djinn")
	check(boss.djinn.RALLIES[4] == 2, "In sector 5 it swats an orb back twice")
	game.remove_enemy(boss)
	check(game.backdrop.world == 18, "The Glass Sea backdrop is drawn")
	game.queue_free()
	await process_frame
	print("Pyre checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

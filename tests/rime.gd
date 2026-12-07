extends SceneTree
## World 17 (The Rime Forest, sf129): its creatures and the Glacial Strix (the entrance; its crystal
## heart (open all fight; shut for its super); COVER: the stare's ice walls (the ship must move into
## a wall's shadow; there it is safe, in the open it freezes) and the walls stopping feathers and
## icicles; the dive's marked path (following, then locking), the wall it shatters, its climb out of
## reach and its ruffled double damage; the icicles' columns; LONG NIGHT's three broken frost rings; the Elder Strix).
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
	var b = game.spawn("boss", Vector2(1420, 330))
	game.boss = b
	game.boss_spawned = true
	for i in range(60 * 6):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if b.strix.phase == "idle": break
	game.bullets.clear()
	b.super_wait = 999.0
	return b
## Makes `attack` its next attack and runs frames until `each` returns true (the ship held still
## unless `hold` is false).
func run_attack(game, b, attack: String, frames: int, each: Callable, hold: bool = true) -> void:
	var rig = b.strix
	rig.begin("idle")
	rig.timer = 0.0
	for i in range(12):
		rig.attack_index = i
		var pick: String = rig.next_attack()
		rig.attack_index = i
		if pick == attack: break
	var at: Vector2 = game.player
	for f in range(frames):
		game.invincible = 999
		b.hp = b.max_hp
		if hold: game.player = at
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if each.call(f): break
func settle(game, b) -> int:
	var rig = b.strix
	rig.begin("idle")
	rig.timer = -99.0
	for i in range(60): game.update_enemies(1.0/60)
	b.hp = b.max_hp
	return shoot_at(game, b, b.eye_position(), 6.0)
## Starts LONG NIGHT (its super): one step with a long wait first, so its super clock is armed.
func start_night(game, b) -> void:
	b.super_wait = 999.0
	game.update_enemies(1.0/60)
	b.super_wait = 0.0
	b.super_count = 1

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(16)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 17 and game.backdrop.world == 17, "World select reaches World 17, The Rime Forest")
	game._input(right)
	check(game.world == 18, "…and goes on to World 18")
	game.set_world(17)
	game.start_game()
	check(game.monster("scout") == "snowfinch" and game.monster("jelly") == "pinewisp" and game.monster("sentry") == "rimetortoise", "Rime Forest roles: Snow finch, Pine wisp, Rime tortoise")
	check(game.stage_name(1) == "FROSTFALL EDGE" and game.stage_name(5) == "STRIX'S ROOST", "Rime Forest sectors are named")
	var planet: Dictionary = game.StarMapData.PLANETS[5]
	check(planet.id == "boreas" and int(planet.regions[2].world) == 17, "It is Boreas's third region on the star map")
	check(game.barrage_guests(17) == [8, 12] and game.barrage_guests(8).has(17), "Boreas: worlds 8, 12 and 17 join each other's swarms")
	# --- Creatures.
	game.player = Vector2(300, 420)
	game.bullets.clear()
	var fi = game.spawn("snowfinch", Vector2(1000, 300))
	var puffed := false
	var needles := 0
	for i in range(200):
		game.update_enemies(1.0/60)
		if fi.windup > 0.0 and game.bullets.is_empty(): puffed = true
		needles = game.bullets.filter(func(b): return b.get("rimeneedle", false)).size()
		if needles > 0: break
	check(puffed and needles == 1, "Snow finches puff up first (a tell), then spit one frost needle")
	var nd: Dictionary = game.bullets.filter(func(b): return b.get("rimeneedle", false))[0] if needles > 0 else {}
	check(not nd.is_empty() and (nd.v as Vector2).normalized().dot((Vector2(300, 420) - (nd.p as Vector2)).normalized()) > 0.8 and (nd.v as Vector2).length() > 450.0, "…fast, at the ship")
	game.bullets.clear()
	var wi = game.spawn("pinewisp", Vector2(1000, 300))
	wi.cooldown = 0.0
	game.update_enemies(1.0/60)
	check(wi.windup > 0.0 and game.bullets.is_empty(), "A Pine wisp bristles first (a tell)")
	for i in range(50): game.update_enemies(1.0/60)
	var pines: Array = game.bullets.filter(func(b): return b.get("pineneedle", false))
	var mid_aim := false
	for b in pines:
		if (b.v as Vector2).normalized().dot((game.player - wi.position).normalized()) > 0.99: mid_aim = true
	check(pines.size() == 5 and mid_aim and game.enemies.has(wi), "…then sprays a fan of five pine needles at the ship, and keeps drifting")
	game.bullets.clear()
	game.player = Vector2(300, 420)
	var to = game.spawn("rimetortoise", Vector2(1000, 300))
	check(to.position.y > 560.0, "Rime tortoises plod along the snow")
	to.cooldown = 0.0
	for i in range(50): game.update_enemies(1.0/60)
	var chunk: Array = game.bullets.filter(func(b): return b.get("icechunk", false))
	check(chunk.size() == 1 and chunk[0].has("g"), "A Rime tortoise's crystals glow, then it lobs a chunk of ice")
	var land := false
	for i in range(80):
		game.update_bullets(1.0/60)
		for s in chunk:
			if (s.p as Vector2).distance_to(game.player) < 60.0: land = true
	check(land, "…in an arc onto the ship")
	game.start_game()
	game.force_drops = true
	game.hurt_enemy(game.spawn("pinewisp", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("rimetortoise", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("snowfinch", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Pine wisps and Rime tortoises drop power-ups; finches add shards to the salvage tally")
	# --- The Glacial Strix: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 330))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.strix
	var pose = boss.StrixRig.new()
	var beak := Vector2(-58, -74)
	var crest := Vector2(12, -172)
	pose.update_nod(0.42)
	var tucked: Vector2 = pose.pitch_point(beak, pose.forward_from_neck(beak))
	var tipped: Vector2 = pose.pitch_point(crest, pose.forward_from_neck(crest))
	check(pose.pitch_point(pose.NECK, pose.forward_from_neck(pose.NECK)).is_equal_approx(pose.NECK) and tucked.y > beak.y + 8 and tipped.x < crest.x - 12, "Nod: the beak dips and the crest tips forward around an anchored neck")
	pose.update_nod(0.85)
	check(pose.pitch_point(beak, pose.forward_from_neck(beak)).is_equal_approx(beak), "Nod: the head lifts back to its resting angle")
	check(boss.species == "strix" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[16]) and game.boss_name() == "GLACIAL STRIX", "The boss is the Glacial Strix (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.waist.x > 300.0 and rig.spread > 0.9, "Entrance: it glides in from the right on spread wings")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var eyes := false
	for i in range(60 * 6):
		if not rig.active(): game.player = boss.position + rig.heart_point()
		game.update_enemies(1.0/60)
		if not rig.active() and game.hull_hp != hull: harmless = false
		if rig.events.has("eyes"): eyes = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: flying into it does no damage")
	check(eyes and rig.phase == "idle" and rig.waist.distance_to(rig.rest()) < 6.0 and rig.spread < 0.2, "Entrance: it lands on its branch, folds its wings and opens its eyes")
	game.player = Vector2(300, 400)
	game.invincible = 999
	boss.super_wait = 999.0
	# --- The crystal heart: open all fight; shots elsewhere do no harm.
	check(boss.eye_position().distance_to(boss.position + rig.heart_point()) < 1.0, "Its weak point is its crystal heart")
	check(boss.weak_open() and shoot_at(game, boss, boss.eye_position(), 6.0) >= 1, "The heart is open from the start, and a shot on it hurts")
	var hps: int = boss.hp
	shoot_at(game, boss, boss.position + rig.body_xf() * Vector2(0, -150), 6.0)
	shoot_at(game, boss, boss.position + rig.body_xf() * Vector2(-60, 90), 6.0)
	check(boss.hp == hps, "Shots on its head and body do no harm")
	check(rig.body_hit(rig.heart_point(), 0.0) and rig.body_hit(rig.eye_point(0), 0.0) and not rig.body_hit(rig.heart_point() + Vector2(-220, 0), 0.0), "Its body hurts to touch; the air beside it does not")
	# --- Stare: walls form, never shading the ship's own spot; its eyes glow, the light floods in,
	# then its gaze freezes the open (the walls' shadows are safe); the walls crack.
	game.player = Vector2(380, 300)
	var sr := {"walls": 0, "ship_open": true, "safe_near": false, "open_hurts": false, "shadow_safe": false, "cracked": false, "tell": 0.0}
	run_attack(game, boss, "stare", 60 * 4, func(f):
		var ship: Vector2 = game.player - boss.position
		if rig.phase == "stare_tell":
			sr.tell = rig.timer
			if rig.timer < 0.05:
				sr.walls = rig.walls.size()
			if rig.timer > 0.4 and rig.timer < 0.45:
				if rig.in_wall_shadow(ship): sr.ship_open = false
				var cv: Vector2 = rig.cover_target(ship)
				if cv != Vector2.INF and cv.distance_to(ship) < rig.SAFE_FAR + 60.0: sr.safe_near = true
		if rig.phase == "stare" and rig.timer > 0.1 and rig.timer < 0.2:
			sr.open_hurts = rig.hurts(ship, 0.0)
			var cv2: Vector2 = rig.cover_target(ship)
			sr.shadow_safe = cv2 != Vector2.INF and not rig.hurts(cv2, 0.0)
		if rig.phase == "recover":
			sr.cracked = rig.walls.all(func(w): return int(w.hp) == rig.WALL_HP - 1)
		return rig.phase == "recover")
	check(sr.walls == rig.STARE_WALLS[0] and sr.ship_open, "Stare: %d ice walls form, none shading the ship's own spot" % sr.walls)
	check(sr.safe_near, "Stare: a wall's shadow lies within reach of the ship")
	check(absf(sr.tell - rig.STARE_TELL[0]) < 0.05, "Stare: its eyes glow and the light floods in for %.2f s first" % sr.tell)
	check(sr.open_hurts and sr.shadow_safe, "Stare: its gaze freezes the ship in the open; in a wall's shadow it is safe")
	check(sr.cracked, "Stare: the walls crack (a hit each)")
	# The autopilot hides: by the time it stares, it is in a shadow.
	game.autopilot_on = true
	var ap := {"hid": false}
	game.player = Vector2(380, 300)
	run_attack(game, boss, "stare", 60 * 4, func(f):
		game.player += game.autopilot.steer(game, 1.0/60) * game.profile.move_speed() / 60.0
		if rig.phase == "stare" and rig.timer > 0.05 and rig.timer < 0.1: ap.hid = rig.in_wall_shadow(game.player - boss.position)
		return rig.phase == "recover", false)
	game.autopilot_on = false
	check(ap.hid, "The autopilot hides in a wall's shadow before the stare")
	# --- Feathers: a fan at the ship; a wall stops them.
	game.player = Vector2(380, 300)
	var fe := {"n": 0, "aimed": false, "thunk": false}
	run_attack(game, boss, "feathers", 60 * 3, func(f):
		if rig.events.has("feathers"):
			fe.n = rig.feathers.size()
			for x in rig.feathers:
				if Vector2(x.v).normalized().dot((game.player - boss.position - Vector2(x.p)).normalized()) > 0.995: fe.aimed = true
			# A wall straight down the middle feather's path.
			var mid: Dictionary = rig.feathers[rig.feathers.size() / 2]
			rig.walls.append({"c": Vector2(mid.p) + Vector2(mid.v).normalized() * 160.0, "hp": rig.WALL_HP, "t": 1.0, "lit": 0.0})
		if rig.events.has("thunk"): fe.thunk = true
		return rig.phase == "recover")
	check(fe.n == rig.FEATHERS[0] and fe.aimed, "Feathers: it spreads its wings and throws a fan of %d ice feathers at the ship" % fe.n)
	check(fe.thunk, "Feathers: an ice wall stops them (and takes a hit)")
	# --- Dive: its path follows the ship, then locks; it swoops through the spot, shattering a wall
	# on its way; it climbs out of reach and sits ruffled (double damage).
	game.player = Vector2(400, 260)
	rig.walls.clear()
	var dv := {"followed": false, "locked": true, "lock_aim": Vector2.INF, "through": false, "shattered": false, "climb_safe": true, "ruffled": false, "dmg": 0, "a0": Vector2.ZERO}
	run_attack(game, boss, "dive", 60 * 5, func(f):
		if rig.phase == "dive_tell":
			if rig.timer > 0.1 and dv.a0 == Vector2.ZERO:
				dv.a0 = rig.dive_aim
				game.player = Vector2(400, 420)
			if rig.timer > rig.DIVE_TELL - rig.DIVE_LOCK - 0.05 and rig.dive_aim.distance_to(dv.a0) > 60.0: dv.followed = true
			if rig.timer > rig.DIVE_TELL - rig.DIVE_LOCK + 0.02:
				if dv.lock_aim == Vector2.INF:
					dv.lock_aim = rig.dive_aim
					# A wall on the path, just before the spot.
					rig.walls.append({"c": rig.dive_aim + (rig.waist - rig.dive_aim).normalized() * 120.0, "hp": rig.WALL_HP, "t": 1.0, "lit": 0.0})
				elif rig.dive_aim.distance_to(dv.lock_aim) > 0.5: dv.locked = false
		if rig.phase == "dive" and rig.waist.distance_to(dv.lock_aim) < 40.0: dv.through = true
		if rig.events.has("shatter"): dv.shattered = true
		if rig.phase == "climb" and rig.body_hit(rig.waist, 0.0): dv.climb_safe = false
		if rig.phase == "ruffled" and not dv.ruffled and rig.timer > 0.2:
			dv.ruffled = true
			boss.hp = boss.max_hp
			dv.dmg = shoot_at(game, boss, boss.eye_position(), 6.0)
		return rig.phase == "recover", false)
	check(dv.followed and dv.locked, "Dive: its path follows the ship, then locks")
	check(dv.through and dv.shattered, "Dive: it swoops through the locked spot, shattering the ice wall in its way")
	check(dv.climb_safe, "Dive: it climbs back high, out of reach")
	var single: int = settle(game, boss)
	check(dv.ruffled and dv.dmg == 2 * single and single >= 1, "Dive: ruffled on its branch after it, it takes double damage (%d vs %d)" % [dv.dmg, single])
	game.remove_enemy(boss)
	# --- Icicles (sector 3): columns marked (one at the ship), then icicles fall; a wall stops them.
	boss = fresh_boss(game, 3)
	rig = boss.strix
	rig.walls.clear()
	game.player = Vector2(420, 400)
	var ic := {"n": 0, "at_ship": false, "fell": false, "hurts": false, "blocked": false, "wall": {}}
	run_attack(game, boss, "icicles", 60 * 4, func(f):
		var ship: Vector2 = game.player - boss.position
		if rig.phase == "ice_tell":
			ic.n = rig.columns.size()
			for c in rig.columns:
				if absf(float(c.x) - ship.x) < rig.ICE_W * 0.5: ic.at_ship = true
			if ic.wall.is_empty() and rig.timer > rig.ICE_TELL - rig.ICE_LOCK + 0.02:
				# Block a different lane so the targeted talon can still hit the ship.
				var lane: Dictionary = rig.columns[0] if absf(float(rig.columns[0].x) - ship.x) > 80.0 else rig.columns[-1]
				ic.wall = {"c": Vector2(float(lane.x), 0.0), "hp": rig.WALL_HP, "t": 1.0, "lit": 0.0}
				rig.walls.append(ic.wall)
		for x in rig.icicles:
			if Vector2(x.p).y > ship.y - 40.0 and absf(Vector2(x.p).x - ship.x) < 20.0:
				ic.fell = true
				if rig.hurts(Vector2(x.p), 0.0): ic.hurts = true
			if not ic.wall.is_empty() and absf(Vector2(x.p).x - Vector2(ic.wall.c).x) < 5.0 and Vector2(x.p).y > Vector2(ic.wall.c).y + rig.WALL_HALF.y + 30.0: ic.blocked = false
		if not ic.wall.is_empty() and int(ic.wall.hp) < rig.WALL_HP: ic.blocked = true
		return rig.phase == "recover")
	check(ic.n == rig.ICE_COLUMNS and ic.at_ship, "Icicles: %d columns are marked, one at the ship" % ic.n)
	check(ic.fell and ic.hurts, "Icicles: they drop from the canopy down the columns, and hurt")
	check(ic.blocked, "Icicles: a wall stops the icicles above it")
	check(rig.next_attack() != "" and fresh_order(rig).has("icicles"), "From sector 3 it drops icicles")
	game.remove_enemy(boss)
	# The three hoots each lock one safe opening, with no lingering hazards from the old attack.
	boss = fresh_boss(game, 1)
	rig = boss.strix
	game.player = Vector2(300, 360)
	start_night(game, boss)
	var gates := {}
	var fired := 0
	var shielded := true
	var harmless_cues := true
	var solid := {}
	var safe := {}
	var stable := true
	var ended := false
	for i in range(60 * 16):
		boss.hp = boss.max_hp
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.hoot_index < 0:
			if not gates.is_empty() and not boss.super_active:
				ended = true
				break
			continue
		shielded = shielded and not boss.weak_open()
		if rig.events.has("hoot"): fired += 1
		var idx: int = rig.hoot_index
		if not gates.has(idx): gates[idx] = rig.gap_y
		stable = stable and is_equal_approx(gates[idx], rig.gap_y)
		if rig.hoot_age < rig.HOOT_TELL:
			harmless_cues = harmless_cues and not rig.ring_hits(rig.hoot_origin, 12.0)
		var radius: float = rig.ring_radius()
		if radius < 500.0 or radius > 900.0: continue
		for offset: float in [0.0, rig.gap_half() + 20.0]:
			var dy: float = rig.gap_y + offset - rig.hoot_origin.y
			var p: Vector2 = rig.hoot_origin + Vector2(-sqrt(radius * radius - dy * dy), dy)
			if offset == 0.0:
				safe[idx] = not rig.hurts(p, 12.0) and is_equal_approx(rig.cover_target(p).y, p.y)
			else: solid[idx] = rig.hurts(p, 12.0)
	check(gates.size() == 3 and fired == 3 and stable, "Long Night: three individually cued hoots, each opening stays put")
	check(shielded and harmless_cues and ended and boss.weak_open(), "Long Night: windups are harmless and the heart reopens afterward")
	check(solid.size() == 3 and not solid.values().has(false), "Every solid wavefront deals damage")
	check(safe.size() == 3 and not safe.values().has(false), "A ship fits through every marked opening without damage")
	game.remove_enemy(boss)
	boss = fresh_boss(game, 5)
	rig = boss.strix
	check(game.boss_name() == "ELDER STRIX", "Sector 5: the Elder Strix")
	check(fresh_order(rig) == ["stare", "icicles", "feathers", "dive"], "In sector 5 its icicles follow its stare")
	# (sf185, Jim: "the owl flew away and never came back") A super due mid-dive: the owl climbs
	# home once and lands (sf186: it finishes its dive first), and the super follows.
	rig.dive_aim = Vector2(-400, 100)
	rig.begin("dive_tell", 0.0)
	rig.timer = 99.0
	game.update_enemies(1.0/60)
	var high := 0.0
	var landed := false
	var supered := false
	boss.super_wait = 0.0
	for f in range(60 * 12):
		game.invincible = 999
		boss.hp = boss.max_hp
		game.update_enemies(1.0/60)
		high = minf(high, rig.waist.y)
		if rig.phase == "ruffled": landed = true
		if boss.super_active: supered = true
		if landed and supered: break
	check(landed and high > -400.0, "A super due mid-dive: the owl climbs home and lands (highest %d)" % int(high))
	check(supered, "...and its super follows")
	game.remove_enemy(boss)
	check(game.backdrop.world == 17, "The Rime Forest backdrop is drawn")
	game.queue_free()
	await process_frame
	print("Rime checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

## One round of its attacks (without disturbing its own order).
func fresh_order(rig) -> Array:
	var keep: int = rig.attack_index
	var out: Array = []
	var n := 4
	for i in range(n):
		rig.attack_index = i
		out.append(rig.next_attack())
	rig.attack_index = keep
	return out

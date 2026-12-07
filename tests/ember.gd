extends SceneTree
## World 10 (The Ember Sky): its creatures and the Phoenix (the comet entrance, the heart that
## shows only while its wings are spread, the feather volley, the marked dive and its fire trail,
## the rebirth, the breath cone, the pillars of fire, the nova's rings with their gaps, the Solar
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
		if b.phoenix.phase == "idle": break
	game.bullets.clear()
	return b
## Makes `attack` its next attack and runs frames until `each` returns true.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.phoenix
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
	for sector in range(1, 6):
		check_super_walls(sector)
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(9)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 10 and game.backdrop.world == 10, "World select reaches World 10, The Ember Sky")
	game._input(right)
	check(game.world == 11, "…then World 11")
	game.set_world(10)
	check_solar_entrance(game)
	check_super_damage(game)
	game.start_game()
	check(game.monster("scout") == "emberling" and game.monster("jelly") == "kite" and game.monster("sentry") == "drake", "Ember Sky roles: Emberling, Ash kite, Cinder drake")
	check(game.stage_name(1) == "ASH CLOUDS" and game.stage_name(5) == "PHOENIX NEST", "Ember Sky sectors are named")
	# --- Creatures.
	var em = game.spawn("emberling", Vector2(900, 300))
	for i in range(60): game.update_enemies(1.0/60)
	check(em.position.x < 800, "Emberlings swoop forward")
	game.bullets.clear()
	game.player = Vector2(300, 500)
	var kite = game.spawn("kite", Vector2(1000, 300))
	kite.cooldown = 0.0
	game.update_enemies(1.0/60)
	var cinders: Array = game.bullets.filter(func(b): return b.get("cinder", false))
	check(cinders.size() == 2, "An Ash kite throws two burning cinders")
	for ember in cinders:
		var flight: float = (game.player.x - ember.p.x) / ember.v.x
		var landing: Vector2 = ember.p + ember.v * flight + Vector2.DOWN * 0.5 * ember.g * flight * flight
		check(flight > 0.0 and landing.distance_to(game.player) < 40.0, "The cinder arc reaches the pilot's lane")
	game.bullets.clear()
	var drake = game.spawn("drake", Vector2(1000, 300))
	drake.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var balls: Array = game.bullets.filter(func(b): return b.get("fireball", false))
	check(balls.size() == 3, "A Cinder drake draws breath, then spits three fireballs")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("kite", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("drake", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("emberling", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Kites and drakes drop power-ups; emberlings add shards to the salvage tally")
	# --- The Phoenix: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.phoenix
	check(boss.species == "phoenix" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[9]) and game.boss_name() == "PHOENIX", "The boss is the Phoenix (100 base HP × the sector multiplier)")
	check(boss.view3d == null and boss.phoenix_art.rig == rig, "The painted Phoenix follows the combat rig without a 3D viewport")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.pos.y < -300.0, "Entrance: it comes in as a comet from high up")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var unfurled := false
	for i in range(60 * 12):
		if rig.phase == "enter": game.player = boss.position + rig.pos
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if rig.events.has("unfurl"): unfurled = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: flying into it does no damage")
	check(unfurled and rig.phase == "idle", "Entrance: it unfurls from the fire and screeches")
	game.player = Vector2(300, 400)
	game.invincible = 999
	# --- The heart.
	for i in range(30): game.update_enemies(1.0/60)
	check(rig.spread > 0.9 and rig.heart_open() and boss.weak_open(), "Its wings spread: its heart shows")
	var dmg := shoot_at(game, boss, boss.eye_position())
	check(dmg >= 1, "Its heart takes damage (%d)" % dmg)
	var body_at: Vector2 = boss.position + rig.point(Vector3(-28.0, 4.0, 0.0))
	check(rig.blocks(body_at - boss.position - Vector2(40, 0), body_at - boss.position), "Its burning body stops shots")
	check(shoot_at(game, boss, body_at, 4.0) == 0, "…without hurting it")
	# --- Volley: wings raised, then fans of burning feathers.
	var vo := {"raised": false, "waves": 0, "feathers": 0}
	run_attack(game, boss, "volley", 600, func(f):
		if rig.phase == "volley_tell" and rig.theta > 1.0: vo.raised = true
		if rig.events.has("volley"): vo.waves += 1
		vo.feathers = maxi(vo.feathers, game.bullets.filter(func(x): return x.get("feather", false)).size())
		return rig.phase == "recover")
	check(vo.raised, "Volley: it raises its wings first")
	check(vo.waves == 2 and vo.feathers >= 12, "Volley: two fans of burning feathers in sector 1 (%d feathers)" % vo.feathers)
	# --- Dive: the arc is marked, it follows it through the ship's spot, leaves fire, is reborn.
	game.bullets.clear()
	game.player = Vector2(300, 400)
	var dv := {"marked": 0, "path": PackedVector2Array(), "off": 0.0, "through": false, "closed": false, "fire": 0, "reborn": false, "fire_hurts": false}
	run_attack(game, boss, "dive", 900, func(f):
		if rig.phase == "dive_tell" and not rig.pending.is_empty():
			dv.marked += 1
			dv.path = rig.pending
		if rig.phase == "dive":
			var best := INF
			for q in dv.path: best = minf(best, rig.pos.distance_to(q))
			dv.off = maxf(dv.off, best)
			if rig.pos.distance_to(Vector2(300, 400) - boss.position) < 60.0: dv.through = true
			if rig.heart < 0.7: dv.closed = true
			dv.fire = maxi(dv.fire, rig.fire_trail.size())
			if not rig.fire_trail.is_empty() and rig.hurts(rig.fire_trail[0].p, 0.0): dv.fire_hurts = true
		if rig.phase == "reform": dv.reborn = true
		return rig.phase == "recover")
	check(dv.marked > 30, "Dive: its arc is marked before it dives")
	check(dv.off < 8.0 and dv.through, "Dive: it follows the marked arc (%.1f px at most off it) through the ship's spot" % dv.off)
	check(not dv.closed, "Dive: its heart stays open while it dives (open all fight)")
	check(dv.fire > 10 and dv.fire_hurts, "Dive: it leaves a burning trail")
	check(dv.reborn and rig.phase == "recover", "Dive: it is reborn from its flames at its perch")
	# --- Breath (sector 2): a marked cone, then fire along it.
	var b2 = fresh_boss(game, 2)
	var r2 = b2.phoenix
	game.player = Vector2(300, 300)
	var br := {"marked": false, "locked": Vector2.ZERO, "burns": false, "outside": true}
	run_attack(game, b2, "breath", 600, func(f):
		if r2.phase == "breath_tell":
			br.marked = true
			br.locked = r2.breath_dir
		if r2.phase == "breath":
			if r2.hurts(Vector2(300, 300) - b2.position, 0.0): br.burns = true
			if r2.hurts(Vector2(300, 620) - b2.position, 0.0): br.outside = false
		return r2.phase == "recover")
	check(br.marked, "Breath: the cone is marked first")
	check(br.burns, "Breath: fire along the marked cone, where the ship was")
	check(br.outside, "Breath: outside the cone is safe")
	# --- Pillars (sector 3): marked columns, then a second row in the gaps.
	var b3 = fresh_boss(game, 3)
	var r3 = b3.phoenix
	game.player = Vector2(400, 400)
	var pl := {"first": [], "second": [], "erupt": false, "marked_first": true}
	run_attack(game, b3, "pillars", 900, func(f):
		if r3.phase == "pillars" and pl.first.is_empty():
			for p in r3.pillars: pl.first.append(float(p.x))
		if pl.second.is_empty() and r3.pillar_wave <= 0.0 and r3.phase == "pillars":
			for p in r3.pillars:
				if not pl.first.has(float(p.x)): pl.second.append(float(p.x))
		for p in r3.pillars:
			if r3.pillar_live(p):
				pl.erupt = true
				if float(p.age) < r3.PILLAR_TELL: pl.marked_first = false
		return r3.phase == "recover")
	var covers := false
	for x in pl.first:
		if absf(x - (400.0 - 640.0)) < 1.0: covers = true
	check(pl.first.size() >= 3 and covers, "Pillars: a row of columns is marked, one at the ship")
	var gaps: bool = not pl.second.is_empty()
	for x in pl.second:
		for x1 in pl.first:
			if absf(x - x1) < 100.0: gaps = false
	check(gaps, "Pillars: the second row erupts in the gaps of the first")
	check(pl.erupt and pl.marked_first, "Pillars: each erupts only after its mark")
	# --- Sector 5: the Solar form and the nova.
	var b5 = fresh_boss(game, 5)
	var r5 = b5.phoenix
	check(game.boss_name() == "SOLAR PHOENIX" and r5.form == 1, "Sector 5: it becomes the SOLAR PHOENIX")
	game.player = Vector2(300, 360)
	var nv := {"rings": 0, "gap_safe": true, "ring_hurts": false}
	run_attack(game, b5, "nova", 900, func(f):
		nv.rings = maxi(nv.rings, r5.rings.size())
		for r in r5.rings:
			if float(r.age) < 0.2: continue
			var gp: Vector2 = r5.ring_c + Vector2.from_angle(float(r.gap)) * float(r.r)
			if r5.ring_hits(r, gp, 10.0): nv.gap_safe = false
			var solid: Vector2 = r5.ring_c + Vector2.from_angle(float(r.gap) + PI) * float(r.r)
			if r5.ring_hits(r, solid, 0.0): nv.ring_hurts = true
		return r5.phase == "recover")
	check(nv.rings == 3 and nv.ring_hurts, "Nova: three rings of fire burst out")
	check(nv.gap_safe, "Nova: each ring's gap is safe to fly through")
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[9]), "Sector 5: 220 base HP × the sector multiplier")
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 99999)
	check(game.state == "won" and game.profile.cleared.has(10), "Beating the SOLAR PHOENIX in sector 5 clears World 10")
	game.queue_free()
	quit(failures)

func check_solar_entrance(game) -> void:
	game.start_game()
	game.stage = 4
	game.next_stage()
	var phases: Array[String] = []
	var safe := true
	var whole_egg := false
	var copper := false
	var blue := false
	var hatch_count := 0
	var burning_egg_frames := 0
	for i in 600:
		game._physics_process(1.0 / 60.0)
		if not is_instance_valid(game.boss): continue
		var b = game.boss
		var rig = b.phoenix
		if phases.is_empty() or phases.back() != rig.phase: phases.append(rig.phase)
		if rig.phase == "idle": break
		copper = copper or (rig.phase == "arrival" and rig.shown == 1.0 and b.phoenix_art.painted_form == 0)
		whole_egg = whole_egg or (rig.phase == "incubate" and rig.shown == 0.0 and rig.shell_opacity() == 1.0)
		if rig.phase == "incubate" and b.phoenix_art.egg_fire.visible: burning_egg_frames += 1
		blue = blue or (rig.phase == "hatch" and rig.shown > 0.9 and b.phoenix_art.painted_form == 1)
		if rig.phase == "hatch": hatch_count += 1
		safe = safe and not b.boss_arrived() and not b.weak_open() and not rig.hurts(rig.pos, 12) and not b.super_active
	check(phases == ["arrival", "molt", "incubate", "hatch", "idle"], "Sector 5 plays the rebirth once, in order, through the campaign entrance")
	check(copper and whole_egg and blue and hatch_count >= 90, "Copper plumage folds around an opaque egg and blue plumage emerges over a full wingbeat")
	check(burning_egg_frames >= 165 and not game.boss.phoenix_art.egg_fire.visible, "The intact egg burns for at least 2.75 seconds, and its fire clears before combat")
	check(safe and game.boss.weak_open(), "The transformation is harmless and the heart opens for combat after hatching")

func check_super_damage(game) -> void:
	var b = fresh_boss(game, 1)
	game.player = b.position + b.phoenix.pos
	game.invincible = 0.0
	var full: int = game.hull_hp
	game.update_enemies(1.0/60)
	var ordinary: int = full - game.hull_hp
	game.start_super(b)
	game.invincible = 0.0
	game.player = Vector2(220, 580) if b.phoenix.wall.gap_y < 0.0 else Vector2(220, 140)
	var before: int = game.hull_hp
	for i in 300:
		game.update_enemies(1.0/60)
		if game.hull_hp < before: break
	var loss: int = before - game.hull_hp
	game.update_enemies(1.0/60)
	check(ordinary == game.HIT_NORMAL and loss == 36 and loss > game.HIT_HEAVY, "The base hull takes %d from normal contact and %d from Supernova fire" % [ordinary,loss])
	check(loss > 0 and before - game.hull_hp == loss, "The wall respects normal hit grace")

func check_super_walls(sector: int) -> void:
	var r = preload("res://scripts/phoenix_rig.gd").new()
	r.configure(sector)
	r.pose_in_view()
	r.super_nova()
	var lanes: Array[float] = []
	var charges := 0
	var wave_frames := 0
	var lane_safe := true
	var banks_hurt := true
	var fixed_lane := true
	var warned := true
	var earlier_speed := 0.0
	var earlier_gap := INF
	var crossings := 0
	var steered_y := -248.0
	var steered_safe := true
	var parked_hit := false
	var finished := false
	var lock_y: float = r.wall.gap_y
	for frame in 600:
		var before: String = r.phase
		if before == "super_fold":
			charges += 1
			fixed_lane = fixed_lane and is_equal_approx(lock_y, r.wall.gap_y)
		# Start at the edge and allow 0.3 s to react to each new cue. No dash or upgrades.
		if (before == "super_fold" and r.ptime >= 0.3) or before == "super_wave":
			steered_y = move_toward(steered_y, lock_y, 340.0 / 60.0)
		r.step(1.0 / 60.0, 0.25, Vector2(-370, 160 * sin(frame * 0.1)))
		if r.phase == "super_fold" and before != r.phase:
			lock_y = r.wall.gap_y
		if r.events.has("fire_wall"):
			lanes.append(r.wall.gap_y)
			warned = warned and charges / 60.0 >= r.wall.charge_time - 0.017
			warned = warned and r.wall.direction == (-1.0 if lanes.size() % 2 == 1 else 1.0)
			warned = warned and r.wall.speed > earlier_speed and r.wall.half_gap < earlier_gap
			earlier_speed = r.wall.speed
			earlier_gap = r.wall.half_gap
			charges = 0
		if r.phase == "super_wave" and r.ptime > 0.2:
			wave_frames += 1
			for sign_y in [-1.0, 1.0]:
				var safe_y: float = lock_y + sign_y * (r.wall.half_gap - 14.0)
				var hot_y: float = lock_y + sign_y * (r.wall.half_gap + 22.0)
				var safe := Vector2(r.wall.edge_x(safe_y) - r.wall.direction * 12, safe_y)
				var hot := Vector2(r.wall.edge_x(hot_y) - r.wall.direction * 12, hot_y)
				lane_safe = lane_safe and not r.wall.hits(safe, 12.0)
				banks_hurt = banks_hurt and r.hurts(hot, 0.0)
			for x in [-592.0, -370.0, 592.0]:
				steered_safe = steered_safe and not r.wall.hits(Vector2(x, steered_y), 12.0)
			if r.wall.hits(Vector2(592, 0), 12.0): parked_hit = true
			if absf(r.wall.edge_x(lock_y) + 370.0) < r.wall.speed / 120.0: crossings += 1
		if r.events.has("wall_clear"):
			finished = r.wall.cleared()
			break
	check(lanes.size() == (3 if sector >= 3 else 2) and crossings == lanes.size() and finished and wave_frames > 50, "Sector %d Supernova crosses the ship's line on every pass and finishes" % sector)
	check(fixed_lane and warned and (lanes.size() < 2 or absf(lanes[0] - lanes[1]) >= 145.0), "Sector %d warns and locks each distinct opening before the wingbeat" % sector)
	check(lane_safe and banks_hurt, "Sector %d leaves hull clearance at both edges and damages the ship in either burning bank" % sector)
	check(parked_hit and steered_safe, "Sector %d reaches a parked ship behind Phoenix and a reacting base ship can thread every pass" % sector)

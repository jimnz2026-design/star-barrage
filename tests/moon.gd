extends SceneTree
## World 3 (The Hollow Moon): its creatures, and THE ORRERY — rings turning in 3D around a moon-eye
## that can only be hurt when the gaps in the rings line up on the ship.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func step(game, seconds: float) -> void:
	for i in range(int(seconds*60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(3)
	game.start_game()
	check(game.world == 3 and game.backdrop.world == 3, "Moon selection reaches gameplay")
	check(game.monster("scout") == "moth" and game.monster("jelly") == "ray" and game.monster("sentry") == "geode", "Hollow Moon roles: Dust Moth, Tomb Ray, Geode Mortar")
	# Dust Moth flutters.
	var moth = game.spawn("moth", Vector2(900, 300))
	var ys: Array = []
	for i in range(60):
		game.update_enemies(1.0/60)
		ys.append(moth.position.y)
	check(moth.position.x < 900 and ys.max()-ys.min() > 20.0, "Dust Moth flutters forward on an erratic path")
	# Tomb Ray swoops at the ship.
	game.player = Vector2(300, 480)
	var ray = game.spawn("ray", Vector2(800, 250))
	var start_gap: float = ray.position.distance_to(game.player)
	var closest := start_gap
	for i in range(90):
		game.invincible = 999
		game.update_enemies(1.0/60)
		closest = minf(closest, ray.position.distance_to(game.player))
	check(ray.enraged and closest < start_gap-200.0, "Tomb Ray banks and swoops at the ship")
	# Geode Mortar opens up and fires three crystal shards.
	game.bullets.clear()
	var geode = game.spawn("geode", Vector2(900, 400))
	geode.cooldown = 0
	var widest := 0.0
	for i in range(40):
		game.update_enemies(1.0/60)
		widest = maxf(widest, geode.gape)
	var shards: Array = game.bullets.filter(func(b): return b.get("crystal", false))
	check(widest > 0.8 and shards.size() == 3, "Geode Mortar cracks open and fires three crystal shards")
	# Drops: medium monsters give power-ups, the moth gives coins.
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("ray", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("geode", Vector2(600, 400)), 99)
	game.hurt_enemy(game.spawn("moth", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Ray and Geode drop power-ups; the moth adds shards to the salvage tally")
	# --- The Orrery.
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 360)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	check(boss.species == "orrery" and boss.orrery != null and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[2]) and game.boss_name() == "ORRERY", "Sector 1 boss is the Orrery (100 HP)")
	var rig = boss.orrery
	check(rig.ring_count() == 2, "Sector 1: two rings")
	# Entrance: harmless; the rings fly in from wide and wind down, then the eye opens.
	game.invincible = 0
	var hull: int = game.hull_hp
	var wide: float = 0.0
	var eyes := false
	var harmless := true
	for i in range(int(rig.ENTER_TIME * 60) + 4):
		game.player = boss.position if rig.phase == "enter" else Vector2(260, 360)
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if i == 10: wide = rig.spread()
		if rig.events.has("eyes"): eyes = true
	check(wide > 2.0 and eyes and rig.phase == "idle" and harmless, "Entrance: the rings fly in from wide and lock together, the eye opens; flying into it does no harm")
	check(boss.boss_arrived() and absf(boss.position.x - boss.resting_x()) < 1.0, "The Orrery is in position")
	# It is a 3D machine: the rings turn in depth (blocks pass behind and in front of the eye).
	var faces: Array = rig.build_faces(rig, Color.WHITE, 1.0)
	var far: PackedInt32Array = faces[0][2]
	var near: PackedInt32Array = faces[1][2]
	check(far.size() > 0 and near.size() > 0, "Its rings are 3D: %d triangles behind the eye, %d in front" % [far.size() / 3, near.size() / 3])
	var t0: Vector2 = rig.tilts(0)
	var s0: float = rig.spins[0]
	rig.begin("idle", 9.0)
	step(game, 1.0)
	check(rig.spins[0] != s0 and rig.tilts(0) != t0, "Its rings spin and precess")
	# The eye is open all fight, rings in line or not.
	var hp: int = boss.hp
	game.bullets.clear()
	game.fire(boss.eye_position() - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(boss.hp < hp and rig.exposed() and boss.weak_open(), "Even with the rings out of line, the eye can be hurt (open all fight)")
	check(boss.body_hit(boss.eye_position(), boss.eye_position()) and not boss.body_hit(Vector2(300, 360), Vector2(300, 360)), "Touching the eye or the rings hurts; open space is safe")
	# Align: the gaps turn to face the ship, the eye comes to its height, a beam is marked down the
	# line and fires; then the eye stays open to be shot.
	game.player = Vector2(260, 250)
	rig.begin("idle", 99.0)
	rig.start("align")
	var laned := false
	var opened := false
	var lined := false
	for i in range(160):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if not game.core_lanes.is_empty(): laned = true
		if rig.exposed(): opened = true
		if rig.phase == "aligned" and absf(boss.eye_position().y - 250.0) < 30.0: lined = true
	check(laned and opened and lined, "Align: the gaps line up on the ship, the eye moves to its height, a beam fires down the line, the eye opens")
	rig.begin("aligned")
	for i in range(20): game.update_enemies(1.0/60)
	hp = boss.hp
	game.bullets.clear()
	game.fire(boss.eye_position() - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(rig.exposed() and boss.hp < hp, "While the gaps are lined up, shots to the eye hurt it")
	# Sling: a moonlet glows, then flies at the ship and curves after it.
	game.bullets.clear()
	game.core_lanes.clear()
	game.player = Vector2(260, 500)
	rig.begin("idle", 99.0)
	rig.start("sling")
	var told := false
	var watched := false
	var hp_sling: int = boss.hp
	for i in range(70):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.phase == "sling_tell": told = true
		if rig.eye_open > 0.9 and not watched:
			watched = true
			game.fire(boss.eye_position() - Vector2(30, 0), Vector2(900, 0), true)
			game.update_bullets(1.0/60)
			game.update_bullets(1.0/60)
	check(watched and boss.hp < hp_sling, "Its eye opens to watch the moonlet fly, and shots can hurt it then")
	var moons: Array = game.bullets.filter(func(b): return b.get("moonlet", false))
	check(told and moons.size() == rig.sling_count(), "Sling: a moonlet glows, then %d flies at the ship" % moons.size())
	var v0: Vector2 = moons[0].v
	game.player = Vector2(200, 150)
	for i in range(40): game.update_bullets(1.0/60)
	check(absf(moons[0].v.angle_to(v0)) > 0.1, "Sling: the moonlet curves after the ship")
	# Sector 3: the eclipse. (The crystal fault is no longer in its attacks.)
	game.bullets.clear()
	game.start_game()
	game.stage = 3
	var b3 = game.spawn("boss", Vector2(1420, 360))
	game.boss = b3
	var r3 = b3.orrery
	step(game, r3.ENTER_TIME + 0.1)
	var orders: Array = []
	for st in range(1, 6):
		var o3 = load("res://scripts/orrery_rig.gd").new()
		o3.configure(st)
		for i in range(6): orders.append(o3.next_attack())
	check(not orders.has("fault"), "The crystal fault is gone from its attacks in every sector")
	r3.begin("idle", 99.0)
	r3.start("eclipse")
	var darkest := 0.0
	var farthest := 0.0
	var ringed := false
	var opened_after := false
	for i in range(60 * 8):
		game.invincible = 999
		game.update_enemies(1.0/60)
		darkest = maxf(darkest, r3.dark)
		for m in range(r3.ring_count()): farthest = maxf(farthest, -r3.moonlet_point(m).x)
		if r3.orbit > 0.99:
			var on_edge := true
			for m in range(r3.ring_count()):
				if r3.moon_gone[m] > 0.0: continue
				if absf(r3.umbra_reach(r3.moonlet_point(m)) - r3.umbra_radius() * 1.02) > 4.0: on_edge = false
			if on_edge: ringed = true
		if r3.phase == "aligned" and r3.exposed(): opened_after = true
		if r3.phase == "idle": break
	check(darkest > 0.25 and darkest < 0.5 and ringed, "Eclipse: the sky only dims, and the moonlets ring the eclipse's edge")
	check(opened_after, "Eclipse: afterwards the rings line up and the eye opens")
	# The eclipse's shadow: it gathers on the ship (marked, harmless), then burns and creeps after it.
	r3.begin("idle", 99.0)
	game.player = Vector2(300, 400)
	game.update_enemies(1.0/60)
	r3.start("eclipse")
	var gathered_on_ship: bool = (game.boss.position + r3.umbra).distance_to(game.player) < 5.0
	var told_harmless := true
	var burned := false
	var hull_before: int = game.hull_hp
	var followed := false
	var outside_safe := true
	for i in range(60 * 8):
		game.invincible = 0
		var before: int = game.hull_hp
		var inside: bool = r3.umbra_hits(game.player - game.boss.position)
		game.update_enemies(1.0/60)
		if r3.phase == "eclipse_tell" and game.hull_hp < before: told_harmless = false
		if r3.phase == "eclipse" and inside and game.hull_hp < before: burned = true
		if burned and r3.phase == "eclipse":
			# Fly off and watch it creep after the ship; outside it nothing burns.
			game.player = Vector2(120, 170)
			game.invincible = 0
			game.hull_hp = 100
			var was: float = (game.boss.position + r3.umbra).distance_to(game.player)
			game.update_enemies(1.0/60)
			if (game.boss.position + r3.umbra).distance_to(game.player) < was: followed = true
			if not r3.umbra_hits(game.player - game.boss.position) and game.hull_hp < 100 and r3.orbit < 0.05: outside_safe = false
		if r3.phase == "idle": break
	check(gathered_on_ship, "Eclipse: its shadow gathers where the ship is")
	check(told_harmless, "…marked first, and harmless while it gathers")
	check(burned, "Eclipse: inside the eclipse the ship takes damage")
	check(followed and outside_safe, "Eclipse: it creeps after the ship; outside it is safe")
	check(r3.umbra_speed() < 200.0, "…slower than the ship flies (%.0f px/s)" % r3.umbra_speed())
	game.hull_hp = hull_before
	# Rings, order and HP by sector.
	var counts: Array = []
	for st in range(1, 6):
		var o = load("res://scripts/orrery_rig.gd").new()
		o.configure(st)
		counts.append(o.ring_count())
	check(counts == [2, 3, 4, 4, 5], "It gains rings by sector %s" % str(counts))
	var grand = load("res://scripts/orrery_rig.gd").new()
	grand.configure(5)
	var picks: Array = []
	for i in range(6): picks.append(grand.next_attack())
	check(picks.has("eclipse") and picks.has("align") and grand.sling_count() == 3, "Sector 5 (Grand Orrery): slings of three, alignments and eclipses")
	game.start_game()
	game.stage = 5
	var big = game.spawn("boss", Vector2(1420, 360))
	check(big.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[2]) and game.boss_name() == "GRAND ORRERY", "Sector 5: the Grand Orrery, 220 HP")
	game.remove_enemy(big)
	# GRAND ALIGNMENT (sf60): a fan of prism beams, marked first, sweeps across the screen.
	game.start_game()
	game.stage = 3
	var go = game.spawn("boss", Vector2(1420, 360))
	game.boss = go
	game.boss_spawned = true
	step(game, 4.0)
	game.player = Vector2(300, 360)
	game.start_prism(go, 1.0)
	var told_first: bool = not game.prism_firing() and game.prism_angles().size() == 3
	var a_start: Array = game.prism_angles()
	var eye: Vector2 = game.prism_eye()
	var middle_gap: float = (float(a_start[0]) + float(a_start[1])) * 0.5 - game.PRISM_SWEEP
	var hold_position := eye + Vector2.from_angle(middle_gap) * 600.0
	var hit_in := false
	var safe_gap := true
	var swept := 0.0
	game.invincible = 0
	var hull0: int = game.hull_hp
	for i in range(int((game.PRISM_TELL + game.PRISM_FIRE) * 60) + 3):
		var angs: Array = game.prism_angles()
		if game.prism_firing():
			swept = maxf(swept, absf(float(angs[0]) - float(a_start[0])))
			var on_beam: Vector2 = eye + Vector2.from_angle(float(angs[1])) * 600.0
			if game.prism_gap(hold_position, angs) < game.PRISM_HALF + game.ship_pad(12): safe_gap = false
			if game.prism_gap(on_beam, angs) < 2.0: hit_in = true
		game.invincible = 999
		game.update_prism(go, 1.0/60)
	check(told_first and hit_in and safe_gap and swept > 0.2, "GRAND ALIGNMENT: three marked beams sweep %.2f rad and leave space to hold a gap at range" % swept)
	check(game.prism.is_empty(), "…and it ends")
	game.player.y = 120
	game.start_prism(go, -1.0)
	game.prism.t = game.PRISM_TELL + game.PRISM_FIRE
	check(is_equal_approx(float(game.prism_angles()[0]), float(a_start[0])), "The return sweep retraces the first arc even after the player moves")
	game.prism.clear()
	game.hull_hp = hull0
	# Preview render when a display is available.
	game.start_game()
	game.stage = 1
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1080, 360))
	game.invincible = 0
	game.queue_redraw()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../hollow-moon-preview.png")
	game.queue_free()
	quit(failures)

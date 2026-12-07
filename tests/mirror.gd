extends SceneTree
## World 6 (The Mirror Reach): its creatures and the Mirror Swarm (the assembling entrance, the
## gaze and maw attacks, the kaleidoscope and its safe ring, the swarm dash, the mirror image (its
## super attack), the shielded command unit).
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
func shoot_core(game, boss) -> bool:
	var hp: int = boss.hp
	game.bullets.clear()
	var core: Vector2 = boss.eye_position()
	game.fire(core - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return boss.hp < hp

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(5)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 6 and game.backdrop.world == 6, "World select reaches World 6, The Mirror Reach")
	game.set_world(6)
	game.start_game()
	check(game.monster("scout") == "mite" and game.monster("jelly") == "prism" and game.monster("sentry") == "relay", "Mirror Reach roles: Mite, Prism, Relay")
	check(game.stage_name(1) == "SHARD FIELD" and game.stage_name(5) == "COMMAND NODE", "Mirror Reach sectors are named")
	# Creatures.
	var mite = game.spawn("mite", Vector2(900, 300))
	var ys: Array = []
	for i in range(90):
		game.update_enemies(1.0/60)
		ys.append(mite.position.y)
	check(mite.position.x < 900 and ys.max() - ys.min() > 30.0, "Mites zip forward in a wave")
	game.bullets.clear()
	game.player = Vector2(300, 300)
	var prism = game.spawn("prism", Vector2(1000, 300))
	prism.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var bolts: Array = game.bullets.filter(func(b): return b.get("lightbolt", false))
	check(bolts.size() == 3, "A Prism flares and fires a fan of three light bolts")
	game.bullets.clear()
	var relay = game.spawn("relay", Vector2(1000, 300))
	relay.cooldown = 0.0
	var opened := 0.0
	for i in range(60):
		game.update_enemies(1.0/60)
		opened = maxf(opened, relay.gape)
	var darts: Array = game.bullets.filter(func(b): return b.get("dart", false))
	check(opened > 0.8 and darts.size() == 2, "A Relay opens its petals and launches two darts")
	var d0: Vector2 = darts[0].v
	check(darts.all(func(b): return b.v.normalized().dot(b.p.direction_to(game.player)) > 0.94), "Both Relay darts launch toward the pilot")
	game.player = Vector2(300, 130)
	for i in range(40): game.update_bullets(1.0/60)
	check(absf(darts[0].v.angle_to(d0)) > 0.2, "The darts turn toward the ship")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("prism", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("relay", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("mite", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Prisms and Relays drop power-ups; mites add shards to the salvage tally")
	# --- The Mirror Swarm.
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 330)
	var boss = game.spawn("boss", Vector2(1420, 360))
	boss.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.mirror
	check(boss.species == "mirror" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[5]) and game.boss_name() == "MIRROR SWARM", "The boss is the Mirror Swarm (100 HP)")
	var kinds := {}
	for d in rig.D.DRONES: kinds[int(d.w)] = true
	check(rig.count() >= 180 and kinds.size() == 4, "It is a face in profile drawn only by drone lights (outline, features, eye, inner fill): %d drones" % rig.count())
	var far := 0
	for i in range(rig.count()):
		if rig.pos[i].x > 350.0: far += 1
	check(far == rig.count(), "Entrance: every drone starts off to the right")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var lit_eyes := false
	for i in range(int(rig.ENTER_TIME * 60) + 3):
		game.player = boss.position + Vector2(0, 0) if rig.phase == "enter" else Vector2(260, 330)
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if rig.events.has("eyes"): lit_eyes = true
	var settled := 0
	for i in range(rig.count()):
		if rig.pos[i].distance_to(rig.home(i)) < 12.0: settled += 1
	check(lit_eyes and rig.phase == "idle" and settled > rig.count() * 0.9, "Entrance: the drones assemble the face and its eyes ignite (%d/%d in place)" % [settled, rig.count()])
	check(harmless, "Entrance: flying into it does no damage")
	# Assembled, every drone is a light (two glow sprites from one shared texture, so they batch).
	var lit := 0
	for i in range(rig.count()):
		if rig.drone_alpha(i) > 0.5: lit += 1
	check(lit == rig.count() and rig.face > 0.99 and rig.glow() == rig.glow(), "Assembled, all %d drone lights shine (one shared glow texture)" % lit)
	# The crystal sits in its forehead (above and in front of its eye), shielded until its shell
	# of drones parts after an attack; the mouth stays shut meanwhile.
	var shut_ok: bool = rig.jaw_angle() < 0.05 and not rig.exposed()
	rig.shield_open = 1.0
	var cmd: Vector2 = rig.command_point() / rig.k
	check(shut_ok and rig.exposed() and cmd.y < rig.D.EYE.y - 60.0 and absf(cmd.x - rig.D.EYE.x) < 60.0 and rig.jaw_angle() < 0.05, "Its crystal is set in its forehead (%.0f px above its eye); its shell parts to lay it bare" % (rig.D.EYE.y - cmd.y))
	rig.shield_open = 0.0
	game.player = Vector2(260, 330)
	# The command unit is shielded until an attack is over.
	rig.timer = -9.0
	check(not rig.exposed() and not shoot_core(game, boss), "Its shell of drones hides the crystal until an attack is over")
	# Gaze. (The camping answer and core-line shots are off: this counts its own bolts.)
	game.core_pressure = false
	game.bullets.clear()
	rig.start("gaze")
	for i in range(110):
		game.invincible = 999
		game.update_enemies(1.0/60)
	bolts = game.bullets.filter(func(b): return b.get("lightbolt", false))
	check(bolts.size() == 14 and rig.gaze_count == 2, "Gaze: seven bolts from its eye, then seven from the crystal in its forehead, one straight at the ship (sf177; %d)" % bolts.size())
	var exposed := false
	var hit := false
	for i in range(120):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.exposed() and not exposed:
			exposed = true
			hit = shoot_core(game, boss)
	check(exposed and hit, "After the attack its shell parts and the crystal takes damage")
	# Maw.
	game.bullets.clear()
	rig.begin("idle", 99.0)
	rig.start("maw")
	var jaw := 0.0
	for i in range(120):
		game.invincible = 999
		game.update_enemies(1.0/60)
		jaw = maxf(jaw, rig.jaw)
	darts = game.bullets.filter(func(b): return b.get("dart", false))
	check(jaw > 0.9 and darts.size() == 9, "Maw: her mouth opens and a stream of darts pours out (%d)" % darts.size())
	# Wall (sector 3+).
	game.start_game()
	game.stage = 3
	var b3 = game.spawn("boss", Vector2(1420, 360))
	b3.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = b3
	var r3 = b3.mirror
	step(game, r3.ENTER_TIME + 0.1)
	game.bullets.clear()
	game.player = Vector2(300, 250)
	r3.begin("idle", 99.0)
	# Kaleidoscope (replaced the drone wall in sf68).
	r3.attack_index = 0
	var order := []
	for i in range(4): order.append(r3.next_attack())
	check(order == ["gaze", "kaleido", "maw", "swarm"], "Sector 3+: the kaleidoscope takes the drone wall's place (%s)" % str(order))
	r3.start("kaleido")
	var ship_r: float = (game.player - b3.position - r3.kalei_centre()).length()
	check(r3.kalei.size() == 6 and r3.kalei.all(func(arm): return arm.size() == r3.KALEI_PER), "Kaleidoscope: six arms of %d drones peel off its head" % r3.KALEI_PER)
	var tell_safe := true
	for i in range(int(r3.pace() * 1.1 * 60.0) - 1):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r3.body_hit(game.player - b3.position, 12.0) and r3.phase == "kaleido_tell": tell_safe = false
	check(r3.phase == "kaleido_tell" and absf(r3.kalei_r0 - clampf(ship_r, 200.0, 520.0)) < 1.0 and tell_safe, "Kaleidoscope: while it gathers (harmless) the safe ring is marked through the ship")
	var a0: float = r3.kalei_angle(0)
	var a3: float = r3.kalei_angle(3)
	var ring_safe := true
	var off_hit := false
	var outer_hit := false
	var frames := 0
	var popped_k := false
	while r3.phase in ["kaleido_tell", "kaleido"] and frames < 900:
		game.invincible = 999
		game.update_enemies(1.0/60)
		frames += 1
		if r3.phase != "kaleido": continue
		var kc: Vector2 = r3.kalei_centre()
		for ang in [PI, PI * 0.8, PI * 1.2, PI * 0.6, PI * 1.4]:
			var on_ring: Vector2 = kc + Vector2.from_angle(ang) * r3.kalei_ring()
			if r3.body_hit(on_ring, 12.0): ring_safe = false
			if r3.body_hit(kc + Vector2.from_angle(ang) * (r3.kalei_ring() - 140.0), 12.0): off_hit = true
			if r3.body_hit(kc + Vector2.from_angle(ang) * (r3.kalei_ring() + 140.0), 12.0): outer_hit = true
		if not popped_k and r3.timer > 1.0:
			var idx: int = r3.kalei[0][3]
			var at: Vector2 = b3.position + r3.pos[idx]
			game.fire(at - Vector2(20, 0), Vector2(900, 0), true)
			game.update_bullets(1.0/60)
			popped_k = not r3.alive[idx]
			if frames == 1: pass
		if r3.phase == "kaleido" and frames == 60:
			check(r3.kalei_angle(0) > a0 and r3.kalei_angle(3) < a3, "Kaleidoscope: the arms turn, their mirror images the other way")
	check(ring_safe, "Kaleidoscope: the safe ring is never touched while it breathes in and out")
	check(off_hit and outer_hit, "Kaleidoscope: inside or outside the ring the arms sweep through")
	check(popped_k, "Kaleidoscope: drones can be shot out of an arm")
	for i in range(200):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r3.phase in ["recover", "idle"]: break
	var back := true
	for i in range(r3.count()):
		if not r3.alive[i]: back = false
	check(back and r3.phase in ["recover", "idle"] and r3.face > 0.9, "Kaleidoscope: the drones fly home and the face is whole again")
	# MIRROR IMAGE, its super attack (sf68).
	game.bullets.clear()
	game.core_pressure = false
	game.player = Vector2(260, 200)
	game.last_volley = [[Vector2(46, -6), Vector2(1, 0)], [Vector2(46, 7), Vector2(1, 0)]]
	r3.begin("idle", 0.0)
	b3.hp = int(b3.max_hp * 0.25)
	b3.super_count = 0
	b3.super_wait = 0.0  # (sf88: its super attack is due now)
	for i in range(150):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if b3.super_active and r3.image_active(): break
	check(b3.super_active and b3.super_name == "MIRROR IMAGE" and r3.phase == "image_form", "Super attack: MIRROR IMAGE starts; its drones gather into a copy of the ship")
	check(r3.image_ship == "kestrel" and r3.image_total == 220, "Mirror image: a Kestrel, drawn with all its drones")
	var form_safe: bool = not r3.body_hit(r3.image_centre(), 12.0)
	for i in range(80):
		game.invincible = 999
		game.player = Vector2(260, 200)
		game.update_enemies(1.0/60)
		if r3.phase == "image_form" and r3.body_hit(r3.image_centre() + Vector2(0, 2), 12.0): form_safe = false
	check(form_safe and r3.phase == "image", "Mirror image: harmless while it takes shape")
	check(absf(b3.position.y + r3.image_y - 200.0) < 30.0 and r3.body_hit(r3.image_point(r3.image_slot.find(0)), 4.0), "Mirror image: it sits at the ship's height, and its drones hurt")
	# It follows the ship's height, late.
	game.player = Vector2(260, 500)
	var late := 0.0
	var volleys := 0
	var pair_ok := false
	for i in range(90):
		game.invincible = 999
		game.player = Vector2(260, 500)
		game.update_enemies(1.0/60)
		if r3.events.has("image_volley"):
			volleys += 1
			var shots: Array = game.bullets.filter(func(bb): return bb.get("mirrorshot", false) and bb.age == 0.0)
			if shots.size() == 2 and shots.all(func(bb): return (bb.v as Vector2).x < -250.0) and absf(absf(shots[0].p.y - shots[1].p.y) - 39.0) < 2.0: pair_ok = true
		game.update_bullets(1.0/60)
		if late == 0.0 and b3.position.y + r3.image_y > 450.0: late = i / 60.0
	check(late > 0.3 and late < 1.2, "Mirror image: it follows the ship's height a moment late (%.2f s)" % late)
	check(volleys >= 2 and pair_ok, "Mirror image: it fires the ship's own volley back, mirrored and at its scale (twin guns: two shots)")
	# Break the copy before it can discharge the stored volley.
	for i in range(400):
		if r3.charge_locked: break
		game.invincible = 999
		game.update_enemies(1.0/60)
	check(r3.charge_locked and r3.image_left > r3.RELEASE, "Mirror image locks its copied guns before discharge")
	var shot_down := 0
	for i in range(r3.count()):
		if r3.alive[i] and r3.image_slot[i] >= 0 and shot_down < 130:
			r3.alive[i] = false
			shot_down += 1
	var shattered := false
	var ring_darts := 0
	for i in range(20):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r3.events.has("image_shatter"):
			shattered = true
			ring_darts = game.bullets.filter(func(bb): return bb.get("dart", false)).size()
	check(shattered and not r3.charge_locked and ring_darts == 0 and not game.bullets.any(func(b): return b.get("charged",false)), "Breaking the copy cancels its charged volley")
	for i in range(240):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if not b3.super_active: break
	var whole := true
	for i in range(r3.count()):
		if not r3.alive[i]: whole = false
	check(not b3.super_active and whole and r3.phase in ["recover", "idle"], "Mirror image: the drones fly home, rebuilt, and the super attack ends")
	# A full draft copies its own levels, independent of the pilot's inventory or next shot.
	var full_rig = load("res://scripts/mirror_rig.gd").new()
	full_rig.configure(5)
	var levels := {}
	for id in game.build.SKILLS: levels[id] = game.build.SKILLS[id].max
	full_rig.start_image("kestrel", [Vector2(44,0)], levels, [[Vector2(44,0),Vector2.RIGHT]])
	levels.clear()
	var copied = full_rig.copy
	check(copied.levels.size() == game.build.SKILLS.size() and copied.pattern.size() == 6, "All passive cards snapshot independently; Twin plus full Spread gives six distinct lanes")
	var origin := Vector2(1060,360)
	var aim := Vector2(-850,30)
	var warning_frames := 0
	var releases := 0
	var locked_angle := 0.0
	var exact := true
	for i in range(550):
		full_rig.step(1.0/60, 1.0, aim, origin)
		if full_rig.events.has("image_charge"):
			locked_angle = copied.aim_turn
			aim.y -= 100.0
		if full_rig.charge_locked and full_rig.image_left > full_rig.RELEASE:
			warning_frames += 1
			exact = exact and is_equal_approx(copied.aim_turn, locked_angle)
		if full_rig.events.has("image_final"):
			releases += 1
			game.bullets.clear()
			copied.shoot(game, origin + full_rig.image_centre(),true,false)
			exact = exact and game.bullets.size() == copied.pattern.size()
			for j in range(game.bullets.size()):
				var bolt: Dictionary = game.bullets[j]
				exact = exact and bolt.charged and bolt.hit <= 25 and bolt.burn_tail > 0 and bolt.bounce > 0 and bolt.mirror_pierce
				exact = exact and (bolt.v as Vector2).normalized().is_equal_approx(copied.pattern[j][1].rotated(locked_angle))
	check(exact and releases == 1 and warning_frames >= 52, "One charged volley follows its locked guns and carries the copied elements at capped damage")
	game.bullets.clear()
	for i in 12: copied.shoot(game, Vector2(650,360), false, false)
	copied.shoot(game, Vector2(650,360),true,false)
	check(game.bullets.size() <= copied.MAX_LIVE and game.bullets.filter(func(b): return b.charged).size() == 6, "Ordinary bursts always leave room for the finisher under the copy's limit")
	var rebound: Dictionary = game.bullets[0]
	rebound.p = Vector2(4,300)
	rebound.v = Vector2(-300,0)
	game.move_monster_shot(rebound,1.0/60)
	check(rebound.v.x > 0 and rebound.bounce == 0, "Ricochet turns once at the arena edge")
	game.bullets.clear()
	var example = full_rig.Loadout.new()
	example.capture({"twin":1,"burn":1}, [[Vector2(44,-9),Vector2.RIGHT],[Vector2(44,9),Vector2.RIGHT]], -132.0)
	example.shoot(game, Vector2(650,360), true, false)
	check(game.bullets.size() == 2 and game.bullets.all(func(b): return b.burn_tail > 0 and b.bounce == 0), "Twin plus Burn keeps two ember shots even when the recorded volley already has twin guns")
	game.bullets.clear()
	var spread_copy = full_rig.Loadout.new()
	spread_copy.capture({"spread":1,"ricochet":1}, [[Vector2(44,0), Vector2.RIGHT.rotated(-0.16)],[Vector2(44,0), Vector2.RIGHT],[Vector2(44,0),Vector2.RIGHT.rotated(0.16)]], -132)
	spread_copy.shoot(game, Vector2(650,360), true, false)
	check(game.bullets.size() == 3 and game.bullets.all(func(b): return b.bounce == 1 and b.burn_tail == 0), "Spread plus Ricochet keeps the three original rays and gives each one bounce")
	game.bullets.clear()
	full_rig.start_image("kestrel", [Vector2(44,0)], {"deflector":1})
	for i in range(85): full_rig.step(1.0/60,1.0,Vector2(-850,30),origin)
	var drone: Vector2 = full_rig.pos[0]
	var intact: int = full_rig.image_alive()
	full_rig.shoot_drone(drone - Vector2(2,0),drone + Vector2(2,0))
	check(full_rig.image_alive() == intact and full_rig.copy.barriers == 0, "Copied Deflector visibly spends its single block")
	full_rig.shoot_drone(drone - Vector2(2,0),drone + Vector2(2,0))
	check(full_rig.image_alive() == intact - 1, "The next shot destroys a drone normally")
	# It copies the ship (the Kestrel, whatever id it is given).
	r3.start_image("kestrel", [Vector2(44, 0)])
	var kestrel_total: int = r3.image_total
	r3.start_image("wren", [Vector2(42, 1)])
	check(r3.image_ship == "kestrel" and r3.image_total == kestrel_total and kestrel_total > 0, "Mirror image: the one ship there is, the Kestrel, is copied (sf85: other ships were removed)")
	r3.begin("idle", 99.0)
	r3.image_slot.fill(-1)
	b3.hp = b3.max_hp
	b3.super_count = 1
	# Swarm (the special).
	game.bullets.clear()
	game.player = Vector2(300, 360)
	r3.begin("idle", 99.0)
	r3.start("swarm")
	var marked := 0
	var dashed := 0
	var popped := false
	var bare := false
	var vanished := false
	var passed_left := false
	for i in range(900):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if r3.danger_points().size() > 0: marked += 1
		if r3.events.has("dash"): dashed += 1
		if r3.phase == "swarm" and r3.exposed(): bare = true
		if r3.phase == "swarm" and r3.timer > 0.5 and r3.face == 0.0: vanished = true
		for s in range(r3.squads.size()):
			for idx in r3.squads[s]:
				if r3.alive[idx] and b3.position.x + r3.pos[idx].x < 320.0: passed_left = true
		if r3.phase == "swarm" and not popped:
			# Shoot one of the free drones.
			for idx in r3.squads[0]:
				if r3.alive[idx]:
					var at: Vector2 = b3.position + r3.pos[idx]
					game.fire(at - Vector2(20, 0), Vector2(900, 0), true)
					game.update_bullets(1.0/60)
					if not r3.alive[idx]: popped = true
					break
		if r3.phase == "idle": break
	check(dashed == 4 and marked > 30, "Swarm: four squads mark the ship and dash through it one after another")
	check(passed_left, "Swarm: the dashes cross the screen")
	check(bare, "Swarm: the command unit hangs bare while the face is broken")
	check(vanished, "Swarm: the face vanishes completely (no silhouette), leaving the drones and the command unit")
	check(popped, "Swarm: free drones can be shot down")
	var all_back := true
	for i in range(r3.count()):
		if not r3.alive[i]: all_back = false
	check(all_back and r3.phase in ["recover", "idle"], "Swarm: the face reassembles, lost drones rebuilt")
	# Beating it clears the world.
	b3.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b3, 9999)
	game.stage = 5
	var b5 = game.spawn("boss", Vector2(1420, 360))
	b5.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = b5
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[5]), "Sector 5: 220 HP")
	# (sf177, Jim: "mirror overmind is weak ... I was able to defeat sector 5 without moving")
	var r5 = b5.mirror
	for i in range(60 * 5):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r5.phase == "idle": break
	game.player = Vector2(260, 360)
	game.bullets.clear()
	r5.start("gaze")
	for i in range(150):
		game.invincible = 999
		game.update_enemies(1.0/60)
	var g5: Array = game.bullets.filter(func(b): return b.get("lightbolt", false))
	check(g5.size() == 21, "Mirror Overmind: three gaze bursts of seven (%d)" % g5.size())
	game.bullets.clear()
	r5.start("maw")
	var aimed := 0
	for i in range(140):
		game.invincible = 999
		game.update_enemies(1.0/60)
	for b in game.bullets.filter(func(b): return b.get("dart", false)):
		var to_ship: Vector2 = (game.player - b.p).normalized()
		if absf(to_ship.angle_to((b.v as Vector2).normalized())) < 0.02: aimed += 1
	check(aimed >= 3, "Mirror Overmind: its scream sends darts straight at the ship (%d)" % aimed)
	game.bullets.clear()
	r5.start("ring")
	var waves := 0
	var last_n := 0
	for i in range(120):
		game.invincible = 999
		game.update_enemies(1.0/60)
		var n: int = game.bullets.filter(func(b): return b.get("lightbolt", false)).size()
		if n > last_n: waves += 1
		last_n = n
	check(waves == 2, "Mirror Overmind: its ring nova fires a second wave between the first's bolts")
	check(r5.kalei_swing() > r3.kalei_swing() + 60.0, "Mirror Overmind: its safe ring swings wider (%d vs %d)" % [r5.kalei_swing(), r3.kalei_swing()])
	game.bullets.clear()
	r5.start("swarm")
	var dash_safe := false
	var gather_shootable := false
	for i in range(60 * 4):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r5.phase == "swarm":
			var sh: PackedInt32Array = r5.shootable()
			for j in range(r5.count()):
				if not r5.alive[j] or r5.squad_of(j) < 0: continue
				if r5.dashing(j) and not sh.has(j): dash_safe = true
				if not r5.dashing(j) and sh.has(j): gather_shootable = true
		if dash_safe and gather_shootable: break
	check(dash_safe and gather_shootable, "Mirror Overmind: its squads cannot be shot down mid-dash (they can while gathering)")
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 9999)
	check(game.state == "won" and game.profile.cleared.has(6), "Beating the Mirror Swarm in sector 5 clears World 6")
	game.queue_free()
	quit(failures)

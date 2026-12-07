extends SceneTree
## SUPER ATTACKS (sf89: one clock for every boss): the first at 50% HP or 15 s after the boss is
## attackable, whichever is first (held at 50%, shielded, until it has run; sf186: the attack it
## is in finishes first); warned first; it cannot be hurt while it runs; 2–3 s of recovery after (core open,
## nothing new), inside a 20–25 s wait for the next; no other health floor.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

const EXPECT := {1: "TENTACLE FRENZY", 2: "MAELSTROM", 3: "GRAND ALIGNMENT", 4: "DRILL STORM", 5: "WEB CAGE", 6: "MIRROR IMAGE", 7: "METEOR SHOWER", 8: "WHITEOUT", 9: "AMBUSH", 10: "SUPERNOVA", 11: "SHELLSTORM", 12: "STAMPEDE", 13: "SCYTHE DANCE", 14: "BREAK THE KEEL", 15: "GRAND CHORUS", 16: "GLASSWAKE", 17: "LONG NIGHT", 18: "THREE WISHES"}

func fight(w: int, st: int) -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(w)
	game.start_game()
	game.stage = st
	game.backdrop.stage = st
	game.boss_spawned = true
	game.elapsed = 48
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.audio.mode = 1
	game.audio.last.clear()
	# The clock starts once it is attackable; the first super attack comes 15 s later.
	var arrived := -1.0
	var t := 0.0
	var warned := false
	var shut_warning := true
	var started := false
	var ended := false
	var hurt := false
	var hazards := false
	var first_at := -1.0
	var first_wait := -1.0
	for i in range(60 * 60):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		game.update_bullets(1.0 / 60)
		t += 1.0 / 60
		if arrived < 0.0 and b.super_armed:
			arrived = t
			first_wait = b.super_wait
		if b.super_pending() and not b.super_active:
			warned = true
			# (sf104) Shielded through the warning too, for every super attack.
			if not game.core_closed(b) or b.weak_open() or not b.super_shielded(): shut_warning = false
		if b.super_active:
			if not started: first_at = t - arrived
			started = true
			var hp0: int = b.hp
			game.fire(b.eye_position() - Vector2(30, 0), Vector2(900, 0), true)
			game.update_bullets(1.0 / 60)
			if b.hp < hp0: hurt = true
			game.bullets = game.bullets.filter(func(x): return not x.friendly)
			if game.bullets.size() > 3 or not game.columns.is_empty() or not game.core_lanes.is_empty() or not game.prism.is_empty(): hazards = true
			if b.species == "phoenix" and b.phoenix.phase == "super_wave": hazards = true
			if b.species == "snowman" and b.snowman.cover.blasting(): hazards = true
			# (So are the Colossus's missile marks and shock waves.)
			if b.species == "colossus" and not (b.colossus.marks.is_empty() and b.colossus.waves.is_empty()): hazards = true
			# (And Rimetusk's herd.)
			if b.species == "mammoth" and not b.mammoth.herd.is_empty(): hazards = true
			# (And the Thornmantis's dance lanes, sf105.)
			if b.species == "mantis" and not b.mantis.dance.is_empty(): hazards = true
			# (The Warden's striking tentacles, and the Veilwing's tornadoes: few, but each a wall.)
			if b.species == "warden" and b.tentacles.limb_dangerous(0): hazards = true
			if b.species == "veilwing" and game.bullets.any(func(x): return x.get("tornado", false)): hazards = true
			# (The Leviathan's AMBUSH is its own body striking.)
			if b.species == "leviathan" and b.leviathan.phase == "ambush": hazards = true
			# (Keelsaw's broken wreck and the Cantor's duet are their own too.)
			if b.species == "crab" and b.crab.phase == "keel_pass": hazards = true
			if b.species == "cantor" and not b.cantor.chorus.is_empty(): hazards = true
			# (The Kilnray's GLASSWAKE sends a molten bead after the ship.)
			if b.species == "kilnray" and b.kilnray.wake.state in ["pour", "ram"]: hazards = true
			# (The Glacial Strix's LONG NIGHT is its three frost rings.)
			if b.species == "strix" and b.strix.ring_radius() > 50.0: hazards = true
			# (The Pyre Djinn's THREE WISHES are its wishes.)
			if b.species == "djinn" and (b.djinn.wish_tell >= 0.0 or not b.djinn.orbs.is_empty()): hazards = true
		elif started and not ended:
			ended = true
			break
	var name: String = "TORNADO STORM" if b.species == "veilwing" else EXPECT[w]
	check(game.audio.last.is_empty(), "W%d: boss attacks and the %s are silent" % [w, name])
	# (It starts after its 1 s warning, once the attack it is in has finished (sf186); the Warden's
	# frenzy has its own 1.2 s warning on top.)
	check(first_wait >= 14.9 and first_wait <= 15.0 and first_at >= first_wait and first_at <= first_wait + 11.0, "W%d: the first super attack is set for %.1f s after it is attackable (came at %.1f s)" % [w, first_wait, first_at])
	check(warned and shut_warning, "W%d: SUPER ATTACK INCOMING first, and it is already shielded (sf104)" % w)
	check(started and b.super_name == name, "W%d: it unleashes its super attack, %s, at full health" % [w, name])
	check(hazards and not hurt, "W%d: the %s fills the screen, and the boss cannot be hurt while it runs (hazards %s, hurt %s)" % [w, name, hazards, hurt])
	check(ended and not b.super_active and not game.core_closed(b), "W%d: the %s ends and its core opens" % [w, name])
	var nxt: Vector2 = game.SUPER_NEXT
	check(b.super_kick > 0.0 and b.super_wait >= nxt.x - 0.1 and b.super_wait <= nxt.y, "W%d: no rest after it, and a %.1f s wait for the next" % [w, b.super_wait])
	# (sf95) No rest: once it is back between attacks (some wind down first), its next attack starts
	# at once; meanwhile it can be hurt and no new super starts.
	var quiet_ok := true
	var hit_after := false
	var attack_at := -1.0
	var winding := ["idle", "recover", "aligned", "deflate", "ambush_home"]
	for i in range(int(game.SUPER_KICK * 60.0)):
		game.invincible = 999
		game.hull_hp = game.max_hull_hp()
		var hp1: int = b.hp
		if i % 6 == 0: game.fire(b.eye_position() - Vector2(30, 0), Vector2(900, 0), true)
		game.update_enemies(1.0 / 60)
		game.update_bullets(1.0 / 60)
		if b.hp < hp1: hit_after = true
		if b.super_active or b.super_pending(): quiet_ok = false
		var rg = b.tentacles if b.species == "warden" else b.get(b.species)
		if attack_at < 0.0 and not rg.phase in winding: attack_at = (i + 1) / 60.0
	check(quiet_ok and hit_after, "W%d: after it, it can be hurt and no new super starts" % w)
	check(attack_at >= 0.0 and attack_at <= 1.0, "W%d: no idle time: its next attack starts %.2f s after (any wind-down included)" % [w, attack_at])
	# After its first, no floor: falling below 50% starts nothing and keeps the wait, and a killing
	# blow kills it.
	var wait0: float = b.super_wait
	b.hp = b.super_floor() - 1
	var cooldown_ticks := 0
	for i in range(30):
		game.invincible = 999
		# The shared cooldown pauses while a boss is absent (e.g. Phoenix reforming after a dive).
		if b.boss_arrived(): cooldown_ticks += 1
		game.update_enemies(1.0 / 60)
	check(not b.super_active and not b.super_pending() and absf(b.super_wait - (wait0 - cooldown_ticks / 60.0)) < 0.05, "W%d: after its first, falling below 50%% starts nothing and keeps the wait (%.1f s)" % [w, b.super_wait])
	game.hurt_enemy(b, b.max_hp * 2)
	check(not game.enemies.has(b), "W%d: and no other health floor: a killing blow kills it" % w)
	game.queue_free()
	await process_frame

## (sf186, Jim: "Maybe finish an attack first before starting the super attack") Held at 50% in a
## long attack, a boss finishes it (shielded meanwhile): SUPER ATTACK INCOMING only once it is
## between attacks or winding down, and no new attack starts first. And a due super attack can start
## as the boss winds down from an attack.
func followups() -> void:
	for setup in [[3, "eclipse"], [6, "kaleido"], [7, "boulder"], [9, "constrict"], [2, "puff"]]:
		var w: int = setup[0]
		var game = load("res://scenes/main.tscn").instantiate()
		game.profile_path = ""
		root.add_child(game)
		game.set_physics_process(false)
		game.set_world(w)
		game.start_game()
		game.stage = 3
		game.boss_spawned = true
		game.elapsed = 48
		var b = game.spawn("boss", Vector2(1420, 360))
		game.boss = b
		b.super_wait = 999.0
		for i in range(60 * 6):
			game.invincible = 999
			game.update_enemies(1.0 / 60)
		var rig = b.get(b.species)
		if setup[1] == "boulder": rig.begin("curl")
		else: rig.start(setup[1])
		for i in range(60 * 1.5):
			game.invincible = 999
			game.update_enemies(1.0 / 60)
		var attack: String = rig.phase
		game.hurt_enemy(b, b.max_hp * 2)
		var held := 0.0
		var shielded := true
		var ready_at_warn := false
		var rested := false
		for i in range(60 * 14):
			game.invincible = 999
			var was_ready: bool = game.super_ready(b)
			game.update_enemies(1.0 / 60)
			if b.super_warn > 0.0 or b.super_active:
				ready_at_warn = was_ready
				break
			if was_ready: rested = true
			held += 1.0 / 60
			if not (game.core_closed(b) and b.super_pending() and b.hp == b.super_floor()): shielded = false
		check(held < 12.0 and shielded and ready_at_warn and not rested, "W%d: held at 50%% in its %s (%s), shielded, it finishes it: SUPER ATTACK INCOMING as it ends, after %.1f s" % [w, setup[1], attack, held])
		game.queue_free()
		await process_frame
	# Winding down counts: the Mirror Swarm's recovery after an attack.
	var g2 = load("res://scenes/main.tscn").instantiate()
	g2.profile_path = ""
	root.add_child(g2)
	g2.set_physics_process(false)
	g2.set_world(6)
	g2.start_game()
	g2.stage = 3
	g2.boss_spawned = true
	g2.elapsed = 48
	var m = g2.spawn("boss", Vector2(1420, 360))
	g2.boss = m
	m.super_wait = 999.0
	for i in range(60 * 6): g2.update_enemies(1.0 / 60)
	m.mirror.begin("recover")
	check(not g2.boss_resting(m) and g2.super_ready(m), "A due super attack may start as the boss winds down from an attack (Mirror Swarm, recovering)")
	g2.queue_free()
	await process_frame

## (sf89) Every boss does its super attack at least once: a killing blow before its first stops at
## 50%, shielded, and that super attack starts at once; after it, the boss can be killed.
func no_floor(w: int) -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(w)
	game.start_game()
	game.stage = 3
	game.boss_spawned = true
	game.elapsed = 48
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	for i in range(60 * 6):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
	game.hurt_enemy(b, b.max_hp * 2)
	check(b.hp == b.super_floor() and game.enemies.has(b) and b.super_pending() and not b.weak_open() and game.core_closed(b), "W%d: before its first super attack a killing blow stops at 50%%, shielded" % w)
	var started := -1.0
	for i in range(60 * 12):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if b.super_active:
			started = i / 60.0
			break
	check(started >= 0.0 and started < 4.0, "W%d: and its first super attack starts as soon as it can (%.1f s)" % [w, started])
	for i in range(60 * 30):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if not b.super_active: break
	# (sf104) A later super attack: shielded through its warning and while it runs.
	var hp_mid: int = b.hp
	b.super_wait = 0.0
	var warn_ok := true
	var run_ok := true
	var saw_warn := false
	var saw_run := false
	# Enable effects to catch accidental boss sounds across the full super.
	game.audio.mode = 1
	game.audio.last.clear()
	for i in range(60 * 30):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if b.super_warn > 0.0 and not b.super_active:
			saw_warn = true
			game.hurt_enemy(b, 5)
			if b.hp != hp_mid or b.weak_open(): warn_ok = false
		if b.super_active:
			saw_run = true
			game.hurt_enemy(b, 5)
			if b.hp != hp_mid: run_ok = false
		if saw_run and not b.super_active: break
	check(saw_warn and warn_ok, "W%d: its second super attack is shielded through its warning (sf104)" % w)
	check(game.audio.last.is_empty(), "W%d: the boss warning and super are silent" % w)
	game.audio.mode = 2
	check(saw_run and run_ok and b.super_count == 2, "W%d: …and while it runs" % w)
	game.hurt_enemy(b, b.max_hp * 2)
	check(not game.enemies.has(b), "W%d: after it, the boss can be killed" % w)
	game.queue_free()
	await process_frame

## Sectors 2 and 4 end in a barrage of swarms (THE SWARM, sf83) instead of a boss; 1, 3 and 5 end with the boss.
func barrage_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(1)
	game.start_game()
	check(game.boss_sector(), "Sector 1 ends with a boss")
	game.stage = 1
	game.next_stage()
	check(game.stage == 2 and not game.boss_sector(), "Sector 2 ends with a barrage instead")
	game.elapsed = game.BOSS_TIME + 0.01
	var peak := 0
	var spawned := 0
	for i in range(60 * 12):
		game.invincible = 999
		var before: int = game.enemies.size()
		game.update_level(1.0 / 60)
		spawned += maxi(0, game.enemies.size() - before)
		game.update_enemies(1.0 / 60)
		peak = maxi(peak, game.enemies.size())
	check(not is_instance_valid(game.boss) and not game.boss_spawned and spawned >= 14 and peak >= 12, "Barrage: no boss, %d monsters kept coming (up to %d at once)" % [spawned, peak])
	# (sf83) It lasts until its bar is empty: kills take it down (tests/swarm.gd).
	var picks: int = game.build.pending_boss
	game.barrage_points = game.barrage_goal
	game.update_level(1.0 / 60)
	check(game.state == "transition" and game.build.pending_boss == picks + 1, "Emptying the swarm's bar clears the sector with a skill pick")
	game.next_stage()
	game.elapsed = game.BOSS_TIME + 0.01
	game.update_level(1.0 / 60)
	check(game.stage == 3 and is_instance_valid(game.boss), "Sector 3 ends with the boss again")
	game.queue_free()
	await process_frame

## (sf89) The Leviathan's AMBUSH: five strikes from different edges (right, top and bottom, behind
## from sector 3, the X last), each lane marked and locked AMBUSH_LOCK s before it strikes, never
## two at once. A ship that sits still is struck every time; one that only starts to move (at the
## slowest hull's speed) when each lane locks is never touched.
func ambush_checks() -> void:
	for st in [1, 3, 5]:
		for mode in ["still", "dodge"]:
			var game = load("res://scenes/main.tscn").instantiate()
			game.profile_path = ""
			root.add_child(game)
			game.set_physics_process(false)
			game.set_world(9)
			game.start_game()
			game.stage = st
			game.backdrop.stage = st
			game.boss_spawned = true
			game.elapsed = 48
			var b = game.spawn("boss", Vector2(1420, 360))
			game.boss = b
			b.super_wait = 999.0
			for i in range(60 * 7): game.update_enemies(1.0 / 60)
			game.player = Vector2(300, 360)
			b.super_wait = 0.0
			var lv = b.leviathan
			var sides: Array = []
			var struck := {}
			var lanes_ok := true
			var lock_ok := true
			var started := -1.0
			var t := 0.0
			var target: Vector2 = game.player
			var was_locked := false
			var lock_at := Vector2.ZERO
			# (sf93) The twin: its strikes, and whether its lanes cross the first one's.
			var twin_sides: Array = []
			var twin_locked := false
			var twin_seen := false
			for i in range(60 * 25):
				game.invincible = 0.0
				game.hull_hp = 1000
				var hull0: int = game.hull_hp
				var phase0: String = lv.phase
				game.update_enemies(1.0 / 60)
				t += 1.0 / 60
				if b.super_active and started < 0.0: started = t
				var tw = game.lev_twin_rig(b)
				if tw != null: twin_seen = true
				if game.hull_hp < hull0:
					if tw != null and tw.phase == "ambush" and tw.body_hit(game.player - b.position, game.ship_pad(12)): struck["twin_" + tw.ambush_side] = true
					else: struck[lv.ambush_side if lv.phase == "ambush" else "body"] = true
				if lv.phase == "ambush" and phase0 == "ambush_tell":
					sides.append(lv.ambush_side)
					# It strikes along the lane locked AMBUSH_LOCK s before.
					if lv.route.size() < 2 or not (lock_at - lv.ambush_lock).is_zero_approx(): lock_ok = false
				# A lane shows only while no other strike is under way.
				if lv.phase == "ambush_tell" and lv.ambush_lane() and lv.on_screen(lv.head_pos, -20.0) and lv.ptime > 0.05: lanes_ok = false
				var locked: bool = lv.phase == "ambush_tell" and lv.ptime >= lv.ambush_tell - lv.AMBUSH_LOCK
				if locked and not was_locked:
					lock_at = lv.ambush_lock
					if mode == "dodge":
						# Out of the lane, perpendicular to it (from the X: up or down).
						var p: PackedVector2Array = lv.pending
						var j := 0
						var best := INF
						for q in range(p.size()):
							var dd: float = (b.position + p[q]).distance_to(game.player)
							if dd < best:
								best = dd
								j = q
						var dir: Vector2 = (p[mini(j + 1, p.size() - 1)] - p[maxi(j - 1, 0)]).normalized().orthogonal()
						target = game.player + dir * 150.0
						if target.x < 60 or target.x > 1220 or target.y < 130 or target.y > 590: target = game.player - dir * 150.0
						if lv.ambush_side == "x": target = game.player + Vector2(0, 150.0 if game.player.y < 360 else -150.0)
				was_locked = locked
				# The twin's strikes: recorded, and dodged the same way when its lane locks.
				if tw != null:
					if tw.phase == "ambush" and tw.ptime == 0.0: pass
					var tlocked: bool = tw.phase == "ambush_tell" and tw.ptime >= tw.ambush_tell - tw.AMBUSH_LOCK
					if tlocked and not twin_locked:
						twin_sides.append(tw.ambush_side)
						if mode == "dodge":
							var dir2: Vector2 = Vector2.RIGHT if tw.ambush_side in ["top", "bottom"] else Vector2.DOWN
							target = game.player + dir2 * 150.0
							if target.x < 60 or target.x > 1220 or target.y < 130 or target.y > 590: target = game.player - dir2 * 150.0
					twin_locked = tlocked
				if mode == "dodge": game.player = game.player.move_toward(target, 290.0 / 60.0)
				if started >= 0.0 and not b.super_active: break
			var length: float = t - started
			if mode == "still":
				var behind := "left" if st >= 3 else "right"
				check(sides.size() == 4 and sides[0] == "right" and sides[1] in ["top", "bottom"] and sides[2] == behind and sides[3] == "x", "S%d AMBUSH: four strikes, %s" % [st, sides])
				check(lanes_ok and lock_ok, "S%d: each lane locks before its strike (%s), and shows only once the last strike's head has gone (%s)" % [st, lock_ok, lanes_ok])
				check(struck.size() >= 6, "S%d: a ship that sits still is struck by nearly every one (%s)" % [st, struck.keys()])
				check(twin_seen and twin_sides.size() == 3 and not twin_sides.has("x"), "S%d: a second leviathan strikes across the first three (%s)" % [st, twin_sides])
				check(struck.keys().any(func(k): return String(k).begins_with("twin_")), "S%d: the twin hurts a ship that sits still too" % st)
				check(game.lev_twin_rig(b) == null, "S%d: the twin is gone when AMBUSH ends" % st)
				check(length > 6.0 and length < 10.0, "S%d: AMBUSH lasts %.1f s (sf93: seven strikes with the twin)" % [st, length])
			else:
				check(struck.is_empty(), "S%d: a ship that moves only when each lane locks, at the slowest hull's speed, is never touched" % st)
			game.queue_free()
			await process_frame

## Fly the slowest hull at the fastest campaign speed, allowing time to read each new slab.
func whiteout_checks() -> void:
	const Cover = preload("res://scripts/whiteout.gd")
	for st in range(1, 6):
		var can_follow := true
		var camping_fails := true
		for spawn in [Vector2(48,112), Vector2(48,608), Vector2(1232,112), Vector2(1232,608), Vector2(640,360)]:
			var ship: Vector2 = spawn
			var cover := Cover.new()
			for beat in (3 if st == 5 else 2):
				cover.cast(ship, st, beat, 0.0)
				var hit_while_parked := false
				for frame in 240:
					cover.age = 1.25 * frame / 60.0
					if cover.broken(): break
					if frame > 18: ship = ship.move_toward(cover.target(), 290.0 / 60.0)
					if cover.blasting():
						can_follow = can_follow and cover.sheltered(ship, 12)
						hit_while_parked = hit_while_parked or not cover.sheltered(cover.start, 12)
				camping_fails = camping_fails and hit_while_parked
		check(can_follow and camping_fails, "S%d: a reacting slow hull can ride every slab from all four corners; parking in its first shadow fails" % st)
		var game = load("res://scenes/main.tscn").instantiate()
		game.profile_path = ""
		root.add_child(game)
		game.set_physics_process(false)
		game.set_world(8)
		game.start_game()
		game.stage = st
		game.boss_spawned = true
		var b = game.spawn("boss", Vector2(1420, 360))
		game.boss = b
		b.super_wait = 999
		for i in 540:
			game.update_enemies(1.0/60)
			if b.snowman.phase == "idle": break
		game.start_super(b)
		var safe := true
		var previous := -1
		var casts := 0
		var tagged := false
		var cover = b.snowman.cover
		for i in 900:
			var before: int = game.hull_hp
			if cover.beat >= 0:
				game.player = cover.target()
				if cover.blasting() and not tagged: game.player = Vector2(48, 608)
			game.update_enemies(1.0/60)
			if cover.beat != previous and cover.beat >= 0: casts += 1
			previous = cover.beat
			if game.hull_hp < before:
				safe = safe and not tagged and cover.blasting() and before - game.hull_hp == Cover.HIT
				tagged = true
			game.invincible = 0.0
			if not b.super_active: break
		check(casts == (3 if st == 5 else 2) and tagged and safe, "S%d: exposed ship takes 38; a sheltered ship is safe for the remaining blasts" % st)
		check(not b.super_active and cover.beat < 0 and not game.core_closed(b), "S%d: storm ends and core reopens" % st)
		game.queue_free()
		await process_frame

func run_checks() -> void:
	await whiteout_checks()
	await ambush_checks()
	await barrage_checks()
	for w in [1, 4, 8]: await no_floor(w)
	await followups()
	for w in range(1, 19):
		await fight(w, 3)
	await fight(5, 5)
	# The Veilwing's storm throws a tornado at the ship's height on every wingbeat.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(5)
	game.start_game()
	game.stage = 5
	game.boss_spawned = true
	var moth = game.spawn("boss", Vector2(1420, 360))
	game.boss = moth
	for i in range(60 * 5): game.update_enemies(1.0 / 60)
	moth.super_wait = 0.0  # (sf88: due now)
	game.player = Vector2(260, 450)
	var twisters := 0
	var near_ship := true
	for i in range(60 * 6):
		game.invincible = 999
		var before: int = game.bullets.size()
		game.update_enemies(1.0 / 60)
		for b in game.bullets.slice(before):
			if b.get("tornado", false):
				twisters += 1
				if absf(float(b.lane_y) - 450.0) > 5.0: near_ship = false
	check(twisters >= 6 and near_ship and moth.veilwing.storm == moth.super_active, "Tornado storm: %d tornadoes, each at the ship's height" % twisters)
	game.queue_free()
	quit(failures)

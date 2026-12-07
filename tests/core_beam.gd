extends SceneTree
## THE CORE BEAM (sf76): a ship lined up with a boss's weak point for 3 s in a row makes it charge a
## beam down that line. Checked here on the Bloatmaw (and the escape on the slowest hull, on touch):
##   - brief crossings never add up (leaving the line resets the count);
##   - it waits while something else blocks the way out;
##   - the warning lasts 0.9 s; the line turns after the ship (slower than the slowest hull), then
##     holds still for the last 0.35 s;
##   - the marked band is exactly the band that hurts;
##   - it fires for its species-specific duration and hurts at most once (18 HP), never through the grace;
##   - the boss holds its attacks meanwhile, and its weak point stays open;
##   - then it cannot charge again for 6–8 s;
##   - a super attack cancels it, and the count starts again after it;
##   - on touch, the ship (sf107: one hull, one speed; it was the heavy, slowest hull) escapes on the thumb pad if it starts to move a
##     reaction time after the line locks.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func fresh(w: int, mobile: bool = false, hull: String = "standard"):
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = mobile
	root.add_child(game)
	game.set_physics_process(false)
	if "equipment" in game.profile: game.profile.equipment.hull = hull
	game.set_world(w)
	game.start_game()
	game.stage = 1
	game.boss_spawned = true
	game.elapsed = 48
	game.player = Vector2(250, 400)
	var b = game.spawn("boss", Vector2(1420, 360))
	b.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = b
	for i in range(60 * 16):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		game.update_bullets(1.0 / 60)
		if b.boss_arrived() and game.boss_resting(b): break
	game.hull_hp = game.max_hull_hp()
	return game

## One frame with the ship at `at`, firing (so it counts as lined up when it is on the line).
func frame(game, b, at: Vector2, protect: bool = true) -> void:
	if protect: game.invincible = 999
	b.hp = b.max_hp
	game.player = at
	game.fire(at + Vector2(20, 0), Vector2(900, 0), true)
	game.update_enemies(1.0 / 60)
	game.update_bullets(1.0 / 60)

func on_line(b) -> Vector2:
	var eye: Vector2 = b.eye_position()
	return Vector2(clampf(eye.x - 360.0, 60.0, 1200.0), clampf(eye.y, 120.0, 600.0))

## Holds the boss between attacks (so the beam's own rules are what is tested).
func calm(game, b) -> void:
	game.hold_rest(b)

func run_checks() -> void:
	var game = fresh(2)
	# Every campaign form, including the Veilwing, must telegraph and actually deliver a strike.
	var rows := {}
	for species in game.CORE_BEAM_LOOK:
		var look: Dictionary = game.CORE_BEAM_LOOK[species]
		rows[look.row] = true
		var reached := false
		var escaped := true
		for tick in range(1, 91):
			var t := tick / 90.0
			var previous := (tick - 1) / 90.0
			reached = reached or game.CoreStrike.hits(look,Vector2(620,0),12,previous,t,1100)
			escaped = escaped and not game.CoreStrike.hits(look,Vector2(620,30),12,previous,t,1100)
		check(reached and escaped, "%s reaches the ship's lane and leaves its marked edges safe" % species)
	check(rows.size() == 19, "The 19 boss forms have distinct attack sprites")
	var shell: Dictionary = game.CORE_BEAM_LOOK.colossus
	check(not game.CoreStrike.hits(shell,Vector2(620,0),12,0,0.05,1100), "The shell cannot hit ahead of its nose")
	check(not game.CoreStrike.hits(shell,Vector2(620,0),12,0.91,0.95,1100), "The path is safe behind the shell")
	var sickle: Dictionary = game.CORE_BEAM_LOOK.mantis
	check(game.CoreStrike.hits(sickle,Vector2(620,0),12,0.18,0.2,1100) and game.CoreStrike.hits(sickle,Vector2(620,0),12,0.8,0.82,1100), "The scythe crosses the same ship on its outward and return strokes")
	var b = game.boss
	# --- Brief crossings never add up.
	var crossed := false
	for f in range(60 * 12):
		calm(game, b)
		var on: bool = (f % 150) < 120
		frame(game, b, on_line(b) + (Vector2.ZERO if on else Vector2(0, 200)))
		if not game.core_beam.is_empty(): crossed = true
	check(not crossed, "Crossing the line for 2 s at a time never adds up to a beam (the count resets)")
	# --- Something blocking the way out: it waits.
	game.core_align = 0.0
	game.mark_column(300.0, 72.0, "bolt")
	var waited := true
	for f in range(60 * 4):
		calm(game, b)
		game.columns[0].age = 0.0
		frame(game, b, on_line(b))
		if not game.core_beam.is_empty(): waited = false
	check(waited and game.core_align >= 3.0, "While a marked column blocks the way out it waits (lined up %.1f s)" % game.core_align)
	game.columns.clear()
	frame(game, b, on_line(b))
	check(not game.core_beam.is_empty(), "…and charges as soon as the way is clear")
	# Its own marked spots still to be struck count too (the Bloatmaw's spike volley).
	game.core_beam = {}
	game.core_align = game.CORE_ALIGN_TIME
	b.bloat.marks.append({"p": Vector2(-500, 0), "t": 1.0})
	calm(game, b)
	frame(game, b, on_line(b))
	check(game.core_beam.is_empty(), "…and while its own marked volley spots are still to strike")
	b.bloat.marks.clear()
	# --- A full beam: timing, tracking, the lock, the band, the single hit.
	game.core_beam = {}
	game.core_align = 0.0
	game.core_cooldown = 0.0
	var start := -1
	var f0 := 0
	while game.core_beam.is_empty() and f0 < 60 * 6:
		calm(game, b)
		frame(game, b, on_line(b))
		f0 += 1
	start = f0
	check(start >= 60 * 2.95 and start <= 60 * 3.1, "It starts charging after 3 s lined up (%.2f s)" % (start / 60.0))
	var rec := {"warn": 0, "fire": 0, "turned": false, "lock_steady": true, "lock_angle": 0.0, "resting": true, "open": true, "hits": 0, "hull": game.hull_hp, "locked_at": -1.0, "other": false}
	var ship: Vector2 = on_line(b)
	var a0: float = game.core_beam.angle
	var f := 0
	while not game.core_beam.is_empty() and f < 60 * 3:
		var phase: String = game.core_beam_phase()
		# The ship drifts down during the tracking (the line follows), then sits on the locked line.
		if phase == "warn" and not game.core_beam_locked(): ship += Vector2(0, 120.0 / 60.0)
		elif rec.locked_at < 0:
			rec.locked_at = float(game.core_beam.t)
			rec.lock_angle = game.core_beam.angle
			# Sit right on the locked line, where it will fire.
			var ends: Array = game.core_beam_ends()
			ship = ends[0] + (ends[1] - ends[0]).normalized() * 420.0
		if phase == "warn": rec.warn += 1
		if phase == "fire": rec.fire += 1
		if game.core_beam_locked() and absf(float(game.core_beam.angle) - float(rec.lock_angle)) > 0.0001: rec.lock_steady = false
		if not game.boss_resting(b): rec.resting = false
		if not b.weak_open(): rec.open = false
		var before: int = game.hull_hp
		var was_hit: bool = game.core_beam.hit
		# (No protection: every frame of the beam is a chance to hurt the ship. Other shots are
		# cleared, so only the beam can.)
		game.bullets = game.bullets.filter(func(x): return x.friendly)
		game.invincible = 0.0
		b.hp = b.max_hp
		game.player = ship
		game.update_enemies(1.0 / 60)
		game.invincible = 0.0
		if game.hull_hp < before:
			rec.hits += 1
			if game.core_beam.is_empty() or not game.core_beam.hit or was_hit: rec.other = true
		f += 1
	if absf(float(rec.lock_angle) - a0) > 0.01: rec.turned = true
	check(absi(rec.warn - 54) <= 1, "The warning lasts 0.9 s (%d frames)" % rec.warn)
	check(rec.turned, "While marked, the line turns after the ship (%.3f → %.3f rad)" % [a0, rec.lock_angle])
	check(rec.lock_steady and absf(rec.locked_at - (game.CORE_WARN - game.CORE_LOCK)) < 0.02, "…then holds still for the last 0.35 s (locked at %.2f s)" % rec.locked_at)
	check(absi(rec.fire - roundi(60 * game.CORE_BEAM_LOOK.bloat.duration)) <= 1, "The brine volley runs for its configured duration (%d frames)" % rec.fire)
	check(rec.hits == 1 and not rec.other and rec.hull - game.hull_hp == game.CORE_HIT, "A ship sitting in the beam with no grace is hurt once, %d HP (lost %d in %d hits)" % [game.CORE_HIT, rec.hull - game.hull_hp, rec.hits])
	check(game.CORE_HIT >= 15 and game.CORE_HIT <= 20, "The hit is 15–20 HP (%d)" % game.CORE_HIT)
	check(rec.resting, "The boss holds its own attacks while it charges, fires and recovers")
	check(rec.open, "Its weak point stays open throughout")
	check(game.core_cooldown >= game.CORE_COOLDOWN.x and game.core_cooldown <= game.CORE_COOLDOWN.y, "Then a %.1f s cooldown (6–8 s)" % game.core_cooldown)
	# --- The marked band is the band that hurts: the same test draws and hits.
	game.core_beam = {"t": 0.8, "origin": Vector2(900, 360), "angle": PI + 0.2, "hit": false, "style": "beam", "color": Color.WHITE, "fired": false}
	var ends2: Array = game.core_beam_ends()
	var dir: Vector2 = (ends2[1] - ends2[0]).normalized()
	var normal := dir.orthogonal()
	var pad: float = game.ship_pad(12)
	var at: Vector2 = ends2[0] + dir * 500.0
	var edge: float = game.CORE_HALF + pad
	check(game.core_beam_touches(at + normal * (edge - 0.5), pad) and game.core_beam_touches(at - normal * (edge - 0.5), pad), "A ship whose hull touches the marked band's edge is in the beam")
	check(not game.core_beam_touches(at + normal * (edge + 0.5), pad) and not game.core_beam_touches(at - normal * (edge + 0.5), pad), "…and one just clear of it is safe (the band is %.0f px either side)" % game.CORE_HALF)
	check(not game.core_beam_touches(ends2[0] - dir * 40.0, pad), "Behind the beam's start is safe")
	# --- The usual protection: a ship in its grace is not hurt, and still at most once.
	game.core_beam = {}
	game.core_cooldown = 0.0
	game.core_align = game.CORE_ALIGN_TIME
	frame(game, b, on_line(b))
	var hull0: int = game.hull_hp
	while not game.core_beam.is_empty():
		var ends3: Array = game.core_beam_ends()
		game.invincible = 5.0
		b.hp = b.max_hp
		game.player = ends3[0] + (ends3[1] - ends3[0]).normalized() * 420.0
		game.update_enemies(1.0 / 60)
	check(game.hull_hp == hull0, "A ship in its grace (after another hit) is not hurt by the beam")
	# --- The cooldown: lined up the whole time, the next charge waits 6–8 s (and 3 s lined up).
	game.core_align = 0.0
	var cd: float = game.core_cooldown
	var wait := 0
	while game.core_beam.is_empty() and wait < 60 * 14:
		frame(game, b, on_line(b))
		wait += 1
	check(wait / 60.0 >= cd + 2.9, "After a beam, the next can charge only after the cooldown and 3 s lined up again (%.1f s)" % (wait / 60.0))
	# --- A super attack cancels a charge; the count starts again after it.
	check(not game.core_beam.is_empty(), "(a new beam is charging)")
	b.super_active = true
	b.super_length = 99.0
	b.super_plan = []
	frame(game, b, on_line(b))
	check(game.core_beam.is_empty() and game.core_align == 0.0, "A super attack cancels the charge and the count")
	for i in range(60 * 2): frame(game, b, on_line(b))
	check(game.core_align == 0.0, "…nothing counts while it runs")
	b.super_active = false
	game.core_cooldown = 0.0
	frame(game, b, on_line(b))
	check(game.core_align > 0.0 and game.core_align < 0.1, "…and after it ends the count starts from zero (%.2f s)" % game.core_align)
	game.queue_free()
	await process_frame
	# --- The slowest hull on touch escapes, starting a reaction time after the line locks.
	for w in [2, 11, 12]:
		var g2 = fresh(w, true, "standard")
		var b2 = g2.boss
		b2.super_wait = 999.0  # (sf88: no super attack on its clock here)
		var ui = g2.mobile_controls
		ui.sync()
		var speed: float = g2.profile.move_speed() * 1.22 * g2.build.speed_mult()
		g2.core_align = g2.CORE_ALIGN_TIME
		g2.core_cooldown = 0.0
		var hits := 0
		var t_lock := -1.0
		var g := 0
		var hull1: int = g2.hull_hp
		# Line up (moving onto the line), then hold still until the line locks.
		g2.player = on_line(b2)
		while g2.core_beam.is_empty() and g < 120:
			g2.hold_rest(b2)
			g2.fire(g2.player + Vector2(20, 0), Vector2(900, 0), true)
			g2.invincible = 0.0
			g2._physics_process(1.0 / 60)
			g += 1
		var dodge := 1.0
		while not g2.core_beam.is_empty():
			var t: float = g2.core_beam.t
			if g2.core_beam_locked() and t_lock < 0.0:
				t_lock = t
				# The worst case: the ship sits right on the locked line when it locks (moved onto it
				# here, at its own x), then heads for the middle of the screen.
				var ends4: Array = g2.core_beam_ends()
				var d4: Vector2 = (ends4[1] - ends4[0]).normalized()
				g2.player = ends4[0] + d4 * ((g2.player.x - ends4[0].x) / d4.x)
				dodge = 1.0 if g2.player.y < 360.0 else -1.0
				check(g2.core_beam_touches(g2.player, g2.ship_pad(12)), "W%d: (the ship sits right on the line when it locks)" % w)
			# 0.2 s after the lock, the thumb goes to full throw, toward the middle of the screen.
			if t_lock >= 0.0 and t >= t_lock + 0.2: ui.steer(Vector2(0, 75.0 * dodge))
			else: ui.steer(Vector2.ZERO)
			var before2: int = g2.hull_hp
			g2.invincible = 0.0
			g2.stealth = 0.0
			b2.hp = b2.max_hp
			g2.bullets = g2.bullets.filter(func(x): return x.friendly)
			g2._physics_process(1.0 / 60)
			# (Only the beam counts here: other hits are ignored.)
			if g2.core_beam_phase() == "fire" and g2.hull_hp < before2 and g2.core_beam.hit: hits += 1
			if g2.state != "playing": break
		check(hits == 0, "W%d, on touch (%.0f px/s): a thumb that moves 0.2 s after the lock escapes the beam" % [w, speed])
		g2.queue_free()
		await process_frame
	quit(failures)

extends SceneTree
## OPEN CORES (every boss): the weak point is open all fight and closes only for the super attack;
## a ship lined up with it (in front of it, at its height, firing) for 3 s in a row makes the boss
## charge its CORE BEAM (sf76) between its attacks, in its own look; a ship that keeps off the line
## never is; the weak point stays open while it charges and fires. While it cannot be hurt a
## glowing core turns to grey stone (sf68) and an eye shuts. (The beam's timing, band, single hit,
## cooldown, super cancel and escape on mobile: tests/core_beam.gd.)
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func fresh(w: int):
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(w)
	game.start_game()
	game.stage = 1
	game.boss_spawned = true
	game.elapsed = 48
	game.player = Vector2(250, 400)
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	for i in range(60 * 16):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		game.update_bullets(1.0 / 60)
		if b.boss_arrived() and (b.species != "warden" or b.tentacles.phase == "idle"): break
	for i in range(40):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
	return game

## Keeps the ship in front of the weak point (or `off` px off its line), firing.
func fly(game, b, frames: int, off: float, each: Callable) -> void:
	for f in range(frames):
		game.invincible = 999
		b.hp = b.max_hp
		var eye: Vector2 = b.eye_position()
		game.player = Vector2(clampf(eye.x - 320.0, 60.0, 1200.0), clampf(eye.y + off, 120.0, 600.0))
		game.fire(game.player + Vector2(20, 0), Vector2(900, 0), true)
		game.update_enemies(1.0 / 60)
		game.update_bullets(1.0 / 60)
		each.call(f)

func run_checks() -> void:
	var names := {1: "Warden", 2: "Bloatmaw", 3: "Orrery", 4: "Harvester", 5: "Chrysalis", 6: "Mirror Swarm", 7: "Golem", 8: "Grimfrost", 9: "Leviathan", 10: "Phoenix", 11: "Colossus", 12: "Rimetusk", 13: "Thornmantis", 14: "Keelsaw", 15: "Cantor", 16: "Kilnray", 17: "Glacial Strix", 18: "Pyre Djinn"}
	for w in range(1, 19):
		var game = fresh(w)
		var b = game.boss
		var who: String = names[w]
		check(b.weak_open(), "%s: its weak point is open once it has arrived" % who)
		# Lined up with its weak point: the core beam, only after 3 s, only between its attacks.
		var seen := {"start": -1, "open_all": true, "resting": true, "open_in_beam": true, "hurt_in_beam": false, "style_ok": false}
		var look: Dictionary = game.CORE_BEAM_LOOK[b.species]
		fly(game, b, 60 * 16, 0.0, func(f):
			# (sf104: shielded from its super's warning to its end, every super.)
			if not b.weak_open() and b.boss_arrived() and not b.super_shielded(): seen.open_all = false
			if not game.core_beam.is_empty():
				if seen.start < 0:
					seen.start = f
					seen.resting = game.boss_resting(b)
					seen.style_ok = String(game.core_beam.style) == String(look.style)
				if not b.weak_open(): seen.open_in_beam = false
				if not seen.hurt_in_beam and b.weak_hit(b.eye_position() - Vector2(40, 0), b.eye_position() + Vector2(10, 0)): seen.hurt_in_beam = true)
		check(seen.open_all, "%s: it stays open through its attacks" % who)
		check(seen.start >= 0 and seen.resting, "%s: a ship lined up with its weak point makes it charge its core beam, between its attacks" % who)
		check(seen.start >= 60 * 2.95, "%s: …only after 3 s lined up (%.1f s)" % [who, seen.start / 60.0])
		check(seen.style_ok, "%s: …in its own look (%s)" % [who, String(look.style)])
		check(seen.open_in_beam and seen.hurt_in_beam, "%s: its weak point stays open, and can be shot, while it charges and fires" % who)
		# Keeping off the line: never beamed.
		game.core_beam = {}
		game.core_align = 0.0
		game.core_cooldown = 0.0
		var beamed := false
		fly(game, b, 60 * 8, 180.0, func(f):
			if not game.core_beam.is_empty(): beamed = true)
		check(not beamed, "%s: a ship that keeps off its line is never beamed" % who)
		# Its super attack: the weak point closes.
		if w == 1:
			b.tentacles.phase = "idle"
			b.tentacles.special_cooldown = 0.0
			b.tentacles.special_attack(b.eye_position(), game.player, 0.2)
		else:
			# (Between its attacks, so no attack of its own ends the forced super early: the Mirror
			# Swarm's reforming drones end MIRROR IMAGE.)
			if b.species == "mirror": b.mirror.begin("idle", 99.0)
			b.super_active = true
			b.super_length = 99.0
			b.super_plan = []
		for i in range(20):
			game.invincible = 999
			game.update_enemies(1.0 / 60)
		check(not b.weak_open() and not b.weak_hit(b.eye_position() - Vector2(40, 0), b.eye_position() + Vector2(10, 0)), "%s: its weak point closes for its super attack" % who)
		# (sf68) A glowing core turns to grey stone instead of being covered; an eye shuts.
		var rig = b.get(b.species) if b.species != "warden" else null
		if rig != null and "stone" in rig:
			for i in range(30):
				game.invincible = 999
				game.update_enemies(1.0 / 60)
			check(rig.stone > 0.95, "%s: its core turns to grey stone while it cannot be hurt" % who)
		b.super_active = false
		game.queue_free()
		await process_frame
	quit(failures)

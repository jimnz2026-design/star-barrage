extends SceneTree
## READABLE CORES (sf77, core_fx.gd), every boss:
##   - the drawn core area (glow, rim, cover) is its real damage area: points inside the drawn
##     shapes are exactly the points its weak_hit() counts;
##   - its glow shows while it can be hurt and its cover closes only for its super attack;
##   - a hit flashes the core only (the boss itself no longer flashes white);
##   - both layers draw over the boss (after its 3D view).
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

const CoreFx = preload("res://scripts/core_fx.gd")

func run_checks() -> void:
	var names := {1: "Warden", 2: "Bloatmaw", 3: "Orrery", 4: "Harvester", 5: "Chrysalis", 6: "Mirror Swarm", 7: "Golem", 8: "Grimfrost", 9: "Leviathan", 10: "Phoenix", 11: "Colossus", 12: "Rimetusk", 13: "Thornmantis", 14: "Keelsaw", 15: "Cantor", 16: "Kilnray", 17: "Glacial Strix", 18: "Pyre Djinn"}
	var cases := []
	for w in range(1, 19): cases.append([w, 3])
	cases.append([5, 5])
	for pair in cases:
		var w: int = pair[0]
		var st: int = pair[1]
		var game = load("res://scenes/main.tscn").instantiate()
		game.profile_path = ""
		root.add_child(game)
		game.set_physics_process(false)
		game.core_pressure = false
		game.set_world(w)
		game.start_game()
		game.stage = st
		game.boss_spawned = true
		game.elapsed = 48
		game.player = Vector2(160, 640)
		var b = game.spawn("boss", Vector2(1420, 360))
		game.boss = b
		for f in range(60 * 20):
			game.invincible = 999
			b.hp = b.max_hp
			game.update_enemies(1.0 / 60)
			if f > 60 * 6 and b.boss_arrived() and game.boss_resting(b) and b.weak_open(): break
		for i in range(30):
			game.hold_rest(b)
			game.invincible = 999
			b.hp = b.max_hp
			game.update_enemies(1.0 / 60)
		var who: String = "Veilwing" if st == 5 else names[w]
		# The drawn area is the damage area.
		var shapes: Array = CoreFx.shapes(b)
		var agree := 0
		var total := 0
		var hits := 0
		var box := Rect2()
		for s in shapes: box = CoreFx.bounds(s) if box.size == Vector2.ZERO else box.merge(CoreFx.bounds(s))
		box = box.grow(20.0)
		var y := box.position.y
		while y < box.end.y:
			var x := box.position.x
			while x < box.end.x:
				var local := Vector2(x, y)
				var drawn := false
				for s in shapes:
					if CoreFx.inside(s, local): drawn = true
				var hit: bool = b.weak_hit(b.position + local, b.position + local + Vector2(0.01, 0))
				if hit: hits += 1
				if drawn == hit: agree += 1
				total += 1
				x += 2.0
			y += 2.0
		check(hits > 20 and float(agree) / total > 0.995, "%s: the drawn core is its damage area (%d of %d points agree, %d inside)" % [who, agree, total, hits])
		# Layers: two, the last children, so they draw over its body and its 3D view.
		var n: int = b.get_child_count()
		check(b.core_fx.size() == 2 and b.core_fx[0].get_index() == n - 2 and b.core_fx[1].get_index() == n - 1 and b.core_fx[1].material is CanvasItemMaterial, "%s: the cover and glow layers draw over it (glow as added light)" % who)
		check(b.cover_amt < 0.01, "%s: no cover while it can be hurt" % who)
		# A hit: the core flashes, the boss does not.
		b.flash = 0.0
		game.hurt_enemy(b, 3.0)
		check(b.core_flash > 0.0 and b.flash == 0.0, "%s: a hit flashes its core only" % who)
		# Its super: the cover closes.
		if w == 1:
			b.tentacles.phase = "idle"
			b.tentacles.special_cooldown = 0.0
			b.tentacles.special_attack(b.eye_position(), game.player, 0.2)
		else:
			if b.species == "mirror": b.mirror.begin("idle", 99.0)
			b.super_active = true
			b.super_length = 999.0
			b.super_plan = []
		for i in range(40):
			game.hold_rest(b)
			game.invincible = 999
			b.hp = b.max_hp
			game.update_enemies(1.0 / 60)
		check(b.cover_amt > 0.99 and not b.weak_open(), "%s: its cover closes for its super attack" % who)
		# (sf89) No visible cover: its drones stay parted, and no cover layer is drawn.
		if b.species == "mirror": check(b.mirror.shield_open > 0.95, "Mirror Swarm: its drones stay parted (no cage over the gem)")
		check(not CoreFx.SHOW_COVERS, "%s: no shutter or shell is drawn over its core (eyelids still close), its glow just goes out" % who)
		# And opens again after.
		if w == 1: b.tentacles.special_active = false
		else: b.super_active = false
		for i in range(40):
			game.hold_rest(b)
			game.invincible = 999
			b.hp = b.max_hp
			game.update_enemies(1.0 / 60)
		check(b.cover_amt < 0.01, "%s: and opens again after it" % who)
		game.queue_free()
		await process_frame
	quit(failures)

extends SceneTree
## World 9 (The Abyssal Trench): its creatures and the Leviathan (the entrance from the deep, the
## armour plates and the flesh beneath, the marked sweep path its body follows, the lunge lane,
## the dark flash and its orbs, the constricting coil with its escape gap, the final form).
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
func shoot_at(game, boss, at: Vector2) -> int:
	var hp: int = boss.hp
	game.bullets = game.bullets.filter(func(x): return not x.friendly)
	game.fire(at - Vector2(30, 0), Vector2(900, 0), true)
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
		if b.leviathan.phase == "idle": break
	game.bullets.clear()
	return b
## Makes `attack` its next attack and runs frames until `until` returns true.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.leviathan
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
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(8)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 9 and game.backdrop.world == 9, "World select reaches World 9, The Abyssal Trench")
	game._input(right)
	check(game.world == 10, "…and on to World 10, The Ember Sky")
	game.set_world(9)
	game.start_game()
	check(game.monster("scout") == "viper" and game.monster("jelly") == "nautilus" and game.monster("sentry") == "isopod", "Abyssal Trench roles: Viperfish, Nautilus, Isopod")
	check(game.stage_name(1) == "TWILIGHT DROP" and game.stage_name(5) == "LEVIATHAN'S DEEP", "Abyssal Trench sectors are named")
	# --- Creatures.
	var viper = game.spawn("viper", Vector2(900, 300))
	for i in range(60): game.update_enemies(1.0/60)
	check(viper.position.x < 800, "Viperfish dart forward")
	game.bullets.clear()
	game.player = Vector2(300, 500)
	var naut = game.spawn("nautilus", Vector2(1000, 300))
	naut.cooldown = 0.0
	game.update_enemies(1.0/60)
	var bubbles: Array = game.bullets.filter(func(b): return b.get("bubble", false))
	check(bubbles.size() == 3, "A Nautilus releases three bubble mines")
	var initial_distance: float = bubbles[1].p.distance_to(game.player)
	for i in range(90): game.update_bullets(1.0/60)
	check(bubbles[1].p.distance_to(game.player) < initial_distance - 340, "The centre bubble advances toward the pilot's lane")
	game.bullets.clear()
	var iso = game.spawn("isopod", Vector2(1000, 300))
	iso.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var spines: Array = game.bullets.filter(func(b): return b.get("spine", false))
	check(spines.size() == 3, "An Isopod hunches, then flings three spines")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("nautilus", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("isopod", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("viper", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Nautiluses and Isopods drop power-ups; viperfish add shards to the salvage tally")
	# --- The Leviathan: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(300, 400)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.leviathan
	check(boss.species == "leviathan" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[8]) and game.boss_name() == "LEVIATHAN", "The boss is the Leviathan (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.depth < 0.5, "Entrance: it starts far off in the deep")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var roared := false
	for i in range(60 * 12):
		if rig.phase == "enter": game.player = boss.position + rig.head_pos
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if rig.events.has("roar"): roared = true
		if rig.phase == "idle": break
	check(harmless, "Entrance: flying into it does no damage")
	check(roared and rig.phase == "idle" and rig.depth > 0.99, "Entrance: it rises out of the deep and roars")
	game.player = Vector2(300, 400)
	# --- Its plates stand open all fight: the flesh along its spine is bare.
	step(game, 0.1)
	check(boss.weak_open() and rig.exposed_any(), "Its plates stand open from the start: the flesh along its spine is bare")
	var mid: int = rig.spine.size() / 2
	check(rig.shoot(rig.spine[mid] - Vector2(40, 0), rig.spine[mid] + Vector2(10, 0), 1.0) == 3 or rig.shoot(rig.spine[mid] - Vector2(40, 0), rig.spine[mid] + Vector2(10, 0), 1.0) == 1, "Its body stops shots")
	# (sf71) Only a window of OPEN_PLATES plates is open, and it moves along the spine.
	var open_now: Array = []
	for i in range(rig.PLATE_COUNT):
		if float(rig.exposed[i]) > 0.0: open_now.append(i)
	check(open_now.size() == rig.OPEN_PLATES, "A window of %d plates stands open, not all ten (%s)" % [rig.OPEN_PLATES, str(open_now)])
	var target: int = open_now[open_now.size() / 2]
	var dmg := shoot_at(game, boss, boss.position + rig.plate_point(target))
	check(dmg >= 1 and dmg <= 2, "The bared flesh takes a shot's damage, no 1.5× bonus (%d)" % dmg)
	step(game, rig.OPEN_STEP * 2.0 + 0.05)
	var open_later: Array = []
	for i in range(rig.PLATE_COUNT):
		if float(rig.exposed[i]) > 0.0 and rig.in_window(i): open_later.append(i)
	check(open_later.size() == rig.OPEN_PLATES and open_later != open_now, "The window moves along the spine (%s → %s)" % [str(open_now), str(open_later)])
	# The plates close only for its super attack.
	boss.super_active = true
	boss.super_length = 99.0
	step(game, 0.05)
	boss.super_active = false
	check(float(rig.exposed[3]) == 0.0 and float(rig.plate_hp[3]) == rig.plate_max, "Its plates close over for its super attack")
	# --- Sweep: the path is marked, then its head swims exactly along it.
	game.player = Vector2(300, 400)
	var sw := {"marked": 0, "off": 0.0, "path": PackedVector2Array(), "hit": false, "loop": false}
	run_attack(game, boss, "sweep", 600, func(f):
		if rig.phase == "sweep_tell" and not rig.pending.is_empty():
			sw.marked += 1
			sw.path = rig.pending
		if rig.phase == "sweep":
			var best := INF
			for q in sw.path: best = minf(best, rig.head_pos.distance_to(q))
			sw.off = maxf(sw.off, best)
			if rig.head_pos.x < -500.0: sw.loop = true
			if rig.body_hit(rig.head_pos, 0.0): sw.hit = true
		return rig.phase == "recover")
	check(sw.marked > 30, "Sweep: its path is marked before it swims it")
	check(sw.off < 8.0 and sw.loop, "Sweep: its head follows the marked path (%.1f px at most off it) round the far side" % sw.off)
	check(sw.hit, "Sweep: its body is solid")
	# --- Lunge: a lane locked to the ship's height, then straight across.
	game.player = Vector2(300, 250)
	var ln := {"lane": false, "across": false, "ly": 0.0}
	run_attack(game, boss, "lunge", 600, func(f):
		if rig.phase == "lunge_tell" and rig.lane_on:
			ln.lane = true
			ln.ly = rig.lane_y
		if rig.phase == "lunge" and rig.head_pos.x < -640.0 and absf(rig.head_pos.y - ln.ly) < 30.0: ln.across = true
		return rig.phase == "recover")
	check(ln.lane and absf(ln.ly - (250.0 - 360.0)) < 5.0, "Lunge: a red lane locks onto the ship's height")
	check(ln.across, "Lunge: it lunges right across the screen along the lane")
	# --- Flash (sector 2): the sea goes dark and orbs fly.
	var b2 = fresh_boss(game, 2)
	var r2 = b2.leviathan
	var fl := {"dark": 0.0, "volleys": 0, "orbs": 0}
	run_attack(game, b2, "flash", 600, func(f):
		fl.dark = maxf(fl.dark, r2.dark)
		if r2.events.has("orbs"):
			fl.volleys += 1
			fl.orbs = game.bullets.filter(func(x): return x.get("bioorb", false)).size()
		return r2.phase == "recover")
	check(fl.dark > 0.9, "Flash: the sea goes dark")
	check(fl.volleys == 3 and fl.orbs >= 7, "Flash: three volleys of glowing orbs (%d volleys)" % fl.volleys)
	# --- Constrict (sector 3): a coil around the ship, with a gap to escape, then the bite.
	var b3 = fresh_boss(game, 3)
	var r3 = b3.leviathan
	game.player = Vector2(300, 360)
	var cs := {"ring": false, "gap": false, "closed": false, "bite": false}
	run_attack(game, b3, "constrict", 900, func(f):
		if r3.phase == "constrict_tell": cs.ring = r3.ring_c.distance_to(Vector2(300, 360) - b3.position) < 200.0
		if r3.phase == "constrict":
			# Rays out from the middle: one that meets no body is a way out (the gap).
			var free := 0
			for a in range(36):
				var blocked := false
				for rr in range(70, 280, 10):
					if r3.body_hit(r3.ring_c + Vector2.from_angle(a * TAU / 36.0) * rr, 0.0):
						blocked = true
						break
				if not blocked: free += 1
			if free >= 3 and r3.route_s > 900.0: cs.gap = true
			if free == 0: cs.closed = true
		if r3.events.has("bite"): cs.bite = true
		return r3.phase == "recover")
	check(cs.ring, "Constrict: it coils around the ship")
	check(cs.gap, "Constrict: while it tightens there is a gap to escape through")
	check(cs.closed and cs.bite, "Constrict: the coil closes, then it bites the middle")
	# --- Sector 5: the final form.
	var b5 = fresh_boss(game, 5)
	check(game.boss_name() == "DEEP SOVEREIGN" and b5.leviathan.form == 1, "Sector 5: it becomes the DEEP SOVEREIGN")
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[8]), "Sector 5: 220 base HP × the sector multiplier")
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 99999)
	check(game.state == "won" and game.profile.cleared.has(9), "Beating the DEEP SOVEREIGN in sector 5 clears World 9")
	game.queue_free()
	quit(failures)

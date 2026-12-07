extends SceneTree
## World 8 (The Frozen Waste): its creatures and Grimfrost, the evil snowman (the stacking
## entrance, the split snowball lob, the frost-breath cone, the thrown
## head, the sector-5 ice nova, and the snow lids over its frost core).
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
func shoot_core(game, boss) -> int:
	var hp: int = boss.hp
	game.bullets = game.bullets.filter(func(x): return not x.friendly)
	var core: Vector2 = boss.eye_position()
	game.fire(core - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return hp - boss.hp
func fresh_boss(game, sector: int):
	game.start_game()
	game.stage = sector
	game.player = Vector2(300, 420)
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.boss_spawned = true
	step(game, b.snowman.ENTER_TIME + 0.1)
	game.bullets.clear()
	game.columns.clear()
	return b
## Runs one attack from idle (it is chosen next), calling `each` every frame.
func run_attack(game, b, attack: String, frames: int, each: Callable) -> void:
	var rig = b.snowman
	rig.begin("idle", 0.0)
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

func check_whiteout_recovery(game, boss) -> void:
	var rig = boss.snowman
	rig.begin("idle", 1.0)
	game.start_super(boss)
	var blasts := 0
	var was_blasting := false
	for frame in 1000:
		step(game, 1.0/60)
		var blasting: bool = boss.super_active and rig.cover.blasting()
		if blasting and not was_blasting: blasts += 1
		if not boss.super_active: break
		was_blasting = blasting
	if boss.stage < 5:
		check(blasts == 2 and rig.phase != "staggered", "Earlier Grimfrost forms finish Whiteout without staggering")
		return
	check(blasts == 3 and was_blasting and rig.phase == "staggered" and boss.weak_open(), "The third blast ends directly in an exposed stagger")
	check(shoot_core(game, boss) == 2, "A one-damage projectile takes two HP from the staggered core")
	var body: Vector2 = boss.eye_position() + Vector2(0, 95)
	var hp: int = boss.hp
	game.fire(body - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(boss.hp == hp, "A projectile that misses the staggered core deals no damage")
	game.fire_laser(boss.eye_position() - Vector2(250, 0))
	check(hp - boss.hp == 2 * game.laser_damage(boss), "A laser through the staggered core deals double damage")
	var held := true
	for frame in 119:
		step(game, 1.0/60)
		held = held and rig.phase == "staggered" and rig.events.is_empty() and boss.weak_open() and game.core_beam.is_empty()
	step(game, 1.0/60)
	check(held and rig.phase == "idle" and shoot_core(game, boss) == 1, "The opening lasts 120 physics ticks and then core hits return to normal")

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(7)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 8 and game.backdrop.world == 8, "World select reaches World 8, The Frozen Waste")
	game._input(right)
	check(game.world == 9, "…and on to World 9, The Abyssal Trench")
	game.set_world(8)
	game.start_game()
	check(game.monster("scout") == "flurry" and game.monster("jelly") == "wisp" and game.monster("sentry") == "sentinel", "Frozen Waste roles: Flurry, Frost Wisp, Ice Sentinel")
	check(game.stage_name(1) == "WHITE SHELF" and game.stage_name(5) == "GRIMFROST'S PEAK", "Frozen Waste sectors are named")
	# --- Creatures.
	var flurry = game.spawn("flurry", Vector2(900, 300))
	for i in range(60): game.update_enemies(1.0/60)
	check(flurry.position.x < 800, "Flurries spin forward")
	game.bullets.clear()
	game.player = Vector2(300, 500)
	var wisp = game.spawn("wisp", Vector2(1000, 250))
	wisp.cooldown = 0.0
	game.update_enemies(1.0/60)
	var drops: Array = game.bullets.filter(func(b): return b.get("icicle", false))
	check(drops.size() == 1, "A Frost Wisp shoots one icicle")
	var shot: Dictionary = drops[0]
	var heading: Vector2 = shot.v
	check(heading.normalized().dot(shot.p.direction_to(game.player)) > 0.999, "The icicle points at the ship at release")
	game.player = Vector2(300, 180)
	for i in range(30): game.update_bullets(1.0/60)
	check(shot.v.is_equal_approx(heading), "The pilot can dodge the released icicle")
	game.bullets.clear()
	var sentinel = game.spawn("sentinel", Vector2(1000, 250))
	sentinel.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var fan: Array = game.bullets.filter(func(b): return b.get("iceshard", false))
	check(fan.size() == 3 and fan.all(func(b): return b.v.x < 0.0), "An Ice Sentinel flares its eye, then fires a fan of three ice shards")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("wisp", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("sentinel", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("flurry", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Wisps and Sentinels drop power-ups; flurries add shards to the salvage tally")
	# --- Grimfrost: the entrance.
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 330)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.snowman
	check(boss.species == "snowman" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[7]) and game.boss_name() == "GRIMFROST", "The boss is Grimfrost (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.enter_off[0].x > 200.0 and rig.enter_off[2].y < -500.0, "Entrance: its snowballs start off screen")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var thumps := 0
	var ignited := false
	var roared := false
	for i in range(int(rig.ENTER_TIME * 60) + 3):
		game.player = boss.position + rig.torso_c() + Vector2(-20, 0) if rig.phase == "enter" else Vector2(260, 330)
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if rig.events.has("thump"): thumps += 1
		if rig.events.has("ignite"): ignited = true
		if rig.events.has("roar"): roared = true
	check(thumps == 4 and ignited and roared and rig.phase == "idle" and rig.eyes > 0.99 and rig.arm_grow > 0.99, "Entrance: base, torso, head and hat land in turn; its eyes ignite and it roars")
	check(harmless, "Entrance: flying into it does no damage")
	check(rig.body_hit(rig.torso_c(), 0.0) and rig.body_hit(rig.head_c(), 0.0) and not rig.body_hit(Vector2(-600, -200), 0.0), "Touching its snowballs hurts")
	game.player = Vector2(260, 330)
	check(shoot_core(game, boss) == 0 and not boss.weak_open(), "Its frost core is covered by its snow lids")
	# --- Lob (sector 1: one piece, sector 3: three).
	game.bullets.clear()
	game.player = Vector2(300, 420)
	var st := {"marked": false, "thrown": 0, "frags": false, "landed": INF, "opened": false, "damage": 0, "hold": false, "balls": []}
	run_attack(game, boss, "lob", 300, func(f):
		if rig.phase == "lob_tell" and not rig.aim_marks.is_empty(): st.marked = true
		if rig.holding > 0.5: st.hold = true
		if rig.events.has("lob"):
			st.thrown = game.bullets.filter(func(b): return b.get("snowball", false)).size()
			game.player = Vector2(150, 150)
		for b in st.balls:
			if b.get("dead", false): st.landed = minf(st.landed, b.p.distance_to(Vector2(300, 420)))
		st.balls = game.bullets.filter(func(b): return b.get("snowball", false))
		for b in game.bullets:
			if b.get("snowfrag", false): st.frags = true
		if rig.exposed() and not st.opened:
			st.opened = true
			st.damage = shoot_core(game, boss)
		return rig.phase == "idle" and f > 30)
	check(st.hold and st.marked and st.thrown == 1, "Lob: it scoops a snowball, marks the ship and throws it")
	check(st.landed < 60.0 and st.frags, "Lob: it lands on the mark (%.0f px off) and bursts into chunks" % st.landed)
	check(st.opened and st.damage == 1, "After the attack the lids slide open and its core can be hurt")
	var b3 = fresh_boss(game, 3)
	var r3 = b3.snowman
	var pieces := [0]
	run_attack(game, b3, "lob", 200, func(f):
		if r3.events.has("lob"): pieces[0] = game.bullets.filter(func(b): return b.get("snowball", false)).size()
		return r3.phase == "recover")
	check(pieces[0] == 3, "Sector 3: the snowball splits into three pieces")
	for sector in range(1, 6):
		var rotation = preload("res://scripts/snowman_rig.gd").new()
		rotation.configure(sector)
		var choices: Array = []
		for i in 12: choices.append(rotation.next_attack())
		check(not choices.has("icicles") and choices.has("breath") and choices.has("lob"), "Sector %d rotates its regular attacks without falling icicles" % sector)
	# --- Breath: a red cone locked onto the ship, then the blast.
	game.bullets.clear()
	game.player = Vector2(300, 420)
	var br := {"tell": false, "aimed": false, "hit_in": false, "hit_out": true, "dir": Vector2.ZERO}
	run_attack(game, b3, "breath", 300, func(f):
		if r3.phase == "breath_tell":
			br.tell = true
			var o: Vector2 = b3.position + r3.mouth_point()
			br.aimed = absf((Vector2(300, 420) - o).normalized().angle_to(r3.breath_dir)) < 0.05
		if r3.phase == "breath" and r3.breath_power > 0.9:
			var o2: Vector2 = b3.position + r3.mouth_point()
			var inside: Vector2 = o2 + r3.breath_dir * (o2.x - 300.0) / absf(r3.breath_dir.x)
			br.hit_in = r3.breath_hits(inside - b3.position, 0.0)
			if r3.breath_hits(inside + Vector2(0, 160) - b3.position, 0.0): br.hit_out = false
		return r3.phase == "recover")
	check(br.tell and br.aimed, "Breath: a red cone from its mouth is locked onto the ship")
	check(br.hit_in and br.hit_out, "Breath: the blast hurts inside the cone, not outside it")
	# --- Head throw (sector 3+).
	game.bullets.clear()
	game.player = Vector2(300, 420)
	var hd := {"away": false, "reached": INF, "back": false, "open": true, "hurts": false}
	run_attack(game, b3, "headthrow", 400, func(f):
		if r3.head_away:
			hd.away = true
			hd.reached = minf(hd.reached, (b3.position + r3.head_c()).distance_to(Vector2(300, 420)))
			if not b3.weak_open(): hd.open = false
			if b3.body_hit(b3.position + r3.head_c(), b3.position + r3.head_c(), 0.0): hd.hurts = true
		if r3.events.has("catch"): hd.back = true
		return r3.phase == "recover")
	check(hd.away and hd.reached < 40.0 and hd.back, "Head throw: it hurls its head onto the marked spot and it loops back (%.0f px off)" % hd.reached)
	check(hd.open and hd.hurts, "Head throw: the flying head hurts, and its core stays bare until the head is back")
	# --- Sector 5: ABSOLUTE ZERO and its ice nova.
	var b5 = fresh_boss(game, 5)
	var r5 = b5.snowman
	check(game.boss_name() == "ABSOLUTE ZERO" and r5.form == 2, "Sector 5: it becomes ABSOLUTE ZERO")
	game.bullets.clear()
	var rings := [0, 0]
	run_attack(game, b5, "nova", 200, func(f):
		if r5.events.has("nova"):
			rings[0] += 1
			rings[1] = game.bullets.filter(func(b): return b.get("iceshard", false)).size()
		return r5.phase == "recover")
	check(rings[0] == 2 and rings[1] == 32, "Sector 5: its core blazes and fires two rings of ice shards (%d shards)" % rings[1])
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[7]), "Sector 5: 220 base HP × the sector multiplier")
	check_whiteout_recovery(game, b5)
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 9999)
	check(game.state == "won" and game.profile.cleared.has(8), "Beating ABSOLUTE ZERO in sector 5 clears World 8")
	for sector in [1, 3]:
		check_whiteout_recovery(game, fresh_boss(game, sector))
	game.queue_free()
	quit(failures)

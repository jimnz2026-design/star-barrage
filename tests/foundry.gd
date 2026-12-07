extends SceneTree
## World 4 (The Foundry): its creatures and the Harvester — landing entrance, core weak point,
## cannon bursts, claw grab, drill slam and drill barrage.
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
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 4 and game.backdrop.world == 4, "World select reaches World 4, The Foundry")
	game._input(right)
	check(game.world == 5, "…and on to World 5")
	game.set_world(4)
	game.start_game()
	check(game.monster("scout") == "drone" and game.monster("jelly") == "saw" and game.monster("sentry") == "turret", "Foundry roles: Rotor Drone, Buzzsaw, Hover Turret")
	check(game.stage_name(1) == "RUST GATE" and game.boss_name() == "HARVESTER", "Foundry sectors and boss are named")
	# Rotor Drone bobs along in a wave.
	var drone = game.spawn("drone", Vector2(900, 300))
	var ys: Array = []
	for i in range(90):
		game.update_enemies(1.0/60)
		ys.append(drone.position.y)
	check(drone.position.x < 900 and ys.max() - ys.min() > 40.0, "Rotor Drone hovers forward in a wave")
	# Buzzsaw drops to the ground, rolls, and leaps at a ship above it.
	game.player = Vector2(200, 300)
	var saw = game.spawn("saw", Vector2(1000, 300))
	for i in range(60): game.update_enemies(1.0/60)
	check(is_equal_approx(saw.position.y, game.SAW_GROUND) and saw.position.x < 1000, "Buzzsaw drops to the ground and grinds along it")
	var highest: float = saw.position.y
	var closest: float = saw.position.distance_to(game.player)
	for i in range(330):
		game.invincible = 999
		game.update_enemies(1.0/60)
		highest = minf(highest, saw.position.y)
		if is_instance_valid(saw): closest = minf(closest, saw.position.distance_to(game.player))
	check(saw.enraged and highest < 420.0 and closest < 80.0, "Buzzsaw leaps at the ship overhead (peak y %.0f, closest %.0f)" % [highest, closest])
	# Hover Turret paints the ship with a laser sight, then fires.
	game.bullets.clear()
	game.player = Vector2(300, 250)
	var turret = game.spawn("turret", Vector2(1000, 400))
	turret.cooldown = 0.0
	var sighted := false
	for i in range(80):
		game.update_enemies(1.0/60)
		if turret.windup > 0.0: sighted = true
	var slugs: Array = game.bullets.filter(func(b): return b.get("slug", false))
	check(sighted and slugs.size() == 1 and slugs[0].v.x < 0.0 and slugs[0].v.y < 0.0, "Hover Turret aims its laser sight, then fires at the ship")
	# Drops.
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("saw", Vector2(600, 500)), 99)
	game.hurt_enemy(game.spawn("turret", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("drone", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Buzzsaw and Turret drop power-ups; the drone adds shards to the salvage tally")
	# --- The Harvester.
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 330)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.harvester
	check(boss.species == "harvester" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[3]), "Sector 1 boss is the Harvester (100 HP)")
	game.update_enemies(1.0/60)
	var start_top: float = boss.position.y + rig.shoulder().y - rig.HULL_PIVOT.y
	check(rig.phase == "enter" and start_top < -200.0 and rig.thrust > 0.9, "Landing: it starts high above the screen with its thrusters firing")
	var hp: int = boss.hp
	game.bullets.clear()
	var core: Vector2 = boss.eye_position()
	game.fire(core - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(boss.hp == hp, "It cannot be hurt while it is still landing")
	step(game, 2.2)
	var mid_top: float = boss.position.y + rig.shoulder().y - rig.HULL_PIVOT.y
	check(mid_top > start_top + 150.0 and rig.phase == "enter", "Landing: it descends slowly on its thrusters")
	step(game, 4.0)
	check(rig.phase in ["idle", "cannon"] and absf(rig.lift) < 1.0 and rig.core_glow > 0.99, "Landing: it settles, unfolds its arm and lights its core")
	var rest_tip: Vector2 = boss.position + rig.claw_point(rig.DRILL_TIP)
	check(rest_tip.y > 600.0 and rest_tip.x > 900.0, "At rest its claw hangs to the ground on the right")
	# The core in the claw is the weak point; the hull is armored.
	rig.phase = "idle"
	rig.timer = -5.0
	hp = boss.hp
	game.bullets.clear()
	core = boss.eye_position()
	game.fire(core - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(boss.hp < hp, "Shots to the claw's core hurt it")
	hp = boss.hp
	game.bullets.clear()
	var hull_point: Vector2 = boss.position + rig.shoulder() + Vector2(-200, -95)
	game.fire(hull_point - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	check(boss.hp == hp and boss.body_hit(hull_point, hull_point), "The hull is armored but solid")
	check(not boss.body_hit(Vector2(300, 360), Vector2(300, 360)), "Open space is safe")
	# Cannon bursts.
	game.bullets.clear()
	rig.start("cannon")
	var fired := 0
	for i in range(150):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		for ev in rig.events:
			if String(ev).begins_with("bolt:"): fired += 1
	check(fired == rig.burst_count() * 2, "Nose cannons fire %d bolts in bursts" % (rig.burst_count() * 2))
	# Claw grab: marks the ship, lunges there, clamps and sticks (double damage).
	game.bullets.clear()
	game.player = Vector2(260, 330)
	rig.phase = "idle"
	rig.timer = -5.0
	rig.start("grab")
	var reached := INF
	var saw_stuck := false
	for i in range(160):
		game.invincible = 999
		game.update_enemies(1.0/60)
		var pinch: Vector2 = boss.position + rig.claw_point(Vector2(-10, 95))
		reached = minf(reached, pinch.distance_to(Vector2(260, 330)))
		if rig.phase == "stuck" and not saw_stuck:
			saw_stuck = true
			var before: int = boss.hp
			game.hurt_enemy(boss, 2)
			check(boss.hp == before - 4, "While the claw is stuck, the core takes double damage")
	check(reached < 40.0 and saw_stuck, "Claw grab: it lunges its claw to the marked ship (%.0f px)" % reached)
	# Drill slam: harmless while hoisting, then slams to the ground and throws debris.
	game.bullets.clear()
	rig.phase = "idle"
	rig.timer = -5.0
	rig.start("slam")
	var harmless := true
	var impact_tip := Vector2.ZERO
	for i in range(120):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.phase == "slam_tell" and rig.claw_harmful(): harmless = false
		if rig.phase == "planted" and impact_tip == Vector2.ZERO: impact_tip = boss.position + rig.claw_point(rig.DRILL_TIP)
	var debris: Array = game.bullets.filter(func(b): return b.get("debris", false))
	check(harmless, "Hoisting the claw over the ship does no contact damage")
	check(impact_tip.y > 600.0 and absf(impact_tip.x - 260.0) < 60.0 and debris.size() == 5 + game.stage, "Drill slam: the drills hit the ground under the ship and throw debris")
	# Drill barrage (sector 3+): three drills launch and home in, then grow back.
	game.bullets.clear()
	rig.phase = "idle"
	rig.timer = -5.0
	rig.start("drills")
	step(game, 1.9)
	var drills: Array = game.bullets.filter(func(b): return b.get("drill", false))
	check(drills.size() == 3 and rig.drills_gone == [true, true, true], "Drill barrage: all three drills launch at the ship")
	step(game, 4.0)
	check(rig.drills_gone == [false, false, false], "The drills grow back")
	# Faster below 30% HP; sector order; HP by sector.
	var calm: float = rig.idle_time()
	rig.fraction_left = 0.2
	check(rig.idle_time() < calm, "Below 30% HP it attacks faster")
	var late = load("res://scripts/harvester_rig.gd").new()
	late.configure(3)
	check(late.order().has("drills"), "From sector 3 it adds the drill barrage")
	game.start_game()
	game.stage = 5
	var big = game.spawn("boss", Vector2(1420, 360))
	check(big.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[3]), "Sector 5 Harvester has 220 HP")
	game.remove_enemy(big)
	# Beating the Foundry records it.
	game.start_game()
	game.stage = 5
	var final = game.spawn("boss", Vector2(1420, 360))
	game.boss = final
	final.super_count = 1  # (its super attack has run)
	game.hurt_enemy(final, 9999)
	check(game.state == "won" and game.profile.cleared.has(4), "Beating the Harvester in sector 5 clears World 4")
	game.queue_free()
	quit(failures)

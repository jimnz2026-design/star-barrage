extends SceneTree
## Wreck Shoals creatures and Keelsaw's campaign encounters.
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
	var rig = b.crab
	var initial_bow: Rect2 = rig.entrance_wreck_pose(true) * rig.BOW_RECT
	check(initial_bow.position.x + b.position.x > 1280 and rig.tip().x > 1280,
		"Sector %d: wreck and bill start beyond the right edge" % sector)
	var checked_cut := false
	var cleared := false
	var was_clear := false
	for i in range(60 * 6):
		game.invincible = 999
		var was_entering: bool = not rig.active()
		game.update_enemies(1.0/60)
		if not checked_cut and rig.timer >= rig.ENTRY_CUT_TIME - 0.00001:
			var seam: Vector2 = b.position + rig.entrance_wreck_pose(true).origin
			check(rig.tip().distance_to(seam) < 1.0 and not rig.active(), "The bill reaches the keel as it splits")
			checked_cut = true
		if was_entering and rig.active():
			# Inspect the last drawn transforms rather than the idle phase’s reset clock.
			cleared = was_clear
			break
		was_clear = true
		for bow in [true,false]:
			var bounds: Rect2 = rig.entrance_wreck_pose(bow) * (rig.BOW_RECT if bow else rig.STERN_RECT)
			was_clear = was_clear and bounds.position.y + b.position.y > 720
	check(checked_cut and cleared, "Both wreck pieces clear the screen before combat")
	game.bullets.clear()
	b.super_wait = 999.0
	return b
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(13)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 14 and game.backdrop.world == 14, "World select reaches World 14, The Wreck Shoals")
	game._input(right)
	check(game.world == 15, "…and on to World 15")
	game.set_world(14)
	game.start_game()
	check(game.monster("scout") == "shrimp" and game.monster("jelly") == "seamine" and game.monster("sentry") == "cannoncrab", "Wreck Shoals roles: Pistol shrimp, Sea mine, Cannon crab")
	check(game.stage_name(1) == "SUNKEN SHALLOWS" and game.stage_name(5) == "DREAD'S HOLD", "Wreck Shoals sectors are named")
	var planet: Dictionary = game.StarMapData.PLANETS[1]
	check(planet.id == "thalassa" and int(planet.regions[2].world) == 14, "It is Thalassa's third region on the star map")
	# --- Creatures.
	game.player = Vector2(300, 420)
	game.bullets.clear()
	var sh = game.spawn("shrimp", Vector2(1000, 300))
	var cocked := false
	var snaps := 0
	for i in range(200):
		game.update_enemies(1.0/60)
		if sh.windup > 0.0 and game.bullets.is_empty(): cocked = true
		snaps = game.bullets.filter(func(b): return b.get("snapbubble", false)).size()
		if snaps > 0: break
	check(cocked and snaps == 1, "Pistol shrimps cock their claw first (a tell), then snap one bubble")
	var bub: Dictionary = game.bullets.filter(func(b): return b.get("snapbubble", false))[0] if snaps > 0 else {}
	check(not bub.is_empty() and (bub.v as Vector2).normalized().dot((Vector2(300, 420) - (bub.p as Vector2)).normalized()) > 0.8 and (bub.v as Vector2).length() > 450.0, "…fast, at the ship")
	game.bullets.clear()
	var mine = game.spawn("seamine", Vector2(1000, 300))
	mine.cooldown = 0.0
	game.update_enemies(1.0/60)
	check(mine.windup > 0.0 and game.bullets.is_empty(), "A Sea mine's lamp blinks faster first (a tell)")
	for i in range(50): game.update_enemies(1.0/60)
	var rivets: Array = game.bullets.filter(func(b): return b.get("rivet", false))
	check(rivets.size() == 8 and is_instance_valid(mine) and game.enemies.has(mine), "…then spits a ring of eight rivets, and keeps drifting")
	game.bullets.clear()
	var cc = game.spawn("cannoncrab", Vector2(1000, 300))
	check(cc.position.y > 560.0, "Cannon crabs walk on the sand")
	cc.cooldown = 0.0
	for i in range(50): game.update_enemies(1.0/60)
	var lob: Array = game.bullets.filter(func(b): return b.get("cannonball", false))
	check(lob.size() == 1 and lob[0].has("g"), "A Cannon crab's fuse sparks, then it lobs a cannonball")
	var land := false
	for i in range(80):
		game.update_bullets(1.0/60)
		for s in lob:
			if (s.p as Vector2).distance_to(game.player) < 60.0: land = true
	check(land, "…in an arc onto the ship")
	game.start_game()
	game.force_drops = true
	game.hurt_enemy(game.spawn("seamine", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("cannoncrab", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("shrimp", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Sea mines and Cannon crabs drop power-ups; shrimps add shards to the salvage tally")
	for sector in [1,3,5]:
		var boss = fresh_boss(game,sector)
		var rig = boss.crab
		var name_wanted := "KEELSAW PRIME" if sector==5 else "KEELSAW"
		check(game.boss_name()==name_wanted and rig.active(),"Keelsaw arrives in sector %d" % sector)
		check(shoot_at(game,boss,boss.eye_position())>0,"Shots into the amber gills do damage")
		var seen := {}
		for tick in 1800:
			game.invincible=999
			game.update_enemies(1.0/60)
			seen[rig.phase]=true
		check(seen.has("cut") and seen.has("run"),"Saw sweep and charge")
		check(seen.has("swing") == (sector>=3),"Anchor unlocks on the evolved form")
		boss.super_wait=0.0
		for tick in 1200:
			game.update_enemies(1.0/60)
			seen[rig.phase]=true
			if rig.supers>0: break
		check(seen.has("keel_pass") and rig.supers==1 and boss.weak_open(),"Break the Keel completes and reopens the gills")
	check(game.backdrop.world == 14, "The Wreck Shoals backdrop is drawn")
	game.queue_free()
	await process_frame
	print("Shoals checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

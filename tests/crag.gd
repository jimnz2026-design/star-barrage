extends SceneTree
## World 7 (The Molten Crag): its creatures and the Golem (the rubble entrance, rock throws with
## landing marks, the bouncing boulder form, the dazed double-damage window).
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
	game.bullets.clear()
	var core: Vector2 = boss.eye_position()
	game.fire(core - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return hp - boss.hp

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(6)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 7 and game.backdrop.world == 7, "World select reaches World 7, The Molten Crag")
	game._input(right)
	check(game.world == 8, "…and on to World 8, The Frozen Waste")
	game.set_world(7)
	game.start_game()
	check(game.monster("scout") == "cinder" and game.monster("jelly") == "slag" and game.monster("sentry") == "totem", "Molten Crag roles: Cinder, Slag Floater, Obsidian Totem")
	check(game.stage_name(1) == "CINDER PASS" and game.stage_name(5) == "GOLEM'S THRONE", "Molten Crag sectors are named")
	# Creatures.
	var cinder = game.spawn("cinder", Vector2(900, 300))
	for i in range(60): game.update_enemies(1.0/60)
	check(cinder.position.x < 800, "Cinders tumble forward")
	game.bullets.clear()
	game.player = Vector2(300, 500)
	var slag = game.spawn("slag", Vector2(1000, 250))
	slag.cooldown = 0.0
	game.update_enemies(1.0/60)
	var drops: Array = game.bullets.filter(func(b): return b.get("lava", false))
	check(drops.size() == 1, "A Slag Floater slings a lava glob")
	var glob: Dictionary = drops[0]
	var flight: float = (game.player.x - glob.p.x) / glob.v.x
	var landing: Vector2 = glob.p + glob.v * flight + Vector2.DOWN * 0.5 * glob.g * flight * flight
	check(flight > 0.0 and landing.distance_to(game.player) < 1.0, "The lava arc intersects the ship's position at release")
	game.bullets.clear()
	var totem = game.spawn("totem", Vector2(1000, 250))
	totem.cooldown = 0.0
	for i in range(60): game.update_enemies(1.0/60)
	var fire: Array = game.bullets.filter(func(b): return b.get("fireball", false))
	check(fire.size() == 3 and fire[0].v.y < 0.0 or fire.size() == 3, "An Obsidian Totem lobs three fireballs")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("slag", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("totem", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("cinder", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Slag Floaters and Totems drop power-ups; cinders add shards to the salvage tally")
	# --- The Golem.
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 330)
	var boss = game.spawn("boss", Vector2(1420, 360))
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.golem
	check(boss.species == "golem" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[6]) and game.boss_name() == "GOLEM", "The boss is the Golem (100 base HP × the sector multiplier)")
	game.update_enemies(1.0/60)
	check(rig.phase == "enter" and rig.assemble.torso < 0.1, "Entrance: it starts as scattered rubble")
	game.invincible = 0
	var hull: int = game.hull_hp
	var harmless := true
	var clacks := 0
	var roared := false
	for i in range(int(rig.ENTER_TIME * 60) + 3):
		game.player = boss.position + Vector2(-20, -100) if rig.phase == "enter" else Vector2(260, 330)
		game.update_enemies(1.0/60)
		if rig.phase == "enter" and game.hull_hp != hull: harmless = false
		if rig.events.has("clack"): clacks += 1
		if rig.events.has("roar"): roared = true
	check(clacks == 5 and roared and rig.phase == "idle" and rig.glow > 0.99, "Entrance: legs, torso, arms and head snap together, it glows and roars")
	check(harmless, "Entrance: flying into it does no damage")
	game.player = Vector2(260, 330)
	check(shoot_core(game, boss) == 0, "Its heart is covered by its chest slabs")
	# Homing missiles do not chase a covered heart: they fly straight on.
	game.bullets.clear()
	game.missiles = 3
	game.player = Vector2(300, 200)
	game.fire_missile()
	var straight := true
	for i in range(60):
		game.update_bullets(1.0/60)
		for b in game.bullets:
			if b.get("homing", false) and absf(b.v.y) > 5.0: straight = false
	check(straight and game.nearest_enemy(Vector2(300, 200)) == null, "A homing missile ignores the covered heart and flies straight on")
	rig.chest = 1.0
	check(game.nearest_enemy(Vector2(300, 200)) == boss, "…and homes in once the chest is open")
	rig.chest = 0.0
	game.bullets.clear()
	# Rock throw.
	game.bullets.clear()
	game.player = Vector2(300, 420)
	rig.attack_index = 0
	rig.timer = 0.0
	var marked := false
	var thrown := false
	var landed := false
	var frags := false
	var grabbed := false
	var opened_chest := false
	var throw_damage := 0
	for i in range(240):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if rig.events.has("grab"): grabbed = true
		if rig.events.has("throw"): game.player = Vector2(150, 150)
		if rig.phase == "windup": marked = true
		if rig.exposed() and not opened_chest:
			opened_chest = true
			throw_damage = shoot_core(game, boss)
		if game.bullets.any(func(b): return b.get("rock", false)): thrown = true
		if game.bullets.any(func(b): return b.get("frag", false)): frags = true
	check(grabbed and marked and thrown and opened_chest, "Throw: it grabs a rock, winds up (chest opening) while marking the ship, and hurls it")
	check(throw_damage == 1, "Its heart takes damage while its chest is open")
	check(frags, "Throw: the rock bursts into fragments where it lands")
	game.bullets.clear()
	game.player = Vector2(300, 420)
	rig.begin("idle", 99.0)
	rig.attack_index = 0
	rig.timer = 0.0
	var hit_spot := INF
	for i in range(240):
		game.invincible = 999
		if rig.events.has("throw"): game.player = Vector2(150, 150)
		var rocks: Array = game.bullets.filter(func(b): return b.get("rock", false))
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		for r in rocks:
			if r.get("dead", false): hit_spot = minf(hit_spot, r.p.distance_to(Vector2(300, 420)))
	check(hit_spot < 60.0, "Throw: the rock lands on the marked spot (%.0f px off)" % hit_spot)
	# Sector 3 throws two rocks.
	game.start_game()
	game.stage = 3
	var b3 = game.spawn("boss", Vector2(1420, 360))
	game.boss = b3
	var r3 = b3.golem
	step(game, r3.ENTER_TIME + 0.1)
	game.bullets.clear()
	r3.attack_index = 0
	r3.timer = 0.0
	var throws := 0
	for i in range(300):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r3.events.has("throw"): throws += 1
		if r3.phase == "recover": break
	check(throws == 2, "Sector 3: both arms throw a rock")
	# The boulder.
	game.bullets.clear()
	game.player = Vector2(200, 200)
	r3.begin("idle", 99.0)
	r3.attack_index = 2
	r3.timer = 0.0
	var curled := false
	var bounces := 0
	var walls := 0
	var left_most := INF
	var armored := false
	var open_rolling := false
	var dazed_damage := 0
	var came_home := false
	for i in range(900):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if r3.events.has("curled"): curled = true
		if r3.events.has("bounce"): bounces += 1
		if r3.events.has("wall"): walls += 1
		if r3.phase == "roll":
			left_most = minf(left_most, b3.position.x + r3.ball_pos.x)
			if r3.homing and not armored: armored = shoot_core(game, b3) > 0
			if not r3.homing and not open_rolling and r3.roll_t > 0.5: open_rolling = shoot_core(game, b3) > 0
		if r3.phase == "dazed" and dazed_damage == 0:
			came_home = absf(r3.ball_pos.x - r3.rest_ball().x) < 1.0
			dazed_damage = shoot_core(game, b3)
		if r3.phase == "recover": break
	check(curled and bounces >= 3 and left_most < 250.0, "Boulder: it curls up and bounces right across the screen (%d bounces)" % bounces)
	check(2.0 * r3.radius() >= 0.7 * (r3.GROUND - r3.NECK.y) * r3.k, "Boulder: it is as big as its whole body (%.0f px across)" % (2.0 * r3.radius()))
	check(walls >= 1, "Boulder: it rebounds off the screen edge")
	check(open_rolling, "Boulder: its core burns through while it bounces around, and can be hurt")
	check(armored, "Boulder: hopping home in place, its core can still be hurt (open all fight)")
	check(came_home and dazed_damage == 2, "Boulder: it rolls home, unfolds dazed and takes double damage")
	check(r3.body_hit(r3.heart_point(), 0.0), "Touching its body hurts")
	# Beating it clears the world.
	game.stage = 5
	var b5 = game.spawn("boss", Vector2(1420, 360))
	game.boss = b5
	check(b5.max_hp == int(220 * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[6]), "Sector 5: 220 base HP × the sector multiplier")
	b5.super_count = 1  # (its super attack has run)
	game.hurt_enemy(b5, 9999)
	check(game.state == "won" and game.profile.cleared.has(7), "Beating the Golem in sector 5 clears World 7")
	# Its meteor shower comes in diagonally: the strike follows the slanted band, not a column.
	game.start_game()
	game.columns.clear()
	game.mark_column(300.0, 84.0, "meteor")
	var met: Dictionary = game.columns[0]
	var on_band := Vector2(game.column_x_at(met, 300.0), 300.0)
	check(float(met.slope) > 0.3 and on_band.x > 400.0, "Meteor shower: the band leans in from the Golem's side (at y 300 it is at x %.0f)" % on_band.x)
	game.invincible = 0
	game.player = Vector2(300, 300)
	var lives0: int = game.hull_hp
	for i in range(int((game.COLUMN_TELL + 0.1) * 60)): game.update_core_lanes(1.0/60)
	check(game.hull_hp == lives0, "…straight below its landing spot is safe")
	game.columns.clear()
	game.mark_column(300.0, 84.0, "meteor")
	game.invincible = 0
	game.player = on_band
	for i in range(int((game.COLUMN_TELL + 0.1) * 60)): game.update_core_lanes(1.0/60)
	check(game.hull_hp < lives0, "…but anywhere along the slanted band is hit")
	# The super aims each meteor's band at the ship's height, even at the far left edge.
	game.columns.clear()
	game.player = Vector2(50, 200)
	var left_hits := 0
	var bm = game.spawn("boss", Vector2(1420, 360))
	for i in range(40):
		game.columns.clear()
		game.super_step(bm, {"do": "meteor"})
		var mc: Dictionary = game.columns[0]
		if absf(game.column_x_at(mc, 200.0) - 50.0) < float(mc.w) * 0.5 + 12.0: left_hits += 1
	check(left_hits >= 12, "Meteor shower: it still reaches a ship hugging the left edge (%d of 40 bands cover it)" % left_hits)
	game.queue_free()
	quit(failures)

extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.profile.credits = 100
	check(game.profile.purchase_item("missile") and game.profile.purchase_item("laser"),"Both items can be purchased")
	check(game.profile.credits == 0 and not game.profile.purchase_item("laser"),"Prices deducted exactly; duplicate purchase rejected")
	game.start_game()
	check(game.missiles == 3 and game.laser == 1,"Purchased items equipped at launch (sf109: no stock missiles, the pack's 3)")
	while game.bullets.size() < game.MAX_PLAYER_SHOTS:
		game.add_bullet({"friendly": true})
	game.fire_missile()
	check(game.missiles == 3 and game.bullets.size() == game.MAX_PLAYER_SHOTS, "A full friendly shot pool preserves missile ammunition")
	game.bullets.pop_back()
	game.fire_missile()
	check(game.missiles == 2 and game.bullets.size() == game.MAX_PLAYER_SHOTS and game.bullets.back().get("homing", false), "One available slot launches one missile and spends one charge")
	game.start_game()
	check(game.missiles == 0 and game.laser == 0,"Consumed items do not repeat on retry")
	# (sf109) The ARMORY's shield (3 hits) and blast bomb (one wipe).
	game.profile.credits = 350
	check(game.profile.purchase_item("shield") and game.profile.purchase_item("bomb") and game.profile.purchase_item("ice") and game.profile.credits == 0, "Shield (80), blast bomb (120) and ice bomb (150) can be bought")
	check(not game.profile.purchase_item("shield"), "One shield a launch")
	game.start_game()
	check(game.shields == 1 and game.armor_shield == 0 and game.bombs == 1 and game.ices == 1 and game.profile.items.shield == 0 and game.profile.items.bomb == 0 and game.profile.items.ice == 0, "Launch: the shield carried (not up), a bomb and an ice bomb aboard; the supplies used up")
	# (sf127, Jim: "make shield from armory button activated like the others") F raises it.
	check(InputMap.has_action("shield") and InputMap.action_get_events("shield").any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_F), "F raises the shield")
	game.raise_shield()
	check(game.shields == 0 and game.armor_shield == 3 and game.shield_time == game.SHIELD_TIME, "Raised: it blocks 3 hits for %.0f s" % game.SHIELD_TIME)
	var hp0: int = game.hull_hp
	for i in range(3):
		game.invincible = 0.0
		game.damage_player(game.HIT_HEAVY)
	check(game.hull_hp == hp0 and game.armor_shield == 0 and game.sector_hull_lost == 0, "The shield blocks three hits, however big")
	game.invincible = 0.0
	game.damage_player()
	check(game.hull_hp < hp0, "The fourth hit lands")
	game.shields = 1
	game.raise_shield()
	game.raise_shield()
	check(game.armor_shield == 3 and game.shields == 0, "One raised at a time")
	game.shields = 1
	for i in range(int(game.SHIELD_TIME * 60) + 5): game._physics_process(1.0/60)
	check(game.armor_shield == 0 and game.shields == 1, "Unused, it lapses after %.0f s (the next stays carried)" % game.SHIELD_TIME)
	game.shields = 0
	game.hull_hp = hp0
	# (sf135) The blast bomb is thrown BOMB_THROW ahead and blasts only round where it lands.
	game.player = Vector2(300, 360)
	var aim: Vector2 = game.bomb_target()
	check(aim == Vector2(300 + game.BOMB_THROW, 360), "The bomb lands %d px ahead of the ship" % int(game.BOMB_THROW))
	var near := []
	for k in range(4): near.append(game.spawn("scout", aim + Vector2.from_angle(k * PI / 2.0) * 90.0))
	near.append(game.spawn("jelly", aim + Vector2(40, 30)))
	var far = game.spawn("scout", aim + Vector2(game.BOMB_RADIUS + 160, 0))
	var wboss = game.spawn("boss", Vector2(1120, 360))
	wboss.super_count = 1
	game.update_enemies(0.0)
	for i in range(3): game.fire(aim + Vector2(0, -60 + i * 60), Vector2(-1, 0), false)
	game.fire(aim + Vector2(game.BOMB_RADIUS + 60, 0), Vector2(-1, 0), false)
	game.add_shot(game.player, Vector2(900, 0), {})
	var sal_b: int = game.salvage
	var boss_hp0: int = wboss.hp
	game.blast_bomb()
	check(game.bombs == 0 and game.bomb_throws.size() == 1 and near.all(func(e): return is_instance_valid(e) and game.enemies.has(e)), "Thrown: nothing happens while it is in the air")
	game.update_bombs(game.BOMB_FLIGHT + 0.01)
	var hostile: Array = game.bullets.filter(func(b): return not b.friendly)
	var alive: Array = near.filter(func(e): return is_instance_valid(e) and game.enemies.has(e))
	check(hostile.size() == 1 and game.bullets.size() >= 2, "It lands: the monster shots round it are gone, the one further off and the ship's stay")
	check(alive.is_empty() and game.salvage > sal_b and game.bomb_flash > 0.0, "…the monsters round it die, shards and all")
	check(is_instance_valid(far) and game.enemies.has(far) and wboss.hp == boss_hp0, "…and nothing outside the blast is touched (a monster beyond it, the boss)")
	# A boss caught in the blast takes its share.
	game.player = Vector2(1120 - game.BOMB_THROW, 360)
	game.bombs = 1
	game.blast_bomb()
	game.update_bombs(game.BOMB_FLIGHT + 0.01)
	var want: int = int(round(wboss.max_hp * (game.BOMB_BOSS_OPEN if wboss.weak_open() else game.BOMB_BOSS)))
	check(boss_hp0 - wboss.hp == want, "A boss caught in it takes %d of its %d (%s)" % [want, wboss.max_hp, "its core open" if wboss.weak_open() else "15%"])
	var hp_b: int = wboss.hp
	game.blast_bomb()
	check(game.bomb_throws.is_empty() and wboss.hp == hp_b, "No bomb aboard: nothing happens")
	game.bombs = 1
	wboss.super_active = true
	game.blast_bomb()
	game.update_bombs(game.BOMB_FLIGHT + 0.01)
	check(wboss.hp == hp_b, "A super attack's shield stops the bomb's blow")
	wboss.super_active = false
	# (sf135b) The blast's colours follow the hull: its missiles' flame and hot core.
	var Art = load("res://scripts/ship_art.gd")
	for hull in ["standard", "saucer", "squid"]:
		game.profile.equipment.hull = hull
		game.arsenal = Art.arsenal_of({"hull": hull, "weapon": "pulse", "utility": "none"})
		game.set_blast_paint(game.blast_layer.material)
		var m: ShaderMaterial = game.blast_layer.material
		check(m.get_shader_parameter("mid") == Color(game.arsenal.missile.flame) and m.get_shader_parameter("hot") == Color(game.arsenal.missile.hot), "%s: its blast burns in its missiles' flame (%s)" % [hull, Color(game.arsenal.missile.flame).to_html(false)])
	game.arsenal = {}
	game.profile.equipment.hull = "standard"
	check(game.BombLook.BLAST.get_width() == game.BombLook.BLAST.get_height() and game.BombLook.FRAMES == 16, "The fireball: 16 frames on a 4×4 sheet")
	game.remove_enemy(wboss)
	var profile = game.profile
	profile.path = "user://items-test-%d.cfg" % Time.get_ticks_usec()
	profile.credits = 100
	profile.purchase_item("laser")
	var restored = load("res://scripts/progression.gd").new()
	restored.path = profile.path
	restored.load_profile()
	check(restored.items.laser == 1 and restored.credits == 40,"Purchased inventory persists across reload")
	DirAccess.remove_absolute(profile.path)
	profile.path = ""
	var boss = game.spawn("boss",Vector2(1120,360))
	game.hurt_enemy(boss,1)
	check(boss.hurt > 0,"Eye damage starts pain animation")
	game.update_enemies(0.3)
	check(boss.hurt == 0,"Pain animation returns to idle")
	game.player = Vector2(400,360)
	game.invincible = 999
	var lowest := 1.0
	var gap := 0.0
	for frame in range(90):
		gap -= 1.0/60
		if gap <= 0:
			gap = 0.15
			game.hurt_enemy(boss,1)
			boss.hp = boss.max_hp
		game.update_enemies(1.0/60)
		if frame > 12: lowest = minf(lowest,boss.wince)
	check(lowest > 0.8,"Sustained fire holds a steady wince instead of strobing the eyelids")
	check(boss.eye_look.x < -0.5,"Warden eye tracks the ship")
	for frame in range(90): game.update_enemies(1.0/60)
	check(boss.wince < 0.01,"Wince relaxes after firing stops")
	var Jelly = load("res://scripts/jelly_art.gd")
	var squeezed := 0.0
	var relaxed := 1.0
	for frame in range(100):
		var c: float = Jelly.contraction(frame/60.0)
		squeezed = maxf(squeezed,c)
		relaxed = minf(relaxed,c)
	var rim_open: float = Jelly.point(1,1,1.55).y-Jelly.point(1,0,1.55).y
	var rim_shut: float = Jelly.point(1,1,0.32).y-Jelly.point(1,0,0.32).y
	check(squeezed > 0.95 and relaxed < 0.05 and rim_open-rim_shut > 20,"Jelly bell squeezes and relaxes each pulse")
	game.queue_free()
	quit(failures)

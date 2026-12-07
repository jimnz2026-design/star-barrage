extends SceneTree
## The one ship (sf107: its looks change nothing): every weapon skin fires the Pulse cannon, every
## hull is the Standard's, no utilities (the dash comes with the Thrusters skill), and world clears.
const Progression = preload("res://scripts/progression.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func run_checks() -> void:
	# --- (sf107) looks only: every weapon skin fires the Pulse cannon, every hull is the Standard's
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	var p = game.profile
	p.award(99999)
	# (sf131) Looks are earned, not bought: all granted here.
	for id in Progression.GEAR:
		if not p.gear_owned.has(id): p.gear_owned.append(id)
	p.mark_cleared(1); p.mark_cleared(2); p.mark_cleared(3)
	check(p.gear_owned.size() == Progression.GEAR.size(), "All looks can be owned independently")
	for id in Progression.GEAR:
		if Progression.GEAR[id].slot != "weapon": continue
		p.equip_gear(id)
		game.start_game()
		game.bullets.clear()
		game.fire_volley(game.player)
		var ok: bool = game.bullets.size() == 1 and is_equal_approx(game.fire_interval(), p.shot_interval(false)) and is_equal_approx(p.shot_interval(false), 0.15)
		for bl in game.bullets:
			ok = ok and bl.friendly and not bl.get("needle", false) and not bl.get("shell", false) and not bl.get("orb", false) and not bl.get("lance", false)
		check(ok, "%s fires one pulse shot every 0.15 s (looks only)" % Progression.GEAR[id].name)
	for id in Progression.GEAR:
		if Progression.GEAR[id].slot != "hull": continue
		p.equip_gear(id)
		game.start_game()
		check(game.hull_hp == 100 and is_equal_approx(p.move_speed(), 340.0) and is_equal_approx(p.hitbox(), 1.0), "%s: 100 HP, 340 speed, the same hitbox" % Progression.GEAR[id].name)
	# No utilities: no shield, no dash drive (the dash comes with the Thrusters skill only).
	game.start_game()
	game.invincible = 0
	var hull: int = game.hull_hp
	game.damage_player()
	check(game.hull_hp < hull, "No Halo: a hit lands")
	check(not game.can_dash(), "No dash without the Thrusters skill")
	game.build.levels["thrusters"] = 1
	check(game.can_dash(), "…and the Thrusters skill brings it")
	game.invincible = 0
	game.player = Vector2(300, 360)
	game.dash_dir = Vector2.UP
	game.dash()
	var moved_from: Vector2 = game.player
	for i in range(6): game._physics_process(1.0/60)
	check(moved_from.y - game.player.y > 60.0 and game.dash_cooldown > 0.5, "The dash still dashes")
	var h: int = game.hull_hp
	game.dash_time = 0.1
	game.damage_player()
	check(game.hull_hp == h, "Nothing can hit the ship mid-dash")
	game.dash_time = 0.0
	game.build.levels.erase("thrusters")
	p.equip_gear("standard")
	game.start_game()
	game.invincible = 0
	game.player = Vector2(300, 360)
	game.bullets.clear()
	var kh: int = game.hull_hp
	game.fire(Vector2(330, 375), Vector2(-600, 0), false)
	for i in range(8): game.update_bullets(1.0/60)
	check(game.hull_hp == kh - 10, "A shot 15 px off hits the Kestrel (a light shot: 10)")
	# Winning a world records it for the unlocks.
	var fresh = Progression.new()
	fresh.path = ""
	game.profile = fresh
	game.set_world(2)
	game.start_game()
	game.stage = 5
	var boss = game.spawn("boss", Vector2(1000, 360))
	game.boss = boss
	boss.super_count = 1  # (its super attack has run)
	game.hurt_enemy(boss, 9999)
	check(game.state == "won" and fresh.cleared.has(2), "Beating World 2's final boss marks it cleared")
	check(p.ship == "kestrel", "Gear changes keep the shared Kestrel ship")
	game.queue_free()
	quit(failures)

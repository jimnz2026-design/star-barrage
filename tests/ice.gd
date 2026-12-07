extends SceneTree
## (sf135, Jim: "make an ice bomb where everything freezes for some time except you") The ICE BOMB:
## for ICE_TIME s monsters, bosses, their shots and the sector's clock stand still while the ship
## flies, fires and hurts them; one at a time; bought in the ARMORY or into a flight; I or its button.
const Progression = preload("res://scripts/progression.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func run_checks() -> void:
	check(Progression.ITEMS.has("ice") and Progression.ITEMS.ice.name == "ICE BOMB", "The ARMORY sells the ICE BOMB (%d shards)" % int(Progression.ITEMS.ice.cost))
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	check(InputMap.action_get_events("ice").any(func(ev): return ev is InputEventKey and ev.physical_keycode == KEY_I), "I throws the ice bomb")
	game.skills_enabled = false
	game.set_world(1)
	game.start_game()
	game.elapsed = 5.0
	game.ices = 2
	var scout = game.spawn("scout", Vector2(900, 300))
	var boss = game.spawn("boss", Vector2(1120, 360))
	boss.super_count = 1
	game.update_enemies(0.0)
	game.fire(Vector2(700, 420), Vector2(-300, 0), false)
	var shot: Dictionary = game.bullets.filter(func(b): return not b.friendly)[0]
	game.ice_bomb()
	check(game.ices == 1 and game.ice_time == game.ICE_TIME, "Thrown: %.0f s of freeze, one bomb used" % game.ICE_TIME)
	game.ice_bomb()
	check(game.ices == 1, "One freeze at a time")
	var at: Vector2 = scout.position
	var sp: Vector2 = shot.p
	var age0: float = boss.age
	var el0: float = game.elapsed
	game.add_shot(game.player, Vector2(900, 0), {})
	var mine: Dictionary = game.bullets.filter(func(b): return b.friendly)[-1]
	var mine0: Vector2 = mine.p
	for i in range(60): game.simulate(1.0 / 60.0)
	check(scout.position == at and is_equal_approx(boss.age, age0), "Frozen: monsters and the boss stand still")
	check(shot.p == sp, "…their shots hang where they were")
	check(is_equal_approx(game.elapsed, el0), "…and the sector's clock stops (no new waves)")
	check(not game.bullets.has(mine) or mine.p.x > mine0.x + 100, "The ship's own shots fly on")
	check(scout.modulate == game.ICE_TINT and boss.modulate == game.ICE_TINT, "Everything frozen turns icy blue, the boss too")
	var hp0: int = scout.hp
	game.hurt_enemy(scout, 1.0)
	check(scout.hp < hp0 or not is_instance_valid(scout), "Frozen monsters can be shot")
	for i in range(int(game.ICE_TIME * 60)): game.simulate(1.0 / 60.0)
	check(game.ice_time == 0.0 and game.elapsed > el0, "After %.0f s the world moves again" % game.ICE_TIME)
	check(boss.modulate == Color.WHITE and boss.age > age0, "…the boss thaws")
	# The touch button: shown while one is aboard.
	var mc = game.mobile_controls
	check(mc.hits_ice(mc.ice_at()), "The touch ICE button is there while one is aboard")
	mc.queue_redraw()
	await process_frame
	game.ices = 0
	check(not mc.hits_ice(mc.ice_at()), "…and gone when none is")
	# A flight buy (paused) and the sector's end.
	game.paused = true
	game.profile.credits = 1000
	var i_shop: int = game.SHOP_ITEMS.find("ice")
	game._process(0.0)
	game.pause_shop[i_shop].pressed.emit()
	check(game.ices == 1 and game.profile.credits == 1000 - int(Progression.ITEMS.ice.cost), "Bought into the flight from the pause screen")
	game.paused = false
	game.ice_bomb()
	game.next_stage()
	check(game.ice_time == 0.0, "A freeze ends with its sector")
	game.queue_free()
	await process_frame
	print("Ice checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

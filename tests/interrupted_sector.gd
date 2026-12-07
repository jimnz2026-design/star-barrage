extends SceneTree

# Reopen a real pilot file without invoking any pause, save, or shutdown callback.
var save_path := "user://interruption-test-%d.cfg" % OS.get_process_id()
var failures := 0

func _initialize() -> void: call_deferred("run_checks")

func open_game():
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = save_path
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	return game

func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)

func run_checks() -> void:
	var game = open_game()
	game.set_world(3)
	game.profile.items = {"missile": 1, "laser": 1, "shield": 1, "bomb": 1, "ice": 1}
	game.start_game()
	game.missiles = 0
	game.shields = 0
	game.build.take("rapid")
	game.free()
	game = open_game()
	game.resume_saved_sector()
	check(game.state == "playing" and game.world == 3 and game.stage == 1 and game.build.levels.is_empty(), "Cold start restores sector 1 before its first skill pick")
	check(game.missiles == 3 and game.shields == 1 and game.bombs == 1 and game.ices == 1 and game.laser == 1 and game.profile.items.missile == 0, "Packed supplies return aboard without restocking the armory")
	game.build.take("rapid")
	for sector in range(2, 6):
		game.hull_hp = 45
		game.missiles = 2
		game.state = "transition"
		game.enter_results()
		game.continue_sector()
		game.next_stage()
		var entry_hp: int = game.hull_hp
		var entry_credits: int = game.profile.credits
		for attempt in 2:
			game.hull_hp = 4
			game.missiles = 0
			game.build.take("chain")
			game.salvage = 123
			game.elapsed += 20
			if attempt == 1: game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			game.free()
			game = open_game()
			game.resume_saved_sector()
			check(game.state == "playing" and game.stage == sector and game.world == 3 and not game.paused, "Reopen sector %d, attempt %d" % [sector, attempt + 1])
			check(game.hull_hp == entry_hp and game.missiles == 2 and game.build.lv("rapid") == 1 and not game.build.has("chain"), "Entry HP, supplies and build restored exactly")
			check(game.salvage == 0 and game.profile.credits == entry_credits and game.wave == 0 and not game.boss_spawned, "Fresh waves and no duplicate payout")
		if sector == 5: check(game.intro_t == 0 and game.elapsed > 0, "Final boss restarts at its entrance")
	var entry: Dictionary = game.profile.checkpoint.duplicate(true)
	for mode in ["start_tower", "start_daily", "start_boss_rush", "start_laser_wars"]:
		game.call(mode)
		check(game.profile.checkpoint == entry, "%s preserves the campaign entry" % mode)
	game.resume_saved_sector()
	game.boss = game.spawn("boss", Vector2(1120, 360))
	game.boss.super_count = 1
	game.hurt_enemy(game.boss, 999999)
	game.free()
	game = open_game()
	check(not game.has_saved_sector() and game.profile.world_level(3) > 0, "Clearing the final boss retires the checkpoint on disk")
	game.start_game()
	game.quit_region()
	game.free()
	game = open_game()
	check(not game.has_saved_sector(), "Confirmed Quit Region ends the expedition")
	game.free()
	DirAccess.remove_absolute(save_path)
	print("Interrupted sector failures: %d" % failures)
	quit(1 if failures else 0)

extends SceneTree
const Checkpoint = preload("res://scripts/run_checkpoint.gd")
const Pilot = preload("res://scripts/progression.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.start_game()
	game.world = 5
	game.stage = 4
	game.state = "transition"
	game.build.take("orbiters")
	game.build.take("chain")
	game.build.xp = 7
	game.build.pending = 1
	game.build.pending_boss = 1
	game.hull_hp = 48
	game.missiles = 4
	game.laser = 2
	game.profile.credits = 9876
	game.tally = {"total": 321, "salvage": 280}
	game.enter_results()
	check(game.has_saved_sector(), "Sector-clear checkpoint includes a pending skill choice")
	game.results_age = 1.0
	game.save_sector_and_exit()
	check(game.state == "transition", "Pending choices must be completed before Save & Exit")
	game.on_skill_picked("rapid")
	check(game.profile.checkpoint.levels.rapid == 1 and game.profile.checkpoint.build.pending == 0, "Chosen skill updates the checkpoint")
	game.save_exit_button.pressed.emit()
	check(game.state == "title" and game.stage == 4, "Save & Exit does not also trigger Continue")
	check(game.profile.credits == 9876, "Exiting does not pay the sector a second time")
	# Serialize through the real profile format, outside the player's save folder.
	var temp_path := "res://../output/checkpoint-test.cfg"
	game.profile.path = temp_path
	check(game.profile.save_profile(), "Checkpoint writes through the existing atomic profile save")
	var loaded = Pilot.new()
	loaded.path = temp_path
	loaded.load_profile()
	check(Checkpoint.valid(loaded.checkpoint, loaded), "Checkpoint reloads from disk")
	game.profile.path = ""
	game.profile.checkpoint = loaded.checkpoint
	game.profile.items = {"missile": 1, "laser": 1}
	game.profile.credits += 50
	game.profile.equipment.hull = "raptor"
	game.resume_saved_sector()
	check(game.state == "transition" and game.stage == 4 and game.world == 5, "Resume restores the correct boundary")
	check(game.hull_hp == 48 and game.missiles == 4 and game.laser == 2, "Resume preserves health and ammunition without healing twice")
	check(game.build.fusion("tesla") and game.build.has("rapid") and game.build.xp == 7, "Resume preserves fusion, chosen skills and XP")
	check(game.profile.equipment.hull == "standard", "Resume restores the saved equipment")
	check(game.profile.items.missile == 1 and game.profile.items.laser == 1, "Resume does not consume newly packed supplies")
	check(game.profile.credits == 9926, "Resume never rolls the shard wallet back")
	game.continue_sector()
	game.next_stage()
	check(game.stage == 5 and game.final_sector() and game.elapsed >= game.BOSS_TIME - game.FINAL_LEAD - 0.01, "Continuing enters the boss-only final sector")
	check(game.hull_hp == mini(game.max_hull_hp(), 48 + game.HEAL_SECTOR) and game.missiles == 4, "Between-sector recovery is applied exactly once (sf109: hull only, no free missile)")
	check(game.has_saved_sector() and game.profile.checkpoint.entry and game.profile.checkpoint.stage == 4, "Final sector has an entry save")
	game.profile.checkpoint = loaded.checkpoint.duplicate(true)
	game.profile.checkpoint["restart"] = true
	game.resume_saved_sector()
	check(game.state == "playing" and game.stage == 5 and game.hull_hp == mini(game.max_hull_hp(), 48 + game.HEAL_SECTOR) and game.missiles == 4, "Older pause saves open directly in the right sector with one repair")
	game.stage = 2
	game.state = "transition"
	game.daily = true
	check(not game.save_sector_checkpoint(), "Daily runs do not create campaign checkpoints")
	game.daily = false
	game.tower = true
	check(not game.save_sector_checkpoint(), "Tower runs do not create campaign checkpoints")
	game.tower = false
	game.profile.checkpoint = loaded.checkpoint
	game.profile.path = "res://../output/nonexistent-checkpoint-folder/pilot.cfg"
	game.results_age = 1
	game.save_sector_and_exit()
	check(game.state == "transition", "Failed save keeps the run open")
	check(game.profile.checkpoint == loaded.checkpoint, "Failed save preserves the previous checkpoint")
	check(not Checkpoint.valid({"version": 1}, game.profile), "Incomplete checkpoint is rejected safely")
	game.profile.path = ""
	var legacy: Dictionary = loaded.checkpoint.duplicate(true)
	legacy.erase("supply_picks")
	legacy.levels.rockets = 2
	var saved_missiles: int = legacy.flight.missiles
	game.profile.checkpoint = legacy
	game.resume_saved_sector()
	check(not game.build.levels.has("rockets") and game.build.supply_picks == 2 and game.missiles == saved_missiles, "Older armory card levels migrate without granting the supplies again")
	game.save_sector_checkpoint()
	game.resume_saved_sector()
	check(game.build.supply_picks == 2 and game.missiles == saved_missiles, "Supply migration stays settled after another save")
	game.free()
	DirAccess.remove_absolute(temp_path)
	print("Checkpoint failures: %d" % failures)
	quit(1 if failures else 0)

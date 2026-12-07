extends SceneTree
## (sf139, Jim: "Remove all skills gained when player dies and decides to play again") A defeat ends
## the run: flying again starts with no skills, and a sector resumed from a checkpoint is not offered
## again after dying in it.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func results(game) -> void:
	game.state = "transition"
	game.tally = {"total": 10, "salvage": 10}
	game.enter_results()
	game.results_age = 1.0

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.set_world(1)
	game.start_game()
	game.build.take("rapid")
	game.build.take("twin")
	game.stage = 2
	results(game)
	game.continue_sector()
	game.next_stage()
	game.state = "playing"
	game.hurt_hull(99999)
	check(game.state == "lost" and not game.has_saved_sector(), "Shot down in sector 3: nothing to resume")
	game.play_again()
	check(game.state == "playing" and game.stage == 1 and game.build.levels.is_empty(), "FLY AGAIN: sector 1, no skills")
	# A sector saved, resumed, and lost.
	game.stage = 2
	game.build.take("rapid")
	results(game)
	game.save_sector_and_exit()
	check(game.has_saved_sector(), "SAVE & EXIT keeps sector 3 (with its skills) for later")
	game.resume_saved_sector()
	check(game.build.levels.has("rapid") and game.state == "transition" and game.stage == 2, "RESUME: back at sector 2's results, with its skills")
	game.continue_sector()
	game.next_stage()
	game.state = "playing"
	game.hurt_hull(99999)
	check(game.state == "lost" and not game.has_saved_sector() and game.profile.checkpoint.is_empty(), "Shot down in the resumed sector: the checkpoint is gone (no RESUME with its skills)")
	game.play_again()
	check(game.build.levels.is_empty() and game.stage == 1, "FLY AGAIN: a new expedition with no skills")
	# (sf139, Jim: "Also in daily"; sf140) Today's run lost, then flown again: no skills, only today's
	# first pick again, the same as a launch from the home screen.
	game.start_daily()
	check(game.build.levels.is_empty() and game.build.pending == 1 and game.daily_offer == game.Daily.starter(game.Daily.today()), "A daily run starts with no skills, only today's pick of two")
	game.build.take(game.daily_offer[0])
	game.daily_offer = []
	game.build.take("rapid")
	game.state = "playing"
	game.hurt_hull(99999)
	game.play_again()
	check(game.daily and game.state == "playing" and game.build.levels.is_empty() and game.build.pending == 1 and game.daily_offer == game.Daily.starter(game.Daily.today()) and game.world == game.Daily.world(game.Daily.today()), "DAILY AGAIN after a defeat: no skills, today's pick again")
	game.state = "title"
	game.start_daily()
	check(game.build.levels.is_empty() and game.build.pending == 1, "…the same as a launch from the home screen")
	game.queue_free()
	await process_frame
	print("Defeat checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

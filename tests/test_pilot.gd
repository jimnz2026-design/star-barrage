extends SceneTree
## (sf152) TESTING TOOLS > TEST PILOT: every achievement's look and full shards, and OFF puts the
## real save back exactly (a scratch save file, never the player's).
const Progression = preload("res://scripts/progression.gd")
const TestPilot = preload("res://scripts/test_pilot.gd")
const Unlocks = preload("res://scripts/unlocks.gd")
const AchievementsBoard = preload("res://scripts/achievements_board.gd")
const PATH := "user://test_pilot_check.cfg"
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func clean() -> void:
	for f in [PATH, PATH + TestPilot.SUFFIX]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
func run_checks() -> void:
	clean()
	var p = Progression.new()
	p.path = PATH
	p.credits = 120
	p.cleared = [1, 2]
	p.save_profile()
	var gear_before: Array = p.gear_owned.duplicate()
	var have_before: int = AchievementsBoard.tally(p)[0]
	check(not TestPilot.on(p), "A pilot starts without the test pilot")
	check(TestPilot.enable(p) and TestPilot.on(p), "TEST PILOT on")
	var all := AchievementsBoard.tally(p)
	check(all[0] == all[1] and all[1] == Unlocks.GOALS.size(), "Every achievement unlocked (%d/%d)" % all)
	check(p.credits == TestPilot.MAX_SHARDS, "Shards full: %d" % p.credits)
	var again = Progression.new()
	again.path = PATH
	again.load_profile()
	check(again.credits == TestPilot.MAX_SHARDS and AchievementsBoard.tally(again)[0] == all[1], "…saved, so it holds across a restart")
	check(TestPilot.on(again), "…and the tool still reads ON after a restart")
	# Play as the test pilot: spend, clear a world, equip an unlocked hull.
	p.credits -= 500
	p.cleared.append(3)
	p.equipment.hull = "wyrm"
	p.save_profile()
	check(TestPilot.disable(p) and not TestPilot.on(p), "TEST PILOT off")
	check(p.credits == 120 and p.cleared == [1, 2], "…the real save back: 120 shards, worlds 1 and 2")
	check(p.gear_owned == gear_before and AchievementsBoard.tally(p)[0] == have_before, "…and only the looks it had (%d)" % have_before)
	check(p.equipment.hull == "standard", "…flying its own hull again")
	check(not FileAccess.file_exists(PATH + TestPilot.SUFFIX), "…the set-aside copy removed")
	var reread = Progression.new()
	reread.path = PATH
	reread.load_profile()
	check(reread.credits == 120 and reread.gear_owned == gear_before, "…and the file on disk is the real save")
	# An in-memory pilot (no save file, as in the tests and previews) just gets everything.
	var mem = Progression.new()
	mem.path = ""
	check(TestPilot.enable(mem) and mem.credits == TestPilot.MAX_SHARDS and AchievementsBoard.tally(mem)[0] == all[1] and not TestPilot.on(mem), "An in-memory pilot is simply filled")
	# The settings button.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	check(game.has_method("toggle_test_pilot") and not game.test_pilot_on(), "The game has the TEST PILOT switch")
	game.toggle_test_pilot()
	check(game.profile.credits == TestPilot.MAX_SHARDS, "…which fills the pilot")
	check(TestPilot.enable(p), "Seed a legacy installation with Test Pilot enabled")
	var public_game = load("res://scenes/main.tscn").instantiate()
	public_game.profile_path = PATH
	public_game.internal_tools = false
	root.add_child(public_game)
	var menu = public_game.dashboard_node
	menu.navigate("settings")
	check(menu.controls.size() == 4, "Public settings contain Back, Graphics, Touch and Sound")
	menu.navigate("testing")
	public_game.toggle_test_pilot()
	check(menu.page == "settings" and public_game.profile.credits == 120, "Public update loads the original pilot and hides Test Pilot")
	public_game.profile.credits += 5
	public_game.profile.save_profile()
	check(TestPilot.disable(p) and p.credits == 125, "Progress made in the public build persists for the original pilot")
	clean()
	print("Test pilot checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

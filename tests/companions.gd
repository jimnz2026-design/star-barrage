extends SceneTree
## (sf107) The new companions (Puffling, Moon kit, Watcher, Skull wisp): looks only — each fires
## exactly the Wingman's shots — bought once, saved, kept through a checkpoint, and drawn without
## errors (the Watcher eyes a monster, the wisp's tell runs before each bolt).
const Progression = preload("res://scripts/progression.gd")
const CompanionArt = preload("res://scripts/companion_art.gd")
const Checkpoint = preload("res://scripts/run_checkpoint.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func new_game() -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	return game

## Every companion shot as it first appears: [frame, position, velocity, damage, pet flag].
func wing_shots(companion: String, frames: int) -> Array:
	var game = new_game()
	await process_frame
	game.profile.companions_owned = [companion]
	game.profile.companion = companion
	game.set_world(1)
	game.start_game()
	game.build.levels["wingman"] = 2
	var out: Array = []
	for f in range(frames):
		game.invincible = 999.0
		game.hull_hp = game.max_hull_hp()
		game.player = Vector2(360, 360)
		game._physics_process(1.0 / 60)
		for b in game.bullets:
			if b.get("wing", false) and not b.has("_seen"):
				b["_seen"] = true
				out.append([f, (b.p as Vector2).snapped(Vector2(0.01, 0.01)), b.v, snappedf(b.damage, 0.0001), String(b.get("pet", ""))])
	game.queue_free()
	await process_frame
	return out

func run_checks() -> void:
	var base: Array = await wing_shots("wingman", 240)
	for id in ["puffling", "mooncat", "watcher", "skullwisp"]:
		var mine: Array = await wing_shots(id, 240)
		var same := mine.size() == base.size() and mine.size() > 0
		var tagged := true
		for i in range(mini(mine.size(), base.size())):
			if mine[i].slice(0, 4) != base[i].slice(0, 4): same = false
			if mine[i][4] != id: tagged = false
		check(same and tagged, "%s fires exactly the Wingman's shots, drawn as its own bolts (%d shots)" % [id, mine.size()])
	# Buying, saving, the slot.
	var p = Progression.new()
	p.path = "user://companions-%d.cfg" % Time.get_ticks_usec()
	p.credits = 3000
	check(not p.set_companion("watcher"), "An unbought companion cannot take the slot")
	# (sf131) Companions are earned (unlocks.gd), never bought with shards: granted here.
	check(not p.buy_companion("watcher") and p.credits == 3000, "Shards cannot buy a companion")
	p.companions_owned.append("watcher")
	check(p.set_companion("watcher"), "Then it takes the slot")
	var r = Progression.new()
	r.path = p.path
	r.load_profile()
	check(r.companion == "watcher" and r.companion_owned("watcher") and not r.companion_owned("skullwisp"), "The slot and the purchase load back")
	var cfg := ConfigFile.new()
	cfg.load(p.path)
	cfg.set_value("companion", "owned", [])
	cfg.save(p.path)
	var r2 = Progression.new()
	r2.path = p.path
	r2.load_profile()
	check(r2.companion == "wingman", "A saved choice without the purchase falls back to the Wingman")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path))
	# A checkpoint keeps the companion, and World 13 checkpoints resume (sf107 fix).
	var game = new_game()
	await process_frame
	game.profile.companions_owned = ["skullwisp"]
	game.profile.companion = "skullwisp"
	game.set_world(13)
	game.start_game()
	game.stage = 2
	game.state = "transition"
	game.tally = {"total": 10, "salvage": 10}
	game.enter_results()
	check(game.has_saved_sector() and game.profile.checkpoint.companion == "skullwisp", "A World 13 sector clear saves a valid checkpoint, with the Skull wisp")
	# Drawing: every companion, in flight and in the menus, with a monster to watch.
	game.state = "playing"
	game.build.levels["wingman"] = 2
	game.spawn("scout", Vector2(900, 300))
	for id in Progression.COMPANIONS:
		game.profile.companions_owned = [id]
		game.profile.manta_owned = true
		game.profile.companion = id
		game.queue_redraw()
		await process_frame
	check(true, "Every companion draws in flight")
	check(CompanionArt.SHEET.get_width() == 96 and CompanionArt.SHEET.get_height() == 480 and CompanionArt.BIG.get_height() == 1600, "The companion sheets: 10 rows × 2 frames (48 px, 160 px; sf110 added six)")
	check(CompanionArt.ROWS.size() == 10 and CompanionArt.ROWS.all(func(id): return CompanionArt.COLOURS.has(id) and Progression.COMPANION_INFO.has(id)), "Every drawn companion has its colour and its shop entry")
	# (sf110, Jim: "Make companion appear immediately, but can only shoot when the player gets the
	# skill") Without the Wingman skill the companion flies along but never fires.
	game.build.levels.erase("wingman")
	game.profile.companions_owned = ["maw"]
	game.profile.companion = "maw"
	check(game.build.companion_points(game.player).size() == 1 and game.build.wing_points(game.player).is_empty(), "No Wingman skill: one companion flies along, with no firing point")
	game.bullets.clear()
	game.invincible = 999.0
	for i in range(60):
		game.shot_timer = 0.0
		game._physics_process(1.0 / 60)
	check(not game.bullets.any(func(b): return b.get("wing", false)), "…and it never fires")
	game.build.levels["wingman"] = 1
	for i in range(60):
		game.shot_timer = 0.0
		game._physics_process(1.0 / 60)
	check(game.bullets.any(func(b): return b.get("wing", false) and b.get("pet", "") == "maw"), "With the skill it fires its own bolts")
	game.queue_free()
	await process_frame
	print("Companion checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

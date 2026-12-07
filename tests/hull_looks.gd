extends SceneTree
## (sf151) The hull draws what the build holds: each skill's look says where and when it draws
## (hulls/skills/skill.gd), and the game never names a skill to draw it.
const Hulls = preload("res://scripts/hulls/hull_registry.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func ids(looks: Array) -> Array:
	return looks.map(func(l): return l.id)
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	var build = game.build
	# The game's drawing names no skill (a new skill needs only its look).
	for path in ["res://scripts/game_draw.gd", "res://scripts/game.gd", "res://scripts/game_combat.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check(src.find("skill(\"") < 0, "%s draws no skill by name" % path.get_file())
	for hull_id in ["standard", "hive", "seraph", "wyrm"]:
		var h = Hulls.of({"hull": hull_id})
		build.levels = {}
		check(h.looks(build, "under").is_empty() and h.looks(build, "over").is_empty() and h.shot_looks(build).is_empty(), "%s: an empty build draws nothing round the ship" % hull_id)
		build.levels = {"orbiters": 2, "chain": 1, "freeze": 1, "turret": 1, "deflector": 1, "rapid": 1, "ricochet": 1, "burn": 1, "seekers": 1}
		check(ids(h.looks(build, "under")) == ["tesla", "freeze", "orbiters"], "%s: TESLA RING, the cold ring, then the drones, under the companions (%s)" % [hull_id, ids(h.looks(build, "under"))])
		check(ids(h.looks(build, "over")) == ["turret", "deflector"], "%s: the turret, then the Deflector ring, over them" % hull_id)
		check(ids(h.looks(build, "hull")) == ["rapid"], "%s: Rapid Fire's vents on the ship" % hull_id)
		var flags: Array = h.shot_looks(build).map(func(p): return p[0])
		flags.sort()
		check(flags == ["bounced", "kink", "reflected", "seeker"], "%s: shots marked by WILDFIRE, Ricochet, REFLECTOR and Seekers (%s)" % [hull_id, flags])
		var marks: Array = h.marks().map(func(p): return p[0])
		check(marks == ["burn", "chill"], "%s: monsters' burning and chill marks, embers first" % hull_id)
		build.levels.erase("chain")
		check(not ids(h.looks(build, "under")).has("tesla"), "%s: a build change drops TESLA RING" % hull_id)
	print("Hull look checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

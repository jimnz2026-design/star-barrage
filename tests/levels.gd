extends SceneTree
## (sf128) Three levels per region (Jim: "give each region three levels of difficulty and on the
## map, show an indicator what level the player already finished"): levels cleared and picked per
## world in the profile (saved; older saves count a cleared world as level 1), each level opening
## the next; what a level changes (faster monsters and bosses, harder hits, a little more boss
## health, more shards; level 1 everywhere outside the campaign); clearing a world's final sector
## clears its level; checkpoints keep the level; the star map's rings and level buttons.
const P = preload("res://scripts/progression.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func press_key(sm, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	sm.key(ev)

func run_checks() -> void:
	# --- The profile: levels cleared and picked, each opening the next.
	var p = P.new()
	p.path = "user://levels-test-%d.cfg" % randi()
	check(p.world_level(16) == 0 and p.level_open(16) == 1 and p.level_pick(16) == 1, "A new pilot: nothing cleared, level 1 open and picked")
	p.set_level_pick(16, 3)
	check(p.level_pick(16) == 1, "A locked level cannot be picked")
	p.mark_level(16, 1)
	check(p.world_level(16) == 1 and p.level_open(16) == 2 and p.cleared.has(16), "Level 1 cleared: the world counts as cleared and level 2 opens")
	check(p.level_pick(16) == 2, "…and the next level is picked by default")
	p.set_level_pick(16, 1)
	check(p.level_pick(16) == 1, "An open level can be picked again")
	p.mark_level(16, 3)
	p.mark_level(16, 2)
	check(p.world_level(16) == 3 and p.level_open(16) == 3, "The highest level cleared is kept (3, then 2)")
	check(p.level_pick(16) == 3, "Clearing a level picks the next one (here the top)")
	p.set_level_pick(16, 1)
	p.cleared.append(4)
	p.save_profile()
	var q = P.new()
	q.path = p.path
	q.load_profile()
	check(q.world_level(16) == 3 and q.level_pick(16) == 1 and q.world_level(4) == 1, "Levels and picks survive reload; an old save's cleared world is level 1 (%d, %d, %d)" % [q.world_level(16), q.level_pick(16), q.world_level(4)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path))
	# --- The game.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(16)
	game.profile.world_levels = {16: 2}
	game.profile.level_picks = {16: 3}
	game.start_game()
	check(game.difficulty == 3 and game.run_level() == 3, "A run flies the level picked for its world")
	game.stage = 1
	var b = game.spawn("boss", Vector2(1420, 360))
	var hp1 := int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[15] * game.LEVEL_BOSS_HP[2])
	check(b.max_hp == hp1, "Level 3: its boss has a little more health (%d)" % b.max_hp)
	game.remove_enemy(b)
	game.invincible = 0.0
	var hull0: int = game.hull_hp
	game.damage_player(game.HIT_NORMAL)
	check(hull0 - game.hull_hp == int(round(game.HIT_NORMAL * game.LEVEL_DAMAGE[2])), "Level 3: a hit costs half as much again (%d)" % (hull0 - game.hull_hp))
	var c0: int = game.profile.credits
	game.bank_shards(100)
	check(game.profile.credits - c0 == int(round(100 * game.build.shard_mult() * game.LEVEL_SHARDS[2])), "Level 3: shards pay double (%d)" % (game.profile.credits - c0))
	# Monsters and bosses act faster: their clocks run LEVEL_SPEED fast.
	game.start_game()
	game.stage = 3
	b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.boss_spawned = true
	var t0: float = b.kilnray.clock
	game.update_enemies(0.1)
	check(absf(b.kilnray.clock - t0 - 0.1 * game.LEVEL_SPEED[2]) < 0.001, "Level 3: the boss acts %.2f× as fast" % game.LEVEL_SPEED[2])
	game.remove_enemy(b)
	# Even at the fastest difficulty the lock cue leaves room to evade the nose.
	var reach: float = game.profile.move_speed() * game.KilnrayRig.Glasswake.LOCK / game.LEVEL_SPEED[2]
	check(reach > 90.0, "Highest difficulty gives the ship time to move after the jaw snap")
	# The other modes are always level 1.
	game.start_daily()
	check(game.run_level() == 1, "A daily run is level 1")
	game.start_boss_rush()
	check(game.run_level() == 1, "The Boss Rush is level 1")
	game.start_tower()
	check(game.run_level() == 1, "The Boss Tower is level 1")
	# --- Checkpoints keep the level.
	game.set_world(16)
	game.profile.level_picks = {16: 2}
	game.start_game()
	check(game.difficulty == 2, "Level 2 picked")
	var data: Dictionary = game.RunCheckpoint.capture(game)
	game.difficulty = 1
	game.RunCheckpoint.restore(game, data)
	check(game.difficulty == 2 and int(data.difficulty) == 2 and game.RunCheckpoint.valid(data, game.profile), "A checkpoint keeps its level")
	data.erase("difficulty")
	game.RunCheckpoint.restore(game, data)
	check(game.difficulty == 1 and game.RunCheckpoint.valid(data, game.profile), "…an older one (no level) is level 1")
	# --- Downing a world's final boss clears the level flown, opening the next.
	game.profile.world_levels = {16: 1}
	game.profile.level_picks = {16: 2}
	game.start_game()
	game.stage = 5
	b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	game.boss_spawned = true
	for i in range(60 * 5):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if b.kilnray.phase == "idle": break
	b.super_count = 1
	game.hurt_enemy(b, 999999)
	check(game.state == "won" and game.profile.world_level(16) == 2 and game.profile.level_open(16) == 3, "Level 2 of World 16 cleared: level 3 opens (%s, %d)" % [game.state, game.profile.world_level(16)])
	# --- The star map: rings for the levels cleared; level buttons; ENTER flies the level picked.
	game.state = "title"
	game.profile.world_levels = {16: 2, 4: 3, 11: 0}
	game.profile.level_picks = {}
	game.set_world(16)
	game.open_map()
	await process_frame
	var sm = game.star_map
	sm.view = "planet"
	sm.planet = 3
	sm.region = 2
	sm.refresh()
	check(sm.world_at(3, 2) == 16 and sm.cleared_level(16) == 2 and sm.cleared_level(4) == 3 and sm.cleared_level(11) == 0, "The map knows each region's highest level cleared (rings: silver, gold, none)")
	check(sm.level == 1, "Nothing picked there yet: level 1 is shown (an older save never jumps a level by itself)")
	game.profile.level_picks = {16: 3}
	sm.refresh()
	check(sm.level == 3, "…else the level last picked (3)")
	# (sf179, Jim: "Make players choose what level to play after choosing a world") CHOOSE LEVEL
	# (or ENTER) opens the level chooser; the level is chosen there.
	check(sm.go_button.text.contains("CHOOSE LEVEL") and not sm.choosing, "The region's button is CHOOSE LEVEL")
	sm.go_button.pressed.emit()
	check(sm.choosing and game.state == "map" and not sm.go_button.visible, "…which opens the level chooser (nothing flies yet)")
	var left := InputEventAction.new()
	left.action = "left"
	left.pressed = true
	sm.key(left)
	check(sm.level == 2 and game.profile.level_pick(16) == 2, "LEFT moves to level 2 (and remembers it)")
	var esc := InputEventAction.new()
	esc.action = "pause_game"
	esc.pressed = true
	sm.key(esc)
	check(not sm.choosing and sm.view == "planet" and game.state == "map", "ESC closes the chooser, back on the planet")
	sm.region = 1
	sm.refresh()
	check(sm.world_at(3, 1) == 11 and sm.level == 1, "The Iron Front: nothing cleared, level 1")
	sm.confirm()
	press_key(sm, KEY_3)
	check(sm.choosing and game.state == "map", "…its level 3 is locked (key 3 does nothing)")
	sm.tap(sm.level_rect(2).get_center())
	check(sm.choosing and game.state == "map" and sm.level == 1, "…a tap on its locked level 2 does nothing")
	sm.tap(Vector2(40, 400))
	check(not sm.choosing and game.state == "map", "A tap outside the chooser closes it")
	sm.region = 2
	sm.refresh()
	sm.confirm()
	sm.tap(sm.level_rect(2).get_center())
	check(game.state == "playing" and game.world == 16 and game.difficulty == 2, "A tap on an open level flies it (World 16, level 2)")
	game.queue_free()
	await process_frame
	print("Levels checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

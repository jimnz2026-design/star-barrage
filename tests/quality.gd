extends SceneTree
## GRAPHICS QUALITY, FRAME STATS AND SHOT BUDGETS:
##   - LOW graphics renders the 3D bosses at 0.6× resolution without antialiasing (parked warm
##     views follow a change) and thins particles, drawing the same random numbers as HIGH.
##   - The setting and the FRAME STATS overlay are saved with the pilot.
##   - Frame stats: percentiles, spikes, the moment of play each frame belongs to, the report.
##   - Every shot goes through one place with a budget per side: no attack floods the screen,
##     and the player's shots never use up the monsters' budget.
const Quality = preload("res://scripts/quality.gd")
const FrameStats = preload("res://scripts/frame_stats.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func new_game(w: int):
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(w)
	return game

func run_checks() -> void:
	# --- Shot budgets.
	var game = new_game(1)
	game.start_game()
	game.bullets.clear()
	for i in range(400): game.fire_spore(Vector2(600, 300), Vector2(-100, 0))
	var enemy: int = game.bullets.filter(func(b): return not b.friendly).size()
	check(enemy == game.MAX_ENEMY_SHOTS, "A flood of monster shots stops at the monsters' budget (%d)" % enemy)
	game.bullets.clear()
	for i in range(300): game.fire(Vector2(200, 300), Vector2(900, 0), true)
	var mine: int = game.bullets.filter(func(b): return b.friendly).size()
	for i in range(100): game.fire_spore(Vector2(600, 300), Vector2(-100, 0))
	enemy = game.bullets.filter(func(b): return not b.friendly).size()
	check(mine == game.MAX_PLAYER_SHOTS and enemy == 100, "The player's shots have their own budget (%d) and never use up the monsters' (%d)" % [mine, enemy])
	game.bullets.clear()
	for i in range(10): game.fire_spore(Vector2(600, 300), Vector2(-100, 0))
	check(game.bullets.size() == 10, "After the screen is cleared, shots are allowed again")
	# (sf98: game.gd is split into layers, game_*.gd: all of them.)
	var src := ""
	for f in ["game_base", "game_sectors", "game_bosses", "game_combat", "game_draw", "game"]: src += FileAccess.get_file_as_string("res://scripts/%s.gd" % f)
	check(src.count("bullets.append(") == 1 and src.count("add_bullet(") >= 50, "Every shot in the game goes through add_bullet (%d calls)" % src.count("add_bullet("))
	# --- Particles: LOW halves them and draws the same random numbers.
	game.sparks.clear()
	game.rng.seed = 77
	game.burst(Vector2(400, 300), Color.WHITE, 12)
	var high_n: int = game.sparks.size()
	var high_next: float = game.rng.randf()
	game.set_quality(true)
	game.sparks.clear()
	game.rng.seed = 77
	game.burst(Vector2(400, 300), Color.WHITE, 12)
	var low_n: int = game.sparks.size()
	var low_next: float = game.rng.randf()
	check(high_n == 12 and low_n == 6 and high_next == low_next, "LOW graphics halves particles (%d → %d), drawing the same random numbers" % [high_n, low_n])
	check(game.backdrop.stars.size() == 35, "LOW graphics halves the background's drifting particles")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT, "LOW graphics draws the 2D playfield at 1280×720 and scales it up")
	game.set_quality(false)
	check(game.backdrop.stars.size() == 70, "HIGH graphics restores them")
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "HIGH graphics draws the 2D at the screen's full resolution")
	game.queue_free()
	await process_frame
	# --- The 3D bosses' render resolution and antialiasing.
	game = new_game(12)
	game.start_game()
	await process_frame
	var parked = game.View3D.spare.get("mammoth")
	check(parked != null and parked.vp.size == Vector2i(1280, 720) and parked.vp.msaa_3d == Viewport.MSAA_2X, "HIGH: the 3D boss view renders at 1280×720 with 2× antialiasing")
	game.set_quality(true)
	check(parked.vp.size == Vector2i(768, 432) and parked.vp.msaa_3d == Viewport.MSAA_DISABLED, "LOW: the parked warm view drops to 768×432 without antialiasing")
	game.stage = 1
	game.boss_spawned = true
	var b = game.spawn("boss", Vector2(1420, 360))
	game.boss = b
	await process_frame
	check(b.view3d.vp.size == Vector2i(768, 432) and b.view3d.vp.msaa_3d == Viewport.MSAA_DISABLED, "LOW: the boss renders at 768×432 without antialiasing")
	# --- Frame stats: the moment of play.
	check(game.frame_context() == "entrance", "Frame stats: a boss walking in is its entrance")
	for i in range(60 * 8):
		game.invincible = 999
		game.update_enemies(1.0 / 60)
		if b.boss_arrived(): break
	check(game.frame_context() == "boss", "Frame stats: then the fight")
	b.super_active = true
	check(game.frame_context() == "super", "Frame stats: its super attack")
	b.super_active = false
	game.set_quality(false)
	check(b.view3d.vp.size == Vector2i(1280, 720), "HIGH again: the boss's view follows the setting")
	game.queue_free()
	await process_frame
	# --- Frame stats: the numbers and the report.
	var a := PackedFloat32Array()
	for i in range(99): a.append(16.0)
	a.append(50.0)
	var s := FrameStats.summarize(a)
	check(s.n == 100 and absf(s.avg - 16.34) < 0.01 and s.worst == 50.0 and s.spikes == 1 and s.p99 == 50.0, "Frame stats: average, 99th percentile, worst frame and spikes")
	var fs := FrameStats.new()
	for i in range(50): fs.add("waves", 16.0)
	for i in range(10): fs.add("super", 40.0)
	var path := "user://test_frame_stats.txt"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	fs.save("first", path)
	fs.save("second", path)
	var text := FileAccess.get_file_as_string(path)
	check(text.begins_with("second") and text.contains("first") and text.contains("super") and text.contains("spikes(>=33ms) 10"), "Frame stats: each sector's report is saved, newest first")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# --- Where the time goes: each frame's costs by moment of play, in the report and the overlay.
	fs = FrameStats.new()
	for i in range(10):
		fs.add("boss", 20.0)
		fs.add_cost("boss", {"logic": 2.0, "steps": 1.0, "draw": 3.0, "render": 4.0, "gpu": 8.0, "calls": 90})
	var cc: Dictionary = fs.context_cost("boss")
	var avg := FrameStats.average(fs.recent_costs)
	check(is_equal_approx(cc.draw, 3.0) and is_equal_approx(avg.gpu, 8.0) and fs.report("x").contains("logic  2.0 ms (1.0 steps)  draw  3.0  render  4.0  gpu  8.0  calls 90"), "Frame stats: where each frame's time goes (simulation, drawing, renderer, GPU, draw calls)")
	var mg = load("res://scenes/main.tscn").instantiate()
	mg.profile_path = ""
	mg.mobile_mode = true
	root.add_child(mg)
	check(Engine.max_fps == 60, "On phones the game runs at 60 fps at most")
	mg.start_game()
	mg.set_physics_process(false)
	mg._physics_process(1.0 / 60)
	mg._physics_process(1.0 / 60)
	check(mg.logic_steps == 2 and mg.logic_us > 0 and mg.frame_cost().steps == 2.0, "The simulation's steps and time are counted for the frame stats")
	mg.queue_free()
	await process_frame
	Engine.max_fps = 0
	check(int(ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame")) == 4, "After a slow frame the game catches up at most 4 steps, instead of spiralling")
	# --- AUTO graphics: a first guess from the device, then it drops to LOW if frames run slow.
	var G = load("res://scripts/game.gd")
	var gb := 1073741824
	check(not G.device_guess(false, "Intel(R) Arc(TM) Graphics", 16 * gb), "AUTO: computers start on HIGH")
	check(not G.device_guess(true, "Adreno (TM) 825", 12 * gb) and not G.device_guess(true, "Mali-G720-Immortalis MC12", 8 * gb), "AUTO: phones with a recent high-end graphics chip start on HIGH")
	check(G.device_guess(true, "Adreno (TM) 619", 6 * gb) and G.device_guess(true, "Mali-G57 MC2", 8 * gb) and G.device_guess(true, "PowerVR Rogue GE8320", 4 * gb), "AUTO: older or budget phones start on LOW")
	check(G.device_guess(true, "Adreno (TM) 740", 4 * gb), "AUTO: a phone with under 6 GB of memory starts on LOW")
	var ag = load("res://scenes/main.tscn").instantiate()
	ag.profile_path = ""
	root.add_child(ag)
	ag.set_physics_process(false)
	check(ag.profile.graphics == "auto" and not Quality.low and ag.graphics_label() == "AUTO (HIGH)", "AUTO on a computer: HIGH")
	ag.start_game()
	for i in range(ag.AUTO_WINDOW + 30):
		ag.frame_stats.add("waves", 16.7)
		ag.check_auto_graphics()
	check(not Quality.low, "AUTO: smooth frames stay on HIGH")
	ag.auto_frames = 0
	for i in range(ag.AUTO_WINDOW + 30):
		ag.frame_stats.add("waves", 33.3 if i % 10 == 0 else 16.7)
		ag.check_auto_graphics()
	check(not Quality.low, "AUTO: a missed refresh now and then stays on HIGH")
	ag.auto_frames = 0
	for i in range(ag.AUTO_WINDOW + 30):
		ag.frame_stats.add("waves", 33.3 if i % 4 == 0 else 16.7)
		ag.check_auto_graphics()
	check(Quality.low and ag.profile.auto_low == 1, "AUTO (sf144): a flight that keeps stuttering (a quarter of its frames missed) switches to LOW")
	ag.cycle_graphics()
	ag.cycle_graphics()
	ag.cycle_graphics()
	check(ag.profile.graphics == "auto" and not Quality.low, "…and AUTO chosen again tries HIGH afresh")
	ag.auto_frames = 0
	for i in range(ag.AUTO_WINDOW + 30):
		ag.frame_stats.add("waves", 16.7 if i % 5 == 0 else 30.0)
		ag.check_auto_graphics()
	check(Quality.low and ag.profile.auto_low == 1 and ag.auto_note > 0.0 and ag.graphics_label() == "AUTO (LOW)", "AUTO: a few seconds of slow frames switch to LOW, remembered, with a note")
	ag.cycle_graphics()
	check(ag.profile.graphics == "high" and not Quality.low, "GFX cycles AUTO → HIGH")
	ag.auto_frames = 0
	for i in range(ag.AUTO_WINDOW + 30):
		ag.frame_stats.add("waves", 30.0)
		ag.check_auto_graphics()
	check(not Quality.low, "HIGH chosen by hand stays HIGH however slow")
	ag.cycle_graphics()
	check(ag.profile.graphics == "low" and Quality.low, "…→ LOW")
	ag.cycle_graphics()
	check(ag.profile.graphics == "auto" and ag.profile.auto_low == 0 and not Quality.low, "…→ AUTO, which guesses afresh (HIGH on a computer)")
	ag.queue_free()
	await process_frame
	Quality.low = false
	# --- Settings are saved with the pilot.
	var P = load("res://scripts/progression.gd")
	var pilot = P.new()
	pilot.path = "user://test_quality_pilot.cfg"
	pilot.graphics = "low"
	pilot.auto_low = 1
	pilot.frame_stats = true
	pilot.save_profile()
	var again = P.new()
	again.path = pilot.path
	again.load_profile()
	check(again.graphics == "low" and again.auto_low == 1 and again.frame_stats, "The graphics setting (and AUTO's choice) and the frame stats overlay are saved with the pilot")
	var fresh_pilot = P.new()
	check(fresh_pilot.graphics == "auto" and fresh_pilot.auto_low == -1, "A new pilot starts on AUTO graphics")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pilot.path))
	Quality.low = false
	quit(failures)

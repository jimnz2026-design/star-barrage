extends SceneTree
## (sf132) The ACHIEVEMENTS page: every goal with the look it wins and the pilot's progress
## (achievements_board.gd), reached from the home screen (dashboard.gd).
const P = preload("res://scripts/progression.gd")
const Unlocks = preload("res://scripts/unlocks.gd")
const Store = preload("res://scripts/store.gd")
const Board = preload("res://scripts/achievements_board.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func run_checks() -> void:
	Store.save_path = "user://achievements-test-supporter-%d.cfg" % randi()
	Store.reset_cache()
	# --- Every goal is listed once, hulls on one tab and companions (the manta too) on the other.
	var hulls := Board.ids("hull")
	var pets := Board.ids("companion")
	var each_once := hulls.size() + pets.size() == Unlocks.GOALS.size()
	for id in Unlocks.GOALS: each_once = each_once and (hulls.has(id) != pets.has(id))
	check(each_once and hulls.size() == 13 and pets.size() == 11 and pets.has("manta"), "Every goal is listed once: %d hulls, %d companions" % [hulls.size(), pets.size()])
	var right_tab := true
	for id in hulls: right_tab = right_tab and P.GEAR.has(id) and P.GEAR[id].slot == "hull"
	for id in pets: right_tab = right_tab and not P.GEAR.has(id)
	check(right_tab, "…each on its own tab")
	# --- The grid: every tile inside the page, none overlapping, for both tabs.
	var fits := true
	for list in [hulls, pets]:
		var rects: Array = []
		for i in range(list.size()):
			var r := Board.tile_rect(i, list.size())
			if not Board.AREA.grow(0.5).encloses(r): fits = false
			for o in rects:
				if r.intersects(o): fits = false
			rects.append(r)
	check(fits, "The tiles fit the page without overlapping")
	# --- Counts follow the pilot.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var p = game.profile
	check(Board.tally(p) == [0, 24], "A new pilot: 0 of 24 (%s)" % [Board.tally(p)])
	p.mark_level(1, 1)
	p.mark_level(2, 1)
	p.tower_best = 3
	game.grant_unlocks()
	check(Board.tally(p, "hull") == [2, 13] and Board.tally(p, "companion") == [1, 11] and Board.tally(p) == [3, 24], "Two worlds and floor 3: 2 hulls, 1 companion (%s, %s)" % [Board.tally(p, "hull"), Board.tally(p, "companion")])
	# --- The home screen's ACHIEVEMENTS button opens it; its tabs show the counts.
	var dash = game.dashboard_node
	dash.navigate("home")
	var open_btn = null
	for b in dash.controls:
		if b.get_meta("label", b.text) == "ACHIEVEMENTS": open_btn = b
	check(open_btn != null and String(open_btn.glyph) == "trophy", "ACHIEVEMENTS is on the home screen")
	# (sf156) A compact button in the header's right cluster: right of the shard pill (even with
	# a long count), left of SETTINGS.
	p.credits = 9999999
	var sw: float = dash.Ui.width(game.grouped(p.credits), 24, true)
	var pill_end: float = dash.head_x(1).x - dash.HEAD_GAP
	check(open_btn.position.x >= pill_end and open_btn.position.x + open_btn.size.x < dash.head_x(0).x and pill_end - sw - 64 > 48 + dash.Ui.width("STAR BARRAGE", 30, true) + 16, "…in the header, right of the shards and clear of the name")
	open_btn.pressed.emit()
	check(dash.page == "achievements", "…and opens the page")
	var tabs: Array = []
	var back = null
	for b in dash.controls:
		if b.text.begins_with("HULLS") or b.text.begins_with("COMPANIONS"): tabs.append(b)
		if b.text == "BACK": back = b
	check(tabs.size() == 2 and tabs[0].text == "HULLS  2/13" and tabs[1].text == "COMPANIONS  1/11" and back != null, "Its tabs show the counts (%s)" % [tabs.map(func(b): return b.text)])
	await process_frame
	await process_frame
	check(dash.achievements_tab == "hull", "…the hulls first")
	tabs[1].pressed.emit()
	await process_frame
	check(dash.achievements_tab == "companion" and dash.page == "achievements", "…COMPANIONS shows the companions")
	# The supporter pack: everything unlocked, and the page says so.
	Store.set_supporter(true)
	game.grant_unlocks()
	check(Board.tally(p) == [24, 24], "With the supporter pack: 24 of 24")
	Store.set_supporter(false)
	dash.show_achievements("hull")
	await process_frame
	back = null
	for b in dash.controls:
		if b.text == "BACK": back = b
	back.pressed.emit()
	check(dash.page == "home", "BACK returns home")
	game.queue_free()
	await process_frame
	print("Achievements checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

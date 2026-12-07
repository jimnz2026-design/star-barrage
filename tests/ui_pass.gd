extends SceneTree
## (sf106) The interface pass: the home screen's saved-run card and its actions, the results
## buttons and their protections, the loadout's part states and badges, the close-up's action
## names, the skill cards' fusion recipes and unclipped detail, the shared HUD badges, and that
## hidden screens and the cached ship pictures never keep anything rendering.
const Ui = preload("res://scripts/ui_style.gd")
const Portraits = preload("res://scripts/ship_portrait.gd")
const Progression = preload("res://scripts/progression.gd")
const Skills = preload("res://scripts/skills.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void: call_deferred("run_checks")

func new_game():
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	return game

func dashboard_of(game) -> Node:
	for c in game.get_children():
		if c.get_script() == load("res://scripts/dashboard.gd"): return c
	return null

func bg(b: Button, state: String = "normal") -> Color:
	return (b.get_theme_stylebox(state) as StyleBoxFlat).bg_color

func border(b: Button) -> int:
	return (b.get_theme_stylebox("normal") as StyleBoxFlat).border_width_left

func run_checks() -> void:
	# --- home ----------------------------------------------------------------------------------
	var game = new_game()
	await process_frame
	var dash = dashboard_of(game)
	check(dash != null and dash.visible and dash.controls.size() == 7, "Fresh home has seven controls")
	var launch: Button = dash.controls[1]
	check(launch.text == "LAUNCH" and bg(launch) == Ui.MINT, "LAUNCH is the one solid-mint action")
	var others_outlined := true
	for i in range(dash.controls.size()):
		if i != 1 and bg(dash.controls[i]) == Ui.MINT: others_outlined = false
	check(others_outlined, "Every other home button is dark (secondary)")
	var glyphs := true
	for i in range(dash.controls.size()): glyphs = glyphs and String(dash.controls[i].glyph) != ""
	check(glyphs, "Every home button carries an icon")
	var panel: Rect2 = dash.panel_rect()
	check(is_equal_approx(launch.position.y + launch.size.y, panel.end.y - dash.PAD) and launch.position.x >= panel.position.x and launch.position.x + launch.size.x <= panel.end.x, "LAUNCH sits at the expedition panel's foot")
	var big := true
	for b in dash.controls: big = big and b.size.x >= 48 and b.size.y >= 48
	check(big, "Every home button is at least 48×48 (a thumb's target)")
	var named := {}
	for b in dash.controls: named[String(b.get_meta("label", b.text))] = b
	check(named.has("CUSTOMIZE SHIP") and named["CUSTOMIZE SHIP"].position.y > dash.SHIP_BOX.end.y and absf(named["CUSTOMIZE SHIP"].position.x + named["CUSTOMIZE SHIP"].size.x * 0.5 - dash.showcase_x()) < 1.0, "CUSTOMIZE SHIP is under the ship")
	check(named.has("CHANGE WORLD") and panel.has_point(named["CHANGE WORLD"].position) and named.has("ARMORY") and panel.has_point(named["ARMORY"].position), "CHANGE WORLD and ARMORY are in the expedition panel")
	check(named["ARMORY"].position.y >= dash.supplies_y() - 1 and named["ARMORY"].position.y < launch.position.y, "…ARMORY beside the supplies, above LAUNCH")
	check(named.has("ACHIEVEMENTS") and named.has("SETTINGS") and named["ACHIEVEMENTS"].position.y == named["SETTINGS"].position.y and named["ACHIEVEMENTS"].position.x < named["SETTINGS"].position.x and named["SETTINGS"].position.y < 90, "ACHIEVEMENTS and SETTINGS at the top right")
	check(named.has("CHALLENGES") and not named.has("SUPPORT THE GAME"), "Home groups the side modes under Challenges")
	for mode in ["DAILY RUN", "BOSS RUSH", "BOSS TOWER", "LASER WARS"]:
		check(not named.has(mode), "%s is grouped" % mode)
	# Each destination still opens.
	named["CHANGE WORLD"].pressed.emit()
	check(game.state == "map", "CHANGE WORLD opens the star map")
	game.close_map()
	named["CUSTOMIZE SHIP"].pressed.emit()
	check(game.state == "hangar", "CUSTOMIZE SHIP opens the loadout")
	game.state = "title"
	await process_frame
	dash = dashboard_of(game)
	dash.navigate("home")
	for b in dash.controls: named[String(b.get_meta("label", b.text))] = b
	named["ARMORY"].pressed.emit()
	check(dash.page == "armory", "ARMORY opens the armory")
	dash.navigate("home")
	for b in dash.controls: named[String(b.get_meta("label", b.text))] = b
	named["CHALLENGES"].pressed.emit()
	check(dash.page == "challenges", "Challenges opens the four side modes")
	for b in dash.controls: named[String(b.get_meta("label", b.text))] = b
	check(bg(named["DAILY RUN"]) != Ui.MINT and named["BOSS RUSH"].size == named["DAILY RUN"].size and named["BOSS TOWER"].size == named["DAILY RUN"].size, "The three challenges: secondary buttons, all the same size")
	named["BOSS RUSH"].pressed.emit()
	check(dash.page == "boss rush", "BOSS RUSH opens its page")
	for b in dash.controls: if b.text == "BACK": b.pressed.emit()
	check(dash.page == "challenges", "Back from Boss Rush returns to Challenges")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(dash.page == "home", "Android Back from Challenges returns home")
	dash.navigate("settings")
	for b in dash.controls: check(b.text != "SUPPORT STAR BARRAGE", "Unconfigured purchases are hidden")
	dash.navigate("home")
	launch = dash.controls[1]
	var launch_at: Vector2 = launch.position
	var launch_size: Vector2 = launch.size
	await process_frame
	check(game.was_covered and not game.backdrop.visible, "Under the home screen the playfield is not drawn")
	# A saved expedition: RESUME leads, NEW EXPEDITION is secondary.
	game.start_game()
	game._process(0.0)
	check(not game.was_covered and game.backdrop.visible, "Leaving it, the playfield draws again at once")
	game.world = 4
	game.stage = 2
	game.state = "transition"
	game.tally = {"total": 100, "salvage": 100}
	game.enter_results()
	game.results_age = 1.0
	game.save_sector_and_exit()
	await process_frame
	await process_frame
	check(game.state == "title" and game.has_saved_sector(), "Save & Exit leaves a checkpoint on the home screen")
	check(dash.controls.size() == 8, "With a checkpoint: RESUME and NEW EXPEDITION")
	var resume: Button = dash.controls[1]
	var fresh: Button = dash.controls[2]
	check(resume.text.begins_with("RESUME") and resume.text.contains("SECTOR 3") and bg(resume) == Ui.MINT, "RESUME (sector 3 next) is the solid-mint action")
	check(fresh.text == "NEW EXPEDITION" and bg(fresh) != Ui.MINT and border(fresh) == 2 and fresh.size.y < resume.size.y, "NEW EXPEDITION is a smaller outlined button")
	check(resume.position == launch_at and resume.size == launch_size and fresh.position.y + fresh.size.y < resume.position.y, "(sf156) RESUME stands where LAUNCH did; NEW EXPEDITION just above")
	# It redraws only on change.
	var look: Array = dash.last_look.duplicate()
	await process_frame
	check(dash.last_look == look, "The home screen is still while nothing changes")
	resume.pressed.emit()
	await process_frame
	check(game.state == "transition" and game.stage == 2 and game.world == 4 and not dash.visible, "RESUME restores the saved sector (and hides the home screen)")
	# --- results buttons ----------------------------------------------------------------------
	game.results_age = 0.0
	await process_frame
	check(game.continue_button.visible and game.continue_button.disabled and game.save_exit_button.disabled, "Both results buttons wait out the minimum time")
	check(bg(game.continue_button) == Ui.MINT and bg(game.save_exit_button) != Ui.MINT and border(game.save_exit_button) == 2, "CONTINUE is solid mint, SAVE & EXIT outlined")
	game.results_age = 1.0
	game.build.pending = 1
	game.skills_enabled = true
	game._process(0.0)
	check(game.save_exit_button.disabled, "SAVE & EXIT stays locked while a skill choice is pending")
	game.build.pending = 0
	game.tower = true
	game._process(0.0)
	check(not game.save_exit_button.visible, "No SAVE & EXIT in the Boss Tower")
	game.tower = false
	# (sf131) The results panel's loadout card: a look just unlocked, or the next one to earn.
	game.fresh_unlocks = ["raptor"]
	var goal: Dictionary = game.results_goal()
	var names: Array = game.newly_affordable()
	check(goal.has("fresh") and goal.id == "raptor" and names.has(String(Progression.GEAR[goal.id].name)), "Unlocked: the look a goal just granted (%s)" % [goal.get("id", "")])
	game.fresh_unlocks.clear()
	goal = game.results_goal()
	var nxt: Array = game.next_purchase()
	check(not goal.has("fresh") and game.Unlocks.name_of(game.profile, goal.id) == String(nxt[0]) and String(nxt[1]).begins_with(String(goal.text)), "Next look: its name and its goal (%s)" % [nxt])
	game.queue_free()
	await process_frame
	# --- loadout ---------------------------------------------------------------------------------
	var g2 = new_game()
	await process_frame
	g2.profile.credits = 5000
	g2.open_hangar()
	await process_frame
	var h = g2.hangar
	check(h.slot == "hull" and h.part_state("standard") == "equipped" and h.part_state("raptor") == "preview", "Looks are equipped, owned or preview only (it opens on HULL)")
	var no_arrows := true
	for id in h.rows: no_arrows = no_arrows and not String(h.rows[id].text).begins_with(">")
	check(h.rows.size() == 15 and h.rows.has("wayfarer") and no_arrows, "All fifteen hulls including Wayfarer, without arrow markers")
	# (sf110) A grid of tiles, three across, all inside the list's area.
	var inside := true
	for id in h.rows: inside = inside and h.GRID.grow(1.0).encloses(h.rows[id].get_global_rect())
	check(inside and h.rows["raptor"].position.y == h.rows["standard"].position.y and h.rows["ark"].position.y > h.rows["standard"].position.y, "Looks sit in a grid of tiles, three across, inside the list area")
	check(bg(h.rows["standard"]) == Ui.button_box("selected", "normal").bg_color, "The selected row uses the selected style")
	# (sf109) Two tabs, HULL / COMPANION: no WEAPON (a hull brings its own shots), no Utility, no 3D.
	var texts := []
	for b in h.controls: texts.append(b.text)
	check(not texts.has("WEAPON") and texts.has("HULL") and texts.has("COMPANION") and not texts.has("UTILITY") and not texts.has("3D VIEW"), "Tabs: hull and companion; no weapon, utility or 3D button (%s)" % str(texts))
	h.select_part("raptor")
	var act: Button = null
	for b in h.controls:
		if b.text == "LOCKED" or b.text == "UNLOCK": act = b
	# (sf168) A look a run can win reads UNLOCK (it flies there); either way shards cannot buy it.
	check(act != null and (act.disabled or act.text == "UNLOCK") and g2.profile.credits == 5000, "(sf131) A look not yet earned reads LOCKED or UNLOCK: shards cannot buy it")
	# Its goal met (a world cleared), it is the pilot's.
	g2.profile.mark_level(1, 1)
	g2.grant_unlocks()
	h.refresh()
	check(g2.profile.gear_owned.has("raptor") and h.part_state("raptor") == "owned" and g2.profile.equipment.hull == "standard" and g2.profile.credits == 5000, "A goal met unlocks it (owned, not yet equipped; no shards spent)")
	h.apply()
	check(h.part_state("raptor") == "equipped" and g2.profile.equipment.hull == "raptor" and g2.profile.equipment.weapon == "pulse", "EQUIP fits it (the Pulse cannon stays the gun)")
	var Art = load("res://scripts/ship_art.gd")
	check(Art.pod_for(g2.profile.equipment) == "needle" and Art.arsenal_of(g2.profile.equipment).bolt == Art.ARSENAL.raptor.bolt, "The Raptor's shots and pod come with it")
	# Companions: two cute, two scary, bought once, then equipped.
	h.select_slot("companion")
	check(h.rows.size() == 12 and h.part_state("wingman") == "equipped", "Twelve companions, the Wingman in the slot")
	# (Jim: "You can scroll if all of them dont fit") Tiles shrink to TILE_MIN, then the grid scrolls.
	check(h.grid is ScrollContainer and h.grid_content.custom_minimum_size.y <= h.GRID.size.y, "Twelve fit without scrolling")
	var many: Array = []
	for i in range(21): many.append("c%d" % i)
	var per_col := ceili(many.size() / 3.0)
	check(per_col * h.TILE_MIN > h.GRID.size.y, "A longer list (21) would need %d rows of at least %d px: it scrolls" % [per_col, int(h.TILE_MIN)])
	var kinds := {}
	for id in ["puffling", "mooncat", "watcher", "skullwisp", "bunbot", "twinkle", "jellybell", "maw", "widow", "lantern"]: kinds[String(g2.profile.COMPANION_INFO[id].kind)] = int(kinds.get(String(g2.profile.COMPANION_INFO[id].kind), 0)) + 1
	check(kinds.get("cute", 0) == 5 and kinds.get("scary", 0) == 5, "Five cute and five scary companions")
	var before: int = g2.profile.credits
	h.select_part("watcher")
	h.apply()
	check(not g2.profile.companion_owned("watcher") and g2.profile.credits == before and String(h.notice).begins_with("Locked"), "(sf131) A locked companion is not bought: it says its goal")
	g2.profile.companions_owned.append("watcher")
	h.refresh()
	h.apply()
	check(g2.profile.companion == "watcher" and h.part_state("watcher") == "equipped", "EQUIP puts it in the slot")
	h.select_part("skullwisp")
	g2.profile.credits = 100
	h.refresh()
	var locked := false
	for b in h.controls:
		if b.text == "LOCKED" or b.text == "UNLOCK": locked = b.disabled or b.text == "UNLOCK"
	check(locked and h.part_state("skullwisp") == "preview", "A locked companion can be previewed, not flown")
	# The close-up (no longer opened from here) still names its actions plainly.
	g2.open_viewer("kestrel")
	await process_frame
	var v = g2.viewer
	check(v.action_label() == "TEST FIRE", "Weapon in focus: TEST FIRE")
	v.focus_slot("hull")
	check(v.action_label() == "LIFT PLATES", "Hull in focus: LIFT PLATES")
	v.toggle_active()
	check(v.action_label() == "STOP", "Running: STOP")
	v.toggle_active()
	g2.close_viewer()
	await process_frame
	g2.close_hangar()
	await process_frame
	check(not h.visible, "The loadout hides when closed")
	# --- the ship pictures: never rendered headless, never a lingering 3D view -------------------
	var svc = Portraits.service(g2)
	await process_frame
	check(svc != null and svc.get_pic(g2.profile.equipment, "hero", Vector2i(100, 50)).is_empty(), "Headless: no picture (the sprite stands in)")
	await process_frame
	check(svc.find_children("*", "SubViewport", true, false).is_empty() and svc.queue.is_empty(), "…and nothing queued or rendering")
	g2.queue_free()
	await process_frame
	# --- skill cards ------------------------------------------------------------------------------
	var g3 = new_game()
	await process_frame
	g3.start_game()
	g3.build.take("chain")
	g3.open_draft()
	var d = g3.draft
	var worst := 0.0
	var smallest := 99
	for id in Skills.SKILLS:
		for lv in range(Skills.SKILLS[id].max):
			g3.build.levels[id] = lv
			if lv == 0: g3.build.levels.erase(id)
			var lay: Dictionary = d.detail_layout(id)
			worst = maxf(worst, float(lay.h) + 26.0)
			smallest = mini(smallest, int(lay.size))
		g3.build.levels.erase(id)
	g3.build.take("chain")
	check(worst <= d.DETAIL_MAX and smallest >= 15, "Every skill's full text fits the detail panel (tallest %d px, smallest %d px)" % [worst, smallest])
	check(d.detail_layout("orbiters").forms == "tesla", "A card that completes a fusion carries its recipe (orbiters + chain → TESLA RING)")
	g3.queue_free()
	await process_frame
	# --- shared bits ------------------------------------------------------------------------------
	check(Ui.safe_insets(root) == Vector4.ZERO, "No safe-area insets off a phone")
	# A phone whose cutout reaches into the picture: the corner controls step in by it.
	var g4 = new_game()
	await process_frame
	var mc = g4.mobile_controls
	var pause_before: Vector2 = mc.pause_at()
	mc.inset = Vector4(40, 0, 50, 0)
	g4.hud_inset = mc.inset
	check(mc.pause_at() == pause_before + Vector2(-50, 0) and mc.hits_pause(mc.pause_at()) and not mc.hits_pause(pause_before + Vector2(30, 0)), "Cutout on the right: PAUSE (and its touch area) moves in")
	await process_frame
	var dash4 = dashboard_of(g4)
	var ch = null
	for b in dash4.controls: if b.get_meta("label", b.text) == "CHALLENGES": ch = b
	check(dash4.controls[0].position.x == 1176 - 50 and ch.position.x == 48 + 40 + Ui.width("STAR BARRAGE", 30, true) + 28 and dash4.panel_rect().end.x == 1232 - 50, "…and the home screen's edge buttons and panel do too")
	mc.inset = Vector4.ZERO
	g4.hud_inset = Vector4.ZERO
	g4.queue_free()
	await process_frame
	print("UI pass checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

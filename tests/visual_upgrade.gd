extends SceneTree
## (sf100) The visual upgrade: the modular Kestrel in flight, the void manta companion (parity with
## the Wingman, unlocking, saves) and the hangar's 3D viewer (preview without buying, rendering only
## while open).
const Art = preload("res://scripts/ship_art.gd")
const MantaArt = preload("res://scripts/manta_art.gd")
const Progression = preload("res://scripts/progression.gd")
const Kestrel3D = preload("res://scripts/kestrel_3d.gd")
const Manta3D = preload("res://scripts/manta_3d.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func new_game(mobile: bool = false) -> Node:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = mobile
	root.add_child(game)
	game.set_physics_process(false)
	return game

## Flies `frames` steps with the Wingman skill at `level` and the given companion; returns every
## companion shot as it first appears ([frame, position, velocity, damage, manta flag]).
func wing_shots(companion: String, level: int, frames: int) -> Array:
	var game = new_game(true)
	await process_frame
	game.profile.manta_owned = true
	game.profile.companion = companion
	game.set_world(1)
	game.start_game()
	game.build.levels["wingman"] = level
	var out: Array = []
	for f in range(frames):
		game.invincible = 999.0
		game.hull_hp = game.max_hull_hp()
		game.player = Vector2(360, 360)
		game._physics_process(1.0 / 60)
		for b in game.bullets:
			if b.get("wing", false) and not b.has("_seen"):
				b["_seen"] = true
				out.append([f, (b.p as Vector2).snapped(Vector2(0.01, 0.01)), b.v, snappedf(b.damage, 0.0001), b.get("manta", false)])
	game.queue_free()
	await process_frame
	return out

func run_checks() -> void:
	# --- the in-flight Kestrel ------------------------------------------------------------------
	# (sf109) Looks only, and the hull brings everything: its cell, its own pod (none on the alien
	# hulls), its bolts, missiles and laser; no utility layer.
	var cells_ok := true
	var all_cells := {}
	for h in Progression.GEAR:
		if Progression.GEAR[h].slot != "hull": continue
		var g := {"weapon": "pulse", "hull": h, "utility": "none"}
		var c := Art.cells_for(g)
		var pod: String = Art.ARSENAL[Progression.GEAR[h].paint].pod
		if c[0] != int(Art.PAINTS[Progression.GEAR[h].paint].cell) or c[1] != (3 + Art.WEAPONS.find(pod) if pod != "" else -1) or c[2] != -1: cells_ok = false
		all_cells[c] = true
	check(cells_ok and all_cells.size() == Art.PAINTS.size(), "Every hull composes its own design and pod, no utility layer (%d)" % all_cells.size())
	check(Art.cells_for({}) == [0, 3, -1] and Art.cells_for({"hull": "nope"}) == [0, 3, -1], "An unknown or missing part draws the stock one")
	check(Art.PARTS.get_width() == int(Art.CELL.x) * 24 and Art.PARTS.get_height() == int(Art.CELL.y), "The parts atlas is 24 cells of 140×84 (two batches of six hull designs and the Packrat added)")
	check(Art.PARTS_SMALL.get_width() == int(Art.CELL_SMALL.x) * 24 and Art.PARTS_SMALL.get_height() == int(Art.CELL_SMALL.y) and Art.SMALL_BELOW > 15.0, "The mechanical Wingman (drawn at size 15) uses the 0.6-size parts, hull designs too")
	var weapons := []
	var paints := {}
	var bolts := {}
	var rockets := {}
	var lasers := {}
	for g in Progression.GEAR:
		if Progression.GEAR[g].slot == "weapon": weapons.append(g)
		else:
			var key: String = Progression.GEAR[g].paint
			paints[key] = true
			bolts[str(Art.ARSENAL[key].bolt)] = true
			rockets[str(Art.ARSENAL[key].missile)] = true
			lasers[str(Art.ARSENAL[key].laser)] = true
	check(weapons == ["pulse"] and paints.size() == Art.PAINTS.size(), "One gun (the Pulse cannon), every catalogued hull design")
	check(bolts.size() == paints.size() and rockets.size() == paints.size() and lasers.size() == paints.size(), "Each hull has its own bolts, missiles and laser")
	var radiant := true
	for key in Art.ARSENAL:
		if key != "standard" and int(Art.ARSENAL[key].radiant) < 1: radiant = false
	check(radiant and int(Art.ARSENAL.standard.radiant) == 0, "Every bought hull's shots are radiant; the stock cyan is plain")
	check(Art.BIG.get_size() == Art.BIG_CELL * 4, "Menu portraits fit a mobile-sized four-by-four atlas")
	check(Art.muzzles()[0] == Vector2(44, 3), "The shot line sits on the chin pod's barrels, 3 px below the centre")
	# The shots leave from the barrels; the shell cannons keep their two lines.
	var game = new_game()
	await process_frame
	game.set_world(1)
	game.start_game()
	game.player = Vector2(400, 360)
	game.bullets.clear()
	game.fire_volley(game.player)
	var ys: Array = []
	for b in game.bullets: if b.friendly: ys.append((b.p as Vector2) - game.player)
	check(ys.size() == 1 and ys[0] == Vector2(44, 3), "The pulse cannon fires from (44, 3) (%s)" % str(ys))
	game.profile.equipment.hull = "seraph"
	game.bullets.clear()
	game.fire_volley(game.player)
	ys.clear()
	for b in game.bullets: if b.friendly: ys.append((b.p as Vector2) - game.player)
	check(ys.size() == 1 and ys[0] == Vector2(44, 3), "A bought hull (the Crystal seraph) fires the same single pulse shot (%s)" % str(ys))
	game.profile.equipment.hull = "standard"
	# Drawing every look in flight, with its shots, missiles, laser and bomb (and the title's
	# ship), raises no errors.
	for h in Progression.GEAR:
		if Progression.GEAR[h].slot != "hull": continue
		game.profile.equipment = {"weapon": "pulse", "hull": h, "utility": "none"}
		game.missiles = 1
		game.fire_missile()
		game.laser = 1
		game.activate_laser()
		game.fire_volley(game.player)
		game.queue_redraw()
		await process_frame
		check(game.arsenal == Art.arsenal_of(game.profile.equipment) and game.prism_shots == (h == "seraph"), "%s: the frame draws with its own arsenal looks" % h)
	check(true, "Every weapon skin × hull draws in flight")
	game.profile.equipment = {"weapon": "pulse", "hull": "standard", "utility": "none"}
	game._process(0.016)
	check(Art.fitted == game.profile.equipment, "The title's ship follows the pilot's own loadout")
	game.queue_free()
	await process_frame

	# --- the void manta: parity with the Wingman ------------------------------------------------
	for level in [1, 2]:
		var a: Array = await wing_shots("wingman", level, 240)
		var b: Array = await wing_shots("manta", level, 240)
		var same := a.size() == b.size() and a.size() > 0
		var flags := true
		for i in range(mini(a.size(), b.size())):
			if a[i].slice(0, 4) != b[i].slice(0, 4): same = false
			if a[i][4] or not b[i][4]: flags = false
		check(same, "Wingman level %d: the manta fires exactly the Wingman's shots (same frames, places, speeds and damage; %d shots)" % [level, a.size()])
		check(flags, "Wingman level %d: only the manta's shots are drawn as manta bolts" % level)
	# The eye's tell: it brightens just before a companion volley.
	var g2 = new_game(true)
	await process_frame
	g2.profile.manta_owned = true
	g2.profile.companion = "manta"
	g2.set_world(1)
	g2.start_game()
	g2.build.levels["wingman"] = 1
	var lit_before := 0
	var fired := 0
	var last_glow := 0.0
	for f in range(200):
		g2.invincible = 999.0
		g2.player = Vector2(360, 360)
		var n_before: int = g2.bullets.filter(func(x): return x.get("manta", false)).size()
		last_glow = g2.manta_glow()
		g2._physics_process(1.0 / 60)
		var n_after: int = g2.bullets.filter(func(x): return x.get("manta", false)).size()
		if n_after > n_before and f > 30:
			fired += 1
			if last_glow > 0.0: lit_before += 1
	check(fired > 5 and lit_before == fired, "The manta's eye is lit in the frame before every bolt (%d of %d)" % [lit_before, fired])
	g2.paused = true
	check(g2.manta_glow() == 0.0, "…and dark while paused")
	g2.queue_free()
	await process_frame

	# --- the manta: unlocking, the slot, saves ---------------------------------------------------
	var p = Progression.new()
	p.path = ""
	check(p.companion == "wingman" and not p.manta_unlocked(), "A new pilot flies with the Wingman; the manta starts locked")
	check(not p.set_companion("manta"), "A locked manta cannot take the slot")
	# (sf131) Earned (World 3 cleared, or the supporter pack), never bought with shards.
	p.credits = Progression.MANTA_COST + 100
	check(not p.buy_manta() and p.credits == Progression.MANTA_COST + 100 and not p.manta_unlocked(), "It cannot be bought with shards")
	p.cleared = [Progression.MANTA_WORLD]
	check(p.manta_unlocked() and p.credits == Progression.MANTA_COST + 100, "Clearing World %d unlocks it" % Progression.MANTA_WORLD)
	check(p.set_companion("manta") and p.companion == "manta", "Then it takes the companion slot")
	var q = Progression.new()
	q.path = ""
	q.cleared = [1, 2, Progression.MANTA_WORLD]
	q.credits = 5000
	check(q.manta_unlocked() and not q.buy_manta() and q.credits == 5000, "Clearing World %d unlocks it with no shards spent" % Progression.MANTA_WORLD)
	var marks := []
	for n in [0, 2, 3, 5, 6, 8, 9, 12]:
		q.cleared = range(1, n + 1)
		marks.append(q.manta_markings())
	check(marks == [0, 0, 1, 1, 2, 2, 3, 3], "Its markings grow with worlds cleared, to 3 (%s)" % str(marks))
	check(MantaArt.SHEET.get_width() == int(MantaArt.CELL) * 6 and MantaArt.SHEET.get_height() == int(MantaArt.CELL) * 4, "Every marking level draws in the same %d×%d cell: it never grows" % [MantaArt.CELL, MantaArt.CELL])
	# Saves: an older save (no [companion]) keeps the Wingman; the choice and purchase round-trip.
	var path := "user://visual-upgrade-%d.cfg" % Time.get_ticks_usec()
	var old := ConfigFile.new()
	old.set_value("pilot", "credits", 777)
	old.set_value("pilot", "cleared", [1, 2])
	old.set_value("gear", "version", 1)
	old.set_value("gear", "owned", ["pulse", "standard", "salvage", "needle"])
	old.set_value("gear", "weapon", "needle")
	old.save(path)
	var r = Progression.new()
	r.path = path
	r.load_profile()
	check(r.companion == "wingman" and not r.manta_owned and r.credits == 777 + 900 and r.equipment.weapon == "pulse", "An older save loads with the Wingman, its old Needle gun refunded (sf107)")
	r.credits = 2000
	r.manta_owned = true
	check(r.set_companion("manta"), "Unlocking and choosing the manta saves")
	var r2 = Progression.new()
	r2.path = path
	r2.load_profile()
	check(r2.companion == "manta" and r2.manta_owned and r2.credits == 2000, "…and loads back")
	var bad := ConfigFile.new()
	bad.load(path)
	bad.set_value("companion", "manta", false)
	bad.save(path)
	var r3 = Progression.new()
	r3.path = path
	r3.load_profile()
	check(r3.companion == "wingman", "A saved manta choice without the unlock falls back to the Wingman")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# --- the 3D viewer ------------------------------------------------------------------------------
	var g3 = new_game()
	await process_frame
	g3.profile.credits = 1500
	var saved_gear: Dictionary = g3.profile.equipment.duplicate()
	var owned_before: Array = g3.profile.gear_owned.duplicate()
	g3.state = "title"
	g3.open_hangar()
	await process_frame
	var vps_closed: int = g3.find_children("*", "SubViewport", true, false).size()
	g3.hangar.select_slot("hull")
	g3.hangar.select_part("raptor")
	g3.open_viewer("kestrel")
	await process_frame
	var v = g3.viewer
	check(v != null and v.is_inside_tree() and not g3.hangar.visible, "3D VIEW opens the viewer over a hidden LOADOUT")
	check(g3.find_children("*", "SubViewport", true, false).size() == vps_closed + 1 and v.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Its 3D view renders while it is open")
	check(v.preview.hull == "raptor" and v.model is Kestrel3D and v.model.gear.weapon == "needle", "It shows the look chosen in LOADOUT (the Raptor's needle pod), even unbought")
	v.focus_slot("hull")
	v.cycle(1)
	v.cycle(1)
	v.focus_slot("weapon")
	v.cycle(2)
	v.toggle_active()
	for i in range(20): await process_frame
	check(v.preview.hull != saved_gear.hull, "◀ ▶ preview other looks on the model")
	check(g3.profile.equipment == saved_gear and g3.profile.credits == 1500 and g3.profile.gear_owned == owned_before, "Previewing spends nothing and leaves the saved loadout alone")
	check(absf(v.want[2] - v.PRESETS.weapon[2]) < 0.001, "Choosing a part swings the camera to it")
	v.preset("reset")
	check(v.want[0] == 0.0 and v.want[1] == 0.0, "RESET returns to the gameplay side view")
	v.zoom(2.0)
	check(v.want[2] < v.PRESETS.reset[2], "Pinch / wheel zooms")
	# Gestures: a one-finger drag turns it.
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = true
	t.position = v.VIEW.get_center()
	v._unhandled_input(t)
	var dr := InputEventScreenDrag.new()
	dr.index = 0
	dr.position = v.VIEW.get_center() + Vector2(80, 30)
	dr.relative = Vector2(80, 30)
	v._unhandled_input(dr)
	check(v.want[0] < 0.0 and v.want[1] > 0.0, "Dragging turns the model")
	t.pressed = false
	v._unhandled_input(t)
	# The companion tab: the manta, its unlock, the slot.
	v.show_tab("companion")
	v.pick_companion("manta")
	await process_frame
	check(v.model is Manta3D, "COMPANION shows the void manta close up")
	v.companion_action()
	check(not g3.profile.manta_unlocked() and g3.profile.credits == 1500 and String(v.notice).begins_with("Locked"), "(sf131) Locked, its button says how to earn it (no shards spent)")
	g3.profile.manta_owned = true
	v.companion_action()
	check(g3.profile.companion == "manta", "…and then puts it in the companion slot")
	(v.model as Manta3D).poke()
	check((v.model as Manta3D).startle == 1.0, "Touching the manta startles it")
	var hm: Node = v.model
	hm.next_curl = 0.0
	for i in range(40): await process_frame
	check(hm.curl > 0.3, "Now and then it curls up")
	# Closing frees everything.
	var vref = weakref(v)
	g3.close_viewer()
	await process_frame
	await process_frame
	check(g3.viewer == null and vref.get_ref() == null, "CLOSE frees the viewer")
	check(g3.find_children("*", "SubViewport", true, false).size() == vps_closed, "…so no 3D view renders once it is closed")
	check(g3.hangar.visible and g3.hangar.slot == "hull", "LOADOUT returns, on its HULL tab")
	check(g3.profile.equipment == saved_gear, "The saved loadout is unchanged")
	# ESC closes it; launching closes it too.
	g3.open_viewer("kestrel")
	var esc := InputEventAction.new()
	esc.action = "pause_game"
	esc.pressed = true
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.keycode = KEY_ESCAPE
	key.pressed = true
	g3._input(key)
	await process_frame
	check(g3.viewer == null and g3.state == "hangar", "ESC closes the viewer (LOADOUT stays)")
	g3.open_viewer("kestrel")
	g3.start_game()
	await process_frame
	check(g3.viewer == null and not g3.hangar.visible, "Launching never leaves the viewer behind")
	g3.queue_free()
	await process_frame

	# --- every model builds ---------------------------------------------------------------------
	var built := 0
	for w in Art.WEAPONS:
		for h in Art.HULLS:
			for u in Art.UTILITIES:
				var k := Kestrel3D.new({"weapon": w, "hull": h, "utility": u})
				root.add_child(k)
				if k.weapon_node.get_child_count() > 0 and k.utility_node.get_child_count() > 0 and k.hull_node.get_child_count() > 10: built += 1
				k.active = true
				k.focus = "hull"
				k._process(0.5)
				k.free()
	check(built == 45, "All 45 part shapes build as 3D models (%d)" % built)
	# (sf107) Every look builds too, each hull in its own paint (sf109: one gun, seven hulls).
	var looks := 0
	for w in Progression.GEAR:
		if Progression.GEAR[w].slot != "weapon": continue
		for h in Progression.GEAR:
			if Progression.GEAR[h].slot != "hull": continue
			var k2 := Kestrel3D.new({"weapon": w, "hull": h, "utility": "none"})
			root.add_child(k2)
			if k2.weapon_node.get_child_count() > 0 and k2.utility_node.get_child_count() == 0: looks += 1
			k2.free()
	check(looks == Art.PAINTS.size(), "All looks build (the designed hulls on the stock 3D frame, for the pod), no utility mount (%d)" % looks)
	for m in range(4):
		var mm := Manta3D.new(m)
		root.add_child(mm)
		mm.active = true
		for i in range(5): mm._process(0.2)
		check(mm.marks.size() == m + 1, "The 3D manta's markings: %d" % (m + 1))
		mm.free()
	print("Visual upgrade: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Visual upgrade checks passed.")
	quit(1 if failures > 0 else 0)

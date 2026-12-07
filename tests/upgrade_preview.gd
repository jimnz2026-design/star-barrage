extends SceneTree
## (sf90) The LOADOUT/ARMORY upgrade previews: every part and supply plays in its window, on the
## practice snowman, without touching the pilot, the graphics setting or the real game.
const Quality = preload("res://scripts/quality.gd")
var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAILED: ", what)

func _initialize() -> void: call_deferred("go")

func go() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	await process_frame
	var pilot = game.profile
	pilot.credits = 777
	pilot.ship_levels[pilot.ship].damage = 2
	var low_before: bool = Quality.low
	game.open_hangar()
	var hangar = game.hangar
	var preview = hangar.preview
	check(preview != null and preview.sim != null, "the loadout opens with a live preview")
	check(Quality.low == low_before, "the preview's game copy leaves the graphics setting alone")
	check(preview.sim.preview_sim and preview.sim.audio.mode == 2, "the copy is a silent preview")
	check(preview.sim.profile != pilot and preview.sim.profile.path == "", "the copy flies an in-memory pilot")
	check(preview.sim.profile.levels.damage == 2, "the copy has the pilot's upgrades")
	var Progression = load("res://scripts/progression.gd")
	# (sf109) No WEAPON tab: the loadout opens on the hulls.
	check(hangar.slot == "hull" and not hangar.TABS.has("weapon"), "The loadout opens on HULL; there is no WEAPON tab")
	# Companions: the ship flies with one, and it fires.
	for part in Progression.COMPANIONS:
		hangar.select_slot("companion")
		hangar.select_part(part)
		var wing_shots := 0
		for i in range(240):
			preview.advance()
			for bl in preview.sim.bullets:
				if bl.get("wing", false): wing_shots += 1
		check(preview.mode == "companion" and preview.sim.profile.companion == part and preview.sim.build.wingmen() > 0 and wing_shots > 0, "%s flies and fires in the preview" % part)
	# (sf109) Hulls: the combined preview: the hull's own bolts hit the snowman, then its missiles
	# and its laser go off, every hull with the same damage (looks only).
	var damage := {}
	for part in Progression.GEAR:
		if Progression.GEAR[part].slot != "hull": continue
		hangar.select_slot("hull")
		hangar.select_part(part)
		check(preview.mode == "hull" and preview.sim.profile.equipment.hull == part and preview.zoom < 1.5, "%s: fitted, in the side view" % part)
		var hits := 0
		var rockets := false
		var beamed := false
		var thrown := false
		var crowd := 0
		var blasted := false
		var fire: Color = Color.BLACK
		var raised := false
		var broke := false
		for i in range(preview.loop_len()):
			preview.advance()
			if preview.target.hp < 99999: hits += 1
			for b in preview.sim.bullets:
				if b.get("homing", false): rockets = true
			if not preview.sim.beams.is_empty(): beamed = true
			if not preview.sim.bomb_throws.is_empty(): thrown = true
			if preview.step == preview.HULL_BOMB - 1: crowd = preview.sim.enemies.filter(func(e): return is_instance_valid(e) and e.get_meta("decoy", false)).size()
			if preview.sim.armor_shield == preview.sim.SHIELD_HITS: raised = true
			if preview.sim.shield_break >= 0.0 and raised: broke = true
			if not preview.sim.bomb_blasts.is_empty() and not blasted:
				blasted = true
				fire = Color(preview.sim.arsenal_now().missile.flame)
		var decoys_left: int = preview.sim.enemies.filter(func(e): return is_instance_valid(e) and e.get_meta("decoy", false)).size()
		check(hits >= 10 and rockets and beamed, "%s: its bolts hit the snowman, then missiles and a laser (%d steps with a hit)" % [part, hits])
		# (sf146) It opens with a blast bomb thrown into three monsters, in the hull's own colours.
		check(preview.mode == "hull" and preview.loop_len() == preview.HULL_LOOP and crowd == 3 and thrown and blasted and decoys_left == 0 and fire == Color(load("res://scripts/ship_art.gd").arsenal_of({"hull": part}).missile.flame), "%s: a blast bomb thrown into three monsters, its fireball in the hull's flame" % part)
		# (sf147) Then its shield: raised, struck by the snowman's three shots, broken.
		check(raised and broke and preview.sim.armor_shield == 0, "%s: its shield goes up and the snowman's three shots break it" % part)
		check(preview.snowman.visible and preview.sim.enemies.size() == 1, "%s: nothing but the target" % part)
		damage[part] = [preview.sim.profile.stats().get("damage", 0), preview.sim.max_hull_hp(), preview.sim.profile.move_speed()]
	var dmg: Array = damage.values()
	check(dmg.all(func(v): return v == dmg[0]), "every hull hits as hard, as tough and as fast (looks only): %s" % str(damage))
	# The pilot is never changed by the preview.
	check(pilot.equipment == {"weapon": "pulse", "hull": "standard", "utility": "none"} and pilot.companion == "wingman", "the pilot's own looks are unchanged")
	check(pilot.credits == 777 and pilot.items.missile == 0 and pilot.items.laser == 0, "the pilot's shards and supplies are unchanged")
	check(game.state == "hangar", "the real game stays in the hangar")
	# LOW: stops on its last frame after a few idle loops, and plays again when the part changes.
	Quality.low = true
	hangar.select_part("standard")
	for i in range(preview.loop_len() * preview.IDLE_LOOPS + 1): preview.advance()
	check(preview.frozen, "LOW: the window stops when idle")
	hangar.select_part("raptor")
	check(not preview.frozen, "LOW: a new selection plays again")
	Quality.low = low_before
	# The ARMORY: a window per supply.
	game.close_hangar()
	var dash: Node2D = null
	for c in game.get_children():
		if c.get_script() == load("res://scripts/dashboard.gd"): dash = c
	dash.navigate("armory")
	check(dash.previews.size() == 5 and dash.previews.map(func(p): return p.id) == ["missile", "laser", "shield", "bomb", "ice"], "the armory previews all five supplies")
	var rockets: Node2D = dash.previews[0]
	var homing := false
	for i in range(80):
		rockets.advance()
		for b in rockets.sim.bullets:
			if b.get("homing", false): homing = true
	check(homing, "the rocket preview fires homing missiles")
	var laser: Node2D = dash.previews[1]
	var beamed := false
	for i in range(80):
		laser.advance()
		if not laser.sim.beams.is_empty(): beamed = true
	check(beamed, "the laser preview fires its laser")
	# (sf109) The shield stops the snowman's shots; the bomb wipes the monsters and their shots.
	var shield: Node2D = dash.previews[2]
	var blocked := 0
	var was: int = 3
	for i in range(shield.LOOP):
		shield.advance()
		if shield.sim.armor_shield < was: blocked += 1
		was = shield.sim.armor_shield
	check(blocked >= 2, "the shield preview blocks the snowman's shots (%d)" % blocked)
	var bomb: Node2D = dash.previews[3]
	var crowd := 0
	var after := -1
	var spared := false
	for i in range(bomb.BOMB_AT + int(bomb.sim.BOMB_FLIGHT * 60) + 4):
		bomb.advance()
		var decoys: Array = bomb.sim.enemies.filter(func(e): return e.get_meta("decoy", false))
		if bomb.step % bomb.LOOP == bomb.BOMB_AT - 1: crowd = decoys.size()
		if bomb.step % bomb.LOOP == bomb.BOMB_AT + int(bomb.sim.BOMB_FLIGHT * 60) + 2:
			after = decoys.size()
			spared = decoys.size() == 1 and decoys[0].position.x > 800
	check(crowd == 5 and after == 1 and spared and bomb.target != null and is_instance_valid(bomb.target), "the bomb preview: thrown ahead, it downs the four round where it lands; the one beyond and the snowman stay (%d → %d)" % [crowd, after])
	var ice: Node2D = dash.previews[4]
	var froze := false
	for i in range(ice.ICE_AT + 30):
		ice.advance()
		if ice.step % ice.LOOP == ice.ICE_AT + 20: froze = ice.sim.ice_time > 0.0
	check(froze, "the ice bomb preview freezes the world")
	# (sf109) The armory's looks follow the hull: its missiles in the ship's own colours.
	var Art = load("res://scripts/ship_art.gd")
	rockets.source.equipment.hull = "squid"
	rockets.show_part("item", "missile")
	check(Art.arsenal_of(rockets.sim.profile.equipment).missile == Art.ARSENAL.squid.missile, "the armory's previews fly the pilot's hull (its missiles' colours)")
	pilot.equipment.hull = "standard"
	check(pilot.items.missile == 0 and pilot.items.laser == 0, "the supplies previewed are not the pilot's")
	dash.navigate("home")
	check(not rockets.visible and not laser.visible, "the armory previews hide off their page")
	# A few real frames with everything shown (drawing and the viewport's update modes).
	dash.navigate("armory")
	for i in range(5): await process_frame
	check(rockets.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS or Quality.low, "a shown preview draws")
	dash.navigate("home")
	for i in range(2): await process_frame
	check(rockets.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "a hidden preview stops drawing")
	print("Upgrade previews: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Upgrade previews passed.")
	quit(1 if failures > 0 else 0)

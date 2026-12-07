extends SceneTree
## (sf109, Jim: "give players some option to save and exit the game after they pause") SAVE & EXIT
## on the pause screen: the shards collected so far are banked, and RESUME starts that sector again
## as it began (hull, skills, missiles and score), in sector 1 or later. Not in the Boss Tower or
## the daily run.
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void: call_deferred("run_checks")

func new_game(mobile: bool):
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = mobile
	root.add_child(game)
	game.set_physics_process(false)
	return game

func run_checks() -> void:
	# --- sector 1: the expedition starts again as it launched --------------------------------------
	var game = new_game(true)
	await process_frame
	game.profile.credits = 200
	game.profile.purchase_item("missile")
	game.profile.purchase_item("shield")
	game.set_world(3)
	game.start_game()
	check(game.missiles == 3 and game.shields == 1, "Launched with a rocket pack and a shield")
	game.missiles = 1
	game.armor_shield = 1
	game.salvage = 240
	game.score = 900
	game.hull_hp = 40
	var banked_before: int = game.profile.credits
	game.paused = true
	game._process(0.0)
	check(game.quit_button.visible and game.pause_save_button.visible and game.pause_save_button.text == "SAVE & EXIT", "Paused: SAVE & EXIT beside QUIT REGION")
	var sr := Rect2(game.pause_save_button.position, game.pause_save_button.size)
	var qr := Rect2(game.quit_button.position, game.quit_button.size)
	check(not sr.intersects(qr) and game.quit_button_hit(sr.get_center()) and game.quit_button_hit(qr.get_center()) and not game.quit_button_hit(Vector2(640, 200)), "Side by side; a tap on either is the button's (anywhere else resumes)")
	game.pause_save_button.pressed.emit()
	await process_frame
	check(game.state == "title" and not game.paused and game.enemies.is_empty(), "SAVE & EXIT leaves for the home screen")
	check(game.profile.credits == banked_before + 240, "The shards collected in the sector are banked (%d)" % (game.profile.credits - banked_before))
	check(game.has_saved_sector() and int(game.profile.checkpoint.stage) == 0, "The checkpoint is the expedition's start")
	var dash: Node = game.dashboard_node
	await process_frame
	check(dash.controls[1].text.contains("SECTOR 1"), "Home: RESUME · SECTOR 1 (%s)" % dash.controls[1].text)
	# (sf170) The SHIP page has no LAUNCH or CONTINUE button (Jim: "just remove the launch button").
	game.open_hangar()
	await process_frame
	check(not game.hangar.controls.any(func(b): return b.text in ["LAUNCH", "CONTINUE"]), "SHIP page: no LAUNCH or CONTINUE button, even with a save kept")
	check(game.has_saved_sector(), "…and the save is still kept for Home's RESUME")
	game.queue_free()
	await process_frame
	var g0 = new_game(true)
	await process_frame
	g0.open_hangar()
	await process_frame
	check(not g0.hangar.controls.any(func(b): return b.text in ["LAUNCH", "CONTINUE"]), "…nor without one")
	g0.queue_free()
	await process_frame
	game = new_game(true)
	await process_frame
	game.profile.credits = 200
	game.profile.purchase_item("missile")
	game.profile.purchase_item("shield")
	game.set_world(3)
	game.start_game()
	game.paused = true
	game._process(0.0)
	game.pause_save_button.pressed.emit()
	await process_frame
	game.resume_saved_sector()
	check(game.state == "playing" and game.stage == 1 and game.world == 3, "RESUME: sector 1 of World 3 again")
	check(game.missiles == 3 and game.shields == 1 and game.hull_hp == game.max_hull_hp() and game.score == 0 and game.salvage == 0, "…with what it launched with (3 missiles, the shield, a full hull, no score)")
	check(game.profile.items.missile == 0 and game.profile.items.shield == 0, "…and nothing bought twice")
	check(game.has_saved_sector(), "Sector 1 can be recovered after another interruption")
	game.queue_free()
	await process_frame
	# --- a later sector: its start is the last sector's results --------------------------------
	var g2 = new_game(false)
	await process_frame
	g2.set_world(2)
	g2.start_game()
	g2.skills_enabled = false
	g2.stage = 2
	g2.score = 5000
	g2.hull_hp = 60
	g2.missiles = 2
	g2.state = "transition"
	g2.tally = {"total": 100, "salvage": 100}
	g2.enter_results()
	g2.results_age = 1.0
	g2.continue_sector()
	g2.next_stage()
	check(g2.stage == 3 and g2.state == "playing", "Into sector 3")
	var hull3: int = g2.hull_hp
	g2.score = 7400
	g2.hull_hp = 20
	g2.missiles = 0
	g2.salvage = 130
	var c0: int = g2.profile.credits
	g2.paused = true
	g2._process(0.0)
	check(g2.pause_save_button.visible and g2.pause_save_button.position.y == g2.quit_button.position.y, "Desktop: SAVE & EXIT and QUIT REGION in a row")
	g2.pause_save_and_exit()
	check(g2.state == "title" and g2.profile.credits == c0 + 130 and int(g2.profile.checkpoint.stage) == 2, "Saved: the shards banked, the checkpoint at sector 2's results")
	g2.resume_saved_sector()
	check(g2.state == "playing", "RESUME goes straight into the sector")
	check(g2.stage == 3 and g2.score == 5000 and g2.hull_hp == hull3 and g2.missiles == 2, "Sector 3 again, as it began (score 5000, hull %d, 2 missiles)" % hull3)
	check(g2.has_saved_sector(), "The sector entry remains available")
	# --- (sf110) the ARMORY on the pause screen: bought straight into this flight -------------
	g2.start_game()
	g2.paused = true
	g2.profile.credits = 1000
	g2.missiles = 0
	g2.laser = 0
	g2.armor_shield = 0
	g2.shields = 0
	g2.bombs = 0
	g2.ices = 0
	g2._process(0.0)
	check(g2.pause_shop.size() == 5 and g2.pause_shop.all(func(b): return b.visible and not b.disabled), "Paused: five ARMORY buttons, all affordable")
	var tap: Button = g2.pause_shop[0]
	check(g2.quit_button_hit(tap.position + tap.size * 0.5), "A tap on one buys, it does not resume the flight")
	for b in g2.pause_shop: b.pressed.emit()
	check(g2.missiles == 3 and g2.laser == 1 and g2.shields == 1 and g2.bombs == 1 and g2.ices == 1 and g2.profile.credits == 1000 - 450, "Each buys into this flight at once (rockets +3, a laser, a shield to raise, a bomb, an ice bomb; 450 shards)")
	g2.pause_shop[2].pressed.emit()
	g2._process(0.0)
	check(g2.shields == g2.FLIGHT_SHIELD_CAP and g2.pause_shop[2].disabled and g2.pause_shop[2].text == "FULL", "Two shields carried at most")
	g2.profile.credits = 10
	g2._process(0.0)
	check(g2.pause_shop[0].disabled and g2.pause_shop[3].disabled, "Unaffordable supplies are disabled")
	g2.paused = false
	g2._process(0.0)
	check(not g2.pause_shop.any(func(b): return b.visible), "Flying again: the ARMORY buttons hide")
	g2.pause_shop[0].pressed.emit()
	check(g2.missiles == 3, "…and buy nothing while flying")
	# --- (sf121) the low-hull SHIELD offer: in flight, the hull low, no shield, shards to pay ---
	g2.start_game()
	g2.profile.credits = 1000
	g2.armor_shield = 0
	g2.shields = 0
	g2.hull_hp = g2.max_hull_hp()
	g2._process(0.0)
	check(not g2.rescue_button.visible, "A healthy hull: no SHIELD offer")
	g2.hull_hp = int(g2.max_hull_hp() * 0.3)
	g2._process(0.0)
	check(g2.rescue_button.visible and g2.rescue_button.text.contains("SHIELD"), "The hull low: BUY SHIELD appears")
	var shards0: int = g2.profile.credits
	g2.rescue_button.pressed.emit()
	check(g2.armor_shield == g2.SHIELD_HITS and g2.shields == 0 and g2.profile.credits == shards0 - int(g2.Progression.ITEMS["shield"].cost) and not g2.paused, "One tap: the shield is bought and up at once, the flight never pauses")
	g2._process(0.0)
	check(not g2.rescue_button.visible, "With the shield up the offer goes")
	g2.armor_shield = 0
	g2.profile.credits = 10
	g2._process(0.0)
	check(not g2.rescue_button.visible, "Not enough shards: no offer")
	g2.profile.credits = 1000
	g2.paused = true
	g2._process(0.0)
	check(not g2.rescue_button.visible, "Paused: the offer hides (the pause screen has the ARMORY)")
	g2.paused = false
	# --- (sf110) the missile button only while missiles are aboard ------------------------------
	var mc = g2.mobile_controls
	if mc != null:
		g2.missiles = 0
		check(not mc.hits_missile(mc.missile_at()), "No missiles: the missile button is gone (a tap there does nothing)")
		g2.missiles = 2
		check(mc.hits_missile(mc.missile_at()), "With missiles it is back")
	# --- not in the Boss Tower or the daily run -------------------------------------------------
	g2.start_tower()
	g2.paused = true
	g2._process(0.0)
	check(g2.quit_button.visible and not g2.pause_save_button.visible, "Boss Tower: QUIT REGION only")
	var before: Dictionary = g2.profile.checkpoint
	g2.pause_save_and_exit()
	check(g2.state == "playing" and g2.profile.checkpoint == before, "…and SAVE & EXIT does nothing there")
	g2.paused = false
	g2.queue_free()
	await process_frame
	# (sf168) The SHIP page: a locked look a run can win shows UNLOCK (not LOCKED), flying there.
	var gu = new_game(true)
	await process_frame
	gu.set_world(2)
	gu.open_hangar()
	var h = gu.hangar
	var unlock_shown := func() -> bool: return h.controls.any(func(b): return b.text == "UNLOCK" and b.visible and not b.disabled)
	h.selection = "standard"
	h.refresh()
	check(not unlock_shown.call() and h.controls.any(func(b): return b.text == "EQUIPPED"), "SHIP page: no UNLOCK for a look already owned")
	h.selection = "ark"
	h.refresh()
	check(unlock_shown.call() and not h.controls.any(func(b): return b.text == "LOCKED") and gu.look_route("ark") == {"world": 2, "level": 1}, "…a locked hull (Clear 3 worlds): UNLOCK instead of LOCKED, to a world not yet cleared, the pilot's planet first (%s)" % [gu.look_route("ark")])
	gu.profile.mark_level(2, 1)
	check(gu.look_route("koi") == {"world": 2, "level": 2}, "…Clear a world on VETERAN: a world cleared on NORMAL, on VETERAN (%s)" % [gu.look_route("koi")])
	check(gu.look_route("saucer") == {"world": 9, "level": 1}, "…Clear a planet: the planet nearest done (Thalassa: World 9) (%s)" % [gu.look_route("saucer")])
	check(gu.look_route("shark") == {"challenge": "tower"} and gu.look_route("maw") == {"challenge": "rush"}, "…a Boss Tower floor: the tower; a Boss Rush: the rush")
	gu.profile.daily_last = gu.Daily.today()
	h.selection = "puffling"
	h.refresh()
	check(gu.look_route("puffling").is_empty() and not unlock_shown.call() and h.controls.any(func(b): return b.text == "LOCKED" and b.disabled), "…today's daily run already flown: the daily-streak companion stays LOCKED")
	h.selection = "koi"
	h.refresh()
	for b in h.controls:
		if b.text == "UNLOCK": b.pressed.emit()
	check(gu.state == "playing" and gu.world == 2 and gu.run_level() == 2, "…UNLOCK flies there: World 2 on VETERAN")
	gu.queue_free()
	await process_frame
	gu = new_game(true)
	await process_frame
	gu.open_hangar()
	gu.hangar.selection = "shark"
	gu.hangar.refresh()
	for b in gu.hangar.controls:
		if b.text == "UNLOCK": b.pressed.emit()
	check(gu.state == "playing" and gu.tower, "…for a Boss Tower floor it starts the tower")
	gu.queue_free()
	await process_frame
	print("Pause save checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

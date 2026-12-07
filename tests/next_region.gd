extends SceneTree
## (sf138, Jim: "Suggest a next region when a world is finished. It does not need to be from the same
## planet") The end screen of a cleared world names the next region and flies there.
const P = preload("res://scripts/progression.gd")
const NextRegion = preload("res://scripts/next_region.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func pilot():
	var p = P.new()
	p.path = "user://next-region-test-%d.cfg" % randi()
	return p

func run_checks() -> void:
	# --- The rule.
	var p = pilot()
	p.mark_level(1, 1)
	# (sf167) Another region of the same planet (star) first.
	check(NextRegion.suggest(p, 1) == {"world": 5, "level": 1, "kind": "new"}, "World 1 cleared: next, World 5 (Khepri's next region)")
	for w in [2, 3, 4]: p.mark_level(w, 1)
	var s: Dictionary = NextRegion.suggest(p, 4)
	check(s.world == 11 and NextRegion.planet_name(11) == "FERRUM" and NextRegion.planet_name(4) == "FERRUM", "Worlds 1-4 cleared (World 4 on Ferrum): next, World 11, Ferrum's next region")
	for w in [5, 13]: p.mark_level(w, 1)
	check(NextRegion.suggest(p, 13).world == 6, "Every region of the planet cleared: the first world not cleared anywhere (World 6)")
	p.mark_level(7, 1)
	check(NextRegion.suggest(p, 7).world == 10, "World 7 cleared: World 10, Pyrrha's next region")
	var q = pilot()
	for w in range(1, P.WORLD_COUNT + 1): q.mark_level(w, 1)
	s = NextRegion.suggest(q, 1)
	check(s.world == 5 and s.level == 2 and s.kind == "level", "Every world cleared: the next level up in another region of the same planet (%s)" % [s])
	q.mark_level(2, 2)
	s = NextRegion.suggest(q, 3)
	check(s.world == 6 and s.level == 2, "…on Prismara: World 6 on VETERAN (%s)" % [s])
	for w in [3, 6, 15]: q.mark_level(w, 3)
	s = NextRegion.suggest(q, 3)
	check(s.world == 1 and s.level == 2, "…the planet done on ELITE: where it has gone least far, the lowest world first (%s)" % [s])
	for w in range(1, P.WORLD_COUNT + 1): q.mark_level(w, 3)
	check(NextRegion.suggest(q, 1).is_empty(), "Every world on ELITE: nothing to suggest")
	var all_named := true
	for w in range(1, P.WORLD_COUNT + 1):
		if NextRegion.world_name(w).is_empty() or NextRegion.planet_name(w).is_empty() or NextRegion.boss_name(w).is_empty() or NextRegion.statue(w) == null: all_named = false
	check(all_named, "Every world has its name, planet, boss and statue")
	# --- In the game: winning a world shows the card and FLY THERE.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.skills_enabled = false
	game.set_world(1)
	game.start_game()
	game.stage = 5
	game.player = Vector2(300, 360)
	var b = game.spawn("boss", Vector2(900, 360))
	game.boss = b
	game.boss_spawned = true
	b.super_count = 1
	for i in range(60 * 6):
		game.update_enemies(1.0/60)
		if b.boss_arrived(): break
	game.hurt_enemy(b, 99999)
	game._process(0.0)
	check(game.state == "won" and game.next_suggest.world == 5 and game.next_shown() and game.next_button.visible, "World 1 won: the end screen suggests World 5, with FLY THERE (%s)" % [game.next_suggest])
	check(game.profile.world == 5 and game.profile.level_pick(5) == 1 and game.world == 1, "…it is also the home screen's next expedition (the end screen stays on World 1)")
	# (sf145) The card is the big thing, under the title; FLY AGAIN and HANGAR move top right, smaller.
	var ui = game.mobile_controls
	ui.sync()
	var again := Rect2(ui.launch.position, ui.launch.size)
	var home := Rect2(ui.hangar_button.position, ui.hangar_button.size)
	var there := Rect2(game.next_button.position, game.next_button.size)
	check(ui.launch.visible and ui.launch.text == "FLY AGAIN" and again == game.END_AGAIN and home == game.END_HANGAR, "FLY AGAIN and HANGAR sit top right")
	check(game.NEXT_CARD.position == Vector2(ui.LAUNCH_AT) and game.NEXT_CARD.encloses(there) and there.get_area() > again.get_area() and game.NEXT_CARD.get_area() > 3.0 * again.get_area(), "…the card takes FLY AGAIN's place, bigger, FLY THERE inside it bigger than FLY AGAIN")
	check(not game.NEXT_CARD.intersects(again) and not game.NEXT_CARD.intersects(home) and not again.intersects(home), "…nothing overlaps")
	game.ads.simulate = true
	game._process(0.0)
	var ad := Rect2(game.ad_bonus_button.position, game.ad_bonus_button.size)
	check(game.ad_bonus_button.visible and game.ad_bonus_button.position == game.AD_BONUS_UNDER.position and not ad.intersects(game.NEXT_CARD) and not ad.intersects(again) and not ad.intersects(home), "…the ad offer sits under them")
	game.ads.simulate = false
	game.next_button.pressed.emit()
	check(game.state == "playing" and game.world == 5 and game.profile.world == 5 and game.stage == 1 and game.run_level() == 1, "FLY THERE: World 5, sector 1, NORMAL")
	game._process(0.0)
	check(not game.next_button.visible, "…and the card goes")
	game.state = "lost"
	ui.sync()
	check(Rect2(ui.launch.position, ui.launch.size) == Rect2(ui.LAUNCH_AT, ui.LAUNCH_SIZE) and Rect2(ui.hangar_button.position, ui.hangar_button.size) == Rect2(ui.HANGAR_AT, ui.HANGAR_SIZE), "Without the card, FLY AGAIN and HANGAR are back in place")
	game.state = "playing"
	# Clearing every world: the next challenge is a level up.
	for w in range(1, P.WORLD_COUNT + 1): game.profile.mark_level(w, 1)
	game.next_suggest = NextRegion.suggest(game.profile, 2)
	game.state = "won"
	game.next_button.pressed.emit()
	check(game.world == 9 and game.run_level() == 2, "A level up: World 9 (Thalassa, as World 2) on VETERAN")
	# Not after a daily run, a Boss Rush or the tower.
	game.start_daily()
	game.state = "won"
	game.next_suggest = {"world": 3, "level": 1, "kind": "new"}
	game._process(0.0)
	check(not game.next_button.visible, "No suggestion after a daily run")
	game.queue_free()
	await process_frame
	# (sf167) HANGAR from the end screen: home's next expedition is the suggested region.
	var g2 = load("res://scenes/main.tscn").instantiate()
	g2.profile_path = ""
	g2.mobile_mode = true
	root.add_child(g2)
	g2.set_physics_process(false)
	await process_frame
	g2.skills_enabled = false
	g2.set_world(2)
	g2.start_game()
	g2.stage = 5
	var b2 = g2.spawn("boss", Vector2(900, 360))
	g2.boss = b2
	g2.boss_spawned = true
	b2.super_count = 1
	for i in range(60 * 6):
		g2.update_enemies(1.0/60)
		if b2.boss_arrived(): break
	g2.hurt_enemy(b2, 99999)
	check(g2.state == "won" and g2.next_suggest.world == 9, "World 2 won: World 9, Thalassa's next region (%s)" % [g2.next_suggest])
	g2.go_home()
	check(g2.state == "title" and g2.world == 9 and g2.profile.world == 9 and g2.profile.level_pick(9) == 1, "…HANGAR: home's next expedition is World 9 on NORMAL, not World 2 on VETERAN")
	g2.queue_free()
	await process_frame
	print("Next region checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

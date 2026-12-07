extends SceneTree
## (sf99) Campaign sector 5 is the final boss and nothing else: sector 4's results and pick, then
## the final boss straight in (everything carried over), no waves, no surge, one boss; sectors 1–4
## and the Boss Tower unchanged.
const T = preload("res://scripts/tuning.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func step(game, n: int = 1) -> void:
	for i in range(n):
		game.invincible = 999.0
		game._physics_process(1.0 / 60)

## Flies to the end of sector 4's barrage, through its results, into sector 5.
func through_sector_four(game, w: int) -> void:
	game.set_world(w)
	game.start_game()
	game.stage = 3
	game.next_stage()
	game.elapsed = game.BOSS_TIME + 0.1
	step(game, 2)
	game.barrage_points = game.barrage_goal
	step(game, 2)

func check_final_offers() -> void:
	var build := preload("res://scripts/skills.gd").new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 411
	build.take("orbiters")
	var varied := {}
	var earlier := {}
	var valid := true
	for i in 256:
		for id in build.offer(rng): earlier[id] = true
		var offer := build.offer(rng, 3, {"before_final": true})
		var distinct := {}
		for id in offer:
			distinct[id] = true
			varied[id] = true
		valid = valid and distinct.size() == 3 and not distinct.has("repair") and not distinct.has("magnet")
		valid = valid and (build.ROLE[offer[0]] == "BEST VS BOSSES" or not build.completes(offer[0]).is_empty())
	check(valid, "Final offers have three different cards, with a boss attack or offensive fusion and no late recovery or economy fillers")
	check(varied.has("chain") and varied.has("deflector"), "A Tesla Ring partner and defensive choices remain available")
	check(earlier.has("repair") and earlier.has("magnet"), "Earlier offers still include recovery and economy")
	for id in build.SKILLS:
		build.levels[id] = build.SKILLS[id].max
	build.levels.erase("magnet")
	build.levels.erase("repair")
	build.levels.erase("rapid")
	var last := build.offer(rng, 3, {"before_final": true, "unavailable": build.SUPPLIES})
	check(last.size() == 3 and last[0] == "rapid" and last.has("magnet") and last.has("repair"), "A nearly maxed build can still use every remaining pick")

func run_checks() -> void:
	check_final_offers()
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	# --- sector 4 → 5: the results, the pick, everything carried over ---------------------------
	game.skills_enabled = true
	through_sector_four(game, 1)
	check(game.stage == 4 and game.state == "transition" and game.build.pending >= 1, "Sector 4's barrage done: results and a skill pick wait")
	step(game, 1)
	check(game.drafting, "…the skill pick opens first")
	game.build.take("orbiters")
	game.build.take("chain")
	game.draft.clock = 1.0
	var pick: String = game.draft.choices[0]
	var before_lv: int = game.build.lv(pick)
	game.draft.cards[0].pressed.emit()
	check(not game.drafting and game.build.lv(pick) == before_lv + 1, "…the pick is taken (%s)" % pick)
	game.hull_hp = 40
	game.missiles = 4
	game.laser = 2
	var levels: Dictionary = game.build.levels.duplicate()
	var xp: int = game.build.xp
	step(game, 60 * 4)
	check(game.stage == 4 and game.state == "transition", "…then the results panel waits for CONTINUE")
	game.continue_sector()
	step(game, 2)
	check(game.stage == 5 and game.state == "playing", "CONTINUE goes on to sector 5")
	check(game.build.levels == levels and game.build.xp == xp and game.build.fusion("tesla"), "Skills, XP and fusions carry over (TESLA RING still on)")
	check(game.hull_hp == mini(game.max_hull_hp(), 40 + game.HEAL_SECTOR) and game.missiles == 4 and game.laser == 2, "Hull gets the usual sector repair (40 → %d), missiles kept (%d; sf109: no free one), lasers kept (%d)" % [game.hull_hp, game.missiles, game.laser])
	check(game.elapsed >= game.BOSS_TIME - game.FINAL_LEAD - 0.1, "No approach: the boss is %.1f s away" % (game.BOSS_TIME - game.elapsed))
	game.skills_enabled = false
	# --- every final boss: straight in, alone, its final form, its first super ----------------------
	var expect_species := ["warden", "bloat", "orrery", "harvester", "veilwing", "mirror", "golem", "snowman", "leviathan", "phoenix", "colossus", "mammoth", "mantis", "crab", "cantor", "kilnray", "strix", "djinn"]
	for w in range(1, 19):
		through_sector_four(game, w)
		game.open_draft()
		var final_choices: Array = game.draft.choices
		check(final_choices.size() == 3 and not final_choices.has("repair") and not final_choices.has("magnet") and game.Skills.ROLE[final_choices[0]] == "BEST VS BOSSES", "W%d: the barrage clear offers a final-boss attack" % w)
		game.draft.close()
		game.drafting = false
		game.build.pending = 0
		game.continue_sector()
		step(game, 1)
		check(game.stage == 5 and game.final_sector() and game.centre_title() == game.boss_name(), "W%d: sector 5 starts with the final boss in the top bar (%s), no APPROACH" % [w, game.centre_title()])
		var bosses := {}
		var others := 0
		var surge_seen := false
		var titles := {}
		var arrived_at := -1.0
		var t := 0.0
		for i in range(60 * 14):
			step(game, 1)
			t += 1.0 / 60
			for e in game.enemies:
				if not is_instance_valid(e): continue
				if e.kind == "boss": bosses[e.get_instance_id()] = true
				elif e.kind != "power": others += 1
			if game.surge_active() or game.surge > 0.0: surge_seen = true
			titles[game.centre_title()] = true
			if arrived_at < 0.0 and is_instance_valid(game.boss) and game.boss.boss_arrived(): arrived_at = t
		var b = game.boss
		check(bosses.size() == 1 and game.boss_spawned and is_instance_valid(b) and b.species == expect_species[w - 1], "W%d: one boss, the %s" % [w, expect_species[w - 1]])
		check(others == 0 and not surge_seen and not titles.has("APPROACH") and not titles.has("SURGE"), "W%d: no waves, no surge, no approach (titles %s)" % [w, str(titles.keys())])
		var arrival_window := Vector2(8.5, 9.2) if w == 10 else Vector2(2.6, 5.0)
		check(arrived_at >= arrival_window.x and arrived_at <= arrival_window.y, "W%d: in combat %.1f s after the sector starts" % [w, arrived_at])
		if not is_instance_valid(b): continue
		var base: int = [260, 230, 220, 220, game.VEILWING_HP][w - 1] if w <= 5 else 220
		var hp_ok: bool = b.max_hp == int(base * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[w - 1])
		check(hp_ok, "W%d: its usual health (%d)" % [w, b.max_hp])
		if b.super_count == 0:
			game.hurt_enemy(b, b.max_hp * 2)
			check(game.enemies.has(b) and b.hp == b.super_floor() and b.super_pending(), "W%d: its first super attack is still guaranteed (held at 50%%)" % w)
		# Victory.
		b.super_count = maxi(1, b.super_count)
		b.super_active = false
		var credits: int = game.profile.credits
		game.hurt_enemy(b, b.max_hp * 10)
		check(game.state == "won" and game.profile.cleared.has(w) and game.profile.credits > credits, "W%d: downing it wins the world (+%d shards)" % [w, game.profile.credits - credits])
		game.profile.cleared.clear()
	# --- the earlier sectors and the Boss Tower are as they were ---------------------------------------
	game.set_world(1)
	game.start_game()
	game.stage = 2
	game.next_stage()
	check(game.stage == 3 and game.elapsed < 1.0 and not game.final_sector(), "Sector 3 still starts with its approach")
	step(game, 60 * 20)
	check(game.enemies.any(func(e): return is_instance_valid(e) and e.kind != "boss" and e.kind != "power"), "…and its waves")
	game.start_tower()
	check(game.tower and not game.final_sector() and absf(game.elapsed - (game.BOSS_TIME - game.FINAL_LEAD)) < 0.01 and game.intro_t == 0.0, "The Boss Tower starts with the same entrance (sf103)")
	game.daily = false
	# --- (sf102) the entrance sequence ------------------------------------------------------------
	game.tower = false
	game.set_world(1)
	game.start_game()
	game.stage = 4
	game.next_stage()
	check(game.intro_t == 0.0 and game.intro_arrived < 0.0, "Sector 5 starts its entrance sequence")
	var FI = game.FinalIntro
	step(game, 30)
	check(FI.amount(game.intro_t, game.intro_arrived) > 0.9 and FI.scroll(game.intro_t, game.intro_arrived) < 0.4, "The bars are in, the world dims and the scenery slows")
	check(not is_instance_valid(game.boss), "No boss during the build-up (%.1f s)" % FI.LEAD)
	step(game, 60)
	check(is_instance_valid(game.boss) and not game.boss.boss_arrived() and FI.bar_fill(game.intro_t, game.intro_arrived) < 1.0, "The boss comes in, its health bar filling")
	var hp_full: bool = game.boss.hp == game.boss.max_hp
	var guard := 0
	while game.intro_arrived < 0.0 and guard < 600:
		step(game, 1)
		guard += 1
	check(game.intro_arrived >= 0.0 and game.boss.boss_arrived() and hp_full, "It arrives at full health; the shockwave rings out")
	check(FI.bar_fill(game.intro_t, game.intro_arrived) == 1.0, "Its bar is full once it's in place")
	step(game, 60)
	check(FI.amount(game.intro_t, game.intro_arrived) < 0.01, "The bars and the dim are gone a second into the fight")
	step(game, 120)
	check(game.intro_t < 0.0, "…and the whole sequence ends after its name card")
	game.queue_redraw()
	await process_frame
	game.start_game()
	check(game.intro_t < 0.0, "Other sectors have no entrance sequence")
	print("Final sector: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Final sector checks passed.")
	quit(1 if failures > 0 else 0)

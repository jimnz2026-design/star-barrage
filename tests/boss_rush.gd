extends SceneTree
## (sf116) BOSS RUSH (Jim: "Boss rush first, where the system chooses a boss weekly and rank the
## players by how fast they kill it"; local board now, shared skill picks, final form).
const BossRush = preload("res://scripts/boss_rush.gd")
const Daily = preload("res://scripts/daily.gd")
const Skills = preload("res://scripts/skills.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void: call_deferred("run_checks")

func run_checks() -> void:
	# The week: Monday to Sunday.
	var mon := 20261005
	check(BossRush.week(mon) == BossRush.week(20261011) and BossRush.week(20261012) == BossRush.week(mon) + 1 and BossRush.week(20261004) == BossRush.week(mon) - 1, "A week runs Monday to Sunday")
	check(BossRush.days_left(mon) == 7 and BossRush.days_left(20261011) == 1, "Days left: 7 on a Monday, 1 on a Sunday")
	# The boss: every one once per block of 13 weeks, never twice running.
	var all_blocks := true
	var repeats := 0
	for block in range(4):
		var seen := {}
		for i in range(BossRush.WORLDS): seen[BossRush.world(block * BossRush.WORLDS + i)] = true
		all_blocks = all_blocks and seen.size() == BossRush.WORLDS
	for wk in range(1, 80):
		if BossRush.world(wk) == BossRush.world(wk - 1): repeats += 1
	check(all_blocks, "Every boss comes once in each block of 13 weeks")
	check(repeats == 0, "Never the same boss two weeks running")
	# The offers: the same three offers of three, nine different skills.
	var w := BossRush.week(mon)
	var o: Array = BossRush.offers(w)
	var ids := {}
	for row in o:
		for id in row: ids[id] = true
	check(o.size() == 3 and o.all(func(r): return r.size() == 3) and ids.size() == 9, "Three offers of three, nine different skills (%s)" % str(o))
	check(BossRush.offers(w) == o and BossRush.offers(w + 1) != o, "The same offers all week, new ones next week")
	# The board.
	var board: Array = BossRush.rivals(w)
	var sorted := true
	for i in range(1, board.size()): sorted = sorted and board[i - 1].time <= board[i].time
	check(board.size() == BossRush.RIVALS and sorted and BossRush.rivals(w) == board, "The practice board: %d rival times, fastest first, the same all week" % BossRush.RIVALS)
	check(BossRush.rank(w, 0.1) == 1 and BossRush.rank(w, 9999.0) == BossRush.RIVALS + 1, "Rank: 1 for the fastest, last for the slowest")
	check(BossRush.clock(83.46) == "1:23.4" and BossRush.clock(5.0) == "0:05.0", "Times read m:ss.s")
	# A run.
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	await process_frame
	game.profile.items.missile = 1
	var cleared_before: Array = game.profile.cleared.duplicate()
	game.start_boss_rush()
	var week := BossRush.this_week()
	check(game.boss_rush and game.state == "playing" and game.stage == 5 and game.world == BossRush.world(week), "BOSS RUSH flies this week's boss in its final form (world %d)" % game.world)
	check(game.missiles == 0 and game.profile.items.missile == 1, "No ARMORY supplies are packed (the pack is kept)")
	check(game.build.pending == BossRush.PICKS and game.hull_hp == game.max_hull_hp(), "Three picks waiting and a full hull")
	var picked := []
	for i in range(BossRush.PICKS):
		for f in range(20):
			await process_frame
			if game.drafting: break
		check(game.drafting and game.draft.choices == BossRush.offers(week)[i], "Pick %d offers the week's offer %d (%s vs %s)" % [i + 1, i + 1, str(game.draft.choices), str(BossRush.offers(week)[i])])
		var id: String = game.draft.choices[0]
		game.draft.close()
		game.on_skill_picked(id)
		picked.append(id)
	for f in range(3): await process_frame
	check(not game.drafting and game.build.picks_taken() == BossRush.PICKS, "Three skills taken, no more picks")
	# The clock runs only once the boss is in.
	var t0: float = game.rush_time
	for f in range(400):
		await physics_frame
		if is_instance_valid(game.boss) and game.boss.boss_arrived(): break
	check(is_instance_valid(game.boss) and t0 == 0.0, "The boss comes in; no time counted before it can be hurt")
	for f in range(30): await physics_frame
	var t1: float = game.rush_time
	check(t1 > 0.2, "The clock runs during the fight (%.2f s)" % t1)
	game.paused = true
	check(not game.can_pause_save(), "No SAVE & EXIT in the rush")
	for f in range(20): await physics_frame
	check(game.rush_time == t1, "Paused time is not counted")
	game.paused = false
	# The kill.
	var credits: int = game.profile.credits
	game.boss.super_count = 1
	game.hurt_enemy(game.boss, game.boss.max_hp * 10)
	await process_frame
	var tenths := int(round(game.rush_time * 10.0))
	check(game.state == "won", "Killing it ends the run")
	check(game.rush_reward == BossRush.REWARD and game.profile.credits >= credits + BossRush.REWARD and game.profile.rush_paid == week, "The first kill this week pays %d shards" % BossRush.REWARD)
	check(game.rush_new_best and game.profile.rush_best == tenths and game.profile.rush_week == week, "The time is the week's best (%s)" % BossRush.clock(tenths / 10.0))
	check(game.rush_rank == BossRush.rank(week, tenths / 10.0), "Ranked on the practice board: #%d" % game.rush_rank)
	check(game.profile.cleared == cleared_before, "A rush kill does not count as a campaign clear")
	# Again: no second payment; a slower time keeps the best, a faster one replaces it.
	game.relaunch()
	check(game.boss_rush and game.build.pending == BossRush.PICKS, "Fly it again: the same rush from the start")
	game.rush_time = 999.0
	game.finish_boss_rush()
	check(game.rush_reward == 0 and not game.rush_new_best and game.profile.rush_best == tenths, "A slower kill: no shards, the best kept")
	game.rush_time = 0.2
	game.finish_boss_rush()
	check(game.rush_new_best and game.profile.rush_best == 2 and is_equal_approx(game.rush_best_time(), 0.2), "A faster kill becomes the best")
	# Last week's best does not count this week.
	game.profile.rush_week = week - 1
	check(game.rush_best_time() == 0.0, "Last week's time is not this week's best")
	# The title screen: the BOSS RUSH card and its page.
	game.state = "title"
	game.boss_rush = false
	game.profile.rush_week = week
	var dash = null
	for child in game.get_children():
		if child.get_script() == load("res://scripts/dashboard.gd"): dash = child
	await process_frame
	# (sf156) Its card is on the CHALLENGES page.
	dash.navigate("challenges")
	var card = null
	for b in dash.controls:
		if b.text == "BOSS RUSH": card = b
	check(card != null and String(card.sub).ends_with("best 0:00.2"), "CHALLENGES' BOSS RUSH card shows the week's best (%s)" % (card.sub if card != null else ""))
	dash.navigate("boss rush")
	var start = null
	for b in dash.controls:
		if b.text == "START": start = b
	check(start != null, "Its page has START")
	start.pressed.emit()
	await process_frame
	check(game.boss_rush and game.state == "playing", "START launches the rush")
	game.queue_free()
	await process_frame
	print("Boss rush: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)

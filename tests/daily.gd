extends SceneTree
## (sf98) The daily run, the first-flight hints and the skill cards.
const Daily = preload("res://scripts/daily.gd")
const Skills = preload("res://scripts/skills.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func steps(game, n: int) -> void:
	for i in range(n):
		game.invincible = 999.0
		game.hull_hp = game.max_hull_hp()
		game._physics_process(1.0 / 60)
		game.coach._process(1.0 / 60)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.skills_enabled = false
	await process_frame
	# --- the day's plan ---------------------------------------------------------------------
	var seen := {}
	for d in range(13): seen[Daily.world(Daily.EPOCH.year * 10000 + 101 + d)] = true
	check(seen.size() == 13, "Thirteen days in a row fly all thirteen worlds (%d)" % seen.size())
	check(Daily.world(20261003) == Daily.world(20261003) and Daily.starter(20261003) == Daily.starter(20261003), "The same date gives the same run")
	var valid := true
	var fusion_days := 0
	for d in [20261001, 20261002, 20261003, 20261004, 20261005, 20261006]:
		var s: Array = Daily.starter(d)
		if s.size() != 2 or not Skills.SKILLS.has(s[0]) or not Skills.SKILLS.has(s[1]) or s[0] == s[1]: valid = false
		for pair in Daily.FUSION_PAIRS:
			if pair.has(s[0]) and pair.has(s[1]): fusion_days += 1
	check(valid, "Each day starts with two different, real skills")
	check(fusion_days == 2, "Every third day they are a fusion pair (%d in 6 days)" % fusion_days)
	check(Daily.days_between(20261031, 20261101) == 1 and Daily.days_between(20261231, 20270101) == 1 and Daily.days_between(20261001, 20261003) == 2, "Days are counted across months and years")
	check(Daily.next_streak(20261002, 4, 20261003) == 5 and Daily.next_streak(20261001, 4, 20261003) == 1 and Daily.next_streak(20261003, 5, 20261003) == 5 and Daily.next_streak(0, 0, 20261003) == 1, "A streak grows day by day, starts again after a missed day, and counts a day once")
	check(Daily.reward(1) == Daily.REWARD and Daily.reward(3) == Daily.REWARD + 2 * Daily.STREAK_BONUS and Daily.reward(30) == Daily.reward(Daily.STREAK_CAP), "The reward grows with the streak, up to a cap")
	check(Daily.live_streak(20261002, 4, 20261003) == 4 and Daily.live_streak(20261001, 4, 20261003) == 0, "A missed day shows the streak as gone")
	# --- flying it -----------------------------------------------------------------------------
	game.profile.daily_last = 0
	game.profile.daily_streak = 0
	game.start_daily()
	var day := Daily.today()
	check(game.daily and game.state == "playing" and game.world == Daily.world(day) and game.stage == Daily.STAGE, "DAILY RUN flies today's world, sector %d" % Daily.STAGE)
	var start: Array = Daily.starter(day)
	check(game.build.levels.is_empty() and game.build.pending == 0, "Skills off: no skills, no pick")
	# (sf140) With skills: none given, a pick between today's two.
	game.skills_enabled = true
	game.start_daily()
	check(game.build.levels.is_empty() and game.build.pending == 1, "…with no skills given, only a pick to make")
	game._physics_process(1.0 / 60)
	check(game.drafting and game.draft.choices == start and game.draft.boss_title == "TODAY'S SKILLS", "…the first pick is today's two skills (%s, %s)" % start)
	check(game.draft.cards[0].position.x > game.draft.XS[0] and absf(game.draft.cards[0].position.x + game.draft.cards[1].position.x + game.draft.CARD.x - 1280.0) < 1.0, "…two cards, centred")
	var t0: float = game.elapsed
	game._physics_process(1.0 / 60)
	check(game.elapsed == t0, "…and the flight waits for it")
	game.draft.close()
	game.on_skill_picked(start[1])
	var taken: bool = game.build.supply_picks == 1 if start[1] in Skills.SUPPLIES else game.build.lv(start[1]) == 1
	check(taken and game.build.lv(start[0]) == 0 and game.build.pending == 0 and not game.drafting, "Taking one: only that one (%s)" % start[1])
	game.skills_enabled = false
	game.start_daily()
	steps(game, 360)
	var first: Array = game.enemies.map(func(e): return [e.kind, Vector2i(e.position)])
	game.start_daily()
	steps(game, 360)
	var second: Array = game.enemies.map(func(e): return [e.kind, Vector2i(e.position)])
	check(first.size() > 0 and first == second, "Its waves are the same each time it is flown (%d monsters)" % first.size())
	# Clearing it: the reward, the streak, the best score; once a day.
	var credits: int = game.profile.credits
	game.elapsed = game.BOSS_TIME + 1.0
	steps(game, 30)
	var b = game.boss
	check(is_instance_valid(b), "Its boss comes")
	if is_instance_valid(b):
		b.super_count = 1
		game.score = 5000
		game.hurt_enemy(b, b.max_hp * 10)
	check(game.state == "won" and game.build.pending == 0, "Downing it clears the daily run (no next sector, no pick)")
	check(game.profile.daily_last == day and game.profile.daily_streak == 1 and game.daily_reward == Daily.reward(1) and game.profile.credits >= credits + Daily.reward(1), "+%d shards and a 1-day streak" % game.daily_reward)
	check(game.profile.daily_best >= 5000 and game.daily_cleared_today() and game.daily_streak() == 1, "Its score is kept as the best")
	game.relaunch()
	check(game.daily and game.stage == Daily.STAGE, "FLY AGAIN flies the daily run again")
	credits = game.profile.credits
	game.elapsed = game.BOSS_TIME + 1.0
	steps(game, 30)
	b = game.boss
	if is_instance_valid(b):
		b.super_count = 1
		game.hurt_enemy(b, b.max_hp * 10)
	check(game.state == "won" and game.daily_reward == 0 and game.profile.daily_streak == 1, "A second clear the same day pays no more and keeps the streak")
	game.start_game()
	check(not game.daily and game.stage == 1, "LAUNCH is the campaign again")
	# The dashboard's button.
	var dash: Node = null
	for c in game.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("dashboard.gd"): dash = c
	game.state = "title"
	# (sf156) It is on the CHALLENGES page.
	dash.navigate("challenges")
	var found := false
	for btn in dash.controls:
		# (sf106) The card's second line carries its state and the (quieter) streak.
		if btn.text.begins_with("DAILY RUN"): found = String(btn.sub).begins_with("Done") and String(btn.sub).contains("1-day streak")
	check(found, "CHALLENGES has DAILY RUN, marked done with the streak")
	# --- first-flight hints ------------------------------------------------------------------------
	game.profile.hints_seen.clear()
	game.set_world(1)
	game.start_game()
	steps(game, 60)
	# (sf153, Jim: "Remove First flight instructions")
	check(game.coach.current == "" and not game.profile.hints_seen.has("fly"), "No first-flight instructions")
	game.drop_gem(Vector2(600, 300), 1)
	steps(game, 2)
	check(game.coach.current == "gems" or game.coach.queue.has("gems"), "The first XP gems are explained")
	game.coach.current = ""
	game.coach.queue.clear()
	game.elapsed = game.BOSS_TIME + 1.0
	for i in range(60 * 8):
		steps(game, 1)
		if is_instance_valid(game.boss) and game.boss.boss_arrived(): break
	steps(game, 2)
	check(game.coach.current == "core", "The first boss: where to shoot")
	game.coach.age = 99.0
	steps(game, 2)
	check(game.coach.current == "marks", "…then what its red marks mean")
	game.boss.super_wait = 0.0
	for i in range(60 * 4):
		steps(game, 1)
		if game.boss.super_warn > 0.0: break
	steps(game, 2)
	check(game.coach.current == "super", "The first super attack: it cannot be hurt, dodge")
	game.profile.hints_seen.clear()
	game.coach.current = ""
	game.coach.queue.clear()
	game.set_autopilot(true)
	game.start_game()
	steps(game, 60)
	check(game.coach.current == "" and game.profile.hints_seen.is_empty(), "No hints on the autopilot")
	game.set_autopilot(false)
	# --- the skill cards ----------------------------------------------------------------------------
	var briefs_ok := true
	for id in Skills.SKILLS:
		if not Skills.BRIEF.has(id) or Skills.BRIEF[id].size() != maxi(1, Skills.SKILLS[id].max): briefs_ok = false
	check(briefs_ok, "Every skill has one concrete benefit per level")
	game.skills_enabled = true
	game.profile.hints_seen.clear()
	game.start_game()
	game.build.pending = 1
	steps(game, 1)
	check(game.drafting and game.draft.first_time, "The first card screen explains how skills work")
	game.draft.clock = 1.0
	game.draft.mobile_mode = true
	var pick: String = game.draft.choices[1]
	game.draft.cards[1].pressed.emit()
	check(game.drafting and game.draft.armed == 1, "On touch, the first tap selects a card (its details show)")
	game.draft.cards[1].pressed.emit()
	check(not game.drafting and game.build.lv(pick) == 1, "…and a second tap takes it")
	game.draft.mobile_mode = false
	game.build.pending = 1
	steps(game, 1)
	check(game.drafting and not game.draft.first_time, "Later card screens do not repeat it")
	game.draft.clock = 1.0
	game.draft.cards[0].pressed.emit()
	check(not game.drafting, "With a mouse, a click takes a card at once")
	print("Daily: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Daily checks passed.")
	quit(1 if failures > 0 else 0)

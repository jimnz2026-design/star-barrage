extends SceneTree
## (sf90) The sector results panel and the simplified combat HUD: the panel waits for CONTINUE
## (the autopilot goes on by itself), what it lists, the top bar's centre, what the HUD layer no
## longer redraws for, the pause button's place, and the combat colours.
const Pal = preload("res://scripts/palette.gd")
const CombatArt = preload("res://scripts/combat_art.gd")
const Mobile = preload("res://scripts/mobile_controls.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func fresh(game) -> void:
	game.set_world(1)
	game.start_game()
	game.invincible = 0.0
	game.bullets.clear()
	for e in game.enemies.duplicate(): game.remove_enemy(e)
func key(game, code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	game._input(e)
func kill_boss(game) -> void:
	game.boss = game.spawn("boss", Vector2(1120, 360))
	game.boss.super_count = 1
	game.hurt_enemy(game.boss, game.boss.max_hp)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.skills_enabled = false
	await process_frame
	# The top bar's centre: the approach, then the boss.
	fresh(game)
	check(game.centre_title() == "APPROACH", "Before the boss the centre shows the approach")
	game.boss = game.spawn("boss", Vector2(1120, 360))
	check(game.centre_title() == game.boss_name(), "With a boss it shows the boss (%s)" % game.centre_title())
	game.remove_enemy(game.boss)
	game.boss = null
	# The HUD layer no longer redraws for the score (it is on the pause screen and the results).
	var sig: Array = game.hud_signature()
	game.score += 1234
	check(game.hud_signature() == sig, "A score change does not redraw the HUD bars")
	game.missiles += 1
	check(game.hud_signature() != sig, "A missile count change does")
	# The results panel.
	fresh(game)
	game.profile.credits = 600
	game.salvage = 400
	game.boss_clock = 12.0
	kill_boss(game)
	check(game.state == "transition" and game.credits_before_pay == 600, "A boss kill opens the results (600 shards held before the payout)")
	var t: Dictionary = game.tally
	check(int(t.salvage) > 400 and int(t.no_hit) == int(t.salvage) / 2 and int(t.fast) == int(t.salvage) / 4, "The tally: salvage with its no-hit and fast-kill bonuses (%s)" % str(t))
	check(int(t.total) >= int(t.salvage) + int(t.no_hit) + int(t.fast), "The total includes the scanner's extra")
	check(game.profile.credits == 600 + int(t.total), "The payout is banked")
	# (sf131) Looks are earned now: the panel lists the ones a goal just unlocked.
	game.fresh_unlocks = ["ark"]
	var fresh_gear: Array = game.newly_affordable()
	check(fresh_gear == ["Solar ark"], "Looks just unlocked are listed (%s)" % str(fresh_gear))
	for i in range(240): game._physics_process(1.0 / 60)
	check(game.state == "transition" and game.stage == 1, "The panel waits for CONTINUE (4 s on)")
	key(game, KEY_ENTER)
	game._physics_process(1.0 / 60)
	check(game.state == "playing" and game.stage == 2, "ENTER continues to sector 2")
	# CONTINUE is ignored for its first moment (a tap carried over from the fight or the pick).
	game.boss_clock = 0.0
	kill_boss(game)
	key(game, KEY_SPACE)
	game._physics_process(1.0 / 60)
	check(game.state == "transition", "A key in the panel's first %.1f s does nothing" % game.RESULTS_MIN)
	for i in range(40): game._physics_process(1.0 / 60)
	key(game, KEY_SPACE)
	game._physics_process(1.0 / 60)
	check(game.state == "playing" and game.stage == 3, "SPACE continues after that")
	# The button.
	kill_boss(game)
	for i in range(40): game._physics_process(1.0 / 60)
	game._process(1.0 / 60)
	check(game.continue_button.visible and not game.continue_button.disabled, "CONTINUE shows on the panel")
	game.continue_button.pressed.emit()
	game._physics_process(1.0 / 60)
	game._process(1.0 / 60)
	check(game.state == "playing" and game.stage == 4 and not game.continue_button.visible, "Pressing CONTINUE starts sector 4 and hides it")
	# The autopilot goes on by itself.
	game.set_autopilot(true)
	kill_boss(game)
	game.state = "transition"
	game.transition = 3.0
	for i in range(200): game._physics_process(1.0 / 60)
	check(game.stage == 5, "The autopilot continues on its own after 3 s")
	game.set_autopilot(false)
	# Next purchase and number grouping.
	var goal: Array = game.next_purchase()
	check(goal.size() == 2 and goal[0] == "Raptor" and String(goal[1]) == "Clear a world", "Next look: the nearest goal (%s)" % str(goal))
	check(game.grouped(1234567) == "1,234,567" and game.grouped(950) == "950", "Shard amounts are grouped by thousands")
	# The pause button sits in the top bar's right end (touch).
	check(Mobile.PAUSE_CENTER.y < 78.0 and Mobile.PAUSE_CENTER.x > 1200.0, "The touch PAUSE button is in the top bar, top right")
	# Colours: one meaning each.
	check(CombatArt.MODULE_GLOW.health == Pal.MINT, "Repair glows mint (recovery), not red")
	check(Pal.GOLD != Pal.MINT and Pal.DANGER != Pal.WARN and Pal.WEAK != Pal.STEEL, "The palette's colours are distinct")
	print("Results and HUD: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Results and HUD checks passed.")
	quit(1 if failures > 0 else 0)

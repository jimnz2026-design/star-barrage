extends SceneTree
## LASER WARS (sf188; sf189: instant beams; sf190: rounds, feel, rewards, seasons; sf191: short
## beams and LONG / WIDE power-ups on the middle line, no beam colours): the duel's rules (the count-in, each ship kept in its
## half, the instant beam that holds the ship still while it shines, its cooldown, a strike only on
## the line, the struck laser knocked offline, the grace after a strike, a clash, three strikes to
## win), the ladder (Elo ratings, named rivals near your rating, tiers), the CPU (it keeps off the line while it cools, it strikes a ship that sits
## still, its duels end), and the game around it (the home
## button and page, FIGHT, the laser key and touch button, no supplies or dash, the end screen,
## DUEL AGAIN, HANGAR and QUIT bringing the pilot's world back).
const LW = preload("res://scripts/laser_wars.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

## A CPU that never moves or fires (rules tests).
const STILL := {"react": Vector2(9, 9), "lapse": 0.0, "lapse_react": Vector2(9, 9), "aim": -1.0, "lead": 0.0, "speed": 0.0}
const DT := 1.0 / 60.0

func fresh(seed_value: int = 7) -> RefCounted:
	var d = LW.new(seed_value)
	d.ai = LW.brain(STILL)
	return d

func run_game(game, seconds: float) -> void:
	for i in range(int(seconds * 60.0)): game._physics_process(DT)

func run(d, seconds: float, move: Vector2 = Vector2.ZERO, fire_at: int = -1) -> void:
	for i in range(int(seconds * 60.0)):
		d.step(DT, move, LW.SPEED, i == fire_at)

func past_count(d) -> void:
	run(d, LW.COUNT_IN + 0.05)

func run_checks() -> void:
	LW.save_path = "user://laser_wars_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LW.save_path))
	rules()
	cpu()
	records()
	await game_side()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LW.save_path))
	print("Laser Wars checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

func rules() -> void:
	var d = fresh()
	var start: Vector2 = d.me.p
	d.step(DT, Vector2.RIGHT, LW.SPEED, true)
	check(Vector2(d.me.p) == start and float(d.me.beam) < 0.0 and d.count > 0.0, "Before FIGHT nothing moves or fires (the count-in)")
	var fought := false
	for i in range(int(LW.COUNT_IN * 60.0) + 5):
		d.step(DT, Vector2.ZERO, LW.SPEED, false)
		if d.events.has("fight"): fought = true
	check(fought and d.count == 0.0, "FIGHT after the %.1f s count-in" % LW.COUNT_IN)
	run(d, 3.0, Vector2.RIGHT)
	check(float(d.me.p.x) <= LW.LEFT.end.x and float(d.me.p.x) < LW.MID_X, "The pilot's ship stops at its half's edge (x %d < middle %d)" % [int(d.me.p.x), int(LW.MID_X)])
	# Fire: the beam is instant, at the ship's height; the ship is held while it shines.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 250)
	d.cpu.p = Vector2(800, 250)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.events.has("beam_me") and d.events.has("hit_cpu") and float(d.me.aim) == 250.0, "A press fires the beam at once and strikes the rival on its line the same instant")
	check(is_equal_approx(float(d.me.cool), LW.COOLDOWN - DT), "…and starts the %.1f s cooldown" % LW.COOLDOWN)
	check(is_equal_approx(float(d.cpu.cool), LW.COOLDOWN) and float(d.cpu.grace) > 0.0, "The struck ship's laser is knocked offline (its cooldown starts over) and it is safe for its grace")
	d.step(DT, Vector2.DOWN, LW.SPEED, false)
	check(Vector2(d.me.p) == Vector2(500, 250), "A ship can't move while its beam shines")
	run(d, LW.BEAM_T + LW.HIT_STOP + 0.1, Vector2.DOWN)
	check(float(d.me.p.y) > 250.0, "…and moves again once it is out")
	# The cooldown: a press before it is over does nothing.
	d = fresh()
	past_count(d)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	run(d, LW.BEAM_T + 0.1)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(not d.events.has("beam_me") and float(d.me.cool) > 0.0, "No second shot while the laser cools")
	run(d, LW.COOLDOWN)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.events.has("beam_me"), "…and it fires again once cool (unlimited shots)")
	# Off the line: no strike.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 250)
	d.cpu.p = Vector2(800, 250 + LW.HIT_R + 4)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	run(d, 1.0)
	check(int(d.cpu.hits) == 0, "A ship off the line (by %d px) is not struck" % int(LW.HIT_R + 4))
	# (sf190) Rounds: HITS strikes take a round, ROUNDS rounds the duel; between rounds both ships
	# start again from their corners.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360)
	var events: Array = []
	var reset_ok := false
	var seen_round := false
	for i in range(60 * 30):
		d.step(DT, Vector2.ZERO, LW.SPEED, true)
		events.append_array(d.events)
		if d.events.has("round_me"): seen_round = true
		if seen_round and not reset_ok and d.round_no == 2:
			reset_ok = int(d.cpu.hits) == 0 and Vector2(d.me.p) == Vector2(220, 360) and Vector2(d.cpu.p) == Vector2(1060, 360) and d.count > 0.0
			# (Back within reach of the short beam for the rest of the test.)
			d.me.p = Vector2(500, 360)
			d.cpu.p = Vector2(800, 360)
		if d.over != "": break
	check(seen_round and reset_ok, "A round goes to %d strikes; the next starts from the corners, the loser's plates full, after a count-in" % LW.HITS)
	# (sf195) 3 HP, and the winner of a round keeps the damage it took into the next.
	check(LW.HITS == 3, "Each ship has 3 HP")
	var cd = fresh()
	past_count(cd)
	cd.me.hits = 1
	cd.cpu.hits = LW.HITS - 1
	cd.me.p = Vector2(500, 360)
	cd.cpu.p = Vector2(800, 360)
	cd.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(cd.pending == "round_me" and not cd.calls.any(func(c): return String(c.text) == "FLAWLESS ROUND"), "Taking a round while carrying damage is not FLAWLESS ROUND")
	for i in range(60 * 5):
		cd.step(DT, Vector2.ZERO, LW.SPEED, false)
		if cd.round_no == 2: break
	check(cd.round_no == 2 and int(cd.me.hits) == 1 and int(cd.cpu.hits) == 0, "Next round: the winner still has its damage (%d HP left), the loser is back to %d HP" % [LW.HITS - int(cd.me.hits), LW.HITS - int(cd.cpu.hits)])
	# The rival takes round two with 1 HP left: the final round starts with the pilot one strike
	# from the duel.
	cd.me.hits = LW.HITS
	cd.cpu.hits = LW.HITS - 1
	cd.rounds_cpu = 1
	cd.events.clear()
	cd.next_round()
	check(cd.rounds_me == 1 and int(cd.me.hits) == 0 and int(cd.cpu.hits) == LW.HITS - 1 and cd.match_point == "me" and not cd.events.has("match_point"), "…so a winner one plate from the duel starts the round at match point (not called over FINAL ROUND)")
	check(d.over == "won" and d.rounds_me == LW.ROUNDS and d.rounds_cpu == 0 and events.has("won"), "Winning %d rounds wins the duel" % LW.ROUNDS)
	var after: float = d.clock
	run(d, 1.0, Vector2.UP)
	check(d.clock == after, "The duel stops at the last strike")
	# (sf190) The feel: a strike freezes the duel a moment and shakes the arena; the strike that
	# takes a round plays in slow motion before the round is called; FIRST STRIKE, MATCH POINT and
	# FLAWLESS are called.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.events.has("hit_cpu") and d.stop > 0.0 and d.shake > 0.9, "A strike freezes the duel (%.2f s) and shakes the arena" % LW.HIT_STOP)
	check(not d.calls.is_empty() and String(d.calls[-1].text) == "FIRST STRIKE", "…the first one is called FIRST STRIKE")
	var frozen: Vector2 = d.me.p
	d.step(DT, Vector2.DOWN, LW.SPEED, false)
	check(Vector2(d.me.p) == frozen, "Nothing moves during the freeze")
	for k in range(LW.HITS - 2):
		run(d, LW.COOLDOWN + 0.2)
		d.step(DT, Vector2.ZERO, LW.SPEED, true)
	run(d, LW.COOLDOWN + 0.2)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.events.has("hit_cpu") and d.pending == "round_me" and is_equal_approx(d.slow, LW.ROUND_SLOW), "The strike that takes a round plays in slow motion (%.2f s)" % LW.ROUND_SLOW)
	check(d.calls.any(func(c): return String(c.text) == "FLAWLESS ROUND"), "A round won without being struck: FLAWLESS ROUND")
	var called_at := -1.0
	var tt := 0.0
	for i in range(120):
		d.step(DT, Vector2.ZERO, LW.SPEED, false)
		tt += DT
		if d.events.has("round_me") and called_at < 0.0: called_at = tt
	check(called_at > LW.ROUND_SLOW - 2.0 * DT and called_at < LW.ROUND_SLOW + 2.0 * DT, "…then the round is called (after %.2f s)" % called_at)
	# Round 2: one strike from the duel is MATCH POINT.
	for i in range(60 * 5):
		d.step(DT, Vector2.ZERO, LW.SPEED, false)
		if d.count <= 0.0 and d.brk <= 0.0: break
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	for k in range(LW.HITS - 2):
		run(d, LW.COOLDOWN + 0.2)
		d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.events.has("match_point") and String(d.calls[-1].text) == "MATCH POINT", "One strike from the duel: MATCH POINT")
	run(d, LW.COOLDOWN + 0.2)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.pending == "won" and is_equal_approx(d.slow, LW.MATCH_SLOW) and d.over == "", "The last strike of the duel plays in slow motion (%.2f s) before the end" % LW.MATCH_SLOW)
	check(d.calls.any(func(c): return String(c.text) == "FLAWLESS"), "A duel won without being struck: FLAWLESS")
	run(d, LW.MATCH_SLOW + 0.05)
	check(d.over == "won", "…then it is won")
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 400)
	d.cpu.p = Vector2(800, 400)
	d.cpu.grace = 0.5
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	run(d, 0.1)
	check(int(d.cpu.hits) == 0, "A ship just struck is safe for its grace")
	# A clash: both beams on one line.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 300)
	d.cpu.p = Vector2(800, 310)
	d.ai = LW.brain({"react": Vector2(0, 0), "lapse": 0.0, "lapse_react": Vector2(0, 0), "aim": 30.0, "lead": 0.0, "speed": 0.0})
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	var clashed: bool = d.events.has("clash")
	check(clashed and d.events.has("beam_cpu") and int(d.me.hits) == 0 and int(d.cpu.hits) == 0, "Two shots on one line in the same instant clash: nobody is struck")
	# (sf191) A short beam at first: it reaches only BEAM_LEN past the nose.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(300, 360)
	d.cpu.p = Vector2(800, 360)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(d.events.has("beam_me") and int(d.cpu.hits) == 0, "The beam starts short: a rival %d px past its reach is not struck" % int(800 - (334 + LW.BEAM_LEN + LW.SHIP_HALF)))
	# (sf192) At first, a ship at the far edge of its half is out of reach of the other at the very
	# front of its own (both ways); one LONG power-up reaches it.
	d = fresh()
	past_count(d)
	d.cpu.p = Vector2(LW.RIGHT.position.x, 360)
	d.me.p = Vector2(LW.LEFT.position.x, 360)
	var far_safe: bool = not LW.reaches(d.cpu, Vector2(d.me.p)) and not LW.reaches(d.me, Vector2(LW.RIGHT.end.x, 360))
	var safe_strip: float = (LW.nose_x(d.cpu) - LW.BEAM_LEN - LW.SHIP_HALF) - LW.LEFT.position.x
	d.shoot(d.cpu)
	d.step(DT, Vector2.ZERO, LW.SPEED, false)
	check(far_safe and int(d.me.hits) == 0 and safe_strip > 150.0, "At first the beam can't reach a ship at the far edge of its half, even from the front of the other half (a %d px safe strip)" % int(safe_strip))
	d.cpu.long = 1
	check(LW.reaches(d.cpu, Vector2(d.me.p)), "…until a LONG power-up")
	# A power-up comes POWER_FIRST into the round, on the middle line, bobbing up and down.
	d = fresh()
	past_count(d)
	var appeared := false
	for i in range(int((LW.POWER_FIRST + 0.1) * 60.0)):
		d.step(DT, Vector2.ZERO, LW.SPEED, false)
		if d.events.has("power"): appeared = true
	var y0: float = d.power_at().y
	run(d, 0.5)
	check(appeared and not d.power.is_empty() and d.power_at().x == LW.MID_X and absf(d.power_at().y - y0) > 20.0, "A power-up appears on the middle line after %.0f s and bobs up and down" % LW.POWER_FIRST)
	# Taken from the front edge of a half.
	d.power.kind = "long"
	d.me.p = Vector2(LW.LEFT.end.x, d.power_at().y)
	d.step(DT, Vector2.ZERO, LW.SPEED, false)
	check(d.events.has("power_me") and int(d.me.long) == 1 and d.power.is_empty() and String(d.calls[-1].text) == "LONG BEAM", "A ship at the front of its half takes it: LONG BEAM")
	check(is_equal_approx(LW.beam_len(d.me), LW.BEAM_LEN + LW.LONG_STEP), "LONG: the beam reaches %d px further" % int(LW.LONG_STEP))
	d.me.p = Vector2(300, 360)
	d.cpu.p = Vector2(800, 360)
	run(d, 0.2)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(int(d.cpu.hits) == 1, "…and now strikes the rival it could not reach")
	# WIDE: a wider strike.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360 + LW.HIT_R + 6)
	d.me.wide = 1
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(int(d.cpu.hits) == 1 and LW.hit_r(d.me) == LW.HIT_R + LW.WIDE_STEP, "WIDE: the beam strikes %d px further off its line" % int(LW.WIDE_STEP))
	# Each stops at its most; they last the duel.
	d.me.long = LW.LONG_MAX
	d.power = {"kind": "long", "t": 0.0, "phase": 0.0}
	d.take_power(d.me)
	check(int(d.me.long) == LW.LONG_MAX, "LONG stops at %d" % LW.LONG_MAX)
	d.next_round()
	check(int(d.me.long) == LW.LONG_MAX and int(d.me.wide) == 1 and d.power.is_empty() and is_equal_approx(d.power_wait, LW.POWER_FIRST), "A new round keeps the beams' power-ups (the duel's); the next power-up comes %.0f s in" % LW.POWER_FIRST)
	# Untaken, it fades; the next comes POWER_GAP later.
	d = fresh()
	past_count(d)
	d.power_wait = 0.0
	d.step(DT, Vector2.ZERO, LW.SPEED, false)
	d.me.p = Vector2(200, 360)
	d.cpu.p = Vector2(1100, 360)
	var gone_after := 0.0
	for i in range(60 * 10):
		d.step(DT, Vector2.ZERO, LW.SPEED, false)
		gone_after += DT
		if d.power.is_empty(): break
	check(absf(gone_after - LW.POWER_LIFE) < 0.1, "An untaken power-up fades after %.0f s" % LW.POWER_LIFE)
	# (sf192) DASH: a fast burst along the stick, untouchable while it lasts, then a recharge; not
	# while firing.
	d = fresh()
	past_count(d)
	d.me.p = Vector2(400, 360)
	d.step(DT, Vector2.UP, LW.SPEED, false, true)
	check(d.events.has("dash_me") and float(d.me.dash_t) > 0.0, "DASH starts a dash")
	run(d, LW.DASH_T)
	var dashed: float = 360.0 - float(d.me.p.y)
	check(dashed > LW.DASH_SPEED * LW.DASH_T * 0.8, "…a burst of %d px in %.1f s (plain flying: %d)" % [int(dashed), LW.DASH_T, int(LW.SPEED * LW.DASH_T)])
	d.step(DT, Vector2.DOWN, LW.SPEED, false, true)
	check(not d.events.has("dash_me") and float(d.me.dash_cool) > 0.0, "…then recharges for %.1f s" % LW.DASH_COOL)
	run(d, LW.DASH_COOL)
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360)
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	d.step(DT, Vector2.UP, LW.SPEED, false, true)
	check(not d.events.has("dash_me"), "No dash while the beam shines")
	d = fresh()
	past_count(d)
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360)
	d.cpu.dash_t = 0.1
	d.step(DT, Vector2.ZERO, LW.SPEED, true)
	check(int(d.cpu.hits) == 0, "A dashing ship can't be struck")
	# The CPU dashes out of a loaded foe's line now and then.
	var dodges := 0
	for k in range(10):
		var q = LW.new(700 + k, {"name": "Kitehawk", "rating": 1655})
		past_count(q)
		q.me.p = Vector2(500, 360)
		q.cpu.p = Vector2(800, 360)
		q.cpu.cool = 2.0
		for i in range(60):
			q.step(DT, Vector2.ZERO, LW.SPEED, false)
			if q.events.has("dash_cpu"): dodges += 1
	check(dodges >= 3, "A strong CPU on a loaded pilot's line dashes out of it (%d/10)" % dodges)
	# The rival can't cross the middle either.
	d = fresh()
	past_count(d)
	d.drive(d.cpu, Vector2(-5000, 0), LW.RIGHT, 1.0)
	check(float(d.cpu.p.x) >= LW.RIGHT.position.x and float(d.cpu.p.x) > LW.MID_X, "The rival keeps to its half")

func cpu() -> void:
	# Cooling, it keeps off the pilot's height (so a ready pilot has to work for the next strike).
	var d = LW.new(77)
	past_count(d)
	d.me.p = Vector2(500, 360)
	d.cpu.p = Vector2(800, 360)
	d.cpu.cool = 1.0
	run(d, 0.8)
	check(absf(float(d.cpu.p.y) - 360.0) > LW.HIT_R, "While its laser cools, the CPU keeps off the pilot's line (%d px away)" % int(absf(float(d.cpu.p.y) - 360.0)))
	# It takes its reaction time to fire once lined up: a quick pilot strikes first.
	var first := 0
	for k in range(10):
		var q = LW.new(300 + k)
		past_count(q)
		q.me.p = Vector2(500, 300)
		q.cpu.p = Vector2(800, 300)
		# (sf193) A rival that knows where the pilot is (a fresh mind) and isn't guessing this time.
		var steady: Dictionary = LW.CPU.duplicate()
		steady.guess = 0.0
		steady.err = 0.0
		q.ai = LW.brain(steady)
		q.step(DT, Vector2.ZERO, LW.SPEED, false)
		for i in range(6): q.step(DT, Vector2.ZERO, LW.SPEED, i == 5)
		if int(q.cpu.hits) == 1 and int(q.me.hits) == 0: first += 1
	check(first == 10, "Lined up, a pilot who fires within 0.1 s strikes before the CPU's trigger (%d/10)" % first)
	# (sf191) A greedy CPU whose laser cools goes for a power-up.
	var g = LW.new(55)
	var greedy: Dictionary = LW.cpu_params(1200)
	greedy.greed = 1.0
	g.ai = LW.brain(greedy)
	past_count(g)
	g.me.p = Vector2(150, 150)
	g.cpu.cool = 3.0
	g.power_wait = 0.0
	var took := false
	for i in range(60 * 4):
		g.step(DT, Vector2.ZERO, LW.SPEED, false)
		if g.events.has("power_cpu"): took = true
		if took: break
	check(took, "A CPU cooling down goes to the middle for a power-up")
	# It strikes a pilot that sits still.
	var d2 = LW.new(42)
	run(d2, 30.0)
	check(d2.over == "lost" and d2.rounds_cpu == LW.ROUNDS, "The CPU beats a pilot that sits still, %d rounds to 0 (in %.1f s)" % [LW.ROUNDS, d2.clock])
	# CPU against itself: every duel ends.
	var ended := 0
	var total := 0.0
	for k in range(20):
		var d3 = LW.new(500 + k)
		d3.pilot_mind = LW.brain(LW.CPU)
		run(d3, 200.0)
		if d3.over != "": ended += 1
		total += d3.clock
	check(ended == 20, "CPU against CPU: every duel ends (20/20, mean %.1f s)" % (total / 20.0))
	# (sf193) It no longer shadows a pilot weaving up and down: it sees the pilot's height late and
	# lines up slower than the pilot moves, so it spends little of its ready time on the pilot's line.
	var close := 0.0
	var ready_t := 0.0
	for k in range(6):
		var w = LW.new(640 + k, {"name": "Talon", "rating": 1200})
		past_count(w)
		var wdir := 1.0
		var flip := 0.6
		for i in range(60 * 12):
			if w.over != "" or w.count > 0.0 or w.brk > 0.0 or w.stop > 0.0 or w.slow > 0.0:
				w.step(DT, Vector2.ZERO, LW.SPEED, false)
				continue
			flip -= DT
			if flip <= 0.0:
				flip = 0.55
				wdir = -wdir
			if float(w.me.p.y) < 170.0: wdir = 1.0
			if float(w.me.p.y) > 550.0: wdir = -1.0
			w.step(DT, Vector2(clampf((500.0 - float(w.me.p.x)) / 40.0, -1.0, 1.0), wdir).limit_length(1.0), LW.SPEED * LW.TOUCH_BOOST, false)
			if float(w.cpu.cool) <= 0.25:
				ready_t += DT
				if absf(float(w.cpu.p.y) - float(w.me.p.y)) < 24.0: close += DT
	check(ready_t > 5.0 and close / ready_t < 0.3, "A weaving pilot is hard to shadow: the rival is on its line %.0f%% of its ready time" % (100.0 * close / maxf(ready_t, 0.001)))

func records() -> void:
	# (sf189) The ladder: Elo ratings, named rivals, tiers.
	var rec := LW.load_record()
	check(int(rec.rating) == LW.START_RATING and int(rec.wins) == 0 and int(rec.losses) == 0, "A new pilot starts at %d with no duels" % LW.START_RATING)
	var even := LW.record(true, {"name": "Talon", "rating": LW.START_RATING})
	check(int(even.delta) == int(LW.K / 2.0) and int(LW.load_record().rating) == LW.START_RATING + int(LW.K / 2.0), "Beating an equal rival: +%d" % int(even.delta))
	var up: int = LW.rating_change(1000, 1400, true)
	var down: int = LW.rating_change(1000, 700, true)
	check(up > 25 and down <= 5 and down >= 1, "A win over a stronger rival is worth more (+%d vs 1400) than over a weaker one (+%d vs 700)" % [up, down])
	var loss_strong: int = LW.rating_change(1000, 1400, false)
	var loss_weak: int = LW.rating_change(1000, 700, false)
	check(loss_strong < 0 and loss_strong > -6 and loss_weak < -25, "A loss to a stronger rival costs little (%d), to a weaker one a lot (%d)" % [loss_strong, loss_weak])
	var before := int(LW.load_record().rating)
	var l := LW.record(false, {"name": "Pike", "rating": 1276})
	rec = LW.load_record()
	check(int(rec.rating) == before + int(l.delta) and int(rec.wins) == 1 and int(rec.losses) == 1 and int(rec.streak) == -1, "Wins, losses and the streak are kept (1 won, 1 lost, streak -1)")
	check(LW.rank(9999) == 1 and LW.rank(0) == LW.PILOTS.size() + 1, "Your place on the ladder, out of %d" % (LW.PILOTS.size() + 1))
	var rows: Array = LW.ladder(rec)
	var sorted := true
	for i in range(rows.size() - 1): sorted = sorted and int(rows[i].rating) >= int(rows[i + 1].rating)
	var you := rows.filter(func(r): return r.you)
	check(rows.size() == LW.PILOTS.size() + 1 and sorted and you.size() == 1, "The ladder: %d made-up pilots and you, best first" % LW.PILOTS.size())
	check(LW.tier(1000)[1] == "BRONZE" and LW.tier(1100)[1] == "SILVER" and LW.tier(1300)[1] == "GOLD" and LW.tier(1450)[1] == "PLATINUM" and LW.tier(1600)[1] == "DIAMOND", "Tiers: BRONZE, SILVER, GOLD, PLATINUM, DIAMOND")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var near := true
	for i in range(30):
		var foe: Dictionary = LW.pick_rival(1000, r)
		near = near and absi(int(foe.rating) - 1000) <= 160
	check(near, "Rivals are picked near your rating (within 160 of 1000)")
	# (sf196) Rival pilots fly different hulls (never the Wayfarer).
	var hulls := {}
	for pl in LW.PILOTS: hulls[LW.hull_of(String(pl[0]))] = true
	var dv = LW.new(3, {"name": "Vexa Thorne", "rating": 1712})
	check(hulls.size() == LW.RIVAL_HULLS.size() and not hulls.has("wayfarer") and String(dv.cpu.hull) == "wyrm" and LW.hull_of("Pyx") == "raptor" and String(LW.new(3).cpu.hull) == "rocket", "Rivals fly %d different hulls (Vexa Thorne the Ember wyrm, Pyx the Raptor)" % hulls.size())
	var weak: Dictionary = LW.cpu_params(850)
	var strong: Dictionary = LW.cpu_params(1700)
	check(Vector2(strong.react).x < Vector2(weak.react).x and float(strong.lapse) < float(weak.lapse) and float(strong.speed) > float(weak.speed), "Stronger rivals fire sooner, lapse less and move faster")
	check(float(strong.lag) < float(weak.lag) and float(strong.err) < float(weak.err) and float(strong.line_speed) > float(weak.line_speed) and float(strong.line_speed) < LW.SPEED, "Stronger rivals read your height sooner and line up faster, but never as fast as you move")
	# The CPU's strength follows the rating: a strong rival beats a weak one most of the time.
	var strong_wins := 0
	for k in range(30):
		var d = LW.new(900 + k, {"name": "Weak", "rating": 850})
		d.pilot_mind = LW.brain(LW.cpu_params(1650))
		run(d, 200.0)
		if d.over == "won": strong_wins += 1
	check(strong_wins >= 22, "A 1650 rival beats an 850 one most duels (%d/30)" % strong_wins)
	# (sf190) Shards for a win: more on a streak (capped), more for a flawless duel.
	check(LW.win_shards(1, false) == LW.WIN_SHARDS and LW.win_shards(3, false) == LW.WIN_SHARDS + 2 * LW.STREAK_BONUS and LW.win_shards(20, false) == LW.WIN_SHARDS + LW.STREAK_CAP * LW.STREAK_BONUS and LW.win_shards(1, true) == LW.WIN_SHARDS + LW.FLAWLESS_BONUS, "A win pays %d shards, +%d per win in a row (up to +%d), +%d flawless" % [LW.WIN_SHARDS, LW.STREAK_BONUS, LW.STREAK_CAP * LW.STREAK_BONUS, LW.FLAWLESS_BONUS])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LW.save_path))
	LW._cache = {}
	LW.today_override = 20261015
	var w1 := LW.record(true, {"name": "Talon", "rating": 1000}, true)
	var w2 := LW.record(true, {"name": "Talon", "rating": 1000})
	check(int(w1.shards) == LW.WIN_SHARDS + LW.FLAWLESS_BONUS and bool(w1.flawless) and int(w2.shards) == LW.WIN_SHARDS + LW.STREAK_BONUS and int(w2.streak) == 2, "The record pays a flawless win %d, the next (2 in a row) %d" % [int(w1.shards), int(w2.shards)])
	var l2 := LW.record(false, {"name": "Talon", "rating": 1000})
	check(int(l2.shards) == 0 and int(LW.load_record().streak) == -1, "A loss pays nothing and ends the streak")
	# (sf190) Beam colours by tier.
	var up2 := {}
	for i in range(40):
		up2 = LW.record(true, {"name": "Vexa Thorne", "rating": 1712})
		if int(LW.load_record().rating) >= 1250: break
	var rec2 := LW.load_record()
	check(int(rec2.rating) >= 1250 and int(rec2.best_tier) >= 2, "Climbing to GOLD (rating %d)" % int(rec2.rating))
	# (sf190) Seasons: a calendar month; at its turn last season's best tier pays and the rating
	# moves halfway back to the start.
	check(LW.season_name(LW.season_of(20261015)) == "OCT 2026" and LW.days_left(20261015) == 17 and LW.days_left(20260228) == 1, "A season is a month (OCT 2026: 17 days left on the 15th)")
	var before_roll := int(rec2.rating)
	var peak_t := LW.tier_index(int(rec2.peak))
	LW.today_override = 20261103
	var rolled := LW.load_record()
	check(int(rolled.season) == 202611 and int(rolled.rating) == LW.START_RATING + (before_roll - LW.START_RATING) / 2 and int(rolled.reward_due) == int(LW.SEASON_REWARD[peak_t]), "A new season: rating %d → %d, +%d shards waiting for reaching %s" % [before_roll, int(rolled.rating), int(rolled.reward_due), String(LW.TIERS[peak_t][1])])
	check(LW.claim_reward() == int(LW.SEASON_REWARD[peak_t]) and LW.claim_reward() == 0, "The season reward is paid once")
	LW.today_override = 0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LW.save_path))
	LW._cache = {}

func game_side() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.set_world(3)
	game.profile.items.missile = 1
	var dash = game.dashboard_node
	var named := {}
	for b in dash.controls: named[String(b.get_meta("label", b.text))] = b
	named["CHALLENGES"].pressed.emit()
	for b in dash.controls: named[String(b.get_meta("label", b.text))] = b
	check(named.has("LASER WARS"), "Challenges includes Laser Wars")
	named["LASER WARS"].pressed.emit()
	check(dash.page == "laser wars", "…and opens its page")
	var fight: Button = null
	for b in dash.controls:
		if String(b.get_meta("label", b.text)) == "FIGHT": fight = b
	check(fight != null, "The page has FIGHT (and BACK)")
	fight.pressed.emit()
	check(game.state == "playing" and game.duel and game.lw != null and game.world == game.DUEL_WORLD, "FIGHT starts a duel (in the Mirror Reach's sky)")
	check(String(game.lw.foe.name) != "" and absi(int(game.lw.foe.rating) - LW.START_RATING) <= 160, "…against a named rival near your rating (%s, %d)" % [game.lw.foe.name, int(game.lw.foe.rating)])
	check(game.profile.items.missile == 1 and game.missiles == 0 and game.shields == 0 and game.bombs == 0 and game.laser == 1, "No supplies are used or carried; the laser button shows")
	check(game.can_dash(), "(sf192) The DASH button shows in a duel")
	check(game.profile.world == 3, "The pilot's world is kept")
	for i in range(int(LW.COUNT_IN * 60.0) + 5): game._physics_process(DT)
	game.activate_laser()
	game._physics_process(DT)
	check(float(game.lw.me.cool) > 0.0, "The laser button (activate_laser) fires the duel's laser")
	check(game.player == Vector2(game.lw.me.p), "The ship flies where the duel puts it")
	await process_frame
	check(not game.hud_layer.visible, "The flight HUD is off (the duel has its own top bar)")
	run_game(game, 1.3)
	game.dash()
	game._physics_process(DT)
	check(float(game.lw.me.dash_t) > 0.0 and game.dash_cooldown > 0.0, "…and DASH (button or key) dashes the duel's ship; its ring shows the recharge")
	# Flown to the end by the CPU's own mind: the end screen.
	game.lw.pilot_mind = LW.brain(LW.CPU)
	var credits0: int = game.profile.credits
	for i in range(60 * 200):
		game._physics_process(DT)
		if game.state != "playing": break
	check(game.state in ["won", "lost"] and game.again_label() == "DUEL AGAIN", "The duel ends on its end screen (%s), DUEL AGAIN" % game.state)
	var rec := LW.load_record()
	check(int(rec.wins) + int(rec.losses) == 1 and int(rec.rating) == LW.START_RATING + int(game.duel_result.delta) and int(game.duel_result.delta) != 0, "…and the rating moves (%+d)" % int(game.duel_result.get("delta", 0)))
	check((game.state == "won" and game.profile.credits == credits0 + int(game.duel_result.shards) and int(game.duel_result.shards) >= LW.WIN_SHARDS) or (game.state == "lost" and game.profile.credits == credits0), "…and a win pays its shards (%d)" % int(game.duel_result.get("shards", 0)))
	game.play_again()
	check(game.duel and game.state == "playing" and game.lw.count > 0.0, "DUEL AGAIN starts a fresh duel")
	game.lw.pilot_mind = LW.brain(LW.CPU)
	for i in range(60 * 200):
		game._physics_process(DT)
		if game.state != "playing": break
	game.go_home()
	check(game.state == "title" and not game.duel and game.world == 3 and game.profile.world == 3, "HANGAR: home, with the pilot's own world back")
	# QUIT from a paused duel: back to its page, no record.
	game.start_laser_wars()
	game.paused = true
	game.press_quit()
	game.press_quit()
	check(game.state == "title" and not game.duel and game.world == 3 and dash.page == "laser wars", "QUIT DUEL: back to the LASER WARS page, the pilot's world back")
	check(int(LW.load_record().wins) + int(LW.load_record().losses) == 2, "…and a quit duel isn't recorded")
	# Any other launch leaves duel mode.
	game.start_laser_wars()
	game.start_game(false)
	check(not game.duel and game.world == 3, "Launching a campaign run after a duel flies the pilot's world")
	game.queue_free()
	await process_frame

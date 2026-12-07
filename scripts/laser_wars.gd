extends RefCounted
## (sf188, Jim: "I want a new mode called laser wars, where a player can use laser unlimited with
## cooldown, fighting an autopilot. They will try to hit each other 3 times"; then: each ship in its
## own half, and "It is timed with a leaderboard". sf188 charged each beam for 0.35 s first.)
##
## LASER WARS: a duel. The pilot's ship holds the left half, a rival autopilot ship (the CPU) the
## right; neither can cross the middle. Each has an unlimited laser on a COOLDOWN. (sf189, Jim: "Make
## it an instant beam") A press fires at once: the beam crosses the whole screen at the ship's height
## and shines for BEAM_T (the ship held still while it does). It is a quick draw: a ship on the
## other's line when that one fires is struck, so keep off the rival's height while its laser is
## ready, and strike while it cools. A strike knocks the struck ship's laser offline (its cooldown
## starts over), and the struck ship is safe for GRACE seconds. Two shots in the same instant on one
## line clash and cancel.
##
## (sf190, Jim: "Do 3 4 6") ROUNDS: a duel is best of three; a round goes to the first to land HITS
## strikes, then both ships start again from their corners (a short ROUND_BREAK, a quick count-in).
## (sf195, Jim: "Make the hp 3. And the winner of each round does not recover hp") Each ship has HITS
## = 3 HP; the loser of a round starts the next one full, the winner keeps the damage it took.
## FEEL: every strike freezes the duel for HIT_STOP and shakes the arena; the strike that ends a round
## plays in slow motion (ROUND_SLOW), the one that ends the duel longer (MATCH_SLOW); short calls
## (FIRST STRIKE, MATCH POINT, FLAWLESS, FINAL ROUND) are the only captions; its own sounds (audio.gd
## duel_*). REWARDS: shards for a win (more on a streak and for a flawless duel), monthly SEASONS (a
## soft rating reset, with shards for the best tier reached last season). (sf191, Jim: "do only one
## mode (beam colors)": the beam colours sf190 unlocked by tier are gone; every pilot's beam is mint.)
##
## (sf189, Jim: "make it a pvp type leaderboard, not time measured. For now make some madeup names
## first") THE LADDER: each pilot has a RATING (Elo, from START_RATING). Every duel is against a
## named rival from PILOTS, picked near your rating, whose CPU skill follows its rating (cpu_params).
## A win takes rating from it, a loss gives some to it: more for beating a stronger rival, less for
## a weaker one (rating_change). Ratings fall in TIERS. Until there is online play the rivals are
## these made-up CPU pilots (their ratings fixed), and the board says so.
##
## (sf191, Jim: "at first the laser is short, then after some time some powerups will appear on the
## middle of the screen that makes the laser longer or wider, they are moving up and down so that the
## players will be force to go to the middle") POWER-UPS: a beam reaches only BEAM_LEN past the
## ship's nose at first (a ship whose centre is within SHIP_HALF beyond it is struck). POWER_FIRST
## seconds into a round, and POWER_GAP after each one is gone, a power-up appears on the middle line,
## bobbing up and down (POWER_SWING, POWER_PERIOD) for POWER_LIFE seconds. The first ship to touch it
## (within POWER_REACH of its centre: from the front edge of a half) takes it: LONG adds LONG_STEP to
## its beam (up to LONG_MAX), WIDE adds WIDE_STEP to its strike reach and widens the beam (up to
## WIDE_MAX). They last the whole duel (each round brings more). The halves reach nearer the middle
## to let the ships get there.
##
## (sf192, Jim: "And put dash") DASH: a burst of DASH_SPEED for DASH_T along the stick (straight up or
## down, away from the nearer edge, with no stick), untouchable while it lasts, then DASH_COOL to
## recharge. Not while firing. The CPU dashes out of a loaded foe's line now and then, and towards a
## far power-up.
##
## Everything here is the duel's own state and rules (testable without the game); game_sectors.gd
## starts it and moves the pilot's ship, game_draw.gd draws it with this file's draw().
const Ui = preload("res://scripts/ui_style.gd")
const Art = preload("res://scripts/ship_art.gd")
const Daily = preload("res://scripts/daily.gd")

## The halves (ship centres stay inside), the middle line, the count-in before FIGHT.
const LEFT := Rect2(72, 132, 518, 456)
const RIGHT := Rect2(690, 132, 518, 456)
const MID_X := 640.0
const COUNT_IN := 2.4
## The rules: strikes to take a round, rounds to win the duel, the pause after a round, the next
## round's count-in.
const HITS := 3
const ROUNDS := 2
const ROUND_BREAK := 1.6
const ROUND_COUNT := 1.5
const BEAM_T := 0.16
const COOLDOWN := 1.2
## A beam strikes a ship whose centre is within HIT_R of its line.
const HIT_R := 30.0
const GRACE := 1.0
## (sf191) The beam: how far it reaches past the nose at first, how much a LONG power-up adds (and
## how many), how much a WIDE one adds to the strike reach (and how many); a ship's half-length
## (a beam that reaches its centre within this strikes it).
## (sf192, Jim: "At first make it short enough that it cant reach the other player when it goes to
## the leftmost part of the screen") From the very front of its half (nose at 656) the rival's first
## beam stops at x 286: a ship anywhere in the back ~200 px of its half (x 72-255) is out of reach,
## and the same on the other side. Only LONG power-ups reach further.
const BEAM_LEN := 340.0
const LONG_STEP := 260.0
const LONG_MAX := 2
const WIDE_STEP := 16.0
const WIDE_MAX := 2
const SHIP_HALF := 30.0
## (sf191) Power-ups: when the first comes in a round, the wait after one is gone, how long one
## stays, its bob (half-height, period), how close a ship's centre must come to take it.
const POWER_FIRST := 2.0
const POWER_GAP := 3.5
const POWER_LIFE := 7.0
const POWER_SWING := 210.0
const POWER_PERIOD := 3.4
const POWER_REACH := 66.0
const POWER_COLS := {"long": Color("ffd36b"), "wide": Color("c49bff")}
## Shots this close (line to line) in the same instant clash.
const CLASH_R := 34.0
## The feel: the freeze on a strike, the slow motion of a round's and of the duel's last strike
## (real seconds) and its rate, how long a call stays up.
const HIT_STOP := 0.07
const ROUND_SLOW := 0.55
const MATCH_SLOW := 1.1
const SLOW_RATE := 0.25
const CALL_T := 1.2
## (sf192) The dash: how long, how fast, its recharge (the flight's own, so the touch button's ring
## reads the same).
const DASH_T := 0.2
const DASH_SPEED := 1300.0
const DASH_COOL := 1.4
## Ship speeds (px/s; on a touch screen the pilot's is TOUCH_BOOST faster, as in flight).
const SPEED := 360.0
const TOUCH_BOOST := 1.22
## The CPU: how soon it pulls the trigger once lined up (s, a range), the share of times it is slow
## (and how slow), how close counts as lined up (px), how far it leads a moving target (s), its speed.
const CPU := {"react": Vector2(0.24, 0.36), "lapse": 0.25, "lapse_react": Vector2(0.4, 0.6), "aim": 26.0, "lead": 0.12, "speed": 360.0, "dash": 0.5,
	"lag": 0.18, "err": 14.0, "guess": 0.35, "trap": 0.55, "line_speed": 290.0}
## The ladder: where a new pilot starts, how far one duel can move a rating (Elo K), the rivals
## (made-up names; rating, wins, losses) and the tiers (lowest rating, name, colour).
const START_RATING := 1000
const K := 32.0
const PILOTS := [
	["Vexa Thorne", 1712, 214, 61], ["Kitehawk", 1655, 188, 70], ["Nyx Harrow", 1598, 240, 101],
	["Orin Dusk", 1544, 162, 77], ["Juno Reef", 1490, 131, 70], ["Rook-3", 1452, 205, 128],
	["Mistral", 1405, 97, 61], ["Sol Taro", 1361, 144, 103], ["Ember Vale", 1318, 88, 69],
	["Pike", 1276, 120, 104], ["Azure Fen", 1233, 76, 70], ["Bramble", 1190, 133, 131],
	["Coda", 1148, 64, 66], ["Quill", 1104, 91, 99], ["Halcyon", 1062, 58, 66],
	["Talon", 1021, 47, 55], ["Drift", 978, 83, 101], ["Fable", 934, 39, 52],
	["Mako", 889, 61, 88], ["Pyx", 842, 22, 41],
]
## (sf196, Jim: "make the enemies use different hulls") Each rival pilot flies its own hull from the
## ARMORY's (never the Wayfarer), the fanciest at the top of the ladder.
const RIVAL_HULLS := ["wyrm", "reaper", "seraph", "whale", "squid", "koi", "hive", "shark", "saucer", "packrat", "ark", "rocket", "raptor"]
const TIERS := [[0, "BRONZE", Color("c8875a")], [1100, "SILVER", Color("c9d3dc")], [1250, "GOLD", Color("ffd36b")], [1400, "PLATINUM", Color("8ee6d8")], [1550, "DIAMOND", Color("a9c8ff")]]
## (sf190) Rewards: shards for a win, more for each win in a row after the first (up to
## STREAK_CAP of them), more for a flawless duel; at a season's end, shards for the best tier reached
## in it (SEASON_REWARD, by tier). A season is a calendar month; at its turn your rating moves halfway
## back to START_RATING.
const WIN_SHARDS := 20
const STREAK_BONUS := 10
const STREAK_CAP := 4
const FLAWLESS_BONUS := 15
const SEASON_REWARD := [50, 100, 200, 350, 500]
## (sf189: a new file for the ladder; sf188's best times are not carried over.)
const SAVE := "user://laser_wars_ladder.cfg"

var me := {}
var cpu := {}
## Seconds of duel (the clock); the count-in still to run; "" while it runs, then "won" / "lost".
var clock := 0.0
var count := COUNT_IN
var over := ""
var age := 0.0
## (sf190) The round (round_no, 1-3), rounds won by each side, the break left after a round, the hit-stop
## and slow motion left (s), what the slow motion ends in ("round_me" / "round_cpu" / "won" /
## "lost"), the arena's shake (0-1), the calls (each {text, col, t}), strikes the pilot took in the
## duel (a flawless win: none), and whether anyone has struck yet.
var round_no := 1
var rounds_me := 0
var rounds_cpu := 0
var brk := 0.0
var stop := 0.0
var slow := 0.0
var pending := ""
var shake := 0.0
var calls: Array = []
var taken := 0
var first_done := false
var match_point := ""
## When this round's FIGHT came (age).
var fight_at := -10.0
## (sf191) The power-up on the middle line ({} if none: {"kind", "t", "phase"}), and the wait for the
## next one.
var power := {}
var power_wait := POWER_FIRST
## Where the last one was taken (for its sparks).
var power_at_taken := Vector2.ZERO
## What happened this step: "tick" (the count-in), "fight", "beam_me", "beam_cpu", "hit_me" (the
## pilot struck), "hit_cpu", "clash", "round_me" / "round_cpu" (a round won), "match_point", "won",
## "lost", (sf191) "power" (one appears), "power_me" / "power_cpu" (one taken).
var events: Array = []
var rng := RandomNumberGenerator.new()
## The CPU's mind: when it saw the pilot's line (and how late it will react), where it is drifting.
var ai := {}
## (Tests, benchmarks and the game's autopilot) a CPU mind flying the pilot's ship instead of the stick.
var pilot_mind := {}
## The rival: {"name", "rating"} (its CPU skill follows its rating).
var foe := {"name": "Rival", "rating": START_RATING}
## The last clash: where, and how long ago (s; -1: none).
var clash_at := Vector2.ZERO
var clash_t := -1.0

func _init(seed_value: int = 0, rival: Dictionary = {}) -> void:
	rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
	me = fresh_side(Vector2(220, 360))
	cpu = fresh_side(Vector2(1060, 360))
	if not rival.is_empty(): foe = rival
	ai = brain(CPU if rival.is_empty() else cpu_params(int(rival.rating)))
	cpu.hull = hull_of(String(foe.name))

static func fresh_side(at: Vector2) -> Dictionary:
	return {"round_hits": 0, "dash_t": 0.0, "dash_cool": 0.0, "dash_dir": Vector2.UP, "long": 0, "wide": 0, "p": at, "last": at, "v": Vector2.ZERO, "cool": 0.0, "aim": at.y, "beam": -1.0, "hits": 0, "grace": 0.0, "flash": 0.0, "moving": Vector2.ZERO}

static func brain(params: Dictionary) -> Dictionary:
	return {"params": params, "seen": -1.0, "react": 0.2, "drift_y": 360.0, "drift_x": 0.0, "drift_t": 0.0, "sight": [], "lining": false}

## --- the rules ---------------------------------------------------------------------------------
## One step (real time). `move` is the pilot's stick (length <= 1), `speed` its ship's speed, `fire`
## a press of the laser, `dash` (sf192) of the dash.
func step(delta: float, move: Vector2, speed: float, fire: bool, dash_press: bool = false) -> void:
	events.clear()
	age += delta
	shake = maxf(0.0, shake - delta * 3.5)
	calls = calls.filter(func(c): return age - float(c.t) < CALL_T)
	for s in [me, cpu]:
		s.flash = maxf(0.0, float(s.flash) - delta)
	if clash_t >= 0.0:
		clash_t += delta
		if clash_t > 0.5: clash_t = -1.0
	if over != "": return
	# A strike's freeze: nothing moves.
	if stop > 0.0:
		stop -= delta
		return
	# The last strike of a round or of the duel, in slow motion (only the beams and flashes go on).
	if slow > 0.0:
		slow -= delta
		for s in [me, cpu]: tick(s, delta * SLOW_RATE)
		if slow <= 0.0: settle()
		return
	if brk > 0.0:
		brk -= delta
		if brk <= 0.0: next_round()
		return
	if count > 0.0:
		var shown := ceili(count / (COUNT_IN / 3.0))
		count -= delta
		if count <= 0.0:
			count = 0.0
			fight_at = age
			events.append("fight")
		elif ceili(count / (COUNT_IN / 3.0)) != shown:
			events.append("tick")
		return
	clock += delta
	if pilot_mind.is_empty():
		if dash_press: dash(me, move)
		drive(me, move * speed, LEFT, delta)
		if fire: shoot(me)
	else:
		think(me, cpu, LEFT, pilot_mind, delta)
	think(cpu, me, RIGHT, ai, delta)
	for s in [me, cpu]: tick(s, delta)
	update_power(delta)
	# Two shots on one line in the same instant meet (where they overlap) and cancel (a CLASH).
	if events.has("beam_me") and events.has("beam_cpu") and absf(float(me.aim) - float(cpu.aim)) < CLASH_R + 8.0 * (int(me.wide) + int(cpu.wide)) and beam_end(me) >= beam_end(cpu):
		me.beam = -1.0
		cpu.beam = -1.0
		clash_at = Vector2((maxf(nose_x(me), beam_end(cpu)) + minf(nose_x(cpu), beam_end(me))) * 0.5, (float(me.aim) + float(cpu.aim)) * 0.5)
		clash_t = 0.0
		shake = maxf(shake, 0.5)
		events.append("clash")
	# A beam strikes while it shines (the pilot's first: a strike on the same step goes the pilot's way).
	if strikes(me, cpu): hit(cpu)
	if pending == "" and strikes(cpu, me): hit(me)

## Seconds since this round's FIGHT.
func since_fight() -> float:
	return age - fight_at

## A call: big words for a moment in the middle of the arena.
func announce(text: String, col: Color) -> void:
	calls.append({"text": text, "col": col, "t": age})

## The round (or the duel) its last strike decided, once the slow motion is over.
func settle() -> void:
	var p := pending
	pending = ""
	if p == "won" or p == "lost":
		over = p
		events.append(p)
		return
	events.append(p)
	var name := "YOU" if p == "round_me" else String(foe.name).to_upper()
	announce("ROUND %d  ·  %s" % [round_no, name], ME_COL if p == "round_me" else CPU_COL)
	brk = ROUND_BREAK

## The next round: both ships back in their corners, lasers ready, a quick count-in. (sf195) The
## round's loser gets its plates back; the winner keeps the strikes it took.
func next_round() -> void:
	round_no += 1
	for s in [me, cpu]:
		if int(s.hits) >= HITS: s.hits = 0
		s.round_hits = int(s.hits)
		s.dash_t = 0.0
		s.dash_cool = 0.0
		s.cool = 0.0
		s.grace = 0.0
		s.beam = -1.0
		s.v = Vector2.ZERO
	me.p = Vector2(220, 360)
	me.last = me.p
	cpu.p = Vector2(1060, 360)
	cpu.last = cpu.p
	ai.seen = -1.0
	ai.sight = []
	if not pilot_mind.is_empty():
		pilot_mind.seen = -1.0
		pilot_mind.sight = []
	count = ROUND_COUNT
	match_point = ""
	power = {}
	power_wait = POWER_FIRST
	if rounds_me == ROUNDS - 1 and rounds_cpu == ROUNDS - 1: announce("FINAL ROUND", Color.WHITE)
	# (A winner one plate from the duel already: match point from the start, not called.)
	check_match_point(false)

## Moves a side by `velocity` (unless it is firing; while it dashes, the dash moves it), kept in its
## half.
func drive(s: Dictionary, velocity: Vector2, half: Rect2, delta: float) -> void:
	s.last = s.p
	if float(s.dash_t) > 0.0:
		s.p = (Vector2(s.p) + Vector2(s.dash_dir) * DASH_SPEED * delta).clamp(half.position, half.end)
	elif not locked(s):
		s.p = (Vector2(s.p) + velocity * delta).clamp(half.position, half.end)
	s.v = (Vector2(s.p) - Vector2(s.last)) / maxf(delta, 0.0001)

## Is the side firing (and so held still)?
static func locked(s: Dictionary) -> bool:
	return float(s.beam) >= 0.0

## (sf192) A dash along `dir` (or, with none, up or down away from the nearer edge): not while firing,
## dashing or recharging, nor outside the fight.
func dash(s: Dictionary, dir: Vector2) -> bool:
	if over != "" or pending != "" or brk > 0.0 or count > 0.0: return false
	if float(s.dash_cool) > 0.0 or float(s.dash_t) > 0.0 or locked(s): return false
	var d := dir.normalized() if dir.length() > 0.2 else (Vector2.UP if float(Vector2(s.p).y) > 360.0 else Vector2.DOWN)
	s.dash_dir = d
	s.dash_t = DASH_T
	s.dash_cool = DASH_COOL
	events.append("dash_me" if s == me else "dash_cpu")
	return true

## Ready to fire?
func ready(s: Dictionary) -> bool:
	return over == "" and pending == "" and brk <= 0.0 and count <= 0.0 and float(s.cool) <= 0.0 and not locked(s) and float(s.dash_t) <= 0.0

## A press: the beam fires at once at the ship's height (the cooldown from now).
func shoot(s: Dictionary) -> bool:
	if not ready(s): return false
	s.beam = 0.0
	s.aim = float(Vector2(s.p).y)
	s.cool = COOLDOWN
	events.append("beam_me" if s == me else "beam_cpu")
	return true

func tick(s: Dictionary, delta: float) -> void:
	s.cool = maxf(0.0, float(s.cool) - delta)
	s.dash_t = maxf(0.0, float(s.dash_t) - delta)
	s.dash_cool = maxf(0.0, float(s.dash_cool) - delta)
	s.grace = maxf(0.0, float(s.grace) - delta)
	if float(s.beam) >= 0.0:
		s.beam = float(s.beam) + delta
		if float(s.beam) > BEAM_T: s.beam = -1.0

## (sf191) A side's beam: which way it faces, where it starts, how far it reaches, where it ends,
## its strike reach either side of its line, its half-thickness.
static func facing(s: Dictionary) -> float:
	return 1.0 if float(Vector2(s.p).x) < MID_X else -1.0

static func nose_x(s: Dictionary) -> float:
	return float(Vector2(s.p).x) + 34.0 * facing(s)

static func beam_len(s: Dictionary) -> float:
	return BEAM_LEN + LONG_STEP * int(s.long)

static func beam_end(s: Dictionary) -> float:
	return nose_x(s) + beam_len(s) * facing(s)

static func hit_r(s: Dictionary) -> float:
	return HIT_R + WIDE_STEP * int(s.wide)

static func beam_half(s: Dictionary) -> float:
	return 14.0 + 8.0 * int(s.wide)

## Can `from`'s beam reach a ship at `at` (its height aside)?
static func reaches(from: Dictionary, at: Vector2) -> bool:
	return (at.x - nose_x(from)) * facing(from) <= beam_len(from) + SHIP_HALF

## Does `from`'s beam strike `target` now?
static func strikes(from: Dictionary, target: Dictionary) -> bool:
	return float(from.beam) >= 0.0 and float(target.grace) <= 0.0 and float(target.dash_t) <= 0.0 and absf(float(Vector2(target.p).y) - float(from.aim)) < hit_r(from) and reaches(from, Vector2(target.p))

## (sf191) The power-up: one appears on the middle line after a wait, bobs, and is taken by the
## first ship to touch it (or fades).
func update_power(delta: float) -> void:
	if power.is_empty():
		power_wait -= delta
		if power_wait <= 0.0:
			var kinds: Array = ["long", "wide"]
			power = {"kind": kinds[rng.randi_range(0, 1)], "t": 0.0, "phase": rng.randf() * TAU}
			events.append("power")
		return
	power.t = float(power.t) + delta
	var at := power_at()
	for s in [me, cpu]:
		if Vector2(s.p).distance_to(at) < POWER_REACH:
			take_power(s)
			return
	if float(power.t) >= POWER_LIFE:
		power = {}
		power_wait = POWER_GAP

## Where the power-up is now (it bobs up and down the middle line).
func power_at() -> Vector2:
	if power.is_empty(): return Vector2(-999, -999)
	return Vector2(MID_X, 360.0 + POWER_SWING * sin(float(power.phase) + float(power.t) * TAU / POWER_PERIOD))

func take_power(s: Dictionary) -> void:
	var kind := String(power.kind)
	var mine := s == me
	if kind == "long": s.long = mini(LONG_MAX, int(s.long) + 1)
	else: s.wide = mini(WIDE_MAX, int(s.wide) + 1)
	announce(("LONG BEAM" if kind == "long" else "WIDE BEAM"), POWER_COLS[kind])
	events.append("power_me" if mine else "power_cpu")
	power_at_taken = power_at()
	power = {}
	power_wait = POWER_GAP

func hit(s: Dictionary) -> void:
	s.hits = int(s.hits) + 1
	s.grace = GRACE
	s.flash = 0.5
	# Its laser is knocked offline: the cooldown starts over (no shooting back after a strike).
	s.cool = COOLDOWN
	var mine := s == cpu
	events.append("hit_cpu" if mine else "hit_me")
	if not mine: taken += 1
	shake = 1.0
	if not first_done:
		first_done = true
		announce("FIRST STRIKE", ME_COL if mine else CPU_COL)
	if int(s.hits) < HITS:
		stop = HIT_STOP
		check_match_point()
		return
	# The round is decided: the duel too if that was the winner's last round. (A power-up still on
	# the middle line goes.)
	power = {}
	if mine: rounds_me += 1
	else: rounds_cpu += 1
	if rounds_me >= ROUNDS or rounds_cpu >= ROUNDS:
		pending = "won" if rounds_me >= ROUNDS else "lost"
		slow = MATCH_SLOW
		if pending == "won" and taken == 0: announce("FLAWLESS", Color("ffd36b"))
	else:
		pending = "round_me" if mine else "round_cpu"
		slow = ROUND_SLOW
		# A round won without being struck in it (damage carried in from the last round aside).
		var w: Dictionary = me if mine else cpu
		if int(w.hits) == int(w.get("round_hits", 0)): announce("FLAWLESS ROUND", Color("ffd36b"))

## MATCH POINT: one strike from winning the duel (called once each time it changes hands).
func check_match_point(call_it: bool = true) -> void:
	var who := ""
	if rounds_me == ROUNDS - 1 and int(cpu.hits) == HITS - 1: who = "me"
	elif rounds_cpu == ROUNDS - 1 and int(me.hits) == HITS - 1: who = "cpu"
	if who != "" and who != match_point and call_it:
		announce("MATCH POINT", ME_COL if who == "me" else CPU_COL)
		events.append("match_point")
	match_point = who

## Strikes landed on the other ship this round.
func landed(s: Dictionary) -> int:
	return int((cpu if s == me else me).hits)

## --- the CPU -------------------------------------------------------------------------------------
## Steers side `s` (in `half`) against `foe` and fires. Ready (or nearly), it closes in until its
## beam reaches the foe, lines up on where the foe is heading and pulls the trigger after its
## reaction time once lined up (now and then it is slow); cooling, it keeps off the foe's height and
## out of its reach. (sf191) A power-up on the middle line draws it in while its laser cools (or the
## foe is out of reach), if it is greedy for this one. (sf193) It no longer shadows the foe's height:
## it sees it `lag` s late, aims `err` px off on each line, now and then (`guess`) holds a guessed
## height for a moment instead of following, and lines up no faster than `line_speed`, so a pilot who
## changes course shakes it off. (Params without these keys track exactly, as before.)
func think(s: Dictionary, foe: Dictionary, half: Rect2, mind: Dictionary, delta: float) -> void:
	var p: Dictionary = mind.params
	var at := Vector2(s.p)
	var want := at
	var dir := facing(s)
	var front := half.end.x if dir > 0.0 else half.position.x
	var fp := Vector2(foe.p)
	var seen := sight(mind, fp.y, Vector2(foe.v).y, float(p.get("lag", 0.0)))
	# The middle of the foe's weaving lately (where a guess goes).
	mind.mean_y = lerpf(float(mind.get("mean_y", fp.y)), seen.x, 1.0 - exp(-delta / 0.8))
	var vy_cap := INF
	# Drift: a new spot to idle round now and then.
	mind.drift_t = float(mind.drift_t) - delta
	if float(mind.drift_t) <= 0.0:
		mind.drift_t = rng.randf_range(0.8, 1.8)
		mind.drift_x = rng.randf_range(half.position.x + 40.0, half.end.x - 40.0)
		mind.drift_y = rng.randf_range(half.position.y + 30.0, half.end.y - 30.0)
	want.x = float(mind.drift_x)
	# A new power-up: will it go for this one?
	var pw_id := int(float(power.get("phase", -1.0)) * 1000.0) if not power.is_empty() else -1
	if pw_id != int(mind.get("pw_id", -2)):
		mind.pw_id = pw_id
		mind.greedy = rng.randf() < float(p.get("greed", 0.7))
	# Where it must stand for its beam to reach the foe (with a margin).
	var reach_x := fp.x - dir * (34.0 + beam_len(s) + SHIP_HALF - 40.0)
	var in_reach := reaches(s, fp)
	var chasing := not power.is_empty() and bool(mind.greedy) and (float(s.cool) > 0.3 or not in_reach)
	if chasing or float(s.cool) > 0.25: mind.lining = false
	if chasing:
		# To the front edge, at the height the power-up will be by the time it gets there.
		var pa := power_at()
		var lead_t := absf(front - at.x) / maxf(float(p.speed), 1.0) * 0.6
		var later := Vector2(MID_X, 360.0 + POWER_SWING * sin(float(power.phase) + (float(power.t) + lead_t) * TAU / POWER_PERIOD))
		want = Vector2(front, lerpf(pa.y, later.y, 0.6))
		mind.seen = -1.0
		# A far one: dash towards it (now and then).
		if at.distance_to(want) > 260.0 and rng.randf() < float(p.get("dash", 0.5)) * delta * 2.0: dash(s, want - at)
	elif float(s.cool) <= 0.25:
		# Closing in (to reach) and lining up on the foe (leading a moving one a little); once lined
		# up and in reach, the trigger.
		if dir > 0.0: want.x = maxf(want.x, reach_x)
		else: want.x = minf(want.x, reach_x)
		# A fresh plan for lining up now and then (an aim error, maybe a guessed height to hold).
		mind.line_t = float(mind.get("line_t", 0.0)) - delta
		if not bool(mind.lining) or float(mind.line_t) <= 0.0:
			mind.lining = true
			mind.line_t = rng.randf_range(0.8, 1.4)
			mind.err = rng.randf_range(-1.0, 1.0) * float(p.get("err", 0.0))
			mind.hold_t = 0.0
			if rng.randf() < float(p.get("guess", 0.0)):
				mind.hold_t = rng.randf_range(0.5, 1.0)
				mind.hold_y = float(mind.mean_y) + rng.randf_range(-70.0, 70.0)
				mind.trap = rng.randf() < float(p.get("trap", 0.0))
		var aim_y := seen.x + seen.y * float(p.lead) + float(mind.err)
		if float(mind.hold_t) > 0.0:
			mind.hold_t = float(mind.hold_t) - delta
			aim_y = float(mind.hold_y)
		aim_y = clampf(aim_y, half.position.y, half.end.y)
		want.y = aim_y
		vy_cap = float(p.get("line_speed", INF))
		var on_line := absf(at.y - fp.y) < minf(float(p.aim), hit_r(s) - 4.0) and in_reach
		# Holding a guessed height, it may have set a trap: the trigger the moment the foe sweeps across
		# it (one who stops on its line is met with the usual reaction time).
		if float(mind.hold_t) > 0.0 and bool(mind.get("trap", false)) and on_line and absf(Vector2(foe.v).y) > 150.0 and ready(s):
			shoot(s)
			mind.seen = -1.0
			mind.lining = false
		elif on_line and ready(s):
			if float(mind.seen) < 0.0:
				mind.seen = 0.0
				var r: Vector2 = p.lapse_react if rng.randf() < float(p.lapse) else p.react
				mind.react = rng.randf_range(r.x, r.y)
			else:
				mind.seen = float(mind.seen) + delta
			if float(mind.seen) >= float(mind.react):
				shoot(s)
				mind.seen = -1.0
				mind.lining = false
		else:
			mind.seen = -1.0
	else:
		# Cooling: off the foe's height and back out of its reach, weaving round its drift spot.
		mind.seen = -1.0
		var fy := fp.y
		# On a loaded foe's line and in its reach: dash out of it (once it notices, now and then).
		if float(foe.cool) <= 0.0 and not locked(foe) and absf(at.y - fy) < hit_r(foe) + 6.0 and reaches(foe, at):
			mind.exposed = float(mind.get("exposed", 0.0)) + delta
			if float(mind.exposed) > float(p.react.x) and rng.randf() < float(p.get("dash", 0.5)) * delta * 6.0:
				dash(s, Vector2(0.0, -1.0 if at.y > fy or at.y > half.end.y - 60.0 else 1.0))
		else:
			mind.exposed = 0.0
		var gap := 110.0 + 8.0 * float(foe.wide)
		want.y = float(mind.drift_y)
		if absf(want.y - fy) < gap: want.y = fy + (gap if want.y >= fy else -gap)
		if want.y < half.position.y or want.y > half.end.y: want.y = fy + (gap if want.y < half.position.y else -gap)
		var safe_x := beam_end(foe) - dir * (SHIP_HALF + 30.0)
		if dir > 0.0: want.x = minf(want.x, safe_x)
		else: want.x = maxf(want.x, safe_x)
	want = want.clamp(half.position, half.end)
	var to := want - at
	var v := Vector2.ZERO
	if to.length() > 3.0: v = to.normalized() * float(p.speed) * clampf(to.length() / 40.0, 0.3, 1.0)
	v.y = clampf(v.y, -vy_cap, vy_cap)
	drive(s, v, half, delta)

## (sf193) The foe's height and climb as a mind sees them: as they were `lag` s ago.
func sight(mind: Dictionary, y: float, vy: float, lag: float) -> Vector2:
	if lag <= 0.0: return Vector2(y, vy)
	var h: Array = mind.sight
	h.append(Vector3(clock, y, vy))
	while h.size() > 1 and float(h[1].x) <= clock - lag: h.pop_front()
	return Vector2(h[0].y, h[0].z)

## --- the ladder ------------------------------------------------------------------------------------
static var save_path := SAVE

## (Read once, then kept: the dashboard asks every frame.)
static var _cache := {}
static var _cache_path := ""

## Your ladder record: rating, wins, losses, the current streak (+ wins / - losses in a row), the
## season (YYYYMM) and the best rating in it, the best tier ever reached (its beams stay), the beam
## picked, and a season reward not yet paid (with the tier that earned it).
const RECORD_KEYS := ["rating", "wins", "losses", "streak", "season", "peak", "best_tier", "beam", "reward_due", "reward_tier"]
## (Tests) another day than today (YYYYMMDD).
static var today_override := 0

static func today() -> int:
	return today_override if today_override > 0 else Daily.today()

static func season_of(day: int) -> int:
	return day / 100

## "OCT 2026".
static func season_name(season: int) -> String:
	var months := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
	return "%s %d" % [months[clampi(season % 100, 1, 12) - 1], season / 100]

## Days left in the season of `day` (today counted).
static func days_left(day: int) -> int:
	var y := day / 10000
	var m := (day / 100) % 100
	var dim := [31, 29 if (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)) else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return int(dim[clampi(m, 1, 12) - 1]) - day % 100 + 1

static func tier_index(rating: int) -> int:
	var i := 0
	for k in range(TIERS.size()):
		if rating >= int(TIERS[k][0]): i = k
	return i

static func load_record() -> Dictionary:
	var season := season_of(today())
	if not _cache.is_empty() and _cache_path == save_path and int(_cache.season) == season: return _cache.duplicate()
	var rec := {"rating": START_RATING, "wins": 0, "losses": 0, "streak": 0, "season": season, "peak": START_RATING, "best_tier": 0, "beam": 0, "reward_due": 0, "reward_tier": 0}
	var cfg := ConfigFile.new()
	var found := cfg.load(save_path) == Error.OK
	if found:
		for key in RECORD_KEYS: rec[key] = int(cfg.get_value("ladder", key, rec[key]))
	if int(rec.season) != season:
		# A new season: last season's best tier pays, and the rating moves halfway back to the start.
		var t := tier_index(int(rec.peak))
		rec.reward_due = int(rec.reward_due) + int(SEASON_REWARD[t])
		rec.reward_tier = t
		rec.rating = START_RATING + (int(rec.rating) - START_RATING) / 2
		rec.peak = int(rec.rating)
		rec.streak = 0
		rec.season = season
		if found: save_record(rec)
	_cache = rec.duplicate()
	_cache_path = save_path
	return rec

static func save_record(rec: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in RECORD_KEYS: cfg.set_value("ladder", key, int(rec[key]))
	cfg.save(save_path)
	_cache = rec.duplicate()
	_cache_path = save_path

## Takes the season reward waiting (shards; 0 if none): the caller pays it.
static func claim_reward() -> int:
	var rec := load_record()
	var due := int(rec.reward_due)
	if due > 0:
		rec.reward_due = 0
		save_record(rec)
	return due

## The shards a win pays: WIN_SHARDS, + STREAK_BONUS for each win in a row after the first (up to
## STREAK_CAP), + FLAWLESS_BONUS for a duel without being struck.
static func win_shards(streak: int, flawless: bool) -> int:
	return WIN_SHARDS + STREAK_BONUS * clampi(streak - 1, 0, STREAK_CAP) + (FLAWLESS_BONUS if flawless else 0)

## The chance `a` beats `b` (Elo).
static func expected(a: int, b: int) -> float:
	return 1.0 / (1.0 + pow(10.0, float(b - a) / 400.0))

## What a duel moves your rating (never less than 1 either way).
static func rating_change(mine: int, theirs: int, won: bool) -> int:
	var d := int(round(K * ((1.0 if won else 0.0) - expected(mine, theirs))))
	if won: return maxi(1, d)
	return mini(-1, d)

## Records a finished duel against `rival`; returns {"old", "new", "delta", "rank", "old_rank",
## "shards" (the win's; the caller pays them), "streak", "flawless", "promoted" (a tier name, or "")}.
static func record(won: bool, rival: Dictionary, flawless: bool = false) -> Dictionary:
	var rec := load_record()
	var old := int(rec.rating)
	var delta := rating_change(old, int(rival.rating), won)
	rec.rating = maxi(0, old + delta)
	rec.peak = maxi(int(rec.peak), int(rec.rating))
	if won:
		rec.wins = int(rec.wins) + 1
		rec.streak = maxi(0, int(rec.streak)) + 1
	else:
		rec.losses = int(rec.losses) + 1
		rec.streak = mini(0, int(rec.streak)) - 1
	var promoted := ""
	var t := tier_index(int(rec.rating))
	if t > tier_index(old): promoted = String(TIERS[t][1])
	rec.best_tier = maxi(int(rec.best_tier), t)
	save_record(rec)
	return {"old": old, "new": int(rec.rating), "delta": delta, "rank": rank(int(rec.rating)), "old_rank": rank(old),
		"shards": win_shards(int(rec.streak), flawless) if won else 0, "streak": int(rec.streak), "flawless": won and flawless,
		"promoted": promoted}

## Your place among the pilots (1 = top), out of PILOTS.size() + 1.
static func rank(rating: int) -> int:
	var n := 1
	for p in PILOTS:
		if int(p[1]) > rating: n += 1
	return n

## The ladder's rows, best first: {name, rating, wins, losses, you}.
static func ladder(rec: Dictionary) -> Array:
	var rows: Array = []
	for p in PILOTS: rows.append({"name": p[0], "rating": int(p[1]), "wins": int(p[2]), "losses": int(p[3]), "you": false})
	rows.append({"name": "YOU", "rating": int(rec.rating), "wins": int(rec.wins), "losses": int(rec.losses), "you": true})
	rows.sort_custom(func(a, b): return a.rating > b.rating or (a.rating == b.rating and a.you))
	return rows

## A rating's tier: [lowest rating, name, colour].
static func tier(rating: int) -> Array:
	var t: Array = TIERS[0]
	for row in TIERS:
		if rating >= int(row[0]): t = row
	return t

## The next rival: one of the few pilots nearest your rating (at random among them).
static func pick_rival(rating: int, r: RandomNumberGenerator) -> Dictionary:
	var byd: Array = PILOTS.duplicate()
	byd.sort_custom(func(a, b): return absi(int(a[1]) - rating) < absi(int(b[1]) - rating))
	var p: Array = byd[r.randi_range(0, mini(3, byd.size() - 1))]
	return {"name": p[0], "rating": int(p[1])}

## A rival's CPU skill from its rating: quicker on the trigger, lapsing less and moving faster the
## higher it is (CPU, the default, is a rival of about START_RATING).
static func cpu_params(rating: int) -> Dictionary:
	var u := clampf(float(rating - 840) / 880.0, 0.0, 1.0)
	return {"react": Vector2(lerpf(0.34, 0.15, u), lerpf(0.46, 0.24, u)), "lapse": lerpf(0.35, 0.1, u),
		"lapse_react": Vector2(lerpf(0.5, 0.3, u), lerpf(0.7, 0.45, u)), "aim": lerpf(30.0, 22.0, u),
		"lead": lerpf(0.05, 0.2, u), "speed": lerpf(330.0, 400.0, u), "greed": lerpf(0.5, 0.85, u), "dash": lerpf(0.3, 0.9, u),
		"lag": lerpf(0.24, 0.1, u), "err": lerpf(20.0, 6.0, u), "guess": 0.35, "trap": lerpf(0.35, 0.8, u),
		"line_speed": lerpf(260.0, 340.0, u)}

## --- drawing ---------------------------------------------------------------------------------------
const ME_COL := Color("8ee6d8")
const CPU_COL := Color("ff6b5e")
## The rival's hull: the red-and-white retro rocket unless (sf196) its pilot has one of its own.
const CPU_GEAR := {"hull": "rocket", "utility": "salvage"}

## (sf196) A rival pilot's hull: by its place on the ladder (an unknown pilot flies the rocket).
static func hull_of(pilot: String) -> String:
	for i in range(PILOTS.size()):
		if String(PILOTS[i][0]) == pilot: return String(RIVAL_HULLS[i * RIVAL_HULLS.size() / PILOTS.size()])
	return String(CPU_GEAR.hull)

## The duel on the playfield: the middle line, both ships with their cooldown rings, and the beams
## (shaken a little after a strike). `profile` gives the pilot's ship.
static func draw(n: CanvasItem, d: RefCounted, profile) -> void:
	var t: float = d.age
	var k: float = d.shake
	var o := Vector2(sin(t * 61.0), cos(t * 53.0)) * 9.0 * k * k
	var mine: Color = ME_COL
	# The middle: a faint dashed line that shimmers.
	var y := 96.0
	while y < 650.0:
		var a := 0.16 + 0.08 * sin(t * 3.0 + y * 0.05)
		n.draw_line(Vector2(MID_X, y) + o, Vector2(MID_X, y + 14.0) + o, Color(0.75, 0.85, 1.0, a), 2.0)
		y += 26.0
	draw_power(n, d, t, o)
	draw_ship(n, d.me, true, t, profile, mine, o)
	draw_ship(n, d.cpu, false, t, profile, CPU_COL, o)
	draw_beam(n, d.me, true, mine, o)
	draw_beam(n, d.cpu, false, CPU_COL, o)
	if float(d.clash_t) >= 0.0:
		var u := 1.0 - float(d.clash_t) / 0.5
		var c: Vector2 = d.clash_at + o
		n.draw_circle(c, 14.0 + 40.0 * (1.0 - u), Color(1, 1, 1, 0.25 * u))
		for i in range(10):
			var a := TAU * i / 10.0 + float(d.clash_t) * 2.0
			n.draw_line(c + Vector2.RIGHT.rotated(a) * 10.0, c + Vector2.RIGHT.rotated(a) * (20.0 + 70.0 * (1.0 - u)), Color(mine if i % 2 == 0 else CPU_COL, u), 3.0)

## (sf191) The beam: only as long as the ship's reach, as thick as its WIDE power-ups, a hot tip at
## its end.
static func draw_beam(n: CanvasItem, s: Dictionary, mine: bool, col: Color, o: Vector2) -> void:
	if float(s.beam) < 0.0: return
	var u := 1.0 - clampf(float(s.beam) / BEAM_T, 0.0, 1.0)
	var x0 := nose_x(s) + o.x
	var x1 := clampf(beam_end(s) + o.x, 0.0, 1280.0)
	var y := float(s.aim) + o.y
	var h := beam_half(s)
	var r := Rect2(minf(x0, x1), y - h, absf(x1 - x0), h * 2.0)
	n.draw_rect(r.grow_individual(0, 10, 0, 10), Color(col, 0.18 * u))
	n.draw_rect(r, Color(col, 0.55 * u))
	n.draw_rect(r.grow_individual(0, -h * 0.64, 0, -h * 0.64), Color(1, 1, 1, 0.95 * u))
	n.draw_circle(Vector2(x0, y), 18.0 * u + 6.0, Color(col, 0.5 * u))
	n.draw_circle(Vector2(x1, y), h * (0.9 + 0.6 * u), Color(col, 0.45 * u))
	n.draw_circle(Vector2(x1, y), h * 0.5, Color(1, 1, 1, 0.8 * u))

## (sf191) The power-up bobbing on the middle line: a glowing orb with its sign (LONG: an arrow both
## ways; WIDE: three bars), fading in, and blinking in its last second.
static func draw_power(n: CanvasItem, d: RefCounted, t: float, o: Vector2) -> void:
	if d.power.is_empty(): return
	var at: Vector2 = d.power_at() + o
	var col: Color = POWER_COLS[String(d.power.kind)]
	var age := float(d.power.t)
	var a := clampf(age / 0.3, 0.0, 1.0)
	if POWER_LIFE - age < 1.2 and fmod(age, 0.2) < 0.1: a *= 0.35
	var r := 22.0 + 2.0 * sin(t * 6.0)
	n.draw_circle(at, r + 14.0, Color(col, 0.16 * a))
	n.draw_circle(at, r, Color(0.04, 0.06, 0.1, 0.85 * a))
	n.draw_arc(at, r, 0.0, TAU, 32, Color(col, a), 3.0)
	if String(d.power.kind) == "long":
		n.draw_line(at + Vector2(-12, 0), at + Vector2(12, 0), Color(col, a), 3.0)
		for sgn in [-1.0, 1.0]:
			n.draw_line(at + Vector2(12 * sgn, 0), at + Vector2(6 * sgn, -6), Color(col, a), 3.0)
			n.draw_line(at + Vector2(12 * sgn, 0), at + Vector2(6 * sgn, 6), Color(col, a), 3.0)
	else:
		for k in range(3):
			n.draw_line(at + Vector2(-10, -8 + k * 8), at + Vector2(10, -8 + k * 8), Color(col, a), 3.0 + k * 0.5)

static func draw_ship(n: CanvasItem, s: Dictionary, mine: bool, t: float, profile, col: Color, o: Vector2) -> void:
	var p := Vector2(s.p) + o
	# (sf192) Dashing: a streak of fading afterimages behind it.
	if float(s.dash_t) > 0.0:
		for k in range(1, 4):
			var gp := p - Vector2(s.dash_dir) * 34.0 * k
			n.draw_circle(gp, 22.0 - 4.0 * k, Color(col, 0.28 - 0.07 * k))
		n.draw_line(p - Vector2(s.dash_dir) * 120.0, p, Color(col, 0.35), 6.0)
	# Struck: it blinks while it is safe.
	var blink := float(s.grace) > 0.0 and fmod(float(s.grace), 0.16) < 0.08
	var tint := Color(1, 1, 1, 0.35 if blink else 1.0)
	if float(s.flash) > 0.0: tint = Color(1.6, 1.4, 1.4, tint.a)
	if mine:
		Art.player_ship(n, p, 26, profile.levels, tint, t, profile.ship, profile.is_ace(), profile.equipment)
	else:
		# The rival faces left: the same drawing, mirrored.
		n.draw_set_transform(p, 0.0, Vector2(-1, 1))
		Art.player_ship(n, Vector2.ZERO, 26, {}, tint, t, "kestrel", false, {"hull": String(s.get("hull", CPU_GEAR.hull)), "utility": "salvage"})
		n.draw_set_transform(Vector2.ZERO)
	# The laser's cooldown: a ring that fills round the ship; full and bright when ready.
	var cool := float(s.cool)
	if cool > 0.0:
		var u := 1.0 - cool / COOLDOWN
		n.draw_arc(p, 40.0, -PI / 2.0, -PI / 2.0 + TAU * u, 40, Color(col, 0.55), 2.5)
	elif not locked(s):
		# Loaded: the ring pulses. (sf194) No sight line: Jim asked for the laser's guide line to go.
		n.draw_arc(p, 40.0, 0.0, TAU, 40, Color(col, 0.3 + 0.2 * sin(t * 6.0)), 2.5)

## The top bar: each ship's plates (HP: one goes per strike) with the pilot's name and
## rating under them; between them the round and each side's rounds won; the count-in and the calls.
## (`right_gap`: room kept at the right end, for the touch pause button.)
static func draw_hud(n: CanvasItem, d: RefCounted, rating: int, ins: Vector4, right_gap: float = 0.0) -> void:
	var top := 18.0 + ins.y
	Ui.panel(n, Rect2(32 + ins.x, top, 300, 58), Color(0.03, 0.07, 0.1, 0.85), Color(ME_COL, 0.5), 10)
	Ui.text(n, Vector2(52 + ins.x, top + 37), "YOU", 20, ME_COL, true)
	plates(n, Vector2(126 + ins.x, top + 18), HITS - int(d.me.hits), ME_COL)
	Ui.text(n, Vector2(40 + ins.x, top + 82), "%d  ·  %s" % [rating, tier(rating)[1]], 15, Color(tier(rating)[2], 0.9), true)
	stacks(n, Vector2(40 + ins.x, top + 106), d.me, false)
	var rx := 1248.0 - ins.z - right_gap
	Ui.panel(n, Rect2(rx - 300, top, 300, 58), Color(0.03, 0.07, 0.1, 0.85), Color(CPU_COL, 0.5), 10)
	Ui.right(n, rx - 20, top + 37, "RIVAL", 20, CPU_COL, true)
	plates(n, Vector2(rx - 282, top + 18), HITS - int(d.cpu.hits), CPU_COL)
	var fr := int(d.foe.rating)
	Ui.right(n, rx - 8, top + 82, "%s  ·  %d  ·  %s" % [String(d.foe.name), fr, tier(fr)[1]], 15, Color(CPU_COL, 0.95), true)
	stacks(n, Vector2(rx - 8, top + 106), d.cpu, true)
	# The round, and a pip per round won on each side (best of three).
	Ui.panel(n, Rect2(520, top, 240, 58), Color(0.03, 0.07, 0.1, 0.85), Ui.LINE, 10)
	Ui.centered(n, 640, top + 37, "ROUND %d" % int(d.round_no), 20, Ui.TEXT, true)
	for i in range(ROUNDS):
		var lc := Vector2(540 + i * 18, top + 29)
		var rc := Vector2(740 - i * 18, top + 29)
		n.draw_circle(lc, 6.0, ME_COL if i < int(d.rounds_me) else Color(0.25, 0.3, 0.36))
		n.draw_circle(rc, 6.0, CPU_COL if i < int(d.rounds_cpu) else Color(0.25, 0.3, 0.36))
	# The count-in: 3, 2, 1, then FIGHT (the first round names the rival; later ones the round).
	if float(d.count) > 0.0 and float(d.brk) <= 0.0:
		var span := COUNT_IN if int(d.round_no) == 1 else ROUND_COUNT
		var c := ceili(float(d.count) / (span / 3.0))
		var frac := fmod(float(d.count), span / 3.0) / (span / 3.0)
		var head := "VS  " + String(d.foe.name).to_upper() if int(d.round_no) == 1 else "ROUND %d" % int(d.round_no)
		Ui.centered(n, 640, 360, head, 22, Color(CPU_COL, 0.9) if int(d.round_no) == 1 else Color(1, 1, 1, 0.85), true)
		Ui.centered(n, 640, 440, str(c), int(70 + 30 * frac), Color(1, 1, 1, 0.5 + 0.5 * frac), true)
	elif float(d.count) <= 0.0 and float(d.brk) <= 0.0 and d.pending == "" and d.over == "" and float(d.since_fight()) < 0.7 and (d.calls.is_empty() or float(d.calls[-1].t) < float(d.fight_at)):
		Ui.centered(n, 640, 420, "FIGHT", 64, Color(ME_COL, 1.0 - float(d.since_fight()) / 0.7), true)
	# The calls: the newest, popping in and fading.
	if not d.calls.is_empty():
		var cl: Dictionary = d.calls[-1]
		var u := (float(d.age) - float(cl.t)) / CALL_T
		var size := int(lerpf(62.0, 48.0, clampf(u * 4.0, 0.0, 1.0)))
		var a := clampf((1.0 - u) * 3.0, 0.0, 1.0)
		Ui.centered(n, 640, 260, String(cl.text), size, Color(Color(cl.col), a), true)

## (sf191) A side's power-ups this round: "LONG 2" and "WIDE 1" in their colours (`right`: aligned
## to the right of `at`).
static func stacks(n: CanvasItem, at: Vector2, s: Dictionary, right: bool) -> void:
	var parts: Array = []
	if int(s.long) > 0: parts.append(["LONG %d" % int(s.long), POWER_COLS.long])
	if int(s.wide) > 0: parts.append(["WIDE %d" % int(s.wide), POWER_COLS.wide])
	var x := at.x
	if right: parts.reverse()
	for part in parts:
		if right:
			Ui.right(n, x, at.y, String(part[0]), 14, part[1], true)
			x -= Ui.width(String(part[0]), 14, true) + 14.0
		else:
			Ui.text(n, Vector2(x, at.y), String(part[0]), 14, part[1], true)
			x += Ui.width(String(part[0]), 14, true) + 14.0

static func plates(n: CanvasItem, at: Vector2, left: int, col: Color) -> void:
	for i in range(HITS):
		var r := Rect2(at + Vector2(i * 50.0, 0), Vector2(44, 22))
		n.draw_rect(r, Color(col, 0.85) if i < left else Color(0.2, 0.25, 0.3, 0.6))
		n.draw_rect(r, Color(0, 0, 0, 0.5), false, 2.0)

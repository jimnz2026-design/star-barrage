extends RefCounted
## BOSS RUSH (sf116, Jim: "Boss rush first, where the system chooses a boss weekly and rank the
## players by how fast they kill it"). His choices: a local board now (online later), shared skill
## picks, the boss's final form.
##   - Each week (Monday to Sunday, the device's date) one boss, chosen by the week: every boss
##     once in each block of WORLDS weeks, in a shuffled order, never the same boss two weeks
##     running. It comes in its final (sector-5) form, as the campaign's final sector: no waves,
##     straight to its entrance.
##   - Before it comes in, three skill picks: the same three offers of three for every pilot that
##     week (from the week's seed, worked out on an empty build so a pick never changes the next
##     offer). No ARMORY supplies are packed, so every run starts the same.
##   - The time is the boss fight only: from when the boss has made its entrance (it can be hurt)
##     to the killing shot, paused time not counted. The best time of the week is kept.
##   - The first kill each week pays REWARD shards. Fly it as often as you like.
##   - THE BOARD: until there is an online board, your time is ranked among RIVALS practice times,
##     made from the week's seed round the boss's PAR (an autopilot benchmark, see PAR), and shown
##     as a practice board.
const Daily = preload("res://scripts/daily.gd")
const Skills = preload("res://scripts/skills.gd")
const Evolution = preload("res://scripts/evolution.gd")

const STAGE := 5
const PICKS := 3
const REWARD := 120
const WORLDS := 18
const RIVALS := 24
## A practice time for each boss (seconds, world 1..15): the autopilot's final-form kill time with
## the week's three picks (scratchpad rush/_par.gd: three weeks each, the median; the autopilot
## takes 1-19 hits a fight, so a sharp pilot beats these).
const PAR := [99.5, 115.3, 152.1, 105.5, 84.3, 104.2, 129.8, 96.3, 165.0, 90.5, 103.6, 115.2, 106.0, 109.1, 104.4, 114.2, 135.6, 79.6]
## The practice board's call signs (made up; shuffled by the week).
const CALLSIGNS := ["Kitehawk", "Nova-7", "Bramble", "Vexa", "Orin Dusk", "Cinder", "Mako", "Lumen",
	"Halcyon", "Tarn", "Juno Reef", "Sable", "Quill", "Rook-3", "Ember Vale", "Pike", "Wren Ash",
	"Sol Taro", "Mistral", "Kestrel-9", "Ivo Marsh", "Talon", "Pyx", "Azure Fen", "Coda", "Brisk",
	"Nyx Harrow", "Fable", "Drift", "Ondine"]

## The week of a date (e.g. 20261005): weeks run Monday to Sunday, week 0 being the week of
## Daily.EPOCH (1 January 2026, a Thursday).
static func week(day: int) -> int:
	return (Daily.index(day) + 3) / 7

static func this_week() -> int:
	return week(Daily.today())

## Whole days left in the week of `day`, counting that day (1 on a Sunday).
static func days_left(day: int) -> int:
	return 7 - (Daily.index(day) + 3) % 7

static func seed_of(w: int) -> int:
	return w * 104729 + 31

## The week's boss (its world, 1..WORLDS).
static func world(w: int) -> int:
	var block := w / WORLDS
	var order := shuffled(block)
	# Never the same boss two weeks running across a block's edge.
	if block > 0 and order[0] == shuffled(block - 1)[WORLDS - 1]:
		order.push_back(order.pop_front())
	return int(order[w % WORLDS])

static func shuffled(block: int) -> Array:
	var order: Array = []
	for i in range(1, WORLDS + 1): order.append(i)
	var r := RandomNumberGenerator.new()
	r.seed = 7331 + block
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	return order

## The final form's name.
static func boss_name(w: int) -> String:
	var wd := world(w)
	return "VEILWING" if wd == 5 else String(Evolution.FINAL_NAMES[wd - 1])

## The week's three offers (three different skills each, nine in all), the same for everyone.
static func offers(w: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(w) + 5
	var probe = Skills.new()
	var out: Array = []
	var unavailable := []
	for i in range(PICKS):
		var o: Array = probe.offer(r, 3, {"unavailable": unavailable})
		out.append(o)
		unavailable.append_array(o)
	return out

## The week's practice board: RIVALS times round the boss's PAR, fastest first.
static func rivals(w: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(w) + 11
	var names: Array = CALLSIGNS.duplicate()
	for i in range(names.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = names[i]
		names[i] = names[j]
		names[j] = t
	var par: float = PAR[world(w) - 1]
	var out: Array = []
	for i in range(RIVALS):
		# Most near par, a quick few well under it, a long tail of slower runs.
		var f := 0.62 + 0.9 * pow(r.randf(), 1.6)
		out.append({"name": names[i], "time": snappedf(par * f, 0.1)})
	out.sort_custom(func(a, b): return a.time < b.time)
	return out

## Where `time` (seconds) ranks on the week's board (1 = fastest), out of RIVALS + 1.
static func rank(w: int, time: float) -> int:
	var n := 1
	for row in rivals(w):
		if float(row.time) < time: n += 1
	return n

## A time as m:ss.s (e.g. 1:23.4).
static func clock(t: float) -> String:
	var tenths := int(floor(maxf(t, 0.0) * 10.0))
	return "%d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]

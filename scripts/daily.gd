extends RefCounted
## DAILY RUN (sf98): one short run a day, the same for every pilot. Jim wants a game you can play
## for a couple of minutes a day and still want to come back to, without it feeling like a job.
##   - Today's run is one boss sector (sector STAGE) of today's world, flown with two starting
##     skills, both chosen by the date. Its waves, its skill offers and its drops come from the
##     date's seed, so everyone flies the same run that day.
##   - Clearing it pays REWARD shards the first time each day, plus STREAK_BONUS for every day of
##     the streak (up to STREAK_CAP). Missing a day starts the streak again; that is all it costs.
##   - It can be flown again as often as you like: the best score of the day is kept.
## The world rotates through all twelve, each once every twelve days, in a shuffled order.

const STAGE := 3
const REWARD := 60
const STREAK_BONUS := 10
const STREAK_CAP := 7
const WORLDS := 18
## Day 0 of the rotation.
const EPOCH := {"year": 2026, "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0}
## The starting skills: one of these pairs a day (a FUSION pair every third day).
const PAIRS := [
	["rapid", "crit"], ["spread", "chain"], ["multishot", "twin"], ["orbiters", "wingman"],
	["burn", "pierce"], ["seekers", "rockets"], ["ricochet", "freeze"], ["spread", "rapid"],
	["chain", "crit"], ["wingman", "multishot"],
]
const FUSION_PAIRS := [["orbiters", "chain"], ["burn", "ricochet"], ["deflector", "turret"], ["thrusters", "afterburner"]]

## Today's date as a number, e.g. 20261003 (the device's local date).
static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)

static func to_dict(day: int) -> Dictionary:
	return {"year": day / 10000, "month": (day / 100) % 100, "day": day % 100, "hour": 12, "minute": 0, "second": 0}

## Whole days from `a` to `b` (both dates as numbers).
static func days_between(a: int, b: int) -> int:
	if a <= 0 or b <= 0: return 9999
	var ua := Time.get_unix_time_from_datetime_dict(to_dict(a))
	var ub := Time.get_unix_time_from_datetime_dict(to_dict(b))
	return int(round((ub - ua) / 86400.0))

## Days since EPOCH.
static func index(day: int) -> int:
	return maxi(0, days_between(EPOCH.year * 10000 + EPOCH.month * 100 + EPOCH.day, day))

## The day's seed (waves, skill offers and drops).
static func seed_of(day: int) -> int:
	return day * 7919 + 17

## Today's world: every world once in each block of twelve days, in a shuffled order.
static func world(day: int) -> int:
	var n := index(day)
	var order: Array = []
	for w in range(1, WORLDS + 1): order.append(w)
	var r := RandomNumberGenerator.new()
	r.seed = 4242 + n / WORLDS
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	return int(order[n % WORLDS])

## Today's two starting skills.
static func starter(day: int) -> Array:
	var n := index(day)
	if n % 3 == 2: return FUSION_PAIRS[(n / 3) % FUSION_PAIRS.size()].duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = seed_of(day) + 3
	return PAIRS[r.randi_range(0, PAIRS.size() - 1)].duplicate()

## Shards for a clear on a streak of `streak` days.
static func reward(streak: int) -> int:
	return REWARD + STREAK_BONUS * (clampi(streak, 1, STREAK_CAP) - 1)

## The streak after clearing on `day`, given the last day cleared and the streak then.
static func next_streak(last: int, streak: int, day: int) -> int:
	if last == day: return streak
	return streak + 1 if days_between(last, day) == 1 else 1

## The streak as it stands on `day` (0 once a day has been missed).
static func live_streak(last: int, streak: int, day: int) -> int:
	return streak if days_between(last, day) <= 1 else 0

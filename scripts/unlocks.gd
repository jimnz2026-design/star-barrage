extends RefCounted
## (sf131, Jim: "Make the loadout items achievement prices, or it can be purchased using real money/
## donation") Hulls and companions are no longer bought with shards: each is earned by a goal (below),
## or all of them at once by supporting the game (store.gd's supporter pack). Shards buy only the
## ARMORY. Looks already bought stay owned. A look with no goal here (one added later, or Astra's
## own) keeps its shard price.
##
## Goals read what the pilot's save already keeps: worlds cleared, planets with every world cleared,
## worlds cleared on VETERAN or ELITE (sf128 levels), the best Boss Tower floor, the daily streak, a
## weekly Boss Rush beaten. Once met, a look is granted for good (grant(), run after anything that
## can meet a goal), so a streak that later lapses takes nothing away.
const StarMapData = preload("res://scripts/star_map_data.gd")
const Store = preload("res://scripts/store.gd")

## kind: "worlds" (worlds cleared; 0: every world), "world" (that world cleared), "planets" (planets with every
## charted world cleared), "veteran" / "elite" (worlds cleared on that level or higher), "tower"
## (best floor), "daily" (days in a row), "rush" (weekly rushes beaten). Hulls first, in price order.
const GOALS := {
	"raptor": {"kind": "worlds", "n": 1},
	"rocket": {"kind": "worlds", "n": 2},
	"ark": {"kind": "worlds", "n": 3},
	"packrat": {"kind": "worlds", "n": 4},
	"saucer": {"kind": "planets", "n": 1},
	"shark": {"kind": "tower", "n": 5},
	"hive": {"kind": "worlds", "n": 6},
	"koi": {"kind": "veteran", "n": 1},
	"squid": {"kind": "worlds", "n": 9},
	"whale": {"kind": "planets", "n": 3},
	"seraph": {"kind": "elite", "n": 1},
	"reaper": {"kind": "tower", "n": 12},
	"wyrm": {"kind": "worlds", "n": 0},
	"manta": {"kind": "world", "n": 3},
	"puffling": {"kind": "daily", "n": 1},
	"bunbot": {"kind": "worlds", "n": 5},
	"twinkle": {"kind": "daily", "n": 3},
	"jellybell": {"kind": "tower", "n": 3},
	"mooncat": {"kind": "planets", "n": 2},
	"watcher": {"kind": "veteran", "n": 3},
	"maw": {"kind": "rush", "n": 1},
	"skullwisp": {"kind": "worlds", "n": 12},
	"widow": {"kind": "tower", "n": 8},
	"lantern": {"kind": "elite", "n": 3},
}

## Is `id` earned (by a goal or the supporter pack) rather than bought with shards?
static func earned(id: String) -> bool:
	return GOALS.has(id)

## How far the pilot is toward `id`'s goal: [have, need].
static func progress(p, id: String) -> Array:
	if not GOALS.has(id): return [0, 0]
	var g: Dictionary = GOALS[id]
	var n: int = g.n
	match String(g.kind):
		"worlds": return [p.cleared.size(), n if n > 0 else int(p.WORLD_COUNT)]
		"world": return [1 if p.cleared.has(n) else 0, 1]
		"planets": return [planets_cleared(p), n]
		"veteran": return [worlds_at_level(p, 2), n]
		"elite": return [worlds_at_level(p, 3), n]
		"tower": return [int(p.tower_best), n]
		"daily": return [int(p.daily_streak), n]
		"rush": return [1 if int(p.rush_paid) > 0 else 0, n]
	return [0, n]

static func met(p, id: String) -> bool:
	var pr := progress(p, id)
	return int(pr[0]) >= int(pr[1])

## The goal in words ("Clear 4 worlds"), and with its progress ("Clear 4 worlds  ·  2/4").
static func text(id: String) -> String:
	if not GOALS.has(id): return ""
	var g: Dictionary = GOALS[id]
	var n: int = g.n
	match String(g.kind):
		"worlds": return "Clear a world" if n == 1 else ("Clear every world" if n <= 0 else "Clear %d worlds" % n)
		"world": return "Clear World %d" % n
		"planets": return "Clear every world on a planet" if n == 1 else "Clear every world on %d planets" % n
		"veteran": return "Clear a world on VETERAN" if n == 1 else "Clear %d worlds on VETERAN" % n
		"elite": return "Clear a world on ELITE" if n == 1 else "Clear %d worlds on ELITE" % n
		"tower": return "Reach Boss Tower floor %d" % n
		"daily": return "Clear a daily run" if n == 1 else "Clear daily runs %d days in a row" % n
		"rush": return "Beat a weekly Boss Rush"
	return ""

static func text_with_progress(p, id: String) -> String:
	var pr := progress(p, id)
	if int(pr[1]) <= 1: return text(id)
	return "%s  ·  %d/%d" % [text(id), mini(int(pr[0]), int(pr[1])), int(pr[1])]

## A short tag for a tile ("4 WORLDS", "FLOOR 5", "ELITE"...).
static func tag(id: String) -> String:
	if not GOALS.has(id): return ""
	var g: Dictionary = GOALS[id]
	var n: int = g.n
	match String(g.kind):
		"worlds": return "1 WORLD" if n == 1 else ("ALL WORLDS" if n <= 0 else "%d WORLDS" % n)
		"world": return "WORLD %d" % n
		"planets": return "%d PLANET%s" % [n, "" if n == 1 else "S"]
		"veteran": return "VETERAN ×%d" % n if n > 1 else "VETERAN"
		"elite": return "ELITE ×%d" % n if n > 1 else "ELITE"
		"tower": return "FLOOR %d" % n
		"daily": return "DAILY ×%d" % n if n > 1 else "DAILY"
		"rush": return "BOSS RUSH"
	return ""

static func planets_cleared(p) -> int:
	var count := 0
	for planet in StarMapData.PLANETS:
		var ws: Array = planet.regions.map(func(r): return int(r.world)).filter(func(w): return w > 0)
		if not ws.is_empty() and ws.all(func(w): return p.cleared.has(w)): count += 1
	return count

static func worlds_at_level(p, l: int) -> int:
	var count := 0
	for w in p.cleared:
		if p.world_level(int(w)) >= l: count += 1
	return count

## Is the look already the pilot's?
static func owned(p, id: String) -> bool:
	if id == "manta": return p.manta_unlocked()
	if p.GEAR.has(id): return p.gear_owned.has(id)
	return p.companions_owned.has(id)

## Grants every look whose goal is met (all of them for a supporter); saves if any. Returns the ids
## granted now, in GOALS order.
static func grant(p) -> Array:
	var fresh: Array = []
	var supporter := Store.is_supporter()
	for id in GOALS:
		if owned(p, id): continue
		if not supporter and not met(p, id): continue
		if id == "manta": p.manta_owned = true
		elif p.GEAR.has(id): p.gear_owned.append(id)
		elif p.COMPANION_INFO.has(id): p.companions_owned.append(id)
		else: continue
		fresh.append(id)
	if not fresh.is_empty(): p.save_profile()
	return fresh

## The look's name.
static func name_of(p, id: String) -> String:
	if p.GEAR.has(id): return String(p.GEAR[id].name)
	if p.COMPANION_INFO.has(id): return String(p.COMPANION_INFO[id].name)
	return id

## The nearest goal not yet met (the most progress toward it, then the cheapest look): an id, or "".
static func next_goal(p) -> String:
	var best := ""
	var best_score := -1.0
	for id in GOALS:
		if owned(p, id): continue
		var pr := progress(p, id)
		var score := float(pr[0]) / maxf(1.0, float(pr[1]))
		if score > best_score:
			best_score = score
			best = id
	return best

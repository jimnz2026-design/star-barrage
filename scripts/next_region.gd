extends RefCounted
## (sf138, Jim: "Suggest a next region when a world is finished. It does not need to be from the same
## planet") When a world is cleared, the end screen names the next region to fly, from any planet,
## with a FLY THERE button (game.gd).
##
## The suggestion (sf167): another region of the same planet first (see suggest). Then the first
## world not yet cleared. Once every world is cleared: the next level up (VETERAN, then ELITE)
## where the pilot has gone least far, the same planet first, then the lowest world, and not the
## one just flown if there is another. Nothing once every world is cleared on ELITE.
const StarMapData = preload("res://scripts/star_map_data.gd")
const LEVEL_NAMES := ["NORMAL", "VETERAN", "ELITE"]
const WORLD_NAMES := ["THE HIVE", "THE DROWNED MOON", "THE HOLLOW MOON", "THE FOUNDRY", "THE SILK DEEP", "THE MIRROR REACH", "THE MOLTEN CRAG", "THE FROZEN WASTE", "THE ABYSSAL TRENCH", "THE EMBER SKY", "THE IRON FRONT", "THE WHITE STEPPE", "THE THORN GARDEN", "THE WRECK SHOALS", "THE SINGING FEN", "THE GLASSWORKS", "THE RIME FOREST", "THE GLASS SEA"]
const BOSSES := ["WARDEN", "BLOATMAW", "ORRERY", "HARVESTER", "CHRYSALIS / VEILWING", "MIRROR SWARM", "GOLEM", "GRIMFROST", "LEVIATHAN", "PHOENIX", "COLOSSUS", "RIMETUSK", "THORNMANTIS", "KEELSAW", "CANTOR", "KILNRAY", "GLACIAL STRIX", "PYRE DJINN"]

## (sf167, Jim: "the next expedition should be another region of same star, not the next level of
## the previous") First another region of the same planet (star) not yet cleared, the next one
## after `just` in its order; then the first world not cleared anywhere; then, everything cleared,
## the next level up in another region of the same planet before anywhere else.
static func planet_worlds(w: int) -> Array:
	for planet in StarMapData.PLANETS:
		var ws: Array = []
		for r in planet.regions:
			if int(r.world) > 0: ws.append(int(r.world))
		if ws.has(w): return ws
	return []

## {"world", "level", "kind": "new" | "level"}, or {} when there is nothing left to suggest.
static func suggest(p, just: int) -> Dictionary:
	var count: int = p.WORLD_COUNT
	var home := planet_worlds(just)
	var at := home.find(just)
	for k in range(1, home.size()):
		var w: int = home[(at + k) % home.size()]
		if w <= count and not p.cleared.has(w): return {"world": w, "level": 1, "kind": "new"}
	for w in range(1, count + 1):
		if not p.cleared.has(w): return {"world": w, "level": 1, "kind": "new"}
	var near := -1
	var near_l := 99
	for w in home:
		if w == just or w > count: continue
		var l: int = p.world_level(w)
		if l < p.LEVELS and l < near_l:
			near_l = l
			near = w
	if near > 0: return {"world": near, "level": near_l + 1, "kind": "level"}
	var best := -1
	var best_l := 99
	for w in range(1, count + 1):
		var l: int = p.world_level(w)
		if l >= p.LEVELS or w == just: continue
		if l < best_l:
			best_l = l
			best = w
	if best < 0 and p.world_level(just) < p.LEVELS:
		best = just
		best_l = p.world_level(just)
	if best < 0: return {}
	return {"world": best, "level": best_l + 1, "kind": "level"}

static func planet_name(w: int) -> String:
	for planet in StarMapData.PLANETS:
		for r in planet.regions:
			if int(r.world) == w: return String(planet.name)
	return ""

static func world_name(w: int) -> String:
	return WORLD_NAMES[w - 1] if w >= 1 and w <= WORLD_NAMES.size() else ""

## Its boss's statue (the star map's and the Boss Rush page's).
const RushBoard = preload("res://scripts/rush_board.gd")
static func statue(w: int) -> Texture2D:
	return RushBoard.STATUES[w - 1] if w >= 1 and w <= RushBoard.STATUES.size() else null

static func boss_name(w: int) -> String:
	return BOSSES[w - 1] if w >= 1 and w <= BOSSES.size() else ""

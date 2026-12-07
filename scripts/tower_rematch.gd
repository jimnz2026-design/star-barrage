extends RefCounted
## (sf104, Jim: "make players have the option to fight the last boss they fought on boss tower
## before they died") The Boss Tower's REMATCH. When a floor begins, the climb as it stands is kept
## in memory: the floor, the boss's world, the order still to come, the build and the flight's
## stores. After a defeat in the tower, REMATCH flies that floor again from its start: the same
## boss on the same floor, with the hull, missiles and laser the climb had when the floor began.
## (sf139) Not its skills: the rematch starts with the tower's starting picks (game_sectors.gd).
## NEW TOWER still climbs from floor 1.
##   Nothing is paid twice: shards are paid as they are earned (and kept on a defeat), the floor's
## reward comes only with a clear, and the best floor moves only on a clear. No supplies are
## consumed. The snapshot lives for this climb only (never saved to disk); any other launch drops it.
const RunCheckpoint = preload("res://scripts/run_checkpoint.gd")
const TOWER := ["tower_floor", "tower_rounds", "tower_last", "tower_next", "world"]

static func capture(game: Node) -> Dictionary:
	var data := {"tower": {}, "flight": {}, "build": {},
		"order": game.tower_order.duplicate(), "levels": game.build.levels.duplicate(),
		"shield_ready": game.build.shield_ready, "rng": game.rng.state,
		"tally": game.tally.duplicate(), "last_power": game.last_power}
	for key in TOWER: data.tower[key] = game.get(key)
	for key in RunCheckpoint.FLIGHT: data.flight[key] = game.get(key)
	for key in RunCheckpoint.BUILD: data.build[key] = game.build.get(key)
	return data

## Puts the climb back as it was when the floor began (the caller has reset the flight first).
static func restore(game: Node, data: Dictionary) -> void:
	for key in TOWER: game.set(key, data.tower[key])
	game.tower_order = data.order.duplicate()
	game.build.levels = data.levels.duplicate()
	for key in RunCheckpoint.BUILD: game.build.set(key, data.build[key])
	game.build.shield_ready = data.shield_ready
	for key in RunCheckpoint.FLIGHT: game.set(key, data.flight[key])
	game.rng.state = data.rng
	game.tally = data.tally.duplicate()
	game.last_power = data.last_power
	game.hull_hp = game.max_hull_hp()
	game.hull_lag = 1.0

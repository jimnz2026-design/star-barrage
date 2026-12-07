extends RefCounted
## Both results and sector entries store the number of completed sectors in "stage".
const Skills = preload("res://scripts/skills.gd")
const Progression = preload("res://scripts/progression.gd")
const FLIGHT := ["hull_hp", "missiles", "laser", "score", "run_credits", "upgrade", "clones", "stealth", "dash_cooldown", "halo_timer", "medium_drought", "boss_clock", "sector_hull_lost", "credits_before_pay", "surge_spawned", "surge_downed"]
## (sf109) The ARMORY's shield hits and blast bombs: kept when present (older checkpoints lack them).
const EXTRA := ["armor_shield", "bombs", "shields", "shield_time", "ices"]
const BUILD := ["xp", "xp_frac", "level", "pending", "pending_boss", "shield_timer", "seeker_timer", "orbit_angle", "turret_timer", "tesla_timer"]

static func capture(game: Node) -> Dictionary:
	var data := {"version": 1, "world": game.world, "stage": game.stage, "difficulty": game.difficulty,
		"equipment": game.profile.equipment.duplicate(), "companion": game.profile.companion,
		"levels": game.build.levels.duplicate(), "flight": {}, "build": {},
		"specialty": game.build.hive_specialty,
		"supply_picks": game.build.supply_picks,
		"shield_ready": game.build.shield_ready, "rng": game.rng.state,
		"tally": game.tally.duplicate(), "last_power": game.last_power,
		"revive_used": game.revive_used, "ad_bonus": game.ad_bonus, "salvage_frac": game.salvage_frac,
		"wing_timer": game.build.wing_timer, "turret_angle": game.build.turret_angle}
	for key in FLIGHT: data.flight[key] = game.get(key)
	for key in EXTRA: data.flight[key] = game.get(key)
	for key in BUILD: data.build[key] = game.build.get(key)
	return data

static func valid(data: Variant, pilot: RefCounted) -> bool:
	if not data is Dictionary or data.get("version") != 1: return false
	if not data.get("world") is int or data.world < 1 or data.world > Progression.WORLD_COUNT: return false
	# (sf128) Its level (older checkpoints have none: level 1).
	if data.has("difficulty") and not (data.difficulty is int and data.difficulty >= 1 and data.difficulty <= 3): return false
	# (sf109) Stage 0: an expedition saved from the pause screen in sector 1 (it starts again).
	if not data.get("stage") is int or data.stage < 0 or data.stage > 4: return false
	for key in ["equipment", "levels", "flight", "build", "tally"]:
		if not data.get(key) is Dictionary: return false
	for slot in Progression.SLOTS:
		var id = data.equipment.get(slot)
		if not id is String or not Progression.GEAR.has(id): return false
		if Progression.GEAR[id].slot != slot or not pilot.gear_owned.has(id): return false
	if not data.get("companion") in Progression.COMPANIONS: return false
	if not pilot.companion_owned(data.companion): return false
	for id in data.levels:
		if not Skills.SKILLS.has(id) or not data.levels[id] is int: return false
		var cap: int = 2 if id in Skills.SUPPLIES else Skills.SKILLS[id].max
		if data.levels[id] < 1 or data.levels[id] > cap: return false
	if not data.get("supply_picks", 0) is int or data.get("supply_picks", 0) < 0: return false
	for key in FLIGHT:
		if not number(data.flight.get(key)): return false
	for key in EXTRA:
		if data.flight.has(key) and not number(data.flight[key]): return false
	for key in BUILD:
		if not number(data.build.get(key)): return false
	var specialty = data.get("specialty", "")
	if specialty != "":
		if data.world != 1 or not specialty in Skills.HIVE_PAIRS: return false
		for part in Skills.FUSIONS[specialty].parts:
			if not data.levels.has(part): return false
	for key in ["salvage_frac", "wing_timer", "turret_angle", "ad_bonus"]:
		if data.has(key) and not number(data[key]): return false
	for key in ["entry", "revive_used", "restart"]:
		if data.has(key) and not data[key] is bool: return false
	for value in data.tally.values():
		if not number(value): return false
	return data.get("shield_ready") is bool and data.get("rng") is int and data.get("last_power") is String and data.flight.hull_hp > 0

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func restore(game: Node, data: Dictionary) -> void:
	restore_loadout(game, data)
	game.stage = data.stage
	game.backdrop.stage = data.stage
	game.state = "transition"
	game.results_age = game.RESULTS_MIN
	game.sector_continue = false
	game.transition = 3.0

static func restore_loadout(game: Node, data: Dictionary) -> void:
	game.world = data.world
	game.difficulty = clampi(int(data.get("difficulty", 1)), 1, 3)
	game.backdrop.world = data.world
	game.build.levels = data.levels.duplicate()
	game.build.supply_picks = data.get("supply_picks", 0)
	# Older saves ranked supply cards. Their inventory is already present in the flight snapshot.
	for id in Skills.SUPPLIES:
		game.build.supply_picks += int(game.build.levels.get(id, 0))
		game.build.levels.erase(id)
	game.build.hive_specialty = data.get("specialty", "")
	for key in BUILD: game.build.set(key, data.build[key])
	game.build.shield_ready = data.shield_ready
	for key in FLIGHT: game.set(key, data.flight[key])
	for key in EXTRA: game.set(key, float(data.flight.get(key, 0)) if key == "shield_time" else int(data.flight.get(key, 0)))
	game.rng.state = data.rng
	game.tally = data.tally.duplicate()
	game.last_power = data.last_power
	game.revive_used = data.get("revive_used", false)
	game.ad_bonus = int(data.get("ad_bonus", 0))
	game.salvage_frac = data.get("salvage_frac", 0.0)
	game.build.wing_timer = data.get("wing_timer", 0.0)
	game.build.turret_angle = data.get("turret_angle", -PI / 2.0)
	game.hull_lag = game.hull_fraction()
	game.queue_redraw()


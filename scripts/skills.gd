extends RefCounted
## In-run skills (the roguelite core). Kills drop XP gems; every level-up pauses the flight and
## offers 3 skill cards, and every boss kill offers one more pick. Skills stack up to their max
## level and reset when the run ends. `game.gd` asks this build for its numbers (fire rate,
## extra shots, on-hit effects) and runs the companions (orbiters, wingman, seekers).
const T = preload("res://scripts/tuning.gd")
## (The numbers behind these texts are in tuning.gd; sf69 rebalanced them: extra projectiles deal a
## share of a shot, so stacking them adds damage instead of multiplying it.)
const SKILLS := {
	# Weapons
	"multishot": {"name": "MULTISHOT", "max": 2, "kind": "weapon", "text": ["Every other volley fires again at 40%: +20% damage.", "Every volley fires again at 40%: +40% damage."]},
	"spread": {"name": "SPREAD SHOT", "max": 2, "kind": "weapon", "text": ["+2 angled shots at 50%: covers the screen.", "+2 more at wider angles."]},
	"turret": {"name": "POINT DEFENCE", "max": 2, "kind": "defence", "text": ["A turret shoots down shots near you, or the nearest monster.", "It turns and fires faster."]},
	"twin": {"name": "TWIN CANNONS", "max": 1, "kind": "weapon", "text": ["A second cannon on every other volley: +20% damage. TWIN FIRE pickups add a third."]},
	"rapid": {"name": "RAPID FIRE", "max": 3, "kind": "weapon", "text": ["Fire 16% faster.", "Fire 16% faster again.", "Fire 16% faster again."]},
	"crit": {"name": "CRITICAL HITS", "max": 3, "kind": "weapon", "text": ["18% of shots deal double damage.", "36% of shots deal double damage.", "54% of shots deal double damage."]},
	"pierce": {"name": "PIERCING ROUNDS", "max": 1, "kind": "weapon", "text": ["Shots pass through monsters (not bosses)."]},
	"ricochet": {"name": "RICOCHET", "max": 2, "kind": "weapon", "text": ["Shots bounce to another monster at 70%.", "Shots bounce twice."]},
	# Allies
	"orbiters": {"name": "ORBITERS", "max": 3, "kind": "ally", "text": ["A drone circles your ship, hitting monsters and blocking shots.", "2 orbiting drones.", "3 orbiting drones."]},
	"wingman": {"name": "WINGMAN", "max": 2, "kind": "ally", "text": ["A wingman beside you fires every other volley at 40%.", "A second wingman."]},
	"seekers": {"name": "SEEKER POD", "max": 2, "kind": "ally", "text": ["Launches a homing missile every 2.8 s.", "Every 1.8 s."]},
	# Elements
	"burn": {"name": "INCENDIARY", "max": 2, "kind": "element", "text": ["Hits stack burning (up to 4): +18% on tough monsters and bosses.", "Up to 6 stacks: +27%."]},
	"freeze": {"name": "CRYO ROUNDS", "max": 1, "kind": "element", "text": ["Hits slow monsters by 45%; chilled ones take 20% more. Shots near you fly slower."]},
	"chain": {"name": "ARC LIGHTNING", "max": 2, "kind": "element", "text": ["30% of hits arc through 3 monsters, weaker each jump.", "45% of hits arc through 4."]},
	# Defence and utility
	"plating": {"name": "HULL PLATING", "max": 3, "kind": "defence", "text": ["+20 max hull, repair 20; big hits cost 3 less.", "+20 max hull, repair 20; big hits cost 6 less.", "+20 max hull, repair 20; big hits cost 9 less."]},
	"deflector": {"name": "DEFLECTOR", "max": 2, "kind": "defence", "text": ["A shield blocks one hit of any size, then recharges in 12 s.", "Recharges in 7 s."]},
	"repair": {"name": "REPAIR DRONE", "max": 2, "kind": "defence", "text": ["Repair 25 after every boss and barrage; mends you between fights (to 60%).", "Repair 40; mends you to 80%."]},
	"thrusters": {"name": "DASH THRUSTERS", "max": 1, "kind": "utility", "text": ["Dash with SHIFT / V (the DASH button): a quick burst that dodges through danger."]},
	"afterburner": {"name": "AFTERBURNER", "max": 2, "kind": "utility", "text": ["Move 15% faster.", "Move 15% faster again."]},
	"magnet": {"name": "SALVAGE RIG", "max": 1, "kind": "utility", "text": ["+50% shards, +25% XP, and power-ups are pulled in to you."]},
	"rockets": {"name": "MISSILE PACK", "max": 0, "kind": "utility", "text": ["Load three homing missiles. Fire them when you need them."]},
	"capacitor": {"name": "LASER CHARGE", "max": 0, "kind": "utility", "text": ["Load one laser shot. Activate it to fire."]},
	"shieldcell": {"name": "SHIELD CELL", "max": 0, "kind": "utility", "text": ["Carry one shield. Activate it to block incoming hits."]},
	"bombbay": {"name": "BLAST BOMB", "max": 0, "kind": "utility", "text": ["Carry one blast bomb. Detonate it against a group."]},
	"cryocharge": {"name": "ICE BOMB", "max": 0, "kind": "utility", "text": ["Carry one ice bomb. Activate it to freeze enemies."]},
}
const SUPPLIES := ["rockets", "capacitor", "shieldcell", "bombbay", "cryocharge"]
## (sf98) The card's one concrete benefit, per level: the big line on a skill card (its full text
## shows below the cards when it is selected).
const BRIEF := {
	"multishot": ["+20% DAMAGE", "+40% DAMAGE"], "spread": ["+2 ANGLED SHOTS", "+2 WIDER SHOTS"],
	"turret": ["SHOOTS DOWN SHOTS", "FASTER TURRET"], "twin": ["+20% DAMAGE"],
	"rapid": ["+16% FIRE RATE", "+16% FIRE RATE", "+16% FIRE RATE"],
	"crit": ["18% DOUBLE HITS", "36% DOUBLE HITS", "54% DOUBLE HITS"], "pierce": ["SHOTS PIERCE"],
	"ricochet": ["SHOTS BOUNCE", "BOUNCE TWICE"], "orbiters": ["+1 DRONE", "+1 DRONE", "+1 DRONE"],
	"wingman": ["+1 WINGMAN", "+1 WINGMAN"], "seekers": ["MISSILE / 2.8 S", "MISSILE / 1.8 S"],
	"burn": ["BURN: +18% DAMAGE", "BURN: +27% DAMAGE"], "freeze": ["SLOW MONSTERS 45%"],
	"chain": ["30% HITS ARC", "45% HITS ARC"], "plating": ["+20 MAX HULL", "+20 MAX HULL", "+20 MAX HULL"],
	"deflector": ["BLOCK 1 HIT", "RECHARGE IN 7 S"], "repair": ["REPAIR 25", "REPAIR 40"],
	"thrusters": ["DASH"], "afterburner": ["+15% SPEED", "+15% SPEED"], "magnet": ["+50% SHARDS"],
	"rockets": ["+3 MISSILES"], "capacitor": ["+1 LASER"],
	"shieldcell": ["+1 SHIELD"], "bombbay": ["+1 BLAST BOMB"],
	"cryocharge": ["+1 ICE BOMB"],
}
## (sf98) What a skill is best at, under its benefit (crowd-control for barrages and surges,
## single-target for bosses: Jim's design goal).
const ROLE := {
	"spread": "BEST VS SWARMS", "ricochet": "BEST VS SWARMS", "chain": "BEST VS SWARMS", "pierce": "BEST VS SWARMS",
	"orbiters": "BEST VS SWARMS", "freeze": "BEST VS SWARMS",
	"crit": "BEST VS BOSSES", "rapid": "BEST VS BOSSES", "twin": "BEST VS BOSSES", "multishot": "BEST VS BOSSES",
	"burn": "BEST VS BOSSES", "seekers": "BEST VS BOSSES", "rockets": "BEST VS BOSSES", "capacitor": "BEST VS BOSSES",
	"wingman": "MORE FIREPOWER", "plating": "KEEPS YOU ALIVE", "deflector": "KEEPS YOU ALIVE", "repair": "KEEPS YOU ALIVE",
	"turret": "KEEPS YOU ALIVE", "thrusters": "DODGE", "afterburner": "DODGE", "magnet": "MORE SHARDS",
	"shieldcell": "KEEPS YOU ALIVE", "bombbay": "BEST VS SWARMS", "cryocharge": "KEEPS YOU ALIVE",
}
## (sf92) FUSIONS: two skills that, once both are owned (any level), transform into something new
## on top of what each already does: a different way to play, not just more damage. The draft
## marks a card that would complete one, and offers it more often once you hold its partner.
const FUSIONS := {
	"forked_arc": {"name": "FORKED ARC", "parts": ["chain", "spread"], "text": "Angled shots always arc to nearby monsters."},
	"core_breaker": {"name": "CORE BREAKER", "parts": ["crit", "rapid"], "text": "Critical shots deal triple damage to an exposed boss core."},
	"bulwark": {"name": "BULWARK", "parts": ["plating", "deflector"], "text": "Take 35% less hull damage after plating. Deal 20% less damage."},
	"tesla": {"name": "TESLA RING", "parts": ["orbiters", "chain"], "text": "Your drones link into a lightning ring: it zaps whatever crosses it and arcs at monsters."},
	"wildfire": {"name": "WILDFIRE", "parts": ["burn", "ricochet"], "text": "Bounced shots burn hotter, and a burning monster bursts into flame as it dies, setting everything near it alight."},
	"reflector": {"name": "REFLECTOR", "parts": ["deflector", "turret"], "text": "The turret turns shots back at monsters; a breaking shield turns back every shot near you."},
	"comet": {"name": "COMET", "parts": ["thrusters", "afterburner"], "text": "Dash as a comet: ram monsters, smash shots, leave a burning trail, dash again sooner."},
}
## How much more often a card is offered while you hold its fusion partner.
const FUSION_WEIGHT := 2.5
const HIVE_PAIRS := ["forked_arc", "core_breaker", "bulwark"]
var hive_builds := false
var hive_specialty := ""
var supply_picks := 0
const KIND_COLORS := {"weapon": Color(1.0, 0.8, 0.45), "ally": Color(0.55, 0.95, 1.0), "element": Color(1.0, 0.55, 0.85), "defence": Color(0.55, 1.0, 0.6), "utility": Color(0.8, 0.75, 1.0)}
## XP needed for each next level: 10, 18, 26, 34, ...
const XP_BASE := 10
const XP_STEP := 8

var levels := {}
var xp := 0
var level := 1
## Picks waiting to be chosen (level-ups and boss kills).
var pending := 0
var pending_boss := 0
## Runtime state for the companions and the shield.
var shield_ready := false
var shield_timer := 0.0
var seeker_timer := 2.0
var orbit_angle := 0.0
var wing_timer := 0.0
var turret_timer := 0.0
## The turret's barrel angle (it turns to its target).
var turret_angle := -PI / 2.0
## (Benches only: the skills without their fusions, to measure what a fusion adds.)
var fusions_off := false
## TESLA RING: time to its next arc.
var tesla_timer := 0.0

func reset() -> void:
	levels.clear()
	hive_specialty = ""
	supply_picks = 0
	xp = 0
	xp_frac = 0.0
	turret_timer = 0.0
	level = 1
	pending = 0
	pending_boss = 0
	shield_ready = false
	shield_timer = 0.0
	seeker_timer = 2.0
	orbit_angle = 0.0
	tesla_timer = 0.0

## Is fusion `id` active (both its skills owned)?
func fusion(id: String) -> bool:
	if fusions_off or not FUSIONS.has(id): return false
	if id in HIVE_PAIRS: return hive_builds and hive_specialty == id
	for part in FUSIONS[id].parts:
		if not has(part): return false
	return true

## The active fusions, in FUSIONS order.
func fusions() -> Array:
	return FUSIONS.keys().filter(func(f): return fusion(f))

## The fusion that taking skill `id` now would complete ("" if none).
func completes(id: String) -> String:
	for f in FUSIONS:
		if f in HIVE_PAIRS:
			if not hive_builds or not hive_specialty.is_empty(): continue
		elif has(id): continue
		var parts: Array = FUSIONS[f].parts
		if not parts.has(id): continue
		var other: String = parts[1] if parts[0] == id else parts[0]
		if has(other): return f
	return ""

func lv(id: String) -> int:
	return int(levels.get(id, 0))

func has(id: String) -> bool:
	return lv(id) > 0

func next_xp() -> int:
	return XP_BASE + XP_STEP * (level - 1)

## Adds XP (Salvage Rig: more; the fraction is kept); each level reached queues a pick.
var xp_frac := 0.0
func add_xp(amount: int) -> void:
	xp_frac += amount * xp_mult()
	var whole := int(floor(xp_frac + 0.0001))
	xp_frac -= whole
	xp += whole
	while xp >= next_xp():
		xp -= next_xp()
		level += 1
		pending += 1

func add_boss_pick() -> void:
	pending += 1
	pending_boss += 1

func picks_taken() -> int:
	var n := supply_picks
	for id in levels: n += int(levels[id])
	return n

## Is skill `id` worth offering right now? Maxed skills never are, nor ones that would do nothing
## for this ship (context: {"ship": id, "lasers_full": bool}).
func offerable(id: String, context: Dictionary = {}) -> bool:
	if not SKILLS.has(id) or id in context.get("unavailable", []): return false
	return id in SUPPLIES or lv(id) < int(SKILLS[id].max)

const OFFENCE := ["weapon", "ally", "element"]
## Up to `count` different skills that can be taken and help now, chosen at random. Weapons and
## allies come up a little more often early on so a build gets going. When it can, an offer holds
## at least one offensive card and one defensive or utility card.
func offer(rng: RandomNumberGenerator, count: int = 3, context: Dictionary = {}) -> Array:
	var pool := []
	var before_final := bool(context.get("before_final", false))
	var picks := picks_taken()
	if hive_builds and count == 3 and picks == 0 and not before_final:
		var starters := []
		for pair in HIVE_PAIRS:
			starters.append(FUSIONS[pair].parts[rng.randi_range(0, 1)])
		return starters
	var fallback := []
	for id in SKILLS:
		if not offerable(id, context): continue
		if before_final and id in ["repair", "magnet"]:
			# Sector 4's clear heal and XP have been paid. Fill spare slots with these last.
			fallback.append(id)
			continue
		var weight := 1.0
		if SKILLS[id].kind in ["weapon", "ally"] and picks < 4: weight = 1.6
		if hive_builds and has(id): weight *= 2.5
		if id == "thrusters": weight = 0.6
		if not completes(id).is_empty(): weight *= FUSION_WEIGHT
		pool.append([id, weight])
	var out := []
	if hive_builds and picks == 1 and count == 3 and not before_final:
		for pair in HIVE_PAIRS:
			var partners := pool.filter(func(p): return p[0] in FUSIONS[pair].parts and completes(p[0]) == pair)
			if partners.is_empty(): continue
			var follow: Array = partners.front()
			out.append(follow[0])
			pool.erase(follow)
			var alternatives := pool.filter(func(p): return ROLE[p[0]] == ("BEST VS BOSSES" if pair == "bulwark" else "KEEPS YOU ALIVE"))
			draw_weighted(rng, alternatives, pool, out)
			draw_weighted(rng, pool, pool, out)
			return out
	# One of each side first, if both are available.
	for side in [true, false]:
		if out.size() >= count: break
		var sub := pool.filter(func(p): return (SKILLS[p[0]].kind in OFFENCE) == side)
		if before_final and side:
			# Reserve the offensive slot for boss damage or a fusion when either is available.
			var boss_picks := sub.filter(func(p): return ROLE[p[0]] == "BEST VS BOSSES" or not completes(p[0]).is_empty())
			if not boss_picks.is_empty(): sub = boss_picks
		draw_weighted(rng, sub, pool, out)
	while out.size() < count and not pool.is_empty():
		draw_weighted(rng, pool, pool, out)
	while out.size() < count and not fallback.is_empty():
		out.append(fallback.pop_at(rng.randi_range(0, fallback.size() - 1)))
	return out

func draw_weighted(rng: RandomNumberGenerator, choices: Array, pool: Array, out: Array) -> void:
	if choices.is_empty(): return
	var total := 0.0
	for card in choices: total += card[1]
	var roll := rng.randf() * total
	for card in choices:
		roll -= card[1]
		if roll <= 0 or card == choices.back():
			out.append(card[0])
			pool.erase(card)
			return

## Takes a skill (one level). Returns false if it is maxed or unknown.
func take(id: String) -> bool:
	if not offerable(id): return false
	if hive_builds and hive_specialty.is_empty():
		var pair := completes(id)
		if pair in HIVE_PAIRS: hive_specialty = pair
	if id in SUPPLIES: supply_picks += 1
	else: levels[id] = lv(id) + 1
	if pending > 0: pending -= 1
	if pending_boss > pending: pending_boss = pending
	if id == "deflector":
		shield_ready = true
		shield_timer = 0.0
	return true

## Description of the next level of a skill (what taking it now gives).
## The card's big line: what taking it now gives.
func brief(id: String) -> String:
	var texts: Array = BRIEF.get(id, [SKILLS[id].name])
	return texts[clampi(lv(id), 0, texts.size() - 1)]

func describe(id: String) -> String:
	var texts: Array = SKILLS[id].text
	var body: String = texts[clampi(lv(id), 0, texts.size() - 1)]
	if hive_builds and levels.is_empty():
		for pair in HIVE_PAIRS:
			var parts: Array = FUSIONS[pair].parts
			if id in parts:
				var other: String = parts[1] if parts[0] == id else parts[0]
				return "%s Pair with %s for %s." % [body, SKILLS[other].name, FUSIONS[pair].name]
	return body

## --- numbers the game asks for ---------------------------------------------------------------
func rate_mult() -> float:
	return pow(T.RAPID_STEP, lv("rapid"))

func volleys() -> int:
	return 1 + lv("multishot")

## Extra volleys after volley number `n`: Multishot 1 repeats every other volley, 2 every one.
func extra_volleys(n: int) -> int:
	match lv("multishot"):
		1: return 1 if n % 2 == 1 else 0
		2: return 1
	return 0

func spread_angles() -> Array:
	match lv("spread"):
		1: return [-0.16, 0.16]
		2: return [-0.16, 0.16, -0.32, 0.32]
	return []

func crit_chance() -> float:
	return T.CRIT_CHANCE * lv("crit")

func bounces() -> int:
	return T.RICOCHET_BOUNCES[lv("ricochet")]

func chain_chance() -> float:
	return T.CHAIN_CHANCE[lv("chain")]

func chain_targets() -> int:
	return T.CHAIN_JUMPS[lv("chain")]

func burn_stacks() -> int:
	return T.BURN_STACKS[lv("burn")]

func turret_interval() -> float:
	return T.TURRET_INTERVAL[lv("turret")]

## HP a heavy hit (normal or heavy, not light) loses to Hull Plating.
func plating_soak() -> int:
	return T.PLATING_SOAK * lv("plating")

func drone_repair() -> int:
	return T.DRONE_REPAIR[lv("repair")]

func regen_cap() -> float:
	return T.REGEN_CAP[lv("repair")]

func xp_mult() -> float:
	return T.SALVAGE_XP if has("magnet") else 1.0

func orbiter_count() -> int:
	return lv("orbiters")

func wingmen() -> int:
	return lv("wingman")

func seeker_interval() -> float:
	return [0.0, 2.8, 1.8][lv("seekers")]

func shield_recharge() -> float:
	return T.DEFLECTOR_RECHARGE[lv("deflector")]

func speed_mult() -> float:
	return 1.0 + 0.15 * lv("afterburner")

func magnet_mult() -> float:
	return 2.0 if has("magnet") else 1.0

func shard_mult() -> float:
	return T.SALVAGE_SHARDS if has("magnet") else 1.0

func extra_hull() -> int:
	return lv("plating")

## The orbiters' circle (TESLA RING widens it).
func orbit_radius() -> float:
	return T.TESLA_RADIUS if fusion("tesla") else 58.0

## Orbiter positions around the ship.
func orbit_points(ship: Vector2) -> Array:
	var out := []
	var n := orbiter_count()
	for i in range(n):
		out.append(ship + Vector2.from_angle(orbit_angle + TAU * i / n) * orbit_radius())
	return out

## Wingman positions (above and below, a little behind).
func wing_points(ship: Vector2) -> Array:
	var out := []
	if wingmen() >= 1: out.append(ship + Vector2(-34, -52))
	if wingmen() >= 2: out.append(ship + Vector2(-34, 52))
	return out

## (sf110, Jim: "Make companion appear immediately, but can only shoot when the player gets the
## skill") Where the companions fly: the first is always there from launch (it only fires once the
## Wingman skill is taken: wing_points), a second joins at Wingman level 2.
func companion_points(ship: Vector2) -> Array:
	var out := wing_points(ship)
	if out.is_empty(): out.append(ship + Vector2(-34, -52))
	return out

func tick(delta: float) -> void:
	orbit_angle = fposmod(orbit_angle + delta * 3.4, TAU)
	if has("deflector") and not shield_ready:
		shield_timer += delta
		if shield_timer >= shield_recharge():
			shield_ready = true
			shield_timer = 0.0

## The autopilot's preferences (earlier = better), used when it flies.
const AUTOPICK := ["rapid", "multishot", "twin", "orbiters", "deflector", "plating", "crit", "wingman", "seekers", "burn", "spread", "chain", "pierce", "ricochet", "freeze", "turret", "rockets", "capacitor", "shieldcell", "bombbay", "cryocharge", "repair", "afterburner", "magnet", "thrusters"]

static func autopick(choices: Array, build: RefCounted = null) -> String:
	# (sf92) A card that completes a fusion first.
	if build != null:
		for id in choices:
			if not build.completes(id).is_empty(): return id
	for id in AUTOPICK:
		if choices.has(id): return id
	return choices[0] if not choices.is_empty() else ""

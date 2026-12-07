extends RefCounted
## Balance knobs (sf69), in one place: power-up drops and their effects, and the in-run skills.
## Change numbers here; game.gd and skills.gd read them. See README "Power-ups" and "Skills".

## --- power-up drops --------------------------------------------------------------------------
## Stellar Shards a kill adds to the sector's salvage tally.
## (sf131, Jim: "Balance the amount of shards gained to the price of the armory") A world clear paid
## about 31,000 shards (its swarm sectors 9,600 and 17,500) against an ARMORY of 40–120 and about
## 44,000 for every hull and companion together. Hulls and companions are now earned, not bought
## (unlocks.gd), so shards buy only the ARMORY: Jim chose about 800 a world clear (roughly one of each
## supply, 300, plus spare for an emergency shield). Were: small 20, medium 40, fodder 5, fallback 60,
## boss 200, swarm clear 200, swarm kills at full value. Fractions add up (game.salvage_frac).
const SHARDS_SMALL := 1.0
const SHARDS_MEDIUM := 2.0
## A sector's boss, and the final boss (sector 5, which has no waves).
const SHARDS_BOSS := 50.0
const SHARDS_FINAL_BOSS := 120.0
## Clearing a swarm sector, and the share of a kill's shards a swarm kill pays (they come in hundreds).
const SHARDS_SWARM_CLEAR := 40.0
const SWARM_SHARD_MULT := 0.12
## XP gems per kill.
const XP_SMALL := 1
const XP_MEDIUM := 3
## (sf109, Jim: "Drop the powerups totally, only hp remains and it is very rare to drop") Only
## repair capsules drop now, only from medium monsters, only while the hull is not full: about one
## a sector. A roll per medium kill: REPAIR_DROP_BOSS in a boss sector (1, 3, 5: a handful of
## medium monsters; and every Boss Tower floor), REPAIR_DROP_SWARM in a barrage sector (2, 4:
## twenty or thirty of them). Missiles, lasers, shields and bombs come only from the ARMORY.
const REPAIR_DROP_BOSS := 0.15
const REPAIR_DROP_SWARM := 0.035
## (Before sf109, retired:) A medium monster dropped a power-up this often (a roll per kill)...
const MEDIUM_DROP_CHANCE := 0.25
## ...and always on the DROUGHT_LIMIT-th medium kill in a row without one (the count resets on a
## drop and at the start of every run).
const DROUGHT_LIMIT := 5
## Elite monsters (none exist yet) would always drop one.
const ELITE_DROP_CHANCE := 1.0

## Which power-up a drop is, by weight (they need not add up to 100: they are normalised after
## the adjustments below).
const POWER_WEIGHTS := {"missile": 30.0, "twin": 25.0, "health": 20.0, "laser": 10.0, "stealth": 10.0, "clone": 5.0}
## Repair ("health") is weighted by the hull's health ratio (0..1, so it works with hull points
## or HP): ×REPAIR_LOW_MULT below REPAIR_LOW, ×REPAIR_FULL_MULT at full health, and in between it
## eases from ×1 at REPAIR_LOW to ×REPAIR_FULL_MULT at full.
const REPAIR_LOW := 0.35
const REPAIR_LOW_MULT := 2.0
const REPAIR_FULL_MULT := 0.1
## Ammunition at capacity is not dropped (it rerolls): missiles at MISSILE_CAP, lasers at the
## laser cap (game.MAX_LASERS).
const MISSILE_CAP := 9
const MISSILES_PER_PICKUP := 3
## The same temporary effect twice in a row is this much less likely.
const REPEAT_TEMP_MULT := 0.35
const TEMPORARY := ["twin", "stealth", "clone"]
## If nothing is eligible (every weight 0), a drop is this many shards instead.
const FALLBACK_SHARDS := 3.0

## Temporary effects: seconds per pickup, and the most a stack of pickups can reach.
const DURATION := {"twin": 10.0, "stealth": 5.0, "clone": 12.0}
const DURATION_CAP := {"twin": 16.0, "stealth": 8.0, "clone": 18.0}
## Repair per cross capsule (HP).
const CAPSULE_REPAIR := 25

## --- skills: damage from extra projectiles -----------------------------------------------------
## Every extra projectile deals a share of a normal shot, so stacking them adds damage without
## multiplying it (damage is fractional: game.hurt_enemy keeps the remainder).
## A basic damage skill level is worth about +15–25% on a single target:
##   Multishot: each repeat volley at MULTI_SHARE (level 1 repeats every other volley: +20%;
##     level 2 every volley: +40%).
const MULTI_SHARE := 0.4
##   Twin Cannons (skill): a second stream on every other volley, at TWIN_SKILL_SHARE (+20%).
const TWIN_SKILL_SHARE := 0.4
##   TWIN FIRE (pickup): one more stream on every volley, at TWIN_PICKUP_SHARE (+60% while it
##     lasts). The two stack: with both, a third stream (+80% in all).
const TWIN_PICKUP_SHARE := 0.6
##   Spread Shot: angled shots at SPREAD_SHARE each (for coverage: they rarely hit a lone target).
const SPREAD_SHARE := 0.5
##   Wingman: one shot every other volley at WING_SHARE (+20% each).
const WING_SHARE := 0.4
##   Clones (pickup): each copies the ship's volley at CLONE_SHARE (+35% each, +70% for two); they
##   fire no missiles, and their laser beams hit monsters at CLONE_SHARE and bosses not at all.
const CLONE_SHARE := 0.35
## Rapid Fire: volleys per second ×1/RAPID_STEP per level (+16%).
const RAPID_STEP := 0.86
## Critical hits: CRIT_CHANCE per level for ×CRIT_MULT (+18% per level on average).
const CRIT_CHANCE := 0.18
const CRIT_MULT := 2.0

## --- skills: groups ----------------------------------------------------------------------------
## Arc Lightning: a hit arcs on from monster to monster (never back to one already struck), each
## jump at CHAIN_FALLOFF of the one before; chance and jumps per level.
const CHAIN_CHANCE := [0.0, 0.3, 0.45]
const CHAIN_JUMPS := [0, 3, 4]
const CHAIN_FIRST := 0.8
const CHAIN_FALLOFF := 0.7
const CHAIN_RANGE := 260.0
## Ricochet: bounces per level, each at RICOCHET_FALLOFF of the damage before.
const RICOCHET_BOUNCES := [0, 1, 2]
const RICOCHET_FALLOFF := 0.7

## --- skills: elements --------------------------------------------------------------------------
## Incendiary: every hit adds a stack (up to BURN_STACKS per level) for BURN_TIME; each stack
## burns BURN_DPS_SHARE of the ship's own damage per second (its shot damage over its fire
## interval, so it is worth the same to every ship), in ticks every BURN_TICK seconds. Full stacks
## add about 18% (level 1) or 27% (level 2) against anything that lives long enough: tough
## monsters and bosses (only while their weak point is open).
const BURN_STACKS := [0, 4, 6]
const BURN_TIME := 2.5
const BURN_TICK := 0.5
const BURN_DPS_SHARE := 0.045
## Cryo Rounds: hits chill monsters (not bosses) for CHILL_TIME: they move and act at
## CHILL_SPEED and take CHILL_VULN more damage. Monster shots near the ship fly slower (bosses'
## warnings keep their timing: only the shots slow).
const CHILL_TIME := 1.5
const CHILL_SPEED := 0.55
const CHILL_VULN := 1.2

## --- skills: companions ------------------------------------------------------------------------
## Point-defence turret (replaced Rear Gun, sf69): it turns to the nearest threat around the
## ship and fires: an enemy shot within TURRET_SHOT_RANGE is shot down, otherwise the nearest
## monster within TURRET_RANGE takes a bolt at TURRET_SHARE of a shot.
const TURRET_INTERVAL := [0.0, 0.55, 0.35]
const TURRET_RANGE := 460.0
const TURRET_SHOT_RANGE := 130.0
const TURRET_SHARE := 0.6

## --- skills: defence ---------------------------------------------------------------------------
## Hull Plating: +PLATING_HP max hull and a PLATING_HP repair per level, and heavy hits (20+)
## cost PLATING_SOAK less per level: it is for surviving big blows.
const PLATING_HP := 20
const PLATING_SOAK := 3
## Deflector: blocks one hit of any size, then recharges (s per level): for occasional mistakes.
const DEFLECTOR_RECHARGE := [0.0, 12.0, 7.0]
## Repair Drone: repairs after every boss and barrage (HP per level), and between fights mends
## REGEN_HP every REGEN_EVERY s once no hit has landed for REGEN_AFTER s, up to REGEN_CAP of
## the max: for recovering between encounters.
const DRONE_REPAIR := [0, 25, 40]
const REGEN_HP := 2
const REGEN_EVERY := 1.5
const REGEN_AFTER := 6.0
const REGEN_CAP := [0.0, 0.6, 0.8]

## --- skills: utility ---------------------------------------------------------------------------
## Salvage Rig: +50% shards, XP gems worth SALVAGE_XP more, and power-ups drawn in from
## SALVAGE_PULL px.
const SALVAGE_SHARDS := 1.5
const SALVAGE_XP := 1.25
const SALVAGE_PULL := 260.0

## --- fusions (sf92): two owned skills transform (skills.gd FUSIONS) --------------------------
## Damage is in shares of the ship's own shot, like every other skill.
## TESLA RING (Orbiters + Arc Lightning): the drones' circle widens to TESLA_RADIUS and is joined
## by lightning. A monster touching the ring is zapped (TESLA_TOUCH, at most every 0.3 s each);
## an ordinary monster shot crossing it is destroyed. Every TESLA_EVERY s (by Arc Lightning's
## level) it arcs at the nearest monster within TESLA_REACH (or a boss's open weak point) for
## TESLA_ARC, and the arc jumps on like Arc Lightning.
const TESLA_RADIUS := 82.0
const TESLA_TOUCH := 0.6
const TESLA_EVERY := [0.0, 1.1, 0.8]
const TESLA_REACH := 340.0
const TESLA_ARC := 1.0
## WILDFIRE (Incendiary + Ricochet): a shot that has bounced burns white-hot and lands
## WILDFIRE_STACKS burning stacks at once (a boss: one more). A burning monster that dies bursts into
## flame: everything within WILDFIRE_RADIUS catches fire (+WILDFIRE_STACKS stacks) and takes
## WILDFIRE_HIT (a boss: +WILDFIRE_BOSS stacks, only at its open weak point). At most
## WILDFIRE_PER_FRAME bursts start each frame. (Bench, sf92: a swarm sector's monsters die in about
## half the time, 2.2 → 1.1 s; full stacks and a hit on each burst made it 0.55 s, too much.)
const WILDFIRE_RADIUS := 120.0
const WILDFIRE_HIT := 0.0
const WILDFIRE_STACKS := 2
const WILDFIRE_BOSS := 2
const WILDFIRE_PER_FRAME := 4
## REFLECTOR (Deflector + Point Defence): the turret turns a shot back (at REFLECT_SHARE of a shot,
## at the nearest monster or a boss's open weak point) instead of destroying it; when the shield
## breaks, every ordinary shot within REFLECT_PULSE px is turned back (up to REFLECT_MAX).
const REFLECT_SHARE := 1.0
const REFLECT_SPEED := 820.0
const REFLECT_PULSE := 280.0
const REFLECT_MAX := 24
## COMET (Dash Thrusters + Afterburner): the dash rams monsters it passes (COMET_RAM, once a dash
## each) and destroys ordinary shots it touches, leaves a burning trail for COMET_TRAIL s (a
## monster crossing it takes COMET_BURN every 0.3 s, and catches fire if Incendiary is owned),
## and the dash recharges in COMET_COOLDOWN of the time.
const COMET_RAM := 3.0
const COMET_RADIUS := 34.0
const COMET_TRAIL := 1.2
const COMET_BURN := 0.5
const COMET_COOLDOWN := 0.65

## --- surges (sf93): sustained fragile swarms mixed with tougher threats -------------------------
## In every campaign sector's approach, from SURGE_START s for SURGE_TIME s, a stream of fodder
## (the world's small monster, small and pale: any hit downs it) pours in at SURGE_RATE a second by
## sector, at a fixed rate whatever the ship kills, so a build that clears crowds visibly keeps the
## screen clear while a weak one is crowded. Ordinary waves pause meanwhile. SURGE_ELITES tougher
## monsters (the world's medium "jelly", SURGE_ELITE_HP × its HP, larger, marked in red) come with
## it and hold their ground at SURGE_HOLD_X; downing them all ends the surge at once: the fodder
## on screen bursts in a sweep. Fodder pays SHARDS_FODDER and an XP gem every SURGE_XP_EVERY kills;
## an elite pays double a medium's shards and always drops a power-up.
const SURGE_START := 14.0
const SURGE_TIME := 16.0
const SURGE_RATE := [4.5, 5.5, 6.5, 7.5, 8.5]
const SURGE_ELITES := [1, 1, 2, 2, 3]
const SURGE_ELITE_HP := 6.0
## When the elites come (fractions of SURGE_TIME: the first, the last), and which fodder spit one
## aimed shot (every Nth, by sector).
const SURGE_ELITE_FROM := 0.3
const SURGE_ELITE_TO := 0.65
const SURGE_SPIT_EVERY := [5, 4, 4, 3, 3]
const SURGE_HOLD_X := 900.0
const SURGE_CAP := 40
const SURGE_SCALE := 0.72
const SHARDS_FODDER := 0.25
const SURGE_XP_EVERY := 3

extends "res://scripts/game_base.gd"
## --- game layer 2 of 6 (sf98: game.gd split into layers, each extending the one below) ----
## sector flow: starting a run (campaign, Boss Tower, daily run), waves, surges, barrages,
## spawning monsters, drops, shards and moving on between sectors.
## Bosses guard sectors 1, 3 and 5. Sectors 2 and 4 end in a BARRAGE instead (sf83: fought like a
## boss). The swarm has a bar like a boss's health: every kill takes a point off it (a medium monster
## three), and it keeps the sky full until the bar is empty, so a build that clears crowds (spread,
## piercing, ricochet, arc lightning, orbiters, seekers) ends it much sooner. It grows fiercer at a
## third and two thirds (more of them, faster, the planet's other worlds' monsters joining in), and when the
## bar runs out the rest of the swarm bursts. After BARRAGE_CAP seconds it stops coming and the sector
## clears once the sky is empty (or 8 s later), as the old barrage did.
## (sf86, Jim: "triple the swarm hp") 300 in sector 2, 510 in sector 4 (it was 100 / 170), and the cap
## tripled with it.
const BARRAGE_QUOTA := [300, 300, 510, 510, 510]
## Monsters it keeps on screen at once, by phase (sector 2, then sector 4 adds BARRAGE_MORE).
const BARRAGE_CROWD := [14, 18, 22]
const BARRAGE_MORE := 6
## Formation spacing by phase (s), and the medium monsters kept among them.
const BARRAGE_GAP := [1.0, 0.85, 0.7]
const BARRAGE_MEDIUMS := [3, 5, 7]
var barrage_timer := 0.0
var barrage_wave := 0
var barrage_medium := 0.0
var barrage_points := 0
var barrage_goal := 1
const STAGES := ["THE QUIET BELT", "BROOD NEST", "HOLLOW REEF", "BLACK CHASM", "THE HIVE HEART"]
const WORLD2_STAGES := ["FROST SHELF", "KELP VEIL", "WRECKFIELD", "LANTERN TRENCH", "THE BLOAT NEST"]
const FRONT_STAGES := ["RUST FLATS", "WRECKER'S ROW", "SHELL CRATERS", "THE GUN LINE", "COLOSSUS YARD"]
const STEPPE_STAGES := ["SNOWBLIND FLATS", "BONE DRIFTS", "HOARFROST RIDGE", "GLACIER GATE", "MAMMOTH HOLLOW"]
const GARDEN_STAGES := ["AMBER MEADOW", "PETAL FALLS", "THE THORNWOOD", "NECTAR POOLS", "ORCHID THRONE"]
## (sf118) World 14, the Wreck Shoals.
const SHOAL_STAGES := ["SUNKEN SHALLOWS", "KELP GALLEONS", "CANNON REEF", "THE BONEYARD", "DREAD'S HOLD"]
## (sf120) World 15, the Singing Fen.
const FEN_STAGES := ["CHIME MARSH", "QUARTZ REEDS", "ECHO POOLS", "THE CHOIR STONES", "CANTOR'S THRONE"]
## (sf126) World 16, the Glassworks.
const YARD_STAGES := ["CINDER DOCK", "COOLING RACKS", "ANNEALING HALL", "THE POURING FLOOR", "THE LAST FURNACE"]
## (sf129) World 17, the Rime Forest.
const RIME_STAGES := ["FROSTFALL EDGE", "THE STILL PINES", "MOONLIT HOLLOW", "THE ICE CATHEDRAL", "STRIX'S ROOST"]
## (sf130) World 18, the Glass Sea.
const GLASS_STAGES := ["SLAG SHORE", "MIRAGE FLATS", "THE KILN WINDS", "BRASS RUINS", "THE DJINN'S LAMP"]
const EMBER_STAGES := ["ASH CLOUDS", "CINDER WINDS", "FIRESTORM", "SUNSET CROWN", "PHOENIX NEST"]
const TRENCH_STAGES := ["TWILIGHT DROP", "WHALEFALL", "GLOWING REEF", "BLACK SMOKERS", "LEVIATHAN'S DEEP"]
const FROST_STAGES := ["WHITE SHELF", "AURORA FIELDS", "THE ICEFALL", "CREVASSE RUN", "GRIMFROST'S PEAK"]
const MIRROR_STAGES := ["SHARD FIELD", "GLASS WASTE", "HALL OF FACES", "SIGNAL DEEP", "COMMAND NODE"]
const CRAG_STAGES := ["CINDER PASS", "BASALT STEPS", "THE ANVIL", "EMBER GORGE", "GOLEM'S THRONE"]
const SILK_STAGES := ["WEB GATE", "SPINNER'S HALL", "HUSK FIELDS", "SILENT BROOD", "THE VEIL"]
## World 5, sector 5 is the Veilwing's (the Chrysalis guards sectors 1–4).
## (sf87, Jim: "dont you think veilwing is weak?") 80 → 95: it had the least health of any sector-5
## boss by far. (Its attacks press harder too: veilwing_rig.gd.)
const VEILWING_HP := 95
const FOUNDRY_STAGES := ["RUST GATE", "PIPEWORKS", "SPIRE YARDS", "DEAD FOUNDRY", "HARVEST CORE"]
const MOON_STAGES := ["SHATTERED RIM", "FLOATING TOMBS", "CRYSTAL FAULT", "BROKEN ORBIT", "THE ORRERY"]
## HP multipliers by sector (skills grow the ship's firepower through a run). Lowered in sf58 with
## the skill balance pass (Twin Cannons and Multishot were halved), so a typical build's fights
## stay at about 20–30 s: they were [1.8, 2.5, 3.1, 3.6, 4.0]. Raised 15% in sf59, when a boss
## started letting itself be camped for 4 s instead of about 2 s before it answers.
## sf69 lowered both again (they were [1.55, 1.7, 1.95, 2.75, 3.7] and [1.0, 1.3, 1.7, 2.1, 2.5]):
## extra projectiles now deal a share of a shot, so a build grows about a third less strong per
## sector, and the bench (scratchpad bal69) kept a typical build's kill times near where they were.
const BOSS_HP_MULT := [1.3, 1.4, 1.55, 1.95, 2.4]
const MONSTER_HP_MULT := [1.0, 1.1, 1.25, 1.45, 1.65]
## Per-world boss factor (Jim prefers boss fights harder rather than longer). Retuned with
## autopilot sims in sf57 when every weak point was opened for the whole fight, so that fights
## last about as long as they did (the Orrery's a good deal less).
## (sf89: the Leviathan 0.5, was 0.55: its open window got smaller and quicker, so a little less HP
## keeps the fight from getting longer, "harder not longer". The Colossus 0.8, was 0.5: its knees
## became its weak points, taking full damage, and its fights were half as long.)
## (sf93: the Bloatmaw 0.72, was 1.0: its dizzy double-damage spell after each puff is gone and it
## charges twice from sector 3, so its fights ran 33 → 47 s; harder, not longer. The Leviathan 0.47,
## was 0.5: AMBUSH grew 8.7 → 9.5 s with its twin.)
## (sf96: all about 5% lower: with no rest after a super attack (sf95) kills ran 29.4 → 30.9 s.)
const WORLD_BOSS_HP := [0.67, 0.68, 1.04, 0.65, 0.9, 0.9, 1.0, 1.0, 0.45, 0.76, 0.76, 0.57, 0.64, 0.8, 0.54, 0.96, 0.78, 1.4]
## Swarm formations unlock sector by sector (two in sector 1, then one more each sector).
const SWARM_SHAPES := ["line", "vee", "column", "snake", "ring", "pincer"]
## Power-up drops (sf69, tuning.gd): medium kills in a row without a drop, and the last power-up
## dropped (the same temporary one twice running is less likely).
var medium_drought := 0
var last_power := ""
var boss_pickup_timer := 7.0
## What the results panel lists as newly affordable: the shards held before this sector's payout.
var credits_before_pay := 0
var wave_timer := 1.5
var wave := 0
var power_dropped := false

func stage_name(index: int) -> String:
	if world == 13: return GARDEN_STAGES[clampi(index,1,5)-1]
	if world == 14: return SHOAL_STAGES[clampi(index,1,5)-1]
	if world == 15: return FEN_STAGES[clampi(index,1,5)-1]
	if world == 16: return YARD_STAGES[clampi(index,1,5)-1]
	if world == 17: return RIME_STAGES[clampi(index,1,5)-1]
	if world == 18: return GLASS_STAGES[clampi(index,1,5)-1]
	if world == 12: return STEPPE_STAGES[clampi(index,1,5)-1]
	if world == 11: return FRONT_STAGES[clampi(index,1,5)-1]
	if world == 10: return EMBER_STAGES[clampi(index,1,5)-1]
	if world == 9: return TRENCH_STAGES[clampi(index,1,5)-1]
	if world == 8: return FROST_STAGES[clampi(index,1,5)-1]
	if world == 7: return CRAG_STAGES[clampi(index,1,5)-1]
	if world == 6: return MIRROR_STAGES[clampi(index,1,5)-1]
	if world == 5: return SILK_STAGES[clampi(index,1,5)-1]
	if world == 4: return FOUNDRY_STAGES[clampi(index,1,5)-1]
	if world == 3: return MOON_STAGES[clampi(index,1,5)-1]
	return (WORLD2_STAGES if world == 2 else STAGES)[clampi(index, 1, 5)-1]

func boss_name() -> String:
	if stage >= 5 and world != 5: return Evolution.FINAL_NAMES[world - 1]
	if world == 18: return "PYRE DJINN"
	if world == 17: return "GLACIAL STRIX"
	if world == 16: return "KILNRAY" if stage < 3 else "CROWN KILNRAY"
	if world == 15: return "CANTOR"
	if world == 14: return "KEELSAW"
	if world == 13: return "THORNMANTIS"
	if world == 12: return "RIMETUSK"
	if world == 11: return "COLOSSUS"
	if world == 10: return "PHOENIX"
	if world == 9: return "LEVIATHAN"
	if world == 8: return "GRIMFROST"
	if world == 7: return "GOLEM"
	if world == 6: return "MIRROR SWARM"
	if world == 5: return "VEILWING" if (is_instance_valid(boss) and boss.species == "veilwing") or (stage >= 5 and not is_instance_valid(boss)) else "CHRYSALIS"
	if world == 4: return "HARVESTER"
	if world == 3: return "ORRERY"
	return "BLOATMAW" if world == 2 else "WARDEN"

## --- BOSS TOWER (sf71; the climb reworked in sf74) ------------------------------------------------
## Floor after floor of bosses, with no end: every boss in its sector-5 final form (TOWER_STAGE; sector
## 3 until Jim asked for 5). Every floor cleared gives a skill pick, a full repair and a missile, and
## shards that grow with the floor (paid at once, kept on defeat). The best floor is saved.
## (sf74, Jim: "i cant get past boss 2") The bosses keep their final forms but start weak and climb:
## HP from TOWER_HP_START and hits from TOWER_DMG_START on floor 1, rising evenly to full sector-5
## strength on TOWER_FULL_FLOOR; after that they compound by TOWER_HP_STEP and TOWER_DMG_STEP a floor,
## so every run still ends somewhere (floor 20: HP x1.79, hits x1.97).
const TOWER_STAGE := 5
const TOWER_HP_START := 0.5
const TOWER_DMG_START := 0.6
const TOWER_FULL_FLOOR := 10
const TOWER_HP_STEP := 0.06
const TOWER_DMG_STEP := 0.07
## Picks to choose before floor 1 (14 until sf74: too many cards at once, and it front-loaded the
## build; 5 until sf103, Jim: "reduce the skills you get at the start of boss tower"); one more
## comes with every floor.
const TOWER_START_PICKS := 2
## The first round meets the bosses easiest first, then shuffled rounds. The order is from a sector-5
## autopilot bench (Kestrel, typical build, 3 seeds each; hull lost, then deaths): Bloatmaw 0%,
## Harvester 5, Mirror Swarm 14, Grimfrost 17, Veilwing 21, Warden 42, Rimetusk 47, Colossus 53,
## Golem 57, Phoenix 88, Leviathan 87 + a death, Orrery 3 deaths.
const TOWER_FIRST_ROUND := [2, 4, 6, 8, 5, 1, 13, 14, 15, 16, 17, 18, 12, 11, 7, 10, 9, 3]
var tower_order: Array = []
## (sf104) The climb as it stood when this floor began, for a REMATCH after a defeat (tower_rematch.gd).
var tower_save: Dictionary = {}
var tower_rounds := 0
var tower_last := 0
var tower_rng := RandomNumberGenerator.new()

## (sf181, Jim: "Boss Tower should have a gui of real tower where it is displayed what boss is already
## defeated and give the player an option to continue or fight the boss that was already defeated";
## he chose a saved climb and half shards for a re-fight) The tower is one fixed tower for every
## climb: floor f's boss is tower_boss(f), and the floors cleared (up to profile.tower_best) stay
## cleared. CONTINUE climbs on from the next floor (tower_best + 1), floor after floor as before;
## a cleared floor can be fought again (`refight`): that one boss, for half its shards.
## A floor's fight starts with TOWER_START_PICKS + the floors below it (at most TOWER_PICKS_MAX more).
func start_tower(from_floor: int = 0, refight: bool = false) -> void:
	var floor_n := from_floor if from_floor > 0 else int(profile.tower_best) + 1
	start_game(true, false)
	tower = true
	tower_refight = refight and floor_n <= int(profile.tower_best)
	tower_floor = floor_n
	tower_start_floor = floor_n
	tower_order.clear()
	tower_rounds = 0
	tower_last = 0
	tower_next = tower_boss(floor_n)
	stage = TOWER_STAGE
	tower_pick_world()
	backdrop.arena = true
	if skills_enabled: build.pending += tower_start_picks(floor_n)
	backdrop.stage = stage
	warm_boss_view()
	# (A lead-in so a 3D boss's view has rendered a few frames before it takes it; since sf103 it
	# is the final boss's dramatic entrance, as on every floor.)
	elapsed = BOSS_TIME - FINAL_LEAD
	start_entrance()
	tower_save = TowerRematch.capture(self)

func tower_start_picks(floor_n: int) -> int:
	return TOWER_START_PICKS + mini(maxi(0, floor_n - 1), TOWER_PICKS_MAX)

## (sf181) The tower's fixed order: the first 18 floors meet the bosses easiest first
## (TOWER_FIRST_ROUND), then every further round of 18 is a shuffle of them all, the same for every
## climb (seeded by the round), never the same boss twice in a row.
static func tower_boss(floor_n: int) -> int:
	var f := maxi(1, floor_n)
	var r := (f - 1) / 18
	return int(tower_round(r)[(f - 1) % 18])

static func tower_round(r: int) -> Array:
	if r <= 0: return TOWER_FIRST_ROUND.duplicate()
	var round: Array = []
	for w in range(1, 19): round.append(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * r + 17
	for i in range(round.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = round[i]
		round[i] = round[j]
		round[j] = tmp
	var prev_last: int = int(tower_round(r - 1)[17]) if r == 1 else int(tower_round_last(r - 1))
	if int(round[0]) == prev_last: round.push_back(round.pop_front())
	return round

## The last boss of round r (for the no-repeat rule, without rebuilding the rounds before it twice).
static func tower_round_last(r: int) -> int:
	return int(tower_round(r)[17])

## (sf181) A floor's strength: its boss's HP and hits against the full sector-5 boss.
static func tower_mult_at(floor_n: int, start: float, step: float) -> float:
	if floor_n <= 1: return start
	if floor_n < TOWER_FULL_FLOOR:
		return lerpf(start, 1.0, float(floor_n - 1) / float(TOWER_FULL_FLOOR - 1))
	return pow(1.0 + step, floor_n - TOWER_FULL_FLOOR)

## (sf104) After a defeat in the tower: fly the floor that was lost again, from its start (the same
## boss and the stores the climb had then; sf139: no skills, the tower's starting picks instead).
## False when there is nothing to rematch.
func can_rematch() -> bool:
	return tower and state == "lost" and not tower_save.is_empty()

func rematch_tower() -> bool:
	if not can_rematch(): return false
	var save: Dictionary = tower_save
	var credits := run_credits
	var refight := tower_refight
	# (No supplies are packed for a rematch: the climb's own stores come back.)
	start_game(false, false)
	tower = true
	tower_refight = refight
	TowerRematch.restore(self, save)
	# (sf139, Jim: "Remove all skills gained when player dies and decides to play again") The
	# skills the climb had are gone: the rematch starts with the tower's starting picks, as a new
	# climb does (the floor, its boss and the stores come back).
	build.reset()
	if skills_enabled: build.pending += tower_start_picks(tower_floor)
	hull_hp = max_hull_hp()
	hull_lag = 1.0
	tower_save = save
	run_credits = credits
	stage = TOWER_STAGE
	backdrop.arena = true
	backdrop.world = world
	backdrop.stage = stage
	warm_boss_view()
	elapsed = BOSS_TIME - FINAL_LEAD
	start_entrance()
	return true

## Moves to the next floor's world (drawing it now if it has not been drawn yet).
func tower_pick_world() -> void:
	if tower_next == 0: tower_next = tower_draw()
	world = tower_next
	tower_next = 0
	backdrop.world = world

## The next floor's boss (sf181: the tower's fixed order).
func tower_draw() -> int:
	return tower_boss(tower_floor + 1)

## (Before sf181: the climb's own order, the first round easiest first, then shuffled rounds.)
func tower_draw_old() -> int:
	if tower_order.is_empty():
		var round: Array = []
		if tower_rounds == 0:
			round = TOWER_FIRST_ROUND.duplicate()
		else:
			for w in range(1, WORLDS + 1): round.append(w)
			for i in range(round.size() - 1, 0, -1):
				var j := tower_rng.randi_range(0, i)
				var tmp = round[i]
				round[i] = round[j]
				round[j] = tmp
			if round[0] == tower_last and round.size() > 1:
				round.push_back(round.pop_front())
		tower_rounds += 1
		tower_order = round
	tower_last = int(tower_order.pop_front())
	return tower_last

## How strong this floor's boss is next to a campaign sector-5 boss.
func tower_mult(start: float, step: float) -> float:
	return tower_mult_at(tower_floor, start, step)

func tower_hp_mult() -> float:
	return tower_mult(TOWER_HP_START, TOWER_HP_STEP)

func tower_dmg_mult() -> float:
	return tower_mult(TOWER_DMG_START, TOWER_DMG_STEP)

## ENTER or LAUNCH after a run: a REMATCH of the lost tower floor when there is one (sf104), else
## the same mode again.
func play_again() -> void:
	if rematch_tower(): return
	# (sf139, Jim: "Also in daily") Today's run flown again after a defeat starts afresh: no skills,
	# only today's first pick again (sf140).
	relaunch()

## After a defeat or a win: fly the same mode again (in the tower, a new climb from floor 1).
func relaunch() -> void:
	if convoy != null: start_convoy()
	elif duel: start_laser_wars()
	elif boss_rush: start_boss_rush()
	elif daily: start_daily()
	elif tower and tower_refight: open_tower_page()
	elif tower: start_tower()
	else: start_game()
## The day being flown (e.g. 20261003), and what clearing it paid (0: no reward, already paid today).
var daily_day := 0

## (sf141, Jim: "I want this cleared screen only contain hangar, ad, and daily again"; sf143: "Modify
## all clear screen") Every end screen is bare: its title and line, the AGAIN button, HANGAR (the
## home screen), the ad offer, and after a world the NEXT REGION card; no map, tower, settings,
## hints or hull bar.
func bare_end() -> bool:
	return state in ["won", "lost"] and not paused

## The end screen's AGAIN button (and ENTER): the same mode again, or the tower's rematch.
func again_label() -> String:
	if convoy != null: return "ESCORT AGAIN"
	if duel: return "DUEL AGAIN"
	if boss_rush: return "RUSH AGAIN"
	if daily: return "DAILY AGAIN"
	if can_rematch(): return "REMATCH  /  FLOOR %d" % tower_floor
	if tower and tower_refight: return "BOSS TOWER"
	if tower: return "TOWER AGAIN"
	return "FLY AGAIN"

## Starts today's run: today's world, sector Daily.STAGE, today's seed, and a first pick between
## today's two skills.
## (sf140, Jim: a fresh install "already" had TESLA RING on a fusion day) Today's two skills are no
## longer given: the run opens on a choice of one of them, and nothing else. A retry after a defeat
## (sf139) starts the same way, so no skill carries over from the lost run.
func start_daily() -> void:
	start_game(true, false)
	daily = true
	daily_day = Daily.today()
	daily_reward = 0
	daily_new_best = false
	world = Daily.world(daily_day)
	backdrop.world = world
	rng.seed = Daily.seed_of(daily_day)
	stage = Daily.STAGE - 1
	next_stage()
	if skills_enabled:
		daily_offer = Daily.starter(daily_day)
		build.pending += 1
	hull_hp = max_hull_hp()

## Today's run is cleared: the day's reward the first time, the streak, the best score.
func finish_daily() -> void:
	var day := daily_day
	if profile.daily_last != day:
		profile.daily_streak = Daily.next_streak(profile.daily_last, profile.daily_streak, day)
		profile.daily_last = day
		daily_reward = Daily.reward(profile.daily_streak)
		profile.credits += daily_reward
		run_credits += daily_reward
	if score > profile.daily_best or profile.daily_best_day == 0:
		daily_new_best = score > profile.daily_best
		profile.daily_best = maxi(profile.daily_best, score)
		profile.daily_best_day = day
	profile.save_profile()

## The streak as it stands today (0 once a day has been missed).
func daily_streak() -> int:
	return Daily.live_streak(profile.daily_last, profile.daily_streak, Daily.today())

func daily_cleared_today() -> bool:
	return profile.daily_last == Daily.today()

## --- BOSS RUSH (sf116; the rules are in boss_rush.gd) ---------------------------------------------
## Starts this week's rush: its boss in its final form (the campaign's sector 5: no waves, its
## entrance), no supplies, a full hull, and the week's three shared skill offers before it comes in.
## (`week_override`: another week's rush, for the benchmarks and tests.)
func start_boss_rush(week_override: int = -1) -> void:
	start_game(false, false)
	boss_rush = true
	rush_week = BossRush.this_week() if week_override < 0 else week_override
	rush_offers = BossRush.offers(rush_week)
	rush_offer_i = 0
	rush_time = 0.0
	rush_reward = 0
	rush_new_best = false
	rush_rank = 0
	world = BossRush.world(rush_week)
	backdrop.world = world
	rng.seed = BossRush.seed_of(rush_week)
	stage = BossRush.STAGE - 1
	next_stage()
	if skills_enabled: build.pending = BossRush.PICKS
	hull_hp = max_hull_hp()

## The rush's boss is down: the week's first-kill shards, the best time, the place on the board.
func finish_boss_rush() -> void:
	var tenths := maxi(1, int(round(rush_time * 10.0)))
	rush_reward = 0
	rush_new_best = false
	if profile.rush_paid != rush_week:
		profile.rush_paid = rush_week
		rush_reward = BossRush.REWARD
		profile.credits += rush_reward
		run_credits += rush_reward
	if profile.rush_week != rush_week or profile.rush_best <= 0 or tenths < profile.rush_best:
		rush_new_best = true
		profile.rush_week = rush_week
		profile.rush_best = tenths
	rush_rank = BossRush.rank(rush_week, tenths / 10.0)
	profile.save_profile()

## --- LASER WARS (sf188; the rules are in laser_wars.gd) ---------------------------------------------
## A duel against the rival ship: no supplies, no skills, no waves; the laser is the only weapon.
func start_laser_wars() -> void:
	start_game(false, false)
	duel = true
	# (sf189) The ladder: a named rival near your rating, its CPU as skilled as its rating.
	duel_rating = int(LaserWars.load_record().rating)
	var pick := RandomNumberGenerator.new()
	pick.randomize()
	lw = LaserWars.new(0, LaserWars.pick_rival(duel_rating, pick))
	if autopilot_on: lw.pilot_mind = LaserWars.brain(LaserWars.CPU)
	duel_fire = false
	duel_result = {}
	world = DUEL_WORLD
	backdrop.world = world
	backdrop.stage = 1
	build.pending = 0
	# The touch laser button shows while a laser is aboard: one, for good (the duel's own cooldown
	# gates it).
	laser = 1
	missiles = 0
	shields = 0
	bombs = 0
	ices = 0
	invincible = 0.0
	player = Vector2(lw.me.p)
	# (sf190) Last season's reward, paid as the next duel begins.
	var reward := 0 if autopilot_on else LaserWars.claim_reward()
	if reward > 0:
		profile.credits += reward
		profile.save_profile()
		lw.announce("SEASON REWARD  +%d" % reward, Color("ffd36b"))
		audio.play("duel_round")
	audio.play("duel_tick")

## The last strike: the rating won or lost on the ladder and (sf190) a win's shards (not on the
## autopilot), the end screen.
func finish_duel(won: bool) -> void:
	if autopilot_on: duel_result = {"old": duel_rating, "new": duel_rating, "delta": 0, "rank": LaserWars.rank(duel_rating), "old_rank": LaserWars.rank(duel_rating), "shards": 0, "streak": 0, "flawless": false, "promoted": ""}
	else: duel_result = LaserWars.record(won, lw.foe, won and int(lw.taken) == 0)
	duel_rating = int(duel_result.new)
	var shards_won := int(duel_result.get("shards", 0))
	if shards_won > 0:
		profile.credits += shards_won
		run_credits += shards_won
	state = "won" if won else "lost"
	audio.play("duel_win" if won else "duel_lose")
	profile.save_profile()

## This week's best time (s), or 0.0 if not flown this week.
func rush_best_time() -> float:
	return profile.rush_best / 10.0 if profile.rush_week == BossRush.this_week() and profile.rush_best > 0 else 0.0

const HivePass = preload("res://scripts/hive_pass.gd")
var hive_trial_enabled := OS.has_feature("hive_trial")
var hive_pass := HivePass.new()

func hive_trial() -> bool:
	return hive_trial_enabled and world == 1 and stage == 1 and not (daily or tower or boss_rush or duel or bool(get("preview_sim")))

func approach_end() -> float:
	return hive_pass.boss_at if hive_trial() else BOSS_TIME

func start_convoy() -> void:
	start_game(false, false)
	convoy = Convoy.new()
	world = 14
	backdrop.world = world
	player = Vector2(310, 320)
	ices = 1

func finish_convoy() -> void:
	if convoy == null or state != "playing": return
	state = "won" if convoy.hearts > 0 else "lost"
	if state == "won":
		salvage += 20 + 4 * convoy.hearts
		audio.play("duel_round")
	else:
		audio.play("defeat")
	pay_sector(false)
	profile.save_profile()

func start_game(consume_supplies: bool = true, campaign: bool = true) -> void:
	if convoy != null:
		convoy = null
		world = profile.world
	hive_pass = HivePass.new()
	# (sf188) Out of a duel: the pilot's own world again (the duel flies in DUEL_WORLD's sky).
	if duel:
		duel = false
		lw = null
		world = profile.world
		backdrop.world = world
	# (sf128) The world's level last picked on the star map (a resumed run brings back its own).
	difficulty = profile.level_pick(world)
	# (sf167) The world flown is the pilot's world (a world won moves it on to the next region).
	# (sf181) Not a tower floor's world: the next campaign run flies the pilot's own again.
	if not tower: profile.world = world
	fresh_unlocks.clear()
	next_suggest = {}
	ad_bonus = 0
	ad_shield_used = false
	revive_used = false
	revive_keep = {}
	daily = false
	daily_offer = []
	boss_rush = false
	tower_save = {}
	intro_t = -1.0
	intro_arrived = -1.0
	# (A campaign run flies the world chosen on the map; the tower picks its own.)
	tower_refight = false
	if tower:
		tower = false
		world = profile.world
		backdrop.world = world
		backdrop.arena = false
	if not campaign: profile.save_profile()
	if mobile_controls != null:
		mobile_controls.reset()
	if viewer != null:
		viewer.queue_free()
		viewer = null
	if hangar != null:
		hangar.hide()
	for enemy in enemies:
		enemy.queue_free()
	enemies.clear()
	bullets.clear()
	sparks.clear()
	clear_shot_fx()
	inks.clear()
	core_lanes.clear()
	reset_open_core()
	columns.clear()
	backdrop.world = world
	backdrop.stage = 1
	warm_boss_view()
	player = Vector2(220, 360)
	build.reset()
	gems.clear()
	arcs.clear()
	volley_queue.clear()
	deferred_hits.clear()
	drafting = false
	if draft != null: draft.close()
	hull_hp = max_hull_hp()
	hull_lag = 1.0
	hull_flash = 0.0
	# (sf109) Nothing aboard but what the ARMORY sold: no stock missiles.
	missiles = 0
	stage = 1
	transition = 0
	medium_drought = 0
	last_power = ""
	last_hurt = -99.0
	boss_pickup_timer = 7.0
	laser = 0
	# Campaign launch commits the packed supplies and the sector entry in the same profile save.
	var supplies: Dictionary = profile.consume_items(not campaign) if consume_supplies else {"missile": 0, "laser": 0, "shield": 0, "bomb": 0, "ice": 0}
	missiles += int(supplies.missile)*3
	laser = int(supplies.laser)
	# (sf109) The ARMORY's shield (blocks SHIELD_HITS hits) and blast bomb.
	# (sf127) Carried, to be raised with F or its button.
	shields = 1 if int(supplies.get("shield", 0)) > 0 else 0
	armor_shield = 0
	shield_time = 0.0
	bombs = int(supplies.get("bomb", 0))
	bomb_flash = 0.0
	bomb_throws.clear()
	bomb_blasts.clear()
	ices = int(supplies.get("ice", 0))
	ice_time = 0.0
	shield_flash = 0.0
	shield_impacts.clear()
	shield_break = -1.0
	clones = 0
	stealth = 0
	beams.clear()
	beam_flash = 0
	score = 0
	run_credits = 0
	shards.clear()
	salvage = 0
	sector_hull_lost = 0
	sector_build_stats.clear()
	boss_clock = 0.0
	tally = {}
	elapsed = 0
	barrage = -1.0
	reset_surge()
	shot_timer = 0
	volley_count = 0
	invincible = 1.5
	upgrade = 0
	dash_time = 0.0
	dash_cooldown = 0.0
	halo_timer = 0.0
	wave_timer = 1.5
	wave = 0
	power_dropped = false
	boss_spawned = false
	boss = null
	paused = false
	state = "playing"
	rng.seed = 9402

## The Lantern Trench's darkness on or off (its small viewport is only drawn while it shows).
func set_darkness(on: bool) -> void:
	if darkness.visible == on and dark_view.visible == on: return
	darkness.visible = on
	dark_view.visible = on
	dark_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func update_level(delta: float) -> void:
	if convoy != null:
		convoy.fly(self, delta)
		return
	update_surge(delta)
	# Waves continue under the Warden warning so the screen never empties before it arrives (a
	# surge pauses them).
	if hive_trial():
		if not boss_spawned and elapsed < approach_end(): hive_pass.fly(self)
	elif elapsed < BOSS_TIME - 1.5 and not surge_active():
		wave_timer -= delta
		if wave_timer <= 0:
			wave_timer = maxf(1.5,2.4-stage*0.15)
			var kind := "scout"
			if wave % 3 == 1 and elapsed > 7:
				kind = "jelly"
			elif wave % 3 == 2 and elapsed > 14:
				kind = "sentry"
			spawn(monster(kind), Vector2(1360, 165 + (wave * 113) % 380))
			# Swarms come more often (every 4th wave in sector 1, every other wave from sector 4) and
			# grow and change shape sector by sector.
			if wave % swarm_every() == swarm_every() - 1:
				spawn_swarm(swarm_shape(wave), swarm_size(), clampf(200.0 + float((wave * 67) % 320), 200.0, 520.0))
			wave += 1
	if elapsed >= BOSS_TIME and not boss_spawned and not boss_sector():
		if barrage < 0.0: start_barrage()
		update_barrage(delta)
		return
	if elapsed >= approach_end() and not boss_spawned:
		boss_spawned = true
		# No other monsters appear during boss fights: waves that have not reached the screen yet
		# are called off (power-ups stay).
		for e in enemies.duplicate():
			if e.kind != "power" and e.position.x > 1280: remove_enemy(e)
		boss = spawn("boss", Vector2(1420, 360))


## BOSS FIGHTS autopilot: jump straight to the boss (barrage sectors are skipped). With no waves to
## earn XP, it is given about the picks a normal run would have by then.
func skip_to_boss() -> void:
	if convoy != null: return
	if boss_spawned or elapsed >= BOSS_TIME - 0.1: return
	if not boss_sector():
		next_stage()
		return
	for e in enemies.duplicate():
		if e.kind != "power": remove_enemy(e)
	bullets.clear()
	elapsed = BOSS_TIME - 0.05
	if skills_enabled: build.pending += maxi(0, 3 * stage - 1 - build.picks_taken() - build.pending)

## Does this sector end with a boss (1, 3, 5) or a barrage (2, 4)?
func boss_sector() -> bool:
	return tower or stage % 2 == 1

## --- THE FINAL SECTOR (sf99) ----------------------------------------------------------------------
## Jim: "Make campaign sector 5 a dedicated final-boss encounter." A campaign's sector 5 has no
## approach, no waves and no surge: after sector 4's results and skill pick, the final boss comes in
## FINAL_LEAD seconds after the sector starts (its 3D view, warmed as the sector began, renders a
## few frames first), makes its usual entrance and the fight begins. Everything carries over as
## between any two sectors (skills, fusions, hull and its sector repair, missiles, lasers). The
## boss is its usual final form with its usual health, attacks and guaranteed first super attack.
## Sectors 1–4, the Boss Tower and the daily run are unchanged.
## The boss comes in FINAL_LEAD s after the sector starts (its 3D view was warmed during sector
## 4's results). Its entrance plays as always for FINAL_RUSH_AFTER s, then FINAL_RUSH times as fast
## until it is in place, so every final boss is fighting 2–3 s after the sector starts (entrances
## ran 1.5–4.6 s); its attacks and its super attack's clock start from its arrival, as always.
## (sf102) Now FinalIntro.LEAD (1.4 s): the build-up before it shows (see final_intro.gd).
const FINAL_LEAD := FinalIntro.LEAD

func final_sector() -> bool:
	return stage == 5 and not tower and not daily
var surge_done := false
var surge_timer := 0.0
var surge_wave := 0
## Fodder bursting in the closing sweep: [monster, seconds until it bursts].
var surge_pops: Array = []

func reset_surge() -> void:
	surge = -1.0
	surge_done = false
	surge_timer = 0.0
	surge_wave = 0
	surge_spawned = 0
	surge_downed = 0
	surge_elites_sent = 0
	surge_elites_down = 0
	surge_pops.clear()

func surge_active() -> bool:
	return surge >= 0.0 and not surge_done

func surge_elites() -> int:
	return T.SURGE_ELITES[clampi(stage, 1, 5) - 1]

## When the surge's `i`-th elite comes (s into it): the first a third of the way in (so the stream
## has built up first), the last by two thirds.
func surge_duration() -> float:
	return HivePass.SWARM_SECONDS if hive_trial() else T.SURGE_TIME

func surge_elite_at(i: int) -> float:
	return surge_duration() * (T.SURGE_ELITE_FROM + (T.SURGE_ELITE_TO - T.SURGE_ELITE_FROM) * i / maxf(1.0, surge_elites() - 1.0))

func update_surge(delta: float) -> void:
	if not surge_pops.is_empty(): update_surge_pops(delta)
	if surge_done or tower or final_sector(): return
	if surge < 0.0:
		var start := HivePass.SWARM_ENTRY if hive_trial() else T.SURGE_START
		if elapsed >= start and elapsed < start + surge_duration() and not boss_spawned: surge = 0.0
		else: return
	surge += delta
	if surge >= surge_duration():
		# Time is up: the stream stops; any elites left drift on (they stop holding their ground).
		surge_done = true
		return
	# The fodder: formations at a fixed rate, whatever is left on screen (up to a cap).
	surge_timer -= delta
	if surge_timer <= 0.0:
		var count := 4 + stage
		surge_timer = float(count) / T.SURGE_RATE[clampi(stage, 1, 5) - 1]
		var y := clampf(185.0 + float((surge_wave * 131) % 370), 185.0, 560.0)
		for at in swarm_points(SWARM_SHAPES[surge_wave % SWARM_SHAPES.size()], count, y):
			if enemies.size() >= T.SURGE_CAP: break
			var e := spawn(monster("scout"), at)
			e.fragile = true
			e.hp = 1
			e.max_hp = 1
			e.cooldown = 999.0
			e.radius = 18.0
			e.scale = Vector2.ONE * T.SURGE_SCALE
			# Some spit one aimed shot once well on screen: a crowd left standing fights back.
			if surge_spawned % T.SURGE_SPIT_EVERY[clampi(stage, 1, 5) - 1] == 0: e.spit = 0.5 + 0.15 * (surge_spawned % 5)
			surge_spawned += 1
		surge_wave += 1
	# The elites.
	if surge_elites_sent < surge_elites() and surge >= surge_elite_at(surge_elites_sent):
		var at2 := Vector2(1380.0, [250.0, 470.0, 360.0][surge_elites_sent % 3])
		var el := spawn("sentry" if hive_trial() else monster("jelly"), Vector2(1310, 360) if hive_trial() else at2)
		el.elite = true
		el.hp = int(round(el.hp * (3.0 if hive_trial() else T.SURGE_ELITE_HP)))
		el.max_hp = el.hp
		el.scale = Vector2.ONE * 1.3
		surge_elites_sent += 1

## An elite is down: when the last one falls, the surge breaks and its fodder bursts in a sweep.
func surge_elite_down(e: Node2D) -> void:
	surge_elites_down += 1
	if not surge_active() or surge_elites_down < surge_elites() or surge_elites_sent < surge_elites(): return
	surge_done = true
	fusion_rings.append({"p": e.position, "t": 0.0, "kind": "clear"})
	for f in enemies.duplicate():
		if not is_instance_valid(f) or not f.fragile: continue
		if f.on_screen(): surge_pops.append([f, 0.05 + absf(f.position.x - e.position.x) / 1600.0])
		else: remove_enemy(f)

## The closing sweep: each bursts as the wave reaches it (its rewards as if shot).
func update_surge_pops(delta: float) -> void:
	for i in range(surge_pops.size() - 1, -1, -1):
		surge_pops[i][1] -= delta
		if surge_pops[i][1] > 0.0: continue
		var f = surge_pops[i][0]
		surge_pops.remove_at(i)
		if not is_instance_valid(f) or f.hp <= 0: continue
		# (One that has drifted back out of play is just gone, sf97.)
		if f.on_screen(): deferred_hits.append([f, 99])
		else: remove_enemy(f)

## The barrage (sf83): a swarm with a bar like a boss's (see BARRAGE_QUOTA).
func start_barrage() -> void:
	barrage = 0.0
	barrage_timer = 0.4
	barrage_medium = 1.6
	barrage_wave = 0
	barrage_points = 0
	barrage_goal = BARRAGE_QUOTA[clampi(stage, 1, 5) - 1]
	barrage_pool = barrage_guests()
	barrage_lag = 1.0
	audio.play("alarm")

## How much of the swarm's bar is left (1 → 0).
func barrage_left() -> float:
	return clampf(1.0 - float(barrage_points) / barrage_goal, 0.0, 1.0)

## 0, 1 or 2: it grows fiercer as its bar passes two thirds and one third.
func barrage_phase() -> int:
	var left := barrage_left()
	return 0 if left > 2.0 / 3.0 else (1 if left > 1.0 / 3.0 else 2)

## Monsters it keeps on screen at once.
func barrage_crowd() -> int:
	return BARRAGE_CROWD[barrage_phase()] + (BARRAGE_MORE if stage >= 4 else 0)

## A kill takes points off the bar: 1 for a small monster, 3 for a medium one.
func barrage_kill(e: Node2D) -> void:
	if barrage < 0.0 or boss_spawned or e.kind == "power" or e.kind == "boss": return
	barrage_points += 3 if e.kind in MEDIUM_KINDS else 1

## (sf86) The other worlds on this world's planet, from the star map's regions, that have monsters
## (WORLD_MONSTERS): their monsters join this world's swarm. Each planet has ten regions and two of
## them are worlds so far. A world put in another region joins its neighbours' swarms (and they
## join its) with no change here.
func barrage_guests(w: int = -1) -> Array[int]:
	if w < 0: w = world
	var guests: Array[int] = []
	for planet in StarMapData.PLANETS:
		var worlds: Array = planet.regions.map(func(r): return int(r.world))
		if not worlds.has(w): continue
		for other in worlds:
			if other > 0 and other != w and WORLD_MONSTERS.has(other) and not guests.has(other): guests.append(other)
	return guests

## The first of them (the one other world each planet has so far).
func sister_world() -> int:
	var guests := barrage_guests()
	return guests[0] if not guests.is_empty() else world

## Which world a barrage's next swarm or medium monster comes from: this world's own at first; from a
## third of the way through, every other one is from the planet's other worlds, taking turns.
var barrage_pool: Array[int] = []
func barrage_world(index: int) -> int:
	if barrage_phase() == 0 or index % 2 == 0 or barrage_pool.is_empty(): return world
	return barrage_pool[(index / 2) % barrage_pool.size()]

func update_barrage(delta: float) -> void:
	barrage += delta
	if barrage_points >= barrage_goal:
		break_swarm()
		return
	if barrage < BARRAGE_CAP:
		var phase := barrage_phase()
		var crowd := 0
		var mediums := 0
		for e in enemies:
			if not is_instance_valid(e) or e.kind == "power" or e.kind == "boss": continue
			crowd += 1
			if e.kind in MEDIUM_KINDS: mediums += 1
		barrage_timer -= delta
		if barrage_timer <= 0.0 and crowd < barrage_crowd():
			barrage_timer = BARRAGE_GAP[phase] - 0.04 * (stage - 2)
			var y := clampf(190.0 + float((barrage_wave * 97) % 360), 190.0, 540.0)
			var count: int = mini(swarm_size() + 2 + phase, barrage_crowd() + 4 - crowd)
			spawn_swarm(SWARM_SHAPES[barrage_wave % SWARM_SHAPES.size()], count, y, monster_of(barrage_world(barrage_wave), "scout"))
			barrage_wave += 1
		barrage_medium -= delta
		if barrage_medium <= 0.0 and mediums < BARRAGE_MEDIUMS[phase] and enemies.size() < 40:
			barrage_medium = 2.6 - 0.6 * phase
			var n := barrage_wave + int(barrage * 3.0)
			var role := "jelly" if n % 2 == 0 else "sentry"
			spawn(monster_of(barrage_world(n / 2), role), Vector2(1360, 170.0 + float((barrage_wave * 151) % 400)))
		return
	var left := enemies.filter(func(e): return is_instance_valid(e) and e.kind != "power" and e.position.x < 1300.0)
	if left.is_empty() or barrage > BARRAGE_CAP + 8.0:
		clear_barrage()

## The bar is empty: the rest of the swarm bursts (each leaving its XP), and the sector is clear.
func break_swarm() -> void:
	for e in enemies.duplicate():
		if not is_instance_valid(e) or e.kind == "power" or e.kind == "boss": continue
		if e.on_screen():
			drop_gem(e.position, T.XP_MEDIUM if e.kind in MEDIUM_KINDS else T.XP_SMALL)
			burst(e.position, Color("7af0cf"), 8)
		remove_enemy(e)
	clear_barrage()

func clear_barrage() -> void:
	barrage = -1.0
	score += 1500
	audio.play("victory")
	burst(player, Color("7af0cf"), 24)
	drop_shard(Vector2(640, 360), T.SHARDS_SWARM_CLEAR)
	pay_sector(true)
	# Surviving the barrage is worth the same skill pick as a boss (and a repair with the Repair Drone).
	build.add_boss_pick()
	# (sf99) Sector 5's boss comes straight in: warm its 3D view now, during the results.
	if stage == 4 and not tower and not daily: warm_boss_view(0, 5)
	if build.has("repair"): repair(build.drone_repair())
	for g in gems: build.add_xp(int(g.value))
	gems.clear()
	state = "transition"
	transition = 3.0
	enter_results()
	profile.save_profile()

## A swarm comes with every Nth wave.
func swarm_every() -> int:
	return [4, 3, 3, 3, 2][clampi(stage, 1, 5) - 1]

## Swarm members per formation: 3 in sector 1 up to 7 in sector 5.
func swarm_size() -> int:
	return 2 + stage

## Formations available this sector, cycled swarm by swarm.
func swarm_shape(index: int) -> String:
	var open: int = mini(SWARM_SHAPES.size(), stage + 1)
	return SWARM_SHAPES[(index / 2) % open]

## Positions for a swarm formation, starting just off the right edge.
func swarm_points(shape: String, count: int, center_y: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in range(count):
		var at := Vector2(1360.0 + i * 55.0, center_y + i * 30.0 - count * 15.0)
		match shape:
			"vee":
				var rank: int = (i + 1) / 2
				at = Vector2(1360.0 + rank * 52.0, center_y + (rank * 40.0 if i % 2 == 1 else -rank * 40.0))
			"column":
				# Two staggered columns with gaps to fly through.
				var row: int = i / 2
				at = Vector2(1360.0 + (i % 2) * 70.0, center_y + (row - (count / 2 - 1) * 0.5) * 62.0 + (i % 2) * 31.0)
			"snake":
				at = Vector2(1360.0 + i * 50.0, center_y + sin(i * 0.9) * 70.0)
			"ring":
				var turn: float = TAU * i / count
				at = Vector2(1440.0, center_y) + Vector2(cos(turn), sin(turn)) * (60.0 + count * 4.0)
			"pincer":
				# Two jaws from the top and bottom, leaving the middle open.
				var step: int = i / 2
				at = Vector2(1360.0 + step * 58.0, (175.0 + step * 26.0) if i % 2 == 0 else (585.0 - step * 26.0))
		at.y = clampf(at.y, 150.0, 600.0)
		points.append(at)
	return points

func spawn_swarm(shape: String, count: int, center_y: float, kind: String = "") -> void:
	if kind.is_empty(): kind = monster("scout")
	var index := 0
	for at in swarm_points(shape, count, center_y):
		if enemies.size() < 32:
			var e := spawn(kind, at)
			# In a barrage, some of the swarm spit an aimed shot once they are well on screen
			# (every third, every other, then all of them as it grows fiercer), one after another.
			if barrage >= 0.0 and index % (3 - barrage_phase()) == 0: e.spit = 0.25 + 0.22 * index
		index += 1

## Monsters fire a little faster every sector (1.0× in sector 1, 1.2× in sector 5).
func heat() -> float:
	return 1.0 + 0.05 * (stage - 1)

func monster(role: String) -> String:
	return monster_of(world, role)

## (sf86) Each world's monsters by role: a small one ("scout") and two medium ones ("jelly",
## "sentry"). A table, so a new region's world needs one line here. Its monsters also need their
## HP in spawn(), MEDIUM_KINDS for the medium ones, a behaviour in update_enemies() and a look in
## entity.gd (tests/swarm.gd checks the table against these). They then join the swarms of every
## other world on their planet (barrage_guests) on their own.
const WORLD_MONSTERS := {
	1: {"scout": "scout", "jelly": "jelly", "sentry": "sentry"},
	2: {"scout": "nibbler", "jelly": "angler", "sentry": "urchin"},
	3: {"scout": "moth", "jelly": "ray", "sentry": "geode"},
	4: {"scout": "drone", "jelly": "saw", "sentry": "turret"},
	5: {"scout": "grub", "jelly": "weaver", "sentry": "sporepod"},
	6: {"scout": "mite", "jelly": "prism", "sentry": "relay"},
	7: {"scout": "cinder", "jelly": "slag", "sentry": "totem"},
	8: {"scout": "flurry", "jelly": "wisp", "sentry": "sentinel"},
	9: {"scout": "viper", "jelly": "nautilus", "sentry": "isopod"},
	10: {"scout": "emberling", "jelly": "kite", "sentry": "drake"},
	11: {"scout": "hornet", "jelly": "flak", "sentry": "strider"},
	12: {"scout": "owl", "jelly": "hailcloud", "sentry": "boar"},
	13: {"scout": "dartfly", "jelly": "puffbloom", "sentry": "pitcher"},
	14: {"scout": "shrimp", "jelly": "seamine", "sentry": "cannoncrab"},
	15: {"scout": "glassfly", "jelly": "chimebell", "sentry": "geodesnail"},
	16: {"scout": "sparkdrone", "jelly": "teslabuoy", "sentry": "magcrawler"},
	17: {"scout": "snowfinch", "jelly": "pinewisp", "sentry": "rimetortoise"},
	18: {"scout": "flamescarab", "jelly": "lampwisp", "sentry": "kilnbeast"},
}
func monster_of(w: int, role: String) -> String:
	var table: Dictionary = WORLD_MONSTERS.get(w, WORLD_MONSTERS[1])
	return table.get(role, role)

func spawn(kind: String, at: Vector2) -> Node2D:
	var e := Entity.new()
	e.kind = kind
	e.position = at
	e.base_y = at.y
	e.hp = {"scout": 2, "jelly": 5, "sentry": 5, "power": 1, "boss": 100, "nibbler": 1, "urchin": 2, "angler": 8,"moth": 2, "ray": 6, "geode": 8, "drone": 2, "saw": 6, "turret": 8, "bristleback": 5, "grub": 2, "weaver": 6, "sporepod": 8, "mite": 2, "prism": 6, "relay": 8, "cinder": 2, "slag": 6, "totem": 8, "flurry": 2, "wisp": 6, "sentinel": 8, "viper": 2, "nautilus": 6, "isopod": 8, "emberling": 2, "kite": 6, "drake": 8, "hornet": 2, "flak": 6, "strider": 8, "owl": 2, "hailcloud": 6, "boar": 8, "dartfly": 2, "puffbloom": 6, "pitcher": 8, "shrimp": 2, "seamine": 7, "cannoncrab": 8, "glassfly": 2, "chimebell": 7, "geodesnail": 8, "sparkdrone": 2, "teslabuoy": 7, "magcrawler": 8, "snowfinch": 2, "pinewisp": 7, "rimetortoise": 8, "flamescarab": 2, "lampwisp": 7, "kilnbeast": 8}[kind]
	if kind == "boss": e.hp = [100+40*(stage-1), 90+35*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1) if stage < 5 else VEILWING_HP, 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1), 100+30*(stage-1)][world-1]
	# Skills make the ship much stronger during a run, so later sectors' monsters and bosses are
	# tougher to match.
	if kind == "boss": e.hp = int(e.hp * BOSS_HP_MULT[clampi(stage, 1, 5) - 1] * WORLD_BOSS_HP[world - 1] * (tower_hp_mult() if tower else 1.0) * float(LEVEL_BOSS_HP[run_level() - 1]))
	elif kind != "power": e.hp = maxi(e.hp, int(round(e.hp * MONSTER_HP_MULT[clampi(stage, 1, 5) - 1])))
	e.max_hp = e.hp
	e.stage = stage
	e.radius = 79.0 if kind == "boss" else 24.0
	e.cooldown = 2.8 if kind == "boss" else 1.8
	e.z_index = -1
	if kind == "boss" and world == 6:
		# The Mirror Swarm streams in and assembles its face at its spot.
		e.species = "mirror"
		e.mirror = MirrorRig.new()
		e.mirror.configure(stage)
		e.position = Vector2(e.resting_x(), 370)
		e.radius = 60.0
	elif kind == "boss" and world == 14:
		# (sf118) Keelsaw swims out of a breaking wreck.
		e.species = "crab"
		e.crab = KeelsawRig.new()
		e.crab.configure(stage)
		e.position = KeelsawRig.BASE
		e.radius = 60.0
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 15:
		# (sf120) The Cantor leaps in from the right and lands on the bank.
		e.species = "cantor"
		e.cantor = CantorRig.new()
		e.cantor.configure(stage)
		e.position = Vector2(e.resting_x(), 606)
		e.radius = 60.0
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 16:
		# (sf126) The Kilnray glides in from the right and hovers over the yard.
		e.species = "kilnray"
		e.kilnray = KilnrayRig.new()
		e.kilnray.configure(stage)
		e.position = Vector2(e.resting_x(), 360)
		e.radius = 60.0
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 18:
		# (sf130) The Pyre Djinn's lamp drifts in on the molten glass and it rises from the smoke.
		e.species = "djinn"
		e.djinn = DjinnRig.new()
		e.djinn.configure(stage)
		e.position = Vector2(e.resting_x(), 318)
		e.radius = 60.0
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 17:
		# (sf129) The Glacial Strix glides in from the right and lands on its branch.
		e.species = "strix"
		e.strix = StrixRig.new()
		e.strix.configure(stage)
		e.position = Vector2(e.resting_x(), 330)
		e.radius = 60.0
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 13:
		# (sf105) The Thornmantis flies in and lands on its spot.
		e.species = "mantis"
		e.mantis = MantisRig.new()
		e.mantis.configure(stage)
		e.position = Vector2(e.resting_x(), 606)
		e.radius = 60.0
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 12:
		# Rimetusk walks in from the right: its entity sits at the centre (it charges anywhere).
		e.species = "mammoth"
		e.mammoth = MammothRig.new()
		e.mammoth.configure(stage)
		e.position = Vector2(640, 360)
		e.radius = 60.0
		# It is rendered in 3D (a small 3D world of its own, shown over the playfield).
		# (The warm view parked at the start of the sector, if there is one.)
		e.view3d = Mammoth3D.take("mammoth")
		if e.view3d == null: e.view3d = Mammoth3D.new()
		e.add_child(e.view3d)
	elif kind == "boss" and world == 11:
		# The Colossus strides in from the right: its entity sits at the centre (it leaps anywhere).
		e.species = "colossus"
		e.colossus = ColossusRig.new()
		e.colossus.configure(stage)
		e.colossus.set_knees(e.max_hp)
		e.position = Vector2(640, 360)
		e.radius = 60.0
		# It is rendered in 3D (a small 3D world of its own, shown over the playfield).
		# (The warm view parked at the start of the sector, if there is one.)
		e.view3d = Colossus3D.take("colossus")
		if e.view3d == null: e.view3d = Colossus3D.new()
		e.add_child(e.view3d)
	elif kind == "boss" and world == 10:
		# The Phoenix flies over the whole screen: its entity sits at the centre and it comes in
		# as a comet from the upper right.
		e.species = "phoenix"
		e.phoenix = PhoenixRig.new()
		e.phoenix.configure(stage)
		e.position = Vector2(640, 360)
		e.radius = 60.0
		e.phoenix_art = PhoenixArt.new()
		e.add_child(e.phoenix_art)
	elif kind == "boss" and world == 9:
		# The Leviathan roams the whole screen: its entity sits at the centre and it swims in
		# from the deep.
		e.species = "leviathan"
		e.leviathan = LeviathanRig.new()
		e.leviathan.configure(stage)
		e.lev_warnings = LeviathanRig.WarningLayer.new()
		e.lev_warnings.z_index = 1
		e.add_child(e.lev_warnings)
		e.position = Vector2(640, 360)
		e.radius = 60.0
		e.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 8:
		# Grimfrost's snowballs roll in and stack up where it stands.
		e.species = "snowman"
		e.snowman = SnowmanRig.new()
		e.snowman.configure(stage)
		e.position = Vector2(e.resting_x(), 648)
		e.radius = 60.0
		# Its painted snow squashes and turns smoothly.
		e.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif kind == "boss" and world == 7:
		# The Golem rises from the rubble where it stands.
		e.species = "golem"
		e.golem = GolemRig.new()
		e.golem.configure(stage)
		e.position = Vector2(e.resting_x(), 500)
		e.radius = 60.0
	elif kind == "boss" and world == 5:
		if stage >= 5:
			# Sector 5: the Veilwing opens its eyes in the dark.
			e.species = "veilwing"
			e.veilwing = VeilwingRig.new()
		else:
			# Sectors 1–4: the Chrysalis drops from the roof on its strands.
			e.species = "chrysalis"
			e.chrysalis = ChrysalisRig.new()
			e.chrysalis.configure(stage)
		# The painted tendrils and legs repeat their ringed texture along their length.
		e.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		e.position = Vector2(e.resting_x(), 350)
		e.radius = 60.0
	elif kind == "boss" and world == 4:
		e.species = "harvester"
		e.harvester = HarvesterRig.new()
		e.harvester.configure(stage)
		# It lands from above on its thrusters; the entity sits at its hover spot.
		e.position = Vector2(e.resting_x(), 270)
		e.radius = 60.0
	elif kind == "boss" and world == 3:
		# The Orrery assembles itself where it floats.
		e.species = "orrery"
		e.orrery = OrreryRig.new()
		e.orrery.configure(stage)
		e.position = Vector2(e.resting_x(), 360)
		e.radius = 60.0
		e.cooldown = 2.0
	elif kind == "boss" and world == 2:
		e.species = "bloat"
		e.bloat = BloatRig.new()
		e.bloat.configure(stage)
		e.cooldown = 1.6
		# Start just past the right edge so the whole fish swims into view (harmlessly).
		e.position.x = 1280.0 + e.bloat.CENTER.x * e.bloat.size() + 40.0
	elif kind == "boss":
		e.tentacles = TentacleAttack.new()
		e.tentacles.configure(stage)
		e.radius *= e.tentacles.body_size()
		e.position.x = maxf(e.position.x,e.resting_x())
	elif kind == "nibbler":
		e.radius = 18.0
		e.age = fposmod(at.y*0.021, TAU)
	elif kind == "urchin":
		e.radius = 22.0
		e.velocity = Vector2(-80.0 * DRIFT, 0)
	elif kind == "grub":
		e.radius = 16.0
	elif kind == "owl":
		e.radius = 17.0
	elif kind == "dartfly":
		e.radius = 16.0
	elif kind == "puffbloom":
		e.radius = 28.0
		e.cooldown = 1.2
	elif kind == "shrimp":
		e.radius = 15.0
	elif kind == "seamine":
		e.radius = 24.0
		e.cooldown = 1.2
	elif kind == "glassfly":
		e.radius = 15.0
	elif kind == "chimebell":
		e.radius = 24.0
		e.cooldown = 1.2
	elif kind == "sparkdrone":
		e.radius = 15.0
	elif kind == "teslabuoy":
		e.radius = 24.0
		e.cooldown = 1.2
	elif kind == "flamescarab":
		e.radius = 15.0
	elif kind == "lampwisp":
		e.radius = 22.0
		e.cooldown = 1.2
	elif kind == "kilnbeast":
		# Kiln beasts plod along the glass crust (they pass with the scenery).
		e.radius = 24.0
		e.cooldown = 1.0
		e.base_y = 584.0
		e.position.y = 584.0
	elif kind == "snowfinch":
		e.radius = 15.0
	elif kind == "pinewisp":
		e.radius = 24.0
		e.cooldown = 1.2
	elif kind == "rimetortoise":
		# Rime tortoises plod along the snow (they pass with the scenery).
		e.radius = 24.0
		e.cooldown = 1.0
		e.base_y = 584.0
		e.position.y = 584.0
	elif kind == "magcrawler":
		# Magnet crawlers trundle along the deck (they pass with the scenery).
		e.radius = 24.0
		e.cooldown = 1.0
		e.base_y = 584.0
		e.position.y = 584.0
	elif kind == "geodesnail":
		# Geode snails creep along the bank (they pass with the scenery).
		e.radius = 24.0
		e.cooldown = 1.0
		e.base_y = 584.0
		e.position.y = 584.0
	elif kind == "cannoncrab":
		# Cannon crabs scuttle along the sand (they pass with the scenery).
		e.radius = 24.0
		e.cooldown = 1.0
		e.base_y = 584.0
		e.position.y = 584.0
	elif kind == "pitcher":
		# Pitcher plants grow on the ground (they pass with the scenery).
		e.radius = 26.0
		e.cooldown = 1.0
		e.base_y = 580.0
		e.position.y = 580.0
	elif kind == "hailcloud":
		e.radius = 30.0
		e.cooldown = 1.4
	elif kind == "boar":
		# Tusk boars run along the ground.
		e.radius = 28.0
		e.cooldown = 1.2
		e.base_y = 592.0
		e.position.y = 592.0
	elif kind == "emberling":
		e.radius = 23.0
	elif kind == "mite" or kind == "cinder" or kind == "flurry" or kind == "viper" or kind == "hornet":
		e.radius = 16.0
	elif kind == "flak":
		e.radius = 28.0
		e.cooldown = 1.6
	elif kind == "strider":
		# Striders walk along the ground.
		e.radius = 26.0
		e.cooldown = 1.4
		e.base_y = 590.0
		e.position.y = 590.0
	elif kind == "kite":
		e.radius = 42.0
		e.cooldown = 1.4
	elif kind == "drake":
		e.radius = 56.0
		e.cooldown = 1.6
	elif kind == "nautilus":
		e.radius = 30.0
		e.cooldown = 1.2
	elif kind == "isopod":
		e.radius = 30.0
		e.cooldown = 1.6
	elif kind == "wisp":
		e.radius = 30.0
		e.cooldown = 0.9
	elif kind == "sentinel":
		e.radius = 30.0
		e.cooldown = 1.4
	elif kind == "prism":
		e.radius = 28.0
		e.cooldown = 1.2
	elif kind == "relay":
		e.radius = 30.0
		e.cooldown = 1.4
	elif kind == "slag":
		e.radius = 30.0
		e.cooldown = 0.8
	elif kind == "totem":
		e.radius = 30.0
		e.cooldown = 1.4
	elif kind == "weaver":
		e.radius = 26.0
		e.cooldown = 1.2
	elif kind == "sporepod":
		e.radius = 30.0
		e.cooldown = 1.4
		# Pods hang from the ceiling on a thread.
		e.position.y = clampf(at.y, 190.0, 420.0)
		e.base_y = e.position.y
	elif kind == "saw":
		e.radius = 30.0
		e.velocity = Vector2(-150.0, 0)
	elif kind == "bristleback":
		e.gunner = preload("res://scripts/convoy_gunner.gd").new()
		e.radius = 45.0
	elif kind == "turret":
		e.radius = 30.0
		e.cooldown = 1.6
	elif kind == "jelly":
		e.radius = 44.0
		# Stagger pulses so a group never squeezes in unison.
		e.age = fposmod(at.y*0.013, 1.6)
	add_child(e)
	enemies.append(e)
	return e

## A boss drawn in 3D compiles its shaders and uploads its meshes the first time it is drawn,
## which stalled its entrance for a few tenths of a second: it is drawn once, out of sight, as
## the run starts instead.
## (for_world: the world whose boss to warm, this world's by default. The rig is set up for this
## sector, so a final form's parts are warmed too.)
func warm_boss_view(for_world: int = 0, for_stage: int = 0) -> void:
	var sector := clampi(for_stage if for_stage > 0 else stage, 1, 5)
	match for_world if for_world > 0 else world:
		12:
			var mm := MammothRig.new()
			mm.configure(sector)
			mm.pose_in_view()
			Mammoth3D.warm_up(self, Mammoth3D.new(), mm, "mammoth")
		11:
			var co := ColossusRig.new()
			co.configure(sector)
			co.pose_in_view()
			Colossus3D.warm_up(self, Colossus3D.new(), co, "colossus")

## --- REPAIR DROPS (sf109; the numbers are in tuning.gd) ---------------------------------------------
## Jim: "Drop the powerups totally, only hp remains and it is very rare to drop". A medium kill may
## drop a repair capsule while the hull is not full (REPAIR_DROP_BOSS / REPAIR_DROP_SWARM a kill:
## about one a sector). Elites drop shards only. The older power-up roll below is kept for reference
## and its tests, and nothing calls it in a run any more.
## (Tests set force_drops for a repair capsule on every medium kill.)
var force_drops := false
func medium_drop(at: Vector2) -> void:
	if not force_drops:
		if hull_hp >= max_hull_hp(): return
		if rng.randf() >= (T.REPAIR_DROP_BOSS if boss_sector() else T.REPAIR_DROP_SWARM): return
	last_power = "health"
	var pickup := spawn("power", Vector2(clampf(at.x, 80, 1200), clampf(at.y, 160, 620)))
	pickup.power_type = "health"

## The weights for the next power-up, after the adjustments (normalised to add up to 1; empty
## if nothing is eligible).
## (`base` replaces tuning.gd's POWER_WEIGHTS, for tests.)
func power_weights(base: Dictionary = {}) -> Dictionary:
	var w: Dictionary = (T.POWER_WEIGHTS if base.is_empty() else base).duplicate()
	for k in T.POWER_WEIGHTS:
		if not w.has(k): w[k] = 0.0
	# Repair: by the hull's health ratio (hull points or HP alike).
	var ratio := hull_fraction()
	if ratio < T.REPAIR_LOW: w.health *= T.REPAIR_LOW_MULT
	elif hull_hp >= max_hull_hp(): w.health = 0.0
	else: w.health *= lerpf(1.0, T.REPAIR_FULL_MULT, (ratio - T.REPAIR_LOW) / (1.0 - T.REPAIR_LOW))
	# Ammunition at capacity rerolls.
	if missiles >= T.MISSILE_CAP: w.missile = 0.0
	if laser >= MAX_LASERS: w.laser = 0.0
	# A full-duration buff cannot benefit from another pickup.
	if upgrade >= T.DURATION_CAP.twin: w.twin = 0.0
	if stealth >= T.DURATION_CAP.stealth: w.stealth = 0.0
	if clones >= T.DURATION_CAP.clone: w.clone = 0.0
	# The same temporary effect twice running is less likely.
	if last_power in T.TEMPORARY and w.has(last_power): w[last_power] *= T.REPEAT_TEMP_MULT
	var total := 0.0
	for k in w: total += maxf(0.0, float(w[k]))
	var out := {}
	if total <= 0.0: return out
	for k in w:
		if w[k] > 0.0: out[k] = float(w[k]) / total
	return out

## Which power-up to drop: a weighted roll ("" if none is eligible).
func roll_power(base: Dictionary = {}) -> String:
	var w := power_weights(base)
	if w.is_empty(): return ""
	var r := rng.randf()
	var pick := ""
	for k in w:
		pick = k
		r -= float(w[k])
		if r <= 0.0: break
	return pick

func drop_power(at: Vector2, base: Dictionary = {}) -> void:
	var kind := roll_power(base)
	if kind == "":
		# Nothing eligible: shards instead.
		drop_shard(at, T.FALLBACK_SHARDS)
		return
	last_power = kind
	var pickup := spawn("power", Vector2(clampf(at.x, 80, 1200), clampf(at.y, 160, 620)))
	pickup.power_type = kind

func drop_shard(at: Vector2, amount: float) -> void:
	# Merged pickups: no coin to chase, the kill's shards go straight into the sector's tally
	# (a glint of gold marks it).
	# (sf131) Shards in fractions (a small kill is one; swarm kills pay a share, a swarm sector is
	# hundreds of kills): whole shards go into the tally as they add up.
	salvage_frac += amount * (T.SWARM_SHARD_MULT if barrage >= 0.0 else 1.0)
	var value := int(salvage_frac + 0.0001)
	salvage_frac -= value
	salvage += value
	if at.x > -100.0:
		# (Not from rng, so the glint never changes what the game rolls next.)
		for i in range(3):
			if sparks.size() >= 150: break
			sparks.append({"p": at, "v": Vector2.from_angle(i * TAU / 3.0 + at.x * 0.37) * 80.0, "life": 0.45, "color": Color("f3d27a")})

## Pays the sector's salvage tally (the boss's reward is in it): +50% for taking no hull damage,
## +25% for killing the boss within FAST_BOSS seconds. Then the tally starts again.
func pay_sector(bonuses: bool) -> void:
	credits_before_pay = profile.credits
	save_frame_stats("cleared" if bonuses else ("lost" if hull_hp <= 0 else "quit"))
	var base := salvage
	var no_hit := base / 2 if bonuses and sector_hull_lost == 0 else 0
	var fast := base / 4 if bonuses and boss_clock > 0.0 and boss_clock <= FAST_BOSS else 0
	var before := run_credits
	bank_shards(base + no_hit + fast)
	tally = {"salvage": base, "no_hit": no_hit, "fast": fast, "total": run_credits - before}
	tally.merge(sector_build_stats)
	salvage = 0

func bank_shards(value: int) -> void:
	value = int(round(value * build.shard_mult() * (1.15 if profile.equipment.utility == "salvage" else 1.0) * float(LEVEL_SHARDS[run_level() - 1])))
	# (sf181) Everything a tower re-fight earns is halved.
	if tower and tower_refight: value = int(round(value * TOWER_REFIGHT_PAY))
	profile.credits += value # Preserve existing pilot saves and upgrade prices.
	run_credits += value

func update_shards(delta: float) -> void:
	for i in range(shards.size()-1,-1,-1):
		var shard: Dictionary = shards[i]
		var previous: Vector2 = shard.p
		shard.age += delta
		if previous.distance_to(player) < 170 * build.magnet_mult():
			shard.p = previous.move_toward(player, 560*delta)
		else:
			shard.p += Vector2(-110, sin(shard.age*3)*8)*delta
		if Geometry2D.get_closest_point_to_segment(player,previous,shard.p).distance_to(player) < 30:
			bank_shards(shard.value)
			salvage_ping = 1.0
			audio.play("coin")
			burst(shard.p,Color("e9bc70"),4)
			shards.remove_at(i)
		elif shard.p.x < -24:
			shards.remove_at(i)

## (sf90) The results panel opens (under the skill pick, if there is one).
func enter_results() -> void:
	sector_continue = false
	results_age = 0.0
	ad_bonus = 0

## CONTINUE on the results panel (or ENTER / SPACE): on to the next sector.
func continue_sector() -> void:
	if state != "transition" or drafting: return
	sector_continue = true
	transition = 0.0
	queue_redraw()

func next_stage() -> void:
	sector_continue = false
	fresh_unlocks.clear()
	ad_bonus = 0
	ad_shield_used = false
	# (sf135) A freeze or a bomb in the air ends with the sector.
	ice_time = 0.0
	bomb_throws.clear()
	if tower:
		# The next floor: the next boss, still in its TOWER_STAGE form.
		tower_floor += 1
		tower_pick_world()
	else:
		stage += 1
	# A fresh warm boss view for this sector's boss (the last one went with the last boss).
	warm_boss_view()
	salvage = 0
	sector_hull_lost = 0
	sector_build_stats.clear()
	boss_clock = 0.0
	boss_pickup_timer = 7.0
	for e in enemies: e.queue_free()
	enemies.clear()
	bullets.clear()
	sparks.clear()
	clear_shot_fx()
	beams.clear()
	inks.clear()
	core_lanes.clear()
	reset_open_core()
	gems.clear()
	volley_queue.clear()
	backdrop.stage = stage
	elapsed = 0
	barrage = -1.0
	reset_surge()
	wave = 0
	wave_timer = 1.5
	boss_spawned = false
	boss = null
	player = Vector2(220,360)
	invincible = 1.5
	last_hurt = -99.0
	# (The tower repaired fully between floors, sf74; sf176: a portion, TOWER_HEAL.)
	repair(tower_heal() if tower else HEAL_SECTOR)
	# (sf109: no free missile between sectors any more; ammunition comes only from the ARMORY.)
	state = "playing"
	# The campaign's final boss (sf99) and every tower floor's boss (sf103: until then it came
	# straight in, 0.05 s after the floor began) arrive with the dramatic entrance (sf102).
	intro_t = -1.0
	intro_arrived = -1.0
	if tower or final_sector():
		elapsed = BOSS_TIME - FINAL_LEAD
		start_entrance()
	final_entry = 0.0
	if tower: tower_save = TowerRematch.capture(self)

## (sf102, sf103) Starts the final boss's entrance sequence (final_intro.gd): the campaign's sector 5
## and every Boss Tower floor.
func start_entrance() -> void:
	final_entry = 0.0
	intro_t = 0.0
	intro_arrived = -1.0

func drop_gem(at: Vector2, value: int) -> void:
	if gems.size() >= 80:
		gems[-1].value += value
		return
	gems.append({"p": at, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 160.0), "value": value, "age": 0.0})

func remove_enemy(e: Node2D) -> void:
	enemies.erase(e)
	e.queue_free()

func burst(at: Vector2, color: Color, count: int = 12) -> void:
	for i in range(count):
		# (Drawn whether or not it is kept, so the game's randomness is the same on LOW graphics.)
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(35, 165)
		var life := rng.randf_range(0.2, 0.6)
		if sparks.size() >= 150 or Quality.drop(): continue
		sparks.append({"p": at, "v": v, "life": life, "color": color})

## (sf131) Grants every loadout look whose goal is now met (unlocks.gd); they show on the next
## results panel. Returns the ids granted now.
func grant_unlocks() -> Array:
	var fresh: Array = Unlocks.grant(profile)
	fresh_unlocks.append_array(fresh)
	return fresh

## (sf131) The looks unlocked since the last results panel, by name.
func newly_affordable() -> Array:
	return fresh_unlocks.map(func(id): return Unlocks.name_of(profile, id))

## (sf131) The nearest look still to earn: [name, its goal], or [] once all are the pilot's.
func next_purchase() -> Array:
	var id: String = Unlocks.next_goal(profile)
	return [] if id.is_empty() else [Unlocks.name_of(profile, id), Unlocks.text_with_progress(profile, id)]

func reset_open_core() -> void:
	last_player_shot = -99.0
	core_align = 0.0
	core_cooldown = 0.0
	core_beam = {}
	prism = {}

extends Node2D
## --- game layer 1 of 6 (sf98: game.gd split into layers, each extending the one below) ----
## the game's shared state: preloads, constants and the variables more than one part uses, plus
## stubs for the functions a lower layer calls in a higher one.
## Fixed 1280x720 playfield. A scrolling camera illusion keeps combat coordinates simple.
const Art = preload("res://scripts/ship_art.gd")
## (sf100) The void manta companion (in flight) and the hangar's 3D close-up viewer.
const MantaArt = preload("res://scripts/manta_art.gd")
const CompanionArt = preload("res://scripts/companion_art.gd")
## (sf102) Sector 5's final-boss entrance (letterbox, dim, heartbeat, shockwave, name card).
const FinalIntro = preload("res://scripts/final_intro.gd")
const TowerRematch = preload("res://scripts/tower_rematch.gd")
const HangarViewer = preload("res://scripts/hangar_viewer.gd")
const CombatArt = preload("res://scripts/combat_art.gd")
const Entity = preload("res://scripts/entity.gd")
const Background = preload("res://scripts/background.gd")
const Progression = preload("res://scripts/progression.gd")
const Hangar = preload("res://scripts/hangar.gd")
const StarMap = preload("res://scripts/star_map.gd")
const TentacleAttack = preload("res://scripts/tentacle_attack.gd")
const JellyArt = preload("res://scripts/jelly_art.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const BloatRig = preload("res://scripts/bloat_rig.gd")
const World2Art = preload("res://scripts/world2_art.gd")
const OrreryRig = preload("res://scripts/orrery_rig.gd")
const MoonArt = preload("res://scripts/moon_art.gd")
const HarvesterRig = preload("res://scripts/harvester_rig.gd")
const FoundryArt = preload("res://scripts/foundry_art.gd")
const ChrysalisRig = preload("res://scripts/chrysalis_rig.gd")
const VeilwingRig = preload("res://scripts/veilwing_rig.gd")
const SilkArt = preload("res://scripts/silk_art.gd")
const MirrorRig = preload("res://scripts/mirror_rig.gd")
const MirrorArt = preload("res://scripts/mirror_art.gd")
const GolemRig = preload("res://scripts/golem_rig.gd")
const CragArt = preload("res://scripts/crag_art.gd")
const SnowmanRig = preload("res://scripts/snowman_rig.gd")
const FrostArt = preload("res://scripts/frost_art.gd")
const LeviathanRig = preload("res://scripts/leviathan_rig.gd")
const PhoenixRig = preload("res://scripts/phoenix_rig.gd")
const PhoenixArt = preload("res://scripts/phoenix_art.gd")
const ColossusRig = preload("res://scripts/colossus_rig.gd")
const Colossus3D = preload("res://scripts/colossus_3d.gd")
const FrontArt = preload("res://scripts/front_art.gd")
const MammothRig = preload("res://scripts/mammoth_rig.gd")
const Mammoth3D = preload("res://scripts/mammoth_3d.gd")
const SteppeArt = preload("res://scripts/steppe_art.gd")
## (sf105) World 13, the Thorn Garden: the Thornmantis and its creatures.
const MantisRig = preload("res://scripts/mantis_rig.gd")
const GardenArt = preload("res://scripts/garden_art.gd")
## (sf118) World 14, the Wreck Shoals: Keelsaw and the shoals creatures.
const KeelsawRig = preload("res://scripts/keelsaw_rig.gd")
const ShoalsArt = preload("res://scripts/shoals_art.gd")
## (sf120) World 15, the Singing Fen: the Cantor and its creatures.
const CantorRig = preload("res://scripts/cantor_rig.gd")
const FenArt = preload("res://scripts/fen_art.gd")
## (sf126) World 16, the Glassworks: the Kilnray and its creatures.
const KilnrayRig = preload("res://scripts/kilnray_rig.gd")
const YardArt = preload("res://scripts/yard_art.gd")
## (sf129) World 17, the Rime Forest: the Glacial Strix and its creatures.
const StrixRig = preload("res://scripts/strix_rig.gd")
const RimeArt = preload("res://scripts/rime_art.gd")
## (sf130) World 18, the Glass Sea: the Pyre Djinn and its creatures.
const DjinnRig = preload("res://scripts/djinn_rig.gd")
const PyreArt = preload("res://scripts/pyre_art.gd")
const EmberArt = preload("res://scripts/ember_art.gd")
const TrenchArt = preload("res://scripts/trench_art.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const Autopilot = preload("res://scripts/autopilot.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Quality = preload("res://scripts/quality.gd")
const FrameStats = preload("res://scripts/frame_stats.gd")
const T = preload("res://scripts/tuning.gd")
const View3D = preload("res://scripts/view_3d.gd")
const CoreFx = preload("res://scripts/core_fx.gd")
const HudLayer = preload("res://scripts/hud_layer.gd")
const Skills = preload("res://scripts/skills.gd")
const SkillArt = preload("res://scripts/skill_art.gd")
const SkillDraft = preload("res://scripts/skill_draft.gd")
const Audio = preload("res://scripts/audio.gd")
const Pal = preload("res://scripts/palette.gd")
const StarMapData = preload("res://scripts/star_map_data.gd")
const ShotFx = preload("res://scripts/shot_fx.gd")
## (sf109) The equipped hull's arsenal looks (ship_art.gd ARSENAL), picked up as each frame draws,
## and whether its bolts take a rainbow hue each (the Crystal seraph).
var arsenal: Dictionary = {}
## (sf148) The hull being flown, with the looks of everything it carries (hulls/hull.gd): its shots,
## its ARMORY supplies (hull.armory) and its skills (hull.skill(id)). hull_now() keeps it in step
## with the loadout.
const Hulls = preload("res://scripts/hulls/hull_registry.gd")
const BombLook = preload("res://scripts/hulls/armory/bomb.gd")
var hull: RefCounted = null
func hull_now() -> RefCounted:
	var id := String(profile.equipment.get("hull", "standard")) if profile != null else "standard"
	if hull == null or hull.id != id: hull = Hulls.of(profile.equipment if profile != null else {})
	return hull
var prism_shots := false
const Daily = preload("res://scripts/daily.gd")
const BossRush = preload("res://scripts/boss_rush.gd")
const LaserWars = preload("res://scripts/laser_wars.gd")
## (sf131) Loadout looks earned by goals or the supporter pack, and the store that sells the pack.
const Unlocks = preload("res://scripts/unlocks.gd")
const Store = preload("res://scripts/store.gd")
var store: Node
## (sf133) Rewarded ads (ads.gd): the bonus a watched ad paid on this screen (0: not taken), and
## whether this sector's free shield has been used.
const Ads = preload("res://scripts/ads.gd")
var ads: Node
var ad_bonus := 0
var ad_shield_used := false
## (sf171, Jim: "Have the option to watch an ad to revive with full hp") Once a run, on the defeat
## screen: REVIVE flies on from where the ship fell, with a full hull. What the defeat set aside
## (the save to resume and SAVE & EXIT's start) is kept until then.
var revive_used := false
var revive_keep := {}
var defeated_by := ""
var defeated_by_title := ""
const REVIVE_RECT := Rect2(145, 470, 590, 70)
const REVIVE_GRACE := 3.0
## (sf171, Jim: "Transfer buy shield buttons on upper right that can be pressed while playing the
## scroll pad") BUY SHIELD and FREE SHIELD sit under the top bar's right end; touch takes them with
## any finger (mobile_controls.gd), so the thumb on the pad keeps flying.
const RESCUE_SIZE := Vector2(250, 54)
const RESCUE_RIGHT := 1256.0
const RESCUE_TOP := 92.0
## Where the payout offer sits: beside SHARDS EARNED on the results panel; top right on the
## end screens (under FLY AGAIN and HANGAR when the next-region card is up: AD_BONUS_UNDER).
const AD_BONUS_RESULTS := Rect2(762, 266, 212, 56)
const AD_BONUS_END := Rect2(900, 160, 300, 60)
const AD_BONUS_UNDER := Rect2(900, 258, 300, 56)
## (sf138) The next region suggested when a world is cleared (next_region.gd): {"world", "level",
## "kind"} or {}; its card on the end screen, and its FLY THERE button inside it.
const NextRegion = preload("res://scripts/next_region.gd")
var next_suggest := {}
## (sf145, Jim: "make next region bigger than fly again. Swap their placements") The card is the
## screen's main thing, under the title where FLY AGAIN was, with FLY THERE as its main button;
## FLY AGAIN and HANGAR move to the top right (END_AGAIN, END_HANGAR), smaller.
const NEXT_CARD := Rect2(145, 365, 620, 240)
const NEXT_BUTTON := Rect2(363, 519, 386, 70)
const END_AGAIN := Rect2(900, 106, 300, 64)
const END_HANGAR := Rect2(900, 182, 300, 64)
func ad_end_rect() -> Rect2:
	return AD_BONUS_UNDER if next_shown() else AD_BONUS_END
## Is the next-region card on screen?
func next_shown() -> bool:
	return state == "won" and not paused and not next_suggest.is_empty() and not daily and not boss_rush and not tower and not autopilot_tour
## Looks granted since the last results panel (shown on it), in order.
var fresh_unlocks: Array = []
const Coach = preload("res://scripts/coach.gd")
var coach: Node2D
const BOSS_TIME := 48.0
const BARRAGE_CAP := 270.0
var barrage := -1.0
var barrage_lag := 1.0
const WORLDS := Progression.WORLD_COUNT
## Medium monsters drop power-ups when killed; small ones drop coins.
const MEDIUM_KINDS := ["jelly", "sentry", "angler", "ray", "geode", "saw", "turret", "bristleback", "weaver", "sporepod", "prism", "relay", "slag", "totem", "wisp", "sentinel", "nautilus", "isopod", "kite", "drake", "flak", "strider", "hailcloud", "boar", "puffbloom", "pitcher", "seamine", "cannoncrab", "chimebell", "geodesnail", "teslabuoy", "magcrawler", "pinewisp", "rimetortoise", "lampwisp", "kilnbeast"]
const MAX_LASERS := 9
## The ship can fly over the whole playfield, up to the right edge.
const PLAYER_MAX_X := 1232.0
## Seconds before a swollen pufferfish bursts (sector 3+).
const PUFFER_POP := 2.1
## Regular monsters drift about 30% slower than they used to; swarms make up the numbers.
const DRIFT := 0.7
## Autopilot flies the ship so a run can be watched (T on desktop, AUTOPILOT button on touch).
var autopilot_on := false
## ALL WORLDS autopilot: after winning a world it flies the next one (World 1 → 2 → … → 12).
var autopilot_tour := false
## BOSS FIGHTS autopilot: skips the waves (and the barrage sectors) to watch it fight the bosses
## only, world after world (7 loops back to 1). T cycles to it; or launch with -- --boss-fights.
var autopilot_bosses := false
var autopilot: RefCounted = Autopilot.new()
const POWERS := ["laser", "missile", "clone", "health", "stealth", "twin"]
var stage := 1
var transition := 0.0
## Repair Drone: when a hit last landed, and its mending timer.
var last_hurt := -99.0
var laser := 0
var clones := 0.0
var stealth := 0.0
var beams: Array[Vector2] = []
var beam_flash := 0.0
var save_timer := 0.0
var profile = Progression.new()
## Touch play: a phone or tablet app, a browser on a touch screen (sf80, the web build on Jim's iPad:
## iPad Safari says it is a Mac, so the touch screen itself decides), or --mobile.
var mobile_mode := OS.has_feature("mobile") or (OS.has_feature("web") and DisplayServer.is_touchscreen_available()) or "--mobile" in OS.get_cmdline_user_args()
var mobile_controls: Node2D
var hangar: Node2D
var quit_armed := 0.0
var sector_continue := false
var results_age := 0.0
var run_credits := 0
## Pickups are merged: monsters drop only XP gems, and the shards they are worth go into the
## sector's salvage tally, paid when the sector is cleared (with bonuses for taking no hull
## damage and for a quick boss kill). Defeat or quitting still pays the tally, without bonuses.
var salvage := 0
## (sf131) The fraction of a shard a swarm kill left over (they pay a share: T.SWARM_SHARD_MULT).
var salvage_frac := 0.0
var sector_hull_lost := 0
var sector_build_stats := {}
var boss_clock := 0.0
## The last sector's payout, shown on the SECTOR CLEAR screen.
var tally := {}
const FAST_BOSS := 30.0
var backdrop: Node2D
var player := Vector2(220, 360)
## HULL (since sf65): hit points, 20 per hull point of the ship (Kestrel 100, Wren 60, Bastion 160;
## each Hull Plating tier or skill level +20). A hit costs by what landed it (see HIT_*).
var hull_hp := 100
## The hull bar's pale trail (the last hit's share, draining), its flash, and the last hit's size.
var hull_lag := 1.0
var hull_flash := 0.0
var hull_last_hit := 0
var missiles := 0
## (sf109) The ARMORY's shield: hits it still blocks (SHIELD_HITS when bought), and its flash.
## (sf127, Jim: "make shield from armory button activated like the others") A bought shield is
## carried until the pilot raises it (F, or its touch button); raised, it blocks up to SHIELD_HITS
## hits for SHIELD_TIME seconds. `shields` carried, `armor_shield` the raised one's hits left,
## `shield_time` its seconds left.
const SHIELD_HITS := 3
const SHIELD_TIME := 10.0
const FLIGHT_SHIELD_CAP := 2
## The most blast bombs a flight can carry (bought; BOMB BAY adds to it).
const FLIGHT_BOMB_CAP := 3
var armor_shield := 0
## (sf128, Jim: "give each region three levels of difficulty") The level this campaign run flies (1-3;
## daily runs, the Boss Rush and the Boss Tower are always level 1). Higher levels are faster and
## fiercer, not longer: monsters and bosses act LEVEL_SPEED times as fast (their tells, attacks,
## moves and super attacks), hits cost LEVEL_DAMAGE times as much, bosses have a little more health
## (LEVEL_BOSS_HP), and shards pay LEVEL_SHARDS times as much.
var difficulty := 1
const LEVEL_NAMES := ["NORMAL", "VETERAN", "ELITE"]
const LEVEL_SPEED := [1.0, 1.12, 1.25]
const LEVEL_DAMAGE := [1.0, 1.25, 1.5]
const LEVEL_BOSS_HP := [1.0, 1.05, 1.1]
const LEVEL_SHARDS := [1.0, 1.5, 2.0]
## (sf128) The ring colours on the star map for the highest level cleared: bronze, silver, gold.
const LEVEL_COLORS := [Color("d08a52"), Color("cfdbe4"), Color("ffcf5a")]
var shields := 0
var shield_time := 0.0
var shield_flash := 0.0
## (sf147) The shield's look (shield_art.gd): time since it was raised, its hits [angle, age], and
## its shattering (age, where; -1: none).
const ShieldArt = preload("res://scripts/shield_art.gd")
var shield_age := 0.0
var shield_impacts: Array = []
var shield_break := -1.0
var shield_break_at := Vector2.ZERO
## (sf109) Blast bombs aboard, and the screen's flash as one goes off (BOMB_FLASH → 0).
var bombs := 0
const BOMB_FLASH := 0.7
var bomb_flash := 0.0
## (sf135, Jim: "make blast bomb a bomb that the main ship throws few spaces away and only kills the
## enemies around the cell it lands") Bombs in the air: {"from", "to", "t"} (t 0 → BOMB_FLIGHT),
## and blasts: {"p", "age"} (a fireball for BLAST_TIME, then its scorch fades over BLAST_SCORCH).
## (sf135b, Jim: "I want to see a real bomb being thrown from the ship in an arc then exploding when
## it lands" and "The appearance of the blast will also depend on the hull") Smoke puffs: {"p", "v",
## "age", "life", "r", "col"}.
var bomb_throws: Array[Dictionary] = []
var bomb_blasts: Array[Dictionary] = []
var bomb_puffs: Array[Dictionary] = []
const BOMB_THROW := 280.0
const BOMB_FLIGHT := 0.7
const BOMB_ARC := 160.0
const BOMB_RADIUS := 150.0
const BLAST_TIME := 0.9
const BLAST_SCORCH := 1.2
const BLAST_FRAMES := 16
## (sf135, Jim: "make an ice bomb where everything freezes for some time except you") Ice bombs
## aboard, and how long the freeze has left (ICE_TIME → 0).
var ices := 0
var ice_time := 0.0
const ICE_TIME := 4.0
const FLIGHT_ICE_CAP := 2
const ICE_TINT := Color(0.62, 0.86, 1.3)
var score := 0
var elapsed := 0.0
var shot_timer := 0.0
var volley_count := 0
var invincible := 0.0
var upgrade := 0.0
## Wren DASH: a short invulnerable burst. Seraph HALO: blocks one hit, then recharges.
var dash_time := 0.0
var dash_cooldown := 0.0
var dash_dir := Vector2.UP
var halo_timer := 0.0
var boss_spawned := false
var boss: Node2D
var enemies: Array[Node2D] = []
var bullets: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
## Frame times in flight, by moment of play (see frame_stats.gd), and whether the FRAME STATS
## overlay shows them.
var frame_stats := FrameStats.new()
var show_frame_stats := false
## Player shots, stone spikes and sparks are gathered into one triangle batch each frame
## (one draw call instead of one or more per shot).
var fx := FlatMesh.new()
## (sf154) This frame's motif rings (hulls/skills/ring_batch.gd), drawn on game.gd ring_layer.
const RingBatch = preload("res://scripts/hulls/skills/ring_batch.gd")
var rings := RingBatch.new()
## (sf144) A second batch for the bombs and the ice bomb, flushed at their own place in the order.
var bfx := FlatMesh.new()
## (sf144) This frame's shot targets' centres and which are bosses (update_bullets, shot_hits).
var hit_pos := PackedVector2Array()
var hit_boss := PackedByteArray()
## (sf85) Weapon effects (shot_fx.gd), all decoration and capped: impacts, muzzle flashes, Rapid
## Fire's vent flare, shields forming and breaking, dash afterimages and a picked skill's cue.
var impacts: Array[Dictionary] = []
var muzzle_fx: Array[Dictionary] = []
var vent_pulse := 0.0
## (sf100) The salvage scanner's ping when shards are banked (1 → 0).
var salvage_ping := 0.0
## (sf100) When the manta last fired (its eye's tell is drawn from the volley clock), and the
## hangar's 3D viewer while it is open (null otherwise: nothing of it exists when closed).
var manta_shot_at := -9.0
var viewer: Node2D
var shield_fx: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var pick_cue := {}
const MUZZLE_LIFE := 0.07
const SHIELD_ANIM := 0.4
const GHOST_LIFE := 0.25
const PICK_CUE := 0.6
var shards: Array[Dictionary] = []
var state := "title"
var paused := false
var rng := RandomNumberGenerator.new()
var world := 1
var inks: Array[Dictionary] = []
## Core lanes: during an attack that leaves its weak point open (bloom, flare, vortex) the boss
## marks the line straight out from its weak point, then blasts along it, so the ship cannot just
## sit in line with the core and fire. Each: {y, x (the blast runs from here to the left edge), age}.
var core_lanes: Array[Dictionary] = []
## Column strikes (super attacks): a marked vertical band, then lightning or a meteor down it.
## Each: {x, w, age, style ("bolt" or "meteor")}.
var columns: Array[Dictionary] = []
const COLUMN_TELL := 0.8
const COLUMN_FIRE := 0.3
const LANE_TELL := 0.7
const LANE_FIRE := 0.3
var darkness: ColorRect
var dark_vp: SubViewport
var dark_view: TextureRect
## Whiteout's fog layer sits below the ship and the shelter marks.
var storm_rect: ColorRect
var storm_fog := 0.0
## In-run skills: the build, the level-up screen, XP gems, queued multishot volleys, lightning
## arcs (visual) and hits deferred until the bullet loop is done.
var build = Skills.new()
## A supply from a card works like the same item purchased in the armory.
func shield_hits() -> int:
	return SHIELD_HITS

func bomb_radius() -> float:
	return BOMB_RADIUS

func ice_length() -> float:
	return ICE_TIME

## (sf157) The raised shield's hits and the freeze's seconds when they began (for the pips and bars).
var shield_full := SHIELD_HITS
var ice_full := ICE_TIME
var draft: Node2D
var drafting := false
var draft_wait := 0.0
## Level-up picks can be switched off (some tests drive the game frame by frame).
var skills_enabled := true
## (sf162, Jim: "On pause screen, display the skills and put settings button") SETTINGS on the pause
## screen opens the flight's settings (sound, graphics, touch) over it; the flight stays paused.
var settings_button: Button
var settings_controls: Array[Button] = []
var pause_settings := false
## (sf166, Jim: "Buy Armory button should launch armory page with preview, and a back button to
## resume") The in-flight ARMORY: each supply's card with its live preview and a BUY into this
## flight; BACK resumes the flight. (Opened by BUY ARMORY: mobile_controls.gd.)
var armory_open := false
var armory_buys: Array[Button] = []
var armory_back: Button
var armory_previews: Array[Node2D] = []
const FLIGHT_ARMORY_W := 200.0
func flight_armory_x(i: int) -> float:
	return 100.0 + i * 220.0
const SHOP_ITEMS := ["missile", "laser", "shield", "bomb", "ice"]

## (sf166) What a supply gives this flight (with the run's supply skills).
func armory_gives(item: String) -> String:
	match item:
		"missile": return "+3 homing missiles"
		"laser": return "+1 laser shot"
		"shield": return "Raise it: blocks %d hits" % shield_hits()
		"bomb": return "Blasts where it lands"
		"ice": return "Freezes all but you, %s s" % str(snappedf(ice_length(), 0.1)).trim_suffix(".0")
	return ""

## How many of `item` this flight carries.
func armory_aboard(item: String) -> int:
	match item:
		"missile": return missiles
		"laser": return laser
		"shield": return shields
		"bomb": return bombs
		"ice": return ices
	return 0

var gems: Array[Dictionary] = []
var arcs: Array[Dictionary] = []
var volley_queue: Array[float] = []
var deferred_hits: Array = []
var audio: Node
var tower := false
var tower_floor := 0
## (sf181) A re-fight of a floor already cleared (from the tower page): it pays TOWER_REFIGHT_PAY of
## the floor's shards, ends after its one boss, and never moves the best floor.
var tower_refight := false
## (sf181) The floor this climb began on (for its end screen).
var tower_start_floor := 1
const TOWER_REFIGHT_PAY := 0.5
## (sf181) Skill picks to start a floor's fight with: the tower's starting picks plus one a floor
## climbed (as a climb from floor 1 would have), at most TOWER_PICKS_MAX extra.
const TOWER_PICKS_MAX := 10
func open_tower_page() -> void:
	pass  # (game.gd)
## The next floor's world, drawn as soon as a floor is cleared so its boss (a 3D one's view above
## all) is warmed up during the FLOOR CLEAR screen, not at its entrance (sf75: Jim saw lag there).
var tower_next := 0

## --- DAILY RUN (sf98; the rules are in daily.gd) ---------------------------------------------------
const Convoy = preload("res://scripts/convoy.gd")
var convoy: Convoy
var daily := false
var daily_reward := 0
var daily_new_best := false

## --- BOSS RUSH (sf116; the rules are in boss_rush.gd) ---------------------------------------------
var boss_rush := false
## (sf188) LASER WARS (laser_wars.gd): a duel under way (its state in `lw`), a fire press from the
## touch laser button for its next step, its result (laser_wars.gd record()) and your ladder rating.
var duel := false
var lw: RefCounted = null
var duel_fire := false
## (sf192) A dash press from the touch button (or the key) for the duel's next step.
var duel_dash := false
var duel_result := {}
var duel_rating := 1000
## The duel's sky: the Mirror Reach's starfield.
const DUEL_WORLD := 6
## The week being flown, its offers (and how many have been shown), the fight's time so far (s).
var rush_week := 0
var rush_offers: Array = []
var rush_offer_i := 0
## (sf140) The daily run's first pick: today's two skills, offered as a choice (not given).
var daily_offer: Array = []
var rush_time := 0.0
## What the kill paid (0: already paid this week), whether it beat the week's best, and its rank.
var rush_reward := 0
var rush_new_best := false
var rush_rank := 0

## (Timed for the frame stats: the simulation's share of each frame, and how many steps ran.)
var logic_us := 0
var logic_steps := 0
var final_entry := 0.0
## (sf102) Seconds since the final sector began (-1: no entrance running), seconds since its boss
## arrived (-1 until then), and the layer its bars and name card draw on.
var intro_t := -1.0
var intro_arrived := -1.0
var intro_layer: Node2D

## --- SURGES (sf93): sustained fragile swarms mixed with tougher threats (numbers in tuning.gd) ----
## Jim: "Encounters that demonstrate your strength... Players need moments where their build
## visibly clears a screen that previously felt crowded." In every campaign sector's approach a
## stream of fodder pours in at a fixed rate (not topped up to a crowd, as the barrage is), so the
## same surge that crowds a fresh ship is kept clear by a grown build; its elites anchor it, and
## downing them all sweeps the screen clear.
var surge := -1.0
var surge_spawned := 0
var surge_downed := 0
var surge_elites_sent := 0
var surge_elites_down := 0
const MONSTER_ROLES := ["scout", "jelly", "sentry"]

## (sf93) AMBUSH's second leviathan: out of sight until the first one's strikes call it in.
const LevTwin = preload("res://scripts/leviathan_twin.gd")

## The ship's last volley, as [offset from the ship, direction] per shot (at most 7), for the
## Mirror Swarm's MIRROR IMAGE to fire back.
var last_volley: Array = [[Vector2(44, 0), Vector2(1, 0)]]
## When the player last fired (a ship camping a boss's weak point is one sitting there firing).
var last_player_shot := -99.0

const CRYO_AURA := 170.0

## --- FUSIONS (sf92): two owned skills transform (skills.gd FUSIONS, numbers in tuning.gd) -------
## TESLA RING (Orbiters + Arc Lightning), WILDFIRE (Incendiary + Ricochet), REFLECTOR (Deflector +
## Point Defence), COMET (Dash Thrusters + Afterburner). Each changes how a fight is played and
## how the ship looks, on top of what the two skills already do.
const FUSION_CUE := 1.1
## Rings drawn for a moment: {"p", "t", "kind": "fire" | "reflect"}.
var fusion_rings: Array[Dictionary] = []
## COMET: the burning trail ({"p", "life"}), and the monsters this dash has rammed.
var comet_trail: Array[Dictionary] = []
## The cue when a fusion forms: {"id", "t"}.
var fusion_cue := {}
const FUSION_COL := Color("e8c8ff")
## What a hit costs (HP):
const HIT_LIGHT := 10    # an ordinary monster shot, a spore, a fragment
const HIT_NORMAL := 20   # a body, a boss's attack (a charge, a bite, a marked column), a big shot
const HIT_HEAVY := 25    # anything during a boss's super attack; the lance at a ship camping its line
## Repairs (HP): a cross capsule, the Repair Drone after a boss or barrage, and each new sector.
const HEAL_CAPSULE := T.CAPSULE_REPAIR
## (The Repair Drone's repair per level is in tuning.gd: DRONE_REPAIR.)
const HEAL_DRONE := 25
const HEAL_SECTOR := 20
## (sf176, Jim: "Recover only a portion of hp after wins in boss tower") Between tower floors the hull
## gets back this share of its maximum (it was a full repair since sf74). A rematch still starts full.
const TOWER_HEAL := 0.4
func tower_heal() -> int:
	return int(round(max_hull_hp() * TOWER_HEAL))

## The HUD layer (hud_layer.gd): the top bar, and the bottom bar with the build row.
var hud_layer: Node2D
var hud_seen := false
const RESULTS_BUTTON := Rect2(500, 574, 280, 62)

## 12345 → "12,345".
static func grouped(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0: out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out

## --- how shots are drawn (sf77): each shot's look is found once from its flags --------------------
const SHOT_HOMING := Color("ffdc7a")
const SHOT_FRIENDLY := Color("82f6e0")
const SHOT_ENEMY := Color("ffae79")
const C_FFD9A0 := Color("ffd9a0")
const C_FFF0A0 := Color("fff0a0")

## (sf77) The plain player shot, the most numerous thing on screen, is drawn as instances of a
## small mesh: 12 numbers a shot. (sf85) It is a plasma bolt (shot_fx.gd), in four looks, each its
## own MultiMesh: 0 plain, 1 overcharged (damage upgrades), 2 critical, 3 the Needle gun's dart. Its transform also
## stretches it (sharper for Piercing Rounds, a touch wider with damage upgrades) and its colour
## dims secondary shots. The tip is the shot's point; nothing about it changes what it hits.
## One look's bolts this frame: their instance data, written in place (a packed array held in an
## Array or read through a property is copied on write, which made every added shot copy the lot).
class ShotBatch:
	var buf := PackedFloat32Array()
	var n := 0
	var mm: MultiMesh = null
	func put(p: Vector2, d: Vector2, sx: float, sy: float, col: Color) -> void:
		var o := n * 12
		if buf.size() < o + 12: buf.resize(maxi(o + 12, buf.size() * 2))
		buf[o] = d.x * sx
		buf[o + 1] = -d.y * sy
		buf[o + 2] = 0.0
		buf[o + 3] = p.x
		buf[o + 4] = d.y * sx
		buf[o + 5] = d.x * sy
		buf[o + 6] = 0.0
		buf[o + 7] = p.y
		buf[o + 8] = col.r
		buf[o + 9] = col.g
		buf[o + 10] = col.b
		buf[o + 11] = col.a
		n += 1
	func send(item: RID, mesh: Mesh) -> void:
		if n == 0: return
		if mm == null:
			mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_2D
			mm.use_colors = true
		if mm.mesh != mesh: mm.mesh = mesh
		var cap := mm.instance_count
		if cap < n:
			cap = maxi(256, cap)
			while cap < n: cap *= 2
			mm.instance_count = cap
		if buf.size() != cap * 12: buf.resize(cap * 12)
		mm.buffer = buf
		mm.visible_instance_count = n
		RenderingServer.canvas_item_add_multimesh(item, mm.get_rid())
		n = 0
const GIB := 1073741824
## Seconds left to show that AUTO has just switched to LOW; flight frames since AUTO last looked.
var auto_note := 0.0
var auto_frames := 0

## AUTO's first guess: should this device start on LOW? Computers: no. Phones: yes, unless they
## have 6 GB of memory or more and a recent high-end graphics chip (Adreno 730 or newer, Mali-G710
## or newer, Immortalis, Xclipse, Apple).
static func device_guess(mobile: bool, adapter: String, memory: int) -> bool:
	if not mobile: return false
	if memory > 0 and memory < 6 * GIB - GIB / 2: return true
	var a := adapter.to_lower()
	var re := RegEx.new()
	re.compile("adreno[^0-9]*([0-9]+)")
	var m := re.search(a)
	if m != null: return int(m.get_string(1)) < 730
	re.compile("mali-g([0-9]+)")
	m = re.search(a)
	if m != null: return int(m.get_string(1)) < 710
	for strong in ["immortalis", "xclipse", "apple"]:
		if a.contains(strong): return false
	return true
const CORE_WARN := 0.9
const CORE_FIRE := 0.4
const CORE_HALF := 16.0
## Seconds lined up in a row; seconds before a beam may charge again; the beam itself.
var core_align := 0.0
var core_cooldown := 0.0
var core_beam := {}


## --- GRAND ALIGNMENT's prism beams (the Orrery's super attack, sf60) -------------------------------
## The eye splits its beam into two, three or four rays as the rings evolve. The fan is marked first (PRISM_TELL: thin red aim lines, an arrow the way it
## will turn), then fires and sweeps across the screen over PRISM_FIRE; the gaps between
## the beams sweep with it. Beams hurt along their whole length, from the eye out.
const PRISM_TELL := 1.25
const PRISM_FIRE := 3.2
var prism := {}
## --- stubs: functions a lower layer calls that live in a higher one (each is overridden there;
## keep a stub's signature the same as its real function's) ------------------------------------
func apply_power(kind: String) -> void:
	pass  # (in game_combat.gd)
func max_hull_hp() -> int:
	return 0  # (in game_combat.gd)
func hull_fraction() -> float:
	return 0.0  # (in game_combat.gd)
func repair(amount: int) -> void:
	pass  # (in game_combat.gd)
func add_bullet(b: Dictionary) -> bool:
	return false  # (in game_combat.gd)
func shots_full(friendly: bool) -> bool:
	return false  # (in game_combat.gd)
func fire(at: Vector2, velocity: Vector2, friendly: bool, bug: bool = false, spine: bool = false) -> void:
	pass  # (in game_combat.gd)
func fire_crystal(at: Vector2, velocity: Vector2) -> void:
	pass  # (in game_combat.gd)
func damage_player(amount: int = HIT_NORMAL) -> void:
	pass  # (in game_combat.gd)
## (sf128) The level this run flies: its own in the campaign, 1 in the other modes.
func run_level() -> int:
	if convoy != null or daily or boss_rush or tower or bool(get("preview_sim")): return 1
	return clampi(difficulty, 1, 3)
func hurt_hull(amount: int) -> void:
	pass  # (in game_combat.gd)
func hurt_enemy(e: Node2D, amount: float) -> void:
	pass  # (in game_combat.gd)
## (sf130) Set while the Pyre Djinn takes a wish it granted, sent home: it gets through its super's shield.
var pierce_shield := false
func raise_shield() -> void:
	pass  # (in game_combat.gd)
## (sf139) The hull is gone: game.gd drops the sector's checkpoint (no resuming with its skills).
func on_defeat() -> void:
	pass
func keep_for_revive() -> void:
	pass  # (sf171, in game.gd)
func clear_shot_fx() -> void:
	pass  # (in game_combat.gd)
func save_frame_stats(result: String) -> void:
	pass  # (in game_draw.gd)

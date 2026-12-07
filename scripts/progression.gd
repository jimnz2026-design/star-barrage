extends RefCounted
## Persistent pilot data: shards, equipment, the ship's upgrades (one ship, the Kestrel, since sf85),
## cleared worlds and packed items. Older saves (one [upgrades] section)
## load as the Kestrel's upgrades.
const TRACKS := ["damage", "rate", "hull", "speed"]
const CATALOG := {
	"damage": {"name": "PULSE CANNON", "detail": "+1 damage per shot", "costs": [120, 240, 400]},
	"rate": {"name": "FEED SYSTEM", "detail": "+15% firing rate per tier", "costs": [100, 200, 340]},
	"hull": {"name": "HULL PLATING", "detail": "+20 hull per tier", "costs": [100, 200, 340]},
	"speed": {"name": "ION THRUSTERS", "detail": "+30 movement speed per tier", "costs": [80, 160, 280]}
}
## (sf85) One ship, the Kestrel. The other ships (Wren, Bastion, Wraith, Seraph) were removed; what
## made them different lives on as equipment (GEAR). This table is now each weapon's figures, by the
## weapon's mode (its GEAR "mode"; the modes keep the old ships' ids): damage, interval and weapon
## name (hull, speed and hitbox come from the hull). LEGACY_SHIPS are the ids old saves may hold,
## read only to convert them (load_equipment).
const SHIP_ORDER := ["kestrel"]
const LEGACY_SHIPS := ["kestrel", "wren", "bastion", "wraith", "seraph"]
const SHIPS := {
	"kestrel": {"name": "KESTREL", "role": "ALL-ROUNDER", "hull": 5, "speed": 340.0, "damage": 1, "interval": 0.15, "hitbox": 1.0, "weapon": "PULSE CANNON"},
	"wren": {"name": "KESTREL", "role": "NEEDLE GUN", "hull": 3, "speed": 420.0, "damage": 1, "interval": 0.11, "hitbox": 0.65, "weapon": "NEEDLE GUN"},
	"bastion": {"name": "KESTREL", "role": "SHELL CANNONS", "hull": 8, "speed": 290.0, "damage": 2, "interval": 0.3, "hitbox": 1.15, "weapon": "SHELL CANNONS"},
	"wraith": {"name": "KESTREL", "role": "WAVE EMITTER", "hull": 4, "speed": 340.0, "damage": 1, "interval": 0.2, "hitbox": 1.0, "weapon": "WAVE EMITTER"},
	"seraph": {"name": "KESTREL", "role": "LANCE ARRAY", "hull": 6, "speed": 380.0, "damage": 2, "interval": 0.2, "hitbox": 0.9, "weapon": "LANCE ARRAY"}
}
const HALO_COOLDOWN := 20.0
var credits := 0
## Last world chosen on the title screen: 1 = The Hive, 2 = The Drowned Moon, 3 = The Hollow Moon, 4 = The Foundry, 5 = The Silk Deep,
## 6 = The Mirror Reach, 7 = The Molten Crag, 8 = The Frozen Waste, 9 = The Abyssal Trench.
var world := 1
## How many worlds the game has (game.gd's WORLDS is this): saves keep any of them as cleared.
const WORLD_COUNT := 18
## The ship (always the Kestrel), the ships an old save owned (read to convert it to gear), and
## worlds whose five sectors have been cleared.
var ship := "kestrel"
var owned: Array = ["kestrel"]
var cleared: Array = []
## (sf128, Jim: "give each region three levels of difficulty and on the map, show an indicator what
## level the player already finished") The highest level cleared in each world (0 none, 1-3), and
## the level last picked for each (worlds as keys). Level 2 opens once level 1 is cleared, and so on.
const LEVELS := 3
var world_levels := {}
var level_picks := {}
## Each ship's own upgrade tiers.
var ship_levels := {}
## (sf109, Jim: "Add shield to armory and blast bomb where the aoe is whole screen") A shield that
## soaks the next 3 hits, and a blast bomb (sf135: thrown a little ahead, it blasts the spot it lands
## on). (sf135, Jim: "make an ice bomb where everything freezes for some time except you") An ice
## bomb. Supplies are the only source of missiles, laser charges, shields and bombs.
const ITEMS := {"missile": {"name": "ROCKET PACK", "cost": 40}, "laser": {"name": "LASER CHARGE", "cost": 60},
	"shield": {"name": "SHIELD", "cost": 80}, "bomb": {"name": "BLAST BOMB", "cost": 120}, "ice": {"name": "ICE BOMB", "cost": 150}}
var items := {"missile": 0, "laser": 0, "shield": 0, "bomb": 0, "ice": 0}
## Settings: graphics ("auto", "high" or "low"), and the FRAME STATS overlay. AUTO's choice for
## this device is remembered in auto_low (-1: not chosen yet, 0: HIGH, 1: LOW).
## BOSS TOWER: the highest floor cleared (sf71).
var tower_best := 0
## DAILY RUN (sf98, daily.gd): the last day cleared (e.g. 20261003), the streak of days in a row,
## and the best score of the best day.
var daily_last := 0
var daily_streak := 0
var daily_best := 0
var daily_best_day := 0
## BOSS RUSH (sf116, boss_rush.gd): the week of the best time, that best time (tenths of a second,
## 0: none yet), and the last week whose first kill was paid.
var rush_week := 0
var rush_best := 0
var rush_paid := 0
## ONBOARDING (sf98, coach.gd): the first-flight hints already shown (each shows once).
var hints_seen: Array = []
## A campaign sector-clear snapshot. Never contains a second copy of the shard wallet.
var checkpoint: Dictionary = {}
## COMPANION (sf100): what flies in the Wingman skill's slot, "wingman" (the mechanical wingman,
## every older save's) or "manta" (the baby void manta). The manta is unlocked by clearing
## MANTA_WORLD (ordinary play) or bought once for MANTA_COST shards; it then stays. No feeding,
## moods, energy or timers: it is a look with the Wingman's damage and fire rate.
## (sf107, Jim: "add other companions, some are cute, some are scary") Four more looks for the
## Wingman's slot, bought once with shards: the Puffling and the Moon kit (cute), the Watcher and the
## Skull wisp (scary). All fly and fire exactly as the Wingman does (companion_art.gd).
const COMPANIONS := ["wingman", "manta", "puffling", "mooncat", "watcher", "skullwisp", "bunbot", "twinkle", "jellybell", "maw", "widow", "lantern"]
const MANTA_WORLD := 3
const MANTA_COST := 1200
const COMPANION_INFO := {
	"wingman": {"name": "Wingman", "cost": 0, "kind": "mech", "detail": "A small mechanical copy of your Kestrel."},
	"manta": {"name": "Void manta", "cost": MANTA_COST, "kind": "cute", "detail": "A baby void manta. Free once World 3 is cleared."},
	"puffling": {"name": "Puffling", "cost": 900, "kind": "cute", "detail": "A round puff of star-fluff with big shiny eyes."},
	"mooncat": {"name": "Moon kit", "cost": 1400, "kind": "cute", "detail": "A tiny moon fox with a glowing tail."},
	"watcher": {"name": "Watcher", "cost": 1400, "kind": "scary", "detail": "A floating eye trailing raw nerves. It never blinks."},
	"skullwisp": {"name": "Skull wisp", "cost": 2000, "kind": "scary", "detail": "A grinning skull wreathed in green ghost-fire."},
	# (sf110) The second batch.
	"bunbot": {"name": "Bun-bot", "cost": 1000, "kind": "cute", "detail": "A round little robot bunny with LED eyes. It fires carrots."},
	"twinkle": {"name": "Twinkle", "cost": 1100, "kind": "cute", "detail": "A plump, smiling star that sparkles as it flies."},
	"jellybell": {"name": "Jellybell", "cost": 1300, "kind": "cute", "detail": "A tiny pink jellyfish with a happy face and drifting tentacles."},
	"maw": {"name": "The Maw", "cost": 1700, "kind": "scary", "detail": "A floating set of jaws with a glowing throat. It has three eyes and no face."},
	"widow": {"name": "Widow", "cost": 2200, "kind": "scary", "detail": "A black spider drone with a red hourglass and a cluster of red eyes."},
	"lantern": {"name": "Lantern reaper", "cost": 2600, "kind": "scary", "detail": "A hooded thing with no face, only eyes, and a lantern that never goes out."},
}
var companion := "wingman"
var manta_owned := false
## Companions bought (sf107; the Wingman is always there, the manta keeps its own unlock).
var companions_owned: Array = []
var graphics := "auto"
var auto_low := -1
var frame_stats := false
## Touch sensitivity, % (50, 75 or 100; see mobile_controls.gd).
## Touch sensitivity: 50 is the original thumb pad, the default (sf73). Saved as [settings] touch2;
## the old "touch" key (default 100 since sf62) is ignored, so every pilot starts back on the original.
var touch_sens := 50

func purchase_item(item: String) -> bool:
	if not ITEMS.has(item) or int(items.get(item, 0)) >= 1 or credits < ITEMS[item].cost: return false
	var price: int = ITEMS[item].cost
	credits -= price
	items[item] = int(items.get(item, 0)) + 1
	if not save_profile():
		credits += price
		items[item] -= 1
		return false
	return true

func consume_items(save_now: bool = true) -> Dictionary:
	var equipped := items.duplicate()
	items = {"missile": 0, "laser": 0, "shield": 0, "bomb": 0, "ice": 0}
	if save_now and not save_profile():
		items = equipped
		return {"missile": 0, "laser": 0, "shield": 0, "bomb": 0, "ice": 0}
	return equipped
## Upgrade tiers of the selected ship.
var levels: Dictionary:
	get:
		return ship_levels[ship]
var path := "user://pilot.cfg"

func _init() -> void:
	for id in LEGACY_SHIPS:
		ship_levels[id] = {"damage": 0, "rate": 0, "hull": 0, "speed": 0}

## --- ships --------------------------------------------------------------------------------
func stats(id: String = "") -> Dictionary:
	return gear_stats(equipment) if id.is_empty() else SHIPS[id]

## (sf128) The highest level cleared in `w` (0 if none), the highest level open to fly there, and the
## level to fly next (the one last picked, else level 1).
func world_level(w: int) -> int:
	return clampi(int(world_levels.get(w, 1 if cleared.has(w) else 0)), 0, LEVELS)

func level_open(w: int) -> int:
	return mini(LEVELS, world_level(w) + 1)

func level_pick(w: int) -> int:
	return clampi(int(level_picks.get(w, 1)), 1, level_open(w))

func set_level_pick(w: int, l: int) -> void:
	level_picks[w] = clampi(l, 1, level_open(w))

## (sf128) Level `l` of world `w` cleared: it counts as the world cleared, opens the next level and
## picks it for next time.
func mark_level(w: int, l: int) -> void:
	if w < 1 or w > WORLD_COUNT or l < 1 or l > LEVELS: return
	if not cleared.has(w):
		cleared.append(w)
		cleared.sort()
	if l > world_level(w): world_levels[w] = l
	# (The next time it flies the next level, unless a higher one was picked.)
	if int(level_picks.get(w, 1)) <= l: level_picks[w] = mini(LEVELS, l + 1)
	save_profile()

## A world counts as cleared once all five of its sectors are beaten.
func mark_cleared(value: int) -> void:
	if cleared.has(value) or value < 1 or value > WORLD_COUNT: return
	cleared.append(value)
	cleared.sort()
	save_profile()

## Ace paint: every system of that ship at its top tier.
func is_ace(id: String = "") -> bool:
	var lv: Dictionary = ship_levels[ship if id.is_empty() else id]
	for track in TRACKS:
		if int(lv[track]) < CATALOG[track].costs.size(): return false
	return true

func track_name(track: String) -> String:
	return String(stats().weapon) if track == "damage" else String(CATALOG[track].name)

func hitbox() -> float:
	return float(stats().hitbox)
var save_error := ""

func level(track: String) -> int:
	return int(levels.get(track, 0))

func cost(track: String) -> int:
	if not CATALOG.has(track) or level(track) >= CATALOG[track].costs.size():
		return -1
	return CATALOG[track].costs[level(track)]

func purchase(track: String) -> bool:
	var price := cost(track)
	if price < 0 or credits < price:
		return false
	credits -= price
	levels[track] += 1
	if not save_profile():
		credits += price
		levels[track] -= 1
		return false
	return true

func award(amount: int) -> void:
	credits += maxi(0, amount)
	save_profile()

func max_hull() -> int:
	return int(stats().hull) + level("hull")

func move_speed() -> float:
	return float(stats().speed) + 30.0 * level("speed")

func shot_damage() -> int:
	return int(stats().damage) + level("damage")

func shot_interval(twin: bool) -> float:
	return float(stats().interval) * (0.11/0.15 if twin else 1.0) / (1.0 + 0.15 * level("rate"))

func load_profile() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var config := ConfigFile.new()
	if config.load(path) != OK:
		save_error = "Could not read pilot save. Progress is in memory only."
		return
	var value: Variant = config.get_value("pilot", "credits", 0)
	if value is int:
		credits = clampi(value, 0, 999999999)
	value = config.get_value("pilot", "world", 1)
	if value is int:
		world = clampi(value, 1, WORLD_COUNT)
	value = config.get_value("pilot", "owned", ["kestrel"])
	if value is Array:
		owned = ["kestrel"]
		for id in value:
			if id is String and LEGACY_SHIPS.has(id) and not owned.has(id): owned.append(id)
	value = config.get_value("pilot", "cleared", [])
	if value is Array:
		cleared = []
		for w in value:
			# (Until sf70 only worlds 1–9 were kept here, so clearing 10–12 was lost on restart.)
			if w is int and w >= 1 and w <= WORLD_COUNT and not cleared.has(w): cleared.append(w)
		cleared.sort()
	# (sf128) Levels cleared and picked per world (older saves: none; a cleared world is level 1).
	world_levels = {}
	level_picks = {}
	for pair in [["levels", world_levels], ["level_picks", level_picks]]:
		value = config.get_value("pilot", pair[0], {})
		if value is Dictionary:
			for w in value:
				var l = value[w]
				if w is int and w >= 1 and w <= WORLD_COUNT and l is int and l >= 0 and l <= LEVELS: pair[1][w] = l
	for w in cleared:
		if int(world_levels.get(w, 0)) < 1: world_levels[w] = 1
	value = config.get_value("pilot", "ship", "kestrel")
	ship = value if value is String and owned.has(value) else "kestrel"
	for id in LEGACY_SHIPS:
		for track in TRACKS:
			value = config.get_value(section(id), track, 0)
			if value is int:
				ship_levels[id][track] = clampi(value, 0, CATALOG[track].costs.size())
	for item in ITEMS:
		value = config.get_value("items", item, 0)
		if value is int: items[item] = clampi(value,0,1)
	# (Saves from before sf67 kept only "quality"; everyone starts on AUTO.)
	value = config.get_value("tower", "best", 0)
	tower_best = maxi(0, value) if value is int else 0
	for key in ["last", "streak", "best", "best_day"]:
		value = config.get_value("daily", key, 0)
		if value is int: set("daily_" + key, maxi(0, value))
	for key in ["week", "best", "paid"]:
		value = config.get_value("rush", key, 0)
		if value is int: set("rush_" + key, maxi(0, value))
	value = config.get_value("companion", "slot", "wingman")
	companion = value if value is String and COMPANIONS.has(value) else "wingman"
	value = config.get_value("companion", "manta", false)
	manta_owned = value is bool and value
	value = config.get_value("companion", "owned", [])
	companions_owned = []
	if value is Array:
		for id in value:
			if id is String and COMPANIONS.has(id) and id not in ["wingman", "manta"] and not companions_owned.has(id): companions_owned.append(id)
	if not companion_owned(companion): companion = "wingman"
	value = config.get_value("tutorial", "seen", [])
	if value is Array:
		hints_seen = []
		for h in value:
			if h is String and not hints_seen.has(h): hints_seen.append(h)
	value = config.get_value("settings", "graphics", "auto")
	graphics = value if value is String and value in ["auto", "high", "low"] else "auto"
	value = config.get_value("settings", "auto_low", -1)
	auto_low = value if value is int and value in [-1, 0, 1] else -1
	value = config.get_value("settings", "frame_stats", false)
	frame_stats = value is bool and value
	value = config.get_value("settings", "touch2", 50)
	touch_sens = value if value is int and value in [50, 75, 100] else 50
	# (sf107) The checkpoint first: converting old equipment saves the pilot, checkpoint included.
	value = config.get_value("run", "checkpoint", {})
	checkpoint = value if value is Dictionary else {}
	load_equipment(config)

## The Kestrel keeps the original [upgrades] section so older saves load unchanged.
static func section(id: String) -> String:
	return "upgrades" if id == "kestrel" else "upgrades_" + id

func save_profile() -> bool:
	# Empty path creates an isolated in-memory profile for automated tests/previews.
	if path.is_empty():
		return true
	# Preserve an unreadable save so it can be recovered instead of overwriting it.
	if save_error.begins_with("Could not read"):
		return false
	var config := ConfigFile.new()
	config.set_value("pilot", "version", 3)
	config.set_value("run", "checkpoint", checkpoint)
	config.set_value("gear", "version", 2)
	config.set_value("gear", "owned", gear_owned)
	for slot in SLOTS: config.set_value("gear", slot, equipment[slot])
	config.set_value("pilot", "credits", credits)
	config.set_value("pilot", "world", world)
	config.set_value("pilot", "ship", ship)
	config.set_value("pilot", "owned", owned)
	config.set_value("pilot", "cleared", cleared)
	config.set_value("pilot", "levels", world_levels)
	config.set_value("pilot", "level_picks", level_picks)
	for item in ITEMS: config.set_value("items",item,int(items.get(item, 0)))
	config.set_value("tower", "best", tower_best)
	for key in ["last", "streak", "best", "best_day"]: config.set_value("daily", key, int(get("daily_" + key)))
	for key in ["week", "best", "paid"]: config.set_value("rush", key, int(get("rush_" + key)))
	config.set_value("tutorial", "seen", hints_seen)
	config.set_value("companion", "slot", companion)
	config.set_value("companion", "manta", manta_owned)
	config.set_value("companion", "owned", companions_owned)
	config.set_value("settings", "graphics", graphics)
	config.set_value("settings", "auto_low", auto_low)
	config.set_value("settings", "frame_stats", frame_stats)
	config.set_value("settings", "touch2", touch_sens)
	for id in SHIP_ORDER:
		for track in TRACKS:
			config.set_value(section(id), track, int(ship_levels[id][track]))
	var err := config.save(path + ".tmp")
	if err == OK:
		err = DirAccess.rename_absolute(path + ".tmp", path)
	save_error = "" if err == OK else "Save unavailable. Shards kept for this session; purchases disabled."
	return err == OK
## (sf107, Jim: "I want loadout to be totally for aesthetics") The loadout is looks only. Every
## Kestrel flies the Pulse cannon on the Standard hull's figures (100 HP, 340 speed); what the
## shards buy is how it looks:
##   (sf109, Jim: "Remove the weapon from loadout. The bullet appearance should depend on the hull")
##   the Pulse cannon is the only weapon entry; each hull brings its own radiant bolts, missiles and
##   laser (ship_art.gd PAINTS);
##   hulls: (sf108, Jim: "Change the hull designs… some can be alien ships") six designs of
##          their own, two human and four alien, each with its own art and flame ("paint", see
##          ship_art.gd PAINTS); they fly exactly as the Standard hull.
## Utilities are gone (no shard bonus, no dash drive, no Halo); equipment.utility stays "none" so
## older code paths read a value. Parts bought before sf107 were refunded (LEGACY_GEAR).
const GEAR := {
	"wayfarer": {"slot":"hull", "name":"Wayfarer", "cost":1250, "detail":"A weathered disc freighter with a split bow and an offset cockpit.", "hp":5, "speed":340.0, "radius":1.0, "paint":"wayfarer", "kind":"human"},
	"pulse": {"slot":"weapon", "name":"Pulse cannon", "cost":0, "detail":"The one gun. Its shots come with the hull.", "mode":"kestrel", "pod":"pulse", "bolt":[Color(0.18, 0.86, 1.0, 0.95), Color(0.62, 1.0, 1.0)]},
	"standard": {"slot":"hull", "name":"Standard hull", "cost":0, "detail":"Gunmetal plating with teal trim.", "hp":5, "speed":340.0, "radius":1.0, "paint":"standard"},
	"raptor": {"slot":"hull", "name":"Raptor", "cost":600, "detail":"A swept-fin interceptor in white and racing orange.", "hp":5, "speed":340.0, "radius":1.0, "paint":"raptor", "kind":"human"},
	"rocket": {"slot":"hull", "name":"Retro rocket", "cost":800, "detail":"A red-and-white fin rocket from the golden age, porthole and all.", "hp":5, "speed":340.0, "radius":1.0, "paint":"rocket", "kind":"human"},
	"ark": {"slot":"hull", "name":"Solar ark", "cost":1100, "detail":"A gold cruiser with a blazing sun ring and solar sails.", "hp":5, "speed":340.0, "radius":1.0, "paint":"ark", "kind":"human"},
	"packrat": {"slot":"hull", "name":"Packrat", "cost":1250, "detail":"A battered salvage hauler: yellow cab, cargo crates, a roof crane.", "hp":5, "speed":340.0, "radius":1.0, "paint":"packrat", "kind":"human"},
	"saucer": {"slot":"hull", "name":"Saucer", "cost":1400, "detail":"A chrome flying saucer, its underside ringed with lights.", "hp":5, "speed":340.0, "radius":1.0, "paint":"saucer", "kind":"alien"},
	"shark": {"slot":"hull", "name":"Sky shark", "cost":1600, "detail":"A gunship painted as a shark: grey back, white belly, a grin of teeth.", "hp":5, "speed":340.0, "radius":1.0, "paint":"shark", "kind":"human"},
	"hive": {"slot":"hull", "name":"Hive drone", "cost":1800, "detail":"A living insect ship: compound eyes, banded abdomen, wings.", "hp":5, "speed":340.0, "radius":1.0, "paint":"hive", "kind":"alien"},
	"koi": {"slot":"hull", "name":"Star koi", "cost":2000, "detail":"A white star-koi with orange patches and flowing fins.", "hp":5, "speed":340.0, "radius":1.0, "paint":"koi", "kind":"alien"},
	"squid": {"slot":"hull", "name":"Void squid", "cost":2400, "detail":"An organic deep-space squid trailing glowing tentacles.", "hp":5, "speed":340.0, "radius":1.0, "paint":"squid", "kind":"alien"},
	"whale": {"slot":"hull", "name":"Star whale", "cost":2800, "detail":"A deep-blue whale of the void, its back dusted with glowing stars.", "hp":5, "speed":340.0, "radius":1.0, "paint":"whale", "kind":"alien"},
	"seraph": {"slot":"hull", "name":"Crystal seraph", "cost":3000, "detail":"A faceted alien gem ship bristling with prismatic spikes.", "hp":5, "speed":340.0, "radius":1.0, "paint":"seraph", "kind":"alien"},
	"reaper": {"slot":"hull", "name":"Bone reaper", "cost":3600, "detail":"A ship of bone: a skull prow, a spine and ribs round a glowing soul.", "hp":5, "speed":340.0, "radius":1.0, "paint":"reaper", "kind":"alien"},
	"wyrm": {"slot":"hull", "name":"Ember wyrm", "cost":4500, "detail":"A crimson dragon with horns, bat wings and a spined tail.", "hp":5, "speed":340.0, "radius":1.0, "paint":"wyrm", "kind":"alien"},
}
## What the old (pre-sf107) parts cost: an old save's are refunded once, in full, then dropped.
## (sf108: the sf107 repainted hulls, replaced by real designs, are refunded the same way; sf109:
## so are the weapon skins, as a ship's shots now come with its hull.)
const LEGACY_GEAR := {"needle": 900, "shell": 1500, "wave": 2200, "lance": 3000, "light": 700, "heavy": 1000, "salvage": 0, "dash": 900, "halo": 1800,
	"aurora": 600, "gold": 1100, "nebula": 1600, "ember": 2200, "prism": 3000,
	"ion": 700, "solar": 1200, "tide": 1800, "starlance": 2600}
const SLOTS := ["weapon", "hull"]
var equipment := {"weapon":"pulse", "hull":"standard", "utility":"none"}
var gear_owned: Array = ["pulse", "standard"]
var migration_notice := ""

func weapon_mode() -> String:
	return "kestrel"

## Every loadout flies the same: the Pulse cannon on the Standard hull (sf107).
func gear_stats(_loadout: Dictionary = {}) -> Dictionary:
	var result: Dictionary = SHIPS["kestrel"].duplicate(true)
	var armor: Dictionary = GEAR["standard"]
	result.hull = armor.hp
	result.speed = armor.speed
	result.hitbox = armor.radius
	result.name = "KESTREL"
	result.role = "PULSE CANNON"
	return result

func equip_gear(id: String) -> bool:
	if not GEAR.has(id) or not gear_owned.has(id): return false
	var previous: Dictionary = equipment.duplicate()
	equipment[GEAR[id].slot] = id
	if save_profile(): return true
	equipment = previous
	return false

## (sf131) Looks with a goal (unlocks.gd) are earned or come with the supporter pack, never bought
## with shards; Unlocks.grant() adds them to gear_owned / companions_owned.
const Unlocks = preload("res://scripts/unlocks.gd")

func buy_gear(id: String) -> bool:
	if Unlocks.earned(id): return false
	if not GEAR.has(id) or gear_owned.has(id) or credits < GEAR[id].cost: return false
	credits -= GEAR[id].cost
	gear_owned.append(id)
	if save_profile(): return true
	credits += GEAR[id].cost
	gear_owned.erase(id)
	return false

## (sf107) Old parts out, their shards back: run after every load. Returns the refund.
func migrate_cosmetic(legacy: Array) -> int:
	var refund := 0
	for id in legacy:
		if LEGACY_GEAR.has(id): refund += int(LEGACY_GEAR[id])
	for id in gear_owned.duplicate():
		if not GEAR.has(id):
			if LEGACY_GEAR.has(id) and not legacy.has(id): refund += int(LEGACY_GEAR[id])
			gear_owned.erase(id)
	for id in ["pulse", "standard"]:
		if not gear_owned.has(id): gear_owned.insert(0, id)
	for slot in SLOTS:
		if not GEAR.has(equipment.get(slot, "")) or not gear_owned.has(equipment[slot]): equipment[slot] = "pulse" if slot == "weapon" else "standard"
	equipment.utility = "none"
	# A saved sector from before still resumes, in the new loadout.
	if checkpoint.get("equipment") is Dictionary:
		var eq: Dictionary = checkpoint.equipment
		for slot in SLOTS:
			if not GEAR.has(eq.get(slot, "")) or not gear_owned.has(eq.get(slot, "")): eq[slot] = equipment[slot]
		eq.utility = "none"
	credits += refund
	return refund

func load_equipment(config: ConfigFile) -> void:
	var version: Variant = config.get_value("gear", "version", 0)
	if version is int and version >= 1:
		var legacy := []
		var saved: Variant = config.get_value("gear", "owned", [])
		if saved is Array:
			for id in saved:
				if not id is String: continue
				if GEAR.has(id) and not gear_owned.has(id): gear_owned.append(id)
				elif LEGACY_GEAR.has(id) and not legacy.has(id): legacy.append(id)
		for slot in SLOTS:
			var id: Variant = config.get_value("gear", slot, equipment[slot])
			if id is String and GEAR.has(id) and GEAR[id].slot == slot and gear_owned.has(id): equipment[slot] = id
		ship = "kestrel"
		if version == 1 or not legacy.is_empty():
			var refund := migrate_cosmetic(legacy)
			var skins: bool = legacy.any(func(id): return id in ["ion", "solar", "tide", "starlance"])
			if refund > 0: migration_notice = ("The loadout is now looks only. Old parts refunded: %d shards." if version == 1 else ("Each hull now brings its own shots. Your weapon skins were refunded: %d shards." if skins else "New hull designs are in. Your old hull paints were refunded: %d shards.")) % refund
			save_profile()
		return
	# Preserve the original file before the first conversion; never overwrite the backup.
	if not path.is_empty() and not FileAccess.file_exists(path + ".pre-gear.bak"):
		if DirAccess.copy_absolute(path, path + ".pre-gear.bak") != OK:
			save_error = "Could not read or back up legacy save. Conversion deferred."
			return
	# (Ships, sf85 → gear → sf107 looks: the old ships' parts and upgrades all come back as shards.)
	var grants := {"kestrel":[], "wren":["needle","light","dash"], "bastion":["shell","heavy"], "wraith":["wave"], "seraph":["lance","halo"]}
	var legacy := []
	for id in owned:
		for gear in grants[id]:
			if not legacy.has(gear): legacy.append(gear)
	var upgrades := 0
	for id in LEGACY_SHIPS:
		for track in TRACKS:
			for tier in range(int(ship_levels[id][track])): upgrades += CATALOG[track].costs[tier]
			ship_levels[id][track] = 0
	credits += upgrades
	var refund := upgrades + migrate_cosmetic(legacy)
	ship = "kestrel"
	migration_notice = "The loadout is now looks only. Old ships, parts and upgrades refunded: %d shards." % refund
	save_profile()

## --- companion (sf100) -----------------------------------------------------------------------------
## The manta is available once bought, or once MANTA_WORLD has been cleared.
func manta_unlocked() -> bool:
	return manta_owned or cleared.has(MANTA_WORLD)

## The one-time purchase (nothing is spent if it is already unlocked).
func buy_manta() -> bool:
	if Unlocks.earned("manta"): return false
	if manta_unlocked() or credits < MANTA_COST: return false
	credits -= MANTA_COST
	manta_owned = true
	if save_profile(): return true
	credits += MANTA_COST
	manta_owned = false
	return false

## Whether a companion can fly: the Wingman always, the manta once unlocked, the rest once bought.
func companion_owned(id: String) -> bool:
	if id == "wingman": return true
	if id == "manta": return manta_unlocked()
	return companions_owned.has(id)

## Buys a companion once (nothing is spent if it is already owned).
func buy_companion(id: String) -> bool:
	if id == "manta": return buy_manta()
	if Unlocks.earned(id): return false
	if not COMPANION_INFO.has(id) or companion_owned(id): return false
	var price: int = COMPANION_INFO[id].cost
	if credits < price: return false
	credits -= price
	companions_owned.append(id)
	if save_profile(): return true
	credits += price
	companions_owned.erase(id)
	return false

## Puts an owned companion in the companion slot.
func set_companion(id: String) -> bool:
	if not COMPANIONS.has(id) or not companion_owned(id): return false
	var previous := companion
	companion = id
	if save_profile(): return true
	companion = previous
	return false

## The manta's markings (0–3), from worlds cleared: visual only, it never grows.
func manta_markings() -> int:
	return clampi(cleared.size() / 3, 0, 3)

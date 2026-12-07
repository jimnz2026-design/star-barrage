extends RefCounted
## (sf148, Jim: "Make skills and armories member of the hull class so that the animations will be
## easier to implement for the future hulls and skills") A hull, and the looks of everything it
## carries. One object per hull (hull_registry.gd), picked up by the game as it draws:
##   shots          — its bolts (hulls/shots.gd): colours, radiant streak, prism tint, muzzle.
##   armory[name]   — each ARMORY supply's look: "missile", "laser", "bomb", "shield", "ice"
##                    (hulls/armory/*.gd).
##   skills[id]     — each skill's and fusion's look (hulls/skills/*.gd), made the first time it is
##                    asked for: skill(id).
## Its colours come from ship_art.gd (ARSENAL: shots, hits, missiles, lasers; PAINTS: engine flame),
## so a hull that only needs new colours needs only its rows there.
##
## A NEW HULL: add its GEAR row (progression.gd), its PAINTS and ARSENAL rows (ship_art.gd), and a
## script here extending this one, listed in hull_registry.gd SCRIPTS. In its setup() it changes
## what it wants different, and nothing else:
##     extends "res://scripts/hulls/hull.gd"
##     func setup() -> void:
##         motif = "flame"                                   # its family's shapes (below)
##         armory.shield.style = "ribs"                      # (or just its shield in another one)
##         armory.bomb = MyBomb.new(self)                    # a whole new bomb look
##         skills["orbiters"] = MyDrones.new(self)           # its own orbiters
## A NEW SKILL LOOK: a script in hulls/skills extending skill.gd (or fusion.gd), listed in
## SKILL_LOOKS below; every hull then has it, and any hull can swap its own in. (sf151) The look says
## where and when it draws (skill.gd layer, shot_flag, mark); the game draws whatever the build
## holds through looks(), shot_looks() and marks() here, without naming any skill.
const Art = preload("res://scripts/ship_art.gd")
const Look = preload("res://scripts/hulls/look.gd")
const Shots = preload("res://scripts/hulls/shots.gd")
const MissileLook = preload("res://scripts/hulls/armory/missile.gd")
const LaserLook = preload("res://scripts/hulls/armory/laser.gd")
const BombLook = preload("res://scripts/hulls/armory/bomb.gd")
const ShieldLook = preload("res://scripts/hulls/armory/shield.gd")
const IceLook = preload("res://scripts/hulls/armory/ice.gd")
const SkillLook = preload("res://scripts/hulls/skills/skill.gd")
const FusionLook = preload("res://scripts/hulls/skills/fusion.gd")
const Skills = preload("res://scripts/skills.gd")
## Each skill or fusion with a look of its own (the rest draw nothing of their own, or only the
## default pick cue: skill.gd). (sf151) Monster marks draw in this order (embers under frost).
const SKILL_LOOKS := {
	"orbiters": preload("res://scripts/hulls/skills/orbiters.gd"),
	"wingman": preload("res://scripts/hulls/skills/wingman.gd"),
	"turret": preload("res://scripts/hulls/skills/turret.gd"),
	"deflector": preload("res://scripts/hulls/skills/deflector.gd"),
	"burn": preload("res://scripts/hulls/skills/burn.gd"),
	"freeze": preload("res://scripts/hulls/skills/freeze.gd"),
	"chain": preload("res://scripts/hulls/skills/chain.gd"),
	"ricochet": preload("res://scripts/hulls/skills/ricochet.gd"),
	"rapid": preload("res://scripts/hulls/skills/rapid.gd"),
	"seekers": preload("res://scripts/hulls/skills/seekers.gd"),
	"tesla": preload("res://scripts/hulls/skills/tesla.gd"),
	"wildfire": preload("res://scripts/hulls/skills/wildfire.gd"),
	"reflector": preload("res://scripts/hulls/skills/reflector.gd"),
	"comet": preload("res://scripts/hulls/skills/comet.gd"),
}

## (sf150) The burning colours a cold fire leans to.
const BURN := Color(1.0, 0.5, 0.12)
const BURN_HOT := Color(1.0, 0.92, 0.6)

## (sf150) Is c a hot colour (red to amber, not washed out)?
static func warm(c: Color) -> bool:
	return (c.h < 0.13 or c.h > 0.93) and c.s > 0.35

## The hull's id (progression.gd GEAR) and its paint (ship_art.gd PAINTS / ARSENAL key).
var id := "standard"
var paint := "standard"
var arsenal: Dictionary = {}
var flames: Dictionary = {}
## (sf149, Jim: "make skills animations depend on the hull") Its family, the shapes everything it
## carries takes (its shield's pattern, its drones, its rings: skills/motif_art.gd):
##   "hex" built by people (panels, drones in its livery), "ripple" sea creatures (bubbles, jellies),
##   "comb" the hive (cells, wasps), "facets" crystal (shards), "ribs" bone (soul wisps, ribs),
##   "flame" the dragon (fireballs, flickering fire).
var motif := "hex"
## (sf149) Its skills' colours: main, light (its bolts' rim and centre), hit, fire and fire_hot
## (its missiles' flame: what burns, in its own fire), engine and engine_hot (its engine's flame),
## and its livery (its missiles' paint: body, nose, fin, band).
## (sf150) burn, burn_hot: what it sets alight burns in these. Its own fire when that is a hot colour;
## otherwise orange with a touch of its fire (a cold or mint fire would not read as burning, and mint
## means pickups and recovery).
var pal := {}
var shots: RefCounted
var armory := {}
var skills := {}
## (sf151) The looks of what the build holds, by layer, and [field, look] pairs for its shots;
## rebuilt when the build changes (_held: the build they were made for). The marks: [field, look]
## for every look that marks monsters, held or not.
var _held := -1
var _layers := {}
var _shot_looks: Array = []
var _marks: Array = []
## (sf154) Its drones' shapes, worked out once each (skills/motif_art.gd drone).
var stamps := {}

func _init(hull_id: String = "standard", paint_key: String = "standard") -> void:
	id = hull_id
	paint = paint_key
	arsenal = Art.ARSENAL.get(paint, Art.ARSENAL.standard)
	flames = Art.PAINTS.get(paint, Art.PAINTS.standard)
	var m: Dictionary = arsenal.missile
	pal = {"main": Color(arsenal.bolt[0], 1.0), "light": Color(arsenal.bolt[1], 1.0), "hit": hit_colour(),
		"fire": m.flame, "fire_hot": m.hot, "engine": flames.flame, "engine_hot": flames.hot,
		"body": m.body, "nose": m.nose, "fin": m.fin, "band": m.band}
	pal.burn = m.flame if warm(m.flame) else BURN.lerp(m.flame, 0.25)
	pal.burn_hot = m.hot if warm(m.flame) else BURN_HOT.lerp(m.hot, 0.3)
	shots = Shots.new(self)
	armory = {
		"missile": MissileLook.new(self),
		"laser": LaserLook.new(self),
		"bomb": BombLook.new(self),
		"shield": ShieldLook.new(self),
		"ice": IceLook.new(self),
	}
	setup()
	if armory.shield.style == "": armory.shield.style = motif
	for skill_id in SKILL_LOOKS:
		var look: RefCounted = skill(skill_id)
		if look.mark() != "": _marks.append([look.mark(), look])

## A hull's own changes to its looks (override in its script).
func setup() -> void:
	pass

## The look of skill or fusion `skill_id` on this hull.
func skill(skill_id: String) -> RefCounted:
	var look: RefCounted = skills.get(skill_id)
	if look == null:
		var script: GDScript = SKILL_LOOKS.get(skill_id, FusionLook if Skills.FUSIONS.has(skill_id) else SkillLook)
		look = script.new(self)
		look.id = skill_id
		skills[skill_id] = look
	elif look.id == "":
		look.id = skill_id
	return look

## (sf151) The looks of the build's skills and fusions that draw in `where` (skill.gd layer), in order.
func looks(build, where: String) -> Array:
	_hold(build)
	return _layers.get(where, [])

## (sf151) [shot field, look] for each held look that draws over the player's shots.
func shot_looks(build) -> Array:
	_hold(build)
	return _shot_looks

## (sf151) [monster field, look] for each look that marks monsters (burning, chilled).
func marks() -> Array:
	return _marks

## Sorts the build's looks into their layers when the build has changed.
func _hold(build) -> void:
	var key := hash([build.levels, build.fusions_off, build.hive_specialty, build.hive_builds])
	if key == _held: return
	_held = key
	_layers = {}
	_shot_looks = []
	var held: Array = []
	for skill_id in build.levels:
		var look: RefCounted = skill(String(skill_id))
		if look.active(build): held.append(look)
	for fusion_id in Skills.FUSIONS:
		var look: RefCounted = skill(fusion_id)
		if look.active(build): held.append(look)
	held.sort_custom(func(a, b): return a.order() < b.order())
	for look in held:
		if look.layer() != "":
			if not _layers.has(look.layer()): _layers[look.layer()] = []
			_layers[look.layer()].append(look)
		if look.shot_flag() != "": _shot_looks.append([look.shot_flag(), look])

## --- its colours ----------------------------------------------------------------------------------
## Its bolts' body and core colours.
func bolt() -> Array:
	return arsenal.bolt
## Its missiles' paint (body, shine, nose, fin, band, flame, hot).
func missile_paint() -> Dictionary:
	return arsenal.missile
## Its laser's three colours (a seraph's turn through the rainbow over time).
func laser_colours(clock: float) -> Array:
	return Art.laser_colours(arsenal, clock)
## Its shots' hit colour.
func hit_colour() -> Color:
	return arsenal.get("hit", Color(0.45, 0.93, 1.0))
## Prism (rainbow) shots?
func prism() -> bool:
	return arsenal.get("prism", false)
## (sf149) Colour c as drawn at p (a prism hull's turn through the rainbow; the rest, c).
func tint(c: Color, p: Vector2, clock: float) -> Color:
	return Color(c * Art.prism_tint(p, clock), c.a) if prism() else c

extends RefCounted
## The player's ship (sf100): the modular Kestrel, composed in flight from an atlas of parts
## (assets/kestrel-parts.png, built by the concept generator: see assets/ART_NOTES.md). Each
## 140×84 cell is one layer on the game's 1× pixel grid, drawn with a lighter in-flight metal and a
## dark 1-px outline:
##   0–2   hull    — standard, light, heavy (airframe, split tail, engine block, plates, cockpit)
##   3–7   weapon  — the chin pod: pulse, needle, shell, wave, lance
##   8–10  utility — the spine mount: salvage scanner, dash drive, Halo generator
##   11–16 the sf108 hull designs; 17–22 the sf110 batch (scratchpad cos/hulls2.py); 23 the sf112
##         Packrat freighter (cos/hulls3.py)
## The ship's body is centred 3 px above the point it is drawn at, so the chin pod's barrels sit on
## the shot line (MUZZLE: 3 px below the centre, as are the shots since sf100).
## (The old 96×56 per-upgrade-tier atlas, ship-kestrel.png, is no longer used: the upgrade tracks
## have been refunded and unbuyable since sf85. `levels` still lengthens the flame by its speed tier.)
const CELL := Vector2(140, 84)
const PARTS := preload("res://assets/kestrel-parts.png")
## (sf101) The mechanical Wingman's smaller copy: the same 11 layers at 0.6 size (84×50), so two
## wingmen no longer touch the ship's fins. Sizes under SMALL_BELOW draw with it.
const CELL_SMALL := Vector2(84, 50)
const PARTS_SMALL := preload("res://assets/kestrel-parts-small.png")
const SMALL_BELOW := 20.0
const SMALL_K := 0.6
const HULLS := ["standard", "light", "heavy"]
const WEAPONS := ["pulse", "needle", "shell", "wave", "lance"]
const UTILITIES := ["salvage", "dash", "halo"]
const Progression = preload("res://scripts/progression.gd")
## (sf107) The hulls' looks. (sf108) Each designed hull (scratchpad cos/hulls.py, raymarched side-on)
## has its own atlas cell (11–16), its picture in assets/hulls-big.png ("big": its cell there, 560×336
## = the 140×84 frame at 4×) for the menus, and its own engine: "nozzle" (from the ship's centre, 1×),
## "flame" size [length, half-height] and colours. The menu portraits include each hull’s fitted gun.
const BIG := preload("res://assets/hulls-big.png")
const BIG_CELL := Vector2(560, 336)
const PORTRAIT_COLUMNS := 4
const PAINTS := {
	"wayfarer": {"bounds": Rect2i(32, 40, 452, 236), "cell": 0, "texture": preload("res://assets/wayfarer.png"), "small_texture": preload("res://assets/wayfarer-small.png"), "portrait": preload("res://assets/wayfarer-big.png"), "nozzle": Vector2(-61, -3), "size": [13.0, 5.0], "flame": Color(0.43, 0.94, 0.9), "hot": Color(0.86, 1.0, 0.98)},
	"standard": {"bounds": Rect2i(72, 28, 388, 244), "cell": 0, "big": 13, "flame": Color(0.43, 0.94, 0.9), "hot": Color(0.86, 1.0, 0.98)},
	"raptor": {"bounds": Rect2i(40, 40, 420, 220), "cell": 11, "big": 0, "nozzle": Vector2(-58, -2), "size": [16.0, 5.0], "flame": Color(1.0, 0.62, 0.25), "hot": Color(1.0, 0.95, 0.8)},
	"ark": {"bounds": Rect2i(68, 32, 392, 228), "cell": 12, "big": 1, "nozzle": Vector2(-52, -4), "size": [14.0, 6.0], "flame": Color(1.0, 0.75, 0.3), "hot": Color(1.0, 0.97, 0.8)},
	"saucer": {"bounds": Rect2i(52, 72, 408, 168), "cell": 13, "big": 2, "nozzle": Vector2(-56, 2), "size": [8.0, 3.0], "flame": Color(0.45, 1.0, 0.6), "hot": Color(0.9, 1.0, 0.92)},
	"hive": {"bounds": Rect2i(36, 68, 424, 184), "cell": 14, "big": 3, "nozzle": Vector2(-57, 4), "size": [10.0, 3.5], "flame": Color(0.7, 1.0, 0.3), "hot": Color(0.95, 1.0, 0.8)},
	"squid": {"bounds": Rect2i(28, 80, 436, 192), "cell": 15, "big": 4, "nozzle": Vector2(-14, -4), "size": [22.0, 5.5], "flame": Color(0.45, 0.9, 1.0), "hot": Color(0.9, 1.0, 1.0)},
	"seraph": {"bounds": Rect2i(36, 56, 428, 228), "cell": 16, "big": 5, "nozzle": Vector2(-55, 0), "size": [14.0, 4.0], "flame": Color(0.85, 0.8, 1.0), "hot": Color(1.0, 1.0, 1.0)},
	# (sf110) The second batch (scratchpad cos/hulls2.py): cells 17-22, big 6-11.
	"rocket": {"bounds": Rect2i(68, 40, 392, 216), "cell": 17, "big": 6, "nozzle": Vector2(-52, -4), "size": [18.0, 6.0], "flame": Color(1.0, 0.6, 0.2), "hot": Color(1.0, 0.95, 0.75)},
	"shark": {"bounds": Rect2i(56, 12, 404, 220), "cell": 18, "big": 7, "nozzle": Vector2(-55, -8), "size": [16.0, 4.5], "flame": Color(0.5, 0.8, 1.0), "hot": Color(0.9, 0.97, 1.0)},
	"koi": {"bounds": Rect2i(48, 72, 416, 192), "cell": 19, "big": 8, "nozzle": Vector2(-57, -3), "size": [8.0, 3.0], "flame": Color(1.0, 0.75, 0.55), "hot": Color(1.0, 0.95, 0.9)},
	"whale": {"bounds": Rect2i(20, 76, 440, 184), "cell": 20, "big": 9, "nozzle": Vector2(-58, -5), "size": [9.0, 3.0], "flame": Color(0.5, 0.9, 1.0), "hot": Color(0.95, 1.0, 1.0)},
	"reaper": {"bounds": Rect2i(20, 76, 440, 176), "cell": 21, "big": 10, "nozzle": Vector2(-63, -7), "size": [12.0, 3.5], "flame": Color(0.4, 1.0, 0.85), "hot": Color(0.9, 1.0, 0.97)},
	"wyrm": {"bounds": Rect2i(20, 40, 444, 204), "cell": 22, "big": 11, "nozzle": Vector2(-64, -8), "size": [10.0, 3.0], "flame": Color(1.0, 0.5, 0.15), "hot": Color(1.0, 0.9, 0.5)},
	"packrat": {"bounds": Rect2i(44, 40, 416, 184), "cell": 23, "big": 12, "nozzle": Vector2(-58, -4), "size": [16.0, 6.0], "flame": Color(1.0, 0.7, 0.3), "hot": Color(1.0, 0.95, 0.8)},
}

## A hull's paint (the Standard hull's for anything unknown).
static func paint_of(gear: Dictionary) -> Dictionary:
	return PAINTS.get(paint_key(gear), PAINTS.standard)

## The paint id of a loadout's hull ("standard" for anything unknown).
static func paint_key(gear: Dictionary) -> String:
	var hull := String(gear.get("hull", "standard"))
	var key: String = Progression.GEAR[hull].get("paint", "standard") if Progression.GEAR.has(hull) else "standard"
	return key if PAINTS.has(key) else "standard"

## (sf109, Jim: "The bullet appearance should depend on the hull. Make it also radiant to convince
## players to buy" and "The armory weapon animations also changes depending on the hull") Every
## hull carries its own arsenal looks; the Pulse cannon is the only gun, so this is all a weapon is:
##   pod     — the chin pod drawn on it ("" for the alien hulls, which fire from an emitter glow)
##   bolt    — the plasma bolt [rim, centre]; shape [length, width] (× the stock bolt); radiant
##             0 plain, 1 a wide glow, 2 a wide glow and a corona round the head; prism: each bolt
##             takes its own rainbow hue
##   hit     — the splash where a bolt lands
##   missile — the rocket's paint, flame and blast; laser — the beam [outer, middle, core]
## Damage, rate, speed and hit tests are the same for every hull (shot_fx.gd only draws).
const ARSENAL := {
	"wayfarer": {"pod": "", "name": "Copper ion pulse", "bolt": [Color("f6ac77"), Color("cdfff1")], "shape": [1.2, 0.9], "radiant": 1,
		"hit": Color("f5cb97"), "missile": {"body": Color("d9ccc1"), "shine": Color("fff1d3"), "nose": Color("9ee7d5"), "fin": Color("566064"), "band": Color("b1734d"), "flame": Color("7fdacc"), "hot": Color("e9fff4")},
		"laser": [Color("825c54"), Color("ecac7a"), Color("dafff6")]},
	"standard": {"pod": "pulse", "name": "Cyan plasma", "bolt": [Color(0.18, 0.86, 1.0, 0.95), Color(0.62, 1.0, 1.0)], "shape": [1.0, 1.0], "radiant": 0,
		"hit": Color(0.45, 0.93, 1.0),
		"missile": {"body": Color("b6d6d5"), "shine": Color("edfff3"), "nose": Color("63c9c5"), "fin": Color("4d8494"), "band": Color("427383"), "flame": Color("f49d60"), "hot": Color("fff0af")},
		"laser": [Color(0.4, 1.0, 0.8), Color(0.65, 1.0, 0.85), Color(0.95, 1.0, 0.95)]},
	"raptor": {"pod": "needle", "name": "Afterburner tracers", "bolt": [Color(1.0, 0.5, 0.15, 0.95), Color(1.0, 0.9, 0.65)], "shape": [1.6, 0.95], "radiant": 1,
		"hit": Color(1.0, 0.72, 0.35),
		"missile": {"body": Color("f2f2f0"), "shine": Color("ffffff"), "nose": Color("ff7a2a"), "fin": Color("d85a1c"), "band": Color("2a2f38"), "flame": Color("ff8a3a"), "hot": Color("fff1c0")},
		"laser": [Color(1.0, 0.45, 0.1), Color(1.0, 0.7, 0.35), Color(1.0, 0.97, 0.85)]},
	"ark": {"pod": "shell", "name": "Sunfire orbs", "bolt": [Color(1.0, 0.72, 0.18, 0.95), Color(1.0, 0.97, 0.72)], "shape": [1.0, 1.5], "radiant": 2,
		"hit": Color(1.0, 0.86, 0.4),
		"missile": {"body": Color("e9c35a"), "shine": Color("fff3b8"), "nose": Color("fff0a0"), "fin": Color("a8741e"), "band": Color("7a4f12"), "flame": Color("ffb347"), "hot": Color("fffbe0")},
		"laser": [Color(1.0, 0.7, 0.15), Color(1.0, 0.88, 0.45), Color(1.0, 1.0, 0.9)]},
	"saucer": {"pod": "", "name": "Green rays", "bolt": [Color(0.3, 1.0, 0.45, 0.95), Color(0.85, 1.0, 0.85)], "shape": [1.1, 1.35], "radiant": 2,
		"hit": Color(0.5, 1.0, 0.6),
		"missile": {"body": Color("c9d3dc"), "shine": Color("ffffff"), "nose": Color("6dff8e"), "fin": Color("7d8b97"), "band": Color("ff5ea8"), "flame": Color("6dff8e"), "hot": Color("eaffef")},
		"laser": [Color(0.2, 1.0, 0.4), Color(0.55, 1.0, 0.65), Color(0.92, 1.0, 0.92)]},
	"hive": {"pod": "", "name": "Acid stingers", "bolt": [Color(0.72, 1.0, 0.12, 0.95), Color(1.0, 1.0, 0.6)], "shape": [1.5, 0.95], "radiant": 1,
		"hit": Color(0.85, 1.0, 0.35),
		"missile": {"body": Color("e8e23a"), "shine": Color("fffbb0"), "nose": Color("1d2a12"), "fin": Color("3d6b1c"), "band": Color("1d2a12"), "flame": Color("b6ff3a"), "hot": Color("f6ffd0")},
		"laser": [Color(0.6, 1.0, 0.1), Color(0.85, 1.0, 0.35), Color(1.0, 1.0, 0.85)]},
	"squid": {"pod": "", "name": "Void ink", "bolt": [Color(0.78, 0.3, 1.0, 0.95), Color(0.65, 1.0, 1.0)], "shape": [1.2, 1.35], "radiant": 2,
		"hit": Color(0.75, 0.55, 1.0),
		"missile": {"body": Color("8c3fd1"), "shine": Color("d9a8ff"), "nose": Color("ffe14d"), "fin": Color("5a2390"), "band": Color("3b1666"), "flame": Color("6fe6ff"), "hot": Color("e8ffff")},
		"laser": [Color(0.65, 0.25, 1.0), Color(0.55, 0.95, 1.0), Color(0.95, 1.0, 1.0)]},
	"seraph": {"pod": "", "name": "Prism shards", "bolt": [Color(0.95, 0.95, 1.0, 0.95), Color(1.0, 1.0, 1.0)], "shape": [1.4, 1.1], "radiant": 2, "prism": true,
		"hit": Color(0.92, 0.86, 1.0),
		"missile": {"body": Color("e6e9ff"), "shine": Color("ffffff"), "nose": Color("ffb0e6"), "fin": Color("a8c8ff"), "band": Color("b48cff"), "flame": Color("c8b4ff"), "hot": Color("ffffff")},
		"laser": [Color(0.8, 0.6, 1.0), Color(0.75, 0.95, 1.0), Color(1.0, 1.0, 1.0)]},
	# (sf110) The second batch.
	"rocket": {"pod": "wave", "name": "Ray-gun rings", "bolt": [Color(1.0, 0.25, 0.25, 0.95), Color(1.0, 0.92, 0.9)], "shape": [1.1, 1.25], "radiant": 1,
		"hit": Color(1.0, 0.5, 0.45),
		"missile": {"body": Color("f4f1ea"), "shine": Color("ffffff"), "nose": Color("e8302a"), "fin": Color("d42a24"), "band": Color("e8302a"), "flame": Color("ff9a3a"), "hot": Color("fff0c0")},
		"laser": [Color(1.0, 0.25, 0.2), Color(1.0, 0.6, 0.5), Color(1.0, 0.95, 0.92)]},
	"shark": {"pod": "lance", "name": "Rail slugs", "bolt": [Color(0.5, 0.72, 1.0, 0.95), Color(0.95, 0.98, 1.0)], "shape": [1.9, 0.75], "radiant": 1,
		"hit": Color(0.7, 0.85, 1.0),
		"missile": {"body": Color("7b8794"), "shine": Color("dfe6ee"), "nose": Color("f2f4f6"), "fin": Color("59636e"), "band": Color("c8202a"), "flame": Color("8fc8ff"), "hot": Color("f0f8ff")},
		"laser": [Color(0.35, 0.6, 1.0), Color(0.6, 0.8, 1.0), Color(0.95, 0.98, 1.0)]},
	"koi": {"pod": "", "name": "Pearl bubbles", "bolt": [Color(1.0, 0.6, 0.4, 0.95), Color(1.0, 0.98, 0.95)], "shape": [0.85, 1.45], "radiant": 2,
		"hit": Color(1.0, 0.8, 0.65),
		"missile": {"body": Color("fff8f0"), "shine": Color("ffffff"), "nose": Color("ff6a2a"), "fin": Color("ffb48a"), "band": Color("e8401c"), "flame": Color("ffb48a"), "hot": Color("fff4ea")},
		"laser": [Color(1.0, 0.5, 0.3), Color(1.0, 0.78, 0.6), Color(1.0, 0.98, 0.95)]},
	"whale": {"pod": "", "name": "Song waves", "bolt": [Color(0.3, 0.6, 1.0, 0.95), Color(0.8, 0.95, 1.0)], "shape": [1.2, 1.45], "radiant": 2,
		"hit": Color(0.55, 0.8, 1.0),
		"missile": {"body": Color("26478f"), "shine": Color("8fb8ff"), "nose": Color("bfe8ff"), "fin": Color("1a3266"), "band": Color("7fe8ff"), "flame": Color("7fe8ff"), "hot": Color("e8fbff")},
		"laser": [Color(0.2, 0.45, 1.0), Color(0.5, 0.8, 1.0), Color(0.92, 0.98, 1.0)]},
	"reaper": {"pod": "", "name": "Soul fire", "bolt": [Color(0.3, 1.0, 0.8, 0.95), Color(0.92, 1.0, 0.97)], "shape": [1.35, 1.05], "radiant": 2,
		"hit": Color(0.55, 1.0, 0.85),
		"missile": {"body": Color("e6dcc0"), "shine": Color("fffaf0"), "nose": Color("5affd8"), "fin": Color("a89c80"), "band": Color("3a3428"), "flame": Color("5affd8"), "hot": Color("eafff8")},
		"laser": [Color(0.2, 0.9, 0.7), Color(0.55, 1.0, 0.85), Color(0.92, 1.0, 0.97)]},
	"wyrm": {"pod": "", "name": "Dragonfire", "bolt": [Color(1.0, 0.3, 0.08, 0.95), Color(1.0, 0.88, 0.45)], "shape": [1.35, 1.5], "radiant": 2,
		"hit": Color(1.0, 0.6, 0.25),
		"missile": {"body": Color("b81c14"), "shine": Color("ff7a4a"), "nose": Color("ffd24a"), "fin": Color("7a120c"), "band": Color("ffd24a"), "flame": Color("ff7a1a"), "hot": Color("fff0a0")},
		"laser": [Color(1.0, 0.35, 0.05), Color(1.0, 0.65, 0.2), Color(1.0, 0.95, 0.7)]},
	# (sf112) The Packrat freighter: hazard-amber scrap flak from its twin-barrel pod.
	"packrat": {"pod": "shell", "name": "Scrap flak", "bolt": [Color(1.0, 0.68, 0.12, 0.95), Color(1.0, 0.96, 0.72)], "shape": [0.95, 1.3], "radiant": 1,
		"hit": Color(1.0, 0.78, 0.35),
		"missile": {"body": Color("f2bf1e"), "shine": Color("fff0a0"), "nose": Color("1c1c20"), "fin": Color("a8331c"), "band": Color("1c1c20"), "flame": Color("ffb24a"), "hot": Color("fff2c8")},
		"laser": [Color(1.0, 0.6, 0.1), Color(1.0, 0.8, 0.35), Color(1.0, 0.97, 0.85)]},
}

## A loadout's arsenal looks (its hull's).
static func arsenal_of(gear: Dictionary) -> Dictionary:
	return ARSENAL.get(paint_key(gear), ARSENAL.standard)

## The chin pod a loadout's hull carries ("" for none).
static func pod_for(gear: Dictionary) -> String:
	return String(arsenal_of(gear).pod)

## The beam colours of a laser at `clock` (the Crystal seraph's turn through the rainbow).
static func laser_colours(ars: Dictionary, clock: float) -> Array:
	var l: Array = ars.laser
	if not ars.get("prism", false): return l
	var h := fposmod(clock * 0.6, 1.0)
	return [Color.from_hsv(h, 0.55, 1.0), Color.from_hsv(fposmod(h + 0.15, 1.0), 0.3, 1.0), l[2]]

## A Crystal seraph bolt's own hue (by where it is, so a volley fans through the rainbow).
static func prism_tint(p: Vector2, clock: float) -> Color:
	return Color.from_hsv(fposmod(p.x * 0.0021 + p.y * 0.0013 + clock * 0.35, 1.0), 0.5, 1.0)

## The shot line: 3 px below the ship's centre (the chin pod's barrels).
const MUZZLE := Vector2(44, 3)
## Relative to the ship's centre at 1×:
##   nozzle   — the main engine's nozzle centre; flame [length, half-height] per hull
##   dash_pod — the dash drive's nozzle on the spine
##   scanner  — the salvage scanner's light; halo — the Halo generator's emitter
const DATA := {
	"kestrel": {"muzzles": [MUZZLE], "nozzle": Vector2(-44, -3), "nacelles": [Vector2(-42, -12), Vector2(-42, 6)],
		"flame": Color(0.43, 0.94, 0.9), "hot": Color(0.86, 1.0, 0.98),
		"flames": {"standard": [13.0, 4.0], "light": [15.0, 3.6], "heavy": [12.0, 4.5]},
		"dash_pod": Vector2(-29, -19), "scanner": Vector2(-9, -31), "halo": Vector2(-8, -23)},
}
## Ace paint: the plating turns gold.
const ACE_TINT := Color(1.12, 0.84, 0.42)
## The loadout drawn when a caller passes none (the title screen's ship): the real game keeps it
## pointed at the pilot's equipment (game.gd); preview copies never touch it.
static var fitted: Dictionary = {"weapon": "pulse", "hull": "standard", "utility": "salvage"}

static func muzzles(_ship: String = "kestrel") -> Array:
	return DATA.kestrel.muzzles

## Whole-pixel scale for a requested size: 26 (in flight) draws at 1×, bigger sizes snap to 2×, 3×…
static func pixel_scale(size: float) -> float:
	return 1.0 if size <= 30.0 else maxf(1.0, roundf(size / 26.0))

## The atlas cells for a loadout (hull, weapon, utility); unknown parts draw the stock ones.
## (sf107) Hull: its paint's cell; utility: none any more (-1, not drawn). (sf109) Weapon: the
## hull's own pod (-1 for the alien hulls, which have none).
static func cells_for(gear: Dictionary) -> Array:
	var u := UTILITIES.find(String(gear.get("utility", "none")))
	var pod := pod_for(gear)
	return [int(paint_of(gear).cell), (3 + maxi(0, WEAPONS.find(pod))) if pod != "" else -1, (8 + u) if u >= 0 else -1]

static func player_ship(n: CanvasItem, p: Vector2, size: float, levels: Dictionary, tint: Color = Color.WHITE, age: float = -1.0, _ship: String = "kestrel", ace: bool = false, gear: Dictionary = {}) -> void:
	var small := size < SMALL_BELOW
	var k := SMALL_K if small else pixel_scale(size)
	var g: Dictionary = fitted if gear.is_empty() else gear
	var cell_size: Vector2 = CELL_SMALL if small else CELL * k
	var origin := (p - cell_size * 0.5).round()
	var fd: Dictionary = DATA.kestrel.duplicate()
	var pt := paint_of(g)
	fd.flame = pt.flame
	fd.hot = pt.hot
	if pt.has("nozzle"):
		fd.nozzle = pt.nozzle
		fd.flames = {"standard": pt.size}
	flames(n, p, k, fd, "standard", int(levels.get("speed", 0)), tint, age if age >= 0 else 0.35)
	var c := cells_for(g)
	var hull_tint := tint * ACE_TINT if ace else tint
	hull_tint.a = tint.a
	for i in range(3):
		if c[i] < 0: continue
		var col := hull_tint if i == 0 else tint
		if i == 0 and pt.has("texture"):
			n.draw_texture_rect(pt.small_texture if small else pt.texture, Rect2(origin, cell_size), false, col)
			continue
		if small: n.draw_texture_rect_region(PARTS_SMALL, Rect2(origin, CELL_SMALL), Rect2(Vector2(c[i] * CELL_SMALL.x, 0), CELL_SMALL), col)
		else: cell(n, c[i], origin, k, col)
	if c[1] < 0 and not small:
		# (sf109) An alien hull fires from an emitter: a soft glow in its bolts' colour that breathes.
		var ars := arsenal_of(g)
		var at := p + MUZZLE * k
		var breathe := 0.75 + 0.25 * sin((age if age >= 0 else 0.35) * 6.0)
		var rim: Color = ars.bolt[0]
		if ars.get("prism", false): rim = prism_tint(at, age)
		n.draw_circle(at, 5.0 * k * breathe, Color(rim, 0.22 * tint.a))
		n.draw_circle(at, 2.6 * k, Color(rim, 0.75 * tint.a))
		n.draw_circle(at, 1.3 * k, Color(1, 1, 1, 0.9 * tint.a))

static func cell(n: CanvasItem, index: int, origin: Vector2, k: float, tint: Color) -> void:
	n.draw_texture_rect_region(PARTS, Rect2(origin, CELL * k), Rect2(Vector2(index * CELL.x, 0), CELL), tint)

## Engine exhaust: a teal plume that breathes, with two shock diamonds travelling back along it;
## longer with every thruster tier (booster nacelles add their own flames at tier 2+).
static func flames(n: CanvasItem, p: Vector2, k: float, d: Dictionary, hull: String, speed: int, tint: Color, age: float) -> void:
	var flicker := 1.0 + 0.12 * sin(age * 37.0) + 0.07 * sin(age * 61.0)
	var col: Color = d.flame
	var hot: Color = d.hot
	var f: Array = d.flames.get(hull, d.flames.standard)
	var at: Vector2 = p + d.nozzle * k
	# (sf113, Jim: "Why are the thrusters missing ingame?") The plume is the home screen's jet
	# stream (dashboard.draw_jet): 2.2× the hull's flame length plus 10 px, a glow at the nozzle and
	# sparks streaming back. (It was the bare flame size, 8-22 px: a stub hidden behind the hull.)
	var length: float = (f[0] * 2.2 + 10.0 + speed * 5.0) * flicker * k
	var half: float = (f[1] * 1.1 + speed * 0.5) * k
	n.draw_circle(at, half * 1.6, Color(col, 0.14 * tint.a))
	flame(n, at, length, half, col, hot, tint.a)
	# Shock diamonds and sparks (the animated part) sliding back down the plume.
	var bead := maxf(1.0, k)
	for i in range(2):
		var t := fposmod(age * 2.6 + i * 0.5, 1.0)
		n.draw_rect(Rect2((at + Vector2(-length * (0.15 + 0.55 * t), 0) - Vector2(bead, bead * 0.5)).round(), Vector2(2.0 * bead, bead)), Color(hot, tint.a * (0.9 - 0.7 * t)))
	for i in range(4):
		var u := fposmod(age * 2.4 + i * 0.25, 1.0)
		n.draw_circle(at + Vector2(-length * (0.25 + 0.95 * u), sin(i * 3.1 + age * 9.0) * half * 0.45), maxf(0.8, k * 0.7) * (1.0 - u * 0.6), Color(hot, tint.a * 0.85 * (1.0 - u)))
	if speed >= 2:
		for nc in d.nacelles:
			flame(n, p + nc * k, (6.0 + speed * 3.0) * flicker * k, 2.2 * k, col, hot, tint.a)

static func flame(n: CanvasItem, at: Vector2, length: float, half: float, col: Color, hot: Color, alpha: float) -> void:
	if half < 6.0: n.draw_circle(at + Vector2(-length * 0.3, 0), half * 2.0, Color(col, 0.12 * alpha))
	n.draw_colored_polygon(PackedVector2Array([at + Vector2(1, -half), at + Vector2(-length, 0), at + Vector2(1, half)]), Color(col, 0.85 * alpha))
	n.draw_colored_polygon(PackedVector2Array([at + Vector2(1, -half * 0.45), at + Vector2(-length * 0.6, 0), at + Vector2(1, half * 0.45)]), Color(hot, alpha))

## Restrained utility effects in flight (sf100), drawn over the ship:
##   salvage — `ping` 0..1 after shards are banked: two amber arcs spread from the scanner's dish
##   dash    — while dashing, the spine pod fires its own short flame
##   halo    — while charged, the emitter glows softly (the game's own ready ring stays the cue)
static func utility_fx(n: CanvasItem, p: Vector2, gear: Dictionary, ping: float, dashing: bool, halo_ready: bool, age: float, alpha: float = 1.0) -> void:
	var d: Dictionary = DATA.kestrel
	match String(gear.get("utility", "")):
		"salvage":
			if ping > 0.0:
				var c: Vector2 = p + d.scanner
				for i in range(2):
					var r := 3.0 + (1.0 - ping) * 10.0 + i * 4.0
					n.draw_arc(c, r, -1.0, 1.0, 8, Color(0.94, 0.72, 0.38, alpha * ping * (0.8 - 0.3 * i)), 1.0)
		"dash":
			if dashing:
				flame(n, p + d.dash_pod, 12.0 + 3.0 * sin(age * 41.0), 2.0, d.flame, d.hot, alpha)
		"halo":
			if halo_ready:
				n.draw_circle(p + d.halo, 2.5 + 0.5 * sin(age * 3.0), Color(0.6, 1.0, 0.95, 0.35 * alpha))

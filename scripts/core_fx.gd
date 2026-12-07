extends Node2D
## Readable boss cores (sf77). Two of these ride on every boss, drawn over it (after its 3D view):
## a "glow" layer (added light) and a "cover" layer. Everything is drawn on the boss's real damage
## area, worked out from the same points and radii its weak_hit() tests, so what looks shootable
## is exactly what is:
##   - Vulnerable: the core brightens in its own colour, with a slow pulse, and a thin rim traces
##     the edge of the damage area. A hit flashes the core only (the rest of the boss no longer
##     flashes).
##   - Invulnerable (its super attack, or waiting to start one): a cover in the boss's own
##     material closes over the core (eyelid, shutters, shell, rock plug, ice cap, plumage) and its
##     glow goes out. The Orrery's iris shutter, the Leviathan's plates and the Mirror Swarm's drone
##     cage are its own covers, so they get no extra one.
const SPECIES := {
	"warden": {"color": Color("5fd8ff"), "cover": "lid", "body": Color("1f5a66"), "edge": Color("0b2b33")},
	"bloat": {"color": Color("5ff0e0"), "cover": "stone", "body": Color("3a4644"), "edge": Color("1c2524")},
	"orrery": {"color": Color("ffcc44"), "cover": "", "body": Color.BLACK, "edge": Color.BLACK},
	"harvester": {"color": Color("40e0ff"), "cover": "shutters", "body": Color("4c5a63"), "edge": Color("1d252b")},
	"chrysalis": {"color": Color("a070ff"), "cover": "shell", "body": Color("2c2438"), "edge": Color("120e18")},
	"veilwing": {"color": Color("80f0ff"), "cover": "lid", "body": Color("3b352f"), "edge": Color("17140f")},
	"mirror": {"color": Color("ffd84a"), "cover": "", "body": Color.BLACK, "edge": Color.BLACK},
	"golem": {"color": Color("ff9a30"), "cover": "rock", "body": Color("4b4038"), "edge": Color("201a16")},
	"snowman": {"color": Color("bfe6ff"), "cover": "ice", "body": Color("cfe4f5"), "edge": Color("6f93b3")},
	# (sf89, Jim: "dont make it circle, it looks like it has eggs inside it lol, just make the body
	# highlighted": no overlay; its 3D body lights up along its open plates instead, "overlay".)
	"leviathan": {"color": Color("ff70b0"), "cover": "", "body": Color.BLACK, "edge": Color.BLACK, "overlay": false},
	"phoenix": {"color": Color("ffd070"), "cover": "plumage", "body": Color("c24a22"), "edge": Color("5a1a0c")},
	"colossus": {"color": Color("80e8ff"), "cover": "shutters", "body": Color("555b62"), "edge": Color("1e2226")},
	"mammoth": {"color": Color("b0e8ff"), "cover": "ice", "body": Color("c9e6f7"), "edge": Color("6a92b5")},
	"mantis": {"color": Color("ff6fc0"), "cover": "shell", "body": Color("e8b8cc"), "edge": Color("6a2a48")},
	"crab": {"overlay": false, "color": Color("ffb85a"), "cover": "", "body": Color.BLACK, "edge": Color.BLACK},
	"cantor": {"color": Color("ff8cf0"), "cover": "shell", "body": Color("4c8c80"), "edge": Color("1c3a36")},
	"kilnray": {"overlay": false, "color": Color("ffb36c"), "cover": "", "body": Color("323f41"), "edge": Color("182229")},
	"strix": {"color": Color("b8ecff"), "cover": "ice", "body": Color("e4ecf6"), "edge": Color("7890b0")},
	"djinn": {"color": Color("ff6050"), "cover": "stone", "body": Color("4a3c3c"), "edge": Color("1c1414")},
}
## Draw the covers (shutters, shells...) over a closed core? Off since sf89; eyelids still close.
const SHOW_COVERS := false
const Pal = preload("res://scripts/palette.gd")
## Pulse (Hz) and the glow's strength: fill, hot centre and rim (added light, 0..1).
const PULSE_HZ := 0.9
const FILL := 0.40
const FILL_PULSE := 0.18
const HOT := 0.30
const RIM := 0.85
const RIM_W := 2.5
const FLASH_TIME := 0.1

var boss: Node2D
var layer := "glow"

## The boss's damage area, in its own (local) coordinates: a list of chains, each a list of centres
## and radii (one centre is a circle, two a capsule, more a tapering horn).
static func shapes(e: Node2D) -> Array:
	match e.species:
		"warden":
			var eye: Vector2 = e.eye_position() - e.position
			return [{"c": PackedVector2Array([eye]), "r": PackedFloat32Array([e.eye_radius()])}]
		"bloat":
			var rig = e.bloat
			var pts := PackedVector2Array()
			var rs := PackedFloat32Array()
			for i in range(rig.HORN_LINE.size()):
				pts.append(rig.horn_point(rig.HORN_LINE[i]))
				rs.append(float(rig.HORN_R[i]) * rig.k + 4.0)
			return [{"c": pts, "r": rs}]
		"chrysalis":
			var rig = e.chrysalis
			return [{"c": PackedVector2Array([rig.core_point(0), rig.core_point(1)]), "r": PackedFloat32Array([rig.weak_radius(), rig.weak_radius()])}]
		"leviathan":
			var rig = e.leviathan
			var out := []
			for i in range(rig.PLATE_COUNT):
				if float(rig.exposed[i]) <= 0.0: continue
				out.append({"c": PackedVector2Array([rig.plate_point(i)]), "r": PackedFloat32Array([rig.plate_radius(i) * 1.2])})
			return out
		"phoenix":
			return [{"c": PackedVector2Array([e.phoenix.heart_point()]), "r": PackedFloat32Array([e.phoenix.weak_radius()])}]
		"colossus":
			# (sf89) Its knees while it stands, its chest while it is down.
			var out2 := []
			for s in e.colossus.weak_shapes():
				out2.append({"c": PackedVector2Array([s[0]]), "r": PackedFloat32Array([s[1]])})
			return out2
		"mammoth":
			return [{"c": PackedVector2Array([e.mammoth.core_point()]), "r": PackedFloat32Array([e.mammoth.weak_radius()])}]
		"harvester":
			return [{"c": PackedVector2Array([e.harvester.weak_point()]), "r": PackedFloat32Array([e.harvester.WEAK_RADIUS])}]
		"veilwing":
			return [{"c": PackedVector2Array([e.veilwing.weak_point()]), "r": PackedFloat32Array([e.veilwing.CORE_RADIUS])}]
		_:
			var rig = e.get(e.species)
			if rig == null: return []
			return [{"c": PackedVector2Array([rig.weak_point()]), "r": PackedFloat32Array([rig.weak_radius()])}]

## A shape's outline (closed polygon), `grow` px out (negative: in), radii scaled by `scale`.
static func outline(s: Dictionary, grow: float = 0.0, scale: float = 1.0) -> PackedVector2Array:
	var c: PackedVector2Array = s.c
	var r: PackedFloat32Array = s.r
	var out := PackedVector2Array()
	if c.size() == 1:
		var rr: float = maxf(0.5, r[0] * scale + grow)
		for i in range(40): out.append(c[0] + Vector2.from_angle(i / 40.0 * TAU) * rr)
		return out
	var n := c.size()
	var normals: Array[Vector2] = []
	for i in range(n):
		var d: Vector2
		if i == 0: d = c[1] - c[0]
		elif i == n - 1: d = c[n - 1] - c[n - 2]
		else: d = (c[i + 1] - c[i - 1])
		normals.append(d.normalized().orthogonal())
	var radius := func(i: int) -> float: return maxf(0.5, r[i] * scale + grow)
	for i in range(n): out.append(c[i] + normals[i] * radius.call(i))
	# The far end's cap, then back along the other side, then the near end's cap.
	var tip_a := normals[n - 1].angle()
	for k in range(1, 8): out.append(c[n - 1] + Vector2.from_angle(tip_a + PI * k / 8.0) * radius.call(n - 1))
	for i in range(n - 1, -1, -1): out.append(c[i] - normals[i] * radius.call(i))
	var base_a := (-normals[0]).angle()
	for k in range(1, 8): out.append(c[0] + Vector2.from_angle(base_a + PI * k / 8.0) * radius.call(0))
	return out

## Is point p inside shape s (the damage test, for a point)?
static func inside(s: Dictionary, p: Vector2) -> bool:
	var c: PackedVector2Array = s.c
	var r: PackedFloat32Array = s.r
	if c.size() == 1: return p.distance_to(c[0]) < r[0]
	for i in range(c.size() - 1):
		var q := Geometry2D.get_closest_point_to_segment(p, c[i], c[i + 1])
		var t := clampf((q - c[i]).length() / maxf(1.0, (c[i + 1] - c[i]).length()), 0.0, 1.0)
		if p.distance_to(q) < lerpf(r[i], r[i + 1], t): return true
	return false

## The shapes' outlines merged where they overlap (holes dropped).
static func union(list: Array) -> Array:
	var polys: Array = []
	for s in list:
		var p := outline(s)
		var i := 0
		while i < polys.size():
			var merged := Geometry2D.merge_polygons(polys[i], p)
			var outer := merged if merged.size() == 1 else merged.filter(func(m): return not Geometry2D.is_polygon_clockwise(m))
			if outer.size() == 1:
				p = outer[0]
				polys.remove_at(i)
			else:
				i += 1
		polys.append(p)
	return polys

static func bounds(s: Dictionary) -> Rect2:
	var c: PackedVector2Array = s.c
	var r: PackedFloat32Array = s.r
	var box := Rect2(c[0], Vector2.ZERO)
	for i in range(c.size()):
		box = box.merge(Rect2(c[i] - Vector2.ONE * r[i], Vector2.ONE * r[i] * 2.0))
	return box

## The part of a polygon on one side of a line (Sutherlandâ€“Hodgman against one half-plane).
static func clip(poly: PackedVector2Array, point: Vector2, normal: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	for i in range(n):
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var da := (a - point).dot(normal)
		var db := (b - point).dot(normal)
		if da >= 0.0: out.append(a)
		if (da >= 0.0) != (db >= 0.0): out.append(a.lerp(b, da / (da - db)))
	return out

## Clip light to the actual opening so it never paints over the moving armour.
static func opening(s: Dictionary, kind: String, amount: float) -> PackedVector2Array:
	var poly := outline(s)
	if amount <= 0.001: return poly
	var box := bounds(s)
	var mid := box.get_center()
	match kind:
		"lid":
			poly = clip(poly, Vector2(0, lerpf(box.position.y, mid.y, amount)), Vector2.DOWN)
			poly = clip(poly, Vector2(0, lerpf(box.end.y, mid.y, amount)), Vector2.UP)
		"shutters", "plates":
			poly = clip(poly, Vector2(lerpf(box.position.x, mid.x, amount), 0), Vector2.RIGHT)
			poly = clip(poly, Vector2(lerpf(box.end.x, mid.x, amount), 0), Vector2.LEFT)
		"shell", "plumage":
			poly = clip(poly, Vector2(0, lerpf(box.position.y, box.end.y, amount)), Vector2.DOWN)
		"rock", "ice":
			var radius: float = minf(box.size.x, box.size.y) * 0.5 * (1.0 - amount)
			for k in range(6):
				var normal := Vector2.from_angle(k * TAU / 6.0)
				poly = clip(poly, mid + normal * radius, -normal)
	return poly

## Vertex shading gives small covers depth without lights, shaders or blur passes.
func draw_surface(poly: PackedVector2Array, box: Rect2, body: Color, edge: Color) -> void:
	if poly.size() < 3: return
	var colors := PackedColorArray()
	for point in poly:
		var height := clampf((point.y - box.position.y) / maxf(box.size.y, 1.0), 0.0, 1.0)
		colors.append(body.lightened(0.22).lerp(body.darkened(0.32), height))
	draw_polygon(poly, colors)
	draw_polyline(poly + PackedVector2Array([poly[0]]), edge, 1.5, true)

func _draw() -> void:
	if boss == null or not is_instance_valid(boss): return
	var e := boss
	var look: Dictionary = SPECIES.get(e.species, {})
	if look.is_empty(): return
	var list := shapes(e)
	if list.is_empty(): return
	if layer == "glow": draw_glow(e, look, list)
	else: draw_cover(e, look, list)

func draw_glow(e: Node2D, look: Dictionary, list: Array) -> void:
	if not look.get("overlay", true): return
	var open: float = (1.0 - float(e.cover_amt)) * (1.0 if e.weak_open() and e.boss_arrived() else 0.0)
	var flash: float = clampf(float(e.core_flash) / FLASH_TIME, 0.0, 1.0)
	if open <= 0.01 and flash <= 0.0: return
	var p := 0.5 + 0.5 * sin(float(e.age) * TAU * PULSE_HZ)
	var col: Color = look.color
	# These bosses paint the glow and hit flash into the chest itself. Keep the common aiming marks.
	if e.species in ["phoenix", "snowman", "mammoth", "strix"]:
		if open > 0.01: Pal.brackets(self, bounds(list[0]), float(e.age), open)
		return
	# One area even where its parts overlap (the Leviathan's open plates): their union.
	var area: Array = []
	for s in list:
		var aperture := opening(s, shown_cover(look), smoothstep(0.0, 1.0, float(e.cover_amt)))
		if aperture.size() >= 3: area.append(aperture)
	for poly in area:
		draw_colored_polygon(poly, Color(col, (FILL + FILL_PULSE * p) * open))
		if flash > 0.0: draw_colored_polygon(poly, Color(1, 1, 1, 0.42 * flash))
	# A hot centre (one-piece cores: on the Leviathan's row of plates it would show as spots).
	if list.size() == 1 and e.cover_amt < 0.25:
		var ignition := 1.0 - smoothstep(0.0, 0.25, float(e.cover_amt))
		draw_colored_polygon(outline(list[0], 0.0, 0.5), Color(col.lightened(0.5), (HOT + 0.12 * p) * open * ignition))
	# The rim on the damage area's edge.
	var rim_col := Color(col.lightened(0.35), (RIM * (0.75 + 0.25 * p)) * open)
	for poly in area:
		draw_polyline(poly + PackedVector2Array([poly[0]]), rim_col, RIM_W)
	# (sf90) The exposed weak point's symbol, the same on every boss: white corner brackets that
	# close in and pulse (palette.gd). Not on the Leviathan, whose body lights up instead.
	if open > 0.01:
		for sh in list: Pal.brackets(self, bounds(sh), float(e.age), open)

## The cover that is drawn: since sf89 only eyelids (Jim: "i dont want an obvious close or shutter
## during invulnerability, just the normal skin without the core", "except for the eyes closing").
## Otherwise the core's glow simply goes out over the boss's own skin.
static func shown_cover(look: Dictionary) -> String:
	var kind: String = look.cover
	return kind if SHOW_COVERS or kind == "lid" else ""

func draw_cover(e: Node2D, look: Dictionary, list: Array) -> void:
	var a: float = smoothstep(0.0, 1.0, float(e.cover_amt))
	var kind: String = shown_cover(look)
	if a <= 0.01 or kind == "": return
	var body: Color = look.body
	var edge: Color = look.edge
	for s in list:
		var poly := outline(s)
		var box := bounds(s)
		var mid := box.get_center()
		match kind:
			"lid":
				# Upper and lower lids meet across the middle.
				var top := clip(poly, Vector2(0, lerpf(box.position.y, mid.y, a)), Vector2(0, -1))
				var bottom := clip(poly, Vector2(0, lerpf(box.end.y, mid.y, a)), Vector2(0, 1))
				for lid in [top, bottom]:
					if lid.size() >= 3:
						draw_surface(lid, box, body, edge)
				# Scales across the lids, and a highlight on the upper one.
				var hi := clip(top, Vector2(0, box.position.y + box.size.y * 0.22), Vector2(0, -1))
				if hi.size() >= 3: draw_colored_polygon(hi, body.lightened(0.18))
				for k in [0.3, 0.7]:
					var y: float = lerpf(box.position.y, box.end.y, k)
					var inner := clip(clip(poly, Vector2(0, y - 0.8), Vector2(0, 1)), Vector2(0, y + 0.8), Vector2(0, -1))
					if inner.size() >= 3 and ((y < mid.y and y < lerpf(box.position.y, mid.y, a)) or (y > mid.y and y > lerpf(box.end.y, mid.y, a))):
						draw_colored_polygon(inner, Color(edge, 0.55))
				if a > 0.95: draw_line(Vector2(box.position.x + 2, mid.y), Vector2(box.end.x - 2, mid.y), edge, 2.0)
			"shutters", "plates":
				# Two armoured shutters slide in from the sides and meet in the middle.
				var left := clip(poly, Vector2(lerpf(box.position.x, mid.x, a), 0), Vector2(-1, 0))
				var right := clip(poly, Vector2(lerpf(box.end.x, mid.x, a), 0), Vector2(1, 0))
				for plate in [left, right]:
					if plate.size() >= 3:
						draw_surface(plate, box, body, edge)
				var band := clip(left, Vector2(0, box.position.y + box.size.y * 0.3), Vector2(0, -1))
				if band.size() >= 3: draw_colored_polygon(band, body.lightened(0.15))
				band = clip(right, Vector2(0, box.position.y + box.size.y * 0.3), Vector2(0, -1))
				if band.size() >= 3: draw_colored_polygon(band, body.lightened(0.15))
				if a > 0.95:
					draw_line(Vector2(mid.x, box.position.y + 2), Vector2(mid.x, box.end.y - 2), edge, 2.0)
					for dy in [-0.28, 0.28]:
						for dx in [-0.3, 0.3]:
							var rv := mid + Vector2(dx * box.size.x, dy * box.size.y)
							if inside(s, rv): draw_circle(rv, maxf(1.5, box.size.x * 0.04), Color(0.78, 0.8, 0.78))
			"shell":
				# A chitin shell slides down over the slit, in segments.
				var y1 := lerpf(box.position.y, box.end.y, a)
				var shell := clip(poly, Vector2(0, y1), Vector2(0, -1))
				if shell.size() >= 3:
					draw_surface(shell, box, body, edge)
					for k in range(1, 6):
						var y: float = lerpf(box.position.y, box.end.y, k / 6.0)
						if y > y1: break
						var strip := clip(clip(shell, Vector2(0, y - 1.0), Vector2(0, 1)), Vector2(0, y + 1.0), Vector2(0, -1))
						if strip.size() >= 3: draw_colored_polygon(strip, edge)
					var shine := clip(shell, Vector2(box.position.x + box.size.x * 0.3, 0), Vector2(-1, 0))
					if shine.size() >= 3: draw_colored_polygon(shine, body.lightened(0.12))
			"plumage":
				# Feathers fold down over the heart, row by row.
				var y2 := lerpf(box.position.y, box.end.y, a)
				var cloak := clip(poly, Vector2(0, y2), Vector2(0, -1))
				if cloak.size() >= 3:
					draw_surface(cloak, box, body, edge)
					var rows := 5
					for k in range(rows):
						var y: float = lerpf(box.position.y, box.end.y, (k + 1.0) / rows)
						if y > y2 + 1.0: break
						var fw: float = box.size.x / 4.0
						var x: float = box.position.x + fw * 0.5 * (k % 2)
						while x < box.end.x:
							var tip := Vector2(x + fw * 0.5, y)
							if inside(s, tip):
								draw_arc(Vector2(tip.x, y - fw * 0.45), fw * 0.5, 0.15, PI - 0.15, 8, edge, 1.5)
							x += fw
			"rock", "ice":
				# Socket facets converge from the outside, leaving a real central aperture.
				# Six small polygons, with no particles, textures or extra render targets.
				var radius: float = minf(box.size.x, box.size.y) * 0.5
				for k in range(6):
					var angle: float = k * TAU / 6.0
					var normal := Vector2.from_angle(angle)
					var facet := clip(poly, mid, Vector2.from_angle(angle - PI / 3.0))
					facet = clip(facet, mid, Vector2.from_angle(angle + PI / 3.0))
					facet = clip(facet, mid + normal * radius * (1.0 - a), normal)
					if facet.size() >= 3:
						draw_surface(facet, box, body.lightened(0.035 * (k % 3)), edge)
			"stone":
				# The horn's glow goes out: dull stone.
				draw_colored_polygon(poly, Color(body, 0.62 * a))
		# The cover's edge sits exactly on the damage area's edge.
		if kind in ["lid", "shutters", "plates", "shell", "plumage"] or a > 0.9:
			draw_polyline(poly + PackedVector2Array([poly[0]]), Color(edge, 0.9 * a), 2.0)

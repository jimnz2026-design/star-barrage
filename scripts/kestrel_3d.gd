extends Node3D
## (sf100) The Kestrel as a detailed 3D model, for the hangar's close-up viewer only (in flight it
## is the pixel sprite: ship_art.gd). Built procedurally from the same side-view design as the
## sprite (the concept generator's 400×240 drawing: design units, x forward, y down), so the
## viewer's RESET view matches the ship as it flies: the airframe is lofted from the side
## profile, plates hug the hull, the split tail is four canted fins.
## Model space: x forward, y up, z toward the viewer of the side view; 1 design unit = S.
const Kit = preload("res://scripts/mesh_kit.gd")
const S := 0.02
## The design point the model is centred on (the body's middle).
const CX := 237.0
const CY := 124.0
## The weapon pod is raised toward the centreline, as in flight (ship_art.gd).
const WY := -19.0
## Where the camera looks for each part (design units).
const FOCUS := {"weapon": Vector2(326, 140), "hull": Vector2(225, 124), "utility": Vector2(212, 72)}

var gear := {"weapon": "pulse", "hull": "standard", "utility": "none", "paint": "standard"}
## ACTIVATE: the weapon cycles, the utility runs, the engine opens up; with the hull focused the
## plates lift off the frame (an exploded view of the armour).
var active := false
var focus := ""
var clock := 0.0
var hull_node: Node3D
var plates: Array[MeshInstance3D] = []
var weapon_node: Node3D
var utility_node: Node3D
var flame: MeshInstance3D
var flame_mat: ShaderMaterial
## Moving parts, found by build_*: barrels (recoil), flashes, coils, the drum, vanes, the scan rings…
var parts := {}
var explode := 0.0

## Materials (shared by the parts).
var m_metal := Kit.solid(Color("2f404b"), 36.0, 0.45)
var m_plate := Kit.solid(Color("4b6370"), 48.0, 0.6)
var m_dark := Kit.solid(Color("121b22"), 20.0, 0.2, Color.BLACK, 0.1)
var m_edge := Kit.solid(Color("6f8793"), 60.0, 0.7)
var m_teal := Kit.solid(Color("1b8f88"), 30.0, 0.4, Color("1f9f94"), 0.1)
var m_glass := Kit.solid(Color("0d4d4d"), 90.0, 1.0, Color("1d8f88"), 0.5)
var m_energy := Kit.solid(Color("9af6ec"), 10.0, 0.0, Color("9af6ec"), 0.0)
var m_amber := Kit.solid(Color("f0b860"), 10.0, 0.0, Color("f0b860"), 0.0)

static func d(x: float, y: float) -> Vector2:
	return Vector2((x - CX) * S, (CY - y) * S)

static func d3(x: float, y: float, z: float = 0.0) -> Vector3:
	return Vector3((x - CX) * S, (CY - y) * S, z * S)

static func dpoly(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts: out.append(d(p[0], p[1]))
	return out

## (sf107) The loadout is looks only: the hull picks one of the five pod shapes (sf109), a radiant
## hull keeps the Standard airframe in its own paint. `gear` holds the shapes ("weapon": the pod,
## "hull": the airframe) and "paint".
const Art = preload("res://scripts/ship_art.gd")
static func shape_of(loadout: Dictionary) -> Dictionary:
	var hull := String(loadout.get("hull", "standard"))
	var paint := "standard"
	if Art.Progression.GEAR.has(hull): paint = String(Art.Progression.GEAR[hull].get("paint", "standard"))
	if not hull in ["standard", "light", "heavy"]: hull = "standard"
	# (sf109) The pod comes with the hull ("pod" asks for one outright; the 3D model always has one).
	var pod := String(loadout.get("pod", Art.pod_for(loadout)))
	if not pod in Art.WEAPONS: pod = "pulse"
	return {"weapon": pod, "hull": hull,
		"utility": String(loadout.get("utility", "none")), "paint": paint}

func _init(loadout: Dictionary = {}) -> void:
	if not loadout.is_empty(): gear = shape_of(loadout)

func _ready() -> void:
	rebuild()

## Rebuilds the model for a loadout (the viewer calls this when the previewed part changes).
func set_gear(loadout: Dictionary) -> void:
	var shaped := shape_of(loadout)
	if shaped == gear and hull_node != null: return
	gear = shaped
	rebuild()

## The paint's plates, trim and glow (the stock materials for the Standard hull).
func apply_paint() -> void:
	var pt: Dictionary = Art.PAINTS.get(String(gear.get("paint", "standard")), Art.PAINTS.standard)
	if not pt.has("plate"): return
	var lo: Color = pt.plate[0]
	var hi: Color = pt.plate[1]
	var acc: Color = pt.accent
	m_metal = Kit.solid(lo.lerp(hi, 0.2), 36.0, 0.45)
	m_plate = Kit.solid(lo.lerp(hi, 0.55), 48.0, 0.6)
	m_edge = Kit.solid(hi, 60.0, 0.7)
	m_teal = Kit.solid(acc.darkened(0.25), 30.0, 0.4, acc, 0.1)
	m_energy = Kit.solid(acc, 10.0, 0.0, acc, 0.0)

func rebuild() -> void:
	apply_paint()
	for c in get_children(): c.queue_free()
	parts.clear()
	plates.clear()
	hull_node = Node3D.new()
	add_child(hull_node)
	build_hull()
	weapon_node = Node3D.new()
	add_child(weapon_node)
	build_weapon(String(gear.weapon))
	utility_node = Node3D.new()
	add_child(utility_node)
	build_utility(String(gear.utility))

## --- the airframe ---------------------------------------------------------------------------------
## The side profile: the fuselage's top and bottom edges (design units, nose last).
func profile() -> Array:
	if gear.hull == "light":
		return [[[140, 104], [150, 98], [170, 93], [200, 91], [236, 92], [262, 95], [282, 101], [302, 108], [324, 117], [338, 126]],
			[[138, 144], [148, 150], [166, 154], [196, 156], [236, 155], [270, 150], [298, 142], [322, 133], [338, 126]]]
	return [[[140, 100], [150, 92], [170, 86], [200, 84], [236, 86], [262, 91], [282, 98], [300, 106], [322, 116], [336, 126]],
		[[138, 148], [148, 154], [166, 158], [196, 160], [236, 160], [270, 155], [298, 146], [322, 134], [336, 126]]]

static func edge_at(pts: Array, x: float) -> float:
	if x <= pts[0][0]: return pts[0][1]
	for i in range(pts.size() - 1):
		if x <= pts[i + 1][0]:
			return lerpf(pts[i][1], pts[i + 1][1], (x - pts[i][0]) / float(pts[i + 1][0] - pts[i][0]))
	return pts[-1][1]

## The hull's width for its half-height (slimmer for the light hull, broader for the heavy).
func width_k() -> float:
	return {"light": 0.52, "heavy": 0.7}.get(gear.hull, 0.62)

## Top and bottom of the fuselage at x (design units); the belly is scooped under the nose for the
## raised chin pod (not for the shell cannons, whose pod hangs further back).
func span(x: float) -> Vector2:
	var pr := profile()
	var top := edge_at(pr[0], x)
	var bottom := edge_at(pr[1], x)
	if gear.weapon != "shell":
		var scoop := smoothstep(244.0, 266.0, x)
		bottom = lerpf(bottom, minf(bottom, 133.0), scoop)
		bottom = maxf(bottom, top + 6.0)
	return Vector2(top, bottom)

## The fuselage surface's z at (x, y), in model units: for plates to hug.
func surface_z(mx: float, my: float) -> float:
	var x := mx / S + CX
	var y := CY - my / S
	var sp := span(x)
	var yc := (sp.x + sp.y) * 0.5
	var h := maxf(1.0, (sp.y - sp.x) * 0.5)
	var t := clampf((y - yc) / h, -1.0, 1.0)
	var e := 2.6
	return h * width_k() * pow(maxf(0.0, 1.0 - pow(absf(t), e)), 1.0 / e) * S

func build_hull() -> void:
	var heavy: bool = gear.hull == "heavy"
	var light: bool = gear.hull == "light"
	var wk := width_k()
	# Fuselage: lofted from the profile, nose to tail.
	var rings: Array = []
	var x := 138.0
	while x < 334.0:
		var sp := span(x)
		var h := (sp.y - sp.x) * 0.5
		rings.append(Kit.section(d(x, 0).x, d(0, (sp.x + sp.y) * 0.5).y, h * S, h * wk * S, 22))
		x += 5.0
	var tip := span(334.0)
	rings.append(Kit.section(d(337, 0).x, d(0, (tip.x + tip.y) * 0.5).y, 2.0 * S, 1.6 * S, 22))
	Kit.add(hull_node, Kit.loft(rings), m_metal)
	# Engine block and nozzle.
	var eng: Array = []
	for st in [[110.0, 13.0], [118.0, 19.0], [130.0, 22.0], [142.0, 24.0]]:
		eng.append(Kit.section(d(st[0], 0).x, 0.0, st[1] * S, st[1] * 0.8 * S, 18))
	Kit.add(hull_node, Kit.loft(eng), m_metal)
	for rx in [120.0, 128.0, 136.0]:
		Kit.add(hull_node, Kit.cyl(d(rx - 0.8, 0).x, d(rx + 0.8, 0).x, 22.5 * S, 22.5 * S), m_dark)
	Kit.add(hull_node, Kit.cyl(d(104, 0).x, d(111, 0).x, 12.0 * S, 14.0 * S, 0, 0, 18, false), m_dark)
	Kit.add(hull_node, Kit.cyl(d(106, 0).x, d(107, 0).x, 9.5 * S, 9.5 * S), m_energy)
	flame = MeshInstance3D.new()
	flame.mesh = Kit.cyl(0.0, -1.0, 1.0, 0.18, 0, 0, 16, false)
	var fpt: Dictionary = Art.PAINTS.get(String(gear.get("paint", "standard")), Art.PAINTS.standard)
	flame_mat = Kit.glow(Color("35d0c2") if not fpt.has("plate") else Color(fpt.flame), 0.7)
	flame.material_override = flame_mat
	flame.position = d3(106, 124)
	hull_node.add_child(flame)
	# The split tail: four canted fins (two up, two down), and the two short inner tines.
	var fins: Array
	if light:
		fins = [[[170, 90], [104, 36], [92, 38], [100, 52], [124, 100]], [[168, 158], [106, 210], [94, 208], [102, 194], [126, 148]]]
	elif heavy:
		fins = [[[178, 87], [110, 42], [88, 44], [100, 60], [118, 100]], [[176, 159], [110, 204], [90, 202], [102, 186], [120, 148]]]
	else:
		fins = [[[174, 88], [108, 42], [92, 44], [102, 58], [120, 100]], [[172, 158], [108, 204], [94, 202], [104, 188], [122, 148]]]
	var cant := deg_to_rad(22.0)
	for f in range(2):
		var root := 96.0 if f == 0 else 152.0
		var pts: Array = fins[f]
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = d3(0, root) * Vector3(0, 1, 0)
			pivot.rotation.x = side * cant * (1.0 if f == 0 else -1.0)
			hull_node.add_child(pivot)
			# (Stretched so the canted fin keeps the side view's silhouette.)
			var poly := PackedVector2Array()
			for p in pts: poly.append(Vector2((p[0] - CX) * S, (root - p[1]) * S / cos(cant)))
			var th := (1.2 if light else 1.8) * S
			Kit.add(pivot, Kit.slab(poly, -th, th), m_plate if not light else m_metal)
			if heavy:
				# Armoured leading edges.
				var lead := PackedVector2Array([poly[0], poly[1], poly[1] + Vector2(0.06, -0.02 * (1 if f == 0 else -1)), poly[0] + Vector2(-0.16, 0)])
				Kit.add(pivot, Kit.slab(lead, -th * 1.8, th * 1.8), m_edge)
			if light:
				# Open frame: a dark window through the fin, edged.
				var a: Vector2 = poly[0].lerp(poly[2], 0.18)
				var b: Vector2 = poly[1].lerp(poly[3], 0.3)
				var c: Vector2 = poly[2].lerp(poly[4], 0.35)
				var e: Vector2 = poly[4].lerp(poly[0], 0.4)
				Kit.add(pivot, Kit.slab(PackedVector2Array([a, b, c, e]), -th * 1.15, th * 1.15), m_dark)
			Kit.add(pivot, Kit.ellipsoid(Vector3(2.0, 2.0, 2.0) * S, 8, 5), m_teal, Vector3(poly[1].lerp(poly[0], 0.1).x, poly[1].lerp(poly[0], 0.1).y, 0))
	for t in [[[132, 104], [104, 86], [98, 90], [122, 110]], [[132, 144], [104, 162], [98, 158], [122, 138]]]:
		Kit.add(hull_node, Kit.slab(dpoly(t), -1.4 * S, 1.4 * S), m_metal)
	# Plates, the cockpit, the accent stripe, the nose sensor — on both sides.
	var plate_polys: Array = []
	var lift := 1.0
	var depth := 2.5
	if heavy:
		lift = 2.4
		depth = 4.0
		plate_polys = [[[306, 108], [276, 102], [246, 102], [236, 116], [246, 130], [296, 128], [318, 120]],
			[[238, 92], [196, 89], [160, 92], [146, 104], [146, 120], [232, 120], [242, 106]],
			[[232, 124], [148, 124], [142, 140], [162, 154], [230, 154], [240, 140]],
			[[296, 134], [244, 136], [236, 150], [262, 154], [292, 148], [304, 140]]]
	elif light:
		plate_polys = [[[304, 110], [262, 106], [240, 112], [238, 126], [260, 136], [304, 130], [318, 120]]]
	else:
		plate_polys = [[[304, 108], [262, 102], [242, 108], [238, 124], [258, 134], [304, 130], [318, 120]],
			[[236, 96], [188, 94], [156, 100], [148, 116], [150, 134], [166, 142], [234, 140], [240, 118]]]
	var sz := Callable(self, "surface_z")
	for poly in plate_polys:
		var stp := SurfaceTool.new()
		stp.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1.0, 1.0]: Kit.patch(dpoly(poly), sz, lift * S, depth * S, side, stp)
		stp.generate_normals()
		var pm := Kit.add(hull_node, stp.commit(), m_plate)
		plates.append(pm)
	if heavy:
		# A spine plate over the rear of the hull.
		var spine: Array = []
		for sx in [150.0, 170.0, 200.0, 228.0]:
			var sp := span(sx)
			spine.append(Kit.section(d(sx, 0).x, d(0, sp.x + 3.0).y, 4.0 * S, (sp.y - sp.x) * 0.5 * width_k() * 0.55 * S, 12))
		var pm2 := Kit.add(hull_node, Kit.loft(spine), m_plate)
		plates.append(pm2)
	if light:
		# Exposed frame: a dark recess with ribs across it, and a teal frame line.
		var recess := [[232, 106], [160, 104], [148, 116], [148, 134], [162, 142], [232, 142]]
		patch_both(recess, 0.4, 2.0, m_dark)
		for rx in range(164, 232, 12):
			var sp2 := span(float(rx))
			var ring: Array = [Kit.section(d(rx - 1.2, 0).x, d(0, (sp2.x + sp2.y) * 0.5).y, (sp2.y - sp2.x) * 0.5 * 1.05 * S, (sp2.y - sp2.x) * 0.5 * width_k() * 1.1 * S, 18),
				Kit.section(d(rx + 1.2, 0).x, d(0, (sp2.x + sp2.y) * 0.5).y, (sp2.y - sp2.x) * 0.5 * 1.05 * S, (sp2.y - sp2.x) * 0.5 * width_k() * 1.1 * S, 18)]
			Kit.add(hull_node, Kit.loft(ring), m_edge)
	# The flank accent.
	var ay := 143.0 if not light else 140.0
	patch_both([[158, ay + 0.8], [300, ay - 7.2], [300, ay - 4.8], [158, ay + 3.2]], 2.2 if not heavy else 3.4, 1.6, m_teal)
	# The recessed cockpit: a dark cavity, the glass, and the armoured brow over it.
	var dy := 4.0 if light else 0.0
	patch_both([[306, 108 + dy], [286, 99 + dy], [258, 95 + dy], [250, 102 + dy], [284, 110 + dy]], 0.3, 1.0, m_dark)
	patch_both([[301, 107 + dy], [285, 101.5 + dy], [261, 98.5 + dy], [255, 102 + dy], [284, 108 + dy]], 0.7, 1.0, m_glass)
	patch_both([[312, 107 + dy], [288, 96 + dy], [254, 90 + dy], [250, 94 + dy], [286, 99 + dy]], 2.2 if not heavy else 3.0, 2.6, m_edge if not heavy else m_plate)
	Kit.add(hull_node, Kit.ellipsoid(Vector3(2.0, 2.0, 2.0) * S, 8, 5), m_teal, d3(334, 126))
	# The utility plinth on the spine.
	var pl := span(213.0)
	Kit.add(hull_node, Kit.slab(dpoly([[236, pl.x + 2], [232, pl.x - 3], [194, pl.x - 3], [190, pl.x + 2]]), -7 * S, 7 * S), m_metal)

func patch_both(poly: Array, lift: float, depth: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]: Kit.patch(dpoly(poly), Callable(self, "surface_z"), lift * S, depth * S, side, st)
	st.generate_normals()
	return Kit.add(hull_node, st.commit(), mat)

## --- weapons (the chin pod) -------------------------------------------------------------------------
func build_weapon(w: String) -> void:
	var n := weapon_node
	var oy := WY
	var ox := 0.0
	if w == "shell":
		ox = -28.0
		oy = -5.0
	var big := w == "shell"
	# The housing: a bevelled pod under the nose (both weapon families share it).
	var housing := [[314, 148], [258, 152], [250, 164], [258, 176 if big else 172], [318, 170 if big else 166], [326, 158]]
	var hp := PackedVector2Array()
	for p in housing: hp.append(d(p[0] + ox, p[1] + oy))
	Kit.add(n, Kit.slab(hp, -9 * S, 9 * S), m_plate)
	Kit.add(n, Kit.slab(dpoly([[300 + ox, 144 + oy], [262 + ox, 152 + oy], [258 + ox, 158 + oy], [302 + ox, 152 + oy]]), -6 * S, 6 * S), m_metal)
	var barrels: Array = []
	var flashes: Array = []
	match w:
		"pulse":
			for y in [154.5, 163.5]:
				var b := Node3D.new()
				n.add_child(b)
				Kit.add(b, Kit.cyl(d(322, 0).x, d(360, 0).x, 3.8 * S, 3.0 * S, d(0, y + oy).y), m_metal)
				Kit.add(b, Kit.cyl(d(356, 0).x, d(366, 0).x, 4.2 * S, 4.2 * S, d(0, y + oy).y), m_edge)
				Kit.add(b, Kit.cyl(d(365, 0).x, d(366.5, 0).x, 2.2 * S, 2.2 * S, d(0, y + oy).y), m_dark)
				for rx in [330, 338, 346]:
					Kit.add(b, Kit.cyl(d(rx - 1, 0).x, d(rx + 1, 0).x, 4.4 * S, 4.4 * S, d(0, y + oy).y), m_dark)
				barrels.append(b)
				flashes.append(d3(370, y + oy))
			Kit.add(n, Kit.slab(dpoly([[266, 157 + oy], [306, 155 + oy], [306, 157 + oy], [266, 159 + oy]]), -9.6 * S, 9.6 * S), m_teal)
		"needle":
			var rail := Node3D.new()
			n.add_child(rail)
			Kit.add(rail, Kit.cyl(d(320, 0).x, d(394, 0).x, 3.0 * S, 1.8 * S, d(0, 160 + oy).y), m_metal)
			var coils: Array = []
			for rx in range(328, 384, 10):
				Kit.add(rail, Kit.cyl(d(rx, 0).x, d(rx + 4, 0).x, 5.6 * S, 5.6 * S, d(0, 160 + oy).y), m_edge)
				var glow := Kit.add(rail, Kit.torus(5.8 * S, 0.7 * S, 18, 5), Kit.solid(Color("1b8f88"), 10.0, 0.0, Color("35d0c2")), d3(rx + 2, 160 + oy))
				glow.rotation.z = PI * 0.5
				coils.append(glow)
			Kit.add(rail, Kit.ellipsoid(Vector3(1.8, 1.8, 1.8) * S, 8, 5), m_energy, d3(395, 160 + oy))
			parts.coils = coils
			barrels.append(rail)
			flashes.append(d3(398, 160 + oy))
		"shell":
			var drum := Node3D.new()
			drum.position = d3(280 + ox, 164 + oy)
			n.add_child(drum)
			var dm := Kit.add(drum, Kit.cyl(-9 * S, 9 * S, 6.5 * S, 6.5 * S, 0, 0, 12), m_metal)
			dm.rotation.y = PI * 0.5
			for k in range(6):
				var bolt := Kit.add(drum, Kit.cyl(-9.6 * S, 9.6 * S, 1.2 * S, 1.2 * S, 0, 0, 6), m_edge)
				bolt.rotation.y = PI * 0.5
				bolt.position = Vector3(cos(TAU * k / 6.0) * 4.2 * S, sin(TAU * k / 6.0) * 4.2 * S, 0)
			parts.drum = drum
			for y in [156.0, 168.0]:
				var b2 := Node3D.new()
				n.add_child(b2)
				Kit.add(b2, Kit.cyl(d(320 + ox, 0).x, d(350 + ox, 0).x, 4.8 * S, 4.2 * S, d(0, y + oy).y), m_metal)
				Kit.add(b2, Kit.cyl(d(348 + ox, 0).x, d(362 + ox, 0).x, 5.6 * S, 5.6 * S, d(0, y + oy).y), m_edge)
				for rx in [352, 357]:
					Kit.add(b2, Kit.slab(dpoly([[rx + ox, y + oy - 6], [rx + ox + 1.2, y + oy - 6], [rx + ox + 1.2, y + oy + 6], [rx + ox, y + oy + 6]]), -6 * S, 6 * S), m_dark)
				barrels.append(b2)
			flashes.append(d3(364 + ox, 162 + oy))
			# The brow gun: the upper shell's barrel, over the nose.
			var by := 124.0 + (-10.0 + 3.0) / 0.35
			var brow := Node3D.new()
			n.add_child(brow)
			Kit.add(brow, Kit.cyl(d(288, 0).x, d(334, 0).x, 5.0 * S, 4.2 * S, d(0, by).y), m_metal)
			Kit.add(brow, Kit.cyl(d(326, 0).x, d(340, 0).x, 5.4 * S, 5.4 * S, d(0, by).y), m_edge)
			Kit.add(brow, Kit.slab(dpoly([[300, by + 4], [284, by + 3], [278, by + 12], [296, by + 12]]), -4 * S, 4 * S), m_metal)
			barrels.append(brow)
			flashes.append(d3(342, by))
		"wave":
			Kit.add(n, Kit.slab(dpoly([[338, 148 + oy], [318, 150 + oy], [318, 170 + oy], [338, 172 + oy]]), -10 * S, 10 * S), m_metal)
			var vanes: Array = []
			for y in [151.0, 160.0, 169.0]:
				var v := Node3D.new()
				v.position = d3(334, y + oy)
				n.add_child(v)
				Kit.add(v, Kit.slab(PackedVector2Array([Vector2(0, -2.8 * S), Vector2(18 * S, -1.8 * S), Vector2(18 * S, 1.8 * S), Vector2(0, 2.8 * S)]), -7 * S, 7 * S), m_edge)
				Kit.add(v, Kit.ellipsoid(Vector3(2.8, 2.8, 2.8) * S, 8, 5), m_energy, Vector3(19 * S, 0, 0))
				vanes.append(v)
			parts.vanes = vanes
			flashes.append(d3(356, 160 + oy))
		_:
			# Lance array: three prongs round the axis, holding a charge between them.
			var holder := Node3D.new()
			n.add_child(holder)
			var array := Node3D.new()
			array.position = d3(320, 160 + oy)
			holder.add_child(array)
			for k in range(3):
				var a := PI * 0.5 + TAU * k / 3.0
				Kit.add(array, Kit.cyl(0, 66 * S, 2.6 * S, 0.4 * S, sin(a) * 8 * S, cos(a) * 8 * S, 8), m_metal)
			var charge := MeshInstance3D.new()
			charge.mesh = Kit.cyl(0.0, -1.0, 1.0, 0.1, 0, 0, 12, false)
			charge.material_override = Kit.glow(Color("35d0c2"), 0.8)
			charge.position = Vector3(62 * S, 0, 0)
			charge.scale = Vector3(52 * S, 5 * S, 5 * S)
			array.add_child(charge)
			parts.charge = charge
			parts.lance = array
			barrels.append(holder)
			flashes.append(d3(388, 160 + oy))
	parts.barrels = barrels
	var fl: Array = []
	for at in flashes:
		var sp := Kit.spot(Color("9af6ec"), 30 * S, 0.0)
		sp.position = at
		n.add_child(sp)
		fl.append(sp)
	parts.flashes = fl

## --- utilities (the spine mount) ---------------------------------------------------------------------
func build_utility(u: String) -> void:
	# (sf107) Utilities are gone: no spine mount.
	if u == "none" or u.is_empty(): return
	var n := utility_node
	match u:
		"salvage":
			var ox := 26.0
			var oy := -4.0
			Kit.add(n, Kit.cyl(0, 16 * S, 4.2 * S, 3.0 * S, 0, 0, 10), m_metal, d3(186 + ox, 86 + oy)).rotation.z = PI * 0.5
			var dish := Node3D.new()
			dish.position = d3(186 + ox, 64 + oy)
			n.add_child(dish)
			var bowl := Kit.add(dish, Kit.cyl(0, 6 * S, 2.5 * S, 14 * S, 0, 0, 16, false), m_plate)
			bowl.rotation.z = PI * 0.5
			Kit.add(dish, Kit.cyl(0, 16 * S, 0.9 * S, 0.7 * S, 0, 0, 6), m_edge).rotation.z = PI * 0.5
			Kit.add(dish, Kit.ellipsoid(Vector3(2.4, 2.4, 2.4) * S, 8, 5), m_amber, Vector3(0, 17 * S, 0))
			parts.dish = dish
			var rings: Array = []
			for k in range(3):
				var r := Kit.add(dish, Kit.torus(1.0, 0.035, 32, 4), Kit.glow(Color("f0b860"), 0.0, 0.0, false), Vector3(0, 17 * S, 0))
				r.scale = Vector3.ONE * 0.01
				rings.append(r)
			parts.scan = rings
		"dash":
			var pod: Array = []
			for st in [[130.0, 4.0], [136.0, 6.5], [150.0, 8.2], [190.0, 8.4], [206.0, 7.0], [214.0, 3.5]]:
				pod.append(Kit.section(d(st[0] + 26, 0).x, d(0, 79).y, st[1] * S, st[1] * 0.9 * S, 14))
			Kit.add(n, Kit.loft(pod), m_plate)
			for rx in [186.0, 200.0, 214.0]:
				Kit.add(n, Kit.cyl(d(rx - 0.6, 0).x, d(rx + 0.6, 0).x, 8.7 * S, 8.7 * S, d(0, 79).y), m_dark)
			Kit.add(n, Kit.slab(dpoly([[200, 86], [222, 86], [226, 90], [196, 90]]), -4 * S, 4 * S), m_metal)
			Kit.add(n, Kit.cyl(d(150, 0).x, d(156, 0).x, 3.4 * S, 5.0 * S, d(0, 79).y, 0, 12, false), m_dark)
			var core := Kit.add(n, Kit.cyl(d(154, 0).x, d(155, 0).x, 3.0 * S, 3.0 * S, d(0, 79).y), Kit.solid(Color("1b8f88"), 10.0, 0.0, Color("35d0c2")))
			parts.dash_core = core
			var df := MeshInstance3D.new()
			df.mesh = Kit.cyl(0.0, -1.0, 1.0, 0.15, 0, 0, 12, false)
			df.material_override = Kit.glow(Color("35d0c2"), 0.0)
			df.position = d3(152, 79)
			df.scale = Vector3(54 * S, 5.5 * S, 5.5 * S)
			n.add_child(df)
			parts.dash_flame = df
		_:
			# Halo generator: a squat emitter, its ring hovering over it when charged.
			var base := Kit.add(n, Kit.cyl(0, 10 * S, 14 * S, 11 * S, 0, 0, 16), m_plate, d3(213, 86))
			base.rotation.z = PI * 0.5
			Kit.add(n, Kit.ellipsoid(Vector3(10, 4, 10) * S, 14, 6), m_metal, d3(213, 72))
			Kit.add(n, Kit.ellipsoid(Vector3(6, 2.2, 6) * S, 12, 5), m_energy, d3(213, 70.5))
			var ring := Kit.add(n, Kit.torus(24 * S, 1.3 * S, 40, 6), Kit.solid(Color("1b8f88"), 10.0, 0.0, Color("35d0c2"), 0.0), d3(213, 62))
			parts.halo_ring = ring
			var shield := Kit.add(n, Kit.ellipsoid(Vector3(150, 74, 80) * S, 28, 14), Kit.glow(Color("9af6ec"), 0.0, 0.0, true), d3(232, 124))
			shield.visible = false
			parts.shield = shield

## --- animation -----------------------------------------------------------------------------------
func _process(delta: float) -> void:
	clock += delta
	var boost := 1.0 + (0.35 if active else 0.0)
	var light: bool = gear.hull == "light"
	var len := (74.0 if not light else 84.0) * S * boost * (1.0 + 0.08 * sin(clock * 9.0))
	var half := (12.0 if gear.hull != "heavy" else 13.0) * S
	if flame != null:
		flame.scale = Vector3(len, half, half)
		flame_mat.set_shader_parameter("power", 0.7 + 0.25 * (boost - 1.0))
	# The armour's exploded view (hull focus + ACTIVATE).
	var want := 1.0 if active and focus == "hull" else 0.0
	explode = move_toward(explode, want, delta * 2.5)
	for i in range(plates.size()):
		plates[i].scale = Vector3(1, 1, 1.0 + 0.22 * ease(explode, -2.0))
	animate_weapon(delta)
	animate_utility()

func animate_weapon(_delta: float) -> void:
	var w: String = gear.weapon
	var period: float = {"pulse": 0.3, "needle": 0.22, "shell": 0.6, "wave": 0.4, "lance": 0.4}.get(w, 0.3)
	var barrels: Array = parts.get("barrels", [])
	var flashes: Array = parts.get("flashes", [])
	for i in range(barrels.size()):
		var t := fposmod(clock / period + i * 0.5, 1.0) if active else 1.0
		var kick := (1.0 - smoothstep(0.0, 0.6, t)) if active else 0.0
		(barrels[i] as Node3D).position.x = -kick * (5.0 if w == "shell" else 2.5) * S
	for i in range(flashes.size()):
		var t2 := fposmod(clock / period + i * 0.5, 1.0)
		var f := (1.0 - smoothstep(0.0, 0.25, t2)) if active else 0.0
		((flashes[i] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("power", 1.6 * f)
	if parts.has("coils"):
		var coils: Array = parts.coils
		for i in range(coils.size()):
			var lit := 0.0
			if active: lit = maxf(0.0, 1.0 - absf(fposmod(clock / period * 1.0, 1.0) * coils.size() - i))
			((coils[i] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("flash", 0.4 + lit * 3.0 if active else 0.0)
	if parts.has("drum") and active:
		(parts.drum as Node3D).rotation.z = -clock * 2.0
	if parts.has("vanes"):
		var vanes: Array = parts.vanes
		for i in range(vanes.size()):
			(vanes[i] as Node3D).rotation.x = (0.5 * sin(clock * 6.0 + i * 2.1)) if active else 0.0
	if parts.has("charge"):
		var ch: MeshInstance3D = parts.charge
		var pulse := 0.5 + 0.5 * sin(clock * 10.0)
		(ch.material_override as ShaderMaterial).set_shader_parameter("power", (0.6 + 1.2 * pulse) if active else 0.25)
		(parts.lance as Node3D).rotation.x = clock * 1.5 if active else 0.0

func animate_utility() -> void:
	if parts.has("dish"):
		(parts.dish as Node3D).rotation.y = clock * (2.4 if active else 0.5)
		var rings: Array = parts.scan
		for k in range(rings.size()):
			var t := fposmod(clock * 0.7 + k / 3.0, 1.0)
			var r: MeshInstance3D = rings[k]
			r.visible = active
			r.scale = Vector3.ONE * (0.05 + t * 0.6)
			(r.material_override as ShaderMaterial).set_shader_parameter("power", (1.0 - t) * 1.2)
	if parts.has("dash_flame"):
		var df: MeshInstance3D = parts.dash_flame
		(df.material_override as ShaderMaterial).set_shader_parameter("power", (1.1 + 0.2 * sin(clock * 30.0)) if active else 0.0)
		df.visible = active
		((parts.dash_core as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("flash", 1.5 if active else 0.0)
	if parts.has("halo_ring"):
		var ring: MeshInstance3D = parts.halo_ring
		ring.visible = not active
		ring.position.y = d(0, 62).y + sin(clock * 2.0) * 1.5 * S
		ring.rotation.y = clock * 0.6
		var sh: MeshInstance3D = parts.shield
		sh.visible = active
		(sh.material_override as ShaderMaterial).set_shader_parameter("power", 0.9 + 0.2 * sin(clock * 4.0))

## Where the camera looks for a part (model space).
func focus_point(part: String) -> Vector3:
	var p: Vector2 = FOCUS.get(part, FOCUS.hull)
	if part == "weapon" and gear.weapon == "shell": p = Vector2(310, 140)
	return d3(p.x, p.y)

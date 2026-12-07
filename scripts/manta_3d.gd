extends Node3D
## (sf100) The baby void manta as a 3D model, for the hangar's close-up viewer only (in flight it
## is a small pixel sprite: manta_art.gd). Rounded body, wings that start at the head and sweep
## back, two soft head lobes, a short curled tail and one big luminous eye on top of the head.
## Dark teal skin, restrained cyan edges. In the hangar it swims in place, now and then curls up,
## and reacts to a touch (poke); ACTIVATE shows its attack: the eye brightens, the face turns a
## little feral and an energy bolt leaves.
## Model space: x forward, y up, z to its left; 1 design unit (the concept drawing's) = S.
const Kit = preload("res://scripts/mesh_kit.gd")
const S := 0.02
const SPAN := 52.0
const WING_U := 9
const WING_V := 6

var markings := 0
var clock := 0.0
var rng := RandomNumberGenerator.new()
## Curling: 0..1, and the clock for the next curl.
var curl := 0.0
var curl_hold := 0.0
var next_curl := 6.0
## A touch: a startle that fades (1 → 0).
var startle := 0.0
## ACTIVATE: the attack demo cycle.
var active := false
var attack_t := 0.0

var body: Node3D
var wings: Array[MeshInstance3D] = []
var wing_mesh: Array[ArrayMesh] = []
var tail: MeshInstance3D
var tail_mesh := ArrayMesh.new()
var eye: Node3D
var pupil: MeshInstance3D
var lid: MeshInstance3D
var brow: MeshInstance3D
var halo: MeshInstance3D
var bolt: MeshInstance3D
var marks: Array[MeshInstance3D] = []

var m_skin := Kit.solid(Color("1d5a64"), 30.0, 0.35, Color.BLACK, 0.3)
var m_belly := Kit.solid(Color("0e2f36"), 20.0, 0.2, Color.BLACK, 0.15)
var m_wing := Kit.solid(Color("15464f"), 26.0, 0.3, Color.BLACK, 0.35)
var m_edge := Kit.solid(Color("2c8f98"), 10.0, 0.0, Color("2a9aa4"), 0.0)
var edge_mesh: Array[ArrayMesh] = []
var m_eye := Kit.solid(Color("5fe8f0"), 90.0, 1.0, Color("2fbfc8"), 0.0)
var m_pupil := Kit.solid(Color("04161a"), 60.0, 0.8)
var m_mark := Kit.solid(Color("7ff6ff"), 10.0, 0.0, Color("5fe0e8"), 0.0)

func _init(marking_level: int = 0) -> void:
	markings = clampi(marking_level, 0, 3)
	rng.seed = 77

func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	# (sf101) The body: a flat, domed disc lofted head to tail (a manta's), darker underneath, its
	# sides running into the wings' thick roots.
	var rings: Array = []
	var belly_rings: Array = []
	for i in range(15):
		var t := float(i) / 14.0
		var x := lerpf(-36.0, 42.0, t)
		var bulge := sin(PI * pow(t, 0.8))
		var w := 6.0 + 20.0 * bulge
		var h := 2.5 + 9.5 * bulge
		rings.append(Kit.section(x * S, 1.5 * bulge * S, h * S, w * S, 20, 2.3))
		belly_rings.append(Kit.section(x * S, -1.2 * bulge * S, h * 0.82 * S, w * 0.96 * S, 20, 2.3))
	Kit.add(body, Kit.loft(rings), m_skin)
	Kit.add(body, Kit.loft(belly_rings), m_belly, Vector3(0, -1.6 * S, 0))
	# The head lobes (cephalic fins, soft and rolled on a baby), curling forward and down.
	for side in [-1.0, 1.0]:
		var lpts: Array = []
		for k in range(9):
			var t2 := k / 8.0
			lpts.append(Vector3(36.0 + 14.0 * t2, -1.0 - 4.0 * t2 * t2 - 3.0 * sin(PI * t2) * t2, side * (12.0 - 3.0 * t2)))
		var lm := ArrayMesh.new()
		var arr := tube(lpts, 3.4, 1.6, 8)
		Kit_set(lm, arr[0], arr[1], arr[2])
		Kit.add(body, lm, m_skin)
	# A small mouth under the front.
	Kit.add(body, Kit.ellipsoid(Vector3(2.0, 1.0, 7) * S, 10, 5), m_pupil, Vector3(41 * S, -3.5 * S, 0))
	# Markings on the back: more with progress, never bigger.
	for i in range(markings + 1):
		var at: Vector3 = [Vector3(-12, 13.5, 6), Vector3(-12, 13.5, -6), Vector3(-24, 12, 0), Vector3(-2, 14.5, 0)][i]
		marks.append(Kit.add(body, Kit.ellipsoid(Vector3(3.2, 1.0, 2.2) * S, 8, 4), m_mark, at * S))
	# Wings (rebuilt every frame: they wave, fold and flare).
	for side in [-1.0, 1.0]:
		var m := ArrayMesh.new()
		wing_mesh.append(m)
		var wi := Kit.add(body, m, m_wing)
		wings.append(wi)
		# The wing's restrained cyan leading edge.
		var em := ArrayMesh.new()
		edge_mesh.append(em)
		Kit.add(body, em, m_edge)
	m_wing.set_shader_parameter("rimc", Color("7ff6ff"))
	m_wing.set_shader_parameter("rim", 0.35 + 0.15 * markings)
	tail = Kit.add(body, tail_mesh, m_skin)
	# The eye: one big luminous eye on top of the head, its halo, the pupil, a lid and a brow.
	eye = Node3D.new()
	eye.position = Vector3(25, 9, 0) * S
	body.add_child(eye)
	Kit.add(eye, Kit.ellipsoid(Vector3(8.5, 8.5, 8.5) * S, 16, 10), m_eye)
	# A soft socket of skin round the eye's base, so it sits in the head.
	Kit.add(eye, Kit.torus(8.2 * S, 2.0 * S, 24, 6), m_skin, Vector3(0, -2.5, 0) * S)
	pupil = Kit.add(eye, Kit.ellipsoid(Vector3(3.6, 4.6, 4.2) * S, 12, 8), m_pupil, Vector3(6.2, 0.6, 0) * S)
	var shine := Kit.add(eye, Kit.ellipsoid(Vector3(1.6, 1.6, 1.6) * S, 8, 5), Kit.solid(Color.WHITE, 10.0, 0.0, Color.WHITE, 0.0), Vector3(6.6, 4.4, 2.4) * S)
	shine.name = "Shine"
	lid = Kit.add(eye, Kit.ellipsoid(Vector3(9.2, 9.2, 9.2) * S, 16, 10), m_skin)
	lid.scale = Vector3(1, 0.02, 1)
	brow = Kit.add(eye, Kit.ellipsoid(Vector3(8, 2, 6) * S, 10, 5), m_skin, Vector3(1, 9, 0) * S)
	halo = Kit.spot(Color("5fe8f0"), 44 * S, 0.3)
	eye.add_child(halo)
	bolt = MeshInstance3D.new()
	bolt.mesh = Kit.cyl(0.0, -1.0, 1.0, 0.25, 0, 0, 10, false)
	bolt.material_override = Kit.glow(Color("5fe8f0"), 0.0)
	bolt.scale = Vector3(34 * S, 2.6 * S, 2.6 * S)
	bolt.visible = false
	add_child(bolt)
	update_pose(0.0)

## A touch: it startles a little, flares its wings, then curls up for a moment.
func poke() -> void:
	startle = 1.0
	if curl < 0.2: next_curl = 0.45

func _process(delta: float) -> void:
	clock += delta
	startle = maxf(0.0, startle - delta * 1.6)
	# Curling now and then (not while attacking).
	next_curl -= delta
	if next_curl <= 0.0 and not active:
		curl_hold = 1.1
		next_curl = rng.randf_range(7.0, 11.0)
	curl_hold = maxf(0.0, curl_hold - delta)
	curl = move_toward(curl, 1.0 if curl_hold > 0.0 else 0.0, delta * (2.2 if curl_hold > 0.0 else 1.6))
	if active: attack_t = fposmod(attack_t + delta, 1.4)
	else: attack_t = 0.0
	update_pose(delta)

func update_pose(_delta: float) -> void:
	var c := ease(curl, -2.0)
	# Attack cycle: the eye brightens for 0.2 s, then the bolt.
	var glow := 0.0
	var fire := -1.0
	var feral := active
	if active:
		if attack_t > 0.4 and attack_t < 0.6: glow = (attack_t - 0.4) / 0.2
		if attack_t >= 0.6 and attack_t < 1.0: fire = (attack_t - 0.6) / 0.4
	# Idle swimming: a slow bob, pitch and roll; a startle jerks it back.
	body.position = Vector3(-startle * startle * 0.18, sin(clock * 1.3) * 0.05 - c * 0.04, 0)
	body.rotation = Vector3(sin(clock * 0.7) * 0.06, 0, sin(clock * 0.9) * 0.07 - c * 0.25 + startle * 0.2)
	# Wings: a gentle wave; faster and wider when startled or attacking; folded down when curled.
	var amp := (0.32 + 0.5 * startle + (0.25 if feral else 0.0)) * (1.0 - 0.7 * c)
	var speed := 2.1 + 5.0 * startle + (1.6 if feral else 0.0)
	for w in range(2):
		build_wing(wing_mesh[w], -1.0 if w == 0 else 1.0, amp, speed, c, edge_mesh[w])
	build_tail(c)
	# The eye: closed in a happy arc while curled, wide when startled, a slit when feral.
	var open := clampf(1.0 - c * 1.2, 0.0, 1.0)
	lid.scale = Vector3(1, 0.02 + 0.98 * (1.0 - open), 1)
	lid.visible = open < 0.97
	lid.position = Vector3(0, (1.0 - open) * 2.0, 0) * S
	pupil.scale = Vector3(1, 1, 1) * (1.0 + 0.25 * startle) if not feral else Vector3(1.0, 1.15, 0.38)
	# (A brow only when it attacks: low and focused.)
	brow.visible = feral
	brow.position = Vector3(2, 7.0, 0) * S
	brow.rotation.z = -0.35
	(halo.material_override as ShaderMaterial).set_shader_parameter("power", (0.3 + 1.4 * glow + 0.4 * startle) * open)
	m_eye.set_shader_parameter("flash", 1.5 * glow + 0.4 * startle)
	bolt.visible = fire >= 0.0
	if fire >= 0.0:
		bolt.position = body.position + Vector3(46 + fire * 160, 2, 0) * S
		(bolt.material_override as ShaderMaterial).set_shader_parameter("power", 1.4 * (1.0 - fire))

## One wing: span s (0 at the body, 1 at the tip) × chord u (leading → trailing), a thick root
## thinning to a pointed, swept-back tip (sf101: two surfaces, so it has body, not a sheet).
func build_wing(mesh: ArrayMesh, side: float, amp: float, speed: float, c: float, edge: ArrayMesh = null) -> void:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	var grid: Array = []
	var thick: Array = []
	for i in range(WING_U + 1):
		var s := float(i) / WING_U
		var le := 30.0 - 62.0 * pow(s, 1.3)
		var te := lerpf(-22.0, -34.0, s) - 4.0 * sin(PI * s)
		var lift := amp * pow(s, 1.5) * sin(clock * speed - s * 1.3) * SPAN * 0.9 - c * 30.0 * s * s + 3.0 * s * s
		var z := (14.0 + s * SPAN * (1.0 - 0.3 * c))
		var row: Array = []
		var trow: Array = []
		for j in range(WING_V + 1):
			var u := float(j) / WING_V
			var x := lerpf(le, te, u)
			var camber := 3.0 * (1.0 - s) * sin(PI * u)
			row.append(Vector3(x, lift + camber - 1.0, side * z) * S)
			trow.append(5.0 * pow(1.0 - s, 1.2) * pow(sin(PI * u), 0.7) * S)
		grid.append(row)
		thick.append(trow)
	for face in [1.0, -1.0]:
		for i in range(WING_U + 1):
			for j in range(WING_V + 1):
				var p: Vector3 = grid[i][j] + Vector3(0, face * 0.5 * float(thick[i][j]), 0)
				var a: Vector3 = grid[mini(i + 1, WING_U)][j] - grid[maxi(i - 1, 0)][j]
				var b: Vector3 = grid[i][mini(j + 1, WING_V)] - grid[i][maxi(j - 1, 0)]
				pos.append(p)
				nor.append((b.cross(a) * side * face).normalized())
	var half := (WING_U + 1) * (WING_V + 1)
	for f in range(2):
		for i in range(WING_U):
			for j in range(WING_V):
				var k := f * half + i * (WING_V + 1) + j
				idx.append_array([k, k + 1, k + WING_V + 1, k + 1, k + WING_V + 2, k + WING_V + 1])
	Kit_set(mesh, pos, nor, idx)
	if edge == null: return
	# The leading edge: a thin strip along the first chord row, lifted a hair above the skin.
	var ep := PackedVector3Array()
	var en := PackedVector3Array()
	var ei := PackedInt32Array()
	for i in range(WING_U + 1):
		var a0: Vector3 = grid[i][0]
		var a1: Vector3 = a0.lerp(grid[i][1], 0.45 + 0.3 * markings / 3.0)
		ep.append_array([a0 + Vector3(0, 0.004, 0), a1 + Vector3(0, 0.004, 0)])
		en.append_array([nor[i * (WING_V + 1)], nor[i * (WING_V + 1) + 1]])
	for i in range(WING_U):
		var k := i * 2
		ei.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	Kit_set(edge, ep, en, ei)

static func Kit_set(mesh: ArrayMesh, pos: PackedVector3Array, nor: PackedVector3Array, idx: PackedInt32Array) -> void:
	mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

## The tail: a tapering tube along a short curl, tightening into a spiral as it curls up.
func build_tail(c: float) -> void:
	# Two cubic curves (the concept's), in the x-y plane (y up), blended by the curl.
	var rest := [[Vector2(-34, -6), Vector2(-52, -12), Vector2(-62, -26), Vector2(-52, -34)], [Vector2(-52, -34), Vector2(-44, -40), Vector2(-38, -30), Vector2(-46, -26)]]
	var tight := [[Vector2(-34, -4), Vector2(-56, -6), Vector2(-64, 12), Vector2(-52, 20)], [Vector2(-52, 20), Vector2(-42, 26), Vector2(-34, 14), Vector2(-44, 10)]]
	var pts: Array = []
	for seg in range(2):
		for k in range(8):
			var t := k / 8.0
			var a := bez(rest[seg], t)
			var b := bez(tight[seg], t)
			var sway := Vector2(0, sin(clock * 1.7 - (seg + t)) * 1.5)
			pts.append(a.lerp(b, c) + sway)
	pts.append(rest[1][3].lerp(tight[1][3], c))
	var p3: Array = []
	for p in pts: p3.append(Vector3(p.x, p.y, 0))
	var arr := tube(p3, 4.0, 1.2, 8)
	Kit_set(tail_mesh, arr[0], arr[1], arr[2])

## A tapering tube through points (design units): [positions, normals, indices].
static func tube(pts: Array, r0: float, r1: float, segs: int) -> Array:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var dir: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := side.cross(dir).normalized()
		var r := lerpf(r0, r1, float(i) / (pts.size() - 1)) * S
		for k in range(segs):
			var a := TAU * k / segs
			var n := up * cos(a) + side * sin(a)
			pos.append(p * S + n * r)
			nor.append(n)
	for i in range(pts.size() - 1):
		for k in range(segs):
			var a3 := i * segs + k
			var b3 := i * segs + (k + 1) % segs
			idx.append_array([a3, b3, a3 + segs, b3, b3 + segs, a3 + segs])
	return [pos, nor, idx]

static func bez(c: Array, t: float) -> Vector2:
	var u := 1.0 - t
	return c[0] * u * u * u + c[1] * 3.0 * u * u * t + c[2] * 3.0 * u * t * t + c[3] * t * t * t

extends RefCounted
## THE ORRERY (World 3 boss): an ancient clockwork of the Hollow Moon — broken rings of carved
## stone and crystal turning in three dimensions around a single pale moon-eye, with moonlets
## threaded on them like beads. Each ring is modelled as a thick 3D band of stone blocks: the
## rings tilt, precess and spin, every block is lit from the upper left, and the halves behind the
## eye are drawn behind it (depth-sorted), so it reads as a real object turning in space. The eye
## is a cratered moon whose iris rolls round to face the ship when the rings open, and rolls away
## to its stone back when they close.
##
## Every ring has a gap. The eye can only be hurt when the gaps line up towards the ship.
##
## Entrance (3.2 s, harmless): the blocks drift in and lock together into rings, the rings wind
##   down from a blur of spinning, and the eye opens.
## Attacks:
##   sling: a moonlet glows and a dashed line shows its aim, then it breaks off its ring and flies
##     at the ship, curving after it (1, then 2 from sector 3, 3 in sector 5);
##   align: every gap turns to face the ship and the eye rises or sinks to the ship's height; the
##     line is marked red and a beam fires down it. The eye stays open for a while after — shoot it;
##   (fault: crystal spires erupting from the ground in marked columns; no longer used since sf61)
##   eclipse (special, sector 3+): the sky dims and the moon's shadow gathers where the ship is
##     (a dashed red oval marks it for 1.3 s); then the moonlets leave their rings and ring the
##     eclipse, circling its edge, and the shadowy area between them slowly creeps after the
##     ship. Inside the eclipse the ship takes damage; the moonlets hurt to touch. Then the rings
##     open. (sf61: it used to black out the sky, with a black disc and the moonlets sweeping
##     round the whole screen.)
## Sector 5: THE GRAND ORRERY (five rings, a burning corona). Super attack: GRAND ALIGNMENT (the
## rings spin wild and beams sweep down the screen and back while moonlets fly).
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const EYE_TEX = preload("res://assets/orrery-eye.png")
const MOONLET = preload("res://assets/orrery-moonlet.png")
## Painted sphere radii (px) in the textures.
const EYE_TEX_R := 73.6
## The clockwork eye set in the moon: a glass eyeball, a tinted iris, brass shutter blades.
const EYEBALL = preload("res://assets/orrery-eyeball.png")
const IRIS = preload("res://assets/orrery-iris.png")
const APERTURE_BLADES := 7
const BRASS := Color("c9a25a")
const BRASS_DARK := Color("4a3418")
const LIGHT_ANGLE := -2.2
const MOON_TEX_R := 29.4
## Rings, innermost first (local px at scale 1): radius, band width, thickness, blocks, gap
## blocks, base tilts about x and y, spin speed (rad/s).
const RINGS := [
	{"r": 100.0, "w": 16.0, "t": 15.0, "n": 16, "gap": 3, "a": 1.15, "b": 0.30, "spin": 0.50},
	{"r": 140.0, "w": 18.0, "t": 16.0, "n": 20, "gap": 3, "a": 0.35, "b": 1.20, "spin": -0.36},
	{"r": 178.0, "w": 18.0, "t": 17.0, "n": 22, "gap": 3, "a": 0.90, "b": -0.80, "spin": 0.42},
	{"r": 212.0, "w": 20.0, "t": 18.0, "n": 24, "gap": 3, "a": 1.30, "b": 0.55, "spin": -0.30},
	{"r": 242.0, "w": 22.0, "t": 18.0, "n": 26, "gap": 4, "a": 0.60, "b": -1.25, "spin": 0.26},
]
## Rings by sector (it gains one each sector but the fourth), size, and resting height.
const RING_COUNT := [2, 3, 4, 4, 5]
const SCALES := [0.84, 0.88, 0.92, 0.96, 1.0]
const EYE_R := 58.0
const MOON_R := 15.0
const FOCAL := 1100.0
const ENTER_TIME := 3.2
## Evolution: prism crystals sprout from the moon-eye's rim (local px at scale 1: [x, y,
## angle_deg, size, from_stage, piece]).
const CRYSTALS := [
	[0, -53, 270, 0.6, 2, "cluster"], [46, 29, 30, 0.55, 2, "cluster"],
	[-48, 26, 150, 0.55, 3, "cluster"],
	[36, -38, 315, 0.55, 4, "cluster"], [-36, -38, 225, 0.55, 4, "cluster"],
	[0, 55, 90, 0.65, 5, "cluster"], [53, -10, 350, 0.6, 5, "cluster"], [-53, -10, 190, 0.6, 5, "cluster"],
]
## Carved stone in three tones (blue-grey, warm grey, dark slate), picked per block.
const STONES := [Color(0.5, 0.52, 0.64), Color(0.6, 0.55, 0.56), Color(0.38, 0.39, 0.5)]
const CRYSTAL := Color(0.45, 0.9, 1.0)
const GOLD := Color(1.0, 0.82, 0.4)
const RED := Color(1.0, 0.35, 0.3)
const LIGHT := Vector3(-0.45, -0.65, -0.62)
## Half-way between the light and the viewer (for the specular glint).
const HALF := Vector3(-0.26, -0.37, -0.89)

## Batches the eye's shutter and bezel.
var fm: RefCounted = null
var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Ring state: spin angles, and how aligned (gap toward the ship) each ring is, 0..1.
var spins := PackedFloat32Array()
var aligned := 0.0
## 0..1: how far the eye has rolled round to face the ship.
var eye_open := 0.0
## Time left watching its slung moonlets (the eye stays open and can be hurt).
var stare := 0.0
## Where the eye looks (local direction to the ship).
var look := Vector2.LEFT
var ship := Vector2(-600, 0)
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## Moonlets: position along their rings, and time until a slung one grows back.
var moon_phase := PackedFloat32Array()
var moon_gone := PackedFloat32Array()
## The moonlets about to be slung (ring indices), and where they leave from this frame.
var sling_idx: Array = []
var sling_from: Array = []
## Crystal fault: columns left to erupt, time to the next, and the screen x of this frame's.
var fault_left := 0
var fault_timer := 0.0
var fault_x := 0.0
var fault_dir := 1.0
## The slot left clear (a wide safe gap in the fault).
var fault_skip := 0
## Eclipse: 0..1 darkness, and how far the moonlets have left their rings for the wide orbits.
var dark := 0.0
var orbit := 0.0
## The eclipse's shadow (local): where it is, how formed it is (0..1), and whether it burns.
var umbra := Vector2(-2000.0, 0.0)
var umbra_form := 0.0
var umbra_live := false
var top_y := -250.0
var bottom_y := 250.0
## The super attack (run by the game): the rings spin wild.
var grand := false
var prism_aim := PI
var left_x := -1000.0
var right_x := 300.0
## Cached every step for contact tests: each ring's projected centreline and half width, and
## the moonlets' positions and radii (local).
var ring_lines: Array = []
var ring_half := PackedFloat32Array()
var moon_pos := PackedVector2Array()
var moon_rad := PackedFloat32Array()
var reach := 0.0

## Per ring: the blocks' fixed angles (cos/sin of their two ends) and flags (bits 0–1 stone tone,
## 4 crystal, 8 beside the gap), worked out once.
var blocks: Array = []

func configure(sector: int) -> void:
	stage = clampi(sector, 1, 5)
	k = SCALES[stage - 1]
	blocks.clear()
	for i in range(ring_count()):
		var ring: Dictionary = RINGS[i]
		var count: int = ring.n
		var gap: int = ring.gap
		var step := TAU / count
		var c0 := PackedFloat32Array()
		var s0 := PackedFloat32Array()
		var c1 := PackedFloat32Array()
		var s1 := PackedFloat32Array()
		var info := PackedInt32Array()
		for j in range(count):
			var mid := (j + 0.5) * step - PI
			if absf(mid) < step * gap * 0.5: continue
			c0.append(cos(mid - step * 0.44))
			s0.append(sin(mid - step * 0.44))
			c1.append(cos(mid + step * 0.44))
			s1.append(sin(mid + step * 0.44))
			var hash := (i * 31 + j * 17) % 11
			var flags := (i * 7 + j * 5) % 3
			if hash == 3 or hash == 7: flags |= 4
			if absf(mid) < step * (gap * 0.5 + 1.1): flags |= 8
			info.append(flags)
		blocks.append([c0, s0, c1, s1, info])
	spins.resize(ring_count())
	moon_phase.resize(ring_count())
	moon_gone.resize(ring_count())
	for i in range(ring_count()):
		spins[i] = i * 1.7
		moon_phase[i] = i * 2.3 + 0.8
		moon_gone[i] = 0.0
	refresh_cache()

func ring_count() -> int:
	return RING_COUNT[stage - 1]

## --- the 3D model ------------------------------------------------------------------------------
## Ring i's tilts right now (they precess slowly).
func tilts(i: int) -> Vector2:
	var ring: Dictionary = RINGS[i]
	return Vector2(float(ring.a) + 0.22 * sin(clock * 0.31 + i * 1.3), float(ring.b) + 0.26 * sin(clock * 0.23 + i * 2.1))

## Ring i's basis: its in-plane axes (ex, ey) and its normal (ez), after spin and tilt.
func basis(i: int) -> Basis:
	var t := tilts(i)
	return Basis(Vector3.UP, t.y) * Basis(Vector3.RIGHT, t.x) * Basis(Vector3.BACK, spins[i])

## Radius multiplier (the rings fly in from wide during the entrance).
func spread() -> float:
	return lerpf(2.6, 1.0, smoothstep(0.2, 2.4, timer)) if phase == "enter" else 1.0

## A point on ring i: radius r, angle phi, height h (local 3D, px).
func ring_point(b: Basis, r: float, phi: float, h: float) -> Vector3:
	return (b.x * cos(phi) + b.y * sin(phi)) * r + b.z * h

## Perspective projection onto the screen (z points away from the viewer).
func project(p: Vector3) -> Vector2:
	var f := FOCAL / (FOCAL + p.z)
	return Vector2(p.x, p.y) * f

## The spin that turns ring i's gap to face the ship (straight left on screen).
func facing_spin(i: int) -> float:
	var t := tilts(i)
	return atan2(-sin(t.x) * sin(t.y), -cos(t.y))

func eye_point() -> Vector2:
	return Vector2(0, sin(clock * 1.1) * 3.0) * k

func weak_point() -> Vector2:
	return eye_point()

func weak_radius() -> float:
	return EYE_R * k * 0.85

func active() -> bool:
	return phase != "enter"

## The gaps line up on the ship: the eye can be hurt.
func exposed() -> bool:
	return eye_open > 0.6 and phase != "enter" and not grand and not super_on

## Watching its slung moonlets fly: the eye is open, and can be hurt.
func watching() -> bool:
	return phase == "sling_tell" or stare > 0.0

func eclipsing() -> bool:
	return dark > 0.05

## --- behaviour ------------------------------------------------------------------------------
func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return [2.3, 2.1, 1.9, 1.75, 1.6][stage - 1] * 0.85 * pace()

func next_attack() -> String:
	# (The crystal fault was taken out in sf61, at Jim's request; its code is kept, unused.)
	var order: Array = ["sling", "align"]
	if stage >= 3: order = ["sling", "align", "eclipse"]
	if stage >= 5: order = ["sling", "align", "eclipse", "sling", "align"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func sling_count() -> int:
	return [1, 1, 2, 2, 3][stage - 1]

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

## Should the game move the eye to the ship's height (while the gaps line up)?
func tracking() -> bool:
	return phase == "align_tell" and timer < 0.6 * pace()

## Holding still (the beam line is set, or the window is open).
func holding() -> bool:
	return phase in ["align_tell", "aligned", "eclipse_end"] and not tracking()

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: nothing.
func cut_short() -> void:
	match phase:
		"sling_tell", "align_tell", "fault":
			fault_left = 0
			begin("idle", 0.6)
		"eclipse_tell", "eclipse":
			# The shadow fades out as at the end of an eclipse (then it is "aligned").
			umbra_live = false
			begin("eclipse_end")

func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	sling_from.clear()
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 112.0 - entity_pos.y
	bottom_y = 608.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	look = look.lerp(ship_local.normalized(), minf(1.0, delta * 4.0))
	var align_goal := 0.0
	var dark_goal := 0.0
	var orbit_goal := 0.0
	match phase:
		"enter":
			if timer >= 2.6 and timer - delta < 2.6: events.append("eyes")
			if timer >= ENTER_TIME:
				events.append("ready")
				begin("idle", idle_time())
		"idle":
			if timer >= 0.0: start(next_attack())
		"sling_tell":
			if timer >= 0.8 * pace():
				for i in sling_idx:
					sling_from.append(moonlet_point(int(i)))
					moon_gone[int(i)] = 4.0
				events.append("sling")
				stare = 0.9
				begin("idle", idle_time())
		"align_tell":
			align_goal = 1.0
			# It rises or sinks to the ship's height, then the line is marked and the beam fires.
			if timer >= 0.6 * pace() and timer - delta < 0.6 * pace(): events.append("lane")
			if timer >= 0.6 * pace() + 1.05: begin("aligned")
		"aligned":
			# The window: the gaps stay lined up and the eye stays open.
			align_goal = 1.0
			if timer >= 2.4: begin("idle", idle_time())
		"fault":
			fault_timer -= delta
			if fault_timer <= 0.0 and fault_left > 0:
				# Slots run evenly across the field; one is left out, so there is always a wide gap.
				var n := 3 + stage
				var j := n - fault_left
				if j >= fault_skip: j += 1
				var t := float(j) / float(n)
				fault_x = lerpf(90.0, 690.0, t if fault_dir > 0.0 else 1.0 - t)
				events.append("fault")
				fault_left -= 1
				fault_timer = 0.3 * pace()
			if fault_left <= 0 and fault_timer <= -0.6: begin("idle", idle_time())
		"eclipse_tell":
			dark_goal = ECLIPSE_DIM
			# The shadow gathers where the ship was when it began (marked), growing in.
			umbra_form = minf(1.0, timer / umbra_tell())
			if timer >= umbra_tell():
				events.append("eclipse")
				umbra_live = true
				begin("eclipse")
		"eclipse":
			dark_goal = ECLIPSE_DIM
			orbit_goal = 1.0
			# The eclipse creeps after the ship (slower than it flies), staying on the playfield.
			umbra = umbra.move_toward(ship, umbra_speed() * clampf(timer / UMBRA_EASE, 0.25, 1.0) * delta)
			umbra.x = clampf(umbra.x, left_x + 40.0, left_x + 780.0)
			umbra.y = clampf(umbra.y, top_y, bottom_y)
			if timer >= 3.5 + 0.2 * stage:
				umbra_live = false
				begin("eclipse_end")
		"eclipse_end":
			umbra_live = false
			umbra_form = maxf(0.0, umbra_form - delta * 2.0)
			dark_goal = 0.0
			align_goal = 1.0
			if timer >= 0.9: begin("aligned")
	if grand: align_goal = 0.0
	dark = move_toward(dark, dark_goal, delta * 1.4)
	orbit = move_toward(orbit, orbit_goal, delta * 1.2)
	# The rings turn: freely, or round to line their gaps up on the ship.
	var tracking_rate := 3.2
	var worst := 1.0
	for i in range(ring_count()):
		var ring: Dictionary = RINGS[i]
		var wild := 5.0 if grand else (1.0 + 5.0 * (1.0 - smoothstep(0.4, 2.6, timer)) if phase == "enter" else 1.0)
		if align_goal > 0.5:
			var want := facing_spin(i)
			var diff := wrapf(want - spins[i], -PI, PI)
			spins[i] += clampf(diff, -tracking_rate * delta, tracking_rate * delta)
			worst = minf(worst, cos(wrapf(want - spins[i], -PI, PI)))
		else:
			spins[i] += float(ring.spin) * wild * delta
			worst = minf(worst, cos(wrapf(facing_spin(i) - spins[i], -PI, PI)))
		moon_phase[i] += delta * (0.7 + 0.12 * i) * (1.0 if i % 2 == 0 else -1.0)
		moon_gone[i] = maxf(0.0, moon_gone[i] - delta)
	aligned = clampf((worst - 0.9) / 0.1, 0.0, 1.0) if align_goal > 0.5 else 0.0
	# The eye opens when the gaps line up, and to watch its moonlets fly (it can be hurt then too).
	stare = maxf(0.0, stare - delta)
	# Its eye is open all fight (once it has woken), shut only for its super attack.
	var open_goal := 0.0 if (super_on or grand or (phase == "enter" and timer <= 2.6)) else 1.0
	eye_open = move_toward(eye_open, open_goal, delta * 3.0)
	refresh_cache()

func start(attack: String) -> void:
	match attack:
		"sling":
			# The moonlets nearest the ship's side of the rings are slung.
			var order: Array = []
			for i in range(ring_count()):
				if moon_gone[i] <= 0.0: order.append(i)
			order.sort_custom(func(a, b): return moonlet_point(a).x < moonlet_point(b).x)
			sling_idx = order.slice(0, sling_count())
			if sling_idx.is_empty():
				begin("idle", 0.4)
				return
			begin("sling_tell")
		"align": begin("align_tell")
		"fault":
			fault_left = 3 + stage
			fault_timer = 0.45 * pace()
			fault_dir = 1.0 if attack_index % 2 == 0 else -1.0
			fault_skip = 1 + (attack_index * 5 + stage * 3) % (2 + stage)
			begin("fault")
		"eclipse":
			umbra = ship
			umbra_form = 0.0
			umbra_live = false
			begin("eclipse_tell")

## The eclipse's shadow: its radius, its warning time and how fast it creeps after the ship.
func umbra_radius() -> float:
	return 98.0 + 11.0 * stage

func umbra_tell() -> float:
	return 1.55 * pace()

## (sf96, Jim: "the eclipse is too fast when going after the ship") 70 + 14 × sector before.
func umbra_speed() -> float:
	return 40.0 + 8.0 * stage

## It eases into its creep over its first UMBRA_EASE s once it burns (it used to lunge at once).
const UMBRA_EASE := 0.8

## The eclipse is an oval, wide and flat: its radius is stretched by this on each axis.
const OVAL := Vector2(1.4, 0.78)

## How far a (local) point is from the eclipse's middle, in its own round measure (so the
## oval's edge is at umbra_radius()).
func umbra_reach(p: Vector2) -> float:
	return ((p - umbra) / OVAL).length()

## Is a (local) point inside the burning eclipse?
func umbra_hits(p: Vector2) -> bool:
	return umbra_live and umbra_reach(p) < umbra_radius() * umbra_form - 6.0

## How much the sky dims during the eclipse (the ship, shots and the fight stay easy to see).
const ECLIPSE_DIM := 0.35

## Moonlet i riding its ring (local), or out ringing the eclipse.
func moonlet_3d(i: int) -> Vector3:
	var ring: Dictionary = RINGS[i]
	var on_ring := ring_point(basis(i), float(ring.r) * k * spread(), moon_phase[i], 0.0)
	if orbit <= 0.0: return on_ring
	# The eclipse's edge: the moonlets circle it, evenly spaced, a little tilted in depth (their
	# point is set so that it projects exactly onto the edge).
	var a := clock * 0.62 + i * TAU / ring_count()
	var edge := umbra + Vector2.from_angle(a) * umbra_radius() * 1.02 * OVAL
	var z := sin(a) * 60.0
	var f := FOCAL / (FOCAL + z)
	var wide := Vector3(edge.x / f, edge.y / f, z)
	return on_ring.lerp(wide, smoothstep(0.0, 1.0, orbit))

func moonlet_point(i: int) -> Vector2:
	return project(moonlet_3d(i))

## Where moonlet i will be dt seconds from now (for dodging it).
func moonlet_ahead(i: int, dt: float) -> Vector2:
	var was_clock := clock
	var was_phase := moon_phase[i]
	clock += dt
	moon_phase[i] += dt * (0.7 + 0.12 * i) * (1.0 if i % 2 == 0 else -1.0)
	var p := moonlet_point(i)
	clock = was_clock
	moon_phase[i] = was_phase
	return p

func moonlet_scale(i: int) -> float:
	return 1.0 + 0.7 * smoothstep(0.0, 1.0, orbit)

## --- contact ------------------------------------------------------------------------------
func refresh_cache() -> void:
	ring_lines.clear()
	ring_half.resize(ring_count())
	moon_pos.resize(ring_count())
	moon_rad.resize(ring_count())
	reach = EYE_R * k
	for i in range(ring_count()):
		var ring: Dictionary = RINGS[i]
		var b := basis(i)
		var r: float = float(ring.r) * k * spread()
		var line := PackedVector2Array()
		var n: int = 20
		var gap_half: float = float(ring.gap) * 0.5 * TAU / float(ring.n)
		for j in range(n + 1):
			var phi := gap_half + (TAU - 2.0 * gap_half) * j / n
			line.append(project(ring_point(b, r, phi, 0.0)))
		ring_lines.append(line)
		ring_half[i] = (float(ring.w) * 0.5 + 3.0) * k
		reach = maxf(reach, r + float(ring.w) * k)
		moon_pos[i] = moonlet_point(i)
		moon_rad[i] = MOON_R * k * moonlet_scale(i) if moon_gone[i] <= 0.0 and phase != "eclipse_end" else 0.0
		reach = maxf(reach, moon_pos[i].length() + moon_rad[i])

## The eye, the ring bands and the moonlets hurt on contact (not during the entrance).
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	for i in range(moon_pos.size()):
		if moon_rad[i] > 0.0 and p.distance_to(moon_pos[i]) < moon_rad[i] + pad: return true
	if p.length() > reach + pad: return false
	if p.distance_to(eye_point()) < EYE_R * k + pad: return true
	for i in range(ring_lines.size()):
		var line: PackedVector2Array = ring_lines[i]
		var w: float = ring_half[i] + pad
		for j in range(line.size() - 1):
			if Geometry2D.get_closest_point_to_segment(p, line[j], line[j + 1]).distance_to(p) < w: return true
	return false

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not exposed(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

## --- drawing -------------------------------------------------------------------------------
## Back to front: the eclipse sky, the corona, the far halves of the rings and far moonlets, the
## crystals and the moon-eye, then the near halves and near moonlets, then the tells.
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.5, 1.5, 1.5) if flash > 0.0 else Color.WHITE
	var k: float = rig.k
	var stage: int = rig.stage
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	var appear: float = smoothstep(0.1, 1.6, rig.timer) if rig.phase == "enter" else 1.0
	if rig.dark > 0.01:
		# The eclipse: the sky dims (the ship and shots stay lit above it).
		n.draw_rect(Rect2(Vector2(rig.left_x, -400), Vector2(1400, 1000)), Color(0.01, 0.0, 0.03, 0.45 * rig.dark))
		n.draw_circle(Vector2.ZERO, 70.0 * k, Color(0.9, 0.95, 1.0, 0.12 * rig.dark))
	if rig.umbra_form > 0.01: draw_umbra(n, rig)
	if stage >= 5:
		Evolution.aura(n, Vector2.ZERO, 300.0 * k, Color(1.0, 0.7, 0.35), rig.clock, grow)
		# The Grand Orrery's burning corona.
		for c in range(3):
			n.draw_arc(Vector2.ZERO, (62.0 + 10.0 * c + 4.0 * sin(rig.clock * 3.0 + c)) * k, 0.0, TAU, 40, Color(1.0, 0.6 - 0.15 * c, 0.2, (0.35 - 0.1 * c) * grow), 3.0)
	# A soft cold halo behind the whole machine.
	n.draw_circle(Vector2.ZERO, rig.reach * 0.95, Color(0.35, 0.7, 1.0, 0.035 * appear))
	n.draw_circle(Vector2.ZERO, rig.reach * 0.6, Color(0.45, 0.8, 1.0, 0.05 * appear))
	var faces := build_faces(rig, tint, appear)
	var ci: RID = n.get_canvas_item()
	emit(ci, faces[0])
	draw_moonlets(n, rig, false, tint, appear)
	Evolution.draw_growths(n, Transform2D(0.0, Vector2(k, k), 0.0, rig.eye_point()), CRYSTALS, stage, "chitin", Color(1, 1, 1, appear), grow, "prism")
	draw_eye(n, rig, tint, appear)
	emit(ci, faces[1])
	draw_moonlets(n, rig, true, tint, appear)
	# The sight line through the lined-up gaps.
	if rig.aligned > 0.3 and rig.phase != "enter":
		var a: float = rig.aligned
		n.draw_line(Vector2(-rig.reach, rig.eye_point().y), rig.eye_point() + Vector2(-EYE_R * k, 0), Color(GOLD, 0.25 * a), 3.0)
	# The sling tell: the chosen moonlets glow and a dashed line shows where they will fly.
	if rig.phase == "sling_tell":
		var blink := 0.5 + 0.5 * sin(rig.clock * 22.0)
		for i in rig.sling_idx:
			var p: Vector2 = rig.moonlet_point(int(i))
			n.draw_circle(p, (MOON_R + 10.0) * k, Color(1.0, 0.55, 0.3, 0.25 + 0.25 * blink))
			var to: Vector2 = rig.ship
			var dir := (to - p).normalized()
			var d := 30.0
			while d < minf(520.0, p.distance_to(to)):
				n.draw_line(p + dir * d, p + dir * (d + 14.0), Color(1.0, 0.45, 0.35, 0.7), 2.0)
				d += 30.0

## The eclipse: a shadowy area (darkest in the middle, fading out to its edge, where the moonlets
## circle) with a faint corona, a red rim pulsing on its edge while it burns. While it gathers, a
## dashed red ring marks where it will be and closes in.
static func draw_umbra(n: Node2D, rig: RefCounted) -> void:
	var c: Vector2 = rig.umbra
	var full: float = rig.umbra_radius()
	var f: float = rig.umbra_form
	var r: float = full * f
	var pulse := 0.5 + 0.5 * sin(rig.clock * 14.0)
	# (Drawn round, stretched into its oval.)
	n.draw_set_transform(c, 0.0, OVAL)
	c = Vector2.ZERO
	if rig.phase == "eclipse_tell":
		# The tell: the mark at full size, a red haze filling it as the shadow gathers.
		n.draw_circle(c, full, Color(1.0, 0.25, 0.2, 0.08 + 0.06 * pulse))
		var dash := 28
		for j in range(dash):
			if j % 2 == 1: continue
			var a0: float = j * TAU / dash + rig.clock * 0.6
			n.draw_arc(c, full, a0, a0 + TAU / dash, 4, Color(1.0, 0.35, 0.3, 0.85), 3.0)
		n.draw_arc(c, full * (1.0 - 0.6 * f) + 8.0, 0.0, TAU, 40, Color(1.0, 0.4, 0.35, 0.6), 2.0)
	# A faint corona just outside its edge.
	n.draw_arc(c, r * 1.06, 0.0, TAU, 56, Color(1.0, 0.75, 0.45, 0.18 * f), 10.0)
	# The shadow: stacked translucent discs, darkest at the middle, swirling faintly.
	for j in range(6):
		var rr := r * (1.0 - j * 0.15)
		n.draw_circle(c + Vector2.from_angle(rig.clock * 0.7 + j) * r * 0.03 * j, rr, Color(0.02, 0.0, 0.06, 0.15 * f))
	# Its edge, and a red rim pulsing while it burns.
	n.draw_arc(c, r, 0.0, TAU, 56, Color(0.75, 0.6, 1.0, 0.35 * f), 2.0)
	if rig.umbra_live:
		n.draw_arc(c, r - 5.0, 0.0, TAU, 56, Color(1.0, 0.3, 0.25, 0.35 + 0.35 * pulse), 2.5)
	n.draw_set_transform(Vector2.ZERO)

## Builds every visible face of every ring block, lit and shaded, as one shared vertex buffer
## plus two index lists — the far half (behind the eye) and the near half — each sorted far to
## near so nearer blocks cover farther ones: [[points, colors, far_ids], [points, colors, near_ids]].
## (Written for speed: block angles are precomputed, vertices go straight into packed arrays, and
## the depth sort is a native integer sort.)
static func build_faces(rig: RefCounted, tint: Color, appear: float) -> Array:
	var k: float = rig.k
	var light: Vector3 = LIGHT.normalized()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var starts := PackedInt32Array()
	var counts := PackedInt32Array()
	var keys := PackedInt32Array()
	var reach: float = maxf(rig.reach, 60.0)
	var gold: float = rig.aligned
	var pulse_t: float = rig.clock * 3.0
	var blk := 0
	for i in range(rig.ring_count()):
		var ring: Dictionary = RINGS[i]
		var b: Basis = rig.basis(i)
		var bx: Vector3 = b.x
		var by: Vector3 = b.y
		var bz: Vector3 = b.z
		var r: float = float(ring.r) * k * rig.spread()
		var w: float = float(ring.w) * k
		var th: float = float(ring.t) * k
		var ri := r - w * 0.5
		var ro := r + w * 0.5
		var up: bool = bz.z < 0.0
		var top_n: Vector3 = bz if up else -bz
		var ht: Vector3 = bz * (th * 0.5)
		var hb: Vector3 = -ht
		var hface: Vector3 = ht if up else hb
		var hrune: Vector3 = hface * 1.05
		var top_light := shade(top_n, light)
		var geo: Array = rig.blocks[i]
		var c0s: PackedFloat32Array = geo[0]
		var s0s: PackedFloat32Array = geo[1]
		var c1s: PackedFloat32Array = geo[2]
		var s1s: PackedFloat32Array = geo[3]
		var info: PackedInt32Array = geo[4]
		for j in range(c0s.size()):
			var d0: Vector3 = bx * c0s[j] + by * s0s[j]
			var d1: Vector3 = bx * c1s[j] + by * s1s[j]
			var um: Vector3 = (d0 + d1).normalized()
			var z: float = um.z * r
			var flags: int = info[j]
			var base: Color = STONES[flags & 3]
			var emit_col := Color(0, 0, 0, 0)
			if flags & 4: emit_col = Color(CRYSTAL, 0.5)
			if flags & 8: emit_col = Color(GOLD, 0.35 + 0.65 * gold)
			if rig.grand: emit_col = Color(RED, 0.5 + 0.3 * sin(rig.clock * 12.0 + j))
			var fog := 1.0 - clampf(z / 420.0, 0.0, 1.0) * 0.4
			var start := pts.size()
			# (sf77) The block's eight corners, projected once and shared by its faces.
			var d0ri: Vector3 = d0 * ri
			var d0ro: Vector3 = d0 * ro
			var d1ri: Vector3 = d1 * ri
			var d1ro: Vector3 = d1 * ro
			var p0it := prj(d0ri + ht)
			var p0ot := prj(d0ro + ht)
			var p1it := prj(d1ri + ht)
			var p1ot := prj(d1ro + ht)
			var p0ib := prj(d0ri + hb)
			var p0ob := prj(d0ro + hb)
			var p1ib := prj(d1ri + hb)
			var p1ob := prj(d1ro + hb)
			# Top (or bottom) face: inner edge a little darker.
			var c := face_color(base, top_light, emit_col, 0.5, fog, tint, appear)
			if up: quad2(pts, cols, p0it, p0ot, p1ot, p1it, c, 0.8, 1.05, 1.05, 0.8)
			else: quad2(pts, cols, p0ib, p0ob, p1ob, p1ib, c, 0.8, 1.05, 1.05, 0.8)
			# The outer or inner wall, whichever faces the viewer (darker at its base).
			if um.z < 0.0:
				c = face_color(base, shade(um, light), emit_col, 0.75, fog, tint, appear)
				quad2(pts, cols, p0ot, p1ot, p1ob, p0ob, c, 1.0, 1.0, 0.62, 0.62)
			else:
				c = face_color(base, shade(-um, light), emit_col, 0.75, fog, tint, appear)
				quad2(pts, cols, p0it, p1it, p1ib, p0ib, c, 1.0, 1.0, 0.62, 0.62)
			# End caps facing the viewer show the thickness of the blocks beside the gap.
			if flags & 8:
				var t0: Vector3 = bx * s0s[j] - by * c0s[j]
				if t0.z < 0.0:
					c = face_color(base, shade(t0, light), emit_col, 0.75, fog, tint, appear)
					quad2(pts, cols, p0it, p0ot, p0ob, p0ib, c, 0.9, 0.9, 0.7, 0.7)
				var t1: Vector3 = by * c1s[j] - bx * s1s[j]
				if t1.z < 0.0:
					c = face_color(base, shade(t1, light), emit_col, 0.75, fog, tint, appear)
					quad2(pts, cols, p1it, p1ot, p1ob, p1ib, c, 0.9, 0.9, 0.7, 0.7)
			# Crystal blocks carry a glowing rune inlaid in their face.
			if flags & 4:
				var pulse := 0.7 + 0.3 * sin(pulse_t + j)
				var rc := Color((CRYSTAL.r * pulse + 0.2) * tint.r, (CRYSTAL.g * pulse + 0.1) * tint.g, CRYSTAL.b * pulse * tint.b, appear)
				var e0: Vector3 = d0.lerp(d1, 0.24)
				var e1: Vector3 = d0.lerp(d1, 0.76)
				var rin := ri + w * 0.3
				var rout := ro - w * 0.3
				quad(pts, cols, rig, e0 * rin + hrune, e0 * rout + hrune, e1 * rout + hrune, e1 * rin + hrune, rc, 1.0, 1.0, 1.0, 1.0)
			starts.append(start)
			counts.append((pts.size() - start) / 4)
			# Sort key: depth bucket (far = high), then the block number.
			var bucket := clampi(int((z + reach) / (2.0 * reach) * 60.0), 0, 60)
			keys.append(bucket * 4096 + blk)
			blk += 1
	keys.sort()
	# (sf77) The blocks' vertices are copied out in depth order (far to near), a block at a time,
	# so the triangle list is the same every frame: quad after quad. This used to build the index
	# list quad by quad in script (and copy it whole on every block).
	var far_pts := PackedVector2Array()
	var far_cols := PackedColorArray()
	var near_pts := PackedVector2Array()
	var near_cols := PackedColorArray()
	for n in range(keys.size() - 1, -1, -1):
		var id := keys[n] & 4095
		var o: int = starts[id]
		var e: int = o + counts[id] * 4
		if keys[n] >= 30 * 4096:
			far_pts.append_array(pts.slice(o, e))
			far_cols.append_array(cols.slice(o, e))
		else:
			near_pts.append_array(pts.slice(o, e))
			near_cols.append_array(cols.slice(o, e))
	return [[far_pts, far_cols, quad_indices(far_pts.size() / 4)], [near_pts, near_cols, quad_indices(near_pts.size() / 4)]]

## Indices for `quads` quads in a row (0,1,2 0,2,3 then 4,5,6 4,6,7 ...), kept and sliced.
static var quad_idx := PackedInt32Array()
static func quad_indices(quads: int) -> PackedInt32Array:
	if quad_idx.size() < quads * 6:
		quad_idx = PackedInt32Array()
		for q in range(maxi(quads, 1024)):
			var v := q * 4
			quad_idx.append_array(PackedInt32Array([v, v + 1, v + 2, v, v + 2, v + 3]))
	return quad_idx.slice(0, quads * 6)

## Lambert light, a specular glint that slides over the blocks as they turn, and a cold rim light
## on faces turning away: returns (diffuse, spec, rim) packed in a Vector3.
static func shade(nrm: Vector3, light: Vector3) -> Vector3:
	return Vector3(maxf(0.0, nrm.dot(light)), pow(maxf(0.0, nrm.dot(HALF)), 22.0) * 0.55, pow(1.0 - absf(nrm.z), 3.0) * 0.3)

static func face_color(base: Color, l: Vector3, emit_col: Color, emit_w: float, fog: float, tint: Color, appear: float) -> Color:
	var c := Color((base.r * (0.24 + 0.9 * l.x) + l.y + l.z * 0.35) * fog, (base.g * (0.24 + 0.9 * l.x) + l.y + l.z * 0.75) * fog, (base.b * (0.3 + 0.9 * l.x) + l.y + l.z) * fog, appear)
	if emit_col.a > 0.0: c = c.lerp(Color(emit_col.r, emit_col.g, emit_col.b, appear), emit_col.a * emit_w)
	return Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, appear)

## One lit quad: four projected corners, each with its own shade (ambient occlusion).
static func quad(pts: PackedVector2Array, cols: PackedColorArray, rig: RefCounted, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, m0: float, m1: float, m2: float, m3: float) -> void:
	var fa := FOCAL / (FOCAL + a.z)
	var fb := FOCAL / (FOCAL + b.z)
	var fc := FOCAL / (FOCAL + c.z)
	var fd := FOCAL / (FOCAL + d.z)
	pts.append(Vector2(a.x * fa, a.y * fa))
	pts.append(Vector2(b.x * fb, b.y * fb))
	pts.append(Vector2(c.x * fc, c.y * fc))
	pts.append(Vector2(d.x * fd, d.y * fd))
	cols.append(Color(col.r * m0, col.g * m0, col.b * m0, col.a))
	cols.append(Color(col.r * m1, col.g * m1, col.b * m1, col.a))
	cols.append(Color(col.r * m2, col.g * m2, col.b * m2, col.a))
	cols.append(Color(col.r * m3, col.g * m3, col.b * m3, col.a))

static func prj(p: Vector3) -> Vector2:
	var f := FOCAL / (FOCAL + p.z)
	return Vector2(p.x * f, p.y * f)

## One lit quad from projected corners, each with its own shade (ambient occlusion).
static func quad2(pts: PackedVector2Array, cols: PackedColorArray, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color, m0: float, m1: float, m2: float, m3: float) -> void:
	pts.append(a)
	pts.append(b)
	pts.append(c)
	pts.append(d)
	cols.append(Color(col.r * m0, col.g * m0, col.b * m0, col.a))
	cols.append(Color(col.r * m1, col.g * m1, col.b * m1, col.a))
	cols.append(Color(col.r * m2, col.g * m2, col.b * m2, col.a))
	cols.append(Color(col.r * m3, col.g * m3, col.b * m3, col.a))

static func emit(ci: RID, face: Array) -> void:
	var ids: PackedInt32Array = face[2]
	if ids.is_empty(): return
	RenderingServer.canvas_item_add_triangle_array(ci, ids, face[0], face[1])

## The moonlets, near (in front of the eye) or far (behind it): shaded spheres with a soft glow,
## drawn bigger when nearer.
static func draw_moonlets(n: Node2D, rig: RefCounted, near: bool, tint: Color, appear: float) -> void:
	var k: float = rig.k
	# Their glows first, then the moonlets (so each set is one draw).
	var shown: Array = []
	for i in range(rig.ring_count()):
		if rig.moon_gone[i] > 0.0: continue
		var p3: Vector3 = rig.moonlet_3d(i)
		if (p3.z < 0.0) != near: continue
		var p: Vector2 = rig.project(p3)
		var f: float = FOCAL / (FOCAL + p3.z)
		var r: float = MOON_R * k * rig.moonlet_scale(i) * f
		var hot: bool = rig.phase == "sling_tell" and rig.sling_idx.has(i)
		if (rig.orbit > 0.05 and rig.umbra_live) or hot:
			n.draw_circle(p, r * 2.0, Color(1.0, 0.6, 0.35, 0.18 + 0.12 * float(hot)))
		shown.append([i, p, r])
	for m in shown:
		n.draw_set_transform(m[1], rig.clock * 0.4 + int(m[0]), Vector2.ONE * float(m[2]) / MOON_TEX_R)
		var opacity: float = appear * (0.35 if rig.phase == "eclipse_end" else 1.0)
		n.draw_texture(MOONLET, -Vector2(MOONLET.get_size()) * 0.5, Color(tint.r, tint.g, tint.b, opacity))
	n.draw_set_transform(Vector2.ZERO)

## The moon-eye: a cratered moon. When the gaps line up its iris rolls round to face the ship
## (foreshortened on the sphere); otherwise it rolls away to show the moon's stone back.
static func draw_eye(n: Node2D, rig: RefCounted, tint: Color, appear: float) -> void:
	var k: float = rig.k
	var c: Vector2 = rig.eye_point()
	var re: float = EYE_R * k * (smoothstep(1.8, 2.8, rig.timer) if rig.phase == "enter" else 1.0)
	if re < 1.0: return
	var open: float = rig.eye_open
	var hot: Color = RED if rig.grand else (GOLD if rig.exposed() else Color(0.55, 0.9, 1.0))
	n.draw_circle(c, re * 1.45, Color(hot, (0.08 + 0.14 * open) * appear))
	# The moon it is set in (lit from a fixed side; it does not spin).
	n.draw_set_transform(c, 0.0, Vector2.ONE * re / EYE_TEX_R)
	n.draw_texture(EYE_TEX, -Vector2(EYE_TEX.get_size()) * 0.5, Color(tint.r, tint.g, tint.b, appear))
	n.draw_set_transform(Vector2.ZERO)
	var rs: float = re * 0.64
	n.draw_circle(c, rs * 1.12, Color(0, 0, 0, 0.5 * appear))
	# The glass eyeball.
	n.draw_set_transform(c, 0.0, Vector2.ONE * rs / 62.0)
	n.draw_texture(EYEBALL, -Vector2(64, 64), Color(1, 1, 1, appear))
	# The iris looks toward the ship: it slides across the ball and narrows as it turns away
	# (foreshortened along the look direction, never spun round).
	var off: Vector2 = rig.look.limit_length(1.0) * rs * 0.3
	var along: Vector2 = off.normalized() if off.length() > 0.01 else Vector2.RIGHT
	var squash: float = sqrt(maxf(0.0, 1.0 - pow(off.length() / rs, 2.0)))
	var ir: float = rs * 0.66 / 46.0
	var cs: float = along.x
	var sn: float = along.y
	var xa := Vector2(cs * cs * squash + sn * sn, cs * sn * (squash - 1.0)) * ir
	var ya := Vector2(cs * sn * (squash - 1.0), sn * sn * squash + cs * cs) * ir
	n.draw_set_transform_matrix(Transform2D(xa, ya, c + off))
	var glow: float = 1.0 + 0.25 * sin(rig.clock * 5.0) * open
	n.draw_texture(IRIS, -Vector2(48, 48), Color(hot.r * 1.25 * glow, hot.g * 1.25 * glow, hot.b * 1.25 * glow, appear))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_circle(c + off, rs * 0.12 * (1.0 - 0.3 * open), Color(hot, 0.35 * open * appear))
	# Wet glints on the glass (they stay put while the iris moves).
	n.draw_circle(c + Vector2(-0.36, -0.42) * rs, rs * 0.14, Color(1, 1, 1, 0.8 * appear))
	n.draw_circle(c + Vector2(0.3, 0.36) * rs, rs * 0.06, Color(1, 1, 1, 0.45 * appear))
	# The shutter and the bezel: many small shapes, batched into one draw.
	if rig.fm == null: rig.fm = FlatMesh.new()
	draw_aperture(rig.fm, c, rs, open, appear)
	draw_bezel(rig.fm, c, rs, rig.clock, appear)
	rig.fm.flush(n)

## The shutter: brass blades that spiral shut over the eye (a camera iris) and spiral back open.
static func draw_aperture(n, c: Vector2, rs: float, open: float, appear: float) -> void:
	var r_in: float = maxf(0.6, rs * clampf(open, 0.0, 1.0))
	if r_in > rs * 0.97: return
	var outer: float = rs * 1.02
	var twist := 1.15
	for i in range(APERTURE_BLADES):
		var a0: float = i * TAU / APERTURE_BLADES
		var a1: float = (i + 1) * TAU / APERTURE_BLADES
		var pts := PackedVector2Array()
		for t in range(6):
			var u := t / 5.0
			pts.append(c + Vector2.from_angle(a0 + twist * (1.0 - u)) * lerpf(r_in, outer, u))
		for t in range(1, 6):
			pts.append(c + Vector2.from_angle(lerpf(a0, a1, t / 5.0)) * outer)
		for t in range(1, 6):
			var u := 1.0 - t / 5.0
			pts.append(c + Vector2.from_angle(a1 + twist * (1.0 - u)) * lerpf(r_in, outer, u))
		var mid: float = (a0 + a1) * 0.5 + twist * 0.5
		var lit: float = 0.72 + 0.28 * cos(mid - LIGHT_ANGLE)
		n.draw_colored_polygon(pts, Color(BRASS.r * lit, BRASS.g * lit, BRASS.b * lit, appear))
		var edge := PackedVector2Array()
		for t in range(6): edge.append(pts[t])
		n.draw_polyline(edge, Color(BRASS_DARK, appear), maxf(1.5, rs * 0.05))
		var shine := PackedVector2Array()
		for t in range(6): shine.append(c + (pts[t] - c) * 0.985 + Vector2.from_angle(a0 + 1.4) * rs * 0.04)
		n.draw_polyline(shine, Color(1.0, 0.9, 0.6, 0.35 * appear * lit), maxf(1.0, rs * 0.02))

## The bezel: a brass gear ring round the eye that turns slowly, lit from a fixed side.
static func draw_bezel(n, c: Vector2, rs: float, clock: float, appear: float) -> void:
	var r0: float = rs * 0.98
	var r1: float = rs * 1.2
	var r2: float = rs * 1.34
	var teeth := 20
	var turn: float = clock * 0.35
	for i in range(teeth * 2):
		var a0: float = turn + i * PI / teeth
		var a1: float = turn + (i + 1) * PI / teeth
		var lit: float = 0.62 + 0.38 * cos((a0 + a1) * 0.5 - LIGHT_ANGLE)
		var col := Color(BRASS.r * lit, BRASS.g * lit, BRASS.b * lit, appear)
		# (Convex quads straight into the batch, sf77: no triangulating 60 polygons a frame.)
		var u0 := Vector2.from_angle(a0)
		var u1 := Vector2.from_angle(a1)
		n.quad(c + u0 * r0, c + u1 * r0, c + u1 * r1, c + u0 * r1, col)
		if i % 2 == 0:
			var w: float = (a1 - a0) * 0.18
			n.quad(c + Vector2.from_angle(a0 + w) * r1, c + Vector2.from_angle(a1 - w) * r1, c + Vector2.from_angle(a1 - w * 2.0) * r2, c + Vector2.from_angle(a0 + w * 2.0) * r2, col.darkened(0.12))
	n.draw_arc(c, r0, 0, TAU, 40, Color(BRASS_DARK, appear), maxf(1.5, rs * 0.06))
	n.draw_arc(c, r1, 0, TAU, 40, Color(BRASS_DARK, 0.7 * appear), maxf(1.0, rs * 0.03))
	# A bright bevel on the lit side.
	n.draw_arc(c, (r0 + r1) * 0.5, LIGHT_ANGLE - 0.9, LIGHT_ANGLE + 0.9, 16, Color(1.0, 0.93, 0.7, 0.35 * appear), maxf(1.0, rs * 0.04))
	for b in range(6):
		var p: Vector2 = c + Vector2.from_angle(turn + b * TAU / 6.0 + 0.26) * (r0 + r1) * 0.5
		n.draw_circle(p, rs * 0.055, Color(BRASS_DARK, appear))
		n.draw_circle(p + Vector2.from_angle(LIGHT_ANGLE) * rs * 0.015, rs * 0.03, Color(1.0, 0.92, 0.7, 0.8 * appear))

## A slung moonlet in flight: the small moon spinning, with a warm glow and a short trail.
static func draw_shot(n: Node2D, p: Vector2, v: Vector2, age: float, spin: float) -> void:
	var back := -v.normalized()
	for t in range(4):
		n.draw_circle(p + back * (10.0 + t * 9.0), 11.0 - t * 2.2, Color(1.0, 0.6, 0.3, 0.18 - t * 0.035))
	n.draw_circle(p, 20.0, Color(1.0, 0.65, 0.35, 0.18))
	n.draw_set_transform(p, spin + age * 3.0, Vector2.ONE * 15.0 / MOON_TEX_R)
	n.draw_texture(MOONLET, -Vector2(MOONLET.get_size()) * 0.5)
	n.draw_set_transform(Vector2.ZERO)

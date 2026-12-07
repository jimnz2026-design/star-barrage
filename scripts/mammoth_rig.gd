extends RefCounted
## RIMETUSK (World 12 boss): a woolly ice mammoth on the White Steppe, armoured with crystals of
## ice. It is rendered in real 3D (mammoth_3d.gd) from this rig's state: a shaggy body, domed head,
## curling tusks, a live trunk and four legs that walk on a real gait.
##
## Entrance, "A shape in the blizzard" (harmless): it walks in from the right and trumpets.
## Weak point: the frost crystal in its forehead, open all fight long: an ice crust grows over it
## only for its super attack. Everything else is shaggy armour that stops shots. It will not be
## camped: a ship that stays lined up with its crystal (in front of it, at its height) for a
## moment is answered with a FROST LANCE, marked down that line first; and its spray and quake
## also send frost down the crystal's line.
## Attacks (every one is marked or wound up first):
##   charge:   it lowers its tusks and paws the ground while a band is marked from its tusks to
##             where they will stop (on the ship's spot); then it charges and rams its tusks into
##             the ice, stuck, before backing off home.
##   spray:    its trunk rises and a sweep is previewed; then it sprays pulses of frost pellets down
##             the sweep (slip through between the pulses). From sector 4 it sweeps back again.
##   quake (sector 2+): it rears up on its hind legs while a crack glows along the ground; it
##             slams down and ice spikes burst from the ground, racing away from it (fly above
##             them). From sector 4 icicles also fall in marked columns; in sector 5 a second row
##             of spikes races back toward it.
##   inhale (sector 3+): its trunk turns on the ship and sucks it in (fly away, shooting while
##             you pull), then a cone is marked and it breathes out a frost blast.
##   stampede (sector 5): it charges off the left of the screen, turns, and charges back across
##             the marked ground, then turns round at home.
##   frost lance (any sector, when camped): its crystal flares while a lane is marked from it down
##             its line; then a beam of frost bursts down the lane.
## Super attack, STAMPEDE (sf78; AVALANCHE until then): it trumpets and its herd of frost
## mammoths thunders across the screen in rows at three depths (far rows high and small, near
## rows low and big), each row's lane marked before it comes. Rows overlap, so the safe space keeps
## moving, and the last rows are crossed through the gaps between the animals. In sector 5
## Rimetusk itself leads the last row.
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const Quality = preload("res://scripts/quality.gd")

const LEFT := -640.0
const RIGHT := 640.0
const TOP := -270.0
const FLOOR := 252.0
const HOME_X := 390.0
const SCALES_K := [0.8, 0.84, 0.88, 0.92, 0.96]
const YAW := 0.5
const VIEW_TILT := 0.14
## Model space (px at k = 1): x toward its tail (it faces -x), y up from the ground, z toward the
## viewer. See scratchpad w12/mammoth3d.py for the sculpt.
const NECK := Vector3(-186.0, 304.0, 0.0)
const CORE_H := Vector3(-156.0, 55.0, 0.0)
const TRUNK_ROOT_H := Vector3(-146.0, -80.0, 0.0)
const TUSK_ROOT_H := Vector3(-151.0, -57.0, 43.0)
const EYE_H := Vector3(-121.0, 34.0, 48.0)
const HIPS := [Vector3(-100.0, 188.0, 54.0), Vector3(-100.0, 188.0, -54.0), Vector3(112.0, 184.0, 54.0), Vector3(112.0, 184.0, -54.0)]
const UPPER := 96.0
const LOWER := 86.0
const ANKLE_Y := 14.0
const REAR_PIVOT := Vector3(130.0, 0.0, 0.0)
const TRUNK_N := 12
const TRUNK_SEG := 16.0
const STRIDE := 140.0
const DUTY := 0.72
## Legs 0/1 front (near/far), 2/3 rear; a lateral-sequence walk.
const GAIT_OFFSET := [0.25, 0.75, 0.0, 0.5]
const STUCK_T := 1.7
## Camping: how close to the crystal's height counts as lined up with it (px), and the frost
## lance's half-width, marking time and beam time.
const CAMP_LANE := 70.0
const LANCE_HALF := 38.0
const LANCE_BEAM := 0.35
const SPIKE_H := 150.0
const CONE_HALF := 0.2
const CONE_LEN := 980.0
const ICICLE_W := 84.0
const WARN := Color(1.0, 0.3, 0.2)
## STAMPEDE: the herd's three rows (far, mid, near): ground line (entity-local y), a typical
## scale (for the snow they run on) and pace (a share of the herd's speed, so the far rows look
## slower); how long a row's lane is marked before its first animal enters; where they enter (off
## the right edge). Each animal's size is random (HERD_SIZE), whatever its row (sf78, Jim: "dont
## group them by size, just random"); every row has at least one big one (HERD_BIG), so its whole
## lane is in danger at some point.
const Herd = preload("res://scripts/herd_data.gd")
const HERD_TEX = preload("res://assets/herd-mammoth.png")
const HERD_LANES := [Vector3(-125.0, 0.45, 0.9), Vector3(80.0, 0.45, 0.95), Vector3(FLOOR, 0.45, 1.0)]
const HERD_SIZE := Vector2(0.3, 0.62)
const HERD_BIG := 0.52
## Grimfrost rides the first animal of the first row (sf78, Jim: "add one evil snowman (the boss)
## on the stampede"): standing on its back (RIDER_SEAT, model units from its ground point, from
## the hump circle of its frame), RIDER_K of the animal's size. It is part of the danger: its
## snowballs hurt like the herd. RIDER_TOP: how far it reaches above where it stands (its hat).
const SnowmanRig = preload("res://scripts/snowman_rig.gd")
const RIDER_SEAT := Vector2(10.0, -52.0)
const RIDER_K := 0.65
const RIDER_TOP := 500.0
const HERD_MARK := 0.9
const HERD_ENTRY := RIGHT + 60.0
## An animal's reach (model units from its ground point): its tusks' tips in front, its tail
## behind; its hit circles reach HERD_TOP above the ground at most.
const HERD_FRONT := -455.0
const HERD_BACK := 235.0
## Gallop: model px of ground covered per stride cycle, and the fastest cycle (cycles/s).
const HERD_STRIDE := 179.0
const HERD_CYCLES := 3.2
## Each lane's tint (the far rows hazed blue by the distance).
const HERD_TINT := [Color(0.78, 0.86, 1.0), Color(0.9, 0.95, 1.0), Color(1, 1, 1)]
const FROST_COL := Color(0.78, 0.93, 1.0)

var stage := 1
var k := 1.0
var form := 0
var phase := "enter"
var ptime := 0.0
var timer := 0.0
var clock := 0.0
var events: Array = []
## Shots to fire this frame: {p, v, kind} (entity-local).
var shots: Array = []
var fraction_left := 1.0
var ship := Vector2.ZERO
var attack_index := 0
var rng := RandomNumberGenerator.new()
## True while its super attack (STAMPEDE) runs.
var herd_on := false
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its crystal has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0
## Camping meter (seconds lined up with its crystal) and the frost lance: its lane's height and
## how far it reaches (the lance runs from there to the left edge), and its beam's time left.
var camp := 0.0
## (sf76) The game's shared core beam answers camping now; the game switches this off.
var own_lance := true
var lance_y := 0.0
var lance_x := 0.0
var lance_t := 0.0
## The crystal's line (its height) this frame, for the warnings drawn down it.
var lane_y := 0.0
## How the ship is pulled this frame (entity-local px/s; the game moves it).
var pull := Vector2.ZERO

## --- pose ---------------------------------------------------------------------------------
var pos := Vector2(RIGHT + 420.0, FLOOR)
## 1 facing left (toward the ship), -1 facing right; `turn` eases between them (0 left .. 1 right).
var facing := 1.0
var turn := 0.0
var rear := 0.0
var bob := 0.0
var head_pitch := 0.0
var crust := 0.0
var trunk_lift := 0.0
var trunk_aim := 0.0
var trunk_aim_w := 0.0
var trunk_curl := 0.4
var gait := 0.0
var still := 1.0
var paw := 0.0
var foot_x := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var foot_up := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var view_t := Transform3D.IDENTITY
var body_t := Transform3D.IDENTITY
var head_t := Transform3D.IDENTITY
## The trunk's centreline (head-local, z = 0), root first.
var trunk_h := PackedVector3Array()
var trunk_pts := PackedVector2Array()
var knee_m: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var ankle_m: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var hip_w: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
## --- attacks ------------------------------------------------------------------------------
var band_on := false
var band := Rect2()
var band_dir := -1.0
var charge_to := 0.0
var speed := 0.0
var sweep_a0 := 0.0
var sweep_a1 := 0.0
var sweeps := 0
var pulse_t := 0.0
var pulses := 0
var crack_on := false
var spikes: Array = []
var icicles: Array = []
var cone_on := false
var cone_dir := Vector2.LEFT
var cone_from := Vector2.ZERO
var blast_t := 0.0
var swirl: Array = []
var steam: Array = []
var snow: Array = []
## STAMPEDE: the herd's rows, each {lane (0 far .. 2 near), t (seconds since its first animal
## entered; below zero while its lane is marked), speed (px/s), animals ([x offset of its ground
## point from where the first one enters, scale, stride phase])}.
var herd: Array = []
## Grimfrost riding the herd (a snowman rig of its own, idle, its eyes on the ship), the row and
## animal it rides, and where it stands now (entity-local) and its scale (0 while it is not on).
var rider: RefCounted = null
var rider_row: Dictionary = {}
var rider_pos := Vector2.ZERO
var rider_scale := 0.0
## Snow kicked up by the herd: {p, v, age, life, s}.
var powder: Array = []
var danger_cache: Array = []
## (sf104) How many of danger_cache's circles stop shots: the body, head and legs. Its tusks and
## trunk (listed after them) still hurt the ship but let shots through to its crystal (Jim:
## "rimetusk is too hard to target because of its tusk").
var block_count := 0
var mesh: FlatMesh = null
var glow_mesh: FlatMesh = null
var herd_mesh: FlatMesh = null

func _init() -> void:
	rng.seed = 1212

func configure(sector: int) -> void:
	stage = clampi(sector, 1, 5)
	k = SCALES_K[stage - 1]
	form = 1 if stage >= 5 else 0
	pos = Vector2(RIGHT + 420.0, FLOOR)
	for i in range(4): foot_x[i] = HIPS[i].x
	update_pose(0.0)

## Poses it in plain view (for warming up its 3D view before the fight).
func pose_in_view() -> void:
	pos.x = HOME_X
	crust = 1.0
	trunk_lift = 0.6
	begin("idle")
	update_pose(0.0)
	spikes.append({"x": -300.0, "t": -0.2})
	icicles.append({"x": -200.0, "t": -0.1})

## --- geometry -----------------------------------------------------------------------------
## The model's transform onto the entity's 3D stage (y up; 3D units are screen px).
func make_view_t() -> Transform3D:
	var b := Basis(Vector3(1, 0, 0), VIEW_TILT) * Basis(Vector3(0, 1, 0), YAW + PI * turn)
	return Transform3D(b.scaled(Vector3(k, k, k)), Vector3(pos.x, -pos.y, 0.0))

## A model point (its body's frame) as an entity-local 2D point.
func point(m: Vector3) -> Vector2:
	var w := view_t * m
	return Vector2(w.x, -w.y)

func body_point(m: Vector3) -> Vector2:
	return point(body_t * m)

func head_point(h: Vector3) -> Vector2:
	return point(head_t * h)

func core_point() -> Vector2:
	return head_point(CORE_H)

func trunk_tip() -> Vector2:
	return trunk_pts[trunk_pts.size() - 1] if trunk_pts.size() > 0 else core_point()

## Its tusk's centreline (head-local), t 0 at the root .. 1 at the tip; side 1 near, -1 far.
static func tusk_h(t: float, side: float) -> Vector3:
	# Down and forward, out, then sweeping up and in (a mammoth's spiral).
	var x := TUSK_ROOT_H.x - 215.0 * t + 70.0 * t * t
	var y := TUSK_ROOT_H.y - 95.0 * t + 265.0 * t * t
	var z := side * (TUSK_ROOT_H.z + 85.0 * t - 125.0 * t * t)
	return Vector3(x, y, z)

func tusk_tip() -> Vector2:
	var a := head_point(tusk_h(1.0, 1.0))
	var b := head_point(tusk_h(1.0, -1.0))
	return a if a.x * facing < b.x * facing else b

## The furthest forward point of it (for the charge's reach).
func front_x() -> float:
	var x := tusk_tip().x
	for t in [0.55, 0.75]:
		var p := head_point(tusk_h(t, 1.0))
		x = minf(x, p.x) if facing > 0.0 else maxf(x, p.x)
	return x

## --- state for the game ---------------------------------------------------------------------
func active() -> bool:
	return phase != "enter" and phase != "roar"

func core_open() -> bool:
	return active() and crust > 0.6 and not super_on and not herd_on

func weak_radius() -> float:
	return 28.0 * k

func weak_point() -> Vector2:
	return core_point()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not core_open(): return false
	var c := core_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

## Is the ship lined up with its crystal (in front of it, near its height)?
func lined_up(p: Vector2) -> bool:
	var c := core_point()
	return p.x < c.x - 60.0 and absf(p.y - c.y) < CAMP_LANE

## How long it lets itself be camped before it answers with the frost lance (4 s since sf59).
func camp_limit() -> float:
	return 4.0

func in_lance(p: Vector2, pad: float) -> bool:
	return p.x < lance_x + pad and absf(p.y - lance_y) < LANCE_HALF + pad

## A player shot against it: true when its shaggy armour stops it.
func blocks(from: Vector2, to: Vector2) -> bool:
	if not active(): return false
	for i in range(mini(block_count, danger_cache.size())):
		var v: Vector3 = danger_cache[i]
		var p := Vector2(v.x, v.y)
		if Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) < v.z: return true
	return false

func hit() -> void:
	hurt = 0.25

## Does anything of its hurt at p (the ship, padded)?
func hurts(p: Vector2, pad: float) -> bool:
	if active():
		for v: Vector3 in danger_cache:
			if p.distance_to(Vector2(v.x, v.y)) < v.z + pad: return true
	for s in spikes:
		var h := spike_height(s)
		if h > 20.0 and absf(p.x - float(s.x)) < 26.0 * k + pad and p.y > FLOOR - h - pad: return true
	for c in icicles:
		if float(c.t) <= 0.0 and float(c.t) > -0.3:
			var tip := icicle_tip(c)
			if absf(p.x - float(c.x)) < ICICLE_W * 0.5 + pad and p.y < tip + pad: return true
	if blast_t > 0.0 and in_cone(p, pad): return true
	if lance_t > 0.0 and in_lance(p, pad): return true
	for row in herd:
		if float(row.t) >= 0.0 and in_herd(row, p, pad): return true
	return false

func in_cone(p: Vector2, pad: float) -> bool:
	var d := p - cone_from
	var along := d.dot(cone_dir)
	if along < 0.0 or along > CONE_LEN: return false
	var half := tan(CONE_HALF) * along + 20.0
	return absf(d.dot(cone_dir.orthogonal())) < half + pad

## A spike's height now (it bursts up, stands, then sinks).
func spike_height(s: Dictionary) -> float:
	var t := -float(s.t)
	if t <= 0.0: return 0.0
	var h := SPIKE_H * k
	if t < 0.09: return h * t / 0.09
	if t < 0.6: return h
	return h * maxf(0.0, 1.0 - (t - 0.6) / 0.18)

## Where a falling icicle's tip is (entity-local y); it falls for 0.3 s.
func icicle_tip(c: Dictionary) -> float:
	var f := clampf(-float(c.t) / 0.3, 0.0, 1.0)
	return lerpf(TOP - 60.0, FLOOR - SPIKE_H * k - 10.0, f * f)

## How dangerous a spot is over the next moments (for the autopilot).
func threat(c: Vector2) -> float:
	var d := 0.0
	if active():
		for v: Vector3 in danger_cache:
			var gap := c.distance_to(Vector2(v.x, v.y))
			var r := v.z + 55.0
			if gap < r: d += (r - gap) / r * 4.0
	if band_on or phase in ["charge", "stampede"]:
		var grown := band.grow(60.0)
		if grown.has_point(c):
			var inside := minf(minf(c.x - grown.position.x, grown.end.x - c.x), minf(c.y - grown.position.y, grown.end.y - c.y))
			d += clampf(inside / 60.0, 0.0, 1.0) * 7.0
	if phase == "spray_tell" or phase == "spray":
		var from := trunk_tip()
		var dd := c - from
		var a := dd.angle()
		var lo := minf(sweep_a0, sweep_a1) - 0.08
		var hi := maxf(sweep_a0, sweep_a1) + 0.08
		if a > lo and a < hi and dd.length() > 60.0: d += 1.5
	if crack_on or not spikes.is_empty():
		var top := FLOOR - SPIKE_H * k - 60.0
		if c.y > top: d += (c.y - top) / 60.0 * 4.0
	for ic in icicles:
		if float(ic.t) > -0.3:
			var off := absf(c.x - float(ic.x))
			var half := ICICLE_W * 0.5 + 50.0
			if off < half: d += (half - off) / half * 5.0
	if phase == "inhale":
		var gap2 := c.distance_to(trunk_tip())
		if gap2 < 520.0: d += (520.0 - gap2) / 520.0 * 4.0
	if cone_on or blast_t > 0.0:
		if in_cone(c, 70.0): d += 6.0
	if phase == "lance_tell" or lance_t > 0.0:
		if in_lance(c, 60.0): d += 7.0
	# The herd: anything about to run into this spot (the autopilot's route through it comes from
	# herd_plan()).
	for row in herd:
		for k2 in range(4):
			if herd_blocks(row, c, k2 * 0.1, 24.0): d += 6.0
	return d

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.85 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.5, 1.2 - 0.12 * stage) * pace()

func next_attack() -> String:
	var order: Array = ["charge", "spray"]
	match stage:
		2: order = ["charge", "quake", "spray"]
		3: order = ["spray", "charge", "inhale", "quake"]
		4: order = ["charge", "inhale", "spray", "quake"]
		5: order = ["stampede", "inhale", "quake", "spray", "charge"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func begin(next: String) -> void:
	phase = next
	ptime = 0.0

func start(kind: String) -> void:
	match kind:
		"charge": begin("charge_tell")
		"spray":
			sweeps = 2 if stage >= 4 else 1
			begin("spray_tell")
		"quake": begin("quake_tell")
		"inhale": begin("inhale")
		"stampede": begin("stampede_tell")

func end_attack() -> void:
	band_on = false
	crack_on = false
	cone_on = false
	begin("recover")

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a charge or stampede under way.
func cut_short() -> void:
	match phase:
		"charge_tell", "spray_tell", "spray", "shake", "quake_tell", "inhale", "exhale", "stampede_tell", "lance_tell", "lance":
			pulses = 0
			sweeps = 0
			end_attack()
		"stuck":
			begin("back_off")
		"quake":
			if ptime >= 0.18: end_attack()

func step(delta: float, fraction: float, ship_local: Vector2) -> void:
	clock += delta
	ptime += delta
	timer += delta
	events.clear()
	shots.clear()
	fraction_left = fraction
	ship = ship_local
	hurt = maxf(0.0, hurt - delta)
	pull = Vector2.ZERO
	lane_y = core_point().y
	# Camping: lined up with its crystal fills the meter; anywhere else drains it.
	if active() and not herd_on and lined_up(ship): camp += delta
	else: camp = maxf(0.0, camp - delta * 1.5)
	var g_head := 0.0
	var g_lift := 0.0
	var g_aim_w := 0.0
	var g_rear := 0.0
	var g_paw := 0.0
	var before_x := pos.x
	match phase:
		"enter":
			walk(HOME_X, 250.0, delta)
			g_head = 0.05
			if absf(pos.x - HOME_X) < 1.0:
				events.append("trumpet")
				begin("roar")
		"roar":
			g_head = 0.4
			g_lift = 1.0
			if ptime >= 1.0:
				begin("idle")
				timer = -idle_time()
		"idle":
			var drift := HOME_X + sin(clock * 0.3) * 40.0
			walk(drift, 50.0, delta)
			g_head = 0.04 * sin(clock * 1.3)
			if herd_on:
				# It trumpets its herd on.
				g_head = 0.4
				g_lift = 1.0
			if herd_on: pass
			elif own_lance and camp >= camp_limit(): begin("lance_tell")
			elif timer >= 0.0: start(next_attack())
		# --- charge ---
		"charge_tell":
			g_head = -0.32
			g_paw = 1.0
			var tell := (0.9 if stage >= 4 else 1.1) * pace()
			band_on = true
			band_dir = -facing
			if ptime < tell - 0.3:
				# Its tusks will stop on the ship's spot (it never charges past its reach).
				var reach := front_x() - pos.x
				charge_to = clampf(ship.x - reach, LEFT + 150.0, pos.x - 160.0)
			var rump := body_point(Vector3(230.0, 200.0, 0.0)).x
			var tip := charge_to + (front_x() - pos.x)
			band = Rect2(Vector2(tip - 10.0, FLOOR - 390.0 * k), Vector2(rump - tip + 10.0, 390.0 * k + 12.0))
			if ptime >= tell:
				events.append("charge")
				speed = 300.0
				begin("charge")
		"charge":
			g_head = -0.4
			speed = minf(1150.0, speed + delta * 4200.0)
			walk(charge_to, speed, delta, 3.5)
			if absf(pos.x - charge_to) < 1.0:
				band_on = false
				events.append("impact")
				burst_snow(tusk_tip(), 22)
				begin("stuck")
		"stuck":
			# Its tusks are rammed into the ice.
			g_head = -0.5 + 0.03 * sin(ptime * 24.0) * clampf(1.0 - ptime, 0.0, 1.0)
			if ptime >= STUCK_T * pace():
				events.append("free")
				burst_snow(tusk_tip(), 10)
				begin("back_off")
		"back_off":
			# It pulls its tusks straight back out, then lifts its head as it backs off home.
			g_head = -0.5 if ptime < 0.45 else 0.1
			walk(HOME_X, 340.0 if ptime > 0.2 else 120.0, delta)
			if absf(pos.x - HOME_X) < 1.0: end_attack()
		# --- spray ---
		"spray_tell":
			g_head = 0.12
			g_lift = 0.5
			g_aim_w = 1.0
			if ptime < 0.5:
				var base := (ship - trunk_tip()).angle()
				sweep_a0 = base - 0.55
				sweep_a1 = base + 0.55
			trunk_aim = sweep_a0
			if ptime >= 0.8 * pace():
				pulses = 7
				pulse_t = 0.0
				begin("spray")
		"spray":
			g_head = 0.12
			g_lift = 0.5
			g_aim_w = 1.0
			var f := clampf(ptime / 1.3, 0.0, 1.0)
			trunk_aim = lerpf(sweep_a0, sweep_a1, f)
			pulse_t -= delta
			if pulses > 0 and pulse_t <= 0.0:
				fire_pulse(trunk_aim)
				pulses -= 1
				pulse_t = 0.19
			if ptime >= 1.35:
				sweeps -= 1
				if sweeps > 0:
					var a := sweep_a0
					sweep_a0 = sweep_a1
					sweep_a1 = a
					pulses = 7
					pulse_t = 0.12
					ptime = 0.0
				else:
					begin("shake")
		"shake":
			# It shakes the frost off its head.
			g_head = -0.15 + 0.12 * sin(ptime * 22.0)
			if ptime >= 1.3 * pace(): end_attack()
		# --- quake ---
		"quake_tell":
			g_rear = (0.55 if stage >= 5 else 0.42)
			g_lift = 1.0
			g_head = 0.35
			crack_on = true
			if ptime <= delta:
				events.append("trumpet")
				if stage >= 4: mark_icicles()
			if ptime >= 0.9 * pace():
				crack_on = false
				begin("quake")
		"quake":
			g_rear = 0.0
			g_head = -0.3
			if ptime >= 0.18 and ptime - delta < 0.18:
				events.append("slam")
				# (From sector 2, frost shards also fly down its crystal's line.)
				fire_lane(lane_y, 3, 520.0 + 20.0 * stage)
				var x0 := minf(body_point(HIPS[0] + Vector3(-20, -150, 0)).x, body_point(HIPS[1] + Vector3(-20, -150, 0)).x) if facing > 0.0 else 0.0
				var x := x0 - 40.0
				var i := 0
				while x > LEFT - 20.0:
					spikes.append({"x": x, "t": 0.045 * i})
					x -= 64.0
					i += 1
				# Sector 5: a second row races back toward it once the first has sunk, in the gaps.
				if stage >= 5:
					var x2 := x + 32.0
					var j := 0
					while x2 < x0 - 40.0:
						spikes.append({"x": x2, "t": 0.9 + 0.045 * j})
						x2 += 64.0
						j += 1
				burst_snow(Vector2(x0, FLOOR), 16)
			# (In sector 5 the crack stays lit until the second row has risen.)
			crack_on = stage >= 5 and ptime < 1.9
			if ptime >= 0.18 + (1.9 if stage >= 5 else 0.9) * pace(): end_attack()
		# --- inhale ---
		"inhale":
			g_head = 0.08
			g_lift = 0.4
			g_aim_w = 1.0
			var suck := 1.9 * pace()
			var aim := (ship - trunk_tip()).angle()
			if ptime < suck - 0.5:
				trunk_aim = lerp_angle(trunk_aim, aim, minf(1.0, delta * 4.0))
				var to := trunk_tip() - ship
				if to.length() > 40.0:
					pull = to.normalized() * (150.0 + 22.0 * stage) * clampf(to.length() / 300.0, 0.5, 1.0)
				if rng.randf() < 0.8: swirl.append({"p": ship + Vector2(rng.randf_range(-160, 160), rng.randf_range(-120, 120)), "age": 0.0})
			else:
				if not cone_on:
					cone_on = true
					cone_from = trunk_tip()
					cone_dir = (ship - cone_from).normalized()
					if cone_dir.x * facing > -0.2: cone_dir = Vector2(-facing * 0.2, signf(cone_dir.y) * 0.98).normalized()
				trunk_aim = cone_dir.angle()
			if ptime >= suck:
				cone_on = false
				blast_t = 0.8
				events.append("blast")
				begin("exhale")
		"exhale":
			g_head = 0.0
			g_lift = 0.4
			g_aim_w = 1.0
			if ptime >= 0.9: end_attack()
		# --- stampede ---
		"stampede_tell":
			g_head = -0.32
			g_paw = 1.0
			band_on = true
			band_dir = -facing
			band = Rect2(Vector2(LEFT - 40.0, FLOOR - 390.0 * k), Vector2(RIGHT - LEFT + 80.0, 390.0 * k + 12.0))
			if ptime >= 0.9 * pace():
				events.append("charge")
				speed = 300.0
				begin("stampede")
		"stampede":
			g_head = -0.4
			speed = minf(1400.0, speed + delta * 5000.0)
			var goal := LEFT - 520.0 if facing > 0.0 else HOME_X
			walk(goal, speed, delta, 3.5)
			if absf(pos.x - goal) < 1.0:
				if facing > 0.0:
					# Off the left edge: it wheels round, and the ground is marked for its return.
					facing = -1.0
					turn = 1.0
					band = Rect2(Vector2(LEFT - 40.0, FLOOR - 390.0 * k), Vector2(HOME_X + 260.0 - LEFT, 390.0 * k + 12.0))
					band_dir = 1.0
					begin("stampede_back")
				else:
					band_on = false
					burst_snow(Vector2(pos.x, FLOOR), 14)
					begin("wheel")
		"stampede_back":
			g_head = -0.32
			if ptime >= 0.55 * pace():
				speed = 300.0
				begin("stampede")
		"wheel":
			# It turns round at home to face the ship again.
			facing = 1.0
			turn = move_toward(turn, 0.0, delta / 0.6)
			if turn <= 0.0: end_attack()
		# --- frost lance (when camped) ---
		"lance_tell":
			# Its crystal flares while a lane is marked from it down its line.
			g_head = 0.06
			if ptime <= delta:
				camp = 0.0
				lance_y = lane_y
				events.append("lance_tell")
			lance_x = core_point().x - 30.0
			if ptime >= (0.5 if stage >= 4 else 0.6) * pace():
				lance_t = LANCE_BEAM
				events.append("lance")
				begin("lance")
		"lance":
			g_head = -0.08
			if ptime >= LANCE_BEAM + 0.1:
				# Straight back to its attacks.
				begin("idle")
				timer = -0.4
		"recover":
			if ptime >= 0.4:
				if own_lance and camp >= camp_limit() and not herd_on:
					begin("lance_tell")
				else:
					begin("idle")
					timer = -idle_time()
	if phase != "stampede" and phase != "stampede_back" and phase != "wheel":
		turn = move_toward(turn, 0.0 if facing > 0.0 else 1.0, delta / 0.8)
	# Things that run on their own: spikes, icicles, the frost blast, steam, snow, the herd.
	for i in range(spikes.size() - 1, -1, -1):
		var s: Dictionary = spikes[i]
		s.t = float(s.t) - delta
		if float(s.t) < -0.8: spikes.remove_at(i)
	for i in range(icicles.size() - 1, -1, -1):
		var c: Dictionary = icicles[i]
		var was := float(c.t)
		c.t = was - delta
		if was > -0.3 and float(c.t) <= -0.3: events.append("shatter:%d" % int(c.x))
		if float(c.t) < -0.6: icicles.remove_at(i)
	blast_t = maxf(0.0, blast_t - delta)
	lance_t = maxf(0.0, lance_t - delta)
	if blast_t > 0.0 and rng.randf() < 0.9:
		var along := rng.randf_range(40.0, CONE_LEN * 0.8)
		var off := rng.randf_range(-1.0, 1.0) * tan(CONE_HALF) * along
		snow.append({"p": cone_from + cone_dir * along + cone_dir.orthogonal() * off, "v": cone_dir * 500.0, "age": 0.0, "life": 0.4, "s": rng.randf_range(10.0, 22.0)})
		if Quality.drop(): snow.pop_back()
	update_herd(delta)
	# Its crystal is open all fight long. While it cannot be hurt (its super attack) the crystal
	# turns to grey stone (sf68; an ice crust used to grow over it).
	stone = move_toward(stone, 1.0 if (herd_on or super_on) else 0.0, delta * 3.0)
	var g_crust := 0.0 if not active() else 1.0
	# Its pose eases toward what the phase wants.
	head_pitch = move_toward(head_pitch, g_head, delta * 1.6)
	crust = move_toward(crust, g_crust, delta * (5.0 if g_crust > crust else 3.0))
	trunk_lift = move_toward(trunk_lift, g_lift, delta * 2.5)
	trunk_aim_w = move_toward(trunk_aim_w, g_aim_w, delta * 3.0)
	rear = move_toward(rear, g_rear, delta * (0.9 if g_rear > rear else 3.2))
	paw = move_toward(paw, g_paw, delta * 4.0)
	still = move_toward(still, 1.0 if absf(pos.x - before_x) < 0.01 else 0.0, delta * 4.0)
	update_pose(delta)

## Walks its ground point toward x; the gait follows the distance walked. `cap`: fastest leg cycle
## (cycles/s) for a charge, so the legs do not blur.
func walk(x: float, spd: float, delta: float, cap: float = 99.0) -> void:
	var before := pos.x
	pos.x = move_toward(pos.x, x, spd * delta)
	var d_model := (pos.x - before) * facing / (k * cos(YAW))
	var cycles := -d_model / STRIDE
	if delta > 0.0: cycles = clampf(cycles, -cap * delta, cap * delta)
	gait += cycles

func fire_pulse(angle: float) -> void:
	var from := trunk_tip()
	var n := 5 if stage >= 5 else (4 if stage >= 3 else 3)
	for j in range(n):
		var a := angle + (j - (n - 1) * 0.5) * 0.045
		shots.append({"p": from, "v": Vector2.from_angle(a) * (390.0 + 14.0 * stage), "kind": "frost"})
	# And a pair of shards from its crystal straight down its line (no camping in front of it).
	fire_lane(lane_y, 2, 430.0 + 14.0 * stage)
	events.append("pulse")

## Frost shards flying from its crystal straight down its line (n across it).
func fire_lane(y: float, n: int, spd: float) -> void:
	var gap := 44.0 if n == 2 else 30.0
	var from_x := core_point().x - 40.0
	for j in range(n):
		shots.append({"p": Vector2(from_x, y + (j - (n - 1) * 0.5) * gap), "v": Vector2(-spd, 0.0), "kind": "frost"})

func mark_icicles() -> void:
	var xs: Array = [ship.x, ship.x - 290.0, ship.x + 290.0]
	for x in xs:
		var cx := clampf(float(x), LEFT + 60.0, pos.x - 260.0)
		icicles.append({"x": cx, "t": 0.9 * pace() + 0.28})

func burst_snow(at: Vector2, n: int) -> void:
	for i in range(n):
		snow.append({"p": at, "v": Vector2(rng.randf_range(-320, 200), rng.randf_range(-420, -60)), "age": 0.0, "life": rng.randf_range(0.5, 1.0), "s": rng.randf_range(8.0, 18.0)})
		if Quality.drop(): snow.pop_back()

## --- STAMPEDE ----------------------------------------------------------------------------
## The herd's pace (px/s; each lane runs at its share of it).
func herd_speed() -> float:
	return 700.0 + 25.0 * stage

## Sends a row of `count` animals down a lane (0 far, 1 mid, 2 near), `gap` px apart (edge to edge,
## a little more or less each), its lane marked HERD_MARK s before the first one enters.
func herd_row(lane: int, count: int, gap: float, ridden: bool = false) -> void:
	var g: Vector3 = HERD_LANES[lane]
	var animals: Array = []
	var x := 0.0
	# (Grimfrost rides the first animal, a big one.)
	var big := 0 if ridden else rng.randi_range(0, count - 1)
	var biggest := 0.0
	for j in range(count):
		# Any size, calves to old bulls; one of them big.
		var sc: float = rng.randf_range(HERD_BIG, HERD_SIZE.y) if j == big else rng.randf_range(HERD_SIZE.x, HERD_SIZE.y)
		biggest = maxf(biggest, sc)
		x += -HERD_FRONT * sc + (gap * rng.randf_range(1.0, 1.15) if j > 0 else 0.0)
		animals.append([x, sc, rng.randf()])
		x += HERD_BACK * sc
	# How far above the ground it reaches (px): its biggest animal, or Grimfrost on its back.
	var top := herd_top() * biggest
	if ridden:
		var sc0 := float(animals[0][1])
		top = maxf(top, (-RIDER_SEAT.y - (Herd.CIRCLES[0][0] as Vector3).y + RIDER_TOP * RIDER_K) * sc0)
	var row := {"lane": lane, "t": -HERD_MARK, "speed": herd_speed() * g.z, "animals": animals, "big": biggest, "top": top}
	herd.append(row)
	if ridden:
		rider = SnowmanRig.new()
		rider.configure(4)
		rider.phase = "idle"
		for j in range(4): rider.enter_off[j] = Vector2.ZERO
		rider.arm_grow = 1.0
		rider.scarf_len = 1.0
		rider.eyes = 1.0
		rider.grin = 1.0
		rider_row = row
	events.append("herd")

## How long a row takes from its mark until its last animal has left the screen (the longest it
## can take: biggest animals, widest gaps).
static func herd_row_time(lane: int, count: int, gap: float, sector: int) -> float:
	var g: Vector3 = HERD_LANES[lane]
	var length := count * (HERD_BACK - HERD_FRONT) * HERD_SIZE.y + (count - 1) * gap * 1.15
	return HERD_MARK + (HERD_ENTRY - LEFT + length) / ((700.0 + 25.0 * clampi(sector, 1, 5)) * g.z)

## An animal's ground point (entity-local x) now.
func herd_x(row: Dictionary, a: Array) -> float:
	return HERD_ENTRY + float(a[0]) - float(row.speed) * maxf(0.0, float(row.t))

## Which baked frame of its stride an animal shows now.
func herd_frame(row: Dictionary, a: Array) -> int:
	var sc := float(a[1])
	var rate := minf(float(row.speed) / (HERD_STRIDE * sc), HERD_CYCLES)
	return int(fposmod(float(a[2]) + maxf(0.0, float(row.t)) * rate, 1.0) * Herd.CIRCLES.size()) % Herd.CIRCLES.size()

## The highest and lowest its hit circles reach, above and below its ground point (model units).
static var herd_extent := Vector2.ZERO
static func herd_top() -> float:
	if herd_extent == Vector2.ZERO:
		for fr in Herd.CIRCLES:
			for c: Vector3 in fr:
				herd_extent.x = maxf(herd_extent.x, -c.y + c.z)
				herd_extent.y = maxf(herd_extent.y, c.y + c.z)
	return herd_extent.x

static func herd_bottom() -> float:
	herd_top()
	return herd_extent.y

## Does an animal of this row hurt at p (padded)? Its frame's own hit circles.
func in_herd(row: Dictionary, p: Vector2, pad: float) -> bool:
	var ground: float = (HERD_LANES[int(row.lane)] as Vector3).x
	if rider != null and is_same(row, rider_row) and rider_scale > 0.0:
		if rider.body_hit((p - rider_pos) / rider_scale, pad / rider_scale): return true
	for a in row.animals:
		var sc := float(a[1])
		if p.y < ground - herd_top() * sc - pad or p.y > ground + herd_bottom() * sc + pad: continue
		var x := herd_x(row, a)
		if p.x < x + HERD_FRONT * sc - pad or p.x > x + HERD_BACK * sc + pad: continue
		for c: Vector3 in Herd.CIRCLES[herd_frame(row, a)]:
			if p.distance_to(Vector2(x + c.x * sc, ground + c.y * sc)) < c.z * sc + pad: return true
	return false

## Is c (padded) inside the box of one of this row's animals (or Grimfrost on its back), `ahead`
## seconds from now? (A box around each: quick, and never smaller than its hit circles.)
func herd_blocks(row: Dictionary, c: Vector2, ahead: float, pad: float) -> bool:
	var t := float(row.t) + ahead
	if t < 0.0: return false
	var lane: Vector3 = HERD_LANES[int(row.lane)]
	var shift := float(row.speed) * (t - maxf(0.0, float(row.t)))
	for j in range(row.animals.size()):
		var a: Array = row.animals[j]
		var sc := float(a[1])
		var tall := herd_top() * sc
		if j == 0 and is_same(row, rider_row): tall = float(row.top)
		if c.y < lane.x - tall - pad or c.y > lane.x + herd_bottom() * sc + pad: continue
		var x := herd_x(row, a) - shift
		if c.x > x + HERD_FRONT * sc - pad and c.x < x + HERD_BACK * sc + pad: return true
	return false

## The autopilot's way through the herd: from the ship's height, a route of moves (up, down or
## stay, one cell of 24 px every 0.1 s) that stays clear of every animal for the next 2 s, worked
## out backwards; returns the height to head for now (entity-local), or NAN with no herd.
const PLAN_STEPS := 20
const PLAN_DT := 0.1
const PLAN_CELL := 24.0
func herd_plan(ship_local: Vector2) -> float:
	if herd.is_empty(): return NAN
	var cells := int(496.0 / PLAN_CELL) + 1
	var alive := []
	alive.resize(cells)
	alive.fill(true)
	var band_now: bool = band_on or phase in ["stampede", "stampede_back"]
	for step_i in range(PLAN_STEPS, 0, -1):
		var nxt := []
		nxt.resize(cells)
		for ci in range(cells):
			var c := Vector2(ship_local.x, -248.0 + ci * PLAN_CELL)
			var free: bool = alive[ci] or (ci > 0 and alive[ci - 1]) or (ci < cells - 1 and alive[ci + 1])
			if free:
				for row in herd:
					if herd_blocks(row, c, step_i * PLAN_DT, 30.0):
						free = false
						break
			if free and band_now and band.grow(22.0).has_point(c): free = false
			nxt[ci] = free
		alive = nxt
	var here := clampi(int(round((ship_local.y + 248.0) / PLAN_CELL)), 0, cells - 1)
	var best := -1
	for d2 in [0, -1, 1, -2, 2, -3, 3, -4, 4, -6, 6, -8, 8, -10, 10, -14, 14, -20, 20]:
		var ci: int = here + d2
		if ci >= 0 and ci < cells and alive[ci]:
			best = ci
			break
	if best < 0: return NAN
	return -248.0 + best * PLAN_CELL

## In sector 5 it leads the last row itself: its own stampede, off the left and back.
func lead_herd() -> void:
	start("stampede")

func update_herd(delta: float) -> void:
	for i in range(herd.size() - 1, -1, -1):
		var row: Dictionary = herd[i]
		var was := float(row.t)
		row.t = was + delta
		if was < 0.0 and float(row.t) >= 0.0: events.append("rumble")
		var lane: Vector3 = HERD_LANES[int(row.lane)]
		var gone := true
		for a in row.animals:
			var x := herd_x(row, a)
			var sc := float(a[1])
			if x + HERD_BACK * sc > LEFT - 80.0: gone = false
			# Snow kicked up behind its feet as it runs.
			if float(row.t) > 0.0 and x < RIGHT + 200.0 and x > LEFT - 100.0 and powder.size() < 140 and delta > 0.0 and rng.randf() < 0.5:
				powder.append({"p": Vector2(x + rng.randf_range(-80.0, 160.0) * sc, lane.x - rng.randf_range(0.0, 30.0) * sc), "v": Vector2(-float(row.speed) * rng.randf_range(0.1, 0.3), rng.randf_range(-70.0, -10.0)), "age": 0.0, "life": rng.randf_range(0.5, 1.0), "s": rng.randf_range(26.0, 50.0) * sc})
				if Quality.drop(): powder.pop_back()
		if gone and float(row.t) > 0.0:
			if is_same(row, rider_row):
				rider = null
				rider_row = {}
				rider_scale = 0.0
			herd.remove_at(i)
	# Grimfrost, standing on its animal's back as it runs, its eyes on the ship.
	if rider != null and not rider_row.is_empty() and float(rider_row.t) >= 0.0:
		var a0: Array = rider_row.animals[0]
		var sc := float(a0[1])
		var hump: Vector3 = Herd.CIRCLES[herd_frame(rider_row, a0)][0]
		var ground: float = (HERD_LANES[int(rider_row.lane)] as Vector3).x
		rider_pos = Vector2(herd_x(rider_row, a0) + (hump.x + RIDER_SEAT.x) * sc, ground + (hump.y + RIDER_SEAT.y) * sc)
		rider_scale = sc * RIDER_K
		rider.timer = -99.0
		rider.step(delta, 1.0, (ship - rider_pos) / rider_scale, Vector2(640.0, 360.0))
	else:
		rider_scale = 0.0
	for i in range(powder.size() - 1, -1, -1):
		var w: Dictionary = powder[i]
		w.age = float(w.age) + delta
		w.p = (w.p as Vector2) + (w.v as Vector2) * delta
		if float(w.age) >= float(w.life): powder.remove_at(i)

## Where a hanging or falling icicle's tip is now (entity-local y), or NAN when there is none.
func icicle_now(c: Dictionary) -> float:
	var tt := float(c.t)
	if tt >= 0.35 or tt <= -0.3: return NAN
	return icicle_tip(c) if tt <= 0.0 else TOP - 60.0 + (0.35 - tt) * 40.0

## --- the pose -----------------------------------------------------------------------------
func update_pose(delta: float) -> void:
	view_t = make_view_t()
	var walking := 1.0 - still
	bob = sin(gait * TAU * 2.0) * 5.0 * walking
	body_t = Transform3D(Basis.IDENTITY, REAR_PIVOT) * Transform3D(Basis(Vector3(0, 0, 1), -rear), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -REAR_PIVOT + Vector3(0, bob, 0))
	head_t = body_t * Transform3D(Basis(Vector3(0, 0, 1), -head_pitch), NECK)
	pose_legs()
	pose_trunk()
	rebuild_danger()
	update_bits(delta)

func pose_legs() -> void:
	var s := STRIDE * DUTY
	for i in range(4):
		var hip: Vector3 = body_t * (HIPS[i] as Vector3)
		hip_w[i] = hip
		var rest: float = (HIPS[i] as Vector3).x - 6.0
		var u := fposmod(gait + float(GAIT_OFFSET[i]), 1.0)
		var fx: float
		var fy := 0.0
		if u < DUTY:
			fx = rest - s * 0.5 + s * (u / DUTY)
		else:
			var w := (u - DUTY) / (1.0 - DUTY)
			fx = rest + s * 0.5 - s * w * w * (3.0 - 2.0 * w)
			fy = sin(w * PI) * 34.0
		# Standing still, its feet settle flat under it.
		fx = lerpf(fx, rest, still * 0.6)
		fy *= 1.0 - still
		if i == 0 and paw > 0.0:
			# Pawing the ground before a charge.
			fy = maxf(fy, maxf(0.0, sin(clock * 9.0)) * 40.0 * paw)
			fx += cos(clock * 9.0) * 22.0 * paw
		var ankle := Vector3(fx, ANKLE_Y + fy, hip.z)
		if i < 2 and rear > 0.02:
			# Reared up, its front legs hang and fold under it.
			var hang := hip + Vector3(-34.0, -(UPPER + LOWER) * 0.78, 0.0)
			ankle = ankle.lerp(hang, clampf(rear / 0.3, 0.0, 1.0))
		foot_x[i] = ankle.x
		foot_up[i] = ankle.y - ANKLE_Y
		ankle_m[i] = ankle
		knee_m[i] = ik_knee(hip, ankle, i < 2)

static func ik_knee(hip: Vector3, ankle: Vector3, front: bool) -> Vector3:
	var d := Vector2(ankle.x - hip.x, ankle.y - hip.y)
	var dist := clampf(d.length(), 10.0, UPPER + LOWER - 0.5)
	var dir := d.normalized()
	var along := (UPPER * UPPER - LOWER * LOWER + dist * dist) / (2.0 * dist)
	var up := sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	var side := Vector2(dir.y, -dir.x)
	# Front legs bend at the wrist backward, hind legs at the knee forward.
	if front and side.x < 0.0: side = -side
	if not front and side.x > 0.0: side = -side
	var k2 := Vector2(hip.x, hip.y) + dir * along + side * up
	return Vector3(k2.x, k2.y, hip.z)

## The trunk: hanging with a curl, raised to trumpet, or aimed (its tip points along trunk_aim,
## a screen angle).
func pose_trunk() -> void:
	trunk_h.resize(TRUNK_N + 1)
	var p := TRUNK_ROOT_H
	trunk_h[0] = p
	# The aim (a screen angle, y down) as a head-local angle: undo the screen flip, the 3/4 view's
	# foreshortening (and its facing), then the head's and body's tilt.
	var fs := 1.0 if turn < 0.5 else -1.0
	var want := atan2(-sin(trunk_aim), cos(trunk_aim) / (cos(YAW) * fs)) + head_pitch + rear
	want = wrap_near(want, -PI)
	var sway := sin(clock * 1.7) * 0.12
	for i in range(TRUNK_N):
		var t := float(i + 1) / TRUNK_N
		var hang := -PI * 0.5 - trunk_curl * t * t * 1.8 + sway * t
		var raised := -PI * 0.5 - t * (PI * 0.5 + 0.85)
		var aimed := lerpf(-PI * 0.5 - 0.35, want, smoothstep(0.0, 0.7, t))
		var a := lerpf(hang, raised, trunk_lift)
		a = lerpf(a, aimed, trunk_aim_w)
		p += Vector3(cos(a), sin(a), 0.0) * TRUNK_SEG * (1.0 - 0.25 * t)
		trunk_h[i + 1] = p
	trunk_pts.resize(TRUNK_N + 1)
	for i in range(TRUNK_N + 1): trunk_pts[i] = head_point(trunk_h[i])

static func wrap_near(a: float, ref: float) -> float:
	while a - ref > PI: a -= TAU
	while a - ref < -PI: a += TAU
	return a

func rebuild_danger() -> void:
	danger_cache.clear()
	for m in [Vector3(-60, 290, 0), Vector3(40, 250, 0), Vector3(130, 230, 0), Vector3(-140, 230, 0), Vector3(-20, 190, 0), Vector3(100, 190, 0)]:
		var p := body_point(m)
		danger_cache.append(Vector3(p.x, p.y, 82.0 * k))
	for h in [Vector3(-50, 50, 0), Vector3(-80, 0, 0)]:
		var p2 := head_point(h)
		danger_cache.append(Vector3(p2.x, p2.y, 58.0 * k))
	for i in range(4):
		for m2 in [((hip_w[i] as Vector3) + (knee_m[i] as Vector3)) * 0.5, knee_m[i], ((knee_m[i] as Vector3) + (ankle_m[i] as Vector3)) * 0.5, ankle_m[i]]:
			var p3 := point(m2)
			danger_cache.append(Vector3(p3.x, p3.y, 32.0 * k))
	block_count = danger_cache.size()
	for side in [1.0, -1.0]:
		for t in [0.35, 0.65, 0.9]:
			var p4 := head_point(tusk_h(t, side))
			danger_cache.append(Vector3(p4.x, p4.y, 16.0 * k))
	for i in range(3, TRUNK_N + 1, 3):
		var p5 := trunk_pts[i]
		danger_cache.append(Vector3(p5.x, p5.y, 18.0 * k))

func update_bits(delta: float) -> void:
	for arr in [steam, snow]:
		for i in range((arr as Array).size() - 1, -1, -1):
			var s: Dictionary = arr[i]
			s.age = float(s.age) + delta
			s.v = (s.v as Vector2) + Vector2(0.0, 380.0 * delta) * (1.0 if arr == snow else -0.2)
			s.p = (s.p as Vector2) + (s.v as Vector2) * delta
			if float(s.age) >= float(s.life): (arr as Array).remove_at(i)
	for i in range(swirl.size() - 1, -1, -1):
		var w: Dictionary = swirl[i]
		w.age = float(w.age) + delta
		var tip := trunk_tip()
		var to := tip - (w.p as Vector2)
		w.p = (w.p as Vector2) + to.normalized() * minf(to.length(), (420.0 + 900.0 * float(w.age)) * delta) + to.orthogonal().normalized() * 90.0 * delta
		if to.length() < 20.0 or float(w.age) > 1.2: swirl.remove_at(i)
	# Its breath steams from its trunk in the cold.
	if steam.size() < 24 and delta > 0.0 and rng.randf() < 0.12 + 0.5 * paw:
		steam.append({"p": trunk_tip(), "v": Vector2(rng.randf_range(-60, 10) * facing, rng.randf_range(-30, 10)), "age": 0.0, "life": rng.randf_range(0.7, 1.3), "s": rng.randf_range(6.0, 12.0)})
		if Quality.drop(): steam.pop_back()

## --- drawing (2D, around the 3D mammoth) ----------------------------------------------------
## Under it (on the entity): the final form's aura.
static func draw(n: Node2D, rig: RefCounted, _flash_t: float) -> void:
	if rig.stage >= 5:
		Evolution.aura(n, rig.body_point(Vector3(-20, 250, 0)), 300.0 * rig.k, Color(0.45, 0.85, 1.0), rig.clock, Evolution.sprout(n.evolve_age))
	draw_herd(n, rig)

## Grimfrost on the herd (its own node, so it can be placed and scaled: see game.gd).
static func draw_rider(n: Node2D, rig: RefCounted) -> void:
	if rig.rider != null and rig.rider_scale > 0.0: SnowmanRig.draw(n, rig.rider, 0.0, true)

## STAMPEDE: the herd, far rows first, each animal its baked frame (behind Rimetusk's own 3D view).
static func draw_herd(n: Node2D, rig: RefCounted) -> void:
	if rig.herd.is_empty(): return
	# The far and mid rows run on a bank of blizzard (the near row on the ground itself): it rolls
	# in from the right while their lane is marked and clears behind their last animal.
	if rig.herd_mesh == null: rig.herd_mesh = FlatMesh.new()
	var bm: FlatMesh = rig.herd_mesh
	for row in rig.herd:
		var lane_i := int(row.lane)
		if lane_i == 2: continue
		var gl: Vector3 = HERD_LANES[lane_i]
		var tt := float(row.t)
		var from_x := RIGHT + 40.0 - (RIGHT - LEFT + 80.0) * clampf(1.0 + tt / HERD_MARK, 0.0, 1.0) if tt < 0.0 else LEFT - 40.0
		var last: Array = row.animals[row.animals.size() - 1]
		var to_x: float = minf(RIGHT + 40.0, rig.herd_x(row, last) + HERD_BACK * float(last[1]) + 60.0) if tt >= 0.0 else RIGHT + 40.0
		var drift: float = rig.clock * float(row.speed) * 0.35
		var step := 46.0 * gl.y / 0.33
		var x0 := from_x - fposmod(drift, step)
		var i := 0
		var x := x0
		while x < to_x:
			if x > from_x - step:
				var h := 18.0 + 10.0 * sin(float(i) * 1.7 + rig.clock * 2.0)
				bm.soft(Vector2(x, gl.x + 6.0), (36.0 + 10.0 * sin(float(i) * 2.3)) * gl.y / 0.33, Color(0.92, 0.96, 1.0, 0.55))
				bm.soft(Vector2(x + step * 0.5, gl.x - h * gl.y / 0.33), 26.0 * gl.y / 0.33, Color(0.96, 0.98, 1.0, 0.35))
			x += step
			i += 1
	bm.flush(n)
	var fw := float(Herd.FRAME_W)
	var fh := float(Herd.FRAME_H)
	var cols := Herd.CIRCLES.size() / 2
	for lane in range(3):
		var ground: float = (HERD_LANES[lane] as Vector3).x
		for row in rig.herd:
			if int(row.lane) != lane or float(row.t) < 0.0: continue
			for a in row.animals:
				var sc := float(a[1])
				var x: float = rig.herd_x(row, a)
				if x + HERD_FRONT * sc > RIGHT + 20.0 or x + HERD_BACK * sc < LEFT - 20.0: continue
				var f: int = rig.herd_frame(row, a)
				var z := sc / Herd.BAKE_K
				var src := Rect2((f % cols) * fw, (f / cols) * fh, fw, fh)
				n.draw_texture_rect_region(HERD_TEX, Rect2(Vector2(x, ground) - Herd.ANCHOR * z, Vector2(fw, fh) * z), src, HERD_TINT[lane])

## Additive layer over it: its frost core and eyes, the frost blast, icicles' shatter.
static func draw_glow(n: Node2D, rig: RefCounted) -> void:
	if rig.glow_mesh == null: rig.glow_mesh = FlatMesh.new()
	var m: FlatMesh = rig.glow_mesh
	var k: float = rig.k
	var t: float = rig.clock
	var cold := Color(0.55, 0.9, 1.0) if rig.form == 0 else Color(0.5, 0.75, 1.0)
	if rig.crust > 0.15:
		var beat := 0.85 + 0.15 * sin(t * 8.0)
		m.glow(rig.core_point(), 36.0 * k * beat * rig.crust, Color(cold, 0.33 * rig.crust * (1.0 - rig.stone)))
	for side in [1.0, -1.0]:
		m.glow(rig.head_point(EYE_H * Vector3(1, 1, side)), 7.0 * k, Color(1.0,0.61,0.23,0.4))
	# Under the crust (during its super attack) the crystal only glimmers.
	if rig.crust < 0.5:
		m.glow(rig.core_point(), 18.0 * k, Color(cold, 0.18))
	# The frost lance: its crystal flares while the lane is marked, then the beam bursts down it.
	if rig.phase == "lance_tell":
		var f5: float = clampf(rig.ptime / 0.6, 0.0, 1.0)
		m.glow(rig.core_point(), (40.0 + 60.0 * f5) * k, Color(cold, 0.4 + 0.5 * f5))
	if rig.lance_t > 0.0:
		var f6: float = rig.lance_t / LANCE_BEAM
		var x5: float = rig.lance_x
		while x5 > LEFT - 40.0:
			m.glow(Vector2(x5, rig.lance_y), (LANCE_HALF + 18.0) * (0.9 + 0.1 * sin(t * 40.0 + x5)), Color(0.75, 0.95, 1.0, 0.5 * f6))
			x5 -= 50.0
		m.glow(rig.core_point(), 70.0 * k, Color(0.9, 1.0, 1.0, 0.9 * f6))
	if rig.blast_t > 0.0:
		var f: float = rig.blast_t / 0.8
		var a: Vector2 = rig.cone_from
		var d: Vector2 = rig.cone_dir
		# Braided sheets of spindrift stay inside the actual breath cone.
		var crosswind := d.orthogonal()
		var edge := crosswind*(20.0+CONE_LEN*tan(CONE_HALF))
		var far_end := a+d*CONE_LEN
		var mist := Color(0.32,0.70,0.95,0.12*f)
		m.quad4(a-crosswind*20.0,far_end-edge,far_end+edge,a+crosswind*20.0,mist,mist,mist,mist)
		for lane in [-0.62, 0.0, 0.62]:
			var last := a
			var thick := Vector2.ZERO
			for j in range(1,13):
				var u := j/12.0
				var extent := u*CONE_LEN*tan(CONE_HALF)
				var p: Vector2 = a+d*(u*CONE_LEN)+crosswind*extent*(lane+0.16*sin(u*11.0-t*18.0))
				var width := crosswind*(3.0+0.18*extent)*sin(PI*u)
				m.quad4(last-thick, p-width, p+width, last+thick, Color(0.12,0.50,0.8,0.17*f), Color(0.18,0.65,0.95,0.27*f), Color(0.8,0.96,1,0.58*f), Color(0.9,0.98,1,0.48*f))
				last = p
				thick = width
		m.glow(a, 50.0 * k, Color(0.9, 1.0, 1.0, 0.8 * f))
	if rig.phase == "inhale":
		m.glow(rig.trunk_tip(), (26.0 + 8.0 * sin(t * 20.0)) * k, Color(cold, 0.6))
	for s in rig.spikes:
		var h: float = rig.spike_height(s)
		if h > 10.0 and -float(s.t) < 0.2:
			m.glow(Vector2(float(s.x), FLOOR - 10.0), 40.0 * k, Color(cold, 0.5 * (1.0 + float(s.t) / 0.2)))
	for c in rig.icicles:
		if float(c.t) <= -0.3 and float(c.t) > -0.6:
			var f2 := (-float(c.t) - 0.3) / 0.3
			m.glow(Vector2(float(c.x), rig.icicle_tip(c)), 70.0 * (0.6 + f2), Color(cold, 0.7 * (1.0 - f2)))
	m.flush(n)

## Normal layer over it: steam and snow, the herd's snow, and the warnings.
static func draw_top(n: Node2D, rig: RefCounted) -> void:
	if rig.mesh == null: rig.mesh = FlatMesh.new()
	var m: FlatMesh = rig.mesh
	var k: float = rig.k
	var blink := 0.5 + 0.5 * sin(rig.clock * 16.0)
	for s in rig.steam:
		var f: float = float(s.age) / float(s.life)
		m.soft(s.p, float(s.s) * (1.0 + 2.0 * f) * k, Color(0.9, 0.95, 1.0, 0.3 * (1.0 - f)))
	for s in rig.snow:
		var f2: float = float(s.age) / float(s.life)
		m.soft(s.p, float(s.s) * (1.0 + f2) * k, Color(0.92, 0.97, 1.0, 0.55 * (1.0 - f2)))
	for w in rig.swirl:
		var p: Vector2 = w.p
		var to: Vector2 = (rig.trunk_tip() - p).normalized()
		m.line(p, p + to * 26.0, 2.0, Color(0.9, 0.97, 1.0, 0.55))
	# Frost peels back from both tips as the real tusks accelerate and the skid bites.
	if rig.phase in ["charge","stampede","stuck"]:
		var force := clampf(rig.speed/1000.0,0.0,1.0)
		if rig.phase == "stuck": force = maxf(0.0,1.0-rig.ptime/0.38)
		for side in [-1.0,1.0]:
			var tip: Vector2 = rig.head_point(tusk_h(1.0,side))
			for i in 3:
				var grain := fposmod(rig.clock*3.0 + i/3.0,1.0)
				var tail := Vector2(rig.facing*(18.0+grain*76.0), -grain*(10.0+11.0*i))*k
				var at := tip+tail*force
				m.tri(at,at+Vector2(2.0,3.0)*force,at+Vector2(rig.facing*24.0,-5.0)*force,Color(0.68,0.93,1.0,(1.0-grain)*force))
	# The charge / stampede band, with arrows the way it will run.
	if rig.band_on:
		var r: Rect2 = rig.band
		m.draw_rect(r, Color(WARN, 0.1 + 0.08 * blink))
		m.line(r.position, Vector2(r.end.x, r.position.y), 2.0, Color(1.0, 0.4, 0.3, 0.5 + 0.4 * blink))
		var dir: float = rig.band_dir
		var y0 := r.position.y + r.size.y * 0.5
		var x := r.position.x + 50.0
		while x < r.end.x - 30.0:
			m.polyline(PackedVector2Array([Vector2(x - 12 * dir, y0 - 22), Vector2(x + 10 * dir, y0), Vector2(x - 12 * dir, y0 + 22)]), 3.0, Color(1.0, 0.45, 0.3, 0.55 + 0.35 * blink))
			x += 90.0
		if rig.phase == "charge_tell":
			var tip := r.position.x
			m.line(Vector2(tip, r.position.y), Vector2(tip, r.end.y), 3.0, Color(1.0, 0.45, 0.3, 0.8))
	# The spray's sweep: a fan from its trunk.
	if rig.phase == "spray_tell":
		var a: Vector2 = rig.trunk_tip()
		var a0: float = rig.sweep_a0
		var a1: float = rig.sweep_a1
		# Keep the edges of the sweep legible; a moving fan at the nozzle shows its direction.
		for ang in [a0, a1]:
			var d := Vector2.from_angle(ang)
			var dd := 60.0
			while dd < 900.0:
				m.line(a + d * dd, a + d * (dd + 16.0), 2.0, Color(0.8, 0.95, 1.0, 0.35 + 0.25 * blink))
				dd += 44.0
		var sweep := lerpf(a0,a1,clampf(rig.ptime/(0.8*rig.pace()),0.0,1.0))
		m.arc(a, 180.0, a0, a1, 20, 2.0, Color(1.0, 0.45, 0.35, 0.7))
		m.line(a+Vector2.from_angle(sweep)*35.0,a+Vector2.from_angle(sweep)*180.0,3.0,Color(0.68,0.95,1.0,0.85))
		var head := a + Vector2.from_angle(a1) * 180.0
		m.disc(head, 6.0, Color(1.0, 0.45, 0.35, 0.8))
	# The quake: a crack glowing along the ground ahead of it.
	if rig.crack_on:
		var h: float = SPIKE_H * k
		var x0: float = rig.body_point(HIPS[0] + Vector3(-20, -150, 0)).x - 20.0
		m.quad(Vector2(LEFT, FLOOR - h), Vector2(x0, FLOOR - h), Vector2(x0, FLOOR + 10.0), Vector2(LEFT, FLOOR + 10.0), Color(WARN, 0.1 + 0.08 * blink))
		m.line(Vector2(LEFT, FLOOR - h), Vector2(x0, FLOOR - h), 2.0, Color(1.0, 0.45, 0.35, 0.5 + 0.4 * blink))
		var xx := x0
		var pts := PackedVector2Array()
		while xx > LEFT:
			var joint := Vector2(xx, FLOOR - 4.0 + (6.0 if int(xx / 30.0) % 2 == 0 else -4.0))
			pts.append(joint)
			if pts.size() % 3 == 1:
				var fork := joint + Vector2(-12,-15)
				m.line(joint,fork,3.0,Color(0.23,0.69,0.89,0.9))
				m.line(fork,fork+Vector2(-17,-4),1.5,Color(0.77,0.98,1.0,0.8))
			xx -= 30.0
		m.polyline(pts, 3.0, Color(0.7, 0.95, 1.0, 0.6 + 0.4 * blink))
	# Icicle columns: marked, then the icicle falls.
	for c in rig.icicles:
		var tt: float = c.t
		var cx: float = c.x
		var half := ICICLE_W * 0.5
		if tt > 0.0:
			m.draw_rect(Rect2(cx - half, TOP - 60.0, ICICLE_W, FLOOR - SPIKE_H * k - TOP + 50.0), Color(WARN, 0.1 + 0.08 * blink))
			for side in [-1.0, 1.0]:
				m.line(Vector2(cx + side * half, TOP - 60.0), Vector2(cx + side * half, FLOOR - SPIKE_H * k - 10.0), 2.0, Color(1.0, 0.4, 0.3, 0.45 + 0.4 * blink))
	# (The icicles themselves and the ice spikes are real 3D ice: mammoth_3d.gd.)
	# The frost lance's lane, marked down the crystal's line (arrows the way it will burst).
	if rig.phase == "lance_tell":
		var ly: float = rig.lance_y
		var lx: float = rig.lance_x
		var r5 := Rect2(LEFT - 40.0, ly - LANCE_HALF, lx - LEFT + 40.0, LANCE_HALF * 2.0)
		m.draw_rect(r5, Color(WARN, 0.14 + 0.1 * blink))
		m.line(r5.position, Vector2(r5.end.x, r5.position.y), 2.0, Color(1.0, 0.4, 0.3, 0.6 + 0.35 * blink))
		m.line(Vector2(r5.position.x, r5.end.y), r5.end, 2.0, Color(1.0, 0.4, 0.3, 0.6 + 0.35 * blink))
		var ax5 := lx - 60.0
		while ax5 > LEFT + 20.0:
			m.polyline(PackedVector2Array([Vector2(ax5 + 10, ly - 14), Vector2(ax5 - 6, ly), Vector2(ax5 + 10, ly + 14)]), 3.0, Color(1.0, 0.45, 0.3, 0.55 + 0.35 * blink))
			ax5 -= 110.0
	if rig.phase == "lance":
		var ly2: float = rig.lance_y
		m.line(Vector2(LEFT - 40.0, ly2), Vector2(rig.lance_x, ly2), 10.0, Color(0.92, 0.99, 1.0, 0.9 * rig.lance_t / LANCE_BEAM))
	# Its spray and quake also send frost down the crystal's line: marked while they wind up.
	if rig.phase == "spray_tell" or (rig.phase == "quake_tell"):
		var ly3: float = rig.lane_y
		var lx3: float = rig.core_point().x - 50.0
		var dd3 := lx3
		while dd3 > LEFT:
			m.line(Vector2(dd3, ly3), Vector2(dd3 - 18.0, ly3), 3.0, Color(1.0, 0.5, 0.35, 0.4 + 0.3 * blink))
			dd3 -= 40.0
	# The inhale's cone, marked before the blast.
	if rig.cone_on:
		var a2: Vector2 = rig.cone_from
		var d2: Vector2 = rig.cone_dir
		var o := d2.orthogonal()
		var far := a2 + d2 * CONE_LEN
		var half2 := tan(CONE_HALF) * CONE_LEN + 20.0
		m.poly(PackedVector2Array([a2 + o * 20.0, far + o * half2, far - o * half2, a2 - o * 20.0]), Color(WARN, 0.12 + 0.1 * blink))
		m.line(a2 + o * 20.0, far + o * half2, 2.0, Color(1.0, 0.4, 0.3, 0.7))
		m.line(a2 - o * 20.0, far - o * half2, 2.0, Color(1.0, 0.4, 0.3, 0.7))
	# STAMPEDE: the snow its herd kicks up, and each row's lane: marked (red, arrows the way they
	# will run, the snow rumbling at the right) before it comes, then its edges while it runs.
	for w in rig.powder:
		var f4: float = float(w.age) / float(w.life)
		m.soft(w.p, float(w.s) * (0.7 + 0.8 * f4), Color(0.94, 0.97, 1.0, 0.5 * (1.0 - f4)))
	for row in rig.herd:
		var lane: Vector3 = HERD_LANES[int(row.lane)]
		var top: float = lane.x - float(row.top)
		var bottom: float = lane.x + herd_bottom() * float(row.big)
		var tt2: float = row.t
		if tt2 < 0.0:
			m.draw_rect(Rect2(LEFT, top, RIGHT - LEFT, bottom - top), Color(WARN, 0.1 + 0.08 * blink))
			m.line(Vector2(LEFT, top), Vector2(RIGHT, top), 2.0, Color(1.0, 0.4, 0.3, 0.5 + 0.4 * blink))
			m.line(Vector2(LEFT, bottom), Vector2(RIGHT, bottom), 2.0, Color(1.0, 0.4, 0.3, 0.5 + 0.4 * blink))
			var yc := (top + bottom) * 0.5
			var hh := minf(24.0, (bottom - top) * 0.3)
			var ax := RIGHT - 60.0
			while ax > LEFT + 20.0:
				m.polyline(PackedVector2Array([Vector2(ax + 12, yc - hh), Vector2(ax - 10, yc), Vector2(ax + 12, yc + hh)]), 3.0, Color(1.0, 0.45, 0.3, 0.55 + 0.35 * blink))
				ax -= 110.0
			# The snow rumbling in at the right.
			# Hoofprints roll out of the incoming snowbank in the threatened row.
			for step_i in 4:
				var beat := fposmod(rig.clock*2.7 + step_i*0.25,1.0)
				var heel := Vector2(RIGHT-112.0*beat,yc+(8.0 if step_i%2==0 else -8.0))
				m.ellipse(heel,6.0,3.5,-0.32,Color(0.74,0.92,1,0.82*(1.0-beat)),Color(0.23,0.46,0.63,0.35*(1.0-beat)))
		else:
			var e := 0.3 + 0.15 * blink
			m.line(Vector2(LEFT, top), Vector2(RIGHT, top), 2.0, Color(1.0, 0.4, 0.3, e))
			m.line(Vector2(LEFT, bottom), Vector2(RIGHT, bottom), 2.0, Color(1.0, 0.4, 0.3, e))
	m.flush(n)

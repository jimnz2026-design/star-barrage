extends RefCounted
## COLOSSUS (World 11 boss): a giant walking war machine on the battlefields of Ferrum. It is
## rendered in real 3D (colossus_3d.gd) from this rig's state: an armoured hull on two legs, a
## shoulder cannon, missile pods on its back and a gatling arm.
##
## Entrance, "The ground shakes" (harmless): it strides in from the right, its visor booting up.
## Attacks (every one is marked or wound up first):
##   cannon:   its shoulder cannon swings onto you and a sight line locks on; then a heavy shot
##             blasts down the line. Twice in a row from sector 3, three times in sector 5
##             (the follow-up shots lock on faster).
##   missiles: its back pods open and a salvo climbs out of sight; reticles mark where each
##             missile will land, then they fall and burst. Two salvos from sector 3.
##   stomp (sector 2+): it raises a foot while the ground ahead glows; the stomp sends a shock
##             wave rolling along the ground (fly above it).
##   gatling (sector 3+): its arm spins up, then fires four bursts of tracer rounds at you (six
##             rounds a burst from sector 4, when every other burst leads the ship). From
##             sector 4 it also fires a burst during missile salvos.
##   leap (sector 5): it crouches and leaps off the top of the screen; a landing zone follows you
##             along the ground, locks, and it crashes down there, sending shock waves both ways.
## Weak points (sf89, Jim: "the core will be on its knees and the chest will remain closed ... The
## core will transfer to chest only when the knees are broken ... during super, both is closed"):
## its two glowing knee actuators take full damage, and every hit cracks the knee too. A broken
## knee drops it onto that knee: its chest hatch swings open to bare its reactor core, which takes
## full damage until it stands again (both knees are patched as it rises; the knees are shut while
## it is down). Its chest is shut the rest of the time. Knees are tough in proportion to its HP
## (KNEE_SHARE). During its super attack (and while it waits for its first) both are shut. The
## rest of it is armour that stops shots.
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const Quality = preload("res://scripts/quality.gd")

const LEFT := -640.0
const RIGHT := 640.0
const TOP := -270.0
const FLOOR := 252.0
const HOME_X := 390.0
const SCALES_K := [0.78, 0.82, 0.86, 0.9, 0.95]
## Model space (px at k = 1): x right, y up from the ground, z toward the viewer; it faces -x.
const HIP_Y := 250.0
const HIP_Z := 62.0
const THIGH := 138.0
const SHIN := 142.0
const ANKLE_Y := 24.0
const HULL_C := Vector3(10.0, 345.0, 0.0)
const CORE_M := Vector3(-102.0, 330.0, 0.0)
const VISOR_M := Vector3(-112.0, 396.0, 0.0)
const CANNON_PIVOT := Vector3(20.0, 430.0, 78.0)
const CANNON_LEN := 250.0
const GUN_PIVOT := Vector3(-10.0, 345.0, -102.0)
const GUN_LEN := 120.0
const POD_M := [Vector3(78.0, 452.0, 44.0), Vector3(78.0, 452.0, -44.0)]
const YAW := 0.42
const VIEW_TILT := 0.16
const KNEE_EXPOSE := 3.4
const WARN := Color(1.0, 0.3, 0.2)
const STRIDE := 96.0
const WAVE_H := 74.0
const WAVE_SPEED := 640.0
const BLAST_R := 72.0
const BEAM_W := 30.0

var stage := 1
var k := 1.0
var form := 0
var phase := "enter"
var ptime := 0.0
var timer := 0.0
var clock := 0.0
var events: Array = []
## Shots to fire this frame: {p, v} (entity-local).
var shots: Array = []
var fraction_left := 1.0
var ship := Vector2.ZERO
var ship_vel := Vector2.ZERO   # (smoothed; the gatling leads the ship from sector 4)
var attack_index := 0
var rng := RandomNumberGenerator.new()
var shellstorm := false
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its core has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0

## --- pose ---------------------------------------------------------------------------------
## Its ground point (entity-local; y is the ground) and how high it is off the ground.
var pos := Vector2(820.0, FLOOR)
var lift := 0.0
var crouch := 0.0
var sway := 0.0
var pitch := 0.0
## Feet: ground x (entity-local) and how high each is lifted; 0 is the near leg (z +).
var foot_x := PackedFloat32Array([0.0, 0.0])
var foot_up := PackedFloat32Array([0.0, 0.0])
var step_from := PackedFloat32Array([0.0, 0.0])
var step_to := PackedFloat32Array([0.0, 0.0])
var step_t := PackedFloat32Array([1.0, 1.0])
var walk_dir := -1.0
var kneel := 0.0
var kneel_leg := 0
var cannon_aim := 0.0
var cannon_goal := 0.0
var gun_aim := 0.0
var gun_spin := 0.0
var gun_rate := 0.0
var pods := 0.0
var hatch := 0.0
var recoil := 0.0
var heat := 0.0
var visor := 0.0
var basis := Basis.IDENTITY
## Knee armour: hit points, crack flash, and how long a broken knee keeps it down.
var knee_hp := PackedFloat32Array([4.0, 4.0])
var knee_max := 4.0
var knee_crack := PackedFloat32Array([0.0, 0.0])
var down := 0.0
var chip := 0.0
## --- attacks ------------------------------------------------------------------------------
var sight_on := false
var sight_dir := Vector2.LEFT
var beam_t := 0.0
var beam_dir := Vector2.LEFT
var beam_from := Vector2.ZERO
var shots_left := 0
var marks: Array = []
var rising: Array = []
var salvos := 0
var salvo_t := 0.0
var waves: Array = []
var stomp_band := false
var bursts := 0
var burst_t := 0.0
## Gatling bursts fired alongside another attack (during missile salvos from sector 4, and between
## the SHELLSTORM's waves); the barrels spin up first.
var side_bursts := 0
var side_t := 0.0
var zone_x := 0.0
var zone_locked := false
var smoke: Array = []
## (sf89, Jim: SHELLSTORM should "look like rocket launches") Rocket smoke trails ({p, age, life,
## s}), a flash at each pod as it fires, and how long a falling rocket is seen before it hits.
var trail: Array = []
var pod_flash := PackedFloat32Array([0.0, 0.0])
## (sf89) How lit its knee actuators are: they go dark like the rest of it while they are shut.
var knee_lit := 1.0
const ROCKET_FALL := 0.45
const ROCKET_DIR := Vector2(0.28, -1.0)
var danger_cache: Array = []
var mesh: FlatMesh = null
var glow_mesh: FlatMesh = null

func _init() -> void:
	rng.seed = 1111

## Knee toughness as a share of its HP: a knee takes a few seconds of focused fire, so it gets to
## attack between knee breaks.
const KNEE_SHARE := 0.36
func set_knees(boss_hp: int) -> void:
	knee_max = maxf(6.0, boss_hp * KNEE_SHARE)
	knee_hp = PackedFloat32Array([knee_max, knee_max])

func configure(sector: int) -> void:
	stage = clampi(sector, 1, 5)
	k = SCALES_K[stage - 1]
	form = 1 if stage >= 5 else 0
	knee_max = 3.0 + stage
	knee_hp = PackedFloat32Array([knee_max, knee_max])
	pos = Vector2(820.0, FLOOR)
	foot_x = PackedFloat32Array([pos.x - 30.0 * k, pos.x + 40.0 * k])
	step_to = foot_x.duplicate()
	step_from = foot_x.duplicate()
	update_pose(0.0)

## Poses it in plain view (for warming up its 3D view before the fight).
func pose_in_view() -> void:
	pos.x = HOME_X
	foot_x = PackedFloat32Array([pos.x - 30.0 * k, pos.x + 40.0 * k])
	step_to = foot_x.duplicate()
	hatch = 1.0
	pods = 1.0
	heat = 1.0
	begin("idle")
	update_pose(0.0)
	marks.append({"p": Vector2(-300, 0), "t": 0.5, "r": BLAST_R})

## --- geometry -----------------------------------------------------------------------------
## A model point (see HIP_Y) as an entity-local 2D point.
func point(m: Vector3) -> Vector2:
	var w := basis * m
	return Vector2(pos.x, pos.y - lift) + Vector2(w.x, -w.y)

## How far the hull has dropped (crouching, kneeling) and swayed: added to hull points.
func hull_drop() -> Vector3:
	return Vector3(sway * 6.0, -(crouch * 70.0 + kneel * 92.0), 0.0)

## A point on the hull (model space, standing) as an entity-local 2D point.
func hull_point(m: Vector3) -> Vector2:
	return point(m + hull_drop())

func hip_m(leg: int) -> Vector3:
	var z := HIP_Z if leg == 0 else -HIP_Z
	return Vector3(8.0 + sway * 6.0, HIP_Y - crouch * 70.0 - kneel * 92.0, z)

## The ankle of a leg in model space (from its foot's ground x).
func ankle_m(leg: int) -> Vector3:
	var z := HIP_Z if leg == 0 else -HIP_Z
	var x := (foot_x[leg] - pos.x) / k
	var y := ANKLE_Y + foot_up[leg] - (lift / k)
	# While it is airborne its feet hang under it.
	if lift > 1.0:
		x = -10.0 + 30.0 * leg
		y = ANKLE_Y + 30.0
	return Vector3(x, y, z)

## The knee (two-bone IK; the knee bends forward, toward the ship).
func knee_m(leg: int) -> Vector3:
	var h := hip_m(leg)
	var a := ankle_m(leg)
	var d := Vector2(a.x - h.x, a.y - h.y)
	var dist := clampf(d.length(), 10.0, THIGH + SHIN - 0.5)
	var dir := d.normalized()
	var along := (THIGH * THIGH - SHIN * SHIN + dist * dist) / (2.0 * dist)
	var up := sqrt(maxf(THIGH * THIGH - along * along, 0.0))
	# The knee sits to the front (-x) of the hip-to-ankle line.
	var side := Vector2(dir.y, -dir.x)
	if side.x > 0.0: side = -side
	var k2 := Vector2(h.x, h.y) + dir * along + side * up
	return Vector3(k2.x, k2.y, h.z)

func knee_point(leg: int) -> Vector2:
	var km := knee_m(leg)
	return point(km + Vector3(-16.0, 0.0, 0.0))

func muzzle() -> Vector2:
	return hull_point(CANNON_PIVOT + Vector3(-cos(cannon_aim), sin(cannon_aim), 0.0) * (CANNON_LEN - recoil * 30.0))

func gun_muzzle() -> Vector2:
	return hull_point(GUN_PIVOT + Vector3(-cos(gun_aim), sin(gun_aim), 0.0) * (GUN_LEN + 20.0))

func core_point() -> Vector2:
	return hull_point(CORE_M)

## --- state for the game ---------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

func airborne() -> bool:
	return lift > 200.0

## In its leap, from the crouch to the landing.
func leaping() -> bool:
	return phase.begins_with("leap") or lift > 0.0

func core_open() -> bool:
	# (Open from the moment it drops, as its hatch swings wide: no gap between knees and chest.)
	return active() and phase == "down" and not super_on and not shellstorm

## Are its knees its weak points now? Whenever it is not down on a broken knee, outside its super
## attack (in a leap they can be hit but not broken).
func knees_open() -> bool:
	return active() and phase != "down" and not super_on and not shellstorm

const KNEE_R := 26.0

## Its weak points' shapes (for the glow and cover layers): the chest core while it is down, else
## the unbroken knees.
func weak_shapes() -> Array:
	if phase == "down": return [[core_point(), weak_radius()]]
	var out := []
	for leg in range(2):
		if knee_hp[leg] > 0.0: out.append([knee_point(leg), KNEE_R * k])
	return out

func weak_radius() -> float:
	return 30.0 * k

## What to aim at: the bare core, else the nearer knee (by height to the ship), else the hull.
func weak_point() -> Vector2:
	if core_open(): return core_point()
	var a := knee_point(0)
	var b := knee_point(1)
	if knee_hp[1] <= 0.0: return a
	if knee_hp[0] <= 0.0: return b
	return a if a.distance_squared_to(ship) <= b.distance_squared_to(ship) else b

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if core_open():
		var c := core_point()
		return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()
	if not knees_open(): return false
	for leg in range(2):
		if knee_hp[leg] <= 0.0: continue
		var kc := knee_point(leg)
		if Geometry2D.get_closest_point_to_segment(kc, from, to).distance_to(kc) < KNEE_R * k: return true
	return false

## A hit on a knee (it has taken full damage already): it cracks, and a broken knee drops it.
## 1 cracked, 2 broken, 0 no knee.
func knee_strike(from: Vector2, to: Vector2, damage: float) -> int:
	if not knees_open() or leaping(): return 0
	for leg in range(2):
		if knee_hp[leg] <= 0.0: continue
		var c := knee_point(leg)
		if Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < KNEE_R * k:
			knee_hp[leg] = knee_hp[leg] - damage
			knee_crack[leg] = 0.14
			if knee_hp[leg] <= 0.0:
				knee_hp[leg] = 0.0
				events.append("knee:%d" % leg)
				go_down(leg)
				return 2
			return 1
	return 0

## A player shot that missed its weak points: 3 stopped by armour, 0 miss.
func shoot(from: Vector2, to: Vector2, _damage: float) -> int:
	if not active() or airborne(): return 0
	for v: Vector3 in danger_cache:
		var p := Vector2(v.x, v.y)
		if Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) < v.z: return 3
	return 0

func hit() -> void:
	hurt = 0.25

## Does anything of its hurt at p (the ship, padded)?
func hurts(p: Vector2, pad: float) -> bool:
	if active() and not airborne():
		for v: Vector3 in danger_cache:
			if p.distance_to(Vector2(v.x, v.y)) < v.z + pad: return true
	if beam_t > 0.0:
		var far := beam_from + beam_dir * 1800.0
		if Geometry2D.get_closest_point_to_segment(p, beam_from, far).distance_to(p) < BEAM_W * k + pad: return true
	for m in marks:
		if float(m.t) <= 0.0 and float(m.t) > -0.22 and p.distance_to(m.p) < float(m.r) + pad: return true
	for w in waves:
		if p.y > FLOOR - WAVE_H * k - pad and absf(p.x - float(w.x)) < 34.0 + pad: return true
	return false

## How dangerous a spot is over the next moments (for the autopilot).
func threat(c: Vector2) -> float:
	var d := 0.0
	if not airborne():
		for v: Vector3 in danger_cache:
			var gap := c.distance_to(Vector2(v.x, v.y))
			var r := v.z + 55.0
			if gap < r: d += (r - gap) / r * 4.0
	if sight_on or beam_t > 0.0:
		var from := muzzle() if sight_on else beam_from
		var dir := sight_dir if sight_on else beam_dir
		var off := Geometry2D.get_closest_point_to_segment(c, from, from + dir * 1800.0).distance_to(c)
		var band := BEAM_W * k + 70.0
		if off < band: d += (band - off) / band * 6.0
	for m in marks:
		if float(m.t) > -0.22:
			var gap2 := c.distance_to(m.p)
			var r2 := float(m.r) + 60.0
			if gap2 < r2: d += (r2 - gap2) / r2 * 5.0
	if stomp_band or not waves.is_empty():
		var top := FLOOR - WAVE_H * k - 60.0
		if c.y > top: d += (c.y - top) / 60.0 * 3.0
	if phase in ["leap_track", "leap_fall", "leap_up"]:
		var off2 := absf(c.x - zone_x)
		var half := 170.0 * k
		if off2 < half and c.y > FLOOR - 460.0 * k: d += (half - off2) / half * 6.0
	return d

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.85 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.5, 1.2 - 0.12 * stage) * pace()

func next_attack() -> String:
	var order: Array = ["cannon", "missiles"]
	match stage:
		2: order = ["cannon", "stomp", "missiles"]
		3: order = ["missiles", "cannon", "gatling", "stomp"]
		4: order = ["cannon", "gatling", "missiles", "stomp"]
		5: order = ["leap", "cannon", "missiles", "gatling", "stomp", "cannon"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func begin(next: String) -> void:
	phase = next
	ptime = 0.0

## A broken knee: it drops onto that knee and its hatch opens.
func go_down(leg: int) -> void:
	kneel_leg = leg
	side_bursts = 0
	sight_on = false
	stomp_band = false
	bursts = 0
	gun_rate = 0.0
	down = KNEE_EXPOSE
	begin("down")

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a leap under way.
func cut_short() -> void:
	match phase:
		"cannon_tell", "cannon_fire", "gatling_tell", "gatling", "missiles", "leap_crouch":
			shots_left = 0
			bursts = 0
			salvos = 0
			side_bursts = 0
			end_attack()
		"stomp_tell":
			# The foot comes down without a shock wave.
			stomp_band = false
			begin("stomp")
		"down":
			down = 0.0

func step(delta: float, fraction: float, ship_local: Vector2) -> void:
	clock += delta
	ptime += delta
	timer += delta
	events.clear()
	shots.clear()
	fraction_left = fraction
	if delta > 0.0: ship_vel = ship_vel.lerp((ship_local - ship) / delta, minf(1.0, delta * 6.0))
	ship = ship_local
	hurt = maxf(0.0, hurt - delta)
	for leg in range(2): knee_crack[leg] = maxf(0.0, knee_crack[leg] - delta)
	var g_crouch := 0.0
	var g_pods := 0.0
	var g_hatch := 0.0
	var g_kneel := 0.0
	var g_pitch := 0.0
	var track := true
	match phase:
		"enter":
			visor = move_toward(visor, 1.0 if pos.x < HOME_X + 60.0 else 0.2, delta * 1.5)
			walk_to(HOME_X, 210.0, delta)
			if absf(pos.x - HOME_X) < 1.0 and step_t[0] >= 1.0 and step_t[1] >= 1.0:
				events.append("boot")
				begin("idle")
				timer = -idle_time()
		"idle":
			var drift := HOME_X + sin(clock * 0.35) * 45.0
			walk_to(drift, 55.0, delta)
			if timer >= 0.0 and not shellstorm: start(next_attack())
		"cannon_tell":
			walk_settle(delta)
			g_crouch = 0.15
			# (Follow-up shots lock on faster.)
			var tell := 1.0 * pace() * (1.0 if shots_left == (3 if stage >= 5 else (2 if stage >= 3 else 1)) else 0.72)
			sight_on = true
			if ptime < tell - 0.3:
				sight_dir = aim_dir(muzzle(), ship)
			cannon_goal = cannon_angle_for(sight_dir)
			track = false
			if ptime >= tell:
				sight_on = false
				beam_from = muzzle()
				beam_dir = sight_dir
				beam_t = 0.22
				recoil = 1.0
				heat = 1.0
				events.append("fire")
				shots_left -= 1
				begin("cannon_fire")
		"cannon_fire":
			walk_settle(delta)
			track = false
			if ptime >= 0.45:
				if shots_left > 0: begin("cannon_tell")
				else: end_attack()
		"missiles":
			walk_settle(delta)
			g_pods = 1.0
			if ptime >= 0.5 * pace() and salvo_t <= 0.0 and salvos > 0:
				launch_salvo()
				salvos -= 1
				salvo_t = 0.7
				if stage >= 4 and salvos == 0:
					side_bursts = 1
					side_t = 0.5
			salvo_t -= delta
			if salvos == 0 and marks.is_empty() and ptime > 1.0: end_attack()
		"stomp_tell":
			# It raises its near foot high while the ground ahead glows.
			stomp_band = true
			foot_up[0] = move_toward(foot_up[0], 95.0, delta * 260.0)
			foot_x[0] = move_toward(foot_x[0], pos.x - 70.0 * k, delta * 180.0)
			g_crouch = 0.1
			g_pitch = -0.05
			if ptime >= 0.8 * pace():
				begin("stomp")
		"stomp":
			foot_up[0] = move_toward(foot_up[0], 0.0, delta * 900.0)
			g_crouch = 0.35
			if foot_up[0] <= 0.0 and stomp_band:
				stomp_band = false
				waves.append({"x": foot_x[0] - 40.0 * k, "dir": -1.0, "age": 0.0})
				events.append("stomp")
				if stage >= 4:
					for j in range(3):
						shots.append({"p": Vector2(foot_x[0] - 30.0, FLOOR - 20.0), "v": Vector2(-160.0 - 90.0 * j, -520.0 - 60.0 * j), "kind": "debris"})
			if ptime >= 0.7: end_attack()
		"gatling_tell":
			walk_settle(delta)
			gun_rate = move_toward(gun_rate, 30.0, delta * 50.0)
			if ptime >= 0.6 * pace():
				bursts = 4
				burst_t = 0.0
				begin("gatling")
		"gatling":
			walk_settle(delta)
			gun_rate = 30.0
			burst_t -= delta
			if bursts > 0 and burst_t <= 0.0:
				fire_burst()
				bursts -= 1
				burst_t = 0.34
			if bursts == 0 and burst_t <= 0.0: end_attack()
		"leap_crouch":
			g_crouch = 1.0
			if ptime >= 0.5 * pace():
				events.append("leap")
				begin("leap_up")
		"leap_up":
			lift += delta * 2000.0
			g_crouch = 0.0
			zone_x = clampf(ship.x, LEFT + 150.0, RIGHT - 120.0)
			if lift >= 1000.0:
				zone_locked = false
				begin("leap_track")
		"leap_track":
			# The landing zone follows the ship along the ground, then locks.
			var tell := 1.25 * pace()
			if ptime < tell - 0.45:
				zone_x = move_toward(zone_x, clampf(ship.x, LEFT + 150.0, RIGHT - 120.0), delta * 520.0)
			else:
				zone_locked = true
			if ptime >= tell:
				pos.x = zone_x
				foot_x[0] = pos.x - 30.0 * k
				foot_x[1] = pos.x + 40.0 * k
				step_to = foot_x.duplicate()
				begin("leap_fall")
		"leap_fall":
			lift = maxf(0.0, lift - delta * 3400.0)
			if lift <= 0.0:
				events.append("land")
				waves.append({"x": pos.x - 90.0 * k, "dir": -1.0, "age": 0.0})
				waves.append({"x": pos.x + 90.0 * k, "dir": 1.0, "age": 0.0})
				crouch = 0.8
				begin("leap_land")
		"leap_land":
			g_crouch = 0.4 if ptime < 0.4 else 0.0
			if ptime >= 0.5: begin("walk_home")
		"walk_home":
			walk_to(HOME_X, 380.0, delta)
			if absf(pos.x - HOME_X) < 2.0 and step_t[0] >= 1.0 and step_t[1] >= 1.0: end_attack()
		"down":
			# Down on one knee, its hatch open: its core is bare.
			g_kneel = 1.0
			g_hatch = 1.0
			g_pitch = 0.12
			down -= delta
			if down <= 0.0:
				# Its crews patch both knees while it is down.
				knee_hp = PackedFloat32Array([knee_max, knee_max])
				begin("rise")
		"rise":
			g_hatch = 0.0
			if ptime >= 0.5: end_attack()
		"recover":
			walk_settle(delta)
			if ptime >= 0.4:
				begin("idle")
				timer = -idle_time()
	# (Never left in the air: out of a leap, it settles back onto the ground.)
	if lift > 0.0 and phase not in ["leap_up", "leap_track", "leap_fall"]: lift = maxf(0.0, lift - delta * 3400.0)
	if side_bursts > 0 and phase not in ["down", "rise"] and not airborne():
		gun_rate = maxf(gun_rate, 30.0 * clampf(1.0 - side_t / 0.5, 0.0, 1.0))
		side_t -= delta
		if side_t <= 0.0:
			fire_burst()
			side_bursts -= 1
			side_t = 0.45
	# Missiles climbing out, marks counting down, shock waves rolling.
	for i in range(rising.size() - 1, -1, -1):
		var r: Dictionary = rising[i]
		# (A ripple of launches: each waits its turn in its pod, then fires.)
		if float(r.get("delay", 0.0)) > 0.0:
			r.delay = float(r.delay) - delta
			if float(r.delay) > 0.0: continue
			var pod: int = int(r.get("pod", 0))
			r.p = hull_point(POD_M[pod] as Vector3)
			pod_flash[pod] = 1.0
			for j in range(3): add_trail(r.p, 1.6)
		r.age = float(r.age) + delta
		if r.has("to"):
			# (SHELLSTORM) Out of the pod upward, then curving over toward its exit, speeding up.
			r.speed = float(r.speed) + 1500.0 * delta
			if r.has("mid") and ((r.mid as Vector2) - (r.p as Vector2)).length() < 70.0: r.erase("mid")
			var goal: Vector2 = r.mid if r.has("mid") else r.to
			var want: Vector2 = (goal - (r.p as Vector2)).normalized()
			var lift := clampf(1.0 - float(r.age) / 0.18, 0.0, 1.0)
			var dir: Vector2 = want.lerp(Vector2.UP, lift).normalized()
			r.v = dir * float(r.speed)
		else:
			r.v = (r.v as Vector2) + Vector2(0.0, -900.0 * delta)
		r.p = (r.p as Vector2) + (r.v as Vector2) * delta
		add_trail(r.p, 1.0)
		if (r.p as Vector2).y < TOP - 120.0 or (r.p as Vector2).x < LEFT - 120.0: rising.remove_at(i)
	# Rockets coming down onto their marks trail smoke too.
	for mk in marks:
		var tt: float = mk.t
		if tt > 0.0 and tt < ROCKET_FALL: add_trail(falling_rocket(mk), 0.8)
	for f in range(2): pod_flash[f] = maxf(0.0, pod_flash[f] - delta * 6.0)
	for i in range(trail.size() - 1, -1, -1):
		var s2: Dictionary = trail[i]
		s2.age = float(s2.age) + delta
		if float(s2.age) >= float(s2.life): trail.remove_at(i)
	for i in range(marks.size() - 1, -1, -1):
		var m: Dictionary = marks[i]
		var before := float(m.t)
		m.t = before - delta
		if before > 0.0 and float(m.t) <= 0.0: events.append("blast:%d:%d" % [int(m.p.x), int(m.p.y)])
		if float(m.t) < -0.5: marks.remove_at(i)
	for i in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[i]
		w.age = float(w.age) + delta
		w.x = float(w.x) + float(w.dir) * WAVE_SPEED * delta
		if float(w.x) < LEFT - 80.0 or float(w.x) > RIGHT + 80.0: waves.remove_at(i)
	beam_t = maxf(0.0, beam_t - delta)
	# The cannon idly tracks the ship.
	if track: cannon_goal = cannon_angle_for(aim_dir(muzzle(), ship))
	cannon_aim = lerp_angle(cannon_aim, cannon_goal, minf(1.0, delta * 6.0))
	gun_aim = lerp_angle(gun_aim, gun_angle_for(aim_dir(gun_muzzle(), ship)), minf(1.0, delta * 5.0))
	if phase not in ["gatling", "gatling_tell"] and side_bursts == 0: gun_rate = move_toward(gun_rate, 0.0, delta * 20.0)
	gun_spin += gun_rate * delta
	recoil = move_toward(recoil, 0.0, delta * 3.0)
	heat = move_toward(heat, 0.0, delta * 0.6)
	if phase != "enter": visor = move_toward(visor, 1.0, delta * 2.0)
	knee_lit = move_toward(knee_lit, 1.0 if knees_open() else 0.0, delta * 4.0)
	pods = move_toward(pods, 1.0 if shellstorm else (g_pods if salvos > 0 or phase == "missiles" else 0.0), delta * 3.0)
	# Its chest hatch stands open all fight. While it cannot be hurt (its super attack) its core
	# turns to grey stone instead (sf68; the hatch used to close).
	stone = move_toward(stone, 1.0 if (super_on or shellstorm) else 0.0, delta * 3.0)
	# (sf89) Its chest hatch opens only while it is down on a broken knee.
	hatch = move_toward(hatch, g_hatch, delta * (4.0 if g_hatch > hatch else 3.0))
	kneel = move_toward(kneel, g_kneel, delta * 4.0)
	crouch = move_toward(crouch, g_crouch, delta * 4.0)
	pitch = move_toward(pitch, g_pitch, delta * 1.5)
	update_pose(delta)

func end_attack() -> void:
	sight_on = false
	stomp_band = false
	begin("recover")

func start(kind: String) -> void:
	match kind:
		"cannon":
			shots_left = 3 if stage >= 5 else (2 if stage >= 3 else 1)
			begin("cannon_tell")
		"missiles":
			salvos = 2 if stage >= 3 else 1
			salvo_t = 0.0
			begin("missiles")
		"stomp":
			begin("stomp_tell")
		"gatling":
			begin("gatling_tell")
		"leap":
			begin("leap_crouch")

func aim_dir(from: Vector2, to: Vector2) -> Vector2:
	var d := (to - from).normalized()
	# The cannon cannot swing behind itself.
	if d.x > -0.3: d = Vector2(-0.3, signf(d.y) * 0.954)
	return d

## The cannon's elevation (model xy-plane; 0 points straight ahead, +up) for a screen direction.
func cannon_angle_for(d: Vector2) -> float:
	return clampf(atan2(-d.y, -d.x), -0.9, 0.9)

func gun_angle_for(d: Vector2) -> float:
	return clampf(atan2(-d.y, -d.x), -1.0, 0.8)

func launch_salvo() -> void:
	var n := 5 + stage / 2
	events.append("launch")
	var spots: Array = [ship]
	var tries := 0
	while spots.size() < n and tries < 60:
		tries += 1
		var p := ship + Vector2(rng.randf_range(-260.0, 260.0), rng.randf_range(-190.0, 190.0))
		p.x = clampf(p.x, LEFT + 40.0, pos.x - 200.0)
		p.y = clampf(p.y, TOP + 30.0, FLOOR - 20.0)
		var ok := true
		for q in spots:
			if (q as Vector2).distance_to(p) < 120.0: ok = false
		if ok: spots.append(p)
	for i in range(spots.size()):
		marks.append({"p": spots[i], "t": 1.05 + 0.08 * i, "r": BLAST_R * k})
	for pod in POD_M:
		for j in range(3):
			var from := hull_point(pod as Vector3)
			rising.append({"p": from, "v": Vector2(rng.randf_range(-60.0, 60.0), -380.0 - 60.0 * j), "age": 0.0})

func fire_burst() -> void:
	var from := gun_muzzle()
	var speed := 400.0 + 12.0 * stage
	var at := ship
	# From sector 4 every other burst leads the ship.
	if stage >= 4 and bursts % 2 == 1:
		at += ship_vel * clampf(from.distance_to(ship) / speed, 0.0, 1.2)
	var aim := (at - from).normalized()
	var n := 6 if stage >= 4 else 5
	for j in range(n):
		var a := (j - (n - 1) * 0.5) * 0.11 + rng.randf_range(-0.03, 0.03)
		shots.append({"p": from, "v": aim.rotated(a) * speed, "kind": "tracer"})
	events.append("burst")

## A puff of rocket smoke (thinner on LOW, capped).
func add_trail(at: Vector2, size: float) -> void:
	if trail.size() >= (90 if Quality.low else 220): return
	if Quality.low and rng.randf() < 0.5: return
	trail.append({"p": at + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)), "age": 0.0, "life": rng.randf_range(0.5, 0.9), "s": rng.randf_range(6.0, 9.0) * size})

## Where a mark's rocket is as it comes down (it is seen for its last ROCKET_FALL s).
func falling_rocket(mk: Dictionary) -> Vector2:
	return (mk.p as Vector2) + ROCKET_DIR.normalized() * (float(mk.t) / ROCKET_FALL) * 900.0

## Its super attack (SHELLSTORM): a wave of missile marks across the screen with a gap in it.
func shell_wave(gap_row: int) -> void:
	events.append("launch")
	# A burst of tracers chases the ship into the gap.
	side_bursts += 1
	side_t = 0.55
	for col in range(8):
		var x := LEFT + 80.0 + col * 118.0
		if x > pos.x - 180.0: continue
		for row in range(4):
			if row == gap_row: continue
			var y := TOP + 60.0 + row * 140.0
			marks.append({"p": Vector2(x + (row % 2) * 50.0, y), "t": 0.95 + col * 0.04, "r": BLAST_R * k})
	# A rocket barrage: one rocket for every mark, rippling out of its two back pods in turn, each
	# climbing off the top of the screen on a trail of smoke (they come down on the marks).
	# Each flies out over the field toward where its own rocket will come down from (soonest
	# first), so the sky fills with a fan of trails.
	var fresh: Array = marks.filter(func(mk): return float(mk.t) > 0.9)
	fresh.sort_custom(func(a, b): return float(a.t) < float(b.t))
	for j in range(fresh.size()):
		var mk: Dictionary = fresh[j]
		var exit: Vector2 = (mk.p as Vector2) + ROCKET_DIR.normalized() * ((mk.p as Vector2).y - TOP + 140.0) / absf(ROCKET_DIR.normalized().y)
		# (Over a high point in view first, so its flight shows across the sky.)
		var mid := Vector2(lerpf(pos.x - 120.0, exit.x, 0.55), TOP + rng.randf_range(15.0, 70.0))
		rising.append({"p": Vector2.ZERO, "mid": mid, "to": exit, "speed": 360.0, "v": Vector2(0, -1), "age": 0.0, "delay": 0.02 + j * 0.022, "pod": j % 2})

## --- walking ------------------------------------------------------------------------------
## Walks its ground point toward x; feet step in turn so they are never both off the ground.
func walk_to(x: float, speed: float, delta: float) -> void:
	var before := pos.x
	pos.x = move_toward(pos.x, x, speed * delta)
	if absf(pos.x - before) > 0.01: walk_dir = signf(pos.x - before)
	feet(delta, speed)

func walk_settle(delta: float) -> void:
	feet(delta, 120.0)

func feet(delta: float, speed: float) -> void:
	for leg in range(2):
		if step_t[leg] < 1.0:
			step_t[leg] = minf(1.0, step_t[leg] + delta * maxf(2.2, speed / (STRIDE * k) * 1.6))
			var t: float = step_t[leg]
			foot_x[leg] = lerpf(step_from[leg], step_to[leg], t * t * (3.0 - 2.0 * t))
			foot_up[leg] = sin(t * PI) * 34.0
			if t >= 1.0:
				foot_up[leg] = 0.0
				events.append("step")
	# A foot steps when it trails too far from where it should stand (and the other is planted).
	for leg in range(2):
		var other := 1 - leg
		if step_t[leg] < 1.0 or step_t[other] < 1.0: continue
		var rest := pos.x + (-30.0 if leg == 0 else 40.0) * k
		if absf(foot_x[leg] - rest) > STRIDE * 0.5 * k:
			step_from[leg] = foot_x[leg]
			step_to[leg] = rest + walk_dir * STRIDE * 0.35 * k
			step_t[leg] = 0.0
			break

## --- the pose -----------------------------------------------------------------------------
func update_pose(delta: float) -> void:
	# Its hull sways over the planted foot as it walks.
	var moving := step_t[0] < 1.0 or step_t[1] < 1.0
	sway = move_toward(sway, (sin(clock * 5.0) if moving else 0.0), delta * 3.0)
	var hs := k
	basis = (Basis(Vector3(1, 0, 0), VIEW_TILT) * Basis(Vector3(0, 1, 0), YAW) * Basis(Vector3(0, 0, 1), -pitch)).scaled(Vector3(hs, hs, hs))
	rebuild_danger()
	update_smoke(delta)

func rebuild_danger() -> void:
	danger_cache.clear()
	if airborne(): return
	for m in [HULL_C + Vector3(-50, 0, 0), HULL_C + Vector3(50, 10, 0), HULL_C + Vector3(-80, 50, 0), Vector3(20, 250.0, 0)]:
		var p := hull_point(m)
		danger_cache.append(Vector3(p.x, p.y, 62.0 * k))
	for leg in range(2):
		var h := hip_m(leg)
		var kn := knee_m(leg)
		var an := ankle_m(leg)
		for m in [(h + kn) * 0.5, (kn + an) * 0.5, an + Vector3(-20, -10, 0)]:
			var p2 := point(m)
			danger_cache.append(Vector3(p2.x, p2.y, 30.0 * k))
	# The cannon barrel.
	for f in [0.3, 0.65, 1.0]:
		var c := hull_point(CANNON_PIVOT + Vector3(-cos(cannon_aim), sin(cannon_aim), 0.0) * CANNON_LEN * f)
		danger_cache.append(Vector3(c.x, c.y, 18.0 * k))
	var g := gun_muzzle()
	danger_cache.append(Vector3(g.x, g.y, 24.0 * k))

func update_smoke(delta: float) -> void:
	for i in range(smoke.size() - 1, -1, -1):
		var s: Dictionary = smoke[i]
		s.age = float(s.age) + delta
		s.p = (s.p as Vector2) + (s.v as Vector2) * delta
		if float(s.age) >= float(s.life): smoke.remove_at(i)
	if smoke.size() < 40 and not airborne() and rng.randf() < 0.35 + 0.4 * heat:
		# From its exhaust stacks (and its hot barrel after a shot).
		var from := hull_point(Vector3(120.0, 485.0, 22.0 * (1.0 if rng.randf() < 0.5 else -1.0)))
		smoke.append({"p": from, "v": Vector2(rng.randf_range(20.0, 50.0), rng.randf_range(-70.0, -40.0)), "age": 0.0, "life": rng.randf_range(0.9, 1.6), "s": rng.randf_range(8.0, 14.0)})
		if Quality.drop(): smoke.pop_back()

## --- drawing (2D, around the 3D machine) ------------------------------------------------------
## Under it (on the entity): the final form's aura, the landing zone's shadow.
static func draw(n: Node2D, rig: RefCounted, _flash_t: float) -> void:
	if rig.stage >= 5 and not rig.airborne():
		Evolution.aura(n, rig.hull_point(Vector3(0, 300, 0)), 300.0 * rig.k, Color(1.0, 0.4, 0.25), rig.clock, Evolution.sprout(n.evolve_age))

## Additive layer over it: muzzle flash and beam, missile flames and blasts, its glowing core and
## knees, the shock waves.
static func draw_glow(n: Node2D, rig: RefCounted) -> void:
	if rig.glow_mesh == null: rig.glow_mesh = FlatMesh.new()
	var m: FlatMesh = rig.glow_mesh
	var k: float = rig.k
	var t: float = rig.clock
	if rig.beam_t > 0.0:
		var f: float = rig.beam_t / 0.22
		var a: Vector2 = rig.beam_from
		var b: Vector2 = a + rig.beam_dir * 1800.0
		m.line(a, b, BEAM_W * 2.2 * k, Color(1.0, 0.55, 0.2, 0.35 * f))
		m.line(a, b, BEAM_W * k, Color(1.0, 0.85, 0.5, 0.7 * f))
		m.line(a, b, BEAM_W * 0.35 * k, Color(1.0, 1.0, 0.9, f))
		m.glow(a, 70.0 * k, Color(1.0, 0.8, 0.4, f))
	if rig.recoil > 0.3:
		m.glow(rig.muzzle(), 50.0 * k * rig.recoil, Color(1.0, 0.7, 0.3, rig.recoil))
	if rig.heat > 0.05:
		m.glow(rig.muzzle(), 26.0 * k, Color(1.0, 0.4, 0.15, 0.5 * rig.heat))
	# Rocket flames: climbing out of the pods, and coming down onto the marks.
	for f in range(2):
		if rig.pod_flash[f] > 0.0: m.glow(rig.hull_point(POD_M[f] as Vector3), 34.0 * k, Color(1.0, 0.75, 0.35, rig.pod_flash[f]))
	for r in rig.rising:
		if float(r.get("delay", 0.0)) > 0.0: continue
		var p: Vector2 = r.p
		var back: Vector2 = -(r.v as Vector2).normalized()
		m.glow(p + back * 12.0, 15.0, Color(1.0, 0.6, 0.2, 0.75))
		m.line(p + back * 8.0, p + back * 30.0, 4.0, Color(1.0, 0.85, 0.45, 0.55))
	for mk in rig.marks:
		var tt: float = mk.t
		var p2: Vector2 = mk.p
		var r2: float = mk.r
		if tt > 0.0 and tt < ROCKET_FALL:
			var head: Vector2 = rig.falling_rocket(mk)
			var up: Vector2 = ROCKET_DIR.normalized()
			m.glow(head + up * 14.0, 16.0, Color(1.0, 0.6, 0.2, 0.8))
			m.line(head + up * 10.0, head + up * 34.0, 4.0, Color(1.0, 0.85, 0.45, 0.6))
		elif tt <= 0.0:
			var f2 := clampf(-tt / 0.5, 0.0, 1.0)
			m.glow(p2, r2 * (0.6 + 0.8 * f2), Color(1.0, 0.55, 0.2, 0.9 * (1.0 - f2)))
			m.glow(p2, r2 * (0.3 + 0.4 * f2), Color(1.0, 0.95, 0.7, 1.0 - f2))
	for w in rig.waves:
		var x: float = w.x
		var fade := clampf(1.0 - float(w.age) / 2.0, 0.3, 1.0)
		for j in range(4):
			m.glow(Vector2(x - float(w.dir) * j * 16.0, FLOOR - 12.0 - j * 10.0), (46.0 - j * 7.0) * k, Color(1.0, 0.6 - j * 0.08, 0.25, 0.5 * fade))
	if rig.hatch > 0.2:
		var beat := 0.8 + 0.2 * sin(t * 9.0)
		var lit: float = rig.hatch * (1.0 - rig.stone)
		m.glow(rig.core_point(), 60.0 * k * beat * rig.hatch, Color(0.4, 0.9, 1.0, 0.55 * lit) if rig.form == 0 else Color(1.0, 0.45, 0.3, 0.55 * lit))
	if not rig.airborne():
		for leg in range(2):
			if rig.knee_hp[leg] <= 0.0: continue
			var dmg: float = 1.0 - rig.knee_hp[leg] / rig.knee_max
			if rig.knee_lit <= 0.01: continue
			var col := Color(1.0, 0.75 - 0.4 * dmg, 0.25, (0.35 + 0.35 * dmg + 0.4 * rig.knee_crack[leg] / 0.14) * rig.knee_lit)
			m.glow(rig.knee_point(leg), (20.0 + 8.0 * sin(t * 6.0 + leg)) * k, col)
	m.flush(n)

## A rocket, nose along `dir`.
static func rocket(m: FlatMesh, p: Vector2, dir: Vector2) -> void:
	var side := dir.orthogonal() * 4.2
	var nose := p + dir * 12.0
	var tail := p - dir * 12.0
	m.quad(tail + side, nose + side, nose - side, tail - side, Color(0.32, 0.33, 0.35))
	m.tri(nose + side, nose + dir * 6.0, nose - side, Color(0.85, 0.22, 0.18))
	m.tri(tail + side, tail + side * 2.0 - dir * 3.0, tail, Color(0.22, 0.23, 0.25))
	m.tri(tail - side, tail - side * 2.0 - dir * 3.0, tail, Color(0.22, 0.23, 0.25))

## Normal layer over it: its smoke, and the warnings.
static func draw_top(n: Node2D, rig: RefCounted) -> void:
	if rig.mesh == null: rig.mesh = FlatMesh.new()
	var m: FlatMesh = rig.mesh
	var k: float = rig.k
	var blink := 0.5 + 0.5 * sin(rig.clock * 16.0)
	for s in rig.smoke:
		var f: float = float(s.age) / float(s.life)
		m.soft(s.p, float(s.s) * (1.0 + 1.5 * f) * k, Color(0.25, 0.23, 0.22, 0.35 * (1.0 - f)))
	# The cannon's sight line (it locks 0.3 s before it fires).
	if rig.sight_on:
		var a: Vector2 = rig.muzzle()
		var dir: Vector2 = rig.sight_dir
		var locked: bool = rig.ptime >= 1.0 * rig.pace() * (0.75 if rig.shots_left == 1 and rig.stage >= 4 else 1.0) - 0.3
		var col := Color(1.0, 0.3, 0.22, (0.6 + 0.4 * blink) if locked else 0.5)
		var side := dir.orthogonal() * BEAM_W * k
		m.quad(a + side, a + side + dir * 1800.0, a - side + dir * 1800.0, a - side, Color(WARN, 0.12 + (0.1 * blink if locked else 0.0)))
		m.line(a + side, a + side + dir * 1800.0, 1.5, Color(1.0, 0.35, 0.3, 0.45))
		m.line(a - side, a - side + dir * 1800.0, 1.5, Color(1.0, 0.35, 0.3, 0.45))
		var d := 0.0
		while d < 1700.0:
			m.line(a + dir * d, a + dir * (d + 22.0), 3.0, col)
			d += 38.0
	# Rocket smoke trails, and the rockets themselves (a dark body with a red nose).
	for s2 in rig.trail:
		var f2: float = float(s2.age) / float(s2.life)
		m.soft(s2.p, float(s2.s) * (1.0 + 1.8 * f2), Color(0.9, 0.88, 0.85, 0.6 * (1.0 - f2)))
	for r in rig.rising:
		if float(r.get("delay", 0.0)) > 0.0: continue
		rocket(m, r.p, (r.v as Vector2).normalized())
	for mk2 in rig.marks:
		var t2: float = mk2.t
		if t2 > 0.0 and t2 < ROCKET_FALL: rocket(m, rig.falling_rocket(mk2), -ROCKET_DIR.normalized())
	# Missile marks: a reticle with a closing ring (the time left).
	for mk in rig.marks:
		var tt: float = mk.t
		if tt <= 0.0: continue
		var p: Vector2 = mk.p
		var r: float = mk.r
		m.soft(p, r, Color(WARN, 0.14 + 0.08 * blink))
		m.arc(p, r, 0.0, TAU, 28, 2.5, Color(1.0, 0.4, 0.3, 0.85))
		m.arc(p, r * clampf(tt / 1.2, 0.05, 1.0) + 4.0, 0.0, TAU, 24, 2.0, Color(1.0, 0.8, 0.4, 0.8))
		for j in range(4):
			var dd := Vector2.from_angle(j * PI * 0.5)
			m.line(p + dd * r * 0.45, p + dd * r * 0.9, 2.0, Color(1.0, 0.35, 0.3, 0.85))
	# The stomp: the ground ahead glows along the band the wave will roll through.
	if rig.stomp_band:
		var x0: float = rig.foot_x[0] - 40.0 * k
		var h: float = WAVE_H * k
		m.quad(Vector2(LEFT, FLOOR - h), Vector2(x0, FLOOR - h), Vector2(x0, FLOOR + 10.0), Vector2(LEFT, FLOOR + 10.0), Color(WARN, 0.12 + 0.1 * blink))
		m.line(Vector2(LEFT, FLOOR - h), Vector2(x0, FLOOR - h), 2.0, Color(1.0, 0.45, 0.35, 0.5 + 0.4 * blink))
		var x := x0 - 30.0
		while x > LEFT:
			m.polyline(PackedVector2Array([Vector2(x + 10, FLOOR - h * 0.7), Vector2(x - 6, FLOOR - h * 0.45), Vector2(x + 10, FLOOR - h * 0.2)]), 2.5, Color(1.0, 0.45, 0.3, 0.6 + 0.3 * blink))
			x -= 70.0
	# The leap's landing zone.
	if rig.phase in ["leap_up", "leap_track", "leap_fall"]:
		var zx: float = rig.zone_x
		var half := 170.0 * k
		var locked2: bool = rig.zone_locked or rig.phase == "leap_fall"
		m.quad(Vector2(zx - half, TOP - 40.0), Vector2(zx + half, TOP - 40.0), Vector2(zx + half, FLOOR + 10.0), Vector2(zx - half, FLOOR + 10.0), Color(WARN, (0.1 + 0.1 * blink) if locked2 else 0.06))
		for side in [-1.0, 1.0]:
			m.line(Vector2(zx + side * half, TOP - 40.0), Vector2(zx + side * half, FLOOR + 10.0), 2.0, Color(1.0, 0.4, 0.3, 0.4 + 0.4 * blink))
		m.soft(Vector2(zx, FLOOR), half, Color(0.0, 0.0, 0.0, 0.35 if locked2 else 0.2))
		m.arc(Vector2(zx, FLOOR - 4.0), half * 0.8, PI, TAU, 24, 3.0, Color(1.0, 0.4, 0.3, 0.7))
	m.flush(n)

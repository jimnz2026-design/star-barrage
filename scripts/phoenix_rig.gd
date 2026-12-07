extends RefCounted
## PHOENIX (World 10 boss): the firebird above Pyrrha. Its painted wings, breast and tail in
## phoenix_art.gd follow this rig's joints and flight path.
##
## Entrance, "A fire in the sky" (harmless): a comet streaks down from the upper right and bursts
## into flame; the Phoenix unfurls from the fire and screeches.
## Attacks (every one is marked or wound up first):
##   volley:  it raises its wings, then throws them forward and flings fans of burning feathers.
##   dive:    it marks a swooping arc through your side of the screen, folds its wings and dives
##            along it, leaving a trail of fire that burns for a moment; it bursts into flame off
##            the left edge and is reborn at its perch. Two dives in a row from sector 3.
##   breath (sector 2+): it turns on you; a cone of fire is marked, then it breathes along it.
##   pillars (sector 3+): it screeches; columns of fire are marked on the ground and erupt, then a
##            second row erupts in the gaps of the first.
##   nova (sector 5): it curls into a burning sun and bursts in rings of fire; each ring has a gap.
## Weak point: its heart, exposed during ordinary attacks and protected during Supernova.
## Shots into its body are burned up; they pass through its wings.
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const Quality = preload("res://scripts/quality.gd")
const Firewall = preload("res://scripts/phoenix_firewall.gd")

const LEFT := -640.0
const RIGHT := 640.0
const TOP := -270.0
const FLOOR := 252.0
const ROUTE_STEP := 6.0
const HOME := Vector2(330.0, 40.0)
const EGG_PERCH := Vector2(228.0, 36.0)
const INCUBATION := 2.8
const SCALES_K := [1.2, 1.26, 1.32, 1.4, 1.46]
## Model space (x forward, y up, z out to its right side), in px at k = 1.
const SHOULDER := Vector3(12.0, 18.0, 16.0)
const HEART_M := Vector3(30.0, -4.0, 0.0)
const HEAD_M := Vector3(62.0, 52.0, 0.0)
const BEAK_M := Vector3(122.0, 44.0, 0.0)
const TAIL_M := Vector3(-66.0, -6.0, 0.0)
const WING_K := 0.68
## The bird is seen a little from above, so its wings never go edge-on at the bottom of a beat.
const VIEW_TILT := 0.38
## The wing's layout in its own plane (u out along the arm, v forward), folded and spread.
const ELBOW := [Vector2(26, -20), Vector2(72, 4)]
const WRIST := [Vector2(40, -2), Vector2(150, 12)]
const HAND := [Vector2(34, -64), Vector2(215, -2)]
const WARN := Color(1.0, 0.3, 0.2)
const FIRE_HOT := Color(1.0, 0.95, 0.7)
const FIRE := Color(1.0, 0.55, 0.15)
const EMBER := Color(0.9, 0.2, 0.05)
const SOLAR_FIRE := Color(0.55, 0.8, 1.0)
const TRAIL_HOT := 0.8
const TRAIL_LIFE := 1.3
const PILLAR_TELL := 0.85
const PILLAR_FIRE := 0.6
const PILLAR_W := 96.0
const RING_SPEED := 265.0
const RING_W := 30.0
const RING_GAP := 0.3

var stage := 1
var k := 1.0
var form := 0
var phase := "enter"
var ptime := 0.0
var timer := 0.0
var clock := 0.0
var events: Array = []
## Shots to fire this frame: {p, v} (entity-local) with "kind" (feather).
var shots: Array = []
var fraction_left := 1.0
var ship := Vector2.ZERO
var attack_index := 0
var rng := RandomNumberGenerator.new()
var supernova := false
var wall := Firewall.new()
var wing_cup := 0.0

## --- pose --------------------------------------------------------------------------------
var pos := Vector2(900, -400)
var heading := PI
var flip := -1.0
var turn := 0.6
var pitch := 0.25
var spread := 0.0
var flap := 0.0
var flap_rate := 2.2
var flap_amp := 0.55
var flap_base := 0.5
var sweep := 0.0
var beak := 0.0
var head_aim := 0.0
var heat := 0.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its heart has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0
var shown := 0.0
var heart := 0.0
var scale_in := 1.0
## Recent positions of its tail base (for the flowing tail streamers), newest last.
var trail := PackedVector2Array()
## Its wing angles this frame (arm and hand planes) per side.
var theta := 0.5
var theta_hand := 0.5
var basis := Basis.IDENTITY
## The last places its body was, for its path; the fire it leaves behind when it dives.
var route := PackedVector2Array()
var route_s := 0.0
var route_speed := 300.0
var pending := PackedVector2Array()
var pending_speed := 0.0
var dives_left := 0
var dive_index := 0
var dive_high := true
var fire_trail: Array = []
var fire_spacing := 0.0
## Breath: the marked cone.
var breath_dir := Vector2.LEFT
var breath_len := 900.0
var breath_half := 0.26
## Pillars: {x, age}; nova rings: {r, gap, age}.
var pillars: Array = []
var pillar_wave := 0.0
var rings: Array = []
var ring_c := Vector2.ZERO
var ring_plan: Array = []
var volleys := 0
var volley_t := 0.0
## Collision circles (x, y, r) of its body and wings this frame.
var danger_cache: Array = []
var mesh: FlatMesh = null
var glow_mesh: FlatMesh = null
## Embers drifting off it (2D sparks drawn over it): {p, v, life, age}.
var embers: Array = []

func _init() -> void:
	rng.seed = 1010

func configure(sector: int) -> void:
	stage = clampi(sector, 1, 5)
	k = SCALES_K[stage - 1]
	form = 1 if stage >= 5 else 0
	# It comes in as a comet from the upper right.
	pos = Vector2(760.0, -420.0)
	heading = (HOME - pos).angle()
	spread = 0.0
	shown = 1.0
	scale_in = 0.35
	route = make_path(pos, heading, [Vector2(560.0, -210.0), HOME + Vector2(40.0, -20.0)])
	route_s = 0.0
	route_speed = 520.0
	if stage == 5:
		begin("arrival")
		pos = Vector2(800, -165)
		heading = PI
		spread = 0.95
		scale_in = 0.86
	trail.clear()
	for i in range(40): trail.append(pos)
	update_pose(0.0)

## Poses it in plain view (for warming up its 3D view before the fight).
func pose_in_view() -> void:
	pos = HOME
	heading = PI
	shown = 1.0
	scale_in = 1.0
	spread = 1.0
	heat = 1.0
	heart = 1.0
	begin("idle")
	trail.clear()
	update_pose(0.0)
	# Something for each of its fire layers to draw.
	fire_trail.append({"p": pos + Vector2(-200, 0), "age": 0.1, "seed": 0.5})

## --- paths ---------------------------------------------------------------------------------
static func catmull(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	for i in range(n - 1):
		var p0: Vector2 = p[maxi(i - 1, 0)]
		var p1: Vector2 = p[i]
		var p2: Vector2 = p[i + 1]
		var p3: Vector2 = p[mini(i + 2, n - 1)]
		var steps := maxi(2, int(p1.distance_to(p2) / 8.0))
		for j in range(steps):
			var t := float(j) / steps
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(p[n - 1])
	return out

static func resample(p: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	var carry := 0.0
	for i in range(p.size() - 1):
		var a: Vector2 = p[i]
		var b: Vector2 = p[i + 1]
		var seg := a.distance_to(b)
		var t := step - carry
		while t <= seg:
			out.append(a.lerp(b, t / seg))
			t += step
		carry = seg - (t - step)
	return out

func make_path(from: Vector2, dir: float, way: Array) -> PackedVector2Array:
	var pts := PackedVector2Array([from, from + Vector2.from_angle(dir) * 60.0])
	for w in way: pts.append(w)
	return resample(catmull(pts), ROUTE_STEP)

static func path_len(p: PackedVector2Array) -> float:
	return (p.size() - 1) * ROUTE_STEP

static func path_at(p: PackedVector2Array, s: float) -> Vector2:
	var f := clampf(s / ROUTE_STEP, 0.0, p.size() - 1.001)
	var i := int(f)
	return p[i].lerp(p[mini(i + 1, p.size() - 1)], f - i)

## Moves along its path; true once it has reached the end.
func follow(delta: float) -> bool:
	var total := path_len(route)
	route_s = minf(route_s + route_speed * delta, total)
	pos = path_at(route, route_s)
	var ahead: Vector2 = path_at(route, minf(route_s + 14.0, total)) - path_at(route, maxf(route_s - 6.0, 0.0))
	if ahead.length() > 1.0: heading = lerp_angle(heading, ahead.angle(), minf(1.0, delta * 14.0))
	return route_s >= total - 0.01

## --- state for the game --------------------------------------------------------------------
func active() -> bool:
	return phase not in ["enter", "reform", "arrival", "molt", "incubate", "hatch"] or (phase == "reform" and ptime > 0.45)

func plumage_form() -> int:
	return 0 if phase in ["arrival", "molt", "incubate"] else form

func shell_opacity() -> float:
	match phase:
		"molt": return smoothstep(0.44, 1.15, ptime)
		"incubate": return 1.0
		"hatch": return 1.0 - smoothstep(0.42, 1.10, ptime)
	return 0.0

## The heart shows (and can be hurt) while its wings are spread.
func heart_open() -> bool:
	return active() and heart > 0.5 and not super_on and not supernova

func weak_radius() -> float:
	return 26.0 * k

## A model point (see SHOULDER) as an entity-local 2D point.
func point(m: Vector3) -> Vector2:
	var w := basis * m
	return pos + Vector2(w.x, -w.y)

func heart_point() -> Vector2:
	return point(HEART_M)

func beak_point() -> Vector2:
	return point(BEAK_M + Vector3(0.0, -6.0, 0.0))

func weak_point() -> Vector2:
	return heart_point()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not heart_open(): return false
	var c := heart_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

## A player shot: true if its burning body stops it (its wings let shots through).
func blocks(from: Vector2, to: Vector2) -> bool:
	if not active() or shown < 0.5: return false
	for c in body_circles():
		var p := Vector2(c.x, c.y)
		if Geometry2D.get_closest_point_to_segment(p, from, to).distance_to(p) < c.z: return true
	return false

func body_circles() -> Array:
	var b := point(Vector3(4.0, 4.0, 0.0))
	var h := point(HEAD_M)
	return [Vector3(b.x, b.y, 38.0 * k), Vector3(h.x, h.y, 20.0 * k)]

## Does anything of its hurt at p (the ship, padded)?
func hurts(p: Vector2, pad: float) -> bool:
	if active() and shown > 0.5:
		for v: Vector3 in danger_cache:
			if p.distance_to(Vector2(v.x, v.y)) < v.z + pad: return true
	for f in fire_trail:
		if float(f.age) < TRAIL_HOT and p.distance_to(f.p) < 26.0 * k + pad: return true
	if phase == "breath" and in_cone(p, pad): return true
	if phase == "super_wave" and wall.hits(p, pad): return true
	for pl in pillars:
		if pillar_live(pl) and absf(p.x - float(pl.x)) < PILLAR_W * 0.5 + pad: return true
	for r in rings:
		if ring_hits(r, p, pad): return true
	return false

func in_cone(p: Vector2, pad: float) -> bool:
	var o := beak_point()
	var d := p - o
	var s := d.dot(breath_dir)
	if s < 0.0 or s > breath_len: return false
	return absf(d.cross(breath_dir)) < s * tan(breath_half) + 16.0 + pad

func pillar_live(pl: Dictionary) -> bool:
	return float(pl.age) >= PILLAR_TELL + 0.08 and float(pl.age) < PILLAR_TELL + PILLAR_FIRE

func ring_hits(r: Dictionary, p: Vector2, pad: float) -> bool:
	if float(r.age) < 0.0: return false
	var d := p - ring_c
	if absf(d.length() - float(r.r)) > RING_W * 0.5 + pad: return false
	return absf(angle_difference(d.angle(), float(r.gap))) > RING_GAP

func hit() -> void:
	hurt = 0.25

## How dangerous a spot is over the next moments (for the autopilot).
func threat(c: Vector2) -> float:
	var d := 0.0
	if phase == "super_fold" or (phase == "super_wave" and (wall.edge_x(c.y) - c.x) * wall.direction < wall.depth(c.y) + 22.0):
		d += maxf(0.0, absf(c.y - wall.gap_y) - wall.half_gap + 20.0) * 0.035
	for v: Vector3 in danger_cache:
		var gap := c.distance_to(Vector2(v.x, v.y))
		var r := v.z + 55.0
		if gap < r: d += (r - gap) / r * 4.0
	for f in fire_trail:
		if float(f.age) < TRAIL_HOT:
			var gap2 := c.distance_to(f.p)
			if gap2 < 80.0: d += (80.0 - gap2) / 80.0 * 4.0
	# A marked or live dive path.
	var path: PackedVector2Array = pending if phase == "dive_tell" else (route if phase == "dive" else PackedVector2Array())
	if not path.is_empty():
		var s0 := 0.0 if phase == "dive_tell" else route_s
		var s := s0
		var total := path_len(path)
		while s < total:
			var q := path_at(path, s)
			var gap3 := c.distance_to(q)
			if gap3 < 110.0 * k: d += (110.0 * k - gap3) / (110.0 * k) * 6.0
			s += 30.0
	if phase in ["breath_tell", "breath"] and in_cone(c, 50.0): d += 7.0
	for pl in pillars:
		if float(pl.age) < PILLAR_TELL + PILLAR_FIRE:
			var off := absf(c.x - float(pl.x))
			var band := PILLAR_W * 0.5 + 45.0
			if off < band: d += (band - off) / band * 6.0
	for r in rings:
		# Where the ring will be in the next half second, unless the spot is in its gap.
		var dist := c.distance_to(ring_c)
		var ahead: float = float(r.r) + RING_SPEED * clampf(-float(r.age), 0.0, 1.0)
		var off2 := absf(angle_difference((c - ring_c).angle(), float(r.gap)))
		var gap_edge := RING_GAP - 0.08
		if off2 < gap_edge: continue
		for t in [0.0, 0.2, 0.4, 0.6]:
			var rr: float = ahead + RING_SPEED * float(t)
			var off3 := absf(dist - rr)
			if off3 < RING_W + 50.0: d += (RING_W + 50.0 - off3) / (RING_W + 50.0) * 3.0
	return d

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.85 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.7, 1.6 - 0.12 * stage) * pace()

func next_attack() -> String:
	var order: Array = ["volley", "dive"]
	match stage:
		2: order = ["volley", "breath", "dive"]
		3: order = ["dive", "volley", "pillars", "breath"]
		4: order = ["volley", "dive", "breath", "pillars"]
		5: order = ["nova", "dive", "volley", "pillars", "breath", "dive"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func begin(next: String) -> void:
	phase = next
	ptime = 0.0

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a dive under way (it reforms at its perch).
func cut_short() -> void:
	match phase:
		"volley_tell", "volley", "dive_tell", "breath_tell", "breath", "pillars_tell", "pillars", "nova_tell", "nova":
			volleys = 0
			pillar_wave = 0.0
			ring_plan.clear()
			pending = PackedVector2Array()
			end_attack()
		"dive", "reform":
			dives_left = mini(dives_left, 1 if phase == "dive" else 0)

func step(delta: float, fraction: float, ship_local: Vector2) -> void:
	clock += delta
	ptime += delta
	timer += delta
	events.clear()
	shots.clear()
	fraction_left = fraction
	ship = ship_local
	hurt = maxf(0.0, hurt - delta)
	# Pose goals (smoothed below).
	var g_spread := 1.0
	var g_turn := 0.55
	var g_pitch := 0.28
	var g_base := 0.62
	var g_amp := 0.5
	var g_rate := 2.1
	var g_sweep := 0.0
	var g_beak := 0.1
	var g_heart := 1.0
	var g_heat := 0.0
	var face_left := true
	match phase:
		"arrival":
			# Brake with a full copper wingbeat before tucking into the egg.
			var u := 1.0 - pow(1.0 - minf(ptime / 1.55, 1.0), 2.0)
			pos = Vector2(800, -165).lerp(EGG_PERCH + Vector2(0, -22), u)
			pos.y += sin(u * PI) * 46.0
			scale_in = lerpf(0.86, 1.0, u)
			g_rate = 1.45
			if ptime >= 1.68: begin("molt")
		"molt":
			var tuck := smoothstep(0.0, 1.22, ptime)
			pos = EGG_PERCH + Vector2(0, lerpf(-22.0, 0.0, tuck))
			g_spread = 1.0 - tuck
			g_base = lerpf(0.62, 1.28, tuck)
			g_amp = 0.5 * (1.0 - tuck)
			g_sweep = 0.60 * tuck
			g_pitch = 0.28 + 0.68 * tuck
			scale_in = lerpf(1.0, 0.38, tuck)
			shown = 1.0 - smoothstep(0.62, 1.22, ptime)
			if ptime >= 1.25: begin("incubate")
		"incubate":
			shown = 0.0
			g_spread = 0.0
			g_base = 1.28
			g_amp = 0.0
			g_pitch = 0.96
			g_sweep = 0.60
			if ptime >= INCUBATION: begin("hatch")
		"hatch":
			var rise := smoothstep(0.0, 0.94, ptime)
			var settle := smoothstep(0.80, 1.62, ptime)
			pos = EGG_PERCH + Vector2(-18.0 * rise + 35.0 * settle, -70.0 * rise + 34.0 * settle)
			scale_in = lerpf(0.38, 1.0, rise)
			shown = smoothstep(0.04, 0.44, ptime)
			g_spread = smoothstep(0.10, 1.05, ptime)
			g_base = lerpf(1.28, 0.25, rise) + 0.37 * settle
			g_amp = 0.46 * settle
			g_pitch = lerpf(0.96, 0.28, rise)
			g_beak = sin(PI * rise)
			if ptime >= 1.62:
				begin("idle")
				timer = -idle_time()
		"enter":
			# A comet: wings folded, burning; it slows over its perch and unfurls.
			route_speed = move_toward(route_speed, 200.0, delta * 260.0)
			var arrived := follow(delta)
			face_left = false
			g_spread = 0.0
			g_turn = 0.0
			g_pitch = 0.0
			g_heart = 0.0
			g_heat = 1.0
			scale_in = move_toward(scale_in, 1.0, delta * 0.5)
			if arrived:
				events.append("unfurl")
				begin("screech")
		"screech":
			hover(delta)
			scale_in = move_toward(scale_in, 1.0, delta * 2.0)
			g_base = 1.0
			g_amp = 0.18
			g_beak = 1.0
			g_heart = 0.0
			if ptime < 0.1: g_spread = 0.3
			if ptime >= 1.1:
				begin("idle")
				timer = -idle_time()
		"idle":
			hover(delta)
			if timer >= 0.0 and not supernova: start(next_attack())
		"volley_tell":
			hover(delta)
			# Wings raised high and swept back, feathers glowing.
			g_base = 1.15
			g_amp = 0.08
			g_sweep = -0.35
			g_heat = 0.8
			g_beak = 0.6
			if ptime >= 0.6 * pace():
				volleys = 2 if stage == 1 else 3
				volley_t = 0.0
				begin("volley")
		"volley":
			hover(delta)
			g_base = 0.1
			g_amp = 0.1
			g_sweep = 0.3
			g_heat = 0.6
			g_beak = 0.8
			volley_t -= delta
			if volleys > 0 and volley_t <= 0.0:
				fire_volley(3 - volleys)
				volleys -= 1
				volley_t = 0.5
			if volleys == 0 and volley_t <= 0.0: end_attack()
		"dive_tell":
			# It rears back with its wings half-folded while the arc is marked.
			var back := HOME + Vector2(70.0, -60.0)
			pos = pos.lerp(back, minf(1.0, delta * 3.0))
			face_left = true
			g_spread = 0.45
			g_base = 0.9
			g_amp = 0.1
			g_heart = 0.0
			g_heat = 0.7
			g_beak = 0.7
			if ptime >= dive_tell():
				route = pending
				route_s = 0.0
				route_speed = pending_speed
				pending = PackedVector2Array()
				fire_spacing = 0.0
				events.append("dive")
				begin("dive")
		"dive":
			face_left = false
			g_spread = 0.08
			g_turn = 0.0
			g_pitch = 0.0
			g_base = 0.3
			g_amp = 0.05
			g_heart = 0.0
			g_heat = 1.0
			var before := route_s
			var done := follow(delta)
			fire_spacing += route_s - before
			while fire_spacing >= 18.0:
				fire_spacing -= 18.0
				if pos.x > LEFT - 40.0 and pos.x < RIGHT and pos.y > TOP - 40.0 and pos.y < FLOOR + 40.0:
					fire_trail.append({"p": point(Vector3(-10.0, 0.0, 0.0)), "age": 0.0, "seed": rng.randf()})
			if done:
				events.append("vanish")
				dives_left -= 1
				begin("reform")
				pos = HOME + Vector2(20.0, -10.0)
				heading = PI
				scale_in = 0.3
				shown = 0.0
		"reform":
			# Reborn from its own flames at its perch: harmless until it has formed.
			hover(delta)
			shown = minf(1.0, ptime / 0.45)
			scale_in = move_toward(scale_in, 1.0, delta * 2.2)
			g_heart = 0.0
			g_heat = 1.0
			g_base = 1.0
			if ptime >= 0.6:
				scale_in = 1.0
				shown = 1.0
				if dives_left > 0:
					dive_index += 1
					dive_high = not dive_high
					start_dive()
				else:
					begin("recover")
		"breath_tell":
			hover(delta)
			# It turns on the ship; the cone locks 0.3 s before it breathes.
			var tell := 0.95 * pace()
			if ptime < tell - 0.3:
				var want := (ship - beak_point()).normalized()
				if want.x > -0.35: want = Vector2(-0.35, signf(want.y) * 0.94).normalized()
				breath_dir = want
			g_beak = 0.5
			g_heat = 0.8
			g_base = 0.8
			g_amp = 0.2
			if ptime >= tell:
				events.append("breath")
				begin("breath")
		"breath":
			hover(delta)
			g_beak = 1.0
			g_heat = 1.0
			g_base = 0.75
			g_amp = 0.15
			if ptime >= 1.25: end_attack()
		"pillars_tell":
			hover(delta)
			g_beak = 1.0
			g_base = 1.1
			g_amp = 0.12
			g_heat = 0.8
			if ptime >= 0.35:
				mark_pillars(0.0)
				pillar_wave = 1.2
				begin("pillars")
		"pillars":
			hover(delta)
			g_beak = 0.4 if ptime > 0.5 else 1.0
			if pillar_wave > 0.0:
				pillar_wave -= delta
				if pillar_wave <= 0.0:
					mark_pillars(0.5)
					events.append("screech")
			if pillar_wave <= 0.0 and pillars.is_empty(): end_attack()
		"super_perch":
			# A regular Solar nova can still be travelling after its attack ends.
			# Let those rings pass the flight area before promising a safe lane.
			hover(delta)
			if not rings.any(func(r): return float(r.r) < 1010.0):
				start_wall_charge()
		"super_fold":
			pos = pos.lerp(HOME, minf(1.0, delta * 3.0))
			g_spread = 0.16
			g_base = 1.26
			g_amp = 0.07
			g_sweep = 0.85
			g_heat = smoothstep(0.0, wall.charge_time, ptime)
			if ptime >= wall.charge_time:
				wall.release(heart_point())
				events.append("fire_wall")
				begin("super_wave")
		"super_wave":
			wall.age = ptime
			g_base = lerpf(-0.52, 0.62, smoothstep(0.24, 0.78, ptime))
			g_amp = lerpf(0.05, 0.35, smoothstep(0.26, 0.86, ptime))
			g_beak = maxf(0.0, 1.0 - ptime * 2.0)
			g_heat = maxf(0.15, 1.0 - ptime)
			if wall.cleared():
				if wall.remaining > 0:
					wall.next_lane()
					begin("super_fold")
				else:
					events.append("wall_clear")
					end_attack()
		"nova_tell":
			# It flies out to the middle, curls its wings round itself and becomes a sun.
			pos = pos.lerp(ring_c, minf(1.0, delta * 3.5))
			g_spread = 0.25
			g_base = 1.25
			g_amp = 0.04
			g_sweep = 0.5
			g_turn = 0.9
			g_heart = 0.0
			g_heat = 1.0
			if ptime >= 1.1 * pace():
				begin("nova")
				ptime = 0.0
		"nova":
			pos = pos.lerp(ring_c, minf(1.0, delta * 3.5))
			g_turn = 0.9
			g_heat = 1.0
			g_base = 0.2
			g_amp = 0.35
			g_rate = 3.2
			if not ring_plan.is_empty() and ptime >= float(ring_plan[0]):
				ring_plan.pop_front()
				launch_ring()
			if ring_plan.is_empty() and ptime > 0.6: end_attack()
		"recover":
			hover(delta)
			if ptime >= 0.5:
				begin("idle")
				timer = -idle_time()
	# Its burning trail, pillars and rings.
	for i in range(fire_trail.size() - 1, -1, -1):
		fire_trail[i].age = float(fire_trail[i].age) + delta
		if float(fire_trail[i].age) >= TRAIL_LIFE: fire_trail.remove_at(i)
	for i in range(pillars.size() - 1, -1, -1):
		var before_live: bool = pillar_live(pillars[i])
		pillars[i].age = float(pillars[i].age) + delta
		if pillar_live(pillars[i]) and not before_live: events.append("pillar:%d" % int(pillars[i].x))
		if float(pillars[i].age) >= PILLAR_TELL + PILLAR_FIRE: pillars.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		var r: Dictionary = rings[i]
		r.age = float(r.age) + delta
		if float(r.age) >= 0.0: r.r = float(r.r) + RING_SPEED * delta
		if float(r.r) > 1500.0: rings.remove_at(i)
	# Smooth the pose toward its goals.
	if face_left and phase != "breath" and phase != "breath_tell":
		heading = lerp_angle(heading, PI, minf(1.0, delta * 6.0))
	elif phase in ["breath_tell", "breath"]:
		heading = lerp_angle(heading, breath_dir.angle(), minf(1.0, delta * 6.0))
	var sp := 5.0 if g_spread > spread else 7.0
	var cupped := phase in ["super_fold", "molt", "incubate"]
	wing_cup = move_toward(wing_cup, 1.0 if cupped else 0.0, delta * (2.5 if cupped else 8.0))
	if phase == "super_wave" and ptime < 0.25: sp = 11.0
	spread = move_toward(spread, g_spread, delta * sp)
	turn = move_toward(turn, g_turn, delta * 2.5)
	pitch = move_toward(pitch, g_pitch, delta * 2.5)
	flap_base = move_toward(flap_base, g_base, delta * 4.0)
	flap_amp = move_toward(flap_amp, g_amp, delta * 3.0)
	flap_rate = move_toward(flap_rate, g_rate, delta * 3.0)
	sweep = move_toward(sweep, g_sweep, delta * (6.0 if phase == "volley" else 3.0))
	beak = move_toward(beak, g_beak, delta * 6.0)
	# Its heart burns open all fight. While it cannot be hurt (its super attack) the heart turns to
	# grey stone instead (sf68; it used to close).
	stone = move_toward(stone, 1.0 if (super_on or supernova) else 0.0, delta * 3.0)
	g_heart = 1.0
	heart = move_toward(heart, g_heart, delta * 4.0)
	heat = move_toward(heat, g_heat, delta * 3.0)
	update_pose(delta)
	update_embers(delta)

func dive_tell() -> float:
	return pace() * (0.8 if dive_index > 0 else 1.0)

## Hovers over its perch on a slow figure-eight, flapping.
func hover(delta: float) -> void:
	var goal := HOME + Vector2(sin(clock * 0.7) * 50.0, sin(clock * 1.4) * 34.0)
	pos = pos.lerp(goal, minf(1.0, delta * 2.2))

func end_attack() -> void:
	begin("recover")

func start(kind: String) -> void:
	match kind:
		"volley":
			begin("volley_tell")
		"dive":
			dives_left = 2 if stage >= 3 else 1
			dive_index = 0
			dive_high = rng.randf() < 0.5
			start_dive()
		"breath":
			breath_dir = (ship - beak_point()).normalized()
			begin("breath_tell")
		"pillars":
			begin("pillars_tell")
			events.append("screech")
		"nova":
			start_nova(3)

## Marks a swooping arc through the ship's side of the screen.
func start_dive() -> void:
	var from := HOME + Vector2(70.0, -60.0)
	var low := clampf(ship.y, TOP + 70.0, FLOOR - 50.0)
	var through_x := clampf(ship.x, LEFT + 180.0, -80.0)
	# Down through the ship, then up and out to the left (or the mirror image, from below).
	var way: Array
	if dive_high:
		way = [Vector2(through_x + 380.0, lerpf(from.y, low, 0.55)), Vector2(through_x, low), Vector2(through_x - 260.0, low - 110.0), Vector2(LEFT - 200.0, TOP - 80.0)]
	else:
		way = [Vector2(260.0, FLOOR + 10.0), Vector2(through_x + 150.0, low + 40.0), Vector2(through_x, low), Vector2(through_x - 280.0, low - 70.0), Vector2(LEFT - 220.0, low - 180.0)]
	pending = make_path(from, PI + 0.4, way)
	pending_speed = (1050.0 if supernova else 880.0) + 40.0 * stage
	begin("dive_tell")

func fire_volley(wave: int) -> void:
	var from := heart_point() + Vector2(-20.0, 0.0) * k
	var aim := (ship - from).normalized()
	var n := 6 + stage
	var arc := 1.15
	var off := 0.5 if wave % 2 == 1 else 0.0
	for i in range(n):
		var a := (float(i) + off) / (n - 1 + off) - 0.5
		var v := aim.rotated(a * arc) * (290.0 + 12.0 * stage)
		shots.append({"p": from, "v": v, "kind": "feather"})
	events.append("volley")

func mark_pillars(offset: float) -> void:
	var spacing := 250.0
	var x0 := ship.x + offset * spacing
	var j := -4
	while j <= 4:
		var x := x0 + j * spacing
		if x > LEFT + 30.0 and x < pos.x - 120.0:
			pillars.append({"x": x, "age": 0.0, "seed": rng.randf()})
		j += 1

func start_nova(count: int) -> void:
	ring_c = Vector2(250.0, -10.0)
	rings.clear()
	ring_plan.clear()
	var at_ship := (ship - ring_c).angle()
	var gap := at_ship + (0.7 if rng.randf() < 0.5 else -0.7)
	for i in range(count):
		ring_plan.append(0.2 + i * 0.95)
		# Each ring's gap is marked from the start (see draw_top).
		rings.append({"r": 60.0 * k, "gap": gap, "age": -(0.2 + i * 0.95) - 1.1 * pace()})
		gap += (0.9 if rng.randf() < 0.5 else -0.9)
	begin("nova_tell")

func launch_ring() -> void:
	events.append("nova")

func super_nova() -> void:
	supernova = true
	if rings.is_empty(): start_wall_charge()
	else: begin("super_perch")

func start_wall_charge() -> void:
	wall.start(stage, ship.y, 1.0 if rng.randf() < 0.5 else -1.0)
	begin("super_fold")

## --- the pose ------------------------------------------------------------------------------
func update_pose(delta: float) -> void:
	flap += delta * flap_rate * TAU
	theta = flap_base + flap_amp * sin(flap)
	theta_hand = theta + flap_amp * 0.45 * sin(flap - 0.9)
	var want_flip := clampf(cos(heading) * 3.0, -1.0, 1.0)
	flip = move_toward(flip, want_flip, delta * 5.0)
	var roll := (1.0 - flip) * 0.5 * PI
	var hs := k * scale_in
	basis = (Basis(Vector3(1, 0, 0), VIEW_TILT) * Basis(Vector3(0, 0, 1), -heading) * Basis(Vector3(1, 0, 0), roll) * Basis(Vector3(0, 0, 1), pitch) * Basis(Vector3(0, 1, 0), turn * 0.8)).scaled(Vector3(hs, hs, hs))
	# Its tail streams out behind it.
	var tail := point(TAIL_M)
	var last: Vector2 = trail[trail.size() - 1] if not trail.is_empty() else tail
	var d := tail.distance_to(last)
	while d >= 8.0:
		last = last + (tail - last).normalized() * 8.0
		trail.append(last)
		d = tail.distance_to(last)
	# The streamers settle back into a long, drooping curve behind it (they whip along its path
	# when it flies fast).
	var back := Vector2.from_angle(heading + PI)
	var n := trail.size()
	var relax := minf(1.0, delta * 2.5)
	for i in range(n):
		var dist := (n - 1 - i) * 8.0
		var rest := tail + back * dist + Vector2(0.0, dist * dist * 0.0012)
		trail[i] = trail[i].lerp(rest, relax)
	if n > 60: trail = trail.slice(n - 60)
	rebuild_danger()

## The wing layout for this frame in its own plane: [elbow, wrist, hand] (u out, v forward).
func wing_layout() -> Array:
	var out: Array = []
	for pair in [ELBOW, WRIST, HAND]:
		var p: Vector2 = (pair[0] as Vector2).lerp(pair[1], spread)
		out.append(rot_uv(p) * WING_K)
	return out

func rot_uv(p: Vector2) -> Vector2:
	return Vector2(p.x * cos(sweep) - p.y * sin(sweep), p.x * sin(sweep) + p.y * cos(sweep))

## A point of the wing on side s (+1 its right, -1 its left) in model space; `hand` points use the
## hand's plane beyond the wrist.
func wing_point(s: float, uv: Vector2, hand: bool, uw: float) -> Vector3:
	var sh := Vector3(SHOULDER.x, SHOULDER.y, SHOULDER.z * s)
	if wing_cup > 0.0:
		# Bring the wrists forward to shield the breast as the two wings cup together.
		sh += Vector3(38.0, -11.0, s * 8.0) * (wing_cup * smoothstep(0.0, 33.0, uv.length()))
	var o1 := Vector3(0.0, sin(theta), s * cos(theta))
	if not hand: return sh + o1 * uv.x + Vector3(uv.y, 0.0, 0.0)
	var o2 := Vector3(0.0, sin(theta_hand), s * cos(theta_hand))
	return sh + o1 * uw + o2 * (uv.x - uw) + Vector3(uv.y, 0.0, 0.0)

func rebuild_danger() -> void:
	danger_cache.clear()
	if shown < 0.5: return
	for c in body_circles(): danger_cache.append(c)
	var lay := wing_layout()
	var uw: float = (lay[1] as Vector2).x
	for s in [1.0, -1.0]:
		for j in range(3):
			var p := point(wing_point(s, lay[j], j == 2, uw))
			danger_cache.append(Vector3(p.x, p.y, (22.0 if j < 2 else 18.0) * k))
		# Mid-way along the forearm and out along the primaries.
		var m := point(wing_point(s, (lay[0] + lay[1]) * 0.5, false, uw))
		danger_cache.append(Vector3(m.x, m.y, 20.0 * k))
		var tipv: Vector2 = lay[2] + rot_uv(Vector2(cos(lerpf(-1.55, -0.3, spread)), sin(lerpf(-1.55, -0.3, spread)))) * 80.0 * WING_K
		var t := point(wing_point(s, tipv, true, uw))
		danger_cache.append(Vector3(t.x, t.y, 16.0 * k))

func update_embers(delta: float) -> void:
	for i in range(embers.size() - 1, -1, -1):
		var e: Dictionary = embers[i]
		e.age = float(e.age) + delta
		e.p = (e.p as Vector2) + (e.v as Vector2) * delta
		e.v = (e.v as Vector2) * (1.0 - 0.8 * delta) + Vector2(0.0, -40.0 * delta)
		if float(e.age) >= float(e.life): embers.remove_at(i)
	if shown < 0.5 or embers.size() > 70: return
	var n := 1 + int(heat * 2.0)
	for j in range(n):
		if rng.randf() > 0.55: continue
		var src: Vector3 = danger_cache[rng.randi_range(0, danger_cache.size() - 1)] if not danger_cache.is_empty() else Vector3(pos.x, pos.y, 20.0)
		var p := Vector2(src.x, src.y) + Vector2.from_angle(rng.randf() * TAU) * src.z * rng.randf()
		embers.append({"p": p, "v": Vector2(rng.randf_range(20.0, 90.0), rng.randf_range(-70.0, -10.0)), "life": rng.randf_range(0.5, 1.2), "age": 0.0, "s": rng.randf_range(1.5, 3.5)})
		if Quality.drop(): embers.pop_back()

## --- drawing (over the painted bird) --------------------------------------------------------
## Under the bird (on the entity): the Solar form's aura.
static func draw(n: Node2D, rig: RefCounted, _flash_t: float) -> void:
	if rig.stage >= 5 and rig.shown > 0.5:
		Evolution.aura(n, rig.pos, 250.0 * rig.k, Color(1.0, 0.72, 0.3), rig.clock, Evolution.sprout(n.evolve_age))

static func fire_colour(form_: int, t: float) -> Color:
	# t: 0 hottest (white) → 1 coolest (deep red, or deep blue for the Solar form).
	if form_ == 1:
		return Color(0.95, 0.98, 1.0).lerp(SOLAR_FIRE, clampf(t * 1.6, 0.0, 1.0)).lerp(Color(0.35, 0.3, 0.95), clampf(t * 1.6 - 0.8, 0.0, 1.0))
	return FIRE_HOT.lerp(FIRE, clampf(t * 1.6, 0.0, 1.0)).lerp(EMBER, clampf(t * 1.6 - 0.8, 0.0, 1.0))

## Additive layer: its flames in the world (the fire trail, the breath, pillars, rings, embers,
## the heart's halo).
static func draw_glow(n: Node2D, rig: RefCounted) -> void:
	if rig.glow_mesh == null: rig.glow_mesh = FlatMesh.new()
	var m: FlatMesh = rig.glow_mesh
	var k: float = rig.k
	var t: float = rig.clock
	var fm: int = rig.plumage_form()
	if rig.phase == "incubate" or rig.phase == "hatch":
		var hatch: bool = rig.phase == "hatch"
		var light := 1.0 - smoothstep(0.0, 0.72, rig.ptime) if hatch else smoothstep(INCUBATION - 1.0, INCUBATION, rig.ptime)
		m.glow(EGG_PERCH, 72.0 + 26.0 * light, Color(0.19, 0.62, 1.0, light * 0.50))
		if hatch and light > 0.0:
			for i in 8:
				var dir := Vector2.from_angle(i * 2.40 - 0.5)
				var spark: Vector2 = EGG_PERCH + dir * (21.0 + rig.ptime * (114.0 + i * 6.0))
				m.line(spark - dir * (4.0 + light * 6.0), spark, 2.3, Color(0.63, 0.87, 1.0, light))
	# The fire trail from its dive.
	for f in rig.fire_trail:
		var age: float = f.age
		var life := 1.0 - age / TRAIL_LIFE
		var seed: float = f.seed
		for j in range(3):
			var rise := age * (40.0 + 30.0 * j) + j * 10.0
			var wob := sin(t * 9.0 + seed * 20.0 + j * 2.0) * 7.0
			var c := fire_colour(fm, clampf(age / TRAIL_LIFE + j * 0.2, 0.0, 1.0))
			m.glow(f.p + Vector2(wob, -rise), (34.0 - j * 8.0) * k * (0.5 + 0.5 * life), Color(c, 0.55 * life))
	# The breath.
	if rig.phase == "breath":
		var o: Vector2 = rig.beak_point()
		var dir: Vector2 = rig.breath_dir
		var grow := clampf(rig.ptime / 0.2, 0.0, 1.0)
		var fade := clampf((1.25 - rig.ptime) / 0.2, 0.0, 1.0)
		for j in range(34):
			var s := fposmod(t * 1.9 + j / 34.0, 1.0)
			var dist: float = s * rig.breath_len * grow
			var side := sin(j * 7.3 + t * 3.0) * 0.8
			var p: Vector2 = o + dir * dist + dir.orthogonal() * side * dist * tan(rig.breath_half)
			var c := fire_colour(fm, s)
			m.glow(p, (18.0 + dist * 0.22) * k, Color(c, 0.35 * fade * (1.0 - s * 0.6)))
		m.glow(o, 40.0 * k, Color(fire_colour(fm, 0.0), 0.8 * fade))
	# Pillars erupting from the ground.
	for pl in rig.pillars:
		var age: float = pl.age
		if age < PILLAR_TELL: continue
		var f := (age - PILLAR_TELL) / PILLAR_FIRE
		var up := clampf(f / 0.15, 0.0, 1.0)
		var fade := clampf((1.0 - f) / 0.3, 0.0, 1.0)
		var x: float = pl.x
		var top_y := lerpf(FLOOR + 60.0, TOP - 40.0, up)
		var y := FLOOR + 60.0
		var j := 0
		while y > top_y:
			var c := fire_colour(fm, clampf((FLOOR - y) / 600.0 + 0.1, 0.0, 1.0))
			var wob := sin(y * 0.05 + t * 14.0 + float(pl.seed) * 9.0) * 12.0
			m.glow(Vector2(x + wob, y), PILLAR_W * 0.62, Color(c, 0.4 * fade))
			y -= 34.0
			j += 1
		m.glow(Vector2(x, FLOOR + 20.0), PILLAR_W * 1.2, Color(fire_colour(fm, 0.1), 0.5 * fade))
	# The nova's rings of fire.
	var rc: Vector2 = rig.ring_c
	for r in rig.rings:
		if float(r.age) < 0.0: continue
		var rr: float = r.r
		var gap: float = r.gap
		var seg := int(clampf(rr / 7.0, 24.0, 150.0))
		for j in range(seg):
			var a := gap + RING_GAP + (TAU - 2.0 * RING_GAP) * (float(j) + 0.5) / seg
			var p := rc + Vector2.from_angle(a) * rr
			var c := fire_colour(fm, 0.25 + 0.2 * sin(a * 5.0 + t * 8.0))
			m.glow(p, RING_W * 0.95, Color(c, 0.45))
			m.disc(p, RING_W * 0.22, Color(fire_colour(fm, 0.0), 0.8))
	# The nova: it swells into a small sun, then flares as each ring bursts out.
	if rig.phase in ["nova_tell", "nova"]:
		var f := clampf(rig.ptime / 1.0, 0.0, 1.0) if rig.phase == "nova_tell" else 1.0
		var flare := 0.0
		for r in rig.rings:
			if float(r.age) >= 0.0 and float(r.age) < 0.3: flare = maxf(flare, 1.0 - float(r.age) / 0.3)
		m.glow(rig.pos, (90.0 + 60.0 * f + 40.0 * flare) * k, Color(fire_colour(fm, 0.3), 0.35 * f + 0.2 * flare))
		m.glow(rig.pos, (45.0 + 30.0 * f) * k, Color(fire_colour(fm, 0.0), 0.5 * f + 0.3 * flare))
	# The heart's halo while it shows.
	if rig.heart > 0.05 and rig.shown > 0.5 and rig.active():
		var beat := 0.8 + 0.2 * sin(t * 10.0)
		m.glow(rig.heart_point(), 40.0 * k * beat, Color(fire_colour(fm, 0.1), 0.3 * rig.heart * (1.0 - rig.stone)))
	# The comet's blaze as it arrives; the flash of its rebirth.
	if rig.phase == "enter":
		var tail: Vector2 = Vector2.from_angle(rig.heading + PI)
		for j in range(10):
			m.glow(rig.pos + tail * j * 22.0 * k, (60.0 - j * 4.5) * k, Color(fire_colour(fm, j / 10.0), 0.4))
	if rig.phase == "reform":
		var f2: float = 1.0 - clampf(rig.ptime / 0.6, 0.0, 1.0)
		m.glow(rig.pos, 140.0 * k * (1.2 - f2 * 0.6), Color(fire_colour(fm, 0.2), 0.8 * f2))
	for e in rig.embers:
		var life2: float = 1.0 - float(e.age) / float(e.life)
		m.disc(e.p, float(e.s) * k, Color(fire_colour(fm, 1.0 - life2), 0.9 * life2))
	m.flush(n)

## Normal layer over the bird: the warnings.
static func draw_top(n: Node2D, rig: RefCounted) -> void:
	if rig.mesh == null: rig.mesh = FlatMesh.new()
	var m: FlatMesh = rig.mesh
	if rig.phase == "super_fold":
		rig.wall.draw_charge(m, rig.heart_point(), rig.ptime, rig.form == 1)
	var k: float = rig.k
	var blink := 0.5 + 0.5 * sin(rig.clock * 16.0)
	# The dive's arc.
	var path: PackedVector2Array = PackedVector2Array()
	var from_s := 0.0
	if rig.phase == "dive_tell": path = rig.pending
	elif rig.phase == "dive":
		path = rig.route
		from_s = rig.route_s
	if path.size() > 2:
		var half := 50.0 * k
		var centre := PackedVector2Array()
		for i in range(int(from_s / ROUTE_STEP), path.size(), 4):
			var p: Vector2 = path[i]
			if p.x < LEFT - 60.0 or p.x > RIGHT + 60.0 or p.y < TOP - 80.0 or p.y > FLOOR + 80.0: continue
			centre.append(p)
		if centre.size() > 1:
			var hws := PackedFloat32Array()
			var cs := PackedColorArray()
			for i in range(centre.size()):
				hws.append(half)
				cs.append(Color(WARN, 0.14 + 0.08 * blink))
			m.ribbon(centre, hws, cs)
			for i in range(0, centre.size() - 1, 2):
				m.line(centre[i], centre[i + 1], 2.5, Color(1.0, 0.8, 0.45, 0.45 + 0.4 * blink))
			for i in range(3, centre.size() - 1, 6):
				var dirv: Vector2 = (centre[i + 1] - centre[i]).normalized()
				var p: Vector2 = centre[i]
				var sidev := dirv.orthogonal() * 12.0
				m.polyline(PackedVector2Array([p - dirv * 8.0 + sidev, p + dirv * 6.0, p - dirv * 8.0 - sidev]), 3.0, Color(1.0, 0.85, 0.5, 0.6 + 0.35 * blink))
	# The breath's cone.
	if rig.phase == "breath_tell":
		var o: Vector2 = rig.beak_point()
		var dir: Vector2 = rig.breath_dir
		var h: float = rig.breath_half
		var l: float = rig.breath_len
		var a := o + dir.rotated(h) * l / cos(h)
		var b := o + dir.rotated(-h) * l / cos(h)
		m.tri(o, a, b, Color(WARN, 0.12 + 0.08 * blink))
		m.line(o, a, 2.5, Color(1.0, 0.8, 0.45, 0.5 + 0.4 * blink))
		m.line(o, b, 2.5, Color(1.0, 0.8, 0.45, 0.5 + 0.4 * blink))
	# Pillars' marks on the ground and up the screen.
	for pl in rig.pillars:
		var age: float = pl.age
		if age >= PILLAR_TELL: continue
		var x: float = pl.x
		var w := PILLAR_W
		var fill := age / PILLAR_TELL
		m.quad(Vector2(x - w * 0.5, TOP - 90.0), Vector2(x + w * 0.5, TOP - 90.0), Vector2(x + w * 0.5, FLOOR + 90.0), Vector2(x - w * 0.5, FLOOR + 90.0), Color(WARN, 0.1 + 0.08 * blink))
		for side in [-1.0, 1.0]:
			m.line(Vector2(x + side * w * 0.5, TOP - 90.0), Vector2(x + side * w * 0.5, FLOOR + 90.0), 2.5, Color(1.0, 0.8, 0.45, 0.45 + 0.4 * blink))
		# The ground glows hotter under it as it is about to erupt.
		m.soft(Vector2(x, FLOOR + 70.0), w * (0.5 + 0.6 * fill), Color(1.0, 0.5, 0.15, 0.5 * fill))
	# The nova: each coming ring's gap, marked from its centre.
	if not rig.rings.is_empty() and rig.phase in ["nova_tell", "nova"]:
		var rc: Vector2 = rig.ring_c
		for r in rig.rings:
			if float(r.age) >= 0.0: continue
			var gap: float = r.gap
			var soon := clampf(1.0 + float(r.age) / 1.4, 0.2, 1.0)
			for side in [-1.0, 1.0]:
				var d := Vector2.from_angle(gap + side * RING_GAP)
				m.line(rc + d * 70.0 * k, rc + d * 700.0, 2.0, Color(1.0, 0.8, 0.4, (0.25 + 0.3 * blink) * soon))
			m.arc(rc, 90.0 * k, gap + RING_GAP, gap + TAU - RING_GAP, 40, 3.0, Color(WARN, (0.3 + 0.3 * blink) * soon))
	m.flush(n)

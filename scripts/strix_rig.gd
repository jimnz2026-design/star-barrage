extends RefCounted
## The Glacial Strix, an ambush hunter of the Rime Forest. Its ice walls block the
## stare and its quills. During Long Night the owl calls three broken frost rings:
## the opening is marked before each call and stays fixed while the ring travels.
const Evolution = preload("res://scripts/evolution.gd")
const BODY = preload("res://assets/strix-body.png")
const WING_N = preload("res://assets/strix-wing_near.png")
const FACE = preload("res://assets/strix-face.png")
const HEART_TEX = preload("res://assets/strix-heart.png")
const PERCH = preload("res://assets/strix-perch.png")
## The head attaches at the neck and the wings pivot at their roots.
const BODY_O := Vector2(-100, -95)
const FACE_O := Vector2(-89, -203)
const NECK := Vector2(-19, -71)
const HEAD_CENTER := Vector2(-5, -94)
# Forward points toward screen-left and slightly toward the camera in this portrait.
const FACE_FORWARD := Vector2(-0.72, 0.694)
const WING_ROOT := Vector2(278, 203)
const PERCH_O := Vector2(-152, 98)
## Socket contours are in face texture pixels so the membranes travel with the head.
const EYES := [FACE_O + Vector2(75, 100), FACE_O + Vector2(17, 107)]
const LID_TOP := [
	[Vector2(54, 99), Vector2(61, 94), Vector2(73, 88), Vector2(85, 82), Vector2(96, 79), Vector2(102, 81), Vector2(104, 88)],
	[Vector2(10, 99), Vector2(13, 99), Vector2(16, 101), Vector2(20, 104), Vector2(24, 109)],
]
const LID_BOTTOM := [
	[Vector2(54, 100), Vector2(61, 113), Vector2(73, 119), Vector2(85, 117), Vector2(96, 111), Vector2(102, 100), Vector2(104, 89)],
	[Vector2(10, 100), Vector2(13, 109), Vector2(16, 114), Vector2(20, 116), Vector2(24, 110)],
]
const HEART := Vector2(-48, 8)
const HEART_TEX_CENTER := Vector2(29, 43)
const HEART_R := 18.0
const SCALES := [0.8, 0.84, 0.88, 0.94, 1.0]
const REST := Vector2.ZERO
const ENTER_TIME := 3.0
## Ice walls: half-size, hits they take, and how long they take to form.
const WALL_HALF := Vector2(28, 56)
const WALL_HP := 3
const WALL_FORM := 0.45
const WALLS_MAX := 6
## stare: the tell (per sector), its lock, how long the gaze freezes, how many walls form (per
## sector), how far from the ship the safe spots are and how far from its eyes the walls stand.
const STARE_TELL := [1.3, 1.3, 1.25, 1.2, 1.1]
const STARE_LOCK := 0.3
const STARE_T := 0.7
const STARE_WALLS := [3, 3, 2, 2, 2]
const SAFE_NEAR := 150.0
const SAFE_FAR := 300.0
const WALL_NEAR := 230.0
const WALL_FAR := 420.0
## feathers: the tell, how many per fan (per sector), their spread, speed and size.
const FLAP_TELL := 0.6
const FEATHERS := [5, 5, 6, 7, 7]
const FEATHER_SPREAD := 0.21
const FEATHER_SPEED := 520.0
const FEATHER_R := 9.0
## dive: the tell, its lock, how long the swoop and the climb back take, the path's half-width,
## and how long it sits ruffled.
const DIVE_TELL := 0.9
const DIVE_LOCK := 0.3
const DIVE_T := 0.6
const CLIMB_T := 0.9
const DIVE_W := 58.0
const RUFFLED_T := 1.2
## icicles: the tell, column width, speed, how many per column, and columns.
const ICE_TELL := 0.85
const ICE_LOCK := 0.3
const ICE_W := 70.0
const ICE_SPEED := 900.0
const ICE_COLUMNS := 4
const NIGHT_T := [8.7, 8.7, 8.4, 8.4, 8.1]
const HOOTS := 3
const HOOT_TELL := 0.85
const HOOT_SPEED := 705.0
const RING_HALF := 11.0
const GAP_COLOR := Color("80f3ca")
const RING_COLOR := Color("d0d7ff")

const ICE := Color(0.7, 0.9, 1.0)
const RED := Color(1.0, 0.3, 0.25)
const MINT := Color(0.5, 1.0, 0.75)
const EYE_COL := Color("ffae42")
const HIGH := Color(0.9, 0.94, 1.08)
var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
var shots: Array = []
var hurt := 0.0
var super_on := false
var stone := 0.0
## Pose.
var waist := Vector2.ZERO
var tilt := 0.0
var spread := 0.0
var crouch := 0.0
var glow := 0.0
var nod_time := 0.0
var pitch_sin := 0.0
var pitch_cos := 1.0
var skull_points := PackedVector2Array()
var skull_forward := PackedFloat32Array()
var posed_points := PackedVector2Array()
var skull_uv := PackedVector2Array()
var skull_indices := PackedInt32Array()
var skull_tint := PackedColorArray([Color.WHITE])
var head_center_forward := 0.0
var air := false
## Hazards.
var walls: Array = []
var stare_t := -1.0
var shadow_hint := Vector2.INF
var feathers: Array = []
var fans_left := 0
var dive_from := Vector2.ZERO
var dive_to := Vector2.ZERO
var dive_aim := Vector2.ZERO
var columns: Array = []
var icicles: Array = []
## LONG NIGHT.
var night := 0.0
var night_t := -1.0
var night_len := 1.0
var hoot_index := -1
var hoot_age := 0.0
var hoot_origin := Vector2.ZERO
var gap_y := 0.0
## (Its "night" event, raised on its next step: night_begin runs from the game's super plan.)
var night_new := false
var ship := Vector2.ZERO
var left_x := -1000.0
var right_x := 280.0
var top_y := -251.0
var bottom_y := 333.0
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 1717
	head_center_forward = forward_from_neck(HEAD_CENTER)
	const COLUMNS := 11
	const ROWS := 8
	for row in range(ROWS + 1):
		for col in range(COLUMNS + 1):
			var uv := Vector2(float(col) / COLUMNS, float(row) / ROWS)
			var p := FACE_O + uv * FACE.get_size()
			skull_points.append(p)
			skull_forward.append(forward_from_neck(p))
			skull_uv.append(uv)
			if row == ROWS or col == COLUMNS: continue
			var a := row * (COLUMNS + 1) + col
			var b := a + COLUMNS + 1
			skull_indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	posed_points = skull_points.duplicate()

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]
	waist = REST + Vector2(520.0, -160.0)
	spread = 1.0
	air = true

## --- pose ----------------------------------------------------------------------------------
func body_xf() -> Transform2D:
	var breathe := sin(clock * 1.5) * 0.01
	return Transform2D(tilt, Vector2(k * (1.0 + crouch * 0.06), k * (1.0 - crouch * 0.1 + breathe)), 0.0, waist + Vector2(0.0, crouch * 12.0 * k))

func face_xf() -> Transform2D:
	var neck_pos := body_xf() * NECK
	return Transform2D(Vector2.RIGHT * k, Vector2.DOWN * k, neck_pos - NECK * k)

func forward_from_neck(p: Vector2) -> float:
	var offset := p - NECK
	var cheek := (p - EYES[0]) / Vector2(65, 64)
	var beak := (p - Vector2(-58, -74)) / Vector2(24, 29)
	var depth := (38.0 * exp(-cheek.length_squared()) + 23.0 * exp(-beak.length_squared())) * smoothstep(0.0, 32.0, offset.length())
	return Vector2(offset.x, depth).dot(FACE_FORWARD)

func pitch_point(p: Vector2, forward: float) -> Vector2:
	# Rotate height and forward distance about the neck, then project into the
	# side view. The beak, cheek, and crest travel on different arcs.
	var height := p.y - NECK.y
	var advance := forward * (pitch_cos - 1.0) - height * pitch_sin
	return Vector2(p.x + FACE_FORWARD.x * advance, NECK.y + height * pitch_cos + forward * pitch_sin)

func update_nod(delta: float) -> void:
	nod_time = fmod(nod_time + delta, 2.05)
	var amount := smoothstep(0.0, 0.38, nod_time) * (1.0 - smoothstep(0.52, 1.14, nod_time))
	var angle := deg_to_rad(21.0) * amount
	var next_sin := sin(angle)
	if is_equal_approx(next_sin, pitch_sin): return
	pitch_sin = next_sin
	pitch_cos = cos(angle)
	for i in range(posed_points.size()):
		posed_points[i] = pitch_point(skull_points[i], skull_forward[i])

func wing_xf(near: bool) -> Transform2D:
	var shoulder := Vector2(35, -47) if near else Vector2(-32, -55)
	var beat := sin(clock * 7.0 + (0.0 if near else 0.47)) if air else 0.0
	var opened := smoothstep(0.0, 1.0, spread)
	var settle := 0.026 * sin(clock * 1.55 + (0.0 if near else 0.9))
	var fold := lerpf(1.95 + settle, -0.20, opened) + beat * opened * 0.24
	var lengthwise := lerpf(0.49, 0.91, opened) + beat * opened * 0.05
	var depth := lerpf(0.54, 0.80, opened)
	var pose := Transform2D(fold if near else -fold, Vector2(-lengthwise if near else lengthwise * 0.84, depth if near else depth * 0.84), beat * opened * 0.12, shoulder)
	return body_xf() * pose * Transform2D(0.0, -WING_ROOT)

func perch_xf() -> Transform2D:
	return Transform2D(0.0, Vector2(k, k), 0.0, REST)

func eye_point(i: int) -> Vector2:
	return face_xf() * pitch_point(EYES[i], forward_from_neck(EYES[i]))

## Where its gaze comes from: between its eyes.
func gaze_point() -> Vector2:
	return (eye_point(0) + eye_point(1)) * 0.5

func heart_point() -> Vector2:
	return body_xf() * HEART

## --- state ---------------------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.6, 1.4 - 0.12 * stage) * pace() * 0.85

func weak_point() -> Vector2:
	return heart_point()

func weak_radius() -> float:
	return HEART_R * k

## Ruffled on its branch after a dive.
func dazed() -> bool:
	return phase == "ruffled"

func core_open() -> bool:
	return active() and not super_on

func exposed() -> bool:
	return core_open()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not core_open(): return false
	var c := heart_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func next_attack() -> String:
	var order: Array = ["stare", "feathers", "dive"]
	if stage == 2: order = ["stare", "feathers", "dive", "feathers"]
	elif stage >= 3 and stage < 5: order = ["stare", "feathers", "icicles", "dive"]
	elif stage >= 5: order = ["stare", "icicles", "feathers", "dive"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

## (sf89) A super attack is due: it drops what it is doing (what is already out keeps going).
func cut_short() -> void:
	match phase:
		"stare_tell", "stare", "flap_tell", "flap", "ice_tell", "ice_fall":
			stare_t = -1.0
			columns.clear()
			fans_left = 0
			begin("recover")
		"dive_tell", "dive":
			# (Already climbing home: it carries on. Cut short every frame while it was due, the climb
			# restarted from where it was, its arc lifting it a little higher each time: it flew off
			# the top of the screen and never landed.)
			dive_from = waist
			begin("climb")

func stare_tell() -> float:
	return float(STARE_TELL[clampi(stage, 1, 5) - 1]) * pace()

func rest() -> Vector2:
	return REST + Vector2(0.0, sin(clock * 1.1) * 2.0)

func clamp_play(p: Vector2, margin: float = 40.0) -> Vector2:
	return Vector2(clampf(p.x, left_x + margin, right_x - margin), clampf(p.y, top_y + margin, bottom_y - margin))

## --- behaviour -----------------------------------------------------------------------------
func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	shots.clear()
	if night_new:
		night_new = false
		events.append("night")
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 79.0 - entity_pos.y
	bottom_y = 663.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	glow = maxf(0.0, glow - delta * 2.0)
	update_hazards(delta)
	var want_spread := 0.0
	var want_crouch := 0.0
	match phase:
		"enter":
			enter(delta)
			want_spread = spread
		"idle":
			waist = waist.lerp(rest(), minf(1.0, delta * 4.0))
			if timer >= 0.0 and night_t < 0.0:
				match next_attack():
					"stare":
						shadow_hint = Vector2.INF
						place_walls(int(STARE_WALLS[clampi(stage, 1, 5) - 1]))
						stare_t = -stare_tell()
						begin("stare_tell")
						events.append("walls")
					"feathers":
						fans_left = 2 if stage >= 3 else 1
						begin("flap_tell")
					"dive":
						dive_aim = clamp_play(ship, 60.0)
						begin("dive_tell")
					"icicles":
						columns.clear()
						set_columns()
						begin("ice_tell")
		"stare_tell":
			# Walls form; its eyes glow; a cold light floods the screen (their shadows left dark).
			stare_t = timer - stare_tell()
			if shadow_hint == Vector2.INF and timer >= WALL_FORM * 0.6: shadow_hint = cover_target(ship)
			glow = maxf(glow, clampf(timer / stare_tell(), 0.0, 1.0))
			if timer >= stare_tell():
				stare_t = 0.0
				begin("stare")
				events.append("stare")
		"stare":
			stare_t = timer
			glow = 1.0
			if timer >= STARE_T:
				stare_t = -1.0
				for w in walls: w.hp = int(w.hp) - 1
				begin("recover")
		"flap_tell":
			want_spread = clampf(timer / (FLAP_TELL * pace()), 0.0, 1.0)
			if timer >= FLAP_TELL * pace():
				throw_feathers()
				fans_left -= 1
				begin("flap")
		"flap":
			want_spread = 1.0 - clampf(timer / 0.3, 0.0, 1.0) * 0.4
			if timer >= 0.45:
				if fans_left > 0: begin("flap_tell", -0.0)
				else: begin("recover")
		"dive_tell":
			# It crouches while its path is marked through the ship's spot (following, then locking).
			want_crouch = 1.0
			want_spread = 0.3
			if timer < DIVE_TELL * pace() - DIVE_LOCK: dive_aim = dive_aim.lerp(clamp_play(ship, 60.0), minf(1.0, delta * 8.0))
			if timer >= DIVE_TELL * pace():
				dive_from = waist
				dive_to = dive_end()
				air = true
				begin("dive")
				events.append("dive")
		"dive":
			want_spread = 0.85
			var u := clampf(timer / DIVE_T, 0.0, 1.0)
			waist = dive_point(u)
			tilt = lerp_angle(tilt, (dive_to - dive_from).angle() - PI, minf(1.0, delta * 10.0)) * 0.35
			for w in walls:
				if w.hp > 0 and Rect2(Vector2(w.c) - WALL_HALF - Vector2(40, 40) * k, (WALL_HALF + Vector2(40, 40) * k) * 2.0).has_point(waist):
					w.hp = 0
					events.append("shatter")
			if u >= 1.0:
				dive_from = waist
				begin("climb")
		"climb":
			# It climbs back high over the field to its branch (out of reach).
			want_spread = 1.0
			air = true
			var v := clampf(timer / CLIMB_T, 0.0, 1.0)
			var p := dive_from.lerp(rest(), smoothstep(0.0, 1.0, v))
			p.y -= sin(v * PI) * 140.0
			waist = p
			tilt = lerpf(tilt, 0.0, minf(1.0, delta * 6.0))
			if v >= 1.0:
				waist = rest()
				air = false
				crouch = 0.8
				begin("ruffled")
				events.append("land")
		"ruffled":
			# Back on its branch, feathers ruffled (double damage).
			want_spread = 0.15 + 0.1 * sin(clock * 14.0)
			tilt = sin(clock * 20.0) * 0.02
			if timer >= RUFFLED_T * pace(): begin("recover")
		"ice_tell":
			want_spread = 0.5
			if timer < ICE_TELL * pace() - ICE_LOCK: set_columns(delta)
			for c in columns: c.t = timer - ICE_TELL * pace()
			if timer >= ICE_TELL * pace():
				begin("ice_fall")
				events.append("icicles")
		"ice_fall":
			# Rake the lanes from the owl outward, one falling talon per mark.
			for i in range(columns.size()):
				var c: Dictionary = columns[i]
				c.t = timer - (columns.size() - 1 - i) * 0.15
				if c.t >= 0.0 and not c.fell:
					c.fell = true
					icicles.append({"p": Vector2(float(c.x), top_y - 10.0), "dead": false})
			if timer >= 1.0:
				columns.clear()
				begin("recover")
		"recover":
			waist = waist.lerp(rest(), minf(1.0, delta * 6.0))
			if timer >= 0.5: begin("idle", idle_time())
	if night_t >= 0.0: update_night(delta)
	if night_t >= 0.0:
		# Gather the wings close before the call, then throw them open on release.
		want_spread = 0.14 + 0.83 * exp(-3.0 * absf(hoot_age - HOOT_TELL)) if hoot_age >= HOOT_TELL else 0.14
		want_crouch = clampf(hoot_age / HOOT_TELL, 0.0, 1.0) if hoot_age < HOOT_TELL else 0.0
	spread = lerpf(spread, want_spread, minf(1.0, delta * 8.0))
	crouch = lerpf(crouch, want_crouch, minf(1.0, delta * 6.0))
	if not phase in ["dive", "climb", "ruffled"]: tilt = lerpf(tilt, 0.0, minf(1.0, delta * 4.0))
	night = move_toward(night, 1.0 if night_t >= 0.0 else 0.0, delta * 1.5)
	if phase not in ["stare_tell", "stare"]:
		update_nod(delta)
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)

## --- ice walls -----------------------------------------------------------------------------
## Walls for a stare: each one shades a safe spot SAFE_NEAR..SAFE_FAR from the ship (above it, then
## below, then anywhere), never the ship's own spot, standing WALL_NEAR..WALL_FAR from its eyes.
func place_walls(n: int) -> void:
	walls = walls.filter(func(w): return int(w.hp) > 0)
	# (No more than WALLS_MAX stand at once: the oldest melt.)
	while walls.size() > maxi(0, WALLS_MAX - n): walls.pop_front()
	var e := gaze_point()
	var sides := [-1.0, 1.0, 0.0, -1.0]
	var made := 0
	for i in range(n):
		var side: float = sides[i % sides.size()]
		for attempt in range(40):
			var ang := rng.randf_range(-PI, PI)
			if side != 0.0: ang = rng.randf_range(0.25, PI - 0.25) * side
			var safe := ship + Vector2.from_angle(ang) * rng.randf_range(SAFE_NEAR, SAFE_FAR)
			safe = clamp_play(safe, 50.0)
			if safe.x > e.x - 300.0: continue
			var dist := clampf(e.distance_to(safe) * 0.5, WALL_NEAR, WALL_FAR)
			var c := e + (safe - e).normalized() * dist
			if c.y < top_y + WALL_HALF.y + 10.0 or c.y > bottom_y - WALL_HALF.y - 10.0: continue
			var ok := true
			for w in walls:
				if Vector2(w.c).distance_to(c) < 150.0: ok = false
			if not ok: continue
			# (Tested as if formed.)
			var wall := {"c": c, "hp": WALL_HP, "t": WALL_FORM, "lit": 0.0}
			if in_wall_shadow(ship, [wall]) or Rect2(c - WALL_HALF - Vector2(30, 30), (WALL_HALF + Vector2(30, 30)) * 2.0).has_point(ship): continue
			if not in_wall_shadow(safe, [wall]): continue
			wall.t = 0.0
			walls.append(wall)
			made += 1
			break
	if made == 0:
		# (Always at least one: shading a spot straight above or below the ship.)
		var safe2 := clamp_play(ship + Vector2(0.0, -220.0 if ship.y > (top_y + bottom_y) * 0.5 else 220.0), 50.0)
		walls.append({"c": e + (safe2 - e).normalized() * WALL_NEAR, "hp": WALL_HP, "t": 0.0, "lit": 0.0})

## Is `p` behind one of `list`'s walls, as seen from its eyes (or inside one)?
func in_wall_shadow(p: Vector2, list: Array = []) -> bool:
	var e := gaze_point()
	for w in (list if not list.is_empty() else walls):
		if int(w.hp) <= 0 or float(w.t) < WALL_FORM * 0.6: continue
		var r := Rect2(Vector2(w.c) - WALL_HALF, WALL_HALF * 2.0)
		if r.has_point(p): return true
		var cs := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
		for i in range(4):
			if Geometry2D.segment_intersects_segment(e, p, cs[i], cs[(i + 1) % 4]) != null: return true
	return false

## A wall's shadow as a polygon (its two outermost corners as seen from its eyes, cast away).
func shadow_poly(w: Dictionary) -> PackedVector2Array:
	var e := gaze_point()
	var r := Rect2(Vector2(w.c) - WALL_HALF, WALL_HALF * 2.0)
	var cs := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]
	var mid := (Vector2(w.c) - e).angle()
	var lo := 9.0
	var hi := -9.0
	var a_lo := Vector2.ZERO
	var a_hi := Vector2.ZERO
	for c in cs:
		var a := angle_difference(mid, (c - e).angle())
		if a < lo:
			lo = a
			a_lo = c
		if a > hi:
			hi = a
			a_hi = c
	return PackedVector2Array([a_lo, a_hi, a_hi + (a_hi - e).normalized() * 2500.0, a_lo + (a_lo - e).normalized() * 2500.0])

## --- attacks -------------------------------------------------------------------------------
func throw_feathers() -> void:
	var n: int = FEATHERS[clampi(stage, 1, 5) - 1]
	var from := body_xf() * Vector2(-60, -40)
	var aim := (ship - from).angle()
	for i in range(n):
		var a := aim + (i - (n - 1) * 0.5) * FEATHER_SPREAD
		var bend := (i - (n - 1) * 0.5) * 0.12
		feathers.append({"p": from, "v": Vector2.from_angle(a) * FEATHER_SPEED, "bend": bend, "age": 0.0, "dead": false})
	events.append("feathers")

## The swoop: from its branch down through the locked spot and on toward the left edge.
func dive_end() -> Vector2:
	var d := (dive_aim - waist).normalized()
	var p := dive_aim + d * 260.0
	return clamp_play(p, 40.0)

func swoop(start: Vector2, target: Vector2, finish: Vector2, u: float) -> Vector2:
	# Ease out of a high shoulder into a shallow climb. Pass through the locked
	# position at t=.70 so the ship can dodge the position it actually saw.
	if u < 0.7:
		var t := u / 0.7
		return start.bezier_interpolate(start + Vector2(-100, -60), target + (start - target) * 0.32, target, t)
	var v := (u - 0.7) / 0.3
	return target.bezier_interpolate(target + (finish - target) * 0.34, finish + Vector2(45, 16), finish, v)

func dive_point(u: float) -> Vector2:
	return swoop(dive_from, dive_aim, dive_to, u)

## The icicles' columns: at the ship and spread across the field (kept on the playfield).
func set_columns(delta: float = 1.0) -> void:
	var c := clampf(ship.x, left_x + 80.0, right_x - 420.0)
	var spacing := 165.0
	var left := left_x + 60.0
	var right := right_x - 360.0
	var first := clampf(c - roundf((c - left) / (right - left) * (ICE_COLUMNS - 1)) * spacing, left, right - (ICE_COLUMNS - 1) * spacing)
	var xs: Array[float] = []
	for i in range(ICE_COLUMNS): xs.append(first + spacing * i)
	if columns.is_empty():
		for i in range(ICE_COLUMNS): columns.append({"x": xs[i], "t": -9.0, "fell": false})
	else:
		for i in range(columns.size()): columns[i].x = lerpf(float(columns[i].x), float(xs[i]), minf(1.0, delta * 8.0))

func update_hazards(delta: float) -> void:
	for w in walls:
		w.t = float(w.t) + delta
	var broke := walls.filter(func(w): return int(w.hp) <= 0)
	if not broke.is_empty(): events.append("shatter")
	walls = walls.filter(func(w): return int(w.hp) > 0)
	for f in feathers:
		f.age += delta
		if f.age < 0.6: f.v = Vector2(f.v).rotated(float(f.bend) * delta)
		f.p = Vector2(f.p) + Vector2(f.v) * delta
		for w in walls:
			if Rect2(Vector2(w.c) - WALL_HALF, WALL_HALF * 2.0).has_point(f.p) and float(w.t) > WALL_FORM * 0.6:
				f.dead = true
				w.hp = int(w.hp) - 1
				events.append("thunk")
				break
	feathers = feathers.filter(func(f): return not f.dead and Vector2(f.p).x > left_x - 60.0 and Vector2(f.p).y > top_y - 60.0 and Vector2(f.p).y < bottom_y + 60.0)
	for ic in icicles:
		ic.p = Vector2(ic.p) + Vector2(0.0, ICE_SPEED) * delta
		for w in walls:
			if Rect2(Vector2(w.c) - WALL_HALF, WALL_HALF * 2.0).has_point(ic.p) and float(w.t) > WALL_FORM * 0.6:
				ic.dead = true
				w.hp = int(w.hp) - 1
				events.append("thunk")
				break
	icicles = icicles.filter(func(ic): return not ic.dead and Vector2(ic.p).y < bottom_y + 40.0)

## --- LONG NIGHT ----------------------------------------------------------------------------
func night_begin(length: float) -> void:
	night_t = 0.0
	night_len = length
	walls.clear()
	columns.clear()
	feathers.clear()
	icicles.clear()
	stare_t = -1.0
	night_new = true
	cue_hoot(0)

func cue_hoot(index: int) -> void:
	hoot_index = index
	hoot_origin = gaze_point()
	var low := top_y + 108.0
	var high := bottom_y - 108.0
	# Give the pilot a reachable change of altitude, including at the screen edges.
	var stride := 96.0 + 12.0 * stage
	var next_y := ship.y - stride if index % 2 == 0 else ship.y + stride
	if next_y < low or next_y > high:
		next_y = 2.0 * ship.y - next_y
	gap_y = clampf(next_y, low, high)
	hoot_age = 0.0

func end_night() -> void:
	night_t = -1.0
	hoot_index = -1

func update_night(delta: float) -> void:
	night_t += delta
	var beat := night_len / float(HOOTS)
	var index := mini(HOOTS - 1, int(night_t / beat))
	if index != hoot_index: cue_hoot(index)
	var age := night_t - index * beat
	if hoot_age < HOOT_TELL and age >= HOOT_TELL: events.append("hoot")
	hoot_age = age
	glow = maxf(glow, clampf(hoot_age / HOOT_TELL, 0.0, 1.0) if hoot_age < HOOT_TELL else exp(-4.0 * (hoot_age - HOOT_TELL)))

func ring_radius() -> float:
	return maxf(0.0, hoot_age - HOOT_TELL) * HOOT_SPEED

func gap_half() -> float:
	return 75.0 - 4.0 * (stage - 1)

func ring_hits(p: Vector2, pad: float) -> bool:
	if hoot_index < 0 or hoot_age < HOOT_TELL or p.x > hoot_origin.x + pad: return false
	if absf(p.y - gap_y) + pad < gap_half(): return false
	return absf(p.distance_to(hoot_origin) - ring_radius()) <= RING_HALF + pad

## --- contact -------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	if phase == "climb": return false
	var lp := body_xf().affine_inverse() * p
	var pk := pad / k
	if Vector2(lp.x / 88.0, (lp.y - 14.0) / 104.0).length() < 1.0 + pk / 90.0: return true
	var head := face_xf().affine_inverse() * p - pitch_point(HEAD_CENTER, head_center_forward)
	if (head / Vector2(88, 64)).length() < 1.0 + pk / 64.0: return true
	return false

## Does anything of it hurt a ship at local `p`? (The night's light is dealt here too.)
func hurts(p: Vector2, pad: float) -> bool:
	if not active(): return false
	if body_hit(p, pad): return true
	if stare_t >= 0.0 and stare_t < STARE_T and not in_wall_shadow(p) and not body_hit(p, 0.0): return true
	for f in feathers:
		if p.distance_to(Vector2(f.p)) < FEATHER_R + pad: return true
	for ic in icicles:
		if absf(p.x - Vector2(ic.p).x) < 12.0 + pad and absf(p.y - Vector2(ic.p).y) < 26.0 + pad: return true
	if ring_hits(p, pad): return true
	return false

## For the autopilot: how dangerous local point `c` is.
func threat(c: Vector2) -> float:
	var d := 0.0
	if body_hit(c, 34.0): d += 3.0
	if stare_t > -9.0 and phase in ["stare_tell", "stare"] and not in_wall_shadow(c): d += 6.0
	for f in feathers:
		var rel: Vector2 = c - Vector2(f.p)
		var v: Vector2 = Vector2(f.v).normalized()
		if rel.dot(v) > -20.0 and absf(rel.cross(v)) < FEATHER_R + 36.0: d += 4.0
	if phase in ["dive_tell", "dive"]:
		var from := waist if phase == "dive_tell" else dive_from
		var to := dive_end() if phase == "dive_tell" else dive_to
		var prev := from
		for i in range(1, 7):
			var next := swoop(from, dive_aim, to, i / 6.0)
			if Geometry2D.get_closest_point_to_segment(c, prev, next).distance_to(c) < DIVE_W * k + 40.0:
				d += 6.0
				break
			prev = next
	for col in columns:
		if not col.fell and absf(c.x - float(col.x)) < ICE_W * 0.5 + 30.0: d += 5.0
	for ic in icicles:
		var off: Vector2 = c - Vector2(ic.p)
		if absf(off.x) < 40.0 and off.y > -35.0 and off.y < ICE_SPEED * 0.45: d += 5.0
	if night_t >= 0.0 and absf(c.y - gap_y) > gap_half() - 15.0:
		var ahead := c.distance_to(hoot_origin) - ring_radius()
		if ahead > -35.0 and ahead < HOOT_SPEED * 0.6: d += 6.0
	return d

## Aim for a wall shadow during the stare, or the marked opening during a hoot.
func cover_target(p: Vector2) -> Vector2:
	if night_t >= 0.0: return Vector2(p.x, gap_y)
	if not phase in ["stare_tell", "stare"]: return Vector2.INF
	var e := gaze_point()
	var best := Vector2.INF
	var best_d := INF
	for w in walls:
		if int(w.hp) <= 0: continue
		var c: Vector2 = w.c
		var d := (c - e).normalized()
		var side := d.orthogonal()
		for along in [90.0, 140.0, 200.0, 270.0]:
			for off in [-0.5, 0.0, 0.5]:
				var q: Vector2 = c + d * along + side * off * WALL_HALF.y * (along / 120.0)
				if q.x < left_x + 50.0 or q.x > right_x - 300.0 or q.y < top_y + 40.0 or q.y > bottom_y - 40.0: continue
				if Rect2(c - WALL_HALF - Vector2(24, 24), (WALL_HALF + Vector2(24, 24)) * 2.0).has_point(q): continue
				if not in_wall_shadow(q, [w]): continue
				var dd := q.distance_to(p)
				if dd < best_d:
					best_d = dd
					best = q
	return best

## --- entrance ------------------------------------------------------------------------------
func enter(delta: float) -> void:
	var t := timer
	if t < 1.6:
		# It glides in from the right on spread wings.
		var u := smoothstep(0.0, 1.0, t / 1.6)
		waist = (REST + Vector2(520.0, -160.0)).lerp(rest(), u)
		waist.y -= sin(u * PI) * 40.0
		spread = 1.0
		air = true
	else:
		air = false
		waist = waist.lerp(rest(), minf(1.0, delta * 6.0))
		spread = lerpf(spread, 0.0, minf(1.0, delta * 4.0))
		if t - delta < 2.2 and t >= 2.2:
			glow = 1.0
			events.append("eyes")
	if t >= ENTER_TIME:
		events.append("ready")
		begin("idle", idle_time())

## --- drawing -------------------------------------------------------------------------------
static func part(n: Node2D, xf: Transform2D, tex: Texture2D, origin: Vector2, c: Color, shake: Vector2) -> void:
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf)
	n.draw_texture(tex, origin, c)
	n.draw_set_transform(Vector2.ZERO)

static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var stage: int = rig.stage
	if stage >= 5: tint = tint * HIGH
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * rig.hurt * 4.0
	var k: float = rig.k
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	draw_night(n, rig)
	if stage >= 5:
		Evolution.aura(n, rig.heart_point(), 340.0 * k, Color(0.6, 0.85, 1.0), rig.clock, grow)
	draw_frost_light(n, rig)
	draw_walls(n, rig)
	part(n, rig.perch_xf(), PERCH, PERCH_O, tint * Color(0.9, 0.92, 1.0), Vector2.ZERO)
	part(n, rig.wing_xf(false), WING_N, Vector2.ZERO, tint * Color(0.55, 0.64, 0.79), shake)
	part(n, rig.body_xf(), BODY, BODY_O, tint, shake)
	draw_heart(n, rig, shake)
	part(n, rig.wing_xf(true), WING_N, Vector2.ZERO, tint, shake)
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * rig.face_xf())
	rig.skull_tint[0] = tint
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), rig.skull_indices, rig.posed_points, rig.skull_tint, rig.skull_uv, PackedInt32Array(), PackedFloat32Array(), FACE.get_rid())
	n.draw_set_transform(Vector2.ZERO)
	draw_eyes(n, rig, shake)
	draw_marks(n, rig)
	draw_shots(n, rig)
	draw_hoot(n, rig)

## Local glints build on the painted sockets as the owl charges its attacks.
static func draw_eyes(n: Node2D, rig: RefCounted, shake: Vector2) -> void:
	var glow: float = rig.glow
	var blink := maxf(0.0, 1.0 - absf(fmod(rig.clock, 4.6) - 3.9) / 0.11) if glow < 0.05 else 0.0
	if glow < 0.02 and blink <= 0.0: return
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * rig.face_xf())
	for i in range(EYES.size()):
		if blink > 0.02:
			var rim := PackedVector2Array(LID_TOP[i])
			for j in range(rim.size() - 1, -1, -1):
				rim.append(LID_TOP[i][j].lerp(LID_BOTTOM[i][j], blink))
			for j in range(rim.size()):
				var p := FACE_O + rim[j]
				rim[j] = rig.pitch_point(p, rig.forward_from_neck(p))
			n.draw_colored_polygon(rim, Color(0.18, 0.23, 0.34, 0.95))
		elif glow >= 0.02:
			var eye: Vector2 = rig.pitch_point(EYES[i], rig.forward_from_neck(EYES[i]))
			var r := 17.0 if i == 0 else 5.0
			n.draw_circle(eye, r * 1.35, Color(EYE_COL, 0.14 * glow))
			n.draw_circle(eye + Vector2(0.46, -0.5) * r, r * 0.19, Color(1.0, 0.92, 0.70, 0.85 * glow))
	n.draw_set_transform(Vector2.ZERO)

static func draw_heart(n: Node2D, rig: RefCounted, shake: Vector2) -> void:
	var open: float = (1.0 - rig.stone) if rig.active() else 0.0
	if open < 0.02: return
	var shine: float = 1.0 + 0.08 * sin(rig.clock * 5.0) + 0.55 * clampf(rig.hurt / 0.25, 0.0, 1.0)
	part(n, rig.body_xf(), HEART_TEX, HEART - HEART_TEX_CENTER, Color(shine, shine, shine, open), shake)

## An ice wall: a translucent block of frozen air, forming, cracking.
static func draw_walls(n: Node2D, rig: RefCounted) -> void:
	for w in rig.walls:
		var form: float = clampf(float(w.t) / WALL_FORM, 0.0, 1.0)
		if form < 0.08: continue
		var c: Vector2 = w.c
		var h := WALL_HALF * Vector2(1.0, form)
		# A slab of clear ice with a jagged crown, frosted at its foot, a bright facet down its face.
		var top := PackedVector2Array([c + Vector2(-h.x, -h.y + 10.0 * form), c + Vector2(-h.x * 0.45, -h.y), c + Vector2(h.x * 0.1, -h.y + 7.0 * form), c + Vector2(h.x * 0.55, -h.y - 3.0 * form), c + Vector2(h.x, -h.y + 9.0 * form), c + Vector2(h.x, h.y - 5.0 * form), c + Vector2(h.x * 0.3, h.y), c + Vector2(-h.x * 0.4, h.y - 3.0 * form), c + Vector2(-h.x, h.y - 6.0 * form)])
		n.draw_colored_polygon(top, Color(0.7, 0.9, 1.0, 0.42 * form))
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(-h.x, h.y * 0.35), c + Vector2(h.x, h.y * 0.45), c + Vector2(h.x, h.y - 5.0 * form), c + Vector2(h.x * 0.3, h.y), c + Vector2(-h.x * 0.4, h.y - 3.0 * form), c + Vector2(-h.x, h.y - 6.0 * form)]), Color(0.92, 0.97, 1.0, 0.35 * form))
		var ring := top.duplicate()
		ring.append(top[0])
		n.draw_polyline(ring, Color(0.92, 1.0, 1.0, 0.9 * form), 2.0)
		n.draw_line(c + Vector2(-h.x * 0.45, -h.y + 4.0), c + Vector2(-h.x * 0.1, h.y - 6.0), Color(1, 1, 1, 0.55 * form), 3.0)
		n.draw_line(c + Vector2(h.x * 0.55, -h.y + 2.0), c + Vector2(h.x * 0.25, -h.y * 0.2), Color(1, 1, 1, 0.35 * form), 2.0)
		var hp: int = w.hp
		if hp < WALL_HP:
			# Cracks: more for each hit taken.
			for j in range(WALL_HP - hp):
				var a := c + Vector2(-h.x * 0.6 + j * 14.0, -h.y * 0.5 + j * 20.0)
				n.draw_polyline(PackedVector2Array([a, a + Vector2(12, 14), a + Vector2(4, 30), a + Vector2(18, 44)]), Color(0.2, 0.3, 0.45, 0.8), 2.0)

## The stare: a cold light over the screen, the walls' shadows left dark (outlined in mint: safe).
static func draw_frost_light(n: Node2D, rig: RefCounted) -> void:
	if not rig.phase in ["stare_tell", "stare"]: return
	var tell: float = rig.stare_tell()
	var u: float = 1.0 if rig.phase == "stare" else clampf(rig.timer / tell, 0.0, 1.0)
	var locked: bool = rig.phase == "stare" or rig.timer >= tell - STARE_LOCK
	var full := Rect2(Vector2(rig.left_x, rig.top_y), Vector2(rig.right_x - rig.left_x, rig.bottom_y - rig.top_y))
	var col := Color(0.85, 0.96, 1.0, 0.18 + 0.2 * u) if not locked else Color(1.0, 1.0, 1.0, 0.3 + 0.25 * float(rig.phase == "stare"))
	# The light floods everywhere but the walls' shadows.
	var lit := [PackedVector2Array([full.position, Vector2(full.end.x, full.position.y), full.end, Vector2(full.position.x, full.end.y)])]
	for w in rig.walls:
		if float(w.t) < WALL_FORM * 0.6: continue
		lit = cut(lit, rig.shadow_poly(w))
	for poly in lit: n.draw_colored_polygon(poly, col)
	for w in rig.walls:
		if float(w.t) < WALL_FORM * 0.6: continue
		var sh: PackedVector2Array = rig.shadow_poly(w)
		n.draw_line(sh[0], sh[3], Color(MINT, 0.75), 2.0)
		n.draw_line(sh[1], sh[2], Color(MINT, 0.75), 2.0)

	if rig.phase == "stare_tell":
		var target: Vector2 = rig.shadow_hint
		if target != Vector2.INF:
			var pos := Vector2(clampf(target.x, rig.left_x + 70.0, rig.right_x - 130.0), clampf(target.y, rig.top_y + 32.0, rig.bottom_y - 8.0))
			n.draw_string_outline(ThemeDB.fallback_font, pos, "HIDE IN SHADOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color("132835"))
			n.draw_string(ThemeDB.fallback_font, pos, "HIDE IN SHADOW", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MINT)

## `polys` with `hole` cut out of them (the light minus a wall's shadow).
static func cut(polys: Array, hole: PackedVector2Array) -> Array:
	var out: Array = []
	for p in polys:
		for q in Geometry2D.clip_polygons(p, hole):
			# (Slivers that cannot be filled are dropped.)
			if q.size() >= 3 and not Geometry2D.triangulate_polygon(q).is_empty(): out.append(q)
	return out

## The dive's path, the icicles' columns.
static func draw_marks(n: Node2D, rig: RefCounted) -> void:
	var k: float = rig.k
	var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
	if rig.phase == "dive_tell":
		var locked: bool = rig.timer >= DIVE_TELL * rig.pace() - DIVE_LOCK
		var col := Color(1, 1, 1, 0.85) if locked else Color(RED, 0.85)
		var a: Vector2 = rig.waist
		var m: Vector2 = rig.dive_aim
		var e: Vector2 = rig.dive_end()
		var last := a
		for i in range(1, 19):
			var point: Vector2 = rig.swoop(a, m, e, i / 18.0)
			var side := (point - last).normalized().orthogonal() * DIVE_W * k
			n.draw_colored_polygon(PackedVector2Array([last + side, point + side, point - side, last - side]), Color(RED, 0.11))
			n.draw_line(last + side, point + side, Color(col, 0.55), 2.0, true)
			n.draw_line(last - side, point - side, Color(col, 0.55), 2.0, true)
			last = point
		n.draw_arc(m, 22.0 * k, 0.25, TAU - 0.25, 26, col, 2.5, true)
	for c in rig.columns:
		var x: float = c.x
		var t2: float = c.t
		var locked2 := t2 >= -ICE_LOCK
		var col2 := Color(1, 1, 1, 0.85) if locked2 else Color(RED, 0.8)
		if c.fell: continue
		var r := Rect2(Vector2(x - ICE_W * 0.5, rig.top_y), Vector2(ICE_W, rig.bottom_y - rig.top_y))
		n.draw_rect(r, Color(RED, 0.08 + 0.05 * blink) if t2 < 0.0 else Color(0.8, 0.95, 1.0, 0.12))
		n.draw_line(r.position, r.position + Vector2(0, r.size.y), col2, 2.0)
		n.draw_line(r.position + Vector2(r.size.x, 0), r.end, col2, 2.0)

## Feathers and icicles.
static func draw_shots(n: Node2D, rig: RefCounted) -> void:
	for f in rig.feathers:
		var p: Vector2 = f.p
		var d: Vector2 = Vector2(f.v).normalized()
		var side := d.orthogonal() * 7.0
		n.draw_colored_polygon(PackedVector2Array([p + d * 16.0, p + side, p - d * 22.0 + side * 0.7, p - d * 13.0, p - d * 18.0 - side, p - side]), Color("9cb8d9"))
		n.draw_line(p - d * 14.0, p + d * 16.0, Color(0.5, 0.7, 0.95), 1.5)
	for ic in rig.icicles:
		var q: Vector2 = ic.p
		n.draw_colored_polygon(PackedVector2Array([q + Vector2(-9, -21), q + Vector2(3, -27), q + Vector2(10, -15), q + Vector2(7, 5), q + Vector2(-4, 26), q + Vector2(-2, 4)]), Color("8eb7d9"))
		n.draw_line(q + Vector2(-3, -24), q + Vector2(0, 20), Color(1, 1, 1, 0.8), 2.0)

## LONG NIGHT: the dark over the field.
static func draw_night(n: Node2D, rig: RefCounted) -> void:
	var nt: float = rig.night
	if nt <= 0.0: return
	var full := Rect2(Vector2(rig.left_x, rig.top_y), Vector2(rig.right_x - rig.left_x, rig.bottom_y - rig.top_y))
	n.draw_rect(full, Color(0.01, 0.02, 0.06, 0.48 * nt))

## Draw only the two solid sections. Their cut ends and the pilot's guide use the
## same heights as ring_hits, so the opening never moves after the cue.
static func draw_hoot(n: Node2D, rig: RefCounted) -> void:
	if rig.hoot_index < 0: return
	var origin: Vector2 = rig.hoot_origin
	var half: float = rig.gap_half()
	var cy: float = rig.gap_y
	var x: float = clampf(rig.ship.x, rig.left_x + 80.0, origin.x - 120.0)
	var cue: float = clampf(rig.hoot_age / HOOT_TELL, 0.0, 1.0)
	for sign_y in [-1.0, 1.0]:
		var y: float = cy + float(sign_y) * half
		var tip := Vector2(x, y)
		var bracket := PackedVector2Array([tip + Vector2(-14, sign_y * 8), tip, tip + Vector2(14, sign_y * 8)])
		n.draw_polyline(bracket, Color("173e46"), 7.0, true)
		n.draw_polyline(bracket, GAP_COLOR, 3.5, true)
	if rig.hoot_age < HOOT_TELL:
		var label: String = "FLY THROUGH THE GAP" if rig.hoot_index == 0 else "GAP  %d / %d" % [rig.hoot_index + 1, HOOTS]
		var pos := Vector2(x + 20.0, cy + 6.0)
		n.draw_string_outline(ThemeDB.fallback_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color("112333"))
		n.draw_string(ThemeDB.fallback_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GAP_COLOR)
		n.draw_arc(origin, 10.0 + 38.0 * (1.0 - cue), 0, TAU, 36, Color(RING_COLOR, 0.8), 2.0, true)
	var radius: float = rig.ring_radius()
	if radius < 2.0: return
	var lo := asin(clampf((cy - half - origin.y) / radius, -1.0, 1.0))
	var hi := asin(clampf((cy + half - origin.y) / radius, -1.0, 1.0))
	for span: Vector2 in [Vector2(-PI * 0.5, lo), Vector2(hi, PI * 0.5)]:
		if span.y - span.x < 0.002: continue
		var a := PI - span.y
		var b := PI - span.x
		var steps := maxi(6, ceili((b - a) * sqrt(radius) * 0.75))
		n.draw_arc(origin, radius, a, b, steps, Color("454682"), RING_HALF * 2.0, true)
		n.draw_arc(origin, radius + 3.0, a, b, steps, RING_COLOR, 4.0, true)
		var edge := span.y if span.x < -1.57 else span.x
		if absf(edge) < PI * 0.5 - 0.001:
			var along := Vector2(-cos(edge), sin(edge))
			var cap := origin + along * radius
			n.draw_line(cap - along * RING_HALF, cap + along * RING_HALF, GAP_COLOR, 5.0, true)
		# Short barbs hug the solid wave and echo the outline of its flight feathers.
		var barb_start := ceili(a / 0.095)
		var barb_end := floori(b / 0.095)
		for j in range(barb_start, barb_end + 1):
			var normal := Vector2.from_angle(j * 0.095)
			var root := origin + normal * (radius + 3.0)
			n.draw_line(root, root - normal * 12.0 + normal.orthogonal() * 5.0, Color("abacdf"), 2.0, true)

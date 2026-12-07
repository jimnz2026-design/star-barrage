extends RefCounted
## The Cantor (World 15 boss, sf120; sf121 a chameleon-frog, Jim: "Make it a hybrid of a chameleon
## and a frog, the tongue is always out rolled and will just straighten out when attacking" and
## "Put the core on the chameleon eyes"): a colossal crystal chameleon-frog of the Singing Fen on
## Prismara. 2.5D like the Scuttle Dread: its body (head, casque and torso in one sprite) and its jaw
## are modelled and lit in 3D offline (scratchpad w15/cantor15.py) and rigged here in 2D; its turret
## eyes, tongue (kept in its mouth until it strikes), curled tail, gripping legs and throat sac are
## drawn live. Quartz organ pipes
## grow from its back and a crystal tuning fork crowns its casque; its skin shifts colour.
## Weak point: its chameleon eye (one, seen side on), a turret that swivels to follow the ship (its
## pupil glows), bare all fight except through its super attack; double damage
## while its tongue is stuck after a lash and while it is winded after a leap.
##
## Entrance, "It sings" (3.2 s, harmless): it leaps in from the right and lands with a splash, then
## swells its sac and sings one note; its pipes light one by one.
## Attacks (every one marked first; every mark turns white when it locks):
##   tongue: its jaw drops and a dashed lane runs from its mouth toward the ship, following it until
##     it locks; its tongue lashes down the lane and sticks at the end for a moment (double damage),
##     then snaps back. From sector 4 it lashes twice.
##   leap: it crouches while the ground where it will land is marked (following the ship, then
##     locking); it leaps, lands there, and a shock wave rolls along the floor both ways. It sits
##     there winded (double damage), then hops home. From sector 3 it leaps twice before resting.
##   echo (sector 2+): it sings three notes (four in sector 5): each one marks a lane across the
##     screen with its number; then it sings them back in the same order, each lane turning white
##     just before a sound beam fills it.
##   rings (sector 3+): its sac swells, then rings of sound spread from it, each with a gap; the
##     first gap is where the ship is, each next one a little round.
##   hail (sector 5): its pipes light one by one while three columns are marked; crystal shards fall
##     down them.
## GRAND CHORUS (super attack): it flings a giant crystal tuning fork into the sky and they sing a
## duet. Their two voices interfere across the screen: on every beat the loud bands (pink) hurt and
## the quiet bands (thin mint lines) are safe. The bands drift between beats; after each verse the
## fork flies to a new spot and the pattern changes.
const Duet = preload("res://scripts/cantor_duet.gd")
const CombatArt = preload("res://scripts/combat_art.gd")
const Evolution = preload("res://scripts/evolution.gd")
const BODY = preload("res://assets/cantor-body.png")
const JAW = preload("res://assets/cantor-jaw.png")
const THIGH = preload("res://assets/cantor-thigh.png")
const SHIN = preload("res://assets/cantor-shin.png")
const TONGUE_SKIN = preload("res://assets/cantor-tongue-skin.png")
const TONGUE_PAD = preload("res://assets/cantor-tongue-pad.png")
const VOCAL_SAC = preload("res://assets/cantor-sac.png")
const EYE_SKIN = preload("res://assets/cantor-eye-skin.png")
const IRIS = preload("res://assets/cantor-iris.png")
## Sprite offsets (scratchpad w15/cantor.json).
const BODY_O := Vector2(-302, -354)
const JAW_O := Vector2(-168, -14)
## Points in the body sprite's pixels.
const PIPES := [Vector2(-19.8, -246), Vector2(32.3, -304), Vector2(82.8, -338), Vector2(123.6, -297), Vector2(162.2, -240)]
const FORK := [Vector2(-128, -326), Vector2(-82, -328)]
const EYES := [Vector2(-158, -192), Vector2(-130, -198)]
const HINGE := Vector2(-118, -110)
## In the jaw's pixels: its mouth (where the tongue comes out) and where the sac hangs.
const MOUTH := Vector2(-150, -2)
const SAC_AT := Vector2(-70, 30)

const GROUND := 8.0
const SCALES := [0.8, 0.85, 0.9, 0.95, 1.0]
const REST := Vector2(90.0, 8.0)
const ENTER_TIME := 3.2
const SAC_RADIUS := 26.0
## The core: its near eye turret's radius.
const EYE_RADIUS := 23.0
## (sf124, Jim: "put it here, then he tilts his head and follow the ship when he attacks", "like a
## real frog", "make it look rolled inside the mouth", "it should be coming from the throat, not from
## the lips") Its tongue grows from its throat (THROAT) and lies rolled up inside its mouth (COIL_AT),
## both on the line midway between its jaws (in the jaw's pixels, from the hinge). To strike it tilts
## its head after the ship and opens its mouth (the roll shows in the gap); the roll comes forward
## past its lips (LIPS), then unrolls down the lane like a yo-yo, the tongue running from its throat
## out between its lips; it sticks, rolls back up and goes back in, and its mouth closes. The roll's
## radius (in its mouth / out in the open), the rolled tongue's width, how long it takes to come
## forward and unroll, roll back, and the mouth closing after.
const THROAT := Vector2(-24, -4)
const COIL_AT := Vector2(-78, -2)
const LIPS := Vector2(-148, -6)
const ROLL_W := 7.0
const COIL_IN := 17.0
const COIL_OUT := 26.0
## (Out of unroll 0..1, the first part brings the roll forward to its lips.)
const COME_FORWARD := 0.2
const ROLL_OUT_T := 0.24
const ROLL_IN_T := 0.22
const DROP_T := 0.25
## How far it can tilt its head after the ship (rad, up / down), about a point over its haunch.
const REAR_UP := 0.6
const REAR_DOWN := 0.35
const REAR_PIVOT := Vector2(150, -10)
## (A lash cut short rolls back up at this rate.)
const UNROLL_RATE := 4.0
const TONGUE_TELL := 0.85
const TONGUE_LOCK := 0.3
const TONGUE_W := 22.0
const TONGUE_SPEED := 3000.0
const TONGUE_MAX := 900.0
const TONGUE_STUCK := 0.7
const LEAP_TELL := 1.0
const LEAP_LOCK := 0.3
const LEAP_TIME := 0.8
const LEAP_HIGH := 300.0
const WINDED_T := 1.4
const WAVE_H := 110.0
const WAVE_SPEED := 620.0
const LANE_H := 70.0
const NOTE_GAP := 0.5
const ECHO_GAP := 0.55
const ECHO_LOCK := 0.3
const BEAM_T := 0.3
const RING_TELL := 0.8
const RING_GAP := 0.45
const RING_SPEED := 330.0
const RING_W := 20.0
const HAIL_TELL := 0.9
const HAIL_LOCK := 0.3
const HAIL_W := 80.0
const HAIL_SPEED := 950.0
## GRAND CHORUS: the voices' wavelength, how long the fork flies, the pattern fades in, a beat's
## warning and how long it hurts.
const WAVE_L := 150.0
const FORK_FLY := 0.7
const TUNE_T := 0.8
const BEAT_WARN := 0.3
const BEAT_HURT := 0.15
## Loud enough to hurt: cos(2π·phase) above this (the quiet side is a bit wider than the loud).
const LOUD := 0.2
const RED := Color(1.0, 0.3, 0.25)
const SAC_COL := Color(1.0, 0.55, 0.95)
const LOUD_COL := Color(1.0, 0.36, 0.62)
const QUIET_COL := Color(0.5, 1.0, 0.75)
const NOTE_COLS := [Color(1.0, 0.55, 0.75), Color(1.0, 0.82, 0.35), Color(0.5, 0.82, 1.0), Color(0.8, 0.6, 1.0)]
## (sf125, Jim: "fix the leg colors, paint it same with the body") Its live-drawn parts (legs, feet,
## tail, eye turret) take the body sprite's greens: the skin, its darker teal-green bars, and the
## far side in shade.
const SKIN := Color(0.29, 0.45, 0.29)
const FAR := Color(0.62, 0.66, 0.64)
## The middle form cools to jade; the High Cantor takes on its fen's amethyst cast.
const JADE := Color(0.86, 1.02, 1.08)
const HIGH := Color(0.86, 0.8, 1.0)
## Evolution growths in body pixels: [x, y, angle_deg, size, from_stage, piece]. Crystal clusters
## push out of its back and brow sector by sector.
const GROWTHS := [
	[-40, -196, 250, 0.6, 2, "cluster"], [180, -150, 300, 0.6, 2, "cluster"],
	[-196, -180, 240, 0.55, 3, "cluster"], [110, -186, 280, 0.6, 3, "cluster"],
	[-6, -192, 265, 0.6, 4, "cluster"], [200, -120, 320, 0.55, 4, "spike"],
	[-176, -196, 260, 0.75, 5, "horn"], [56, -194, 275, 0.8, 5, "horn"],
]

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Shots for the game to fire: {kind: "hail", from, v} (local).
var shots: Array = []
var hurt := 0.0
var super_on := false
var stone := 0.0
var cut := false
## Pose.
var waist := Vector2.ZERO
var squash := 0.0
var tilt := 0.0
var jaw := 0.0
var swell := 0.0
var glow := 0.0
var pipes_lit := 0.0
var air := false
## Attacks.
var aim := Vector2.ZERO
var lane_dir := Vector2.LEFT
var tongue_len := 0.0
## 0 rolled up in its mouth, 1 out straight down its lane.
var unroll := 0.0
## Its head tilted after the ship (rad; up is positive), about REAR_PIVOT.
var rear := 0.0
## Where its eye turret points (it follows the ship).
var eye_dir := Vector2.LEFT
var hue := 0.0
var tongue_reach := 0.0
var lashes_left := 0
var leap_from := Vector2.ZERO
var leap_to := Vector2.ZERO
var leaps_left := 0
## Floor shock waves: {x, t} (they roll both ways from x).
var waves: Array = []
## Echo lanes: {y, n, t (since its beam started; negative before), col}.
var lanes: Array = []
var notes_sung := 0
var echo_n := 3
## Rings of sound: {r, gap (angle), half}.
var rings: Array = []
var rings_left := 0
var ring_gap := 0.0
## Hail columns: {x, t}.
var columns: Array = []
var hail_dropped := 0
## GRAND CHORUS: the fork (local), where it flies from and to, its state, the beat clock.
var chorus: Array = []
var fork := Vector2.ZERO
var fork_from := Vector2.ZERO
var fork_to := Vector2.ZERO
var fork_t := -1.0
var phi := 0.0
var drift := 0.3
var beat_gap := 1.0
var beats_left := 0
var beat_t := 0.0
var verse_t := 0.0
var left_x := -1000.0
var right_x := 280.0
var top_y := -527.0
var bottom_y := 57.0
var ship := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 1515

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]
	waist = REST + Vector2(640.0, 0.0)
	echo_n = 4 if sector >= 5 else 3

## --- pose ----------------------------------------------------------------------------------
func body_xf() -> Transform2D:
	var breathe := sin(clock * 1.7) * 0.012
	var base := Transform2D(tilt, Vector2(k * (1.0 + squash * 0.08 - breathe), k * (1.0 - squash * 0.12 + breathe)), 0.0, waist)
	if absf(rear) < 0.0005: return base
	return base * Transform2D(0.0, REAR_PIVOT) * Transform2D(rear, Vector2.ZERO) * Transform2D(0.0, -REAR_PIVOT)

## The line midway between its jaws (from the hinge, like the jaw's pixels): its throat, the rolled
## tongue and its lips sit on it, so they show in the gap when it opens its mouth.
func mouth_xf() -> Transform2D:
	return body_xf() * Transform2D(-jaw * 0.5, HINGE)

func throat_point() -> Vector2:
	return mouth_xf() * THROAT

## Where the tongue leaves its mouth (between its lips): its lane starts here.
func tongue_base() -> Vector2:
	return mouth_xf() * LIPS

func coil_rest() -> Vector2:
	return mouth_xf() * COIL_AT

func jaw_xf() -> Transform2D:
	return body_xf() * Transform2D(-jaw, HINGE)

func mouth_point() -> Vector2:
	return jaw_xf() * MOUTH

func sac_point() -> Vector2:
	return jaw_xf() * SAC_AT

func sac_radius() -> float:
	return (10.0 + 26.0 * swell) * k

func pipe_point(i: int) -> Vector2:
	return body_xf() * PIPES[i]

func fork_point() -> Vector2:
	return body_xf() * ((FORK[0] + FORK[1]) * 0.5)

## --- state ---------------------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.6, 1.4 - 0.12 * stage) * pace() * 0.85

func eye_point() -> Vector2:
	return body_xf() * EYES[0]

## (sf124, Jim: "why are there two eyes? should only be one coz its in side view") One eye, seen
## side on: the pupil at the tip of its turret is the weak point.
func pupil_point() -> Vector2:
	return eye_point() + eye_dir * EYE_RADIUS * k * 0.58

func weak_point() -> Vector2:
	return pupil_point()

func weak_radius() -> float:
	return 18.0 * k

## Committed: its tongue stuck at the end of a lash, or winded after a leap.
func dazed() -> bool:
	return phase == "stuck" or phase == "winded"

func core_open() -> bool:
	return active() and not super_on

func exposed() -> bool:
	return core_open()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not core_open(): return false
	var c := pupil_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func next_attack() -> String:
	var order: Array = ["tongue", "leap"]
	if stage == 2: order = ["tongue", "echo", "leap"]
	elif stage >= 3 and stage < 5: order = ["tongue", "echo", "rings", "leap"]
	elif stage >= 5: order = ["tongue", "hail", "echo", "rings", "leap", "tongue"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

## (sf89) A super attack is due: it drops what it is doing (sound already out keeps going).
func cut_short() -> void:
	match phase:
		"tongue_tell", "lash", "stuck", "pull", "drop", "echo_call", "echo_fire", "ring_tell", "ring_fire", "hail_tell", "hail_fall":
			lanes.clear()
			columns.clear()
			lashes_left = 0
			rings_left = 0
			tongue_len = 0.0
			begin("recover")
		"leap_tell", "leap", "land", "winded":
			cut = true
			leaps_left = 0
			leap_from = waist
			leap_to = rest()
			begin("hop")

func tongue_tell() -> float:
	return (TONGUE_TELL if stage < 4 else (0.75 if stage == 4 else 0.7)) * pace() * (0.75 if lashes_left == 1 and stage >= 4 else 1.0)

func leap_tell() -> float:
	return LEAP_TELL * pace() * (0.7 if leaps_left == 1 and stage >= 3 else 1.0)

func rest() -> Vector2:
	return Vector2(REST.x, GROUND)

func clamp_play(p: Vector2, margin: float = 40.0) -> Vector2:
	return Vector2(clampf(p.x, left_x + margin, right_x - margin), clampf(p.y, top_y + margin, bottom_y - margin))

## Where its leap lands: its bulk over the ship (kept on the screen).
func landing(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x + 60.0 * k, left_x + 300.0 * k + 20.0, REST.x), GROUND)

## The ground its body will cover when its waist is at `w` (x from, x to; and how high it stands).
func footprint(w: Vector2) -> Rect2:
	return Rect2(w.x - 290.0 * k, w.y - 250.0 * k, 470.0 * k, 250.0 * k)

## --- behaviour -----------------------------------------------------------------------------
func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	shots.clear()
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 79.0 - entity_pos.y
	bottom_y = 663.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	glow = maxf(0.0, glow - delta * 2.0)
	update_hazards(delta)
	match phase:
		"enter":
			enter(delta)
		"idle":
			pose_rest(delta)
			if waist.distance_to(rest()) > 4.0:
				# (Away from its spot, e.g. a leap cut short: it hops home first.)
				leap_from = waist
				leap_to = rest()
				begin("hop")
			elif timer >= 0.0 and chorus.is_empty():
				columns.clear()
				match next_attack():
					"tongue":
						lashes_left = 2 if stage >= 4 else 1
						lane_dir = (ship - tongue_base()).normalized()
						begin("tongue_tell")
					"leap":
						leaps_left = 2 if stage >= 3 else 1
						leap_to = landing(ship)
						begin("leap_tell")
					"echo":
						lanes.clear()
						notes_sung = 0
						begin("echo_call")
					"rings":
						rings_left = 4 if stage >= 5 else 3
						begin("ring_tell")
					"hail":
						columns.clear()
						set_columns()
						hail_dropped = 0
						begin("hail_tell")
		"tongue_tell":
			# Its jaw drops; the lane follows the ship until it locks.
			var tell := tongue_tell()
			if timer < tell - TONGUE_LOCK: lane_dir = lane_dir.lerp(aim_dir(), minf(1.0, delta * 10.0)).normalized()
			jaw = lerpf(jaw, 0.3, minf(1.0, delta * 8.0))
			swell = lerpf(swell, 0.2, minf(1.0, delta * 4.0))
			squash = lerpf(squash, 0.3, minf(1.0, delta * 6.0))
			# It tilts its head after the ship and opens its mouth: the rolled tongue shows inside.
			if timer >= tell:
				tongue_reach = clampf(tongue_base().distance_to(ship) + 60.0, 260.0, TONGUE_MAX)
				# (Its end is fixed where the lane locked, so the tongue runs down the marked lane
				# even as its jaw drops further.)
				aim = tongue_base() + lane_dir * tongue_reach
				tongue_len = tongue_reach
				begin("lash")
				events.append("lash")
		"lash":
			jaw = lerpf(jaw, 0.45, minf(1.0, delta * 20.0))
			lane_dir = (aim - tongue_base()).normalized()
			squash = lerpf(squash, -0.2, minf(1.0, delta * 12.0))
			# The roll comes forward to its lips and unrolls down the lane to the locked spot.
			tongue_len = tongue_base().distance_to(aim)
			unroll = move_toward(unroll, 1.0, delta / ROLL_OUT_T)
			if unroll >= 1.0:
				begin("stuck")
				events.append("stick")
		"stuck":
			# Stuck at the end of its lash for a moment (double damage).
			tilt = sin(clock * 18.0) * 0.008
			lane_dir = (aim - tongue_base()).normalized()
			tongue_len = tongue_base().distance_to(aim)
			if timer >= TONGUE_STUCK * pace(): begin("pull")
		"pull":
			# It rolls back up the lane and the roll goes back into its mouth.
			lane_dir = (aim - tongue_base()).normalized()
			tongue_len = tongue_base().distance_to(aim)
			unroll = move_toward(unroll, 0.0, delta / ROLL_IN_T)
			if unroll <= 0.0:
				tongue_len = 0.0
				begin("drop")
		"drop":
			# Then its mouth closes over the rolled-up tongue.
			jaw = lerpf(jaw, 0.03, minf(1.0, delta * 12.0))
			if timer >= DROP_T:
				lashes_left -= 1
				if lashes_left > 0:
					lane_dir = (ship - tongue_base()).normalized()
					begin("tongue_tell")
				else:
					begin("recover")
		"leap_tell":
			# It crouches; the ground where it will land is marked, following the ship.
			var tell2 := leap_tell()
			if timer < tell2 - LEAP_LOCK: leap_to = leap_to.lerp(landing(ship), minf(1.0, delta * 8.0))
			squash = lerpf(squash, 1.0, minf(1.0, delta * 5.0))
			if timer >= tell2:
				leap_from = waist
				air = true
				begin("leap")
				events.append("leap")
		"leap":
			fly(delta, LEAP_TIME)
			if timer >= LEAP_TIME:
				waist = leap_to
				air = false
				squash = 0.8
				waves.append({"x": leap_to.x, "t": 0.0})
				events.append("land")
				leaps_left -= 1
				begin("land")
		"land":
			squash = lerpf(squash, 0.0, minf(1.0, delta * 8.0))
			if timer >= 0.3:
				if leaps_left > 0:
					leap_to = landing(ship)
					begin("leap_tell")
				else:
					begin("winded")
		"winded":
			# Winded where it landed (double damage): its sac heaves.
			swell = 0.6 + 0.3 * sin(clock * 9.0)
			jaw = 0.12 + 0.06 * sin(clock * 9.0)
			if timer >= WINDED_T * pace():
				leap_from = waist
				leap_to = rest()
				begin("hop")
		"hop":
			# A small hop back home.
			air = waist.distance_to(leap_to) > 4.0
			fly(delta, 0.7, 120.0)
			if timer >= 0.7:
				waist = leap_to
				air = false
				squash = 0.4
				cut = false
				begin("recover")
		"echo_call":
			# It sings its notes: each marks a lane with its number.
			jaw = lerpf(jaw, 0.18, minf(1.0, delta * 8.0))
			swell = lerpf(swell, 0.9, minf(1.0, delta * 6.0))
			if notes_sung < echo_n and timer >= 0.2 + notes_sung * NOTE_GAP:
				var y := clampf(ship.y, top_y + 50.0, bottom_y - 50.0)
				if notes_sung > 0:
					# Well clear of every lane so far, 140-260 px from the last if it can be.
					var prev := float(lanes[-1].y)
					var best := -1.0
					var best_score := -99.0
					for attempt in range(16):
						var c := rng.randf_range(top_y + 50.0, bottom_y - 50.0)
						var near := 9999.0
						for l in lanes: near = minf(near, absf(float(l.y) - c))
						if near < 110.0: continue
						var jump := absf(c - prev)
						var score := 1.0 if jump >= 140.0 and jump <= 260.0 else 0.5 - absf(jump - 200.0) / 1000.0
						if score > best_score:
							best_score = score
							best = c
					y = best if best_score > -90.0 else clampf(prev + 160.0 * (1.0 if prev < (top_y + bottom_y) * 0.5 else -1.0), top_y + 50.0, bottom_y - 50.0)
				lanes.append({"y": y, "n": notes_sung, "t": -99.0, "col": NOTE_COLS[notes_sung % NOTE_COLS.size()]})
				notes_sung += 1
				glow = 1.0
				events.append("note")
			if notes_sung >= echo_n and timer >= 0.2 + echo_n * NOTE_GAP + 0.2:
				for i in range(lanes.size()): lanes[i].t = -(ECHO_LOCK + i * ECHO_GAP * pace())
				begin("echo_fire")
		"echo_fire":
			# It sings them back in order: each lane turns white, then a beam fills it.
			jaw = lerpf(jaw, 0.3, minf(1.0, delta * 8.0))
			for l in lanes:
				if float(l.t) >= 0.0 and float(l.t) - delta < 0.0: events.append("beam")
			if lanes.is_empty(): begin("recover")
		"ring_tell":
			# Its sac swells; the first gap is marked where the ship is.
			swell = lerpf(swell, 1.0, minf(1.0, delta * 4.0))
			jaw = lerpf(jaw, 0.12, minf(1.0, delta * 6.0))
			if timer < RING_TELL * pace() - 0.3: ring_gap = (ship - sac_point()).angle()
			if timer >= RING_TELL * pace():
				begin("ring_fire")
		"ring_fire":
			jaw = lerpf(jaw, 0.3, minf(1.0, delta * 10.0))
			var fired := (4 if stage >= 5 else 3) - rings_left
			if rings_left > 0 and timer >= fired * RING_GAP:
				var half := deg_to_rad(20.0 - 3.0 * float(stage >= 5) - 1.0 * float(stage >= 4))
				rings.append({"r": 30.0 * k, "gap": ring_gap, "half": half, "from": sac_point()})
				rings_left -= 1
				events.append("ring")
				# The next gap a little round, kept toward the playfield.
				var turn := deg_to_rad(rng.randf_range(14.0, 22.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
				var next := ring_gap + turn
				var a := fposmod(next, TAU)
				if a < PI * 0.62 or a > PI * 1.38: next = ring_gap - turn
				ring_gap = next
			if rings_left <= 0 and timer >= fired * RING_GAP + 0.3:
				begin("recover")
		"hail_tell":
			# Its pipes light one by one while three columns are marked.
			pipes_lit = clampf(timer / (HAIL_TELL * pace()), 0.0, 1.0)
			if timer < HAIL_TELL * pace() - HAIL_LOCK: set_columns(delta)
			for c in columns: c.t = timer - HAIL_TELL * pace()
			if timer >= HAIL_TELL * pace():
				begin("hail_fall")
				events.append("hail")
		"hail_fall":
			# Shards burst from its pipes and fall down the columns, three each.
			for c in columns:
				c.t = timer
			if hail_dropped < 3 and timer >= hail_dropped * 0.12:
				for c in columns:
					shots.append({"kind": "hail", "from": Vector2(float(c.x), top_y + 4.0), "v": Vector2(0.0, HAIL_SPEED)})
				hail_dropped += 1
			if timer >= 1.1:
				columns.clear()
				begin("recover")
		"recover":
			pose_rest(delta)
			waist = waist.lerp(rest(), minf(1.0, delta * 6.0))
			if timer >= 0.5: begin("idle", idle_time())
	if not phase in ["hail_tell", "hail_fall"] and chorus.is_empty(): pipes_lit = move_toward(pipes_lit, 0.0, delta * 3.0)
	if not phase in ["tongue_tell", "lash", "stuck", "pull", "drop", "echo_call", "echo_fire", "ring_tell", "ring_fire", "winded"] and chorus.is_empty():
		jaw = lerpf(jaw, 0.03 + 0.02 * sin(clock * 2.0), minf(1.0, delta * 6.0))
		swell = lerpf(swell, 0.15 + 0.1 * sin(clock * 2.4), minf(1.0, delta * 3.0))
	if not phase in ["tongue_tell", "leap_tell", "lash", "land"]: squash = lerpf(squash, 0.0, minf(1.0, delta * 5.0))
	if phase != "stuck": tilt = lerpf(tilt, 0.0, minf(1.0, delta * 4.0))
	if not chorus.is_empty(): update_chorus(delta)
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	if not phase in ["tongue_tell", "lash", "stuck", "pull", "drop"]:
		# (A lash cut short rolls back in, then drops.)
		unroll = move_toward(unroll, 0.0, delta * UNROLL_RATE)
		if unroll <= 0.0: tongue_len = 0.0
	# (sf124, Jim: "Make it tilt its head instead of bending the tongue") Through a tongue attack it
	# tilts its head until its mouth points down the lane, so its tongue runs straight out of its
	# throat; level otherwise. (Past the limits the tongue bends a little at its lips.)
	var want_rear := 0.0
	if phase in ["tongue_tell", "lash", "stuck", "pull"]:
		var md := tongue_base() - throat_point()
		want_rear = clampf(angle_difference(md.angle() - rear, lane_dir.angle()), -REAR_DOWN, REAR_UP)
	rear = lerpf(rear, want_rear, minf(1.0, delta * 7.0))
	# Its eye turret follows the ship.
	eye_dir = eye_dir.slerp((ship - eye_point()).normalized(), minf(1.0, delta * 8.0))
	# Its skin shifts colour slowly, and flushes warm as it readies a tongue lash or a leap.
	var warm := 1.0 if phase in ["tongue_tell", "leap_tell"] else 0.0
	hue = move_toward(hue, warm, delta * 3.0)

func pose_rest(_delta: float) -> void:
	pass

## Toward the ship from its mouth, never back into itself.
func aim_dir() -> Vector2:
	var d := (ship - tongue_base()).normalized()
	if d.x > -0.2: d = Vector2(-0.2, signf(d.y) * 0.98).normalized()
	return d

## Its leap: an arc from leap_from to leap_to (`high` px above the higher end).
func fly(_delta: float, time: float, high: float = LEAP_HIGH) -> void:
	var u := clampf(timer / time, 0.0, 1.0)
	var p := leap_from.lerp(leap_to, u)
	p.y -= sin(u * PI) * high * k
	waist = p
	squash = lerpf(-0.6, 0.0, u) if u < 0.5 else lerpf(0.0, 0.3, (u - 0.5) * 2.0)

## The hail's three columns: at the ship and 210 px either side (kept on the playfield).
func set_columns(delta: float = 1.0) -> void:
	var c := clampf(ship.x, left_x + 260.0, right_x - 520.0)
	var xs := [c - 210.0, c, c + 210.0]
	if columns.is_empty():
		for x in xs: columns.append({"x": x, "t": -9.0})
	else:
		for i in range(columns.size()): columns[i].x = lerpf(float(columns[i].x), float(xs[i]), minf(1.0, delta * 8.0))

func update_hazards(delta: float) -> void:
	for w in waves: w.t += delta
	waves = waves.filter(func(w): return float(w.t) * WAVE_SPEED < (right_x - left_x) + 200.0)
	for l in lanes: l.t += delta if phase == "echo_fire" or float(l.t) > -90.0 else 0.0
	lanes = lanes.filter(func(l): return float(l.t) < BEAM_T)
	for r in rings: r.r += RING_SPEED * delta
	rings = rings.filter(func(r): return float(r.r) < 1700.0)

## --- GRAND CHORUS --------------------------------------------------------------------------
## One verse: the fork flies from its brow to `at` (local), the pattern fades in, then the beats.
func chorus_verse(at: Vector2, beats: int, gap: float, rate: float) -> void:
	fork_from = fork if not chorus.is_empty() else fork_point()
	fork_to = at
	fork_t = 0.0
	beats_left = beats
	beat_gap = gap
	drift = rate * (1.0 if chorus.size() % 2 == 0 else -1.0)
	verse_t = 0.0
	beat_t = -1.0
	chorus.append(at)
	events.append("fork")

func end_chorus() -> void:
	chorus.clear()
	fork_t = -1.0
	beats_left = 0

func update_chorus(delta: float) -> void:
	verse_t += delta
	jaw = lerpf(jaw, 0.3 + 0.08 * sin(clock * 6.0), minf(1.0, delta * 6.0))
	swell = lerpf(swell, 1.0, minf(1.0, delta * 4.0))
	pipes_lit = 0.6 + 0.4 * sin(clock * 5.0)
	if fork_t >= 0.0 and fork_t < FORK_FLY:
		fork_t += delta
		var u := clampf(fork_t / FORK_FLY, 0.0, 1.0)
		fork = fork_from.lerp(fork_to, u) + Vector2(0.0, -sin(u * PI) * 120.0)
		if fork_t >= FORK_FLY: events.append("planted")
	else:
		fork = fork_to + Vector2(0.0, sin(clock * 2.0) * 4.0)
	# The bands drift once the voices are in tune.
	if verse_t > FORK_FLY + TUNE_T * 0.5: phi += drift / beat_gap * delta
	var first := FORK_FLY + TUNE_T
	if beats_left > 0 and verse_t >= first:
		var since := verse_t - first
		var n := int(since / beat_gap)
		if n >= beats_left:
			beats_left = 0
			beat_t = -1.0
		else:
			beat_t = since - n * beat_gap
			if beat_t < delta: events.append("beat")

## How loud the duet is at `p` (1 loud, -1 quiet).
func loudness(p: Vector2) -> float:
	var d := p.distance_to(sac_point()) - p.distance_to(fork_singing())
	return cos(TAU * (d / WAVE_L + phi))

func fork_singing() -> Vector2:
	return fork + Vector2(0.0, -46.0)

## The beats so far this verse are over; is one sounding now (it hurts)?
func beat_sounding() -> bool:
	return beats_left > 0 and beat_t >= 0.0 and beat_t < BEAT_HURT and verse_t >= FORK_FLY + TUNE_T

## How close the next beat is (0 far … 1 now), for the bands' warning glow.
func beat_warning() -> float:
	if beats_left <= 0 or verse_t < FORK_FLY + TUNE_T - BEAT_WARN: return 0.0
	var to_next: float = beat_gap - beat_t if beat_t >= 0.0 else FORK_FLY + TUNE_T - verse_t
	if beat_t >= 0.0 and beat_t < BEAT_HURT: return 1.0
	return clampf(1.0 - to_next / BEAT_WARN, 0.0, 1.0)

## How much the pattern has faded in this verse.
func tuned() -> float:
	if chorus.is_empty(): return 0.0
	return clampf((verse_t - FORK_FLY) / (TUNE_T * 0.6), 0.0, 1.0)

## --- contact -------------------------------------------------------------------------------
func capsule(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < r

func ellipse(p: Vector2, c: Vector2, r: Vector2) -> bool:
	return ((p - c) / r).length() < 1.0

## Its body: torso, head, jaw and its three tallest pipes (its legs do not hurt).
func body_hit(p: Vector2, pad: float) -> bool:
	if phase == "enter": return false
	var bx := body_xf()
	var lp: Vector2 = bx.affine_inverse() * p
	var pk := pad / k
	if ellipse(lp, Vector2(30, -100), Vector2(150 + pk, 92 + pk)): return true
	if ellipse(lp, Vector2(-146, -140), Vector2(92 + pk, 54 + pk)): return true
	if ellipse(lp, Vector2(-220, -126), Vector2(56 + pk, 30 + pk)): return true
	for i in [1, 2, 3]:
		var b: Vector2 = PIPES[i]
		if capsule(lp, Vector2(b.x - 20.0, -180.0), b, 13.0 + pk): return true
	if capsule(p, jaw_xf() * Vector2(-10, 8), jaw_xf() * Vector2(-140, 8), 16.0 * k + pad): return true
	return false

## Its tongue as a curve: from its throat, a run to the roll (out between its lips once it is out),
## then the rest rolled up as a spiral, the run meeting the roll on its edge like a yo-yo's string.
## At rest (unroll 0) the roll lies in its mouth; the first part of `unroll` brings it forward past
## its lips, the rest unrolls it down the lane (the roll shrinking as it unwinds), ending straight to
## the locked spot at `tongue_len`. "coil" is the index where the spiral starts, "lips" the index of
## the first point out of its mouth (pts.size() while it is all inside).
func tongue_path() -> Dictionary:
	var th := throat_point()
	var lp := tongue_base()
	var md := (lp - th).normalized()
	var u := unroll
	var front := smoothstep(0.0, 1.0, clampf(u / COME_FORWARD, 0.0, 1.0))
	var u2 := clampf((u - COME_FORWARD) / (1.0 - COME_FORWARD), 0.0, 1.0)
	var r_full := lerpf(COIL_IN, COIL_OUT, front) * k
	var rc := r_full * sqrt(1.0 - u2)
	var dir := md.lerp(lane_dir, front).normalized() if front < 1.0 else lane_dir
	# The roll hangs on its lower side of the run (toward its lower jaw, then the ground).
	var nrm := dir.orthogonal()
	if nrm.dot(mouth_xf().basis_xform(Vector2.DOWN)) < 0.0: nrm = -nrm
	var rest_end := coil_rest() - nrm * COIL_IN * k
	var out_end := lp + dir * lerpf(r_full * 0.9, tongue_len, u2)
	var s_end := rest_end.lerp(out_end, front) if u2 <= 0.0 else out_end
	var c := s_end + nrm * rc
	var pts := PackedVector2Array([th])
	var past := (s_end - th).dot(md) > (lp - th).dot(md)
	var lips_at := -1
	if past:
		# (Rounded where it bends out between its lips.)
		var bend := minf(14.0 * k, (s_end - lp).length() * 0.5)
		pts.append(lp - md * bend)
		lips_at = pts.size()
		pts.append(lp + (md + dir).normalized() * bend * 0.3)
		pts.append(lp + dir * bend)
	pts.append(s_end)
	var coil_at := pts.size() - 1
	# Wound so the run meets the roll heading on along it.
	var a0 := (s_end - c).angle()
	var wind := signf(Vector2.from_angle(a0 + PI * 0.5).dot(dir))
	if wind == 0.0: wind = 1.0
	var turns := 0.15 + 1.45 * (1.0 - u2)
	if rc > 0.5:
		for i in range(1, 29):
			var t := float(i) / 28.0
			pts.append(c + Vector2.from_angle(a0 + wind * t * TAU * turns) * rc * (1.0 - 0.8 * t))
	if lips_at < 0: lips_at = pts.size()
	return {"pts": pts, "coil": coil_at, "lips": lips_at, "rolled": 1.0 - u2}

func tongue_points() -> PackedVector2Array:
	return tongue_path().pts

## Is its tongue out of its mouth, or showing in its open mouth (it is drawn only then)?
func tongue_out() -> bool:
	return unroll > 0.0 or jaw > 0.1

func tongue_tip() -> Vector2:
	var pts := tongue_points()
	return pts[pts.size() - 1]

## Does anything of it hurt a ship at local `p` (body, tongue, shock waves, beams, rings, the duet)?
func hurts(p: Vector2, pad: float) -> bool:
	if body_hit(p, pad): return true
	if phase in ["lash", "stuck", "pull"] and unroll > 0.85:
		var tp := tongue_points()
		for i in range(tp.size() - 1):
			if capsule(p, tp[i], tp[i + 1], TONGUE_W * 0.6 * k + pad): return true
	for w in waves:
		var reach := float(w.t) * WAVE_SPEED
		if p.y > GROUND - WAVE_H - pad and (absf(absf(p.x - float(w.x)) - reach) < 40.0 + pad): return true
	for l in lanes:
		if float(l.t) >= 0.0 and float(l.t) < BEAT_HURT + 0.1 and p.x < mouth_point().x + 20.0 and absf(p.y - float(l.y)) < LANE_H * 0.5 - 6.0 + pad: return true
	for r in rings:
		var off: Vector2 = p - Vector2(r.from)
		if absf(off.length() - float(r.r)) < RING_W * 0.5 + pad:
			if absf(angle_difference(float(r.gap), off.angle())) > float(r.half): return true
	if beat_sounding() and loudness(p) > LOUD: return true
	return false

## For the autopilot: how dangerous local point `c` is.
func threat(c: Vector2) -> float:
	var d := 0.0
	if body_hit(c, 34.0): d += 3.0
	if phase in ["tongue_tell", "lash", "stuck", "pull"]:
		var m := mouth_point()
		var along := (c - m).dot(lane_dir)
		if along > 0.0 and along < TONGUE_MAX + 40.0 and absf((c - m).cross(lane_dir)) < TONGUE_W + 40.0: d += 5.0
	if phase in ["leap_tell", "leap"]:
		if footprint(leap_to).grow(60.0).has_point(c): d += 6.0
	for w in waves:
		if c.y > GROUND - WAVE_H - 40.0: d += 4.0
	for l in lanes:
		if absf(c.y - float(l.y)) < LANE_H * 0.5 + 30.0: d += 3.0 + 3.0 * float(float(l.t) > -0.6)
	for r in rings:
		var off: Vector2 = c - Vector2(r.from)
		var gapd := absf(angle_difference(float(r.gap), off.angle()))
		if off.length() > float(r.r) - 30.0 and gapd > float(r.half) * 0.7: d += 3.0 * clampf(1.0 - (off.length() - float(r.r)) / 300.0, 0.0, 1.0)
	for col in columns:
		if absf(c.x - float(col.x)) < HAIL_W * 0.5 + 30.0: d += 5.0
	if not chorus.is_empty() and tuned() > 0.5:
		d += maxf(0.0, loudness(c) - LOUD + 0.3) * 6.0
	return d

## --- entrance ------------------------------------------------------------------------------
func enter(delta: float) -> void:
	var t := timer
	if t < 1.0:
		# It leaps in from the right.
		var u := smoothstep(0.0, 1.0, t)
		waist = (REST + Vector2(640.0, 0.0)).lerp(rest(), u)
		waist.y -= sin(u * PI) * 260.0 * k
		squash = -0.4
	elif t < 1.4:
		waist = rest()
		if t - delta < 1.0:
			squash = 0.9
			events.append("land")
		squash = lerpf(squash, 0.0, minf(1.0, delta * 6.0))
	else:
		# It swells its sac and sings one note; its pipes light one by one.
		swell = lerpf(swell, 1.0, minf(1.0, delta * 3.0))
		jaw = lerpf(jaw, 0.25, minf(1.0, delta * 4.0))
		pipes_lit = clampf((t - 1.4) / 1.2, 0.0, 1.0)
		if t - delta < 2.2 and t >= 2.2:
			glow = 1.0
			events.append("display")
	if t >= ENTER_TIME:
		events.append("ready")
		begin("idle", idle_time())

## --- drawing -------------------------------------------------------------------------------
## The skin's darker bars (as on its body) and its outline.
static func bar_col(c: Color) -> Color:
	return Color(c.r * 0.5, c.g * 0.58, c.b * 0.72, c.a)

static func edge_col(c: Color) -> Color:
	return Color(c.r * 0.32, c.g * 0.36, c.b * 0.42, c.a)

## Each painted segment spans two joints of the existing pose, also during takeoff.
static func limb(n: Node2D, tex: Texture2D, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	var span := b - a
	if span.length_squared() < 1.0: return
	var overlap := width * 0.22
	# Keep +X pointed at the next joint even when the painted underside is flipped.
	var along := span.normalized()
	var down := Vector2(-along.y, along.x)
	if down.y < 0: down = -down
	n.draw_set_transform_matrix(Transform2D(along, down, a))
	n.draw_texture_rect(tex, Rect2(-overlap, -width * 0.5, span.length() + 2.0 * overlap, width), false, tint)
	n.draw_set_transform(Vector2.ZERO)

static func draw_limbs(n: Node2D, rig: RefCounted, side: int, pose: Array, tint: Color, shake: Vector2) -> void:
	var k: float = rig.k
	var hip: Vector2 = rig.body_xf() * Vector2(148 - side * 28, -94) + shake
	var rear: Array = pose[1]
	limb(n, SHIN, rear[1] + shake, rear[2] + shake, 20.0 * k, tint)
	limb(n, SHIN, rear[0] + shake, rear[1] + shake, 34.0 * k, tint)
	limb(n, THIGH, hip, rear[0] + shake, 73.0 * k, tint)
	var front: Array = pose[0]
	limb(n, THIGH, front[0] + shake, front[1] + shake, 32.0 * k, tint)
	limb(n, SHIN, front[1] + shake, front[2] + shake, 22.0 * k, tint)

## A chameleon's gripping foot at `p`: its toes in two bundles, one forward and one back, clasping.
static func draw_foot(n: Node2D, p: Vector2, dir: Vector2, c: Color, s: float) -> void:
	var dark := edge_col(c)
	var light := c.lightened(0.2)
	# The camera sees the toes along the bank, so their spread is foreshortened.
	var forward := dir.normalized()
	var side := forward.orthogonal()
	var tips := PackedVector2Array()
	var knuckles := PackedVector2Array()
	for i in range(3):
		var spread := float(i - 1)
		tips.append(p + (forward * (30.0 - 5.0 * absf(spread)) + side * spread * 8.0) * s)
		knuckles.append(p + (forward * (13.0 - absf(spread)) + side * spread * 6.0) * s)
	n.draw_colored_polygon(PackedVector2Array([p, knuckles[0], tips[0].lerp(p, 0.25), knuckles[1] + forward * 6.0 * s, tips[2].lerp(p, 0.3), knuckles[2]]), c.darkened(0.16))
	for i in range(3):
		var digit := PackedVector2Array([p, knuckles[i], tips[i]])
		n.draw_polyline(digit, dark, 5.8 * s, true)
		n.draw_polyline(digit, c, 4.0 * s, true)
		n.draw_circle(tips[i], 3.0 * s, dark)
		n.draw_circle(tips[i] - Vector2(0.3, 0.7) * s, 2.2 * s, light)

## Its legs: the front ones prop its chest, the hind foot tucked under its haunch (stretched long
## while it leaps).
static func legs(rig: RefCounted, side: int) -> Array:
	var bx: Transform2D = rig.body_xf()
	var k: float = rig.k
	var out: Array = []
	var stretch: float = clampf(-rig.squash, 0.0, 1.0) if rig.air else 0.0
	# Front leg: shoulder, elbow (bent back), hand on the ground.
	var sh: Vector2 = bx * Vector2(-100.0 - side * 23.0, -89.0)
	var floor_y := GROUND - side * 10.0 * k
	var hand: Vector2 = rig.waist + Vector2(-174.0 - side * 62.0, 0) * k
	hand.y = floor_y
	if rig.air: hand = sh + Vector2(-64.0 - side * 28.0, 67.0 + 38.0 * stretch) * k
	var el := sh.lerp(hand, 0.48) + Vector2(48.0, 4.0) * k
	out.append([sh, el, hand])
	# The thigh folds forward, the shin doubles back, and the foot reaches forward again.
	var kn: Vector2 = bx * Vector2(50.0 - side * 25.0, -42.0)
	var ank: Vector2 = rig.waist + Vector2(167.0 - side * 52.0, -12.0) * k
	var toe := Vector2(ank.x - (62.0 + side * 10.0) * k, floor_y)
	if rig.air:
		kn += Vector2(42.0, 5.0) * k * stretch
		ank = kn + Vector2(95.0 + 15.0 * stretch, 20.0 + 55.0 * stretch) * k
		toe = ank + Vector2(-52.0 + 88.0 * stretch, 10.0 + 30.0 * stretch) * k
	out.append([kn, ank, toe])
	return out

static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var stage: int = rig.stage
	if stage >= 5: tint = tint * HIGH
	elif stage >= 3: tint = tint * JADE
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * rig.hurt * 4.0
	var k: float = rig.k
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	draw_chorus(n, rig)
	# Its shadow on the bank (smaller while it is in the air).
	var lift: float = clampf((GROUND - rig.waist.y) / 300.0, 0.0, 1.0)
	n.draw_set_transform(Vector2(rig.waist.x - 40.0 * k, GROUND + 4.0), 0.0, Vector2(1.0, 0.14))
	n.draw_circle(Vector2.ZERO, 280.0 * k * (1.0 - 0.5 * lift), Color(0.06, 0.02, 0.1, 0.35 * (1.0 - 0.6 * lift)))
	n.draw_set_transform(Vector2.ZERO)
	if stage >= 5:
		Evolution.aura(n, rig.body_xf() * Vector2(-40, -150), 380.0 * k, Color(0.95, 0.55, 1.0), rig.clock, grow)
	# Its skin shifts colour, and flushes warm before a lash or a leap.
	var cool := Color(0.94 + 0.06 * sin(rig.clock * 0.5), 1.0, 1.0 + 0.1 * sin(rig.clock * 0.5 + 1.0))
	tint = tint * cool.lerp(Color(1.22, 1.02, 0.72), rig.hue)
	var skin := Color(SKIN.r * tint.r, SKIN.g * tint.g, SKIN.b * tint.b)
	var far := Color(skin.r * FAR.r, skin.g * FAR.g, skin.b * FAR.b)
	# Far legs, the jaw and the mouth's inside, the body, then the near legs, the sac and tongue.
	var far_legs: Array = legs(rig, 1)
	draw_limbs(n, rig, 1, far_legs, tint * FAR, shake)
	draw_foot(n, far_legs[0][2] + shake, Vector2.LEFT, far, k * 0.9)
	draw_foot(n, far_legs[1][2] + shake, Vector2.LEFT, far, k)
	draw_tail(n, rig, skin, shake)
	draw_mouth(n, rig, shake)
	# The lip separates the part behind the jaw from the part in front of the face.
	var tongue: Dictionary = {}
	if rig.tongue_out():
		tongue = tongue_surface(rig, shake)
		draw_tongue(n, tongue, false)
	CrabStyle.part(n, rig.jaw_xf(), JAW, JAW_O, tint, shake)
	Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.body_xf(), GROWTHS, stage, "gold", tint, grow, "prism")
	CrabStyle.part(n, rig.body_xf(), BODY, BODY_O, tint, shake)
	draw_pipes(n, rig, shake)
	draw_eye(n, rig.eye_point() + shake, EYE_RADIUS * k, rig.eye_dir, tint, rig.stone)
	var near_legs: Array = legs(rig, 0)
	draw_limbs(n, rig, 0, near_legs, tint, shake)
	draw_foot(n, near_legs[0][2] + shake, Vector2.LEFT, skin, k)
	draw_foot(n, near_legs[1][2] + shake, Vector2(-1, 0.2), skin, k * 1.2)
	draw_sac(n, rig, tint, shake)
	if not tongue.is_empty(): draw_tongue(n, tongue, true)
	draw_marks(n, rig)
	Duet.draw(n, rig)

## (sf122, Jim: "Make the lips red again, what i told you to remove was the red polygon inside the
## mouth. Just make it clear when it opens the mouth.") Nothing is drawn inside its open mouth: you
## see straight through the gap between its lips.
static func draw_mouth(_n: Node2D, _rig: RefCounted, _shake: Vector2) -> void:
	pass

## Its throat sac: a pale crystal bubble under its jaw that swells as it sings (not its weak point:
## no glow of its own, only a shimmer when it is full).
static func draw_sac(n: Node2D, rig: RefCounted, tint: Color, shake: Vector2) -> void:
	var c: Vector2 = rig.sac_point() + shake
	var r: float = rig.sac_radius()
	var size_ := Vector2(2.15, 1.85) * r
	n.draw_texture_rect(VOCAL_SAC, Rect2(c - size_ * 0.5, size_), false, tint)

## The iris travels with the actual damage target. Its living skin is continuous underneath.
static func draw_eye(n: Node2D, c: Vector2, r: float, dir: Vector2, tint: Color, stone: float) -> void:
	var radius := r * 1.32
	n.draw_texture_rect(EYE_SKIN, Rect2(c - Vector2.ONE * radius, Vector2.ONE * 2.0 * radius), false, tint)
	var opening := 1.0 - smoothstep(0.0, 1.0, stone)
	if opening <= 0.002: return
	var pupil := c + dir * r * 0.58
	var iris_size := Vector2(1.4, 1.4 * opening) * r
	n.draw_circle(pupil, r * 0.78, Color(SAC_COL, 0.12 * opening))
	n.draw_texture_rect(IRIS, Rect2(pupil - iris_size * 0.5, iris_size), false, Color(1, 1, 1, opening))

## Its prehensile tail, curled in a spiral behind it (drawn behind the body).
static func draw_tail(n: Node2D, rig: RefCounted, skin: Color, shake: Vector2) -> void:
	var bx: Transform2D = rig.body_xf()
	var k: float = rig.k
	var root: Vector2 = bx * Vector2(176, -96)
	var pts := PackedVector2Array()
	var sway: float = sin(rig.clock * 1.1) * 0.15
	for i in range(26):
		var u := i / 25.0
		var p: Vector2
		if u < 0.35:
			p = root + Vector2(30.0 * u / 0.35, 50.0 * u / 0.35) * k
		else:
			var t := (u - 0.35) / 0.65
			var cc := root + Vector2(-8.0, 84.0) * k
			var a := -PI * 0.5 - t * TAU * 1.1 + sway * t
			p = cc + Vector2.from_angle(a + PI * 0.15) * 40.0 * k * (1.0 - 0.75 * t)
		pts.append(p + shake)
	var dark := edge_col(skin)
	for i in range(pts.size() - 1):
		var w := (24.0 - 18.0 * float(i) / pts.size()) * k
		n.draw_line(pts[i], pts[i + 1], dark, w + 5.0)
	for i in range(pts.size() - 1):
		var w2 := (24.0 - 18.0 * float(i) / pts.size()) * k
		var band := bar_col(skin) if (i / 3) % 2 == 0 else skin
		n.draw_line(pts[i], pts[i + 1], band, w2)

## The organ pipes light from the left as it readies its hail (and through its songs).
static func draw_pipes(n: Node2D, rig: RefCounted, shake: Vector2) -> void:
	# Light the tip and one long face of each tube in order, fixed to the body pose.
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * rig.body_xf())
	for i in range(PIPES.size()):
		var lit := clampf(rig.pipes_lit * 5.0 - i, 0.0, 1.0)
		if lit <= 0.0: continue
		var p: Vector2 = PIPES[i]
		var facet := PackedVector2Array([p + Vector2(1,-5), p + Vector2(7,4), p + Vector2(1,25), p + Vector2(-4,28), p + Vector2(-2,6)])
		n.draw_colored_polygon(facet, Color(0.99, 0.80, 0.98, 0.84 * lit))
		n.draw_line(p + Vector2(1,-4), p + Vector2(-3,22), Color(1,0.92,1,lit), 2.6, true)
	if rig.glow > 0.0:
		for tip: Vector2 in FORK:
			n.draw_line(tip, tip + Vector2(0,30), Color(1,0.86,0.96,rig.glow), 3.2, true)
	n.draw_set_transform(Vector2.ZERO)

## Skin coordinates follow the arc back from the adhesive tip. Each new length of
## stalk emerges at the mouth, keeping the markings on the exposed part in place.
static func tongue_surface(rig: RefCounted, shake: Vector2) -> Dictionary:
	var path: Dictionary = rig.tongue_path()
	var points: PackedVector2Array = path.pts
	var last := points.size() - 1
	var split := int(path.lips) if rig.unroll > COME_FORWARD * 0.5 else points.size()
	var wide: float = lerpf(TONGUE_W, ROLL_W, path.rolled) * rig.k
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	vertices.resize(points.size() * 2)
	uv.resize(vertices.size())
	var distance := 0.0
	var tangent := Vector2.LEFT
	var tip_direction := Vector2.LEFT
	var pad_width := wide
	for i in range(last, -1, -1):
		var incoming := points[maxi(0, i - 1)].direction_to(points[i])
		var outgoing := points[i].direction_to(points[mini(last, i + 1)])
		var bisector := incoming + outgoing
		if bisector.length_squared() > 0.0001: tangent = bisector.normalized()
		if i == last: tip_direction = tangent
		var taper := clampf(float(i - int(path.coil)) / maxi(1, last - int(path.coil)), 0.0, 1.0)
		var width := wide * (1.0 - 0.35 * taper)
		if i == last: pad_width = width
		# The left-facing tongue's upper (lit) edge faces up through a straight lash.
		var edge := tangent.orthogonal() * width * 0.5
		vertices[2*i] = points[i] + shake - edge
		vertices[2*i+1] = points[i] + shake + edge
		var u := clampf(1.0 - distance / (wide * 64.0), 0.0, 1.0)
		uv[2*i] = Vector2(u, 0.0)
		uv[2*i+1] = Vector2(u, 1.0)
		if i > 0: distance += points[i].distance_to(points[i-1])
	return {"vertices": vertices, "uv": uv, "split": split, "last": last,
		"tip": points[last] + shake, "angle": tip_direction.angle(), "width": pad_width,
		"stuck": rig.phase == "stuck"}

static func draw_tongue(n: Node2D, surface: Dictionary, outside: bool) -> void:
	var first := int(surface.split) if outside else 0
	var last := int(surface.last) if outside else mini(surface.split, surface.last)
	if first > last: return
	if first < last:
		var indices := PackedInt32Array()
		indices.resize((last - first) * 6)
		for i in range(first, last):
			var j := 6 * (i - first)
			var v := i * 2
			indices[j] = v
			indices[j+1] = v+1
			indices[j+2] = v+2
			indices[j+3] = v+2
			indices[j+4] = v+1
			indices[j+5] = v+3
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), indices, surface.vertices,
			PackedColorArray([Color.WHITE]), surface.uv, PackedInt32Array(), PackedFloat32Array(), TONGUE_SKIN.get_rid())
	if outside != (int(surface.split) <= int(surface.last)): return
	var w := float(surface.width)
	# Broaden the adhesive pad during contact, with the same center as the hit test.
	var pad_size := Vector2(1.95, 1.52) * w
	if surface.stuck: pad_size *= Vector2(0.94, 1.11)
	var angle := float(surface.angle)
	n.draw_set_transform(surface.tip, angle, Vector2(1, -1 if cos(angle) < 0 else 1))
	n.draw_texture_rect(TONGUE_PAD, Rect2(-pad_size * Vector2(0.57, 0.5), pad_size), false)
	n.draw_set_transform(Vector2.ZERO)

## A music note: a tilted head, a stem and a flag.
static func note(n: Node2D, p: Vector2, s: float, c: Color) -> void:
	n.draw_set_transform(p, -0.35, Vector2(1.3, 1.0))
	n.draw_circle(Vector2.ZERO, 7.0 * s, c)
	n.draw_set_transform(Vector2.ZERO)
	var top := p + Vector2(8.0, -30.0) * s
	n.draw_line(p + Vector2(8.0, -2.0) * s, top, c, 2.5 * s)
	n.draw_polyline(PackedVector2Array([top, top + Vector2(8, 8) * s, top + Vector2(6, 16) * s]), c, 2.5 * s)

## The marks: the tongue's lane, the landing ground, the floor waves, the echo lanes, the rings and
## the hail's columns.
static func draw_marks(n: Node2D, rig: RefCounted) -> void:
	var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
	var k: float = rig.k
	if rig.phase == "tongue_tell":
		var m: Vector2 = rig.tongue_base()
		var dir: Vector2 = rig.lane_dir
		var locked: bool = rig.timer >= rig.tongue_tell() - TONGUE_LOCK
		var col := Color(1, 1, 1, 0.85) if locked else Color(RED, 0.85)
		var side := dir.orthogonal() * TONGUE_W
		var reach: float = clampf(m.distance_to(rig.ship) + 60.0, 260.0, TONGUE_MAX)
		var e := m + dir * reach
		# (It starts past its snout, not inside its mouth.)
		var s0 := m + dir * 40.0 * k
		n.draw_colored_polygon(PackedVector2Array([s0 + side, e + side, e - side, s0 - side]), Color(RED, 0.1 + 0.08 * blink))
		var t := 40.0 * k
		while t < reach:
			n.draw_line(m + dir * t + side, m + dir * minf(t + 18.0, reach) + side, col, 2.0)
			n.draw_line(m + dir * t - side, m + dir * minf(t + 18.0, reach) - side, col, 2.0)
			t += 34.0
		n.draw_arc(e, TONGUE_W * 1.4, 0, TAU, 24, col, 2.5)
	if rig.phase in ["leap_tell", "leap"]:
		# The ground it will cover, and arrows down onto it.
		var f: Rect2 = rig.footprint(rig.leap_to)
		var locked2: bool = rig.phase == "leap" or rig.timer >= rig.leap_tell() - LEAP_LOCK
		var ec := Color(1, 1, 1, 0.85) if locked2 else Color(RED, 0.85)
		n.draw_rect(f, Color(RED, 0.1 + 0.08 * blink))
		n.draw_rect(f, ec, false, 2.5)
		for i in range(3):
			var cx := f.position.x + f.size.x * (0.2 + 0.3 * i)
			var cy := f.position.y + 40.0
			n.draw_polyline(PackedVector2Array([Vector2(cx - 16, cy - 10), Vector2(cx, cy + 6), Vector2(cx + 16, cy - 10)]), Color(1, 1, 1, 0.6), 3.0)
	for w in rig.waves:
		var reach2 := float(w.t) * WAVE_SPEED
		for sgn in [-1.0, 1.0]:
			var x: float = float(w.x) + sgn * reach2
			# A rolling crest of crystal dust, leaning the way it runs, ripples behind it.
			var crest := PackedVector2Array()
			for i in range(11):
				var u := i / 10.0
				crest.append(Vector2(x - sgn * 70.0 * (1.0 - u), GROUND - WAVE_H * pow(u, 1.6) * (1.0 - 0.15 * sin(rig.clock * 30.0 + u * 6.0))))
			crest.append(Vector2(x + sgn * 10.0, GROUND))
			n.draw_colored_polygon(crest, Color(0.8, 0.62, 1.0, 0.4))
			n.draw_polyline(crest, Color(1.0, 0.88, 1.0, 0.9), 3.0)
			for q in range(3):
				var rx: float = x - sgn * (90.0 + q * 40.0)
				n.draw_line(Vector2(rx, GROUND - 6.0), Vector2(rx - sgn * 26.0, GROUND - 6.0 - 20.0 * (1.0 - q / 3.0)), Color(1.0, 0.85, 1.0, 0.4 - q * 0.1), 2.0)
	for l in rig.lanes:
		var y: float = l.y
		var x1: float = rig.mouth_point().x
		var c: Color = l.col
		var t2: float = l.t
		if t2 >= 0.0:
			# The beam: a bright band, a sine wave rippling through it.
			var a2 := clampf(1.0 - t2 / BEAM_T, 0.0, 1.0)
			n.draw_rect(Rect2(rig.left_x, y - LANE_H * 0.5, x1 - rig.left_x, LANE_H), Color(c, 0.5 * a2))
			var pts2 := PackedVector2Array()
			var xx: float = rig.left_x
			while xx < x1:
				pts2.append(Vector2(xx, y + sin(xx * 0.05 + rig.clock * 40.0) * LANE_H * 0.35))
				xx += 16.0
			n.draw_polyline(pts2, Color(1, 1, 1, 0.9 * a2), 4.0)
		else:
			var locked3 := t2 >= -ECHO_LOCK
			var ec2 := Color(1, 1, 1, 0.9) if locked3 else Color(c, 0.75)
			n.draw_rect(Rect2(rig.left_x, y - LANE_H * 0.5, x1 - rig.left_x, LANE_H), Color(c, 0.08 + (0.1 * blink if locked3 else 0.04)))
			n.draw_line(Vector2(rig.left_x, y - LANE_H * 0.5), Vector2(x1, y - LANE_H * 0.5), ec2, 2.0)
			n.draw_line(Vector2(rig.left_x, y + LANE_H * 0.5), Vector2(x1, y + LANE_H * 0.5), ec2, 2.0)
			# Its note and its number (the order they come back in), at the lane's right end.
			var np := Vector2(x1 - 40.0, y + 10.0)
			note(n, np, 1.0, Color(1, 1, 1, 0.95) if locked3 else c)
			for d in range(int(l.n) + 1):
				n.draw_circle(np + Vector2(-26.0 - d * 12.0, -2.0), 4.0, c)
	for r in rig.rings:
		var a3: float = r.gap
		var h: float = r.half
		var rr: float = r.r
		var from: Vector2 = r.from
		n.draw_arc(from, rr, a3 + h, a3 + TAU - h, 96, Color(SAC_COL, 0.3), RING_W + 8.0)
		n.draw_arc(from, rr, a3 + h, a3 + TAU - h, 96, Color(1.0, 0.85, 1.0, 0.9), RING_W * 0.45)
		for sgn2 in [-1.0, 1.0]:
			n.draw_circle(from + Vector2.from_angle(a3 + sgn2 * h) * rr, 6.0, QUIET_COL)
	if rig.phase == "ring_tell":
		# The first gap, marked where it will open.
		var g: float = rig.ring_gap
		var sp: Vector2 = rig.sac_point()
		for rr2 in [80.0, 120.0]:
			n.draw_arc(sp, rr2, g - 0.3, g - 0.18, 6, Color(QUIET_COL, 0.8), 4.0)
			n.draw_arc(sp, rr2, g + 0.18, g + 0.3, 6, Color(QUIET_COL, 0.8), 4.0)
	for col in rig.columns:
		var x2: float = col.x
		var t3: float = col.t
		var locked4 := t3 >= -HAIL_LOCK
		if rig.phase == "hail_fall" and t3 > 0.7: continue
		n.draw_rect(Rect2(x2 - HAIL_W * 0.5, rig.top_y, HAIL_W, GROUND - rig.top_y), Color(RED, 0.1 + 0.08 * blink))
		var ec3 := Color(1, 1, 1, 0.85) if locked4 else Color(RED, 0.85)
		n.draw_line(Vector2(x2 - HAIL_W * 0.5, rig.top_y), Vector2(x2 - HAIL_W * 0.5, GROUND), ec3, 2.0)
		n.draw_line(Vector2(x2 + HAIL_W * 0.5, rig.top_y), Vector2(x2 + HAIL_W * 0.5, GROUND), ec3, 2.0)
		for i in range(4):
			var cy2: float = rig.top_y + 90.0 + i * 140.0
			n.draw_polyline(PackedVector2Array([Vector2(x2 - 12, cy2 - 8), Vector2(x2, cy2 + 6), Vector2(x2 + 12, cy2 - 8)]), Color(1, 1, 1, 0.6), 3.0)

## GRAND CHORUS's field: the two voices' interference on a grid (pink where it is loud, brighter as
## a beat comes, flashing on it), the quiet lines traced in mint (marching squares on the phase), and
## the wavefronts spreading from both voices.
static func draw_chorus(n: Node2D, rig: RefCounted) -> void:
	if rig.chorus.is_empty(): return
	var fade: float = rig.tuned()
	if fade <= 0.0: return
	var warn: float = rig.beat_warning()
	var hurt_now: bool = rig.beat_sounding()
	var cell := 24.0
	var x0: float = rig.left_x
	var y0: float = rig.top_y
	var cols := int(ceil((rig.right_x - x0) / cell)) + 1
	var rows := int(ceil((rig.bottom_y - y0) / cell)) + 1
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	var phase := PackedFloat32Array()
	pts.resize(cols * rows)
	colors.resize(cols * rows)
	phase.resize(cols * rows)
	var sac: Vector2 = rig.sac_point()
	var fs: Vector2 = rig.fork_singing()
	var phi: float = rig.phi
	var la := (0.07 + 0.3 * warn + (0.25 if hurt_now else 0.0)) * fade
	var lc := LOUD_COL.lerp(Color(1.0, 0.85, 0.95), 0.6 if hurt_now else 0.0)
	for j in range(rows):
		for i in range(cols):
			var p := Vector2(x0 + i * cell, y0 + j * cell)
			var ph := (p.distance_to(sac) - p.distance_to(fs)) / WAVE_L + phi
			var v := cos(TAU * ph)
			var idx := j * cols + i
			pts[idx] = p
			phase[idx] = ph
			var loud := smoothstep(LOUD - 0.25, 1.0, v)
			colors[idx] = Color(lc, la * loud)
	var idxs := PackedInt32Array()
	for j in range(rows - 1):
		for i in range(cols - 1):
			var a := j * cols + i
			idxs.append_array([a, a + 1, a + cols, a + 1, a + cols + 1, a + cols])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idxs, pts, colors)
	# The quiet lines: where sin(2π·phase) crosses zero with cos below zero (phase ≡ ½).
	var segs := PackedVector2Array()
	for j in range(rows - 1):
		for i in range(cols - 1):
			var ids := [j * cols + i, j * cols + i + 1, (j + 1) * cols + i + 1, (j + 1) * cols + i]
			var hits := PackedVector2Array()
			for e in range(4):
				var ia: int = ids[e]
				var ib: int = ids[(e + 1) % 4]
				# Unwrap so the two corners' phases are within half a turn of each other.
				var pa: float = phase[ia] - 0.5
				var pb: float = phase[ib] - 0.5
				pb = pa + wrapf(pb - pa, -0.5, 0.5)
				var ka := roundf(pa)
				if (pa - ka) * (pb - ka) <= 0.0 and absf(pb - pa) > 0.0001:
					var u := (ka - pa) / (pb - pa)
					hits.append(pts[ia].lerp(pts[ib], u))
			if hits.size() >= 2:
				segs.append(hits[0])
				segs.append(hits[1])
	if segs.size() >= 2:
		n.draw_multiline(segs, Color(QUIET_COL, 0.75 * fade), 3.0)
	# Wavefronts spreading from both voices.
	for s in [sac, fs]:
		for q in range(8):
			var r: float = fposmod(rig.clock * 140.0, WAVE_L) + q * WAVE_L
			n.draw_arc(s, r, 0, TAU, 64, Color(1.0, 0.85, 1.0, 0.08 * fade * (1.0 - q / 8.0)), 2.0)

## A part sprite placed by a transform.
class CrabStyle:
	static func part(n: Node2D, xf: Transform2D, tex: Texture2D, origin: Vector2, c: Color, shake: Vector2) -> void:
		n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf)
		n.draw_texture(tex, origin, c)
		n.draw_set_transform(Vector2.ZERO)

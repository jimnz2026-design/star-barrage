extends RefCounted
## The Golem (World 7 boss): a hunched giant of basalt slabs held together by magma. Its parts
## are painted solid (torso with a molten heart showing through its chest, head, upper arms,
## forearms with huge fists, legs) and rigged: it breathes, sways its long arms and glows.
##
## Entrance, "The rubble rises" (3.4 s, harmless): scattered rocks roll and fly together — legs,
## torso, arms, then the head — its cracks fill with magma, its eyes ignite and it roars.
## Attacks:
##   throw: it tears a rock out of the ground, winds up over its shoulder while a red mark locks
##     onto the ship, and hurls it in an arc; the rock bursts into fragments where it lands.
##     From sector 3 the other arm throws a second rock.
##   boulder (special): it curls up into a huge boulder, as big as its whole body, and bounces around the whole screen —
##     off the floor, the walls and the roof — then rolls home and unfolds, dazed.
## Its molten heart is the weak point, behind two slabs of its chest. The slabs slide apart while
## it winds up and hurls a rock, and while it is dazed after the boulder (double damage then).
const CombatArt = preload("res://scripts/combat_art.gd")
const TORSO = preload("res://assets/golem-torso.png")
const HEAD = preload("res://assets/golem-head.png")
const UPPER = preload("res://assets/golem-upper.png")
const FORE = preload("res://assets/golem-fore.png")
const LEG = preload("res://assets/golem-leg.png")
const BOULDER = preload("res://assets/golem-boulder.png")
const ROCK = preload("res://assets/golem-rock.png")
const Evolution = preload("res://scripts/evolution.gd")
## Evolution growths in part texture pixels: [x, y, angle_deg, size, from_stage, piece, flip].
## Magma crystals push out of its back sector by sector, obsidian spikes grow on its shoulders
## and head, and the Magma Titan (sector 5) wears a crystal crown. None cover the heart.
const TORSO_GROWTHS := [
	[240, 70, 330, 0.9, 2, "cluster"], [200, 25, 300, 0.8, 2, "cluster"],
	[150, 8, 280, 0.85, 3, "cluster"], [252, 130, 355, 0.8, 3, "cluster"],
	[100, 5, 262, 0.8, 4, "cluster"], [235, 190, 25, 0.75, 4, "cluster"], [42, 38, 228, 0.6, 4, "spike"],
	[175, 12, 285, 1.3, 5, "cluster"], [250, 100, 345, 1.1, 5, "cluster"], [70, 18, 245, 0.8, 5, "spike"],
]
const UPPER_GROWTHS := [
	[52, 6, 272, 0.7, 3, "spike"],
	[28, 12, 240, 0.6, 4, "spike"], [78, 10, 300, 0.6, 4, "spike"],
	[52, 4, 270, 0.9, 5, "horn"],
]
const HEAD_GROWTHS := [
	[20, 12, 235, 0.45, 4, "spike"], [76, 12, 305, 0.45, 4, "spike"],
	[48, 3, 270, 0.8, 5, "cluster"], [30, 6, 250, 0.55, 5, "cluster"], [66, 6, 290, 0.55, 5, "cluster"],
]
## Painted layout (golem pixels; origin at the pelvis, feet on the ground at GROUND).
const TORSO_O := Vector2(-133.0, -227.0)
const HEAD_O := Vector2(-50.1, -43.5)
const UPPER_O := Vector2(-53.0, -50.7)
const FORE_O := Vector2(-67.0, -29.0)
const LEG_O := Vector2(-65.0, -27.0)
const BOULDER_O := Vector2(-104.0, -97.9)
const ROCK_O := Vector2(-22.1, -24.2)
const HEART := Vector2(-46, -118)
const EYES := [Vector2(-26, -6), Vector2(2, -9)]
const NECK := Vector2(-96, -200)
const HEAD_SCALE := 1.3
## Shoulders and hips, near side first.
const SHOULDER := [Vector2(-96, -150), Vector2(76, -170)]
const HIP := [Vector2(-32, -8), Vector2(36, -12)]
const ELBOW := Vector2(0, 100)
const FIST := Vector2(-2, 128)
const GROUND := 120.0
## Boulder radius at scale 1 (× 0.85): curled up it is as big as its whole body.
const BOULDER_R := 170.0
const SCALES := [0.8, 0.85, 0.9, 0.95, 1.0]
const ENTER_TIME := 3.4
const HEART_RADIUS := 30.0
const MAGMA := Color(1.0, 0.55, 0.15)
const EYE := Color(1.0, 0.75, 0.3)
const RED := Color(1.0, 0.3, 0.2)
const FAR := Color(0.6, 0.55, 0.55)

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Pose: torso lean and crouch, head tilt, and each arm's shoulder and elbow angles (0 = hanging).
var lean := 0.0
var crouch := 0.0
var head_tilt := 0.0
var shoulder := [0.25, 0.1]
var elbow := [0.2, 0.15]
var glow := 0.0
var eyes := 0.0
var rage := 0.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its core has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0
var roar := 0.0
## How far the chest slabs over its heart have slid apart (1 = open).
var chest := 0.0
## Throwing: which arm, whether it holds a rock, where it aims, throws left this attack.
var arm := 0
var holding := false
var aim := Vector2.ZERO
var throws_left := 0
## Landing marks for rocks in flight: {p, t}.
var marks: Array = []
## Boulder form: 0 = golem, 1 = boulder; its centre, velocity and spin (local).
var ball := 0.0
var ball_pos := Vector2.ZERO
var ball_vel := Vector2.ZERO
var spin := 0.0
var roll_t := 0.0
var homing := false
## (sf89) Its attack was cut short for a super attack: it stands up without a daze.
var cut := false
## 0..1: how brightly its core burns through the boulder (drawing only).
var core_heat := 0.0
## Entrance: each part flies in from the rubble.
var assemble := {"legs": 0.0, "torso": 0.0, "far": 0.0, "near": 0.0, "head": 0.0}
var left_x := -1000.0
var right_x := 300.0
var top_y := -400.0
var ship := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 7070

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]

## --- pose ----------------------------------------------------------------------------------
func torso_xf() -> Transform2D:
	var bob := sin(clock * 1.6) * 3.0 + crouch * 36.0 + roar * sin(clock * 50.0) * 2.0
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2(0, bob * k)) * Transform2D(lean, Vector2.ZERO) * part_offset("torso")

## While assembling, each part is pushed out to the rubble it rises from, spinning.
func part_offset(key: String) -> Transform2D:
	var a: float = assemble.get(key, 1.0)
	if a >= 1.0: return Transform2D.IDENTITY
	var from := {"legs": Vector2(160, 120), "torso": Vector2(260, 260), "far": Vector2(320, 140), "near": Vector2(-180, 240), "head": Vector2(120, -300)}
	var u := 1.0 - a
	var off: Vector2 = from[key] * u * u
	return Transform2D(u * u * 3.0, off)

func head_xf() -> Transform2D:
	return torso_xf() * Transform2D(0.0, NECK) * part_offset("head") * Transform2D(head_tilt + sin(clock * 1.1) * 0.03, Vector2(HEAD_SCALE, HEAD_SCALE), 0.0, Vector2.ZERO)

func upper_xf(side: int) -> Transform2D:
	var key := "near" if side == 0 else "far"
	var sway := sin(clock * 1.3 + side * 1.7) * 0.05
	return torso_xf() * Transform2D(0.0, SHOULDER[side]) * part_offset(key) * Transform2D(shoulder[side] + sway, Vector2.ZERO)

func fore_xf(side: int) -> Transform2D:
	return upper_xf(side) * Transform2D(0.0, ELBOW) * Transform2D(elbow[side], Vector2.ZERO)

func leg_xf(side: int) -> Transform2D:
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO) * Transform2D(0.0, HIP[side]) * part_offset("legs")

func fist_point(side: int) -> Vector2:
	return fore_xf(side) * FIST

func heart_point() -> Vector2:
	return torso_xf() * HEART

func weak_point() -> Vector2:
	# Curled up, its molten core glows in the middle of the boulder.
	return ball_pos if ball > 0.5 else heart_point()

func weak_radius() -> float:
	return HEART_RADIUS * k * (1.3 if ball > 0.5 else 1.0)

## Bouncing around the screen, its core burns through the boulder and can be hurt; hopping back
## home in place, it closes up again.
func core_blazing() -> bool:
	return phase == "roll" and not homing and ball > 0.9

func armored() -> bool:
	return not exposed()

func exposed() -> bool:
	return (chest > 0.5 or core_blazing()) and not super_on

func active() -> bool:
	return phase != "enter"

func radius() -> float:
	return BOULDER_R * k * 0.85

func rest_ball() -> Vector2:
	return Vector2(-10, GROUND * k - radius())

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.75 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	# Rests between attacks are 15% shorter than they were (harder, shorter fights).
	return maxf(0.7, 1.5 - 0.12 * stage) * pace() * 0.85

func next_attack() -> String:
	var order: Array = ["throw", "throw", "boulder"]
	# The Magma Titan adds its eruption.
	if stage >= 5: order = ["throw", "erupt", "boulder", "throw", "erupt"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: the boulder's hops home.
func cut_short() -> void:
	match phase:
		"reach", "windup", "erupt_tell", "dazed":
			holding = false
			throws_left = 0
			marks.clear()
			begin("recover")
		"curl":
			# It unfolds again (from as far as it had curled), then stands.
			cut = true
			begin("uncurl", -0.3 * pace() * (1.0 - ball))
		"roll":
			# The boulder hops home at once, then stands (no daze).
			cut = true
			homing = true
		"uncurl":
			cut = true

func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 90.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	roar = maxf(0.0, roar - delta * 0.8)
	for m in marks: m.t -= delta
	marks = marks.filter(func(m): return m.t > 0.0)
	match phase:
		"enter":
			enter(delta)
		"idle":
			pose_to(delta, 0.0, 0.0, [0.25, 0.1], [0.2, 0.15], 3.0)
			rage = move_toward(rage, 0.0, delta * 2.0)
			if timer >= 0.0:
				match next_attack():
					"throw":
						throws_left = 2 if stage >= 3 else 1
						arm = 0
						begin("reach")
					"boulder":
						begin("curl")
					"erupt":
						# Three spots on the floor around the ship are marked, then lava bursts up.
						for dx in [-160.0, 0.0, 160.0]:
							var x: float = clampf(ship.x + dx, left_x + 60.0, -260.0)
							marks.append({"p": Vector2(x, GROUND * k), "t": 1.1 * pace() + 0.9})
						begin("erupt_tell")
		"reach":
			# It bends and tears a rock out of the ground.
			var a := [0.25, 0.1]
			var e := [0.2, 0.15]
			a[arm] = 0.95
			e[arm] = 0.35
			pose_to(delta, -0.22, 0.45, a, e, 7.0)
			if timer >= 0.4 * pace():
				holding = true
				events.append("grab")
				begin("windup")
		"windup":
			# The rock swings back over its shoulder while a red mark locks onto the ship.
			rage = move_toward(rage, 1.0, delta * 3.0)
			var a := [0.25, 0.1]
			var e := [0.2, 0.15]
			a[arm] = -2.5
			e[arm] = -0.7
			pose_to(delta, 0.12, 0.1, a, e, 6.0)
			if timer < 0.75 * pace() - 0.25: aim = ship
			if timer >= 0.75 * pace():
				begin("hurl")
		"hurl":
			var a := [0.25, 0.1]
			var e := [0.2, 0.15]
			a[arm] = 1.3
			e[arm] = 0.1
			pose_to(delta, -0.2, 0.0, a, e, 22.0)
			if holding and timer >= 0.08:
				holding = false
				events.append("throw")
			if timer >= 0.45:
				throws_left -= 1
				if throws_left > 0:
					arm = 1 - arm
					begin("reach")
				else:
					begin("recover")
		"erupt_tell":
			# Both fists raised high, roaring, heart bare; then it hammers the ground.
			rage = move_toward(rage, 1.0, delta * 3.0)
			roar = maxf(roar, 0.6)
			pose_to(delta, 0.1, 0.1, [-2.6, -2.4], [-0.5, -0.5], 6.0)
			if timer >= 1.1 * pace():
				begin("erupt")
		"erupt":
			pose_to(delta, -0.25, 0.5, [1.2, 1.1], [0.1, 0.1], 20.0)
			if timer >= 0.12 and timer - delta < 0.12:
				events.append("erupt")
			if timer >= 0.6:
				begin("recover")
		"curl":
			# It hunches, folds its arms in and becomes a boulder.
			pose_to(delta, -0.3, 1.0, [1.6, 1.4], [1.9, 1.9], 6.0)
			ball = smoothstep(0.35, 0.8, timer / pace())
			ball_pos = rest_ball()
			if timer >= 0.8 * pace():
				ball = 1.0
				events.append("curled")
				roll_t = 0.0
				homing = false
				ball_vel = Vector2(-620.0 - 30.0 * stage, -760.0)
				begin("roll")
		"roll":
			roll_ball(delta)
		"uncurl":
			# (Twice as quick when cut short for a super attack.)
			var u := timer / pace() * (2.0 if cut else 1.0)
			ball = 1.0 - smoothstep(0.0, 0.6, u)
			pose_to(delta, 0.0, 0.3, [0.25, 0.1], [0.2, 0.15], 10.0 if cut else 5.0)
			if u >= 0.7:
				ball = 0.0
				begin("recover" if cut else "dazed")
				cut = false
		"dazed":
			# Spent: head drooping, arms slack, heart pulsing wide open — double damage.
			pose_to(delta, -0.08, 0.35, [0.05, 0.0], [0.05, 0.05], 3.0)
			head_tilt = sin(clock * 3.0) * 0.18 + 0.2
			if timer >= 2.2:
				begin("recover")
		"recover":
			pose_to(delta, 0.0, 0.0, [0.25, 0.1], [0.2, 0.15], 4.0)
			head_tilt = move_toward(head_tilt, 0.0, delta)
			if timer >= 0.5: begin("idle", idle_time())
	glow = move_toward(glow, 1.0 if phase != "enter" else glow, delta)
	core_heat = move_toward(core_heat, 1.0 if core_blazing() else 0.0, delta * 3.0)
	# Its chest slabs stand open all fight. While it cannot be hurt (its super attack) its heart
	# turns to grey stone instead (sf68; the slabs used to close).
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	var open_goal := 0.0 if not active() else 1.0
	chest = move_toward(chest, open_goal, delta * (5.0 if open_goal > chest else 2.5))

func pose_to(delta: float, l: float, c: float, a: Array, e: Array, rate: float) -> void:
	var w := minf(1.0, delta * rate)
	lean = lerpf(lean, l, w)
	crouch = lerpf(crouch, c, w)
	for s in range(2):
		shoulder[s] = lerpf(shoulder[s], a[s], w)
		elbow[s] = lerpf(elbow[s], e[s], w)

## Where a thrown rock leaves its hand.
func release_point() -> Vector2:
	return fist_point(arm)

## The entrance timeline (see the header).
func enter(delta: float) -> void:
	var t := timer
	var windows := {"legs": [0.2, 0.9], "torso": [0.6, 1.4], "far": [1.0, 1.8], "near": [1.2, 2.0], "head": [1.7, 2.3]}
	for key in windows:
		var w: Array = windows[key]
		var before: float = assemble[key]
		assemble[key] = smoothstep(w[0], w[1], t)
		if before < 1.0 and assemble[key] >= 1.0: events.append("clack")
	glow = smoothstep(2.1, 2.7, t)
	eyes = smoothstep(2.5, 2.7, t)
	if t >= 2.75 and t - delta < 2.75:
		roar = 1.0
		events.append("roar")
	head_tilt = -0.25 * roar
	if t >= ENTER_TIME:
		for key in assemble: assemble[key] = 1.0
		glow = 1.0
		eyes = 1.0
		events.append("ready")
		begin("idle", idle_time())

## The boulder bounces off the floor, the walls and the roof; after a while it heads home.
func roll_ball(delta: float) -> void:
	roll_t += delta
	var r := radius()
	# (Cut short for a super attack, it drops home twice as fast.)
	var g := 3000.0 if cut else 1500.0
	ball_vel.y += g * delta
	ball_pos += ball_vel * delta
	spin += ball_vel.x * delta / r
	var floor_y := GROUND * k - r
	if ball_pos.y > floor_y:
		ball_pos.y = floor_y
		if homing and absf(ball_pos.x - rest_ball().x) < 40.0:
			ball_pos = rest_ball()
			ball_vel = Vector2.ZERO
			events.append("landed")
			begin("uncurl")
			return
		ball_vel.y = -maxf(absf(ball_vel.y) * 0.92, 820.0)
		events.append("bounce")
	if ball_pos.x < left_x + r:
		ball_pos.x = left_x + r
		ball_vel.x = absf(ball_vel.x)
		events.append("wall")
	if ball_pos.x > right_x - r:
		ball_pos.x = right_x - r
		ball_vel.x = -absf(ball_vel.x)
		events.append("wall")
	if ball_pos.y < top_y + r:
		ball_pos.y = top_y + r
		ball_vel.y = absf(ball_vel.y) * 0.5
	if not homing and roll_t >= (3.4 + 0.3 * stage) * pace():
		homing = true
	if homing:
		# Aim each hop so it comes down on its spot.
		var dx: float = rest_ball().x - ball_pos.x
		ball_vel.x = clampf(dx * 1.4, -700.0, 700.0)
		if cut:
			# (Cut short: this hop lands on its spot, however far.)
			var fall := maxf(0.0, floor_y - ball_pos.y)
			var land := (-ball_vel.y + sqrt(ball_vel.y * ball_vel.y + 2.0 * g * fall)) / g
			ball_vel.x = clampf(dx / maxf(land, delta), -2200.0, 2200.0)

## --- contact -------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	if ball > 0.5:
		return p.distance_to(ball_pos) < radius() * 0.92 + pad
	var tx := torso_xf()
	if ((tx.affine_inverse() * p - Vector2(-10, -110)) / Vector2(118.0 + pad / k, 112.0 + pad / k)).length() < 1.0: return true
	if p.distance_to(head_xf() * Vector2.ZERO) < 40.0 * HEAD_SCALE * k + pad: return true
	for s in range(2):
		if p.distance_to(fist_point(s)) < 46.0 * k + pad: return true
		if p.distance_to(fore_xf(s) * Vector2(0, 50)) < 34.0 * k + pad: return true
		if p.distance_to(upper_xf(s) * Vector2(0, 50)) < 36.0 * k + pad: return true
	return false

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if armored(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

## --- drawing -------------------------------------------------------------------------------
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * rig.hurt * 4.0
	var b: float = rig.ball
	if b < 1.0:
		var body := Color(tint, 1.0 - b)
		var mag: float = rig.glow
		var dim := Color(0.5 + 0.5 * mag, 0.5 + 0.5 * mag, 0.5 + 0.5 * mag, 1.0)
		# Far leg and arm (darker, behind), near leg, torso, head, near arm.
		var fold := 1.0 - 0.45 * b
		var stage: int = rig.stage
		var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
		var gtint := Color(1, 1, 1, 1.0 - b)
		if stage >= 5:
			Evolution.aura(n, rig.heart_point() + Vector2(20, -20), 300.0 * rig.k, Color(1.0, 0.55, 0.15), rig.clock, grow * (1.0 - b))
		Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.upper_xf(1) * Transform2D(0.0, UPPER_O), UPPER_GROWTHS, stage, "obsidian", gtint * FAR, grow)
		Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.torso_xf() * Transform2D(0.0, TORSO_O), TORSO_GROWTHS, stage, "obsidian", gtint, grow, "magma")
		draw_part(n, rig.leg_xf(1), LEG, LEG_O, body * FAR * dim, shake, fold)
		draw_arm(n, rig, 1, body * FAR * dim, shake, fold)
		draw_part(n, rig.leg_xf(0), LEG, LEG_O, body * dim, shake, fold)
		draw_part(n, rig.torso_xf(), TORSO, TORSO_O, body * dim, shake, fold)
		# The molten heart, pulsing (wide open and bright while dazed).
		var hp: Vector2 = rig.heart_point() + shake
		var beat := 0.8 + 0.2 * sin(rig.clock * (5.0 + 5.0 * float(rig.phase == "dazed")))
		var open := 1.6 if rig.phase == "dazed" else 1.0
		n.draw_circle(hp, 30.0 * rig.k * beat * open, Color(MAGMA, 0.3 * mag * (1.0 - b)))
		n.draw_circle(hp, 12.0 * rig.k * beat, Color(1.0, 0.9, 0.6, 0.8 * mag * (1.0 - b)))
		CombatArt.stone_core(n, hp, 22.0 * rig.k, rig.stone)
		# The chest slabs over the heart slide apart when it opens.
		var tx: Transform2D = rig.torso_xf()
		for side in [-1.0, 1.0]:
			var at: Vector2 = HEART + Vector2(side * (15.0 + 34.0 * rig.chest), 2.0)
			draw_part(n, tx * Transform2D(0.3 * side + 0.2 * rig.chest * side, Vector2(1.45, 1.6), 0.0, at), ROCK, ROCK_O, body * dim, shake, 1.0)
		Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.head_xf() * Transform2D(0.0, HEAD_O), HEAD_GROWTHS, stage, "obsidian", gtint, grow, "magma")
		draw_part(n, rig.head_xf(), HEAD, HEAD_O, body * dim, shake, fold)
		var eye_col := EYE.lerp(RED, rig.rage)
		for e in EYES:
			var p: Vector2 = rig.head_xf() * e + shake
			var flick: float = 1.0 if rig.phase != "dazed" else 0.4 + 0.6 * float(int(rig.clock * 8.0) % 2)
			n.draw_circle(p, 11.0 * rig.k, Color(eye_col, 0.35 * rig.eyes * flick * (1.0 - b)))
			n.draw_circle(p, 4.5 * rig.k, Color(1.0, 0.95, 0.7, rig.eyes * flick * (1.0 - b)))
		Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.upper_xf(0) * Transform2D(0.0, UPPER_O), UPPER_GROWTHS, stage, "obsidian", gtint, grow)
		draw_arm(n, rig, 0, body * dim, shake, fold)
		if rig.holding:
			var fp: Vector2 = rig.fist_point(rig.arm) + shake
			n.draw_set_transform(fp + Vector2(0, -20) * rig.k, rig.clock * 2.0, Vector2(rig.k, rig.k))
			n.draw_texture(ROCK, ROCK_O, tint)
			n.draw_set_transform(Vector2.ZERO)
		if rig.phase == "dazed":
			var hc: Vector2 = rig.head_xf() * Vector2(0, -36)
			for i in range(3):
				var a: float = rig.clock * 4.0 + i * TAU / 3.0
				n.draw_circle(hc + Vector2(cos(a) * 34.0, sin(a) * 10.0) * rig.k, 3.0, Color(1.0, 0.85, 0.4, 0.9))
	if b > 0.0:
		# The boulder, with a shadow on the ground under it.
		var bp: Vector2 = rig.ball_pos
		var floor_y: float = GROUND * rig.k
		var h: float = clampf((floor_y - bp.y) / 500.0, 0.0, 1.0)
		n.draw_set_transform(Vector2(bp.x, floor_y), 0.0, Vector2(1.0, 0.25))
		n.draw_circle(Vector2.ZERO, rig.radius() * (1.0 - 0.5 * h), Color(0, 0, 0, 0.35 * b))
		# (The boulder sprite has a radius of about 100 px.)
		n.draw_set_transform(bp, rig.spin, Vector2.ONE * rig.radius() / 100.0 * lerpf(0.6, 1.0, b))
		n.draw_texture(BOULDER, BOULDER_O, Color(tint, b))
		n.draw_set_transform(Vector2.ZERO)
		n.draw_circle(bp, rig.radius() * 1.1, Color(MAGMA, 0.12 * b))
		# While it bounces around the screen its molten core burns through the rock: glowing
		# cracks turn with it and the core blazes in the middle. It cools as it hops home.
		var heat: float = rig.core_heat * b
		if heat > 0.01:
			var r: float = rig.radius()
			for c in range(6):
				var a: float = rig.spin + c * TAU / 6.0 + 0.3 * sin(c * 2.1)
				var pts := PackedVector2Array([bp])
				for j in range(1, 4):
					pts.append(bp + Vector2.from_angle(a + 0.25 * sin(j * 1.7 + c)) * r * (0.28 * j))
				n.draw_polyline(pts, Color(MAGMA, 0.55 * heat), 7.0 * rig.k)
				n.draw_polyline(pts, Color(1.0, 0.85, 0.45, 0.9 * heat), 2.5 * rig.k)
			var pulse := 0.85 + 0.15 * sin(rig.clock * 9.0)
			n.draw_circle(bp, 58.0 * rig.k * pulse, Color(MAGMA, 0.3 * heat))
			n.draw_circle(bp, 34.0 * rig.k * pulse, Color(1.0, 0.55, 0.15, 0.85 * heat))
			n.draw_circle(bp, 16.0 * rig.k, Color(1.0, 0.95, 0.7, heat))
	# The throw mark while it winds up, and the landing marks of rocks in flight.
	if rig.phase == "windup":
		draw_mark(n, rig.aim, rig.clock)
	for m in rig.marks:
		draw_mark(n, m.p, rig.clock)

static func draw_mark(n: Node2D, p: Vector2, clock: float) -> void:
	var blink := 0.5 + 0.5 * sin(clock * 20.0)
	n.draw_arc(p, 30.0 + 6.0 * blink, 0, TAU, 24, Color(1.0, 0.3, 0.25, 0.85), 2.5)
	n.draw_line(p + Vector2(-44, 0), p + Vector2(-22, 0), Color(1, 0.3, 0.25, 0.8), 2)
	n.draw_line(p + Vector2(22, 0), p + Vector2(44, 0), Color(1, 0.3, 0.25, 0.8), 2)

static func draw_part(n: Node2D, xf: Transform2D, tex: Texture2D, origin: Vector2, c: Color, shake: Vector2, fold: float) -> void:
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf * Transform2D(0.0, Vector2(fold, fold), 0.0, Vector2.ZERO))
	n.draw_texture(tex, origin, c)
	n.draw_set_transform(Vector2.ZERO)

static func draw_arm(n: Node2D, rig: RefCounted, side: int, c: Color, shake: Vector2, fold: float) -> void:
	draw_part(n, rig.upper_xf(side), UPPER, UPPER_O, c, shake, fold)
	draw_part(n, rig.fore_xf(side), FORE, FORE_O, c, shake, fold)

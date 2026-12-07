extends RefCounted
## GRIMFROST (World 8 boss): an evil space snowman. Three packed snowballs (painted with volume:
## lumpy packed snow, a cold under-light and an aurora rim), a battered top hat, coal eyes that
## burn red and follow the ship, a jagged coal grin with icicle fangs, a crooked carrot nose,
## twisted branch arms with icicle claws, a tattered crimson scarf flapping in the wind, and a
## ring of ice shards orbiting its chest. Everything moves: it breathes (each ball swells a beat
## after the one below), sways, blinks, and jiggles on springs when it lands, throws or is hit.
##
## Entrance, "The snow gathers" (3.9 s, harmless): a snowball rolls in and settles; a second rolls
## in behind it and hops up on top; the head drops onto the stack; the hat spins down onto the
## head; branches sprout, the scarf unfurls, its eyes ignite and it grins and roars.
## Attacks (each telegraphed, then the snow lids over its chest slide apart for a moment):
##   lob:      its far arm scoops a snowball and winds back while red marks lock onto the ship;
##             the ball splits in flight (1, 2 or 3 pieces by sector) and bursts where each lands.
##   breath:   it turns its head to the ship, a red cone is marked from its mouth, then it exhales
##             a freezing blast down the cone.
##   headthrow (sector 3+): it tears off its own head and hurls it at the marked spot; the head
##             boomerangs back in a loop. Its core is bare until the head is back.
##   nova (sector 5, ABSOLUTE ZERO): its core blazes and fires two rings of ice shards.
## The frost core in its chest is the weak point: covered by two snow lids that slide apart after
## every attack, through the head throw and the nova's tell.
const BASES := [preload("res://assets/snow-base0.png"), preload("res://assets/snow-base1.png"), preload("res://assets/snow-base2.png")]
const TORSOS := [preload("res://assets/snow-torso0.png"), preload("res://assets/snow-torso1.png"), preload("res://assets/snow-torso2.png")]
const HEADS := [preload("res://assets/snow-head0.png"), preload("res://assets/snow-head1.png"), preload("res://assets/snow-head2.png")]
## The lids are the torso's own surface over the hollow, cut in two: they fit it exactly when shut.
const LIDS_L := [preload("res://assets/snow-lidL0.png"), preload("res://assets/snow-lidL1.png"), preload("res://assets/snow-lidL2.png")]
const LIDS_R := [preload("res://assets/snow-lidR0.png"), preload("res://assets/snow-lidR1.png"), preload("res://assets/snow-lidR2.png")]
const ZERO_CORE := preload("res://assets/absolute-zero-core.png")
const CORE_ATLASES := [preload("res://assets/grimfrost-core-i.png"), preload("res://assets/grimfrost-core-ii.png"), ZERO_CORE]
const CORE_CELL := 78
const CORE_LAST_FRAME := 20
const HAT = preload("res://assets/snow-hat.png")
const BALL = preload("res://assets/snow-ball.png")
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## Ball radii (sprite px); the local origin is where the base meets the ground.
const BASE_R := 112.0
const TORSO_R := 84.0
const HEAD_R := 64.0
const BASE_Y := -104.0
const TORSO_Y := -262.0
const HEAD_Y := -382.0
## The chest hollow holding its frost core (torso px from the torso's centre).
const HOLLOW := Vector2(4, 6)
const CORE_R := 30.0
const SCALES := [0.86, 0.9, 0.94, 0.98, 1.02]
const ENTER_TIME := 3.9
## Face features in head px: it faces left, three-quarter view.
const EYES := [Vector2(-40, -12), Vector2(-6, -16)]
const NOSE := [Vector2(-24, 4), Vector2(-60, -1), Vector2(-100, 10)]
const MOUTH := [Vector2(-62, 14), Vector2(-52, 25), Vector2(-39, 31), Vector2(-25, 34), Vector2(-11, 32), Vector2(1, 26), Vector2(10, 16)]
## Shoulders in torso px: near (toward the ship, in front) and far (behind the torso).
const SHOULDER := [Vector2(-72, -26), Vector2(66, -38)]
const UPPER_LEN := 80.0
const FORE_LEN := 66.0
## Rest pose: arm angles (0 = right, -PI/2 = up) and elbow bends.
const REST_UP := [PI + 0.5, -0.55]
const REST_BEND := [0.55, -0.6]
const RED := Color(1.0, 0.22, 0.12)
const EMBER := Color(1.0, 0.6, 0.35)
const FROST := Color(0.62, 0.95, 1.0)
const ICE := Color(0.78, 0.94, 1.0)
const ICE_DARK := Color(0.32, 0.56, 0.84)
const SCARF := Color(0.56, 0.07, 0.13)
const SCARF_DARK := Color(0.28, 0.03, 0.07)
const SCARF_BAND := Color(0.1, 0.06, 0.1)
const COAL := Color(0.07, 0.07, 0.09)
const COAL_LIT := Color(0.3, 0.3, 0.36)
const BARK := Color(0.24, 0.16, 0.12)
const BARK_LIT := Color(0.46, 0.34, 0.25)
const CARROT := Color(0.96, 0.46, 0.1)
const CARROT_DARK := Color(0.62, 0.22, 0.05)

var stage := 1
var k := 0.8
var form := 0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
var ship := Vector2.ZERO
var left_x := -1000.0
var right_x := 300.0
var top_y := -500.0
var rng := RandomNumberGenerator.new()
## Pose, eased toward targets: body lean, crouch, head tilt, arm angles [near, far] and bends.
var lean := 0.0
var lean_goal := 0.0
var crouch := 0.0
var head_tilt := 0.0
var arm_up := [PI + 0.5, -0.55]
var arm_bend := [0.55, -0.6]
var jaw := 0.0
var eyes := 0.0
var grin := 0.0
var arm_grow := 0.0
var scarf_len := 0.0
var claw_glow := 0.0
## How far the snow lids over its core have slid apart (1 = open), and how bright the core burns.
var open := 0.0
var core_glow := 0.3
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its core has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0
var blink := 0.0
var blink_wait := 2.5
var look := Vector2.ZERO
## Ice shards orbiting its chest (their angle advances faster while it attacks).
var shard_phase := 0.0
var shard_speed := 1.0
## WHITEOUT (its super attack): a blizzard howls across the screen.
var whiteout := false
const STAGGER_TIME := 2.0
var cover := preload("res://scripts/whiteout.gd").new()
var storm := 0.0
## Springs for the jiggle of [base, torso, head, hat] and each ball's squash.
var wob: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var wob_v: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var sq: Array = [0.0, 0.0, 0.0]
var sq_v: Array = [0.0, 0.0, 0.0]
## Entrance offsets (unscaled px) for [base, torso, head, hat], and each ball's roll angle.
var enter_off: Array = [Vector2(4000, 0), Vector2(4000, 0), Vector2(0, -2000), Vector2(0, -2000)]
var roll: Array = [0.0, 0.0, 0.0]
var hat_spin := 0.0
## Lob: marks shown while it winds up, landing marks of pieces in flight, the ball in its claw.
var aim_marks: Array = []
var marks: Array = []
var holding := 0.0
## Breath: where it aims (locked late in the tell), its direction and strength.
var breath_aim := Vector2.ZERO
var breath_dir := Vector2.LEFT
var breath_power := 0.0
## Head throw: the head flies free along a loop and spins.
var head_away := false
var head_pos := Vector2.ZERO
var head_spin := 0.0
var head_goal := Vector2.ZERO
var head_lift := 0.0
## How firmly its hands grip its head (0..1): sway stops and the claws curl in.
var grip := 0.0
var throw_from := Vector2.ZERO
var fly_from := Vector2.ZERO
var catch_from := Vector2.ZERO
var catch_spin := 0.0
var nova_left := 0

func _init() -> void:
	rng.seed = 8080

func configure(sector: int) -> void:
	stage = clampi(sector, 1, 5)
	k = SCALES[stage - 1]
	form = 0 if stage <= 2 else (1 if stage <= 4 else 2)

## --- pose ----------------------------------------------------------------------------------
## Its stack sways about the ground; higher balls sway further (and a beat later).
func sway(p: Vector2, amount: float) -> Vector2:
	return p.rotated(lean * amount)

func breathe(lag: float) -> float:
	return sin(clock * 1.9 - lag)

func base_c() -> Vector2:
	var p := Vector2(0, BASE_Y * (1.0 - 0.012 * breathe(0.0)) + crouch * 8.0)
	return (sway(p, 0.3) + enter_off[0] + wob[0] + Vector2(0, BASE_R * sq[0])) * k

func torso_c() -> Vector2:
	var p := Vector2(-6, TORSO_Y * (1.0 + 0.008 * breathe(0.6)) + crouch * 24.0)
	return (sway(p, 0.75) + enter_off[1] + wob[1] + Vector2(0, TORSO_R * sq[1] * 0.6)) * k

func torso_rot() -> float:
	return lean * 0.75

func head_home() -> Vector2:
	var p := Vector2(-10, HEAD_Y * (1.0 + 0.01 * breathe(1.2)) + crouch * 34.0 - head_lift * 26.0)
	return (sway(p, 1.1) + enter_off[2] + wob[2]) * k

func head_c() -> Vector2:
	return head_pos if head_away else head_home()

func head_rot() -> float:
	var shake := sin(clock * 47.0) * 0.05 * head_lift
	return head_tilt + lean * 0.9 + shake + (head_spin if head_away else 0.0)

## A point in head px (rotating with the head) / torso px, to local.
func head_point(v: Vector2) -> Vector2:
	return head_c() + (v * k).rotated(head_rot())

func torso_point(v: Vector2) -> Vector2:
	return torso_c() + (v * k).rotated(torso_rot())

func mouth_point() -> Vector2:
	return head_point(Vector2(-28, 30))

func weak_point() -> Vector2:
	return torso_point(HOLLOW)

func weak_radius() -> float:
	return CORE_R * k

func exposed() -> bool:
	return open > 0.5 and active() and not super_on and not whiteout

func armored() -> bool:
	return not exposed()

func active() -> bool:
	return phase != "enter"

## Arm joints: shoulder, elbow, hand (local).
func arm_points(side: int) -> Array:
	var s: Vector2 = torso_point(SHOULDER[side])
	var sway_a: float = sin(clock * 1.4 + side * 1.3) * 0.07 * (1.0 - grip)
	var up: float = arm_up[side] + sway_a
	var e: Vector2 = s + Vector2.from_angle(up) * UPPER_LEN * k * arm_grow
	var h: Vector2 = e + Vector2.from_angle(up + arm_bend[side] + sway_a * 0.8) * FORE_LEN * k * arm_grow
	return [s, e, h]

func hand_dir(side: int) -> Vector2:
	var p: Array = arm_points(side)
	return (p[2] - p[1]).normalized()

func hand_point(side: int) -> Vector2:
	return arm_points(side)[2]

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.55, 1.3 - 0.12 * stage) * pace()

func next_attack() -> String:
	var order: Array = ["lob", "breath"]
	if stage >= 3: order = ["lob", "breath", "headthrow"]
	if stage >= 5: order = ["lob", "nova", "headthrow", "breath", "nova"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func hit() -> void:
	hurt = 0.25
	wob_v[1] += Vector2(rng.randf_range(20.0, 60.0), rng.randf_range(-30.0, 30.0))
	wob_v[2] += Vector2(rng.randf_range(30.0, 80.0), rng.randf_range(-40.0, 20.0))
	sq_v[1] += 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a head already thrown or a breath.
func cut_short() -> void:
	match phase:
		"lob_tell":
			holding = 0.0
			aim_marks.clear()
			begin("recover")
		"breath_tell", "nova_tell", "nova":
			nova_left = 0
			breath_power = 0.0
			begin("recover")
		"head_tell", "head_throw":
			if not head_away:
				grip = 0.0
				begin("recover")
			else:
				# It sets its head back on its shoulders instead of throwing it.
				catch_from = head_pos
				catch_spin = head_spin
				begin("head_catch")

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
	springs(delta)
	for m in marks: m.t -= delta
	marks = marks.filter(func(m): return m.t > 0.0)
	# Blinks: a quick squeeze of its burning eyes every few seconds.
	blink_wait -= delta
	if blink_wait <= 0.0:
		blink_wait = rng.randf_range(2.2, 4.5)
		blink = 1.0
	blink = maxf(0.0, blink - delta * 6.0)
	var want: Vector2 = ((ship - head_point(EYES[0])) / 320.0).limit_length(1.0)
	look = look.lerp(want, minf(1.0, delta * 5.0))
	var rest_jaw := 0.04 + 0.03 * sin(clock * 2.3)
	match phase:
		"enter":
			enter(delta)
		"idle":
			pose_to(delta, 0.0, 0.0, REST_UP, REST_BEND, 3.0)
			jaw = move_toward(jaw, rest_jaw, delta * 2.0)
			head_tilt = lerpf(head_tilt, 0.0, minf(1.0, delta * 3.0))
			if timer >= 0.0 and not whiteout:
				match next_attack():
					"lob":
						holding = 0.0
						begin("lob_tell")
					"breath":
						begin("breath_tell")
					"headthrow":
						begin("head_tell")
					"nova":
						nova_left = 2
						begin("nova_tell")
			if whiteout:
				# Conducting the blizzard: claws raised, shards whirling.
				if cover.blasting():
					pose_to(delta, -0.13, 0.24, [-2.78, -2.92], [0.22, -0.12], 12.0)
				else:
					pose_to(delta, 0.03, 0.1, [-1.95, -1.1], [-0.3, 0.3], 4.0)
				claw_glow = move_toward(claw_glow, 1.0, delta * 3.0)
				jaw = move_toward(jaw, 0.55, delta * 3.0)
		"staggered":
			# The casting arms drop and the heavy head pitches forward, baring the chest.
			var slump := 1.0 - smoothstep(STAGGER_TIME - 0.38, STAGGER_TIME, timer)
			pose_to(delta, -0.17 * slump, 0.82 * slump, [2.3, 0.92], [-0.2, 0.12], 13.0)
			head_tilt = lerpf(head_tilt, -0.28 * slump, minf(1.0, delta * 12.0))
			jaw = move_toward(jaw, 0.38 * slump, delta * 4.0)
			if timer >= STAGGER_TIME - 0.00001: begin("idle")
		"lob_tell":
			# Its far arm scoops snow behind it, then winds back over its shoulder.
			var t: float = timer / (0.75 * pace())
			if t < 0.45:
				pose_to(delta, 0.06, 0.25, [REST_UP[0], 0.9], [REST_BEND[0], 0.9], 8.0)
				holding = move_toward(holding, 1.0, delta * 2.5)
			else:
				pose_to(delta, 0.08, 0.05, [REST_UP[0] + 0.15, 0.25], [REST_BEND[0], -0.3], 7.0)
				holding = move_toward(holding, 1.0, delta * 4.0)
			if timer < 0.75 * pace() - 0.25:
				aim_marks = lob_targets()
			if timer >= 0.75 * pace():
				begin("lob_throw")
		"lob_throw":
			# Over the top and forward.
			pose_to(delta, -0.06, 0.0, [REST_UP[0], -2.55], [REST_BEND[0], -0.2], 16.0)
			if holding > 0.0 and timer >= 0.1:
				holding = 0.0
				events.append("lob")
				wob_v[1] += Vector2(-70, 0)
				wob_v[2] += Vector2(-90, 10)
			if timer >= 0.45:
				aim_marks.clear()
				begin("recover")
		"breath_tell":
			# It turns to the ship, jaw creaking open, frost gathering in its mouth; a red cone
			# marks where the blast will go (locked a quarter second early).
			var tell: float = maxf(0.7, 0.9 * pace())
			pose_to(delta, -0.05, 0.12, [REST_UP[0] - 0.2, REST_UP[1] + 0.3], REST_BEND, 5.0)
			if timer < tell - 0.25:
				breath_aim = ship
				breath_dir = aim_dir(breath_aim)
			var tilt: float = clampf(wrapf(breath_dir.angle() - PI, -PI, PI), -0.55, 0.55)
			head_tilt = lerpf(head_tilt, tilt * 0.8, minf(1.0, delta * 8.0))
			jaw = move_toward(jaw, 0.6, delta * 1.2)
			if timer >= tell:
				begin("breath")
				events.append("breath")
		"breath":
			jaw = move_toward(jaw, 1.0, delta * 10.0)
			breath_power = minf(1.0, timer / 0.12) * clampf((1.0 - timer) / 0.15, 0.0, 1.0)
			wob_v[2] += Vector2(90.0, 0.0) * delta
			if timer >= 1.0:
				breath_power = 0.0
				begin("recover")
		"head_tell":
			# It reaches up with both hands and grips its own head, twists it off its shoulders
			# with a pop of snow, and hauls it up and back over its shoulder while a mark locks
			# onto the ship.
			var tell: float = head_tell_time()
			var home := head_home()
			grip = move_toward(grip, 1.0, delta * 3.5)
			if timer < 0.3:
				lean_goal = lerpf(lean_goal, 0.02, minf(1.0, delta * 6.0))
			else:
				if not head_away:
					head_away = true
					head_pos = home
				var twist: float = smoothstep(0.3, 0.4, timer) * (1.0 - smoothstep(0.58, 0.68, timer))
				var pull: float = smoothstep(0.3, 0.65, timer)
				var back: float = smoothstep(0.65, tell, timer)
				head_spin = sin((timer - 0.3) * 30.0) * 0.22 * twist + 0.35 * back
				head_pos = home + Vector2(0, -26.0 * pull) * k + Vector2(46, -52) * k * back + Vector2(sin(clock * 41.0), 0) * 2.0 * twist
				lean_goal = lerpf(lean_goal, 0.09 * back, minf(1.0, delta * 6.0))
				crouch = lerpf(crouch, 0.12 * (1.0 - back), minf(1.0, delta * 6.0))
				if timer >= 0.56 and timer - delta < 0.56:
					events.append("head_off")
					sq_v[1] += 0.9
					wob_v[1] += Vector2(0, 60)
			reach_head(delta, 9.0 if timer < 0.3 else 18.0)
			if timer < tell - 0.25:
				head_goal = Vector2(clampf(ship.x, left_x + 90.0, -240.0), clampf(ship.y, top_y + 60.0, -40.0))
			if timer >= tell:
				throw_from = head_pos
				begin("head_throw")
		"head_throw":
			# Both arms whip forward over its head and let go.
			var v: float = clampf(timer / 0.16, 0.0, 1.0)
			var release: Vector2 = head_home() + Vector2(-115, -45) * k
			head_pos = bezier(throw_from, (throw_from + release) * 0.5 + Vector2(-10, -40) * k, release, v * v)
			head_spin = lerpf(0.35, -0.6, v)
			lean_goal = lerpf(lean_goal, -0.09, minf(1.0, delta * 14.0))
			reach_head(delta, 30.0)
			if timer >= 0.16:
				fly_from = head_pos
				grip = 0.0
				events.append("head_thrown")
				wob_v[1] += Vector2(-80, 0)
				begin("head_fly")
		"head_fly":
			fly_head(delta)
		"head_catch":
			# It catches its head in both hands and sets it back down on its shoulders.
			var v: float = clampf(timer / 0.32, 0.0, 1.0)
			var home := head_home()
			head_pos = catch_from.lerp(home, v * v * (3.0 - 2.0 * v))
			head_spin = lerp_angle(catch_spin, 0.0, v)
			grip = move_toward(grip, 1.0, delta * 8.0)
			reach_head(delta, 20.0)
			if timer >= 0.32:
				head_away = false
				head_spin = 0.0
				head_pos = home
				sq_v[2] += 1.2
				sq_v[1] += 0.6
				wob_v[2] += Vector2(0, 120)
				events.append("catch")
				begin("recover")
		"nova_tell":
			# Arms spread, the lids flung open, its core blazing; ice gathers into it.
			pose_to(delta, 0.05, 0.2, [PI + 0.15, -0.1], [0.2, -0.2], 5.0)
			core_glow = move_toward(core_glow, 1.0, delta * 1.5)
			shard_speed = move_toward(shard_speed, 4.0, delta * 4.0)
			if timer >= maxf(0.75, 0.95 * pace()):
				events.append("nova")
				nova_left -= 1
				sq_v[1] -= 0.8
				begin("nova")
		"nova":
			if nova_left > 0 and timer >= 0.4:
				events.append("nova")
				nova_left -= 1
				sq_v[1] -= 0.6
			if timer >= 0.8: begin("recover")
		"recover":
			# Winded after the attack: the lids slide apart and its core is bare.
			pose_to(delta, 0.0, 0.15, REST_UP, REST_BEND, 4.0)
			jaw = move_toward(jaw, rest_jaw, delta * 2.0)
			head_tilt = lerpf(head_tilt, 0.0, minf(1.0, delta * 4.0))
			if timer >= 1.35: begin("idle", idle_time())
	if phase != "breath": breath_power = 0.0
	if not whiteout: claw_glow = move_toward(claw_glow, 0.0, delta * 3.0)
	var attacking: bool = phase in ["nova_tell", "nova"] or whiteout
	if phase != "nova_tell": shard_speed = move_toward(shard_speed, 3.0 if attacking else 1.0, delta * 2.0)
	shard_phase += delta * 0.7 * shard_speed
	storm = move_toward(storm, 1.0 if whiteout else 0.0, delta * 1.5)
	# Its snow lids stay open all fight. While it cannot be hurt (its super attack) its core turns
	# to grey stone instead (sf68; the lids used to close).
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	var open_goal := 1.0 if active() else 0.0
	if phase not in ["head_tell", "head_throw", "head_fly", "head_catch"]: grip = move_toward(grip, 0.0, delta * 3.0)
	open = move_toward(open, open_goal, delta * (4.0 if open_goal > open else 2.5))
	if phase not in ["nova_tell", "nova"]: core_glow = move_toward(core_glow, (0.3 + 0.7 * open) * (1.0 - stone), delta * 2.0)
	lean = lerpf(lean, lean_goal + sin(clock * 0.9) * 0.025, minf(1.0, delta * 4.0))
	cache_body()

## Contact points worked out once per step (collision and the autopilot ask for them many times).
var c_base := Vector2.ZERO
var c_torso := Vector2.ZERO
var c_head := Vector2.ZERO
var c_mouth := Vector2.ZERO
var c_hands: Array = [Vector2.ZERO, Vector2.ZERO]

func cache_body() -> void:
	c_base = base_c()
	c_torso = torso_c()
	c_head = head_c()
	c_mouth = mouth_point()
	c_hands = [hand_point(0), hand_point(1)]

func pose_to(delta: float, l: float, c: float, a: Array, b: Array, rate: float) -> void:
	var w := minf(1.0, delta * rate)
	lean_goal = lerpf(lean_goal, l, w)
	crouch = lerpf(crouch, c, w)
	for s in range(2):
		# Arms swing the short way round (over the top for the lob), never through the body.
		arm_up[s] = lerp_angle(arm_up[s], a[s], w)
		arm_bend[s] = lerpf(arm_bend[s], b[s], w)

## Damped springs: parts jiggle and settle after a landing, a throw or a hit.
func springs(delta: float) -> void:
	var steps := 2
	var dt := delta / steps
	for _i in range(steps):
		for j in range(4):
			var a: Vector2 = -170.0 * wob[j] - 11.0 * wob_v[j]
			wob_v[j] += a * dt
			wob[j] += wob_v[j] * dt
		for j in range(3):
			var b: float = -200.0 * sq[j] - 12.0 * sq_v[j]
			sq_v[j] += b * dt
			sq[j] = clampf(sq[j] + sq_v[j] * dt, -0.25, 0.25)

## Where the snowball's pieces land: the ship, then either side of it (sector 2 and 3+).
func lob_targets() -> Array:
	var goal := Vector2(clampf(ship.x, left_x + 70.0, -250.0), clampf(ship.y, top_y + 40.0, 0.0))
	var out: Array = [goal]
	if stage >= 2:
		out.append(goal + Vector2(-160.0, 30.0))
	if stage >= 3:
		out.append(goal + Vector2(160.0, -30.0))
	for i in range(out.size()):
		out[i] = Vector2(clampf(out[i].x, left_x + 60.0, -230.0), clampf(out[i].y, top_y + 40.0, 0.0))
	return out

## The breath's direction toward `at`, kept within a cone in front of its face.
func aim_dir(at: Vector2) -> Vector2:
	var d: Vector2 = (at - mouth_point()).normalized()
	var a: float = clampf(wrapf(d.angle(), 0.0, TAU), PI - 0.75, PI + 0.75)
	return Vector2.from_angle(a)

## The breath cone: its length to the screen edge and half-width at distance `s` from the mouth.
func breath_length() -> float:
	return 1500.0

func breath_half(s: float) -> float:
	return 18.0 + s * 0.07

func breath_hits(p: Vector2, pad: float) -> bool:
	if breath_power < 0.5: return false
	var o := c_mouth
	var s: float = (p - o).dot(breath_dir)
	if s < 0.0 or s > breath_length(): return false
	return absf((p - o).cross(breath_dir)) < breath_half(s) * 0.8 + pad

## The head flies from where it was let go out to the mark on a high arc, hangs, then loops back
## low; as it comes home its hands reach up to catch it.
func fly_head(delta: float) -> void:
	head_spin -= delta * 13.0
	var home := head_home()
	var above: Vector2 = home + Vector2(0, -34) * k
	var out_t := 0.6
	var hang := 0.15
	var back_t := 0.72
	if timer < out_t:
		var u: float = timer / out_t
		var e := 1.0 - (1.0 - u) * (1.0 - u)
		head_pos = bezier(fly_from, (fly_from + head_goal) * 0.5 + Vector2(0, -160.0 * k), head_goal, e)
	elif timer < out_t + hang:
		head_pos = head_goal + Vector2(sin(clock * 30.0), cos(clock * 26.0)) * 3.0
	elif timer < out_t + hang + back_t:
		var u: float = (timer - out_t - hang) / back_t
		var e := u * u * (3.0 - 2.0 * u)
		head_pos = bezier(head_goal, (above + head_goal) * 0.5 + Vector2(0, 200.0 * k), above, e)
		if u > 0.55:
			grip = move_toward(grip, 1.0, delta * 4.0)
			reach_head(delta, 10.0)
	else:
		catch_from = head_pos
		catch_spin = head_spin
		begin("head_catch")
		return
	if timer < 0.35:
		# Follow-through: arms flung forward, then settling.
		pose_to(delta, -0.05, 0.05, [PI + 0.1, PI - 0.3], [0.3, 0.2], 8.0)
	elif grip < 0.05:
		pose_to(delta, 0.0, 0.1, REST_UP, REST_BEND, 4.0)

func head_tell_time() -> float:
	return maxf(1.0, 1.15 * pace())

## Two-bone IK: the arm's (shoulder angle, elbow bend) that puts its hand on `target`, elbow out.
func ik(side: int, target: Vector2) -> Vector2:
	var s: Vector2 = torso_point(SHOULDER[side])
	var l1: float = UPPER_LEN * k * arm_grow
	var l2: float = FORE_LEN * k * arm_grow
	var to := target - s
	var d := clampf(to.length(), absf(l1 - l2) + 1.0, l1 + l2 - 0.5)
	var goal: Vector2 = s + to.normalized() * d
	var c := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var off := acos(c)
	var best := Vector2.ZERO
	var best_score := -INF
	for sgn: float in [-1.0, 1.0]:
		var up: float = to.angle() + sgn * off
		var e: Vector2 = s + Vector2.from_angle(up) * l1
		var score: float = -e.x if side == 0 else e.x
		if score > best_score:
			best_score = score
			best = Vector2(up, wrapf((goal - e).angle() - up, -PI, PI))
	return best

## Where each hand grips the head: the near hand on its near side, the far hand behind.
func grip_point(side: int) -> Vector2:
	var local := Vector2(-HEAD_R * 0.98, 14) if side == 0 else Vector2(HEAD_R * 0.98, 6)
	return head_c() + (local * k).rotated(head_rot())

func reach_head(delta: float, rate: float) -> void:
	var w := minf(1.0, delta * rate)
	for side in range(2):
		var a: Vector2 = ik(side, grip_point(side))
		arm_up[side] = lerp_angle(arm_up[side], a.x, w)
		arm_bend[side] = lerp_angle(arm_bend[side], a.y, w)

static func bezier(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)

## The entrance timeline (see the header).
func enter(delta: float) -> void:
	var t := timer
	var reach: float = right_x / k + 160.0
	# The base rolls in and settles.
	var u: float = clampf(t / 1.3, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - u, 3.0)
	enter_off[0] = Vector2((1.0 - e) * reach, -absf(sin(e * PI * 3.0)) * 10.0 * (1.0 - e))
	roll[0] = -enter_off[0].x / BASE_R
	# The torso rolls in along the ground behind it, then hops up on top.
	var ground: float = -TORSO_Y - TORSO_R
	if t < 1.7:
		var v: float = clampf((t - 0.45) / 1.25, 0.0, 1.0)
		var ev := 1.0 - pow(1.0 - v, 3.0)
		enter_off[1] = Vector2(230.0 + (1.0 - ev) * reach, ground)
		roll[1] = -enter_off[1].x / TORSO_R
	else:
		var v: float = clampf((t - 1.7) / 0.45, 0.0, 1.0)
		enter_off[1] = Vector2(230.0 * (1.0 - v), ground * (1.0 - v) - sin(v * PI) * 150.0)
		roll[1] = -230.0 / TORSO_R + v * 1.5
	# The head drops onto the stack; the hat spins down after it.
	var hv: float = clampf((t - 2.15) / 0.42, 0.0, 1.0)
	enter_off[2] = Vector2(0, -800.0 * (1.0 - hv * hv))
	var hatv: float = clampf((t - 2.7) / 0.4, 0.0, 1.0)
	enter_off[3] = Vector2(-40.0 * (1.0 - hatv), -600.0 * (1.0 - hatv * hatv))
	hat_spin = (1.0 - hatv) * 7.0
	for landing in [[1.3, 0], [2.15, 1], [2.57, 2], [3.1, 3]]:
		var at: float = landing[0]
		if t >= at and t - delta < at:
			var j: int = landing[1]
			events.append("thump")
			if j < 3: sq_v[j] += 1.6
			if j >= 1: sq_v[0] += 0.8
			if j == 3: wob_v[3] += Vector2(0, 160)
	if t >= 2.15: enter_off[1] = Vector2.ZERO
	if t >= 2.57: enter_off[2] = Vector2.ZERO
	if t >= 3.1: enter_off[3] = Vector2.ZERO
	arm_grow = smoothstep(2.9, 3.35, t)
	scarf_len = smoothstep(2.95, 3.5, t)
	eyes = smoothstep(3.3, 3.45, t)
	grin = smoothstep(3.35, 3.7, t)
	if t >= 3.3 and t - delta < 3.3: events.append("ignite")
	if t >= 3.55 and t - delta < 3.55:
		events.append("roar")
		wob_v[2] += Vector2(0, -80)
	jaw = 0.85 * smoothstep(3.5, 3.6, t) * (1.0 - smoothstep(3.75, 3.9, t))
	if t >= ENTER_TIME:
		for j in range(4): enter_off[j] = Vector2.ZERO
		roll = [0.0, 0.0, 0.0]
		arm_grow = 1.0
		scarf_len = 1.0
		eyes = 1.0
		grin = 1.0
		events.append("ready")
		begin("idle", idle_time())

## --- contact -------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	if p.distance_to(c_base) < BASE_R * 0.92 * k + pad: return true
	if p.distance_to(c_torso) < TORSO_R * 0.92 * k + pad: return true
	if p.distance_to(c_head) < HEAD_R * 0.9 * k + pad: return true
	for h: Vector2 in c_hands:
		if p.distance_to(h) < 22.0 * k + pad: return true
	return false

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if armored(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

## --- drawing -------------------------------------------------------------------------------
## All the flat-coloured shapes (arms, scarf, face, shards, mist, breath...) are gathered into one
## triangle mesh per layer and sent to the renderer in a single command between the painted
## sprites, so the whole snowman costs about a dozen draw calls instead of several hundred.
var mesh: FlatMesh = null

static func draw(n: Node2D, rig: RefCounted, flash: float, mounted: bool = false) -> void:
	if rig.mesh == null: rig.mesh = FlatMesh.new()
	var m: FlatMesh = rig.mesh
	var lit: bool = flash > 0.0
	var tint := Color(1.5, 1.5, 1.6) if lit else Color.WHITE
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * rig.hurt * 5.0
	var k: float = rig.k
	var f: int = rig.form
	var hx: Transform2D = Transform2D(rig.head_rot(), Vector2(k, k), 0.0, rig.head_c())
	var tx: Transform2D = Transform2D(rig.torso_rot(), Vector2(k, k), 0.0, rig.torso_c())
	if rig.stage >= 5:
		var grow: float = Evolution.sprout(n.evolve_age)
		Evolution.aura(n, tx.origin + Vector2(0, -40) * k, 330.0 * k, Color(0.45, 0.85, 1.0), rig.clock, grow)
	n.draw_set_transform(shake)
	# Behind: its shadow and ground mist, the far shards, the far arm.
	draw_ground(m, rig)
	draw_shards(m, rig, tx, false)
	draw_arm(m, n, rig, 1, tint * Color(0.72, 0.72, 0.8), shake)
	m.flush(n)
	draw_ball(m, n, rig, BASES[f], rig.base_c(), rig.sq[0], rig.lean * 0.3, rig.roll[0], BASE_R, tint, shake)
	draw_ball(m, n, rig, TORSOS[f], tx.origin, rig.sq[1], rig.torso_rot(), rig.roll[1], TORSO_R, tint, shake)
	if mounted: draw_rider_core(m, n, rig, tx, tint, shake)
	else: draw_frost_core(n, rig, tx, tint, shake)
	if rig.scarf_len > 0.0: draw_scarf(m, rig, tx, tint)
	if rig.head_away:
		# The stump of its neck smokes with frost while its head is off.
		var neck: Vector2 = tx * Vector2(-4, -80)
		for i in range(5):
			var t := fposmod(rig.clock * 1.2 + i * 0.2, 1.0)
			m.soft(neck + Vector2(sin(i * 2.1 + rig.clock * 2.0) * 10.0, -t * 50.0) * k, (10.0 + 18.0 * t) * k, Color(0.85, 0.95, 1.0, 0.35 * (1.0 - t)))
	m.flush(n)
	draw_ball(m, n, rig, HEADS[f], hx.origin, rig.sq[2], rig.head_rot(), rig.roll[2], HEAD_R, tint, shake)
	if rig.enter_off[2].y > -700.0 or rig.phase != "enter":
		draw_face(m, rig, hx)
	if rig.form >= 2:
		draw_crown(m, rig, hx)
		m.flush(n)
	else:
		m.flush(n)
		draw_hat(n, rig, hx, tint, shake)
	# In front: the near arm, the near shards and its breath puffs.
	draw_arm(m, n, rig, 0, tint, shake)
	draw_shards(m, rig, tx, true)
	draw_vapor(m, rig, hx)
	m.flush(n)
	n.draw_set_transform(Vector2.ZERO)
	# Warnings and effects, unshaken.
	if rig.phase == "breath_tell": draw_breath_warning(m, rig)
	if rig.breath_power > 0.0: draw_breath(m, rig)
	for p in rig.aim_marks: draw_mark(m, p, rig.clock)
	for mk in rig.marks: draw_mark(m, mk.p, rig.clock)
	if rig.phase in ["head_tell", "head_throw"]: draw_mark(m, rig.head_goal, rig.clock)
	m.flush(n)

## A snowball sprite, squashed on its spring (bottom-anchored) and, while rolling in, with clumps
## of snow turning over its surface.
static func draw_ball(m: FlatMesh, n: Node2D, rig: RefCounted, tex: Texture2D, c: Vector2, s: float, rot: float, spin: float, r: float, tint: Color, shake: Vector2) -> void:
	var k: float = rig.k
	var xf := Transform2D(rot, Vector2(k * (1.0 + s * 0.8), k * (1.0 - s)), 0.0, c)
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf)
	n.draw_texture(tex, -Vector2(tex.get_size()) * 0.5, tint)
	n.draw_set_transform(shake)
	if spin != 0.0:
		for j in range(9):
			var lat: float = (float(j % 3) - 1.0) * 0.6 + 0.1
			var lon: float = j * 2.09 + spin
			var z: float = cos(lat) * cos(lon)
			if z <= 0.05: continue
			var p := Vector2(cos(lat) * sin(lon), sin(lat)) * r * 0.9
			m.disc(xf * p, r * 0.07 * (0.5 + 0.5 * z) * k, Color(0.55, 0.68, 0.85, 0.5 * z))
			m.disc(xf * (p + Vector2(-1.5, -1.5)), r * 0.045 * z * k, Color(1, 1, 1, 0.5 * z))
		m.flush(n)

static func draw_ground(m: FlatMesh, rig: RefCounted) -> void:
	var k: float = rig.k
	var bx: float = rig.base_c().x
	m.ellipse(Vector2(bx, 2.0), BASE_R * 1.15 * k, BASE_R * 1.15 * k * 0.22, 0.0, Color(0.02, 0.06, 0.14, 0.4), Color(0.02, 0.06, 0.14, 0.1))
	# Cold mist curling around its base.
	for i in range(7):
		var t := fposmod(rig.clock * 0.18 + i / 7.0, 1.0)
		var r: float = (34.0 + 12.0 * sin(i * 2.3)) * k
		var at := Vector2(bx + (-150.0 + 300.0 * t) * k, -8.0 - 10.0 * sin(i * 1.7 + rig.clock * 0.6))
		m.ellipse(at, r * 1.2, r * 0.55, 0.0, Color(0.8, 0.92, 1.0, 0.22 * sin(t * PI)), Color(0.8, 0.92, 1.0, 0.0))

## The frost core: a turning hexagonal crystal in the hollow, glowing; the lids slide over it.
static func draw_rider_core(m: FlatMesh, n: Node2D, rig: RefCounted, tx: Transform2D, tint: Color, shake: Vector2) -> void:
	var k: float = rig.k
	var p: Vector2 = tx * HOLLOW
	var g: float = rig.core_glow
	var beat := 0.85 + 0.15 * sin(rig.clock * (4.0 + 6.0 * g))
	var st: float = rig.stone
	m.ellipse(p, (CORE_R + 16.0) * k * beat, (CORE_R + 16.0) * k * beat, 0.0, Color(0.4, 0.85, 1.0, (0.3 + 0.35 * g) * (1.0 - st)), Color(0.4, 0.85, 1.0, 0.05 * (1.0 - st)))
	var spin: float = rig.clock * 0.8
	var r: float = 20.0 * k * (0.9 + 0.1 * beat)
	for i in range(6):
		var a0 := spin + i * TAU / 6.0
		var a1 := a0 + TAU / 6.0
		var face := 0.5 + 0.5 * cos(a0 + TAU / 12.0 + 2.3)
		var c := Color(0.35, 0.65, 0.95).lerp(Color(0.85, 1.0, 1.0), face)
		if rig.phase == "staggered": c = Color("ffad49").lerp(Color("fff2af"), face)
		# (Grey stone while it cannot be hurt.)
		m.tri(p, p + Vector2.from_angle(a0) * r, p + Vector2.from_angle(a1) * r, c.lerp(Color.WHITE, 0.4 * g).lerp(Color(0.32, 0.33, 0.36).lerp(Color(0.66, 0.67, 0.7), face), st))
	m.disc(p, 7.0 * k * beat, Color(1, 1, 1, 0.6 + 0.4 * g).lerp(Color(0.55, 0.56, 0.6, 0.8), st))
	if g > 0.5:
		for i in range(4):
			var a: float = rig.clock * 0.5 + i * TAU / 4.0
			m.line(p + Vector2.from_angle(a) * r * 1.1, p + Vector2.from_angle(a) * r * (1.6 + 0.4 * g), 2.0, Color(0.8, 1.0, 1.0, 0.5 * (g - 0.5)))
	m.flush(n)
	# The two snow lids, in the torso's own (squashed) frame: shut, they are its surface; open,
	# they slide apart sideways and tip back.
	var s: float = rig.sq[1]
	var o: float = rig.open
	for side in [-1.0, 1.0]:
		var lid: Texture2D = LIDS_L[rig.form] if side < 0.0 else LIDS_R[rig.form]
		var slide := Vector2(side * 40.0 * o, -4.0 * o * o)
		n.draw_set_transform_matrix(Transform2D(rig.torso_rot(), Vector2(k * (1.0 + s * 0.8), k * (1.0 - s)), 0.0, tx.origin + shake) * Transform2D(side * 0.25 * o, HOLLOW + slide))
		n.draw_texture(lid, -Vector2(lid.get_size()) * 0.5, tint.darkened(0.12 * o))
	n.draw_set_transform(shake)

## Each form's frost grows from the chest itself. Every frame has the same outer skin
## and origin, so the fissure stays attached even when the torso slumps or squashes on impact.
static func draw_frost_core(n: Node2D, rig: RefCounted, tx: Transform2D, tint: Color, shake: Vector2) -> void:
	var reveal := clampf(rig.open * (1.0 - rig.stone), 0.0, 1.0)
	var frame := roundi(smoothstep(0.0, 1.0, reveal) * CORE_LAST_FRAME)
	var row := 1 if rig.stage == 5 and rig.phase == "staggered" else 0
	var sq: float = rig.sq[1]
	var chest := tx.scaled_local(Vector2(1.0 + sq * 0.8, 1.0 - sq))
	chest.origin += shake
	n.draw_set_transform_matrix(chest)
	var size := Vector2(CORE_CELL, CORE_CELL)
	var dest := Rect2(HOLLOW - size * 0.5, size)
	var source := Rect2(Vector2(frame, row) * CORE_CELL, size)
	n.draw_texture_rect_region(CORE_ATLASES[rig.form], dest, source, tint)
	if reveal > 0.0:
		var glint := 0.035 + 0.045 * (0.5 + 0.5 * sin(rig.clock * 4.2))
		var flash := clampf(n.core_flash / 0.1, 0.0, 1.0)
		source.position.y = 2 * CORE_CELL
		n.draw_texture_rect_region(ZERO_CORE, dest, source, Color(1, 1, 1, glint + 0.58 * flash))
	n.draw_set_transform(shake)

## Coal eyes that burn red and follow the ship, angry coal brows, a jagged grin with icicle fangs
## and a crooked carrot nose.
static func draw_face(m: FlatMesh, rig: RefCounted, hx: Transform2D) -> void:
	var k: float = rig.k
	var rot: float = hx.get_rotation()
	var brows := [[Vector2(-58, -33), Vector2(-44, -30), Vector2(-28, -23)], [Vector2(-18, -25), Vector2(-6, -31), Vector2(8, -36)]]
	for b in brows:
		var pts := PackedVector2Array()
		for q in b: pts.append(hx * q)
		m.polyline(pts, 7.0 * k, COAL)
		m.disc(pts[1], 3.5 * k, COAL)
		m.polyline(pts, 2.0 * k, Color(COAL_LIT, 0.6))
	for i in range(2):
		var p: Vector2 = hx * EYES[i]
		var r: float = (13.0 if i == 0 else 10.5) * k
		coal(m, p, r, i * 3.1 + 1.0)
		if rig.eyes > 0.0:
			var ep: Vector2 = p + rig.look * 3.0 * k
			var open_eye: float = maxf(0.08, 1.0 - rig.blink)
			# Red light cast on the snow under the eye, then the burning iris in the coal.
			m.arc(p + Vector2(0, r * 0.2), r * 1.05, 0.2, PI - 0.2, 5, 2.0 * k, Color(RED, 0.3 * rig.eyes))
			m.ellipse(ep, r * 0.52, r * 0.52 * open_eye, rot, Color(0.6, 0.04, 0.02, rig.eyes), Color(0.6, 0.04, 0.02, rig.eyes))
			m.ellipse(ep, r * 0.38, r * 0.38 * open_eye, rot, Color(RED, rig.eyes), Color(RED, rig.eyes))
			var hl := ep + Vector2(-r * 0.08, -r * 0.08 * open_eye).rotated(rot)
			m.ellipse(hl, r * 0.18, r * 0.18 * open_eye, rot, Color(1.0, 0.85, 0.6, rig.eyes), Color(1.0, 0.85, 0.6, rig.eyes))
	draw_mouth(m, rig, hx)
	draw_nose(m, rig, hx)

## A lump of coal: an irregular dark polygon with a glossy highlight.
static func coal(m: FlatMesh, p: Vector2, r: float, seed: float) -> void:
	m.lump(p, r, seed, COAL, Color(COAL_LIT, 0.8))

static func draw_mouth(m: FlatMesh, rig: RefCounted, hx: Transform2D) -> void:
	var k: float = rig.k
	var g: float = rig.grin
	if g <= 0.0: return
	var jaw: float = rig.jaw
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var count: int = MOUTH.size()
	for j in range(count):
		var q: Vector2 = MOUTH[j]
		var mid: float = sin(float(j) / (count - 1) * PI)
		upper.append(hx * (q + Vector2(0, -3.0 * jaw * mid)))
		lower.append(hx * (q + Vector2(0, 26.0 * jaw * mid)))
	if jaw > 0.08:
		# The cavity: dark, with a frost glow deep inside and icicle fangs hanging from the top.
		for j in range(count - 1):
			m.quad(upper[j], upper[j + 1], lower[j + 1], lower[j], Color(0.02, 0.04, 0.1))
		var inside: Vector2 = (upper[count / 2] + lower[count / 2]) * 0.5
		m.soft(inside, 16.0 * k * jaw, Color(FROST, 0.5 * jaw + 0.45 * rig.breath_power))
		for j in range(1, count - 1):
			var a: Vector2 = upper[j]
			var dirv: Vector2 = (lower[j] - upper[j]).normalized()
			var side: Vector2 = dirv.orthogonal() * 3.0 * k
			m.tri(a + side, a - side, a + dirv * 10.0 * k * minf(1.0, jaw * 1.5), Color(0.86, 0.96, 1.0))
	# Coal chunks along both lips (the grin forms chunk by chunk as it arrives).
	for j in range(count):
		if float(j) / count > g: continue
		coal(m, upper[j], 5.2 * k, j * 1.7)
		if jaw > 0.08 and j > 0 and j < count - 1: coal(m, lower[j], 4.6 * k, j * 2.3 + 1.0)

static func draw_nose(m: FlatMesh, rig: RefCounted, hx: Transform2D) -> void:
	var k: float = rig.k
	var wag: float = sin(rig.clock * 2.1) * 2.0
	var pts: Array = []
	for j in range(NOSE.size()):
		pts.append(hx * (NOSE[j] + Vector2(0, wag * j * 0.5)))
	var widths := [11.0 * k, 6.5 * k, 0.8 * k]
	m.disc(pts[0], widths[0], CARROT_DARK)
	limb(m, pts, widths, CARROT_DARK, CARROT, Color(1.0, 0.72, 0.4))
	# Ridges across the carrot.
	for j in range(5):
		var t := 0.12 + j * 0.16
		var seg: int = 0 if t < 0.5 else 1
		var u: float = t * 2.0 - seg
		var a: Vector2 = pts[seg]
		var b: Vector2 = pts[seg + 1]
		var p := a.lerp(b, u)
		var d := (b - a).normalized().orthogonal()
		var w: float = lerpf(widths[seg], widths[seg + 1], u) * 0.8
		m.line(p - d * w, p + d * w * 0.3, 1.4, Color(CARROT_DARK, 0.8))
	if rig.form >= 1:
		m.disc(pts[2], 2.2 * k, Color(0.85, 0.97, 1.0, 0.9))

## A tapered limb through `pts` with a dark underside, a body colour and a lit ridge.
static func limb(m: FlatMesh, pts: Array, widths: Array, dark: Color, body: Color, lit: Color) -> void:
	for j in range(pts.size() - 1):
		var a: Vector2 = pts[j]
		var b: Vector2 = pts[j + 1]
		var d := (b - a).normalized().orthogonal()
		var wa: float = widths[j]
		var wb: float = widths[j + 1]
		if j > 0: m.disc(a, wa, dark)
		m.quad(a + d * wa, b + d * wb, b - d * wb, a - d * wa, dark)
		m.quad(a - d * wa * 0.1, b - d * wb * 0.1, b - d * wb, a - d * wa, body)
		m.line(a - d * wa * 0.55, b - d * wb * 0.55, maxf(1.0, wa * 0.3), lit)

## A twisted branch arm with twigs, a crust of snow on top and three icicle claws.
static func draw_arm(m: FlatMesh, n: Node2D, rig: RefCounted, side: int, tint: Color, shake: Vector2) -> void:
	if rig.arm_grow <= 0.0: return
	var k: float = rig.k
	var j: Array = rig.arm_points(side)
	var s: Vector2 = j[0]
	var e: Vector2 = j[1]
	var h: Vector2 = j[2]
	var gnarl1: Vector2 = (e - s).orthogonal().normalized() * 7.0 * k
	var gnarl2: Vector2 = (h - e).orthogonal().normalized() * -5.0 * k
	var pts := [s, s.lerp(e, 0.5) + gnarl1, e, e.lerp(h, 0.5) + gnarl2, h]
	var w := [12.0 * k, 9.5 * k, 8.0 * k, 6.5 * k, 4.5 * k]
	var bark: Color = BARK * tint
	limb(m, pts, w, bark * Color(0.6, 0.6, 0.6), bark, BARK_LIT * tint)
	var twigs := [[s.lerp(e, 0.55), (e - s).angle() - 0.8, 28.0], [e.lerp(h, 0.45), (h - e).angle() + 0.75, 22.0], [s.lerp(e, 0.3), (e - s).angle() + 0.9, 16.0]]
	for t in twigs:
		var from: Vector2 = t[0]
		var to: Vector2 = from + Vector2.from_angle(t[1]) * float(t[2]) * k * rig.arm_grow
		var fork: Vector2 = from.lerp(to, 0.6) + Vector2.from_angle(float(t[1]) + 0.6) * 9.0 * k * rig.arm_grow
		m.line(from, to, 3.0 * k, bark)
		m.line(from.lerp(to, 0.6), fork, 2.0 * k, bark)
	# Snow crusted on the top of the branch.
	var crust := PackedVector2Array()
	for q in pts:
		crust.append(q + Vector2(0, -3.5 * k))
	m.polyline(crust, 2.5 * k, Color(0.9, 0.96, 1.0, 0.85) * tint)
	# Icicle claws fanned from the hand (curled in while they grip something).
	var dir: Vector2 = (h - e).normalized()
	var glow: float = rig.claw_glow
	var curl: float = rig.grip
	for c in range(3):
		var a: float = dir.angle() + (c - 1) * 0.5 * (1.0 - 0.5 * curl)
		var ln: float = (26.0 - absf(c - 1) * 5.0) * k * rig.arm_grow * (1.0 - 0.35 * curl)
		var tip: Vector2 = h + Vector2.from_angle(a) * ln
		var o: Vector2 = Vector2.from_angle(a).orthogonal() * 3.6 * k
		if glow > 0.0: m.soft(tip, 9.0 * k * glow, Color(FROST, 0.5 * glow))
		m.tri(h + o, tip, h, ICE.lerp(Color.WHITE, glow * 0.5))
		m.tri(h, tip, h - o, ICE_DARK.lerp(FROST, glow * 0.5))
	if side == 1 and rig.holding > 0.0:
		m.flush(n)
		n.draw_set_transform(h + dir * 14.0 * k + shake, rig.clock * 3.0, Vector2.ONE * k * rig.holding * 1.25)
		n.draw_texture(BALL, -Vector2(BALL.get_size()) * 0.5)
		n.draw_set_transform(shake)

## The tattered scarf: a band round its neck, a knot, and two tails streaming in the wind.
static func draw_scarf(m: FlatMesh, rig: RefCounted, tx: Transform2D, tint: Color) -> void:
	var k: float = rig.k
	var c: Vector2 = tx * Vector2(-6, -78)
	var rot: float = rig.torso_rot()
	var rx := 66.0 * k
	var ry := 15.0 * k
	var th := 20.0 * k
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for j in range(17):
		var a := j * PI / 16.0
		top.append(c + Vector2(cos(a) * rx, sin(a) * ry - th * 0.5).rotated(rot))
		bot.append(c + Vector2(cos(a) * rx * 1.02, sin(a) * ry + th * 0.5).rotated(rot))
	for j in range(16):
		# Shaded toward the far (right) side.
		var shade: float = clampf(1.0 - 0.25 * (1.0 - cos(j * PI / 16.0)) * 0.5, 0.75, 1.0)
		m.quad(top[j], top[j + 1], bot[j + 1], bot[j], SCARF * tint * Color(shade, shade, shade))
	for stripe in [-0.35, 0.35]:
		var sp := PackedVector2Array()
		for j in range(17):
			var a := j * PI / 16.0
			sp.append(c + Vector2(cos(a) * rx, sin(a) * ry + th * stripe).rotated(rot))
		m.polyline(sp, 3.0 * k, Color(SCARF_BAND, 0.85))
	m.polyline(top, 1.5, Color(1.0, 0.45, 0.45, 0.35))
	# The knot, over its chest on the near side; tails stream back past its shoulder.
	var knot: Vector2 = c + Vector2(-40, 12).rotated(rot) * k
	for tail in range(2):
		var dir := Vector2(1.0, 0.35 - tail * 0.2).normalized()
		var pts := PackedVector2Array([knot])
		var half := PackedFloat32Array([10.0 * k])
		var shade := PackedColorArray([SCARF * tint])
		var p: Vector2 = knot
		var segs := 14
		for j in range(1, segs + 1):
			var wave := sin(rig.clock * 7.5 - j * 0.55 + tail * 1.9) * (1.5 + j * 0.85) + sin(rig.clock * 13.0 - j * 0.9) * j * 0.2
			var flutter: Vector2 = dir.orthogonal() * wave * k * (1.0 + rig.storm)
			p = p + dir.rotated(-0.035 * j - rig.storm * 0.02 * j) * 8.5 * k * rig.scarf_len
			pts.append(p + flutter)
			half.append((10.0 - j * 0.22) * k)
			var fold := cos(rig.clock * 7.5 - j * 0.55 + tail * 1.9)
			var col: Color = SCARF.lerp(SCARF_DARK, 0.45 + 0.4 * fold) if tail == 1 else SCARF.lerp(SCARF_DARK, 0.2 + 0.35 * fold)
			if j % 5 == 3: col = SCARF_BAND.lerp(col, 0.25)
			shade.append(col * tint)
		m.ribbon(pts, half, shade)
		var end: Vector2 = pts[segs]
		var ed: Vector2 = (pts[segs] - pts[segs - 1]).normalized()
		for q in range(4):
			var off: Vector2 = ed.orthogonal() * (q - 1.5) * 5.0 * k
			m.line(end + off, end + off + ed.rotated(sin(rig.clock * 9.0 + q) * 0.4) * 8.0 * k, 2.0, SCARF_DARK * tint)
	m.disc(knot, 11.0 * k, SCARF * tint)
	m.disc(knot + Vector2(-3, -3) * k, 5.0 * k, Color(0.78, 0.2, 0.24) * tint)

static func draw_hat(n: Node2D, rig: RefCounted, hx: Transform2D, tint: Color, shake: Vector2) -> void:
	var k: float = rig.k
	var at: Vector2 = hx * Vector2(8, -54) + (rig.enter_off[3] + rig.wob[3]) * k
	var rot: float = hx.get_rotation() + 0.2 + rig.hat_spin + rig.wob[3].x * 0.01
	n.draw_set_transform(at + shake, rot, Vector2(k, k) * 1.05)
	n.draw_texture(HAT, Vector2(-60, -90), tint)
	n.draw_set_transform(shake)

## ABSOLUTE ZERO's crown: a ring of glowing icicles grown out of its head.
static func draw_crown(m: FlatMesh, rig: RefCounted, hx: Transform2D) -> void:
	var k: float = rig.k
	var grow: float = rig.arm_grow
	var rot: float = hx.get_rotation()
	for j in range(9):
		var a := -PI * 0.5 + (j - 4) * 0.28
		var base: Vector2 = hx * (Vector2.from_angle(a) * 56.0)
		var ln := (34.0 + 18.0 * float(j % 2 == 0) - absf(j - 4) * 4.0) * k * grow
		var d: Vector2 = Vector2.from_angle(a + rot)
		var tip := base + d * ln
		var o := d.orthogonal() * 5.0 * k
		var pulse := 0.5 + 0.5 * sin(rig.clock * 3.0 + j)
		m.soft(tip, 8.0 * k, Color(FROST, 0.4 * pulse))
		m.tri(base + o, tip, base, Color(0.75, 0.95, 1.0))
		m.tri(base, tip, base - o, Color(0.25, 0.5, 0.85))

## Ice shards orbiting its chest on a tilted ring; the far half passes behind it.
static func draw_shards(m: FlatMesh, rig: RefCounted, tx: Transform2D, front: bool) -> void:
	if rig.arm_grow <= 0.0: return
	var k: float = rig.k
	var count: int = 5 + rig.stage
	var c: Vector2 = tx.origin + Vector2(0, -10) * k
	for i in range(count):
		var a: float = rig.shard_phase + i * TAU / count
		var depth := sin(a)
		if (depth > 0.0) != front: continue
		var p: Vector2 = c + Vector2(cos(a) * 165.0, depth * 44.0 + sin(rig.clock * 2.0 + i) * 6.0).rotated(-0.16) * k * rig.arm_grow
		var size: float = (14.0 + 5.0 * (i % 3)) * k * (0.8 + 0.22 * depth)
		var spin: float = rig.clock * 2.4 + i * 1.3
		var w: float = size * 0.45 * absf(cos(spin)) + 1.5
		var rot: float = i * 0.7 + rig.clock * 0.3
		var up := Vector2(0, -size).rotated(rot)
		var down := Vector2(0, size * 0.75).rotated(rot)
		var side := Vector2(w, 0).rotated(rot)
		var shade: float = 1.0 if front else 0.65
		var lit := ICE * shade
		var dark := ICE_DARK * shade
		if cos(spin) < 0.0:
			var tmp := lit
			lit = dark
			dark = tmp
		m.tri(p + up, p - side, p + down, lit)
		m.tri(p + up, p + side, p + down, dark)
		if absf(cos(spin)) > 0.97 and front:
			m.line(p - Vector2(6, 0) * k, p + Vector2(6, 0) * k, 1.5, Color(1, 1, 1, 0.9))
			m.line(p - Vector2(0, 6) * k, p + Vector2(0, 6) * k, 1.5, Color(1, 1, 1, 0.9))

## Cold breath puffing from its grin, and frost gathering into its mouth before the blast.
static func draw_vapor(m: FlatMesh, rig: RefCounted, hx: Transform2D) -> void:
	var k: float = rig.k
	if rig.eyes <= 0.0: return
	var mo: Vector2 = hx * Vector2(-28, 30)
	for i in range(5):
		var t := fposmod(rig.clock * 0.45 + i / 5.0, 1.0)
		var p := mo + Vector2(-18.0 - 50.0 * t, -10.0 - 36.0 * t + sin(t * 6.0 + i) * 5.0) * k
		m.soft(p, (7.0 + 20.0 * t) * k, Color(0.88, 0.96, 1.0, 0.3 * sin(t * PI)))
	if rig.phase == "breath_tell":
		for i in range(14):
			var t := fposmod(rig.clock * 1.6 + i / 14.0, 1.0)
			var from: Vector2 = mo + Vector2.from_angle(i * 2.39) * 110.0 * k
			m.disc(from.lerp(mo, t * t), 2.5 * k + 1.0, Color(0.9, 1.0, 1.0, 0.8 * t))

## The red warning cone for the breath, in the same style as the other lane warnings.
static func draw_breath_warning(m: FlatMesh, rig: RefCounted) -> void:
	var o: Vector2 = rig.mouth_point()
	var d: Vector2 = rig.breath_dir
	var ln: float = rig.breath_length()
	var nrm := d.orthogonal()
	var warn := 0.5 + 0.5 * sin(rig.clock * 30.0)
	var h0: float = rig.breath_half(0.0)
	var h1: float = rig.breath_half(ln)
	m.quad(o + nrm * h0, o + d * ln + nrm * h1, o + d * ln - nrm * h1, o - nrm * h0, Color(1.0, 0.25, 0.2, 0.08 + 0.07 * warn))
	for side in [-1.0, 1.0]:
		m.line(o + nrm * h0 * side, o + d * ln + nrm * h1 * side, 1.0, Color(1.0, 0.35, 0.3, 0.3))
	var s := 30.0
	while s < ln:
		m.line(o + d * s, o + d * minf(s + 18.0, ln), 2.0, Color(1.0, 0.45, 0.35, 0.35 + 0.35 * warn))
		s += 34.0

## The freezing blast: layers of mist streaming down the cone, ice crystals glittering in it.
static func draw_breath(m: FlatMesh, rig: RefCounted) -> void:
	var o: Vector2 = rig.mouth_point()
	var d: Vector2 = rig.breath_dir
	var nrm := d.orthogonal()
	var pw: float = rig.breath_power
	var ln: float = rig.breath_length() * minf(1.0, pw * 1.6)
	for layer in [[1.0, 0.16], [0.6, 0.28], [0.25, 0.5]]:
		var h0: float = rig.breath_half(0.0) * float(layer[0])
		var h1: float = rig.breath_half(ln) * float(layer[0])
		m.quad(o + nrm * h0, o + d * ln + nrm * h1, o + d * ln - nrm * h1, o - nrm * h0, Color(0.75, 0.93, 1.0, float(layer[1]) * pw))
	for i in range(34):
		var t := fposmod(rig.clock * 1.8 + i * 0.1373, 1.0)
		var s: float = ln * t
		var p: Vector2 = o + d * s + nrm * sin(i * 2.1 + rig.clock * 6.0) * rig.breath_half(s) * 0.6
		m.soft(p, (8.0 + 28.0 * t) * rig.k, Color(0.92, 0.98, 1.0, 0.4 * pw * (1.0 - t * 0.6)))
	for i in range(18):
		var t := fposmod(rig.clock * 2.6 + i * 0.211, 1.0)
		var s: float = ln * t
		var p: Vector2 = o + d * s + nrm * sin(i * 3.7 + rig.clock * 9.0) * rig.breath_half(s) * 0.7
		m.line(p - Vector2(3, 0), p + Vector2(3, 0), 1.2, Color(1, 1, 1, 0.8 * pw))
		m.line(p - Vector2(0, 3), p + Vector2(0, 3), 1.2, Color(1, 1, 1, 0.8 * pw))

static func draw_mark(m: FlatMesh, p: Vector2, clock: float) -> void:
	var blink := 0.5 + 0.5 * sin(clock * 20.0)
	var col := Color(1, 0.3, 0.25, 0.8)
	m.arc(p, 30.0 + 6.0 * blink, 0.0, TAU, 24, 2.5, Color(1.0, 0.3, 0.25, 0.85))
	m.line(p + Vector2(-44, 0), p + Vector2(-22, 0), 2.0, col)
	m.line(p + Vector2(22, 0), p + Vector2(44, 0), 2.0, col)
	m.line(p + Vector2(0, -44), p + Vector2(0, -22), 2.0, col)
	m.line(p + Vector2(0, 22), p + Vector2(0, 44), 2.0, col)

extends RefCounted
## The Harvester (World 4 boss): an alien mothership with a jointed arm that ends in a claw with
## three drills. It is cut from Jim's reference picture into parts (assets/harvester-*.png) and
## rigged: hull → shoulder hub → upper arm (shoulder) → lower arm (elbow) → claw (wrist) → pincers
## and drills. Two armored cables run from the hull to the upper arm and follow it as it moves, and
## joint caps cover the elbow and the piston mount so the arm always reads as one machine.
## The arm is a two-bone chain; past its reach a hydraulic piston telescopes out to the claw.
##
## Entrance: it descends slowly from above on its landing thrusters with the arm folded, settles
## into a hover, then unfolds the arm and lights its core.
## Weak point: the glowing core in the claw (double damage while the claw is stuck after a grab).
## Attacks: nose-cannon bursts, a claw grab at a marked spot, a drill slam that throws debris, and
## from sector 3 a drill barrage (the three drills launch at the ship and grow back).
## All positions are relative to the boss entity (its resting shoulder), in game pixels.
const CombatArt = preload("res://scripts/combat_art.gd")
const HULL = preload("res://assets/harvester-hull.png")
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## Evolution growths on the hull, in hull pixels: [x, y, angle_deg, size, from_stage, piece,
## flip]. Antenna spikes from sector 2, swept dorsal fins and a ram from sector 3, belly spikes
## from sector 4, and the Harvester Titan's great horns in sector 5.
const HULL_GROWTHS := [
	[250, 18, 268, 0.75, 2, "spike"], [330, 14, 272, 0.75, 2, "spike"],
	[300, 16, 282, 0.9, 3, "horn"], [385, 14, 288, 0.9, 3, "horn"], [45, 64, 200, 0.8, 3, "spike"],
	[200, 150, 95, 0.7, 4, "spike"], [300, 148, 90, 0.7, 4, "spike"], [400, 140, 85, 0.7, 4, "spike"], [180, 24, 262, 0.7, 4, "spike"],
	[110, 38, 228, 1.4, 5, "horn"], [215, 20, 255, 1.3, 5, "horn"], [440, 18, 290, 0.8, 5, "spike"],
]
## Spikes on the claw housing (claw pixels), from sector 3.
const CLAW_GROWTHS := [
	[8, 72, 188, 0.62, 3, "spike"], [86, 72, 352, 0.62, 3, "spike"],
	[10, 104, 170, 0.55, 4, "spike"], [84, 104, 10, 0.55, 4, "spike"],
	[20, 40, 215, 0.7, 5, "horn", true], [74, 40, 325, 0.7, 5, "horn"],
]
## Missile bays on the hull top (hull pixels) that open for the Titan's salvo.
const BAYS := [Vector2(225, 22), Vector2(275, 18), Vector2(355, 15)]
const UPPER = preload("res://assets/harvester-arm-upper.png")
const SHOULDER_TEX = preload("res://assets/harvester-shoulder.png")
const LOWER = preload("res://assets/harvester-arm-lower.png")
const CLAW = preload("res://assets/harvester-claw.png")
const PINCER_L_TEX = preload("res://assets/harvester-pincer-l.png")
const PINCER_R_TEX = preload("res://assets/harvester-pincer-r.png")
const DRILL_TEX := [preload("res://assets/harvester-drill-0.png"), preload("res://assets/harvester-drill-1.png"), preload("res://assets/harvester-drill-2.png")]
## Where each part's pivot sits inside its texture.
const HULL_PIVOT := Vector2(353.1, 183.5)
const UPPER_PIVOT := Vector2(25.7, -0.7)
const SHOULDER_PIVOT := Vector2(66.0, 42.2)
## Cable ends: on the hull (relative to the shoulder) and on the upper arm (in its rest frame).
const CABLE_HULL := [Vector2(-81.2, -25.1), Vector2(70.6, -27.7)]
const CABLE_ARM := [Vector2(-29.7, 40.9), Vector2(35.0, 27.7)]
const LOWER_PIVOT := Vector2(81.8, 1.3)
const CLAW_PIVOT := Vector2(50.8, 5.3)
const PINCER_L_PIVOT := Vector2(38.9, 25.1)
const PINCER_R_PIVOT := Vector2(0.7, 29.7)
const DRILL_PIVOTS := [Vector2(7.3, 0), Vector2(11.2, 0), Vector2(12.5, 0)]
## Skeleton at rest (from the picture): shoulder → elbow, elbow → wrist, and points in the claw frame.
const ELBOW := Vector2(29.7, 92.4)
const WRIST := Vector2(-56.1, 71.3)
const CORE := Vector2(-11.9, 87.1)
const PINCER_L := Vector2(-52.1, 60.7)
const PINCER_R := Vector2(31.0, 60.7)
const DRILLS := [Vector2(-33.7, 134.6), Vector2(-13.2, 134.6), Vector2(10.6, 134.6)]
const DRILL_TIP := Vector2(-9.9, 205.9)
## Hull hardpoints relative to the shoulder: the two nose cannons and the landing thrusters.
const MUZZLES := [Vector2(-351.8, -103.0), Vector2(-351.8, -81.8)]
const THRUSTERS := [Vector2(-168.3, 0), Vector2(-118.8, -2), Vector2(-99.0, -2), Vector2(145.2, -5.3), Vector2(161.7, -13.2)]
const FLOOR_Y := 368.0          # local y of the ground the drills hit (screen y ≈ 638)
const ENTER_DROP := 440.0
const ENTER_TIME := 4.4
const UNFOLD_TIME := 1.3
const WEAK_RADIUS := 32.0
const GRAB_HOLD := 1.0 / 3.0
const ELBOW_AMBER := Color("#ffad50")
const CYAN := Color(0.43, 0.93, 0.94)
const HOT := Color(1.0, 0.36, 0.28)

## Batches its jets, cables, joints and glows (a handful of draws instead of dozens).
var fm: RefCounted = null
var stage := 1
var fraction_left := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var attack_index := 0
var events: Array = []
## Whole-ship vertical offset (the landing) and hover bob.
var lift := -ENTER_DROP
var thrust := 1.0
## The arm: the wrist follows wrist_goal; the claw turns toward claw_goal.
var wrist := Vector2.ZERO
var wrist_goal := Vector2.ZERO
var claw_angle := 0.15
var claw_goal := 0.15
var open := 0.0
var open_goal := 0.0
var core_glow := 0.0
var charge := 0.0
var drill_spin := 0.0
var spin_speed := 3.0
var drills_gone := [false, false, false]
var regrow := 0.0
var target := Vector2.ZERO
var grab_wrist_from := Vector2.ZERO
var grab_windup := 1.0
var locked := false
var slam_x := 0.0
var burst_left := 0
var burst_timer := 0.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its core has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0
## Solved skeleton (updated every step).
var elbow_pos := Vector2.ZERO
var arm_end := Vector2.ZERO
var stretched := false
var len1 := 0.0
var len2 := 0.0

func _init() -> void:
	len1 = ELBOW.length()
	len2 = WRIST.length()
	wrist = tucked_wrist()
	wrist_goal = wrist
	solve()

func configure(sector: int) -> void:
	stage = sector

## --- skeleton -------------------------------------------------------------------------------
func shoulder() -> Vector2:
	var bob := Vector2(sin(clock * 0.8) * 4.0, sin(clock * 1.3) * 5.0) if phase != "enter" else Vector2.ZERO
	return Vector2(0, lift) + bob

func rest_wrist() -> Vector2:
	return shoulder() + ELBOW + WRIST

## Folded for landing: the claw hangs straight down right under the hub, like landing gear.
func tucked_wrist() -> Vector2:
	return shoulder() + Vector2(-14, 60)

## Two-bone IK from the shoulder to the wrist, bending like the picture (elbow out to the right).
## When the claw goes further than the arm can reach, the arm stays hanging below the hub like a
## crane (only swinging within a downward cone, still bent) and a piston telescopes out from its
## end to the claw — so the arm never lies flat under the hull.
const REACH := 0.9
const SWING_MIN := PI * 0.5 - 0.35
const SWING_MAX := PI * 0.5 + 0.8
func solve() -> void:
	var s := shoulder()
	var to := wrist - s
	var aim := wrist
	stretched = to.length() > (len1 + len2) * REACH
	if stretched:
		var angle := clampf(to.angle() if to.angle() > -PI * 0.5 else to.angle() + TAU, SWING_MIN, SWING_MAX)
		aim = s + Vector2.from_angle(angle) * (len1 + len2) * REACH
	var reach := aim - s
	var d := clampf(reach.length(), absf(len1 - len2) + 8.0, len1 + len2 - 0.5)
	var dir := reach.normalized() if reach.length() > 0.1 else Vector2.DOWN
	var bend := acos(clampf((len1 * len1 + d * d - len2 * len2) / (2.0 * len1 * d), -1.0, 1.0))
	elbow_pos = s + Vector2.from_angle(dir.angle() - bend) * len1
	arm_end = s + dir * d
	if not stretched: arm_end = wrist

func claw_point(q: Vector2) -> Vector2:
	return wrist + q.rotated(claw_angle)

func weak_point() -> Vector2:
	return claw_point(CORE)

func weak_radius() -> float:
	return WEAK_RADIUS

func muzzle(i: int) -> Vector2:
	return shoulder() + MUZZLES[i]

func drill_point(i: int) -> Vector2:
	return claw_point(DRILLS[i] + Vector2(0, 30))

## Claw angle that points the drills along `dir`.
static func aim_angle(dir: Vector2) -> float:
	return dir.angle() - PI * 0.5

## --- behaviour ------------------------------------------------------------------------------
func pace() -> float:
	return 0.75 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	# Rests between attacks are 15% shorter than they were (harder, shorter fights).
	return maxf(0.9, 1.8 - 0.12 * stage) * pace() * 0.85

func burst_count() -> int:
	return 2 + stage

func order() -> Array:
	if stage >= 5: return ["grab", "salvo", "slam", "cannon", "drills", "salvo", "grab", "cannon"]
	if stage >= 3: return ["grab", "cannon", "slam", "drills"]
	return ["cannon", "grab", "cannon", "slam"]

func next_attack() -> String:
	var list := order()
	var pick: String = list[attack_index % list.size()]
	attack_index += 1
	return pick

func hit() -> void:
	hurt = 0.25

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a grab or slam under way (a fraction of a second).
func cut_short() -> void:
	match phase:
		"cannon", "grab_tell", "stuck", "slam_tell", "planted", "drill_tell", "salvo_tell", "retract":
			burst_left = 0
			begin("idle", 0.6)
		"drills":
			regrow = 3.5
			charge = 0.0
			begin("idle", 0.6)

func step(delta: float, fraction: float, ship: Vector2) -> void:
	clock += delta
	events.clear()
	fraction_left = fraction
	hurt = maxf(0.0, hurt - delta)
	# While it cannot be hurt (its super attack) its core turns to grey stone (sf68).
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	drill_spin += delta * spin_speed
	if regrow > 0.0:
		regrow -= delta
		if regrow <= 0.0: drills_gone = [false, false, false]
	timer += delta
	var follow := 5.0
	match phase:
		"enter":
			# Descends slowly on its landing thrusters, braking as it nears its hover height.
			var t := clampf(timer / ENTER_TIME, 0.0, 1.0)
			lift = -ENTER_DROP * pow(1.0 - t, 2.2)
			thrust = lerpf(1.0, 0.45, t)
			wrist_goal = tucked_wrist()
			claw_goal = 0.15
			follow = 30.0
			if t >= 1.0:
				begin("unfold")
				events.append("landed")
		"unfold":
			lift = 0.0
			thrust = move_toward(thrust, 0.25, delta)
			wrist_goal = rest_wrist()
			claw_goal = 0.0
			follow = 3.0
			core_glow = minf(1.0, timer / UNFOLD_TIME)
			open_goal = 1.0 if timer < UNFOLD_TIME * 0.6 else 0.1
			if timer >= UNFOLD_TIME:
				events.append("snap")
				begin("idle", idle_time())
		"idle":
			thrust = move_toward(thrust, 0.25, delta)
			wrist_goal = rest_wrist() + Vector2(sin(clock * 0.9) * 10.0, sin(clock * 1.7) * 6.0)
			claw_goal = sin(clock * 0.9) * 0.06
			open_goal = 0.1 + 0.05 * sin(clock * 2.0)
			spin_speed = 3.0
			charge = move_toward(charge, 0.0, delta * 3.0)
			if timer >= 0.0: start(next_attack())
		"cannon":
			# The nose cannons glow, then fire bursts alternately from both barrels.
			wrist_goal = rest_wrist()
			claw_goal = 0.0
			charge = minf(1.0, charge + delta / (0.6 * pace()))
			if timer >= 0.6 * pace():
				burst_timer -= delta
				if burst_timer <= 0.0 and burst_left > 0:
					events.append("bolt:%d" % (burst_left % 2))
					burst_left -= 1
					burst_timer = 0.16 * pace()
				if burst_left <= 0 and burst_timer <= -0.3:
					begin("idle", idle_time())
		"grab_tell":
			# Settle into the bend, then hold it relative to the hovering hull before release.
			var pullback := smoothstep(0.0, grab_windup - GRAB_HOLD, timer)
			wrist_goal = shoulder() + grab_wrist_from.lerp(ELBOW + WRIST + Vector2(55, -40), pullback)
			wrist = wrist_goal
			open_goal = 1.0
			if timer < grab_windup - 0.4: target = ship
			claw_goal = aim_angle(target - arm_end)
			spin_speed = 8.0
			if timer >= grab_windup: begin("grab")
		"grab":
			wrist_goal = target - Vector2(-10, 95).rotated(claw_angle)
			claw_goal = aim_angle(target - shoulder())
			follow = 16.0
			if timer >= 0.34:
				events.append("snap")
				open_goal = 0.0
				begin("stuck")
		"stuck":
			# The claw clamps shut on the spot and sticks there: the core is exposed and close.
			open_goal = 0.0
			if timer >= 0.85: begin("retract")
		"slam_tell":
			# Hoists the claw over the ship with the drills screaming, then slams down.
			if timer < 0.85 * pace() - 0.25: slam_x = clampf(ship.x, -1010.0, -80.0)
			wrist_goal = Vector2(slam_x + 10.0, shoulder().y + 40.0)
			claw_goal = 0.0
			open_goal = 0.6
			spin_speed = 34.0
			follow = 7.0
			if timer >= 0.85 * pace(): begin("slam")
		"slam":
			wrist_goal = Vector2(slam_x + 10.0, FLOOR_Y - DRILL_TIP.y)
			follow = 22.0
			if timer >= 0.16:
				events.append("impact")
				begin("planted")
		"planted":
			spin_speed = 20.0
			open_goal = 0.2
			if timer >= 0.55: begin("retract")
		"drill_tell":
			wrist_goal = rest_wrist() + Vector2(20, -30)
			claw_goal = aim_angle(ship - wrist)
			spin_speed = 46.0
			charge = minf(1.0, timer / (0.8 * pace()))
			if timer >= 0.8 * pace():
				begin("drills")
		"drills":
			claw_goal = aim_angle(ship - wrist)
			for i in range(3):
				if not drills_gone[i] and timer >= i * 0.25:
					drills_gone[i] = true
					events.append("drill:%d" % i)
			if timer >= 0.9:
				regrow = 3.5
				charge = 0.0
				begin("idle", idle_time())
		"salvo_tell":
			# The Titan's missile bays glow open, then launch a salvo of seeker missiles.
			wrist_goal = rest_wrist()
			claw_goal = 0.0
			if timer >= 1.0 * pace():
				events.append("salvo")
				begin("idle", idle_time())
		"retract":
			wrist_goal = rest_wrist()
			claw_goal = 0.0
			open_goal = 0.1
			spin_speed = 5.0
			follow = 4.0
			if timer >= 0.8 * pace(): begin("idle", idle_time())
	wrist = wrist.lerp(wrist_goal, minf(1.0, delta * follow))
	claw_angle = lerp_angle(claw_angle, claw_goal, minf(1.0, delta * (10.0 if phase in ["grab", "slam"] else 5.0)))
	open = move_toward(open, open_goal, delta * (9.0 if open_goal < open else 3.0))
	solve()

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func start(attack: String) -> void:
	match attack:
		"cannon":
			burst_left = burst_count() * 2
			burst_timer = 0.0
			begin("cannon")
		"grab":
			grab_wrist_from = wrist - shoulder()
			grab_windup = pace()
			begin("grab_tell")
		"slam": begin("slam_tell")
		"salvo": begin("salvo_tell")
		"drills":
			if drills_gone.has(true): start("cannon")
			else: begin("drill_tell")

## --- contact --------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	var s := shoulder()
	if ((p - (s + Vector2(-80, -95))) / Vector2(270.0 + pad, 60.0 + pad)).length() < 1.0: return true
	if p.distance_to(s + Vector2(-322, -92)) < 26.0 + pad: return true
	if seg(p, s, elbow_pos) < 18.0 + pad or seg(p, elbow_pos, arm_end) < 16.0 + pad: return true
	# The claw only hurts while it attacks (grab, stuck, slam, planted) or hangs at rest far right;
	# while it is being hoisted into position or pulled back it passes over the ship harmlessly.
	if not claw_harmful(): return false
	if p.distance_to(claw_point(Vector2(-8, 70))) < 34.0 + pad: return true
	for q in [PINCER_L + Vector2(-14, 44).rotated(-open * 0.55), PINCER_R + Vector2(16, 44).rotated(open * 0.55)]:
		if p.distance_to(claw_point(q)) < 18.0 + pad: return true
	if drills_gone.count(true) < 3 and seg(p, claw_point(Vector2(-10, 134)), claw_point(DRILL_TIP)) < 15.0 + pad: return true
	return false

func claw_harmful() -> bool:
	return not phase in ["enter", "slam_tell", "retract"]

static func seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if phase == "enter": return false
	return seg(weak_point(), from, to) < WEAK_RADIUS

## Where a grab or slam is about to land (for warnings and the autopilot).
func danger_zone() -> Dictionary:
	if phase in ["grab_tell", "grab"]: return {"point": target, "radius": 90.0}
	if phase in ["slam_tell", "slam"]: return {"column": slam_x, "half": 70.0}
	return {}

## --- drawing --------------------------------------------------------------------------------
## Where the salvo's missiles leave the hull (boss-local).
func bay_points() -> Array:
	var out := []
	for b in BAYS: out.append(shoulder() - HULL_PIVOT + b)
	return out

static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var s: Vector2 = rig.shoulder()
	var stage: int = rig.stage
	var evo_grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	# Its jets burn hotter every sector: cyan to orange.
	var jet := CYAN.lerp(Color(1.0, 0.55, 0.3), Evolution.level(stage))
	if stage >= 5:
		Evolution.aura(n, s + Vector2(-80, -90), 380.0, Color(1.0, 0.35, 0.25), rig.clock, evo_grow)
	if rig.fm == null: rig.fm = FlatMesh.new()
	var fmx = rig.fm
	# Thrusters under the hull: long landing jets, a gentle hover flicker afterwards.
	for i in range(THRUSTERS.size()):
		var at: Vector2 = s + THRUSTERS[i]
		var length: float = (18.0 + 110.0 * rig.thrust) * (1.0 + 0.2 * sin(rig.clock * 41.0 + i * 1.7))
		var half: float = 5.0 + 4.0 * rig.thrust
		fmx.draw_circle(at + Vector2(0, length * 0.35), half * 2.6, Color(jet, 0.12 + 0.12 * rig.thrust))
		fmx.draw_colored_polygon(PackedVector2Array([at + Vector2(-half, 0), at + Vector2(0, length), at + Vector2(half, 0)]), Color(jet, 0.75))
		fmx.draw_colored_polygon(PackedVector2Array([at + Vector2(-half * 0.45, 0), at + Vector2(0, length * 0.6), at + Vector2(half * 0.45, 0)]), Color(0.9, 1.0, 1.0))
	fmx.flush(n)
	Evolution.draw_growths(n, Transform2D(0.0, s - HULL_PIVOT), HULL_GROWTHS, stage, "steel", tint, evo_grow)
	n.draw_texture(HULL, s - HULL_PIVOT, tint)
	if rig.phase == "salvo_tell":
		# Bay doors glowing open.
		var heat := clampf(rig.timer / (1.0 * rig.pace()), 0.0, 1.0)
		for b in BAYS:
			var at: Vector2 = s - HULL_PIVOT + b
			n.draw_circle(at, 6.0 + 10.0 * heat, Color(HOT, 0.3 * heat))
			n.draw_rect(Rect2(at - Vector2(9, 3), Vector2(18, 6)), Color(1.0, 0.8, 0.5, 0.5 + 0.5 * heat))
	# Nose cannons charging.
	if rig.charge > 0.02 and rig.phase == "cannon":
		for i in range(2):
			var m: Vector2 = rig.muzzle(i)
			n.draw_circle(m, 4.0 + 7.0 * rig.charge, Color(CYAN, 0.35 * rig.charge))
			n.draw_circle(m, 2.0 + 3.0 * rig.charge, Color(0.9, 1.0, 1.0, rig.charge))
	# Arm: upper arm, its two cables, the shoulder hub over its root, then the piston and lower arm.
	var upper_turn: float = (rig.elbow_pos - s).angle() - ELBOW.angle()
	n.draw_set_transform(s, upper_turn)
	n.draw_texture(UPPER, -UPPER_PIVOT, tint)
	n.draw_set_transform(Vector2.ZERO)
	for i in range(2):
		draw_cable(fmx, s + CABLE_HULL[i], s + CABLE_ARM[i].rotated(upper_turn), rig.clock + i * 1.3, tint)
	fmx.flush(n)
	n.draw_texture(SHOULDER_TEX, s - SHOULDER_PIVOT, tint)
	if rig.stretched:
		draw_piston(fmx, rig.arm_end, rig.wrist, rig.clock)
		fmx.flush(n)
	n.draw_set_transform(rig.elbow_pos, (rig.arm_end - rig.elbow_pos).angle() - WRIST.angle())
	n.draw_texture(LOWER, -LOWER_PIVOT, tint)
	n.draw_set_transform(Vector2.ZERO)
	draw_joint(fmx, rig.elbow_pos, 11.0, rig.clock)
	if rig.phase == "grab_tell" or rig.phase == "grab":
		var hold_start: float = rig.grab_windup - GRAB_HOLD
		var light := smoothstep(hold_start - 0.09, hold_start, rig.timer) if rig.phase == "grab_tell" else 1.0 - smoothstep(0.0, 0.12, rig.timer)
		if light > 0.0:
			var outside: float = (rig.elbow_pos - s.lerp(rig.arm_end, 0.5)).angle()
			fmx.draw_arc(rig.elbow_pos, 12.0, outside - 0.95, outside + 0.95, 6, Color(ELBOW_AMBER, light), 4.5)
	if rig.stretched: draw_joint(fmx, rig.arm_end, 9.0, rig.clock + 2.0)
	fmx.flush(n)
	# Claw: drills (behind), pincers, body.
	var w: Vector2 = rig.wrist
	var a: float = rig.claw_angle
	for i in range(3):
		if rig.drills_gone[i]:
			if rig.regrow <= 0.0 or rig.regrow > 1.0: continue
		var grow: float = 1.0 if not rig.drills_gone[i] else 1.0 - rig.regrow
		n.draw_set_transform(w + (DRILLS[i] - Vector2(0, 40.0 * (1.0 - grow))).rotated(a), a)
		n.draw_texture(DRILL_TEX[i], -DRILL_PIVOTS[i], tint)
		draw_spin(n, DRILL_TEX[i].get_size(), DRILL_PIVOTS[i], rig.drill_spin + i, rig.charge if rig.phase in ["drill_tell", "drills"] else 0.0)
	n.draw_set_transform(w + PINCER_L.rotated(a), a - rig.open * 0.55)
	n.draw_texture(PINCER_L_TEX, -PINCER_L_PIVOT, tint)
	n.draw_set_transform(w + PINCER_R.rotated(a), a + rig.open * 0.55)
	n.draw_texture(PINCER_R_TEX, -PINCER_R_PIVOT, tint)
	Evolution.draw_growths(n, Transform2D(a, w) * Transform2D(0.0, -CLAW_PIVOT), CLAW_GROWTHS, stage, "steel", tint, evo_grow)
	n.draw_set_transform(w, a)
	n.draw_texture(CLAW, -CLAW_PIVOT, tint)
	n.draw_set_transform(Vector2.ZERO)
	# Core: dark while it lands, then a steady cyan glow that flares red when it attacks.
	var core: Vector2 = rig.weak_point()
	var attacking: bool = rig.phase in ["grab_tell", "grab", "slam_tell", "slam", "drill_tell", "drills"]
	var calm := CYAN.lerp(Color(1.0, 0.55, 0.3), 1.0 if stage >= 5 else 0.0)
	var col := calm.lerp(HOT, 0.8 if attacking else (0.35 if rig.fraction_left < 0.3 else 0.0))
	var beat := 0.75 + 0.25 * sin(rig.clock * (9.0 if attacking else 3.0))
	fmx.draw_circle(core, 20.0 * rig.core_glow, Color(col, 0.22 * rig.core_glow * beat))
	fmx.draw_circle(core, 9.0 * rig.core_glow, Color(col.lightened(0.4), 0.55 * rig.core_glow * beat))
	CombatArt.stone_core(fmx, core, 20.0, rig.stone)
	if rig.phase == "stuck":
		fmx.draw_arc(core, 30.0 + 4.0 * sin(rig.clock * 14.0), 0, TAU, 32, Color(1.0, 0.86, 0.4, 0.8), 2.5)
	# Warnings: the grab reticle and the slam column.
	if rig.phase == "grab_tell":
		var t: Vector2 = rig.target
		var pulse: float = 0.5 + 0.5 * sin(rig.clock * 20.0)
		fmx.draw_arc(t, 30.0 + 6.0 * pulse, 0, TAU, 28, Color(1.0, 0.3, 0.25, 0.85), 2.5)
		for k in range(4):
			var d := Vector2.from_angle(k * PI * 0.5)
			fmx.draw_line(t + d * 20.0, t + d * 42.0, Color(1.0, 0.3, 0.25, 0.85), 2.0)
	if rig.phase == "slam_tell":
		var x: float = rig.slam_x
		var alpha: float = 0.12 + 0.1 * sin(rig.clock * 18.0)
		fmx.draw_rect(Rect2(x - 60.0, -150.0, 120.0, FLOOR_Y + 150.0), Color(1.0, 0.3, 0.25, alpha))
		fmx.draw_line(Vector2(x - 60.0, FLOOR_Y), Vector2(x + 60.0, FLOOR_Y), Color(1.0, 0.4, 0.3, 0.8), 3.0)
	fmx.flush(n)

## Armored cable (as in the picture: dark sheath with pale ribbing) that sags between two points.
static func draw_cable(n, a: Vector2, b: Vector2, clock: float, tint: Color) -> void:
	var pts := PackedVector2Array()
	var sag := 22.0 + 3.0 * sin(clock * 1.7)
	for k in range(17):
		var t := k / 16.0
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	n.draw_polyline(pts, Color("06080f"), 11.0)
	n.draw_polyline(pts, Color("23292e") * tint, 7.0)
	# Ribbed hose: pale beads between dark rings, like the cables in the picture.
	var length := 0.0
	for k in range(1, pts.size()): length += pts[k].distance_to(pts[k - 1])
	var beads := int(length / 6.0)
	for j in range(1, beads):
		var at := float(j) / beads * (pts.size() - 1)
		var i := int(at)
		var p := pts[i].lerp(pts[mini(i + 1, pts.size() - 1)], at - i)
		n.draw_circle(p, 2.6, (Color("b3a984") if j % 2 == 0 else Color("6d6a58")) * tint)

## A ball joint that hides the seam where two arm pieces meet.
static func draw_joint(n, at: Vector2, radius: float, clock: float) -> void:
	n.draw_circle(at, radius + 2.0, Color("06080f"))
	n.draw_circle(at, radius, Color("1d2330"))
	n.draw_arc(at, radius - 2.0, PI * 1.05, PI * 1.75, 10, Color("5d6a70"), 2.0)
	n.draw_circle(at + Vector2(2, 1), 2.5, Color(CYAN, 0.7 + 0.3 * sin(clock * 4.0)))

## A telescoping hydraulic piston between the end of the arm and the claw.
static func draw_piston(n, a: Vector2, b: Vector2, clock: float) -> void:
	n.draw_set_transform(Vector2.ZERO)
	n.draw_line(a, b, Color("0a0e18"), 14.0)
	n.draw_line(a, b, Color("3c4a52"), 9.0)
	n.draw_line(a, b, Color("8c9a8e"), 3.0)
	var d := b - a
	var count := int(d.length() / 22.0)
	for k in range(1, count + 1):
		var p := a + d * (float(k) / (count + 1))
		n.draw_line(p - d.normalized().orthogonal() * 7.0, p + d.normalized().orthogonal() * 7.0, Color("1a2130"), 3.0)
		if k % 2 == 0: n.draw_circle(p, 2.0, Color(CYAN, 0.6 + 0.4 * sin(clock * 6.0 + k)))

## Spinning drill: light bands travel down the bit; red-hot while charging a barrage.
static func draw_spin(n: Node2D, size: Vector2, pivot: Vector2, phase: float, heat: float) -> void:
	for j in range(3):
		var y := fposmod(phase * 18.0 + j * size.y / 3.0, size.y)
		var width := size.x * (1.0 - y / size.y) * 0.8
		var col := Color(0.85, 0.95, 0.9, 0.35).lerp(Color(1.0, 0.4, 0.2, 0.8), heat)
		n.draw_line(Vector2(-width * 0.5, y) + Vector2(size.x * 0.5 - pivot.x, 0), Vector2(width * 0.5, y + 3.0) + Vector2(size.x * 0.5 - pivot.x, 0), col, 1.5)

extends RefCounted
## The Thornmantis (World 13 boss, sf105): a giant orchid mantis of the Thorn Garden. 2.5D: every
## part is modelled and lit in 3D offline (scratchpad w13/mantis13.py) and baked to a sprite, then
## rigged here in 2D: the far legs darker and behind, a shadow under it, its eyes' dark spots
## following the ship. Pale pink chitin with petal lobes; its weak point is the gem set in its
## prothorax, open all fight (it turns to stone only for its super attack).
##
## Entrance, "It lands" (3.2 s, harmless): it flies in from the upper right on buzzing wings, settles
## on its long legs, folds its wings and rears up with its scythes raised.
## Attacks (every one marked first):
##   slash: one scythe is raised high while a red lane is marked at the ship's height (it locks
##     SLASH_LOCK s before the swing); the swing sends a crescent blade down the lane. From
##     sector 3 the other scythe follows with a second lane.
##   strike: it crouches, scythes drawn back, while a reticle and its path lock onto the ship; it
##     lunges and its forelegs snap out to the mark, then stick there for a moment (double damage).
##   petals: its wings flare open, then it flings a fan of petal blades that curve out and come
##     back to it.
##   pounce (sector 3+): it leaps off the top of the screen; a zone is marked on the ship and locks;
##     it drops onto it, scythes crossed, and hovers there, exposed (double damage), then flies home.
##   (Its pounce's impact throws out a ring of thorns. The Thorn Empress pounces twice in a row and
##   throws two fans of petals.)
##   thorns (sector 5): its abdomen bristles; three marked spots, then thorn pods arc onto them and
##     burst into thorns.
## SCYTHE DANCE (super attack): waves of diagonal blade lanes, every lane but one marked, then swept
## by a blade. The lanes run one way, then the other, so the clear spot is a diamond that moves;
## from sector 3 the last wave crosses both ways at once (dance_wave, game_bosses.gd).
const CombatArt = preload("res://scripts/combat_art.gd")
const Evolution = preload("res://scripts/evolution.gd")
const ABDOMEN = preload("res://assets/mantis-abdomen.png")
const THORAX = preload("res://assets/mantis-thorax.png")
const HEAD = preload("res://assets/mantis-head.png")
const COXA = preload("res://assets/mantis-coxa.png")
const FEMUR = preload("res://assets/mantis-femur.png")
const TIBIA = preload("res://assets/mantis-tibia.png")
const WING = preload("res://assets/mantis-wing.png")
const LOBE = preload("res://assets/mantis-lobe.png")
## Sprite origins (the offset that puts each part's pivot on the node's origin) and its joints,
## in part pixels (scratchpad w13/mantis.json).
const ABDOMEN_O := Vector2(-16, -68)
const THORAX_O := Vector2(-48, -224)
const HEAD_O := Vector2(-62, -70)
const COXA_O := Vector2(-18, -20)
const FEMUR_O := Vector2(-16, -32)
const TIBIA_O := Vector2(-14, -14)
const WING_O := Vector2(-6, -30)
const LOBE_O := Vector2(-6, -12)
const NECK := Vector2(-4, -190)
const GEM := Vector2(-15, -92)
const SHOULDER := Vector2(-8, -158)
const EYES := [Vector2(-36, -40), Vector2(19, -42)]
const COXA_L := 62.0
const FEMUR_L := 136.0
const TIBIA_L := 112.0
## Walking legs: hips on the body (near, far), feet on the ground, segment lengths.
const HIPS := [Vector2(-20, 6), Vector2(22, 8)]
const FEET_X := [[-104.0, -70.0], [96.0, 128.0]]
const LEG_FEMUR := 130.0
const LEG_TIBIA := 150.0
const WING_ROOT := Vector2(14, -24)
## Where its feet stand (local; the entity sits at its spot just above the ground) and the waist's
## height over them (× k).
const GROUND := 8.0
const LEG_H := 172.0
const SCALES := [0.8, 0.85, 0.9, 0.95, 1.0]
const ENTER_TIME := 3.2
const GEM_RADIUS := 22.0
## Its attacks. Seconds: tells (× pace), locks before the strike; px and px/s at k = 1.
const SLASH_TELL := 0.9
const SLASH_LOCK := 0.3
const LANE_H := 70.0
const SLASH_SPEED := 1150.0
const STRIKE_TELL := 0.8
const STRIKE_LOCK := 0.3
const STRIKE_R := 54.0
const STRIKE_STUCK := 0.8
const LUNGE_MAX := 340.0
## (sf169, Jim: "If the mantis karate chop cant reach the player, make it jump a little forward
## before chopping") Its hop toward a ship past its strike's reach: only as far as it needs (at most
## HOP_MAX px at k = 1), quicker for a short one (HOP_T seconds for the longest).
const HOP_MAX := 600.0
const HOP_T := 0.55
const PETAL_TELL := 0.7
const POUNCE_AIM := 1.1
const POUNCE_LOCK := 0.45
const POUNCE_R := 120.0
const HOVER_T := 1.5
const THORN_TELL := 0.9
const THORN_LOCK := 0.3
## SCYTHE DANCE: lane width, how long each wave is marked, its blade's speed.
const DANCE_W := 120.0
const DANCE_TELL := 0.9
const DANCE_SPEED := 1500.0
const RED := Color(1.0, 0.3, 0.25)
const GEM_COL := Color(1.0, 0.42, 0.78)
const FAR := Color(0.62, 0.52, 0.6)
## The Thorn Empress (sector 5): deeper rose chitin.
const EMPRESS := Color(0.92, 0.62, 0.78)
## Evolution growths in part pixels: [x, y, angle_deg, size, from_stage, piece]. Thorns push out
## along its abdomen's back and its pronotum sector by sector; the Thorn Empress wears a crown.
const ABDOMEN_GROWTHS := [
	[60, -30, 280, 0.55, 2, "spike"], [140, -36, 285, 0.6, 2, "spike"],
	[100, -38, 275, 0.6, 3, "spike"], [190, -30, 295, 0.6, 3, "spike"],
	[30, -22, 260, 0.5, 4, "spike"], [220, -40, 310, 0.65, 4, "spike"],
	[120, -42, 280, 0.85, 5, "horn"], [170, -38, 290, 0.75, 5, "horn"],
]
const THORAX_GROWTHS := [
	[-26, -166, 200, 0.45, 3, "spike"], [18, -170, 340, 0.45, 3, "spike"],
	[-28, -142, 195, 0.4, 4, "spike"], [20, -146, 345, 0.4, 4, "spike"],
]
const HEAD_GROWTHS := [
	[-12, -58, 265, 0.55, 5, "horn"], [4, -60, 280, 0.5, 5, "horn"], [-26, -54, 245, 0.45, 5, "spike"],
]

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Shots for the game to fire this frame: {p, v, ...} (petals, thorn pods).
var shots: Array = []
var hurt := 0.0
var super_on := false
var stone := 0.0
## (sf89) Cut short for a super attack.
var cut := false
## The SCYTHE DANCE pose (its super attack is running).
var dance_on := false
## Pose. The waist (local), the prothorax's lean, the head's turn, the abdomen's angle, how far the
## wings are open and buzzing, each foreleg's segment angles (absolute; near, far).
var waist := Vector2.ZERO
var lean := -0.2
var head_rot := 0.0
var abd_angle := -0.3
var wings := 0.0
var buzz := 0.0
var coxa := [2.18, 2.0]
var femur := [-1.83, -1.66]
var tibia := [1.66, 1.75]
## The feet dangle in flight (0 planted .. 1 dangling).
var airborne := 0.0
## 0..1: entrance fade, eye glint, display.
var shown := 0.0
var glint := 0.0
## Its attacks' state.
var arm := 0
var slashes_left := 0
var pounces_left := 1
var lane_y := 0.0
var aim := Vector2.ZERO
var lunge := Vector2.ZERO
var zone := Vector2.ZERO
var hover_at := Vector2.ZERO
var leave_from := Vector2.ZERO
## (sf169) Its standing spot's shift forward (a hop before a strike; it hops home after) and the
## hop under way: from, to, and what follows it.
var spot_x := 0.0
var hop_from := 0.0
var hop_to := 0.0
var hop_then := ""
var impact := 0.0
## Landing marks for thorn pods in flight: {p, t}; the marks while it bristles.
var marks: Array = []
var thorn_aim: Array = []
## Crescent blades flying down their lanes: {p, v, half}.
var blades: Array = []
## SCYTHE DANCE lanes: {a, d, n, len, t, half}.
var dance: Array = []
## Waves of it so far (for the tests).
var dance_waves := 0
var left_x := -1050.0
var right_x := 230.0
var top_y := -527.0
var bottom_y := 57.0
var ship := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 1313

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]
	waist = rest_waist() + Vector2(700.0, -700.0)

func rest_waist() -> Vector2:
	return Vector2(spot_x, GROUND - LEG_H * k)

## --- pose ----------------------------------------------------------------------------------
func body_xf() -> Transform2D:
	var breathe := sin(clock * 1.7) * 3.0 * (1.0 - airborne)
	var hum := sin(clock * 9.0) * 4.0 * airborne
	return Transform2D(0.0, Vector2(k, k), 0.0, waist + Vector2(0.0, breathe + hum))

func thorax_xf() -> Transform2D:
	return body_xf() * Transform2D(lean, Vector2.ZERO)

func abdomen_xf() -> Transform2D:
	return body_xf() * Transform2D(abd_angle + sin(clock * 1.3) * 0.03, Vector2(6, 2))

func head_xf() -> Transform2D:
	return thorax_xf() * Transform2D(head_rot - lean * 0.7, NECK)

func neck_point() -> Vector2:
	return thorax_xf() * NECK

func gem_point() -> Vector2:
	return thorax_xf() * GEM

func shoulder(side: int) -> Vector2:
	return thorax_xf() * (SHOULDER + (Vector2(12, -4) if side == 1 else Vector2.ZERO))

func coxa_xf(side: int) -> Transform2D:
	return Transform2D(coxa[side], Vector2(k, k), 0.0, shoulder(side))

func knee(side: int) -> Vector2:
	return coxa_xf(side) * Vector2(COXA_L, 0)

func femur_xf(side: int) -> Transform2D:
	return Transform2D(femur[side], Vector2(k, k), 0.0, knee(side))

func elbow(side: int) -> Vector2:
	return femur_xf(side) * Vector2(FEMUR_L, 0)

func tibia_xf(side: int) -> Transform2D:
	return Transform2D(tibia[side], Vector2(k, k), 0.0, elbow(side))

func tip(side: int) -> Vector2:
	return tibia_xf(side) * Vector2(TIBIA_L + 4.0, 16.0)

func wing_root() -> Vector2:
	return body_xf() * WING_ROOT

## A walking leg (pair 0 front, 1 hind; side 0 near, 1 far): hip, knee and foot.
func leg(pair: int, side: int) -> Array:
	var hip: Vector2 = body_xf() * (HIPS[pair] + (Vector2(10, -4) if side == 1 else Vector2.ZERO))
	# (A long lunge carries its feet forward a stride: the front pair most.)
	var stride := minf(0.0, waist.x - rest_waist().x) * (0.8 if pair == 0 else 0.55) * (1.0 - airborne)
	var planted := Vector2(float(FEET_X[pair][side]) * k + spot_x + stride, GROUND)
	var dangle: Vector2 = hip + Vector2((-30.0 if pair == 0 else 40.0) * k + sin(clock * 6.0 + pair + side) * 8.0, (LEG_FEMUR + LEG_TIBIA) * 0.62 * k)
	var foot: Vector2 = planted.lerp(dangle, airborne)
	var a := LEG_FEMUR * k
	var b := LEG_TIBIA * k
	var d := clampf(hip.distance_to(foot), absf(a - b) + 1.0, a + b - 1.0)
	var dir := (foot - hip).normalized()
	foot = hip + dir * d
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	# Front knees bend up and forward, hind knees up and back.
	var bend := 1.0 if pair == 0 else -1.0
	var knee_p := hip + dir.rotated(acos(cos_a) * bend) * a
	return [hip, knee_p, foot]

## --- state -------------------------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.6, 1.4 - 0.12 * stage) * pace() * 0.85

func weak_point() -> Vector2:
	return gem_point()

func weak_radius() -> float:
	return GEM_RADIUS * k

## Committed and close: its scythes stuck after a strike, or hovering after a pounce (double damage).
func dazed() -> bool:
	return phase == "stuck" or phase == "hover"

func core_open() -> bool:
	return active() and not super_on

func exposed() -> bool:
	return core_open()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not core_open(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func next_attack() -> String:
	var order: Array = ["slash", "strike", "petals"]
	if stage == 2: order = ["slash", "strike", "petals", "strike"]
	elif stage >= 3 and stage < 5: order = ["slash", "strike", "petals", "pounce"]
	elif stage >= 5: order = ["slash", "thorns", "strike", "petals", "pounce", "slash"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

## (sf89) A super attack is due: it drops what it is doing (blades and pods already out keep going).
func cut_short() -> void:
	match phase:
		"slash_tell", "strike_tell", "petal_tell", "thorn_tell", "stuck", "strike":
			slashes_left = 0
			thorn_aim.clear()
			begin("recover")
		"hop":
			# (sf169) Mid-hop: straight back home.
			spot_x = 0.0
			cut = true
			leave_from = waist
			begin("return")
		"crouch", "leap", "aim", "drop", "hover":
			cut = true
			leave_from = waist
			begin("return")

## Its tells, shorter from sector 4 and under 30% (pace).
func slash_tell() -> float:
	return (SLASH_TELL if stage < 4 else (0.75 if stage == 4 else 0.7)) * pace()

func strike_tell() -> float:
	return (STRIKE_TELL if stage < 4 else (0.7 if stage == 4 else 0.65)) * pace()

## (sf169) How far forward it hops so a ship past its strike's reach is within it (0: no hop).
func hop_needed(p: Vector2) -> float:
	# (From its shoulder as it stands at its spot, wherever its waist is just now.)
	var off := p - (shoulder(0) + rest_waist() - waist)
	# (Crouched for the strike, its shoulder sits back a little: a margin for that.)
	var r := reach() - 110.0 * k
	if off.length() <= reach(): return 0.0
	var dx := off.x + sqrt(maxf(0.0, r * r - off.y * off.y)) if absf(off.y) < r else off.x
	# Forward only, a little (at most HOP_MAX), and never off the playfield's left side.
	dx = clampf(dx, -HOP_MAX * k, 0.0)
	return maxf(dx, minf(0.0, left_x + 520.0 * k - spot_x))

func start_hop(to: float, then: String) -> void:
	hop_from = spot_x
	hop_to = to
	hop_then = then
	leave_from = waist - rest_waist()
	begin("hop")
	events.append("leap")

## Reach of its forelegs from the shoulder, with its lunge.
func reach() -> float:
	return (COXA_L + FEMUR_L + TIBIA_L) * k + LUNGE_MAX * k

func clamp_play(p: Vector2, margin: float = 40.0) -> Vector2:
	return Vector2(clampf(p.x, left_x + margin, right_x - margin), clampf(p.y, top_y + margin, bottom_y - margin))

## --- behaviour ---------------------------------------------------------------------------------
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
	impact = maxf(0.0, impact - delta)
	glint = maxf(0.0, glint - delta * 1.5)
	for m in marks: m.t -= delta
	marks = marks.filter(func(m): return m.t > 0.0)
	update_blades(delta)
	update_dance(delta)
	var rest := rest_waist()
	match phase:
		"enter":
			enter(delta)
		"idle":
			pose_rest(delta)
			if timer >= 0.0 and not dance_on:
				match next_attack():
					"slash":
						slashes_left = 3 if stage >= 5 else (2 if stage >= 3 else 1)
						arm = 0
						lane_y = clampf(ship.y, top_y + LANE_H, bottom_y - LANE_H * 0.5)
						begin("slash_tell")
					"strike":
						# (sf169) Out of reach: a little hop forward first.
						var hop := hop_needed(ship)
						if hop < -20.0 * k:
							start_hop(spot_x + hop, "strike_tell")
						else:
							aim = reach_point(ship)
							begin("strike_tell")
					"petals":
						begin("petal_tell")
					"pounce":
						begin("crouch")
					"thorns":
						thorn_aim.clear()
						begin("thorn_tell")
		"slash_tell":
			# One scythe raised high, the other tucked; the lane follows the ship until it locks.
			var tell := slash_tell() * (0.8 if slashes_left < (3 if stage >= 5 else 2) and stage >= 3 else 1.0)
			if timer < tell - SLASH_LOCK: lane_y = lerpf(lane_y, clampf(ship.y, top_y + LANE_H, bottom_y - LANE_H * 0.5), minf(1.0, delta * 10.0))
			pose_to(delta, 7.0, -0.38, 0.1, -0.45, 0.0, 0.0)
			arm_to(delta, arm, -0.5, -1.5, -2.7, 9.0)
			arm_to(delta, 1 - arm, 2.3, -1.9, 1.5, 6.0)
			waist = waist.lerp(rest + Vector2(14, -10) * k, minf(1.0, delta * 6.0))
			if timer >= tell: begin("slash")
		"slash":
			# The swing: the scythe sweeps down and forward and the blade flies down the lane.
			arm_to(delta, arm, 3.0, 3.3, 3.25, 30.0)
			pose_to(delta, 14.0, 0.05, -0.1, -0.3, 0.0, 0.0)
			waist = waist.lerp(rest + Vector2(-16, 4) * k, minf(1.0, delta * 14.0))
			if timer >= 0.07 and timer - delta < 0.07:
				var from := Vector2(minf(tip(arm).x, -40.0 * k), lane_y)
				blades.append({"p": from, "v": Vector2(-SLASH_SPEED, 0.0), "half": LANE_H * 0.5, "age": 0.0})
				events.append("slash")
			if timer >= 0.3:
				slashes_left -= 1
				if slashes_left > 0:
					arm = 1 - arm
					begin("slash_tell")
				else:
					begin("recover")
		"strike_tell":
			# Crouched, scythes drawn back to its chest; the reticle and its path follow the ship.
			var tell2 := strike_tell()
			if timer < tell2 - STRIKE_LOCK: aim = aim.lerp(reach_point(ship), minf(1.0, delta * 12.0))
			pose_to(delta, 7.0, 0.15, 0.25, -0.2, 0.0, 0.0)
			for s in range(2): arm_to(delta, s, 2.7 - 0.2 * s, -2.6, 0.9, 8.0)
			waist = waist.lerp(rest + Vector2(22, 26) * k, minf(1.0, delta * 6.0))
			if timer >= tell2:
				lunge = aim - shoulder(0)
				begin("strike")
				events.append("strike")
		"strike":
			# The lunge and the snap: both forelegs straight out to the mark.
			lunge_to(delta, 30.0)
			var a := (aim - shoulder(0)).angle()
			for s in range(2): arm_to(delta, s, a - 0.05 + 0.1 * s, a, a + 0.06, 40.0)
			pose_to(delta, 20.0, -0.45, 0.05, -0.25, 0.0, 0.0)
			if timer >= 0.12:
				begin("stuck")
				events.append("snap")
		"stuck":
			# Its scythes are stuck fast for a moment (double damage).
			lunge_to(delta, 20.0)
			var a2 := (aim - shoulder(0)).angle()
			for s in range(2): arm_to(delta, s, a2 - 0.05 + 0.1 * s, a2, a2 + 0.06, 30.0)
			head_rot = sin(clock * 14.0) * 0.06
			if timer >= STRIKE_STUCK * pace(): begin("retract")
		"retract":
			waist = waist.lerp(rest, minf(1.0, delta * 7.0))
			pose_rest(delta)
			if timer >= 0.4: begin("recover")
		"petal_tell":
			# Its wings flare open and glow; its forelegs spread.
			pose_to(delta, 6.0, -0.35, 0.0, -0.55, 1.0, 0.0)
			arm_to(delta, 0, 2.6, -2.3, 2.0, 6.0)
			arm_to(delta, 1, 2.0, -1.2, 0.6, 6.0)
			if timer >= PETAL_TELL * pace():
				throw_petals()
				begin("petal_throw")
		"petal_throw":
			pose_to(delta, 10.0, -0.1, 0.05, -0.4, 1.0, 0.0)
			# (The Thorn Empress: a second fan, between the first one's petals.)
			if stage >= 5 and timer >= 0.5 and timer - delta < 0.5: throw_petals(0.14)
			if timer >= (0.95 if stage >= 5 else 0.45): begin("recover")
		"crouch":
			pounces_left = 2 if stage >= 5 else 1
			pose_to(delta, 8.0, 0.2, 0.2, -0.15, 1.0, 1.0)
			for s in range(2): arm_to(delta, s, 2.5, -2.4, 1.2, 8.0)
			waist = waist.lerp(rest + Vector2(10, 40) * k, minf(1.0, delta * 8.0))
			if timer >= 0.4 * pace():
				leave_from = waist
				zone = clamp_zone(ship)
				begin("leap")
				events.append("leap")
		"leap":
			# Up and off the top of the screen.
			var u := clampf(timer / 0.45, 0.0, 1.0)
			waist = leave_from.lerp(Vector2(leave_from.x - 120.0, top_y - 420.0), u * u)
			airborne = move_toward(airborne, 1.0, delta * 5.0)
			pose_to(delta, 8.0, -0.3, -0.2, -0.9, 1.0, 1.0)
			zone = zone.lerp(clamp_zone(ship), minf(1.0, delta * 10.0))
			if u >= 1.0: begin("aim")
		"aim":
			# Out of sight; the zone follows the ship, then locks.
			waist = Vector2(zone.x + 60.0 * k, top_y - 420.0)
			if timer < POUNCE_AIM * pace() - POUNCE_LOCK: zone = zone.lerp(clamp_zone(ship), minf(1.0, delta * 10.0))
			if timer >= POUNCE_AIM * pace():
				hover_at = hover_waist(zone)
				leave_from = Vector2(hover_at.x + 80.0 * k, top_y - 400.0)
				begin("drop")
		"drop":
			var u2 := clampf(timer / 0.22, 0.0, 1.0)
			waist = leave_from.lerp(hover_at, u2 * u2)
			for s in range(2): arm_to(delta, s, 1.6 + 0.5 * s, -0.4 - 1.0 * s, 2.3 - 1.7 * s, 20.0)
			if u2 >= 1.0:
				impact = 0.2
				events.append("impact")
				begin("hover")
		"hover":
			# Hovering where it struck, scythes crossed, wings a blur (double damage).
			waist = waist.lerp(hover_at + Vector2(0.0, sin(clock * 3.0) * 6.0), minf(1.0, delta * 8.0))
			for s in range(2): arm_to(delta, s, 1.7 + 0.4 * s, -0.6 - 0.8 * s, 2.4 - 1.6 * s, 10.0)
			pose_to(delta, 6.0, -0.1, 0.1, -1.0, 1.0, 1.0)
			pounces_left = maxi(pounces_left, 1)
			if pounces_left > 1 and timer >= HOVER_T * 0.6 * pace():
				# (The Thorn Empress leaps again from where it struck.)
				pounces_left -= 1
				leave_from = waist
				zone = clamp_zone(ship)
				begin("leap")
				events.append("leap")
			elif timer >= HOVER_T * pace():
				leave_from = waist
				begin("return")
		"return":
			# Back home on an arc, then it settles on its legs.
			var dur := 0.45 if cut else 0.8
			var u3 := clampf(timer / dur, 0.0, 1.0)
			var arc := -sin(u3 * PI) * 160.0 * k
			waist = leave_from.lerp(rest, u3 * u3 * (3.0 - 2.0 * u3)) + Vector2(0.0, arc)
			pose_to(delta, 8.0, -0.2, 0.0, -0.6, 1.0, 1.0 - u3)
			pose_arms_rest(delta)
			airborne = 1.0 - smoothstep(0.6, 1.0, u3)
			if u3 >= 1.0:
				airborne = 0.0
				cut = false
				events.append("land")
				begin("recover")
		"thorn_tell":
			# Its abdomen rises and bristles; three spots are marked around the ship.
			var tell3 := THORN_TELL * pace()
			if timer < tell3 - THORN_LOCK or thorn_aim.is_empty():
				thorn_aim.clear()
				for dx in [-170.0, 0.0, 170.0]:
					thorn_aim.append(clamp_play(ship + Vector2(dx, 0.0), 60.0))
			pose_to(delta, 6.0, -0.25, 0.0, -1.05, 0.3, 0.0)
			pose_arms_rest(delta)
			if timer >= tell3:
				for m in thorn_aim:
					shots.append({"kind": "thornpod", "from": abdomen_xf() * Vector2(232, -30), "to": m})
				thorn_aim.clear()
				events.append("thorns")
				begin("recover")
		"hop":
			# (sf169) A quick hop along the ground, wings flicking, scythes tucked.
			var span := clampf(absf(hop_to - hop_from) / (HOP_MAX * k), 0.0, 1.0)
			var uh := clampf(timer / (HOP_T * (0.55 + 0.45 * span)), 0.0, 1.0)
			spot_x = lerpf(hop_from, hop_to, uh * uh * (3.0 - 2.0 * uh))
			var arc_h := -sin(uh * PI) * (60.0 + 110.0 * span) * k
			waist = rest_waist() + leave_from * (1.0 - uh) + Vector2(0.0, arc_h)
			airborne = sin(uh * PI)
			pose_to(delta, 10.0, -0.3, 0.05, -0.5, 1.0 - uh, sin(uh * PI))
			for s in range(2): arm_to(delta, s, 2.6 - 0.2 * s, -2.5, 1.0, 10.0)
			if uh >= 1.0:
				spot_x = hop_to
				airborne = 0.0
				waist = rest_waist()
				events.append("land")
				if hop_then == "strike_tell":
					aim = reach_point(ship)
					begin("strike_tell")
				else:
					begin("idle", idle_time())
		"recover":
			pose_rest(delta)
			waist = waist.lerp(rest, minf(1.0, delta * 6.0))
			if timer >= 0.5:
				# (sf169) After a hop forward, back to its own spot.
				if spot_x < -1.0: start_hop(0.0, "idle")
				else: begin("idle", idle_time())
	if dance_on:
		# SCYTHE DANCE: reared up, wings open, both scythes high, swaying.
		pose_to(delta, 6.0, -0.45 + sin(clock * 4.0) * 0.08, 0.0, -0.6, 1.0, 0.0)
		arm_to(delta, 0, -0.6 + sin(clock * 6.0) * 0.4, -1.4, -2.6, 8.0)
		arm_to(delta, 1, -0.2 - sin(clock * 6.0) * 0.4, -1.1, -2.2, 8.0)
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	buzz = move_toward(buzz, 1.0 if airborne > 0.3 or phase in ["crouch", "leap", "aim", "drop", "hover"] else 0.0, delta * 6.0)

## Its rest pose: upright, wings folded, forelegs held in front ("praying").
func pose_rest(delta: float) -> void:
	pose_to(delta, 4.0, -0.2, 0.0, -0.3, 0.0, 0.0)
	pose_arms_rest(delta)

func pose_arms_rest(delta: float) -> void:
	var sway := sin(clock * 1.4) * 0.05
	arm_to(delta, 0, 2.18 + sway, -1.83, 1.66 + sway, 5.0)
	arm_to(delta, 1, 2.0 - sway, -1.66, 1.75, 5.0)

## Eases the body's pose toward a goal (lean, head, abdomen angle, wings open, airborne).
func pose_to(delta: float, rate: float, l: float, h: float, ab: float, w: float, air: float) -> void:
	var t := minf(1.0, delta * rate)
	lean = lerpf(lean, l, t)
	head_rot = lerpf(head_rot, h, t)
	abd_angle = lerpf(abd_angle, ab, t)
	wings = lerpf(wings, w, t)
	airborne = lerpf(airborne, air, t)

func arm_to(delta: float, side: int, c: float, f: float, ti: float, rate: float) -> void:
	var t := minf(1.0, delta * rate)
	coxa[side] = lerp_angle(coxa[side], c, t)
	femur[side] = lerp_angle(femur[side], f, t)
	tibia[side] = lerp_angle(tibia[side], ti, t)

## Lunges (or holds) so its outstretched scythes end on the mark: the waist moves until the
## shoulder is an arm's length from it (at most LUNGE_MAX from its spot).
func lunge_to(delta: float, rate: float) -> void:
	var arm_len := (COXA_L + FEMUR_L + TIBIA_L) * k
	var s := shoulder(0)
	var to := aim - s
	var want := s
	if to.length() > arm_len: want = aim - to.normalized() * arm_len
	var goal := waist + (want - s)
	var off := goal - rest_waist()
	if off.length() > (LUNGE_MAX + 40.0) * k: off = off.normalized() * (LUNGE_MAX + 40.0) * k
	waist = waist.lerp(rest_waist() + off, minf(1.0, delta * rate))

## The point its strike can reach nearest the ship.
func reach_point(p: Vector2) -> Vector2:
	var from := shoulder(0)
	var off := p - from
	var r := reach()
	if off.length() > r: off = off.normalized() * r
	# (Never behind it or into the floor.)
	var q := from + off
	return Vector2(minf(q.x, -60.0 * k), clampf(q.y, top_y + 50.0, GROUND - 20.0))

## The pounce's zone: where the ship is, kept on the playfield and off its own spot.
func clamp_zone(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, left_x + 130.0, -200.0), clampf(p.y, top_y + 130.0, bottom_y - 90.0))

## Hovering after a pounce, its crossed scythes centred on the zone.
func hover_waist(z: Vector2) -> Vector2:
	return z + Vector2(70.0, 150.0) * k

func throw_petals(shift: float = 0.0) -> void:
	var n := 5 + (stage - 1) / 2
	var from := wing_root() + Vector2(-30, -60) * k
	var to_ship := (ship - from).angle()
	for i in range(n):
		var off := (i - (n - 1) * 0.5) * 0.28 + shift
		var spin := 1.1 if i % 2 == 0 else -1.1
		shots.append({"kind": "petal", "from": from, "v": Vector2.from_angle(to_ship + off) * 380.0, "spin": spin})
	events.append("petals")

func update_blades(delta: float) -> void:
	for b in blades:
		b.p += b.v * delta
		b.age += delta
	blades = blades.filter(func(b): return b.p.x > left_x - 120.0)

## --- SCYTHE DANCE ------------------------------------------------------------------------------
## One wave: every diagonal lane of a family (+1: lanes running "/", the blades sweeping down to the
## left; -1: "\", sweeping up to the left) but the one through `gap` is marked, then swept. `both`:
## the two families at once, each leaving its lane through `gap` (they cross in a clear diamond).
func dance_wave(family: int, gap: Vector2, both: bool = false) -> void:
	for f in ([1, -1] if both else [family]):
		var n := Vector2(1.0, float(f)).normalized()
		var d := Vector2(-n.y, n.x)
		# The lanes across the playfield.
		var corners := [Vector2(left_x, top_y), Vector2(right_x, top_y), Vector2(left_x, bottom_y), Vector2(right_x, bottom_y)]
		var lo := INF
		var hi := -INF
		for c in corners:
			lo = minf(lo, c.dot(n))
			hi = maxf(hi, c.dot(n))
		var first := floorf(lo / DANCE_W)
		var gap_i := int(floorf(gap.dot(n) / DANCE_W))
		var i := int(first)
		while float(i) * DANCE_W < hi:
			var u := (float(i) + 0.5) * DANCE_W
			var seg := clip_line(n * u, d)
			if seg.size() == 2 and seg[0].distance_to(seg[1]) > 80.0:
				# The blade comes in from the right-hand end. (The clear lane is edged in mint, like
				# the Mirror Swarm's wall gap; it has no blade.)
				var a: Vector2 = seg[0] if seg[0].x > seg[1].x else seg[1]
				var b: Vector2 = seg[1] if seg[0].x > seg[1].x else seg[0]
				dance.append({"a": a, "d": (b - a).normalized(), "n": n, "len": a.distance_to(b), "t": 0.0, "half": DANCE_W * 0.5, "safe": i == gap_i})
			i += 1
	dance_waves += 1
	events.append("dance")

## The part of the line through `p` along `d` inside the playfield (two points, or none).
func clip_line(p: Vector2, d: Vector2) -> Array:
	var t0 := -INF
	var t1 := INF
	for axis in [0, 1]:
		var lo: float = left_x if axis == 0 else top_y
		var hi: float = right_x if axis == 0 else bottom_y
		var pv: float = p.x if axis == 0 else p.y
		var dv: float = d.x if axis == 0 else d.y
		if absf(dv) < 1e-6:
			if pv < lo or pv > hi: return []
			continue
		var a := (lo - pv) / dv
		var b := (hi - pv) / dv
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
	if t1 <= t0: return []
	return [p + d * t0, p + d * t1]

## How far along its lane a dance blade is (px; it starts just outside the lane's end).
static func dance_blade(lane: Dictionary) -> float:
	return (float(lane.t) - DANCE_TELL) * DANCE_SPEED - 60.0

func update_dance(delta: float) -> void:
	for lane in dance: lane.t += delta
	dance = dance.filter(func(l): return dance_blade(l) < float(l.len) + 90.0 if not l.safe else float(l.t) < DANCE_TELL + 0.6)

## --- contact -----------------------------------------------------------------------------------
func capsule(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < r

## Its body: abdomen, thorax, head and forelegs (its thin walking legs do not hurt).
func body_hit(p: Vector2, pad: float) -> bool:
	if phase == "enter": return false
	var ax := abdomen_xf()
	var la: Vector2 = ax.affine_inverse() * p
	if ((la - Vector2(112, -6)) / Vector2(112.0 + pad / k, 34.0 + pad / k)).length() < 1.0: return true
	if capsule(p, body_xf() * Vector2(4, 4), neck_point(), 20.0 * k + pad): return true
	if p.distance_to(head_xf() * Vector2(-12, -26)) < 30.0 * k + pad: return true
	for s in range(2):
		if capsule(p, shoulder(s), knee(s), 11.0 * k + pad): return true
		if capsule(p, knee(s), elbow(s), 12.0 * k + pad): return true
		if capsule(p, elbow(s), tip(s), 8.0 * k + pad): return true
	return false

## Does anything of it hurt a ship at local `p` (body, blades, a stuck strike, the pounce's impact,
## the dance's blades)?
func hurts(p: Vector2, pad: float) -> bool:
	if body_hit(p, pad): return true
	for b in blades:
		if absf(p.y - b.p.y) < float(b.half) - 6.0 + pad and absf(p.x - b.p.x) < 44.0 + pad: return true
	if phase in ["stuck"] or (phase == "strike" and timer >= 0.08):
		if p.distance_to(aim) < STRIKE_R * 0.75 + pad: return true
	if impact > 0.0 and p.distance_to(zone) < POUNCE_R * 0.85 + pad: return true
	for lane in dance:
		if lane.safe: continue
		var s := dance_blade(lane)
		if s < -40.0: continue
		var q: Vector2 = p - lane.a
		if absf(q.dot(lane.n)) < float(lane.half) - 10.0 + pad and absf(q.dot(lane.d) - s) < 56.0 + pad: return true
	return false

## For the autopilot: how dangerous local point `c` is (its body, marked lanes, marks, zones, the
## dance's lanes until their blades have passed).
func threat(c: Vector2) -> float:
	var d := 0.0
	if body_hit(c, 34.0): d += 3.0
	if phase == "slash_tell" and c.x < -20.0 and absf(c.y - lane_y) < LANE_H * 0.5 + 40.0: d += 5.0
	for b in blades:
		if c.x < b.p.x + 60.0 and absf(c.y - b.p.y) < float(b.half) + 40.0: d += 5.0
	if phase in ["strike_tell", "strike", "stuck"]:
		var gap := c.distance_to(aim)
		if gap < STRIKE_R + 90.0: d += (STRIKE_R + 90.0 - gap) / (STRIKE_R + 90.0) * 6.0
		if capsule(c, shoulder(0), aim, 50.0): d += 2.0
	if phase in ["leap", "aim", "drop", "hover"] or impact > 0.0:
		var gap2 := c.distance_to(zone)
		if gap2 < POUNCE_R + 90.0: d += (POUNCE_R + 90.0 - gap2) / (POUNCE_R + 90.0) * 6.0
	for m in thorn_aim + marks.map(func(mk): return mk.p):
		var gap3: float = c.distance_to(m)
		if gap3 < 140.0: d += (140.0 - gap3) / 140.0 * 4.0
	for lane in dance:
		if lane.safe or dance_blade(lane) > float(lane.len) + 40.0: continue
		var q: Vector2 = c - lane.a
		var off := absf(q.dot(lane.n))
		if off < float(lane.half) + 26.0: d += 6.0 * (1.0 if off < float(lane.half) else 0.5)
	return d

## --- entrance ----------------------------------------------------------------------------------
func enter(delta: float) -> void:
	var t := timer
	var rest := rest_waist()
	var from := Vector2(right_x + 260.0, top_y - 160.0)
	if t < 1.5:
		# Flying in on an arc, wings a blur.
		var u := smoothstep(0.0, 1.5, t)
		waist = from.lerp(rest + Vector2(0, -90) * k, u) + Vector2(0.0, -sin(u * PI) * 120.0)
		airborne = 1.0
		wings = 1.0
		buzz = 1.0
	elif t < 2.0:
		var u2 := smoothstep(1.5, 2.0, t)
		waist = (rest + Vector2(0, -90) * k).lerp(rest, u2)
		airborne = 1.0 - u2
		if t - delta < 1.9 and t >= 1.9: events.append("land")
	else:
		waist = waist.lerp(rest, minf(1.0, delta * 8.0))
		airborne = 0.0
		buzz = move_toward(buzz, 0.0, delta * 6.0)
	if t >= 2.0 and t < 2.6:
		pose_to(delta, 6.0, -0.2, 0.0, -0.3, 0.0, 0.0)
		pose_arms_rest(delta)
	elif t >= 2.6:
		# It rears up, scythes raised, wings flaring once: a threat display.
		pose_to(delta, 8.0, -0.42, -0.1, -0.55, 0.8, 0.0)
		arm_to(delta, 0, -0.4, -1.4, -2.5, 8.0)
		arm_to(delta, 1, -0.1, -1.2, -2.3, 8.0)
		if t - delta < 2.6:
			glint = 1.0
			events.append("display")
	shown = 1.0
	if t >= ENTER_TIME:
		airborne = 0.0
		events.append("ready")
		begin("idle", idle_time())

## --- drawing -----------------------------------------------------------------------------------
static func draw_part(n: Node2D, xf: Transform2D, tex: Texture2D, origin: Vector2, c: Color, shake: Vector2) -> void:
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf)
	n.draw_texture(tex, origin, c)
	n.draw_set_transform(Vector2.ZERO)

static func draw_leg(n: Node2D, rig: RefCounted, pair: int, side: int, c: Color, shake: Vector2) -> void:
	var l: Array = rig.leg(pair, side)
	var hip: Vector2 = l[0] + shake
	var kn: Vector2 = l[1] + shake
	var ft: Vector2 = l[2] + shake
	var k: float = rig.k
	var dark := Color(c.r * 0.45, c.g * 0.32, c.b * 0.4, c.a)
	var pink := Color(c.r, c.g * 0.86, c.b * 0.92, c.a)
	n.draw_line(hip, kn, dark, 12.0 * k)
	n.draw_line(kn, ft, dark, 9.0 * k)
	n.draw_line(hip, kn, pink, 8.0 * k)
	n.draw_line(kn, ft, pink, 5.5 * k)
	# A lighter stripe along each segment's top (lit from above).
	n.draw_line(hip + Vector2(0, -2) * k, kn + Vector2(0, -2) * k, Color(1, 0.96, 0.98, 0.6 * c.a), 2.5 * k)
	n.draw_circle(kn, 6.0 * k, dark)
	n.draw_circle(kn, 4.0 * k, pink)
	n.draw_line(ft, ft + Vector2(-8, 0) * k, dark, 4.0 * k)
	# A petal lobe on the femur (the orchid mantis's disguise).
	var mid: Vector2 = hip.lerp(kn, 0.55)
	n.draw_set_transform(mid, (kn - hip).angle(), Vector2(k, k))
	n.draw_texture(LOBE, LOBE_O + Vector2(-20, 0), c)
	n.draw_set_transform(Vector2.ZERO)

static func draw_arm(n: Node2D, rig: RefCounted, side: int, c: Color, shake: Vector2) -> void:
	draw_part(n, rig.coxa_xf(side), COXA, COXA_O, c, shake)
	draw_part(n, rig.femur_xf(side), FEMUR, FEMUR_O, c, shake)
	draw_part(n, rig.tibia_xf(side), TIBIA, TIBIA_O, c, shake)

static func draw_wings(n: Node2D, rig: RefCounted, tint: Color, shake: Vector2) -> void:
	var w: float = rig.wings
	var flutter: float = sin(rig.clock * 46.0) * 0.32 * rig.buzz
	var base: float = rig.abd_angle - 0.02
	var root: Vector2 = rig.wing_root() + shake
	var k: float = rig.k
	# The hind wings (fanned behind, only when open), then the fore wings.
	if w > 0.05:
		for i in range(2):
			var a: float = lerpf(base, -1.35 - 0.35 * i, w) + flutter * (1.0 if i == 0 else -1.0)
			n.draw_set_transform(root, a, Vector2(1.12, 1.4) * k)
			n.draw_texture(WING, WING_O, Color(tint.r, tint.g * 0.82, tint.b * 0.9, (0.55 - 0.15 * rig.buzz) * w))
	for i in range(2):
		var a2: float = lerpf(base + 0.02 * i, -1.75 + 0.25 * i, w) - flutter * (1.0 if i == 0 else -1.0)
		var alpha: float = 0.9 - 0.35 * rig.buzz
		n.draw_set_transform(root + Vector2(4.0 * i, -2.0 * i), a2, Vector2(k, k))
		n.draw_texture(WING, WING_O, Color(tint.r * (0.8 if i == 1 else 1.0), tint.g * (0.75 if i == 1 else 1.0), tint.b * (0.8 if i == 1 else 1.0), alpha))
	n.draw_set_transform(Vector2.ZERO)

static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var stage: int = rig.stage
	if stage >= 5: tint = tint * EMPRESS
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * rig.hurt * 4.0
	var k: float = rig.k
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	# Its shadow on the ground (smaller and fainter the higher it flies).
	var lift: float = clampf((rig.rest_waist().y - rig.waist.y) / 500.0, 0.0, 1.0)
	n.draw_set_transform(Vector2(rig.waist.x + 30.0 * k, GROUND + 4.0), 0.0, Vector2(1.0, 0.16))
	n.draw_circle(Vector2.ZERO, 190.0 * k * (1.0 - 0.6 * lift), Color(0.12, 0.05, 0.04, 0.32 * (1.0 - lift)))
	n.draw_set_transform(Vector2.ZERO)
	if stage >= 5:
		Evolution.aura(n, rig.gem_point() + Vector2(40, -20) * k, 330.0 * k, Color(1.0, 0.4, 0.75), rig.clock, grow)
	var far := tint * FAR
	# Far side first: walking legs, foreleg; then the near legs, abdomen, wings, thorax, head, near foreleg.
	for pair in range(2): draw_leg(n, rig, pair, 1, far, shake)
	draw_arm(n, rig, 1, far, shake)
	Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.abdomen_xf(), ABDOMEN_GROWTHS, stage, "bone", tint * Color(1.0, 0.72, 0.84), grow)
	draw_part(n, rig.abdomen_xf(), ABDOMEN, ABDOMEN_O, tint, shake)
	for pair in range(2): draw_leg(n, rig, pair, 0, tint * Color(0.97, 0.9, 0.94), shake)
	draw_wings(n, rig, tint, shake)
	Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.thorax_xf(), THORAX_GROWTHS, stage, "bone", tint * Color(1.0, 0.72, 0.84), grow)
	draw_part(n, rig.thorax_xf(), THORAX, THORAX_O, tint, shake)
	# The gem: pulsing pink-gold, brighter while it is dazed; grey stone through its super attack.
	var gp: Vector2 = rig.gem_point() + shake
	var beat := 0.85 + 0.15 * sin(rig.clock * (5.0 + 5.0 * float(rig.dazed())))
	var open := 1.35 if rig.dazed() else 1.0
	n.draw_circle(gp, 26.0 * k * beat * open, Color(GEM_COL, 0.28 * (1.0 - rig.stone)))
	n.draw_circle(gp, 15.0 * k * beat, Color(GEM_COL, 0.95 * (1.0 - rig.stone)))
	n.draw_circle(gp + Vector2(-4, -5) * k, 5.5 * k, Color(1.0, 0.92, 0.96, 0.95 * (1.0 - rig.stone)))
	CombatArt.stone_core(n, gp, 16.0 * k, rig.stone)
	Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.head_xf(), HEAD_GROWTHS, stage, "bone", tint * Color(1.0, 0.72, 0.84), grow)
	draw_part(n, rig.head_xf(), HEAD, HEAD_O, tint, shake)
	# Antennae, and its eyes' dark spots turned to the ship (a glint as it rears up).
	var hx: Transform2D = rig.head_xf()
	for i in range(2):
		var root: Vector2 = hx * Vector2(-14 + 18 * i, -54) + shake
		var bend := Vector2(40 + 10 * i, -70 - 6 * i).rotated(sin(rig.clock * 2.0 + i) * 0.12) * k
		n.draw_polyline(PackedVector2Array([root, root + bend * 0.5 + Vector2(-6, -10) * k, root + bend]), Color(0.55, 0.3, 0.42, 0.9), 2.0)
	var look: Vector2 = (rig.ship - hx * Vector2(-10, -40)).normalized()
	for i in range(2):
		var e: Vector2 = hx * EYES[i] + shake
		n.draw_circle(e + look * 4.0 * k, (4.0 - 1.0 * i) * k, Color(0.25, 0.05, 0.18, 0.85))
		if rig.glint > 0.0: n.draw_circle(e + Vector2(-3, -4) * k, 5.0 * k * rig.glint, Color(1, 1, 1, rig.glint))
	draw_arm(n, rig, 0, tint * Color(1.0, 0.97, 0.98), shake)
	draw_marks(n, rig)

## The marks: the slash's lane, the strike's reticle and path, the pounce's zone, thorn spots, the
## dance's lanes; and the blades themselves.
static func draw_marks(n: Node2D, rig: RefCounted) -> void:
	var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
	var k: float = rig.k
	if rig.phase == "slash_tell":
		var y: float = rig.lane_y
		var x1: float = rig.tip(rig.arm).x - 10.0
		var locked: bool = rig.timer >= rig.slash_tell() - SLASH_LOCK
		var a := 0.16 + 0.14 * blink
		n.draw_rect(Rect2(rig.left_x, y - LANE_H * 0.5, x1 - rig.left_x, LANE_H), Color(RED, a))
		var ec := Color(1, 1, 1, 0.85) if locked else Color(RED, 0.8)
		n.draw_line(Vector2(rig.left_x, y - LANE_H * 0.5), Vector2(x1, y - LANE_H * 0.5), ec, 2.0)
		n.draw_line(Vector2(rig.left_x, y + LANE_H * 0.5), Vector2(x1, y + LANE_H * 0.5), ec, 2.0)
		for i in range(5):
			var cx: float = x1 - 120.0 - i * 190.0
			n.draw_polyline(PackedVector2Array([Vector2(cx + 10, y - 12), Vector2(cx, y), Vector2(cx + 10, y + 12)]), Color(1, 1, 1, 0.7), 2.5)
	for b in rig.blades:
		draw_blade(n, b.p, Vector2.LEFT, float(b.half))
	if rig.phase in ["strike_tell", "strike", "stuck"]:
		var p: Vector2 = rig.aim
		var locked2: bool = rig.phase != "strike_tell" or rig.timer >= rig.strike_tell() - STRIKE_LOCK
		var col := Color(1, 1, 1, 0.9) if locked2 else Color(RED, 0.9)
		n.draw_arc(p, STRIKE_R * (0.9 + 0.1 * blink), 0, TAU, 32, col, 3.0)
		n.draw_circle(p, STRIKE_R, Color(RED, 0.12 + 0.1 * blink))
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var d := Vector2.from_angle(a)
			n.draw_line(p + d * (STRIKE_R + 6.0), p + d * (STRIKE_R + 22.0), col, 2.5)
		if rig.phase == "strike_tell":
			# Its path, dashed, from its shoulder.
			var s: Vector2 = rig.shoulder(0)
			var dl := s.distance_to(p)
			var dir := (p - s).normalized()
			var t := 30.0
			while t < dl - STRIKE_R:
				n.draw_line(s + dir * t, s + dir * minf(t + 14.0, dl - STRIKE_R), Color(RED, 0.75), 3.0)
				t += 26.0
	if rig.phase in ["leap", "aim", "drop"]:
		var z: Vector2 = rig.zone
		var lock3: bool = rig.phase == "drop" or (rig.phase == "aim" and rig.timer >= POUNCE_AIM * rig.pace() - POUNCE_LOCK)
		var c3 := Color(1, 1, 1, 0.9) if lock3 else Color(RED, 0.85)
		n.draw_circle(z, POUNCE_R, Color(RED, 0.12 + 0.1 * blink))
		n.draw_arc(z, POUNCE_R, 0, TAU, 48, c3, 3.0)
		n.draw_arc(z, POUNCE_R * 0.55, 0, TAU, 32, Color(c3, 0.5), 2.0)
		# Crossed scythe marks in the middle.
		for s2 in [-1.0, 1.0]:
			n.draw_line(z + Vector2(-40, -40 * s2), z + Vector2(40, 40 * s2), c3, 3.0)
	if rig.impact > 0.0:
		var u: float = 1.0 - rig.impact / 0.2
		n.draw_arc(rig.zone, POUNCE_R * (0.6 + 0.6 * u), 0, TAU, 48, Color(1, 0.85, 0.9, 1.0 - u), 5.0)
	for m in rig.thorn_aim:
		draw_spot(n, m, rig.clock, rig.timer >= THORN_TELL * rig.pace() - THORN_LOCK)
	for mk in rig.marks:
		draw_spot(n, mk.p, rig.clock, true)
	for lane in rig.dance:
		draw_dance_lane(n, lane, rig.clock)

static func draw_spot(n: Node2D, p: Vector2, clock: float, locked: bool) -> void:
	var blink := 0.5 + 0.5 * sin(clock * 20.0)
	var col := Color(1, 1, 1, 0.85) if locked else Color(RED, 0.85)
	n.draw_circle(p, 46.0, Color(RED, 0.1 + 0.08 * blink))
	n.draw_arc(p, 40.0 + 6.0 * blink, 0, TAU, 28, col, 2.5)
	n.draw_line(p + Vector2(-56, 0), p + Vector2(-34, 0), col, 2.0)
	n.draw_line(p + Vector2(34, 0), p + Vector2(56, 0), col, 2.0)

## A crescent blade (`dir` its travel), `half` tall either side: a white-hot edge, rose behind.
static func draw_blade(n: Node2D, p: Vector2, dir: Vector2, half: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(13):
		var u := -1.0 + i / 6.0
		var bow := (1.0 - u * u)
		outer.append(p + side * u * half + dir * bow * 28.0)
		inner.append(p + side * u * half * 0.92 + dir * bow * 12.0)
	var poly := outer.duplicate()
	for i in range(inner.size() - 1, -1, -1): poly.append(inner[i])
	n.draw_colored_polygon(poly, Color(1.0, 0.45, 0.7, 0.85))
	n.draw_polyline(outer, Color(1.0, 0.97, 0.99), 3.0)
	# Streaks of light behind it.
	for i in range(5):
		var u := -0.8 + i * 0.4
		var from := p + side * u * half * 0.8 + dir * (1.0 - u * u) * 10.0
		n.draw_line(from, from - dir * (70.0 + 30.0 * (1.0 - absf(u))), Color(1.0, 0.7, 0.85, 0.3), 2.0)

static func draw_dance_lane(n: Node2D, lane: Dictionary, clock: float) -> void:
	var a: Vector2 = lane.a
	var d: Vector2 = lane.d
	var nn: Vector2 = lane.n
	var h: float = lane.half
	var L: float = lane.len
	var t: float = lane.t
	var s := dance_blade(lane)
	if lane.safe:
		# The clear lane: mint edges while the others are marked.
		var fade := clampf((DANCE_TELL + 0.6 - t) / 0.3, 0.0, 1.0) * clampf(t / 0.2, 0.0, 1.0)
		for sgn in [1.0, -1.0]:
			n.draw_line(a + nn * (h - 4.0) * sgn, a + d * L + nn * (h - 4.0) * sgn, Color(0.5, 1.0, 0.75, 0.8 * fade), 3.0)
		return
	if s < float(L):
		# The band, until the blade has passed: it fills from the far end as the tell runs.
		var blink := 0.5 + 0.5 * sin(clock * 20.0)
		var from := maxf(0.0, s)
		var q := PackedVector2Array([a + d * from + nn * (h - 4.0), a + d * L + nn * (h - 4.0), a + d * L - nn * (h - 4.0), a + d * from - nn * (h - 4.0)])
		n.draw_colored_polygon(q, Color(RED, 0.12 + 0.08 * blink + 0.1 * clampf(t / DANCE_TELL, 0.0, 1.0)))
		var locked := t >= DANCE_TELL - 0.3
		var ec := Color(1, 1, 1, 0.75) if locked else Color(RED, 0.75)
		n.draw_line(q[0], q[1], ec, 2.0)
		n.draw_line(q[3], q[2], ec, 2.0)
		if t < DANCE_TELL:
			# Chevrons along it, pointing the way its blade will come.
			var j := 90.0
			while j < L - 60.0:
				var c := a + d * j
				n.draw_polyline(PackedVector2Array([c - d * 12.0 + nn * 14.0, c, c - d * 12.0 - nn * 14.0]), Color(1, 1, 1, 0.55), 2.5)
				j += 320.0
	if s > -60.0 and s < float(L) + 60.0:
		draw_blade(n, a + d * s, d, h - 6.0)

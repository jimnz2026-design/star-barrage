extends RefCounted
## Coil Regent, the Hollow Moon boss: a robot cobra. It is painted solid in parts — an armoured
## head with a visor slit, steel fangs and a hinged jaw, and a body of overlapping gunmetal armour
## modules (cobra-plate.png) laid along a live spine over dark ringed machinery (cobra-spine.png).
## The neck modules grow into a mechanical hood when it flares. The whole cobra can slither, rear,
## strike and sweep its laser breath.
## Positions are boss-local (the boss position is the centre of the old sprite).
##
## Entrance (like a cobra): its head leads and the body follows exactly in its track — it slides
## in along the floor from the right, circles round on the spot laying down its coil, then climbs
## up out of the coil into its tall stance; the hood flares and it hisses before the fight.
## Attack cycle: idle (slither, tongue flicks) → one of
##   strike: it coils back with a red eye while marking the ship, then lunges and bites;
##   volley: its tail rattles and the cyan seams light up, then scales fire from the coils;
##   (after the breath it is winded for a moment: head low and close, taking double damage);
##   breath (special): the head dives to the bottom of the screen and charges, then a laser
##     breath sweeps from the bottom of the screen to the top. The beam sputters out twice
##     (telegraphed by a flicker) — fly through it during a sputter.
const D = preload("res://scripts/coil_data.gd")
const Evolution = preload("res://scripts/evolution.gd")
## Evolution growths on the head, in head source pixels: [x, y, angle_deg, size, from_stage,
## piece, flip]. Gold fins at the back of the skull from sector 2, a crest of horns from sector 3,
## and the Coil Emperor's crown in sector 5 (its three crown horns fire crown lightning).
const HEAD_GROWTHS := [
	[574, 182, 345, 0.7, 2, "spike"], [560, 150, 320, 0.6, 2, "spike"],
	[505, 140, 285, 0.95, 3, "horn"],
	[440, 148, 280, 1.05, 4, "horn"], [540, 136, 300, 0.6, 4, "spike"],
	[380, 170, 272, 1.35, 5, "horn"], [470, 142, 282, 1.5, 5, "horn"], [300, 196, 262, 0.55, 5, "spike"],
]
const SPINE = preload("res://assets/cobra-spine.png")
const PLATE = preload("res://assets/cobra-plate.png")
const HEAD = preload("res://assets/cobra-head.png")
const JAW = preload("res://assets/cobra-jaw.png")
const S := 0.4466
## The head (and jaw) are drawn larger than in the original sprite, for a big menacing head.
const HEAD_SCALE := 1.6
const HS := S*HEAD_SCALE
const IK_NODES := 60
const HEAD_HITS := [[Vector2(280, 235), 24.0], [Vector2(345, 225), 30.0], [Vector2(425, 222), 32.0]]
const WEAK_SRC := Vector2(360, 222)
const TONGUE := Color("8f9a9c")
const LED := Color(1.0, 0.3, 0.25)
const BEAM_CORE := Color(0.85, 1.0, 0.97)
const BEAM_GLOW := Color(0.35, 0.95, 0.9)
const BEAM_RANGE := 1700.0
const BEAM_HALF := 22.0
## Body tint (the painted metal is used as is).
const SKIN := Color(1, 1, 1)

var stage := 1
var clock := 0.0
var phase := "idle"
var timer := 2.5
var attack_index := 0
var fraction_left := 1.0
var events: Array[String] = []
var pts := PackedVector2Array()
var rest_angles: Array[float] = []
var lunge := Vector2.ZERO
var ik_weight := 0.0
var goal := Vector2.ZERO
var coil_goal := Vector2.ZERO
var target := Vector2.ZERO
var gape := 0.1
var rage := 0.0
var rattle := 0.0
var seam := 0.0
var tongue := 0.0
var tongue_timer := 1.5
var hurt := 0.0
var charge := 0.0
var sweep := 0.0
var beam_on := false
var beam_warn := false
var mesh := ArrayMesh.new()
## Entrance timeline (seconds since it appeared) and the cobra hood flare (0..1).
var enter_t := 0.0
## Breath aim: the neck bends (the head never twists on it) so the mouth points along
## `aim_angle`; `aim_weight` blends that constraint in.
var aim_angle := PI
var aim_weight := 0.0
const AIM_NODES := 7
const AIM_LOW := PI-1.35
const AIM_HIGH := PI+0.72
var hood := 0.0
## Power: its seams and visor light up as it boots at the end of its entrance.
var power := 0.25
## Entrance: the head travels along `enter_path` (an approach along the floor, then the rest
## pose traced from the tail tip to the head) and every node trails it by k × SEG.
const APPROACH := [Vector2(820, 196), Vector2(430, 198), Vector2(80, 200), Vector2(-150, 205)]
const HISS_TIME := 0.9
## Upper bound on the whole entrance (it actually takes about 5.5 s).
const ENTER_TIME := 5.8
var enter_path := PackedVector2Array()
var enter_len := PackedFloat32Array()
var head_d := 0.0
var hiss_t := 0.0
## 1 = head facing left (normal), −1 = mirrored while it travels to the right.
var flip := 1.0

func _init() -> void:
	for k in range(D.POSE.size()-1):
		rest_angles.append((D.POSE[k+1]-D.POSE[k]).angle())
	pts.resize(D.POSE.size())
	for k in range(D.POSE.size()): pts[k] = D.POSE[k]
	for p in APPROACH: enter_path.append(p)
	for k in range(D.POSE.size()-1, -1, -1): enter_path.append(D.POSE[k])
	enter_len.append(0.0)
	for i in range(1, enter_path.size()):
		enter_len.append(enter_len[i-1]+enter_path[i].distance_to(enter_path[i-1]))

func configure(value: int) -> void:
	stage = clampi(value, 1, 5)
	phase = "enter"
	enter_t = 0.0
	timer = 1.2

## Point `d` pixels along the entrance track (before the start it continues off to the right).
func path_point(d: float) -> Vector2:
	if d <= 0.0:
		return enter_path[0]+(enter_path[0]-enter_path[1]).normalized()*(-d)
	var total: float = enter_len[enter_len.size()-1]
	if d >= total: return enter_path[enter_path.size()-1]
	var lo := 0
	var hi := enter_len.size()-1
	while hi-lo > 1:
		var mid := (lo+hi)/2
		if enter_len[mid] <= d: lo = mid
		else: hi = mid
	var t: float = (d-enter_len[lo])/maxf(0.001, enter_len[hi]-enter_len[lo])
	return enter_path[lo].lerp(enter_path[hi], t)

func track_length() -> float:
	return enter_len[enter_len.size()-1]

## Head speed along the track: quick along the floor, steady while circling into the coil,
## slowing as it climbs up out of it.
func enter_speed(d: float) -> float:
	var approach: float = enter_len[APPROACH.size()]
	var climb := 66.0*D.SEG
	var left := track_length()-d
	if d < approach: return 760.0
	if left > climb: return 520.0
	return 110.0+300.0*clampf(left/climb, 0.0, 1.0)

## Body width along the spine: a sturdier lower neck and, behind the head, the hood.
func width(k: int) -> float:
	var neck := 1.0+0.22*smoothstep(12.0, 50.0, k)*(1.0-smoothstep(64.0, 82.0, k))
	return neck*(1.0+hood*0.85*exp(-pow((k-11.0)/6.5, 2.0)))

func frantic() -> bool:
	return fraction_left < 0.3

func pace() -> float:
	return 0.75 if frantic() else 1.0

func idle_time() -> float:
	# Rests between attacks are 15% shorter than they were (harder, shorter fights).
	return maxf(1.4, 2.3-0.18*(stage-1))*pace()*0.85

func sweep_time() -> float:
	return (2.3 if frantic() else 2.6)

func gap_time() -> float:
	return 0.34 if frantic() else 0.44

func volley_count() -> int:
	return 2+stage

## Attack order. The laser breath comes every fourth attack, every third from sector 4.
func next_attack() -> String:
	var order: Array = ["strike", "volley", "strike", "breath"] if stage < 4 else ["strike", "breath", "volley"]
	# The Coil Emperor adds crown lightning.
	if stage >= 5: order = ["strike", "crown", "breath", "volley"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func root() -> Vector2:
	return D.POSE[IK_NODES]+lunge

func reach() -> float:
	return IK_NODES*D.SEG

## --- head geometry ---------------------------------------------------------------------------
## When the head turns to travel right (circling into its coil) the head sprite is mirrored,
## not spun upside down, like a snake seen from the side.
func head_angle() -> float:
	return (pts[1]-pts[0]).angle()-flip*D.REST_NECK_ANGLE

func mirrored(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y*flip)

func head_point(q: Vector2) -> Vector2:
	return pts[1]+mirrored(q-D.NECK_SRC).rotated(head_angle())*HS

func jaw_angle() -> float:
	# The sprite's jaw is already a little open; gape 0.35 is that rest pose.
	return -(gape-0.35)*0.75

func jaw_point(q: Vector2) -> Vector2:
	return head_point(D.HINGE_SRC)+mirrored((q-D.HINGE_SRC).rotated(jaw_angle())).rotated(head_angle())*HS

func weak_point() -> Vector2:
	return head_point(WEAK_SRC)

func weak_radius() -> float:
	return 62.0

func mouth() -> Vector2:
	return (head_point(D.MOUTH_SRC)+jaw_point(Vector2(300, 300)))*0.5

func facing() -> Vector2:
	return (head_point(D.MOUTH_SRC)-head_point(D.NECK_SRC)).normalized()

## --- behaviour --------------------------------------------------------------------------------
func step(delta: float, fraction: float, ship: Vector2, arrived: bool) -> void:
	clock += delta
	fraction_left = fraction
	events.clear()
	hurt = maxf(0.0, hurt-delta*3.0)
	tongue_timer -= delta
	if tongue_timer <= 0.0 and phase == "idle":
		tongue = 1.0
		tongue_timer = 1.6+fposmod(clock*0.73, 1.4)
	tongue = maxf(0.0, tongue-delta*2.6)
	if arrived: timer -= delta
	beam_on = false
	beam_warn = false
	var head_rest: Vector2 = D.POSE[0]
	match phase:
		"enter":
			enter_t += delta
			ik_weight = 0.0
			if head_d < track_length():
				head_d = minf(track_length(), head_d+enter_speed(head_d)*delta)
				gape = move_toward(gape, 0.18, delta*2.0)
				hood = move_toward(hood, 0.0, delta*2.0)
				# It tastes the air as it comes.
				if fposmod(enter_t, 1.1) < delta and tongue <= 0.0: tongue = 1.0
			else:
				# Up in its stance: hood flares, jaws gape, a red glare and a flicking tongue.
				hiss_t += delta
				power = move_toward(power, 1.0, delta*2.5)
				if hiss_t - delta <= 0.0: events.append("boot")
				hood = move_toward(hood, 1.0, delta*4.0)
				gape = move_toward(gape, 0.95, delta*5.0)
				rage = move_toward(rage, 1.0, delta*5.0)
				if hiss_t > 0.3 and tongue <= 0.0: tongue = 1.0
				if hiss_t >= HISS_TIME:
					phase = "idle"
					timer = 1.0
		"idle":
			ease_to(delta, 0.0, 0.14, 0.0, 0.0)
			lunge = lunge.move_toward(Vector2.ZERO, delta*260.0)
			if timer <= 0.0:
				match next_attack():
					"strike":
						phase = "coil"
						timer = 0.8*pace()
						coil_goal = head_rest+Vector2(60, 30)
						goal = pts[0]
					"volley":
						phase = "rattle"
						timer = 0.9*pace()
					"breath":
						phase = "dive"
						timer = 1.15*pace()
						goal = pts[0]
					"crown":
						phase = "crown"
						timer = 1.0*pace()
		"coil":
			# Rears back, eye flaring red, while it marks the ship (the mark locks just before).
			# Draws its head back along its neck, staring the ship down (the head tracks it).
			if timer > 0.2: target = ship
			goal = goal.lerp(coil_goal+Vector2(sin(clock*30.0), cos(clock*26.0))*2.0, minf(1.0, delta*6.0))
			lunge = lunge.move_toward(Vector2(30, 0), delta*120.0)
			ease_to(delta, 1.0, 0.45, 1.0, 0.0)
			aim_angle = (target-goal).angle()
			aim_weight = move_toward(aim_weight, 1.0, delta*4.0)
			if timer <= 0.0:
				phase = "strike"
				timer = 0.4
		"strike":
			var t := 1.0-clampf(timer/0.4, 0.0, 1.0)
			var needed := maxf(0.0, (root()-target).length()-reach()*0.95)
			lunge = lunge.move_toward(Vector2(-minf(320.0, needed+60.0), 0), delta*1400.0)
			goal = coil_goal.lerp(target, smoothstep(0.0, 1.0, t))
			ik_weight = 1.0
			aim_angle = (target-coil_goal).angle()
			aim_weight = 1.0
			gape = move_toward(gape, 1.15, delta*8.0)
			if timer <= 0.0:
				phase = "bite"
				timer = 0.12
		"bite":
			gape = move_toward(gape, -0.1, delta*14.0)
			if timer <= 0.0:
				events.append("snap")
				phase = "recover"
				timer = 0.85*pace()
		"rattle":
			# The tail buzzes and light races up the cyan seams, then scales burst from the coils.
			rattle = move_toward(rattle, 1.0, delta*4.0)
			seam = move_toward(seam, 1.0, delta*2.0)
			ease_to(delta, 0.0, 0.4, 0.5, 0.0)
			if timer <= 0.0:
				events.append("volley")
				phase = "recover"
				timer = 0.6*pace()
		"dive":
			# Like a spitting cobra: it rears back tall with its hood spread, then tips its head
			# down to aim at the ground ahead while the breath builds in its throat.
			var t := 1.0-clampf(timer/(1.15*pace()), 0.0, 1.0)
			# First it rears back, then lowers its head forward along its neck to take aim.
			var rear: Vector2 = head_rest+Vector2(30, 4)
			var aim_spot: Vector2 = breath_head(0.0)
			goal = goal.lerp(rear.lerp(aim_spot, smoothstep(0.35, 0.95, t))+Vector2(sin(clock*23.0), 0)*2.0*t, minf(1.0, delta*6.0))
			ease_to(delta, 1.0, 0.25+0.85*smoothstep(0.4, 1.0, t), 1.0, 1.0)
			hood = move_toward(hood, 1.0, delta*4.0)
			aim_angle = AIM_LOW
			aim_weight = smoothstep(0.3, 0.9, t)
			charge = move_toward(charge, 1.0, delta/maxf(0.2, 1.15*pace()))
			if timer <= 0.0:
				phase = "breath"
				timer = sweep_time()
				sweep = 0.0
				events.append("breath")
		"breath":
			# The beam sweeps from the bottom of the screen to the top, sputtering twice.
			sweep = 1.0-clampf(timer/sweep_time(), 0.0, 1.0)
			# The head jolts forward as it spits, then tracks upward, pivoting at the neck.
			# The whole neck lifts and arches back as the beam climbs, with a jolt on each spit.
			var kick := exp(-sweep*sweep_time()*6.0)
			goal = breath_head(sweep)+Vector2(-14.0*kick, 0)+Vector2(sin(clock*31.0), cos(clock*27.0))*1.5
			ik_weight = 1.0
			hood = 1.0
			aim_angle = lerpf(AIM_LOW, AIM_HIGH, sweep)
			aim_weight = 1.0
			gape = 1.25+0.05*sin(clock*40.0)
			charge = 1.0
			var gap := gap_time()/sweep_time()
			var off := false
			var warn := false
			for g in [0.34, 0.68]:
				if sweep >= g and sweep < g+gap: off = true
				if sweep >= g-0.12 and sweep < g: warn = true
			beam_on = not off
			beam_warn = warn
			if timer <= 0.0:
				phase = "winded"
				timer = 1.8
		"winded":
			# Spent after the breath: the head sags low and close, jaws slack. Shots do double.
			goal = goal.lerp(head_rest+Vector2(-80, 95)+Vector2(0, sin(clock*3.0)*6.0), minf(1.0, delta*3.0))
			ease_to(delta, 1.0, 0.6, 0.0, 0.0)
			aim_angle = PI-0.55
			aim_weight = move_toward(aim_weight, 0.8, delta*3.0)
			charge = move_toward(charge, 0.0, delta*2.0)
			if timer <= 0.0:
				phase = "recover"
				timer = 0.7*pace()
		"crown":
			# Rears up with its hood spread while its crown horns charge, then lightning leaps from
			# each horn at the ship.
			ease_to(delta, 0.0, 0.3, 1.0, 0.0)
			hood = move_toward(hood, 1.0, delta*3.0)
			if timer <= 0.0:
				events.append("crown")
				phase = "recover"
				timer = 0.7*pace()
		"recover":
			# Glide the head back into its stance before letting go of the neck.
			goal = goal.lerp(head_rest, minf(1.0, delta*4.0))
			gape = move_toward(gape, 0.14, delta*4.0)
			rage = move_toward(rage, 0.0, delta*1.5)
			if goal.distance_to(head_rest) < 25.0: ik_weight = move_toward(ik_weight, 0.0, delta*1.6)
			lunge = lunge.move_toward(Vector2.ZERO, delta*420.0)
			charge = move_toward(charge, 0.0, delta*3.0)
			if timer <= 0.0:
				phase = "idle"
				timer = idle_time()
	if phase != "enter": power = 1.0
	if phase not in ["coil", "strike", "bite", "dive", "breath", "winded"]:
		aim_weight = move_toward(aim_weight, 0.0, delta*2.0)
	if phase not in ["enter", "dive", "breath", "crown"]:
		# A cobra keeps its hood half spread; it widens when it gets angry.
		hood = move_toward(hood, 0.45+0.4*rage, delta*2.0)
	rattle = move_toward(rattle, 1.0 if phase == "rattle" else 0.0, delta*3.0)
	seam = move_toward(seam, 1.0 if phase == "rattle" else 0.0, delta*1.5)
	build_spine()

## Blend the IK weight, jaw, rage and nothing else toward targets.
func ease_to(delta: float, weight: float, jaw: float, angry: float, _unused: float) -> void:
	ik_weight = move_toward(ik_weight, weight, delta*3.0)
	gape = move_toward(gape, jaw, delta*4.0)
	rage = move_toward(rage, angry, delta*(4.0 if angry > rage else 1.5))

## Where the head sits while spitting: low and forward when aiming at the ground, lifted and
## drawn back when aiming high (like a cobra rearing as it tracks upward).
func breath_head(t: float) -> Vector2:
	return (D.POSE[0]+Vector2(-90, 62)).lerp(D.POSE[0]+Vector2(-25, 2), t)

func hit() -> void:
	hurt = 1.0

## Spine: the rest pose bent by a travelling slither wave (stronger toward the tail, plus a tail
## rattle), built outward from an anchor node; the neck is then pulled toward `goal` by IK.
func build_spine() -> void:
	var n: int = D.NODES.size()
	var wave := PackedFloat32Array()
	wave.resize(n-1)
	for k in range(n-1):
		var along := float(k)/n
		# The raised neck sways; the coil on the ground barely stirs; the tail tip twitches.
		var sway := sin(clock*2.1-k*0.13)*(0.03*(1.0-smoothstep(0.35, 0.5, along))+0.006+0.15*smoothstep(0.9, 1.0, along))
		sway += sin(clock*38.0-k*0.6)*0.22*rattle*smoothstep(0.75, 1.0, along)
		sway += sin(clock*1.3+k*0.05)*0.02
		wave[k] = rest_angles[k]+sway
	var anchor: Vector2 = D.POSE[IK_NODES]+lunge+Vector2(0, sin(clock*1.3)*4.0)
	if phase == "enter":
		# Follow the leader: every node sits on the head's track, k segments behind it, with a
		# small ripple while it is moving.
		var moving := 1.0-smoothstep(track_length()-300.0, track_length(), head_d)
		for k in range(n):
			var d := head_d-k*D.SEG
			var p := path_point(d)
			var along := (path_point(d-3.0)-path_point(d+3.0)).normalized()
			pts[k] = p+along.orthogonal()*sin(d*0.06-clock*9.0)*3.5*moving
		# While it climbs up out of the coil, the front of the neck bends forward so the head
		# comes up looking ahead (left) instead of pointing at the sky.
		var total := track_length()
		var climb := smoothstep(total-66.0*D.SEG, total-52.0*D.SEG, head_d)*(1.0-smoothstep(total-24.0*D.SEG, total-2.0*D.SEG, head_d))
		if climb > 0.001:
			const BEND := 16
			for j in range(BEND-1, -1, -1):
				var dir := (pts[j]-pts[j+1]).normalized()
				var w := climb*(1.0-float(j)/BEND)
				pts[j] = pts[j+1]+Vector2.from_angle(lerp_angle(dir.angle(), PI-0.15, w))*D.SEG
		update_flip()
		return
	pts[IK_NODES] = anchor
	for k in range(IK_NODES, n-1):
		pts[k+1] = pts[k]+Vector2.from_angle(wave[k])*D.SEG
	for k in range(IK_NODES-1, -1, -1):
		pts[k] = pts[k+1]-Vector2.from_angle(wave[k])*D.SEG
	if ik_weight > 0.001:
		var chain := PackedVector2Array()
		chain.resize(IK_NODES+1)
		for k in range(IK_NODES+1): chain[k] = pts[k]
		var aim: Vector2 = goal
		# Never raise the head into the HUD at the top of the screen.
		aim.y = maxf(aim.y, D.POSE[0].y-4.0)
		var first := 0
		if aim_weight > 0.001:
			# Hold the head section straight along the body direction that points the mouth at
			# `aim_angle`; the rest of the neck bends to carry it there.
			var body_dir := aim_angle-(D.MOUTH_SRC-D.NECK_SRC).angle()+D.REST_NECK_ANGLE
			var natural := (chain[1]-chain[0]).angle()
			var dir := Vector2.from_angle(lerp_angle(natural, body_dir, aim_weight))
			for j in range(AIM_NODES+1): chain[j] = aim+dir*j*D.SEG
			first = AIM_NODES
			aim = chain[AIM_NODES]
		var span := (IK_NODES-first)*D.SEG*0.98
		if (aim-anchor).length() > span:
			var shift := anchor+(aim-anchor).normalized()*span-aim
			for j in range(first+1): chain[j] += shift
			aim = chain[first]
		for it in range(5):
			chain[first] = aim
			for k in range(first+1, IK_NODES+1):
				chain[k] = chain[k-1]+(chain[k]-chain[k-1]).normalized()*D.SEG
			chain[IK_NODES] = anchor
			for k in range(IK_NODES-1, first-1, -1):
				chain[k] = chain[k+1]+(chain[k]-chain[k+1]).normalized()*D.SEG
		if first > 0:
			# Re-seat the straight head section on the solved neck.
			for j in range(first): chain[j] = chain[first]+(chain[j]-(aim))
		for k in range(IK_NODES+1):
			pts[k] = pts[k].lerp(chain[k], ik_weight)
	update_flip()

func update_flip() -> void:
	var dx: float = (pts[1]-pts[0]).normalized().x
	if flip > 0.0 and dx < -0.3: flip = -1.0
	elif flip < 0.0 and dx > 0.3: flip = 1.0

## --- collisions -------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	for k in range(0, D.NODES.size(), 2):
		if p.distance_to(pts[k]) < D.HALF[k]*0.72*width(k)+pad: return true
	for h in HEAD_HITS:
		if p.distance_to(head_point(h[0])) < h[1]*HEAD_SCALE+pad: return true
	return p.distance_to(jaw_point(Vector2(330, 300))) < 20.0*HEAD_SCALE+pad

func weak_hit(from: Vector2, to: Vector2) -> bool:
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

func beam_hit(p: Vector2) -> bool:
	if not beam_on: return false
	var a := mouth()
	var b := a+facing()*BEAM_RANGE
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < BEAM_HALF

## Boss-local points along the coils where the volley scales burst out.
func volley_points() -> Array:
	var result: Array = []
	var count := volley_count()
	for i in range(count):
		result.append(pts[int(lerpf(18.0, 140.0, float(i)/maxf(1, count-1)))])
	return result

## --- drawing ----------------------------------------------------------------------------------
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	# Its armour takes on a gold sheen sector by sector.
	var tint := Color(1.6, 1.6, 1.6) if flash > 0 else SKIN.lerp(Color(1.18, 1.0, 0.7), Evolution.level(rig.stage) * 0.8)
	# Dark ringed machinery along the spine, then the armour modules from the tail forward so
	# each one overlaps the next.
	rig.update_mesh(tint)
	n.draw_mesh(rig.mesh, SPINE)
	var stage: int = rig.stage
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	if stage >= 5:
		Evolution.aura(n, rig.head_point(D.EYE_SRC) + Vector2(60, 120), 300.0, Color(1.0, 0.78, 0.3), rig.clock, grow)
	draw_hood(n, rig, tint)
	draw_blades(n, rig, stage, grow)
	draw_plates(n, rig, tint)
	draw_gullet(n, rig)
	var shake: Vector2 = Vector2(sin(rig.clock*57.0), cos(rig.clock*49.0))*rig.hurt*3.0
	var s: float = HS/0.5
	n.draw_set_transform(rig.head_point(D.HINGE_SRC)+shake, rig.head_angle()+rig.flip*rig.jaw_angle(), Vector2(s, s*rig.flip))
	n.draw_texture(JAW, (D.PIECE_ORIGIN-D.HINGE_SRC)*0.5, tint)
	n.draw_set_transform(Vector2.ZERO)
	draw_tongue(n, rig)
	var crown_tint := Color(1, 1, 1).lerp(Color(2.0, 1.8, 1.2), crown_glow(rig))
	Evolution.draw_growths(n, Transform2D(0.0, shake) * head_frame(rig), HEAD_GROWTHS, stage, "gold", crown_tint, grow)
	n.draw_set_transform(rig.pts[1]+shake, rig.head_angle(), Vector2(s, s*rig.flip))
	n.draw_texture(HEAD, (D.PIECE_ORIGIN-D.NECK_SRC)*0.5, tint)
	n.draw_set_transform(Vector2.ZERO)
	draw_eye(n, rig)
	var tail: Vector2 = rig.pts[rig.pts.size()-1]
	var blink: float = 0.5+0.5*sin(rig.clock*(4.0+20.0*rig.rattle))
	n.draw_circle(tail, 7.0, Color(BEAM_GLOW, 0.25*rig.power*blink))
	n.draw_circle(tail, 3.0, Color(BEAM_CORE, 0.9*rig.power*blink))
	draw_breath(n, rig)
	if rig.phase == "coil":
		# Strike warning: a reticle on the locked spot.
		var t: Vector2 = rig.target
		var beat: float = 0.5+0.5*sin(rig.clock*20.0)
		n.draw_arc(t, 26.0+6.0*beat, 0, TAU, 24, Color(1.0, 0.3, 0.25, 0.8), 2.5)
		n.draw_line(t+Vector2(-36, 0), t+Vector2(-18, 0), Color(1, 0.3, 0.25, 0.8), 2)
		n.draw_line(t+Vector2(18, 0), t+Vector2(36, 0), Color(1, 0.3, 0.25, 0.8), 2)

## Head source pixels → boss-local (mirrored with the head).
static func head_frame(rig: RefCounted) -> Transform2D:
	return Transform2D(rig.head_angle(), Vector2(HS, HS * rig.flip), 0.0, rig.pts[1]) * Transform2D(0.0, -D.NECK_SRC)

## Crown charge 0..1 while crown lightning builds.
static func crown_glow(rig: RefCounted) -> float:
	return 1.0 - clampf(rig.timer / (1.0 * rig.pace()), 0.0, 1.0) if rig.phase == "crown" else 0.0

## Where crown lightning leaps from (boss-local): the tips of the crown horns.
static func crown_points(rig: RefCounted) -> Array:
	var out := []
	for tip in Evolution.tips(HEAD_GROWTHS, rig.stage, head_frame(rig), 88.0, "horn"):
		out.append(tip[0])
	return out

## Gold dorsal blades along the armour, more of them every sector.
static func draw_blades(n: Node2D, rig: RefCounted, stage: int, grow: float) -> void:
	if stage < 2: return
	var pts: PackedVector2Array = rig.pts
	var count: int = pts.size()
	var every: int = [0, 12, 8, 4, 2][stage - 1]
	var limit: int = [0, 60, 100, 130, 150][stage - 1]
	var size: float = [0.0, 0.85, 0.95, 1.05, 1.25][stage - 1]
	var k := 4
	while k < mini(limit, count - 2):
		var tng: Vector2 = (pts[k + 1] - pts[k - 1]).normalized()
		var out: Vector2 = tng.orthogonal()
		var h: float = D.HALF[k] * 0.8 * rig.width(k)
		var taper: float = 1.0 - float(k) / count * 0.6
		var newest: bool = stage >= 5 and (k / 2) % 2 == 1
		Evolution.piece(n, Transform2D.IDENTITY, Evolution.SPIKE["gold"], pts[k] + out * h * 0.55, out.angle() + 0.35, size * taper * (grow if newest else 1.0), Color(0.9, 0.9, 0.9))
		k += every

## The hood: steel ribs fan out from the neck (wide behind it, a short frill at the throat) with
## metal panels between them, spreading as the hood flares; a glowing marking shows when it is
## fully spread.
static func draw_hood(n: Node2D, rig: RefCounted, tint: Color) -> void:
	var spread: float = rig.hood
	if spread < 0.05: return
	var pts: PackedVector2Array = rig.pts
	for sgn in [-1.0, 1.0]:
		var bases := PackedVector2Array()
		var tips := PackedVector2Array()
		for k in range(2, 27, 3):
			var tng: Vector2 = (pts[k+1]-pts[k-1]).normalized()
			var out: Vector2 = tng.orthogonal()*sgn
			var f := exp(-pow((k-12.0)/7.5, 2.0))
			var edge: float = D.HALF[k]*0.8*rig.width(k)
			bases.append(pts[k]+out*edge*0.6)
			var reach_out: float = 88.0 if sgn > 0.0 else 30.0
			tips.append(pts[k]+out*(edge+(8.0+reach_out*f)*spread)+tng*(10.0*f*spread))
		for i in range(tips.size()-1):
			# Triangles, so a membrane folded by the neck's curve still fills.
			tri(n, bases[i], bases[i+1], tips[i+1], Color(0.2, 0.24, 0.27))
			tri(n, bases[i], tips[i+1], tips[i], Color(0.2, 0.24, 0.27))
			var a0: Vector2 = bases[i].lerp(tips[i], 0.4)
			var a1: Vector2 = bases[i+1].lerp(tips[i+1], 0.4)
			var b0: Vector2 = tips[i].lerp(bases[i], 0.12)
			var b1: Vector2 = tips[i+1].lerp(bases[i+1], 0.12)
			tri(n, a0, a1, b1, Color(0.34, 0.4, 0.42))
			tri(n, a0, b1, b0, Color(0.34, 0.4, 0.42))
		n.draw_polyline(tips, Color(BEAM_GLOW, 0.55*rig.power), 2.0)
		for i in range(tips.size()):
			var b: Vector2 = bases[i]
			var t: Vector2 = tips[i]
			var side: Vector2 = (t-b).normalized().orthogonal()*3.5
			n.draw_colored_polygon(PackedVector2Array([b+side, t, b-side]), Color(0.03, 0.04, 0.06))
			n.draw_line(b, t, Color(0.78*tint.r, 0.62*tint.g, 0.34*tint.b), 2.0)
		if spread > 0.6 and sgn > 0.0:
			var mark: Vector2 = bases[3].lerp(tips[3], 0.62)
			var glow: float = (spread-0.6)/0.4*rig.power
			n.draw_circle(mark, 9.0, Color(BEAM_GLOW, 0.25*glow))
			n.draw_circle(mark, 4.0, Color(BEAM_CORE, 0.8*glow))

static func tri(n: Node2D, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	n.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col, col, col]), PackedVector2Array())

## Armour modules: one every two spine nodes, sized to the body (and to the hood at the neck).
## While it rattles up a volley the modules shiver and lift; a band of light runs along the seams.
static func draw_plates(n: Node2D, rig: RefCounted, tint: Color) -> void:
	var pts: PackedVector2Array = rig.pts
	var count: int = pts.size()
	var size := Vector2(PLATE.get_size())
	var k := count-2
	while k >= 1:
		var tng: Vector2 = (pts[mini(count-1, k+1)]-pts[k-1]).normalized()
		var h: float = D.HALF[k]*2.05*rig.width(k)
		var lift: float = rig.rattle*sin(rig.clock*38.0+k*0.7)*0.18
		var band: float = pow(0.5+0.5*sin(rig.clock*(3.0+6.0*rig.seam)-k*0.09), 8.0)*(0.12+0.5*rig.seam)*rig.power
		var c := Color(tint.r+band*0.25, tint.g+band*0.7, tint.b+band*0.65, 1.0)
		var at: Vector2 = pts[k]-tng.orthogonal()*rig.rattle*2.0
		n.draw_set_transform(at, tng.angle()+lift, Vector2(24.0/size.x*1.1, h/size.y*1.06))
		n.draw_texture(PLATE, -size*0.5, c)
		k -= 2
	n.draw_set_transform(Vector2.ZERO)

func update_mesh(tint: Color) -> void:
	var n: int = D.NODES.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var breathe := 1.0+0.025*sin(clock*1.9)
	for k in range(n):
		var a: Vector2 = pts[maxi(0, k-1)]
		var b: Vector2 = pts[mini(n-1, k+1)]
		var tng := (b-a).normalized()
		var nor: Vector2 = Vector2(-tng.y, tng.x)*D.HALF[k]*0.82*breathe*width(k)
		var p: Vector2 = pts[k]
		verts.append(Vector3(p.x-nor.x, p.y-nor.y, 0))
		verts.append(Vector3(p.x+nor.x, p.y+nor.y, 0))
		var u := k*D.SEG/32.0
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		cols.append(tint)
		cols.append(tint)
		if k < n-1:
			var i := k*2
			idx.append_array(PackedInt32Array([i, i+1, i+3, i, i+3, i+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

static func draw_gullet(n: Node2D, rig: RefCounted) -> void:
	# The open mouth is left clear (no dark gullet fill); only the breath charge glows there.
	var c: Vector2 = rig.head_point(Vector2(430, 245))
	if rig.charge > 0.02:
		# The breath builds as a light deep in the throat.
		var glow: float = rig.charge*(0.8+0.2*sin(rig.clock*33.0))
		n.draw_circle(c, 18.0*glow+4.0, Color(BEAM_GLOW, 0.45*glow))
		n.draw_circle(c, 9.0*glow+2.0, Color(BEAM_CORE, 0.9*glow))

## Its "tongue" is a forked sensor probe with red lights at the tips.
static func draw_tongue(n: Node2D, rig: RefCounted) -> void:
	if rig.tongue <= 0.0: return
	var out: float = sin(rig.tongue*PI)
	var base: Vector2 = rig.mouth()
	var dir: Vector2 = rig.facing()
	var side: Vector2 = dir.orthogonal()
	var length: float = 46.0*HEAD_SCALE*out
	var fork: Vector2 = base+dir*length
	n.draw_line(base, fork, Color("1a2023"), 5.0)
	n.draw_line(base, fork, TONGUE, 2.5)
	for sgn in [-1.0, 1.0]:
		var tip: Vector2 = fork+(dir+side*0.55*sgn).normalized()*12.0*out
		n.draw_line(fork, tip, TONGUE, 2.0)
		n.draw_circle(tip, 3.5, Color(LED, 0.35))
		n.draw_circle(tip, 1.6, Color(1.0, 0.75, 0.7))

## The visor slit glows: cyan, red when angry, dim until it has powered up.
static func draw_eye(n: Node2D, rig: RefCounted) -> void:
	var eye: Vector2 = rig.head_point(D.EYE_SRC)
	var col: Color = Color(0.4, 1.0, 0.92).lerp(Color(1.0, 0.18, 0.12), rig.rage)
	var beat: float = (0.75+0.25*sin(rig.clock*(3.0+9.0*rig.rage)))*rig.power
	if rig.phase == "enter" and rig.hiss_t > 0.0 and rig.hiss_t < 0.4:
		beat *= 0.4+0.6*float(int(rig.hiss_t*30.0) % 2)
	var ang: float = rig.head_angle()
	n.draw_set_transform(eye, ang, Vector2(1.0, rig.flip))
	n.draw_colored_polygon(visor(Vector2(34, 11)*HEAD_SCALE*0.5), Color(col, 0.14*beat))
	n.draw_colored_polygon(visor(Vector2(18, 4)*HEAD_SCALE*0.5), Color(col, 0.9*beat))
	n.draw_colored_polygon(visor(Vector2(8, 1.6)*HEAD_SCALE*0.5), Color(1, 1, 1, 0.9*beat))
	n.draw_set_transform(Vector2.ZERO)

static func visor(r: Vector2) -> PackedVector2Array:
	# A slanted slit, pointed at the front.
	return PackedVector2Array([Vector2(-r.x, r.y*0.6), Vector2(-r.x*0.2, -r.y), Vector2(r.x, -r.y*1.3), Vector2(r.x*0.6, r.y*0.4), Vector2(-r.x*0.3, r.y)])

static func draw_breath(n: Node2D, rig: RefCounted) -> void:
	var a: Vector2 = rig.mouth()
	var dir: Vector2 = rig.facing()
	if rig.phase == "dive":
		# Charging: light is sucked into the maw along a thin aiming line.
		var c: float = rig.charge
		n.draw_line(a, a+dir*BEAM_RANGE, Color(1.0, 0.35, 0.3, 0.25+0.35*c), 1.5)
		for i in range(8):
			var ang: float = i*TAU/8.0+rig.clock*2.0
			var dist: float = fposmod(40.0-rig.clock*90.0+i*13.0, 60.0)+10.0
			n.draw_circle(a+Vector2.from_angle(ang)*dist, 2.2, Color(BEAM_GLOW, c*0.8))
		n.draw_circle(a, 10.0+14.0*c, Color(BEAM_GLOW, 0.25*c))
		n.draw_circle(a, 5.0+6.0*c, Color(BEAM_CORE, 0.8*c))
		return
	if rig.phase != "breath": return
	var b: Vector2 = a+dir*BEAM_RANGE
	if not rig.beam_on:
		# Sputter: a few dying sparks and a faint ghost of the beam — this is the gap.
		n.draw_line(a, b, Color(BEAM_GLOW, 0.08), 3.0)
		for i in range(5):
			var along: float = fposmod(rig.clock*900.0+i*170.0, 700.0)
			n.draw_circle(a+dir*along+dir.orthogonal()*sin(i*3.1+rig.clock*30.0)*8.0, 2.0, Color(BEAM_CORE, 0.6))
		n.draw_circle(a, 12.0, Color(BEAM_GLOW, 0.35))
		return
	var flick: float = 0.55+0.45*absf(sin(rig.clock*55.0)) if rig.beam_warn else 1.0
	var wob: float = 1.0+0.08*sin(rig.clock*47.0)
	n.draw_line(a, b, Color(BEAM_GLOW, 0.18*flick), BEAM_HALF*3.2*wob)
	n.draw_line(a, b, Color(BEAM_GLOW, 0.45*flick), BEAM_HALF*1.9*wob)
	n.draw_line(a, b, Color(BEAM_CORE, 0.95*flick), BEAM_HALF*0.9*wob)
	n.draw_circle(a, 26.0*wob, Color(BEAM_GLOW, 0.5*flick))
	n.draw_circle(a, 14.0*wob, Color(BEAM_CORE, 0.95*flick))
	# Crackling edges.
	var side: Vector2 = dir.orthogonal()
	for i in range(10):
		var along: float = fposmod(i*97.0+rig.clock*1300.0, 1200.0)
		var jitter: float = sin(i*7.3+rig.clock*60.0)*BEAM_HALF*1.3
		n.draw_line(a+dir*along+side*jitter, a+dir*(along+40.0)+side*(-jitter*0.6), Color(BEAM_CORE, 0.7*flick), 2.0)

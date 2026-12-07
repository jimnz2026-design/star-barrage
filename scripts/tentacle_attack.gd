extends RefCounted
## Bounded geometry: every limb uses 24 segments regardless of extension length.
const STEPS := 24
const ORDER := [0, 1, 2, 3]
const ROOTS := [Vector2(-42,-165), Vector2(-35,-65), Vector2(-35,105), Vector2(-20,195)]
var stage := 1
var phase := "idle"
var timer := 3.0
var clock := 0.0
var arm := 0
var secondary_arm := -1
var sequence := 0
var extension := 0.0
var target := Vector2.ZERO
var secondary_target := Vector2.ZERO
var locked_origin := Vector2.ZERO
var active_arms: Array[int] = []
var targets: Array[Vector2] = []
var curves: Array[PackedVector2Array] = []
var previous: Array[PackedVector2Array] = []
## The limbs' mesh, built on first use after the limbs move (see ensure_mesh()).
var limb_mesh := ArrayMesh.new()
var mesh: ArrayMesh:
	get:
		ensure_mesh()
		return limb_mesh
## Its warnings and smear are batched into one draw (they draw into this, then it is flushed).
var warn_mesh := preload("res://scripts/flat_mesh.gd").new()
var special_active := false
var special_timer := 0.0
var special_cooldown := 0.0
var special_locked: Array[bool] = []
const SPECIAL_WARNING := 1.2
const SPECIAL_INTERVAL := 0.3
const SPECIAL_LIMB_TIME := 1.3
## TENTACLE FRENZY in three volleys (sf79, Jim: "i feel like warden's super attack is short"; it
## was one volley, 3.4-4.6 s). Each volley is the original chase (sf82, Jim: "revert to the old
## chase design"): every tentacle in turn locks on the ship where it is and strikes,
## SPECIAL_INTERVAL apart, its lane shown just before it strikes. The volleys follow on with no
## gap (Jim: "dont add time gap between volleys"): after the last tentacle, the first strikes
## again on the same beat. Strike s of the frenzy is tentacle s % n at s × SPECIAL_INTERVAL.
## 5.8 s with 4 tentacles to 9.4 s with 8.
const VOLLEYS := 3
## Where each tentacle's coming strike will go: locked when its lane shows, taken over (into
## targets) when it strikes, so a tentacle still pulling back from its last strike keeps its path.
var next_targets: Array[Vector2] = []
var locked_strike: Array[int] = []
var volley := 0
var interval := SPECIAL_INTERVAL
## The lash: every other attack a tentacle (two from sector 3, or below 30% HP) rears up out
## straight and whips down across the ship's side of the screen. The wedge it will sweep is
## marked first, with its final line; two tentacles close like jaws on a gap beside the ship.
const LASH_TIME := 0.42
const LASH_SPAN := 1.4
const LASH_PHASES := ["lash_tell", "lash", "lash_hold", "lash_retract"]
var attack_count := 0
var lash_from: Array[float] = []
var lash_to: Array[float] = []
var lash_reach: Array[float] = []
var lash_tell := 1.2
var lash_blend := 0.0
var lash_progress := 0.0

func _init() -> void:
	rebuild()

func configure(value: int) -> void:
	stage = clampi(value, 1, 5)
	rebuild()
	previous.clear()

func count() -> int:
	return 3 + stage

func body_size() -> float:
	return 0.55 + (stage-1)*0.1125

func root_at(i: int) -> Vector2:
	if i < 4: return ROOTS[i]*body_size()
	return Vector2(0, -230 + (i - 4) * 125)*body_size()

func radius_at(i: int, t: float) -> float:
	var r := lerpf(34 if i == 3 else 21, 1.5, t)
	# A lashing tentacle swells as it stretches out (a whip, not a stick).
	if lash_blend > 0.0 and phase in LASH_PHASES and active_arms.has(i):
		r = lerpf(r, lerpf(29.0, 5.0, t * t), lash_blend)
	return r*body_size()

func dangerous() -> bool:
	return phase in ["thrust", "hold", "retract", "frenzy", "lash", "lash_hold", "lash_retract"]

func lashing() -> bool:
	return phase in LASH_PHASES

## (sf88) When it comes is up to game.gd's super attack clock (it used to be below 30% health
## only); `health_fraction` is kept for callers.
func special_attack(origin: Vector2, player: Vector2, _health_fraction: float) -> bool:
	if special_active or not phase in ["idle", "recover"] or special_cooldown > 0: return false
	special_active = true
	locked_origin = origin
	phase = "special_warning"
	special_timer = -SPECIAL_WARNING
	timer = SPECIAL_WARNING
	volley = 0
	interval = SPECIAL_INTERVAL
	active_arms.clear()
	targets.clear()
	next_targets.clear()
	locked_strike.clear()
	special_locked.clear()
	for i in range(count()):
		active_arms.append(i)
		targets.append(player)
		next_targets.append(player)
		locked_strike.append(-1)
		special_locked.append(false)
	arm = 0
	extension = 0.0
	rebuild()
	return true

## The frenzy's strikes: tentacle `index` strikes for the k-th time at (k × n + index) × interval.
func strike_at(index: int, k: int) -> float:
	return (k * active_arms.size() + index) * interval

## The latest strike tentacle `index` has begun (-1 before its first).
func strike_k(index: int) -> int:
	var n := maxi(1, active_arms.size())
	var k := int(floor((special_timer - index * interval) / (n * interval) + 0.000001))
	return clampi(k, -1, VOLLEYS - 1)

## When its latest strike began (or its first will).
func strike_time(index: int) -> float:
	return strike_at(index, maxi(0, strike_k(index)))

## When its next strike comes (INF after its last).
func next_strike_time(index: int) -> float:
	var k := strike_k(index) + 1
	return strike_at(index, k) if k < VOLLEYS else INF

func frenzy_end() -> float:
	return strike_at(active_arms.size() - 1, VOLLEYS - 1) + SPECIAL_LIMB_TIME

## Where tentacle `index` will strike next (its lane), or where it is striking.
func warn_target(index: int) -> Vector2:
	return next_targets[index] if special_active and index < next_targets.size() else targets[index]

func limb_extension(index: int) -> float:
	if not special_active: return extension
	var age := special_timer-strike_time(index)
	if age < 0 or age >= SPECIAL_LIMB_TIME: return 0.0
	if age < 0.45: return smoothstep(0,1,age/0.45)
	if age < 0.65: return 1.0
	return 1.0-smoothstep(0,1,(age-0.65)/0.65)

func limb_dangerous(index: int) -> bool:
	if not special_active: return dangerous()
	var age := special_timer-strike_time(index)
	return age >= 0 and age < SPECIAL_LIMB_TIME

func blocks_shooting() -> bool:
	return phase != "idle"

## (sf89) A super attack is due (game.gd update_super): it drops the attack it was winding up into
## its rest; a limb already out pulls back as usual (no limb vanishes mid-strike).
func cut_short() -> void:
	match phase:
		"windup", "lash_tell":
			phase = "recover"
			timer = 1.3
			active_arms.clear()
			lash_blend = 0.0
			extension = 0.0
		"thrust", "hold":
			phase = "retract"
			timer = 0.85 * clampf(extension, 0.0, 1.0)
		"lash", "lash_hold":
			phase = "lash_retract"
			timer = 0.8

func step(delta: float, origin: Vector2, player: Vector2, enraged: bool, arrived: bool, health_fraction: float = 1.0) -> void:
	previous = curves.duplicate()
	clock += delta
	special_cooldown = maxf(0,special_cooldown-delta)
	if special_active:
		if arrived:
			var before: Array[int] = []
			for i in range(active_arms.size()): before.append(strike_k(i))
			special_timer += delta
			# Each warning acquires a fresh position (one beat before its strike); the strike
			# follows that same path. A tentacle still out keeps its old path until it strikes.
			for i in range(active_arms.size()):
				var k := strike_k(i) + 1
				if k < VOLLEYS and locked_strike[i] < k and special_timer >= strike_at(i, k) - interval - 0.000001:
					next_targets[i] = player
					locked_strike[i] = k
					special_locked[i] = true
					if k == 0 or limb_extension(i) < 0.05: targets[i] = player
				if strike_k(i) > before[i]:
					targets[i] = next_targets[i]
			volley = clampi(strike_k(0), 0, VOLLEYS - 1)
			phase = "special_warning" if special_timer < 0 else "frenzy"
			if special_timer >= frenzy_end():
				special_active = false
				special_cooldown = 8.0
				phase = "recover"
				timer = 1.3
				active_arms.clear()
				extension = 0
		rebuild()
		return
	if arrived:
		timer -= delta
		if timer <= 0:
			match phase:
				"idle":
					attack_count += 1
					if attack_count % 2 == 0:
						start_lash(origin, player, health_fraction)
						rebuild()
						return
					phase = "windup"
					timer = 1.2 + 0.08 * (stage - 1)
					locked_origin = origin
					var eligible: Array[int] = []
					for i in range(count()):
						if i != 3 or health_fraction < 0.3: eligible.append(i)
					active_arms.clear()
					targets.clear()
					var strikes := mini(stage + (1 if health_fraction < 0.3 else 0), eligible.size())
					for k in range(strikes):
						active_arms.append(eligible[(sequence + k) % eligible.size()])
						targets.append(Vector2(clampf(player.x - 20,24,700), clampf(player.y + (k - (strikes-1)*0.5)*38,112,608)))
					if health_fraction < 0.3 and not active_arms.has(3):
						active_arms[-1] = 3
					sequence += 1
					arm = active_arms[0]
					target = targets[0]
					secondary_arm = active_arms[1] if strikes > 1 else -1
					secondary_target = targets[1] if strikes > 1 else Vector2.ZERO
				"windup":
					phase = "thrust"
					timer = 0.6
				"thrust":
					phase = "hold"
					timer = 0.25
				"hold":
					phase = "retract"
					timer = 0.85
				"retract":
					phase = "recover"
					timer = 1.3
				"lash_tell":
					phase = "lash"
					timer = LASH_TIME
				"lash":
					phase = "lash_hold"
					timer = 0.2
				"lash_hold":
					phase = "lash_retract"
					timer = 0.8
				"lash_retract":
					phase = "recover"
					timer = 1.3
				"recover":
					phase = "idle"
					# Rests between attacks are 15% shorter than they were (harder, shorter fights).
					timer = (2.0 if enraged else 2.8) * 0.85
	match phase:
		"lash_tell":
			# It rears the tentacle up out straight over the first 60% of the tell.
			lash_blend = smoothstep(0.0, 1.0, (1.0 - timer / lash_tell) / 0.6)
			lash_progress = 0.0
		"lash":
			lash_blend = 1.0
			lash_progress = 1.0 - timer / LASH_TIME
		"lash_hold":
			lash_blend = 1.0
			lash_progress = 1.0
		"lash_retract":
			lash_blend = smoothstep(0.0, 1.0, timer / 0.8)
			lash_progress = 1.0
	match phase:
		"thrust": extension = smoothstep(0,1,1-timer/0.6)
		"hold": extension = 1
		"retract": extension = smoothstep(0,1,timer/0.85)
		_: extension = 0
	rebuild()

func start_lash(origin: Vector2, player: Vector2, health_fraction: float) -> void:
	phase = "lash_tell"
	lash_tell = 1.25 - 0.05 * (stage - 1)
	timer = lash_tell
	locked_origin = origin
	lash_blend = 0.0
	lash_progress = 0.0
	active_arms.clear()
	targets.clear()
	lash_from.clear()
	lash_to.clear()
	lash_reach.clear()
	var jaws := stage >= 3 or health_fraction < 0.3
	var turn := (attack_count / 2) % 2
	if jaws:
		# The two close like jaws on a corridor 140 px wide beside the ship (above or below it,
		# kept on screen); the ship has to fly into it, or out past their reach.
		var side := 1.0 if turn == 0 else -1.0
		if player.y + side * 130.0 > 570.0 or player.y + side * 130.0 < 150.0: side = -side
		var gap := player + Vector2(0.0, side * 130.0)
		add_lash(0, gap - Vector2(0.0, 70.0), gap, player)
		add_lash(2, gap + Vector2(0.0, 70.0), gap, player)
	else:
		# One sweeps right through the ship, 150 px past it.
		if turn == 0: add_lash(0, player + Vector2(0.0, 150.0), player, player)
		else: add_lash(2, player - Vector2(0.0, 150.0), player, player)
	arm = active_arms[0]
	target = targets[0]
	secondary_arm = active_arms[1] if active_arms.size() > 1 else -1
	secondary_target = targets[1] if active_arms.size() > 1 else Vector2.ZERO

## Arm i sweeps down (top arm) or up (bottom arm) until it points at `end`, reaching 120 px past
## `mark` (so it cannot be dodged just by backing off a little).
func add_lash(i: int, end: Vector2, mark: Vector2, player: Vector2) -> void:
	var root := locked_origin + root_at(i)
	var to := fposmod((end - root).angle(), TAU)
	var top := root_at(i).y < 0.0
	active_arms.append(i)
	targets.append(end)
	lash_to.append(to)
	lash_from.append(to + (LASH_SPAN if top else -LASH_SPAN))
	lash_reach.append(maxf(root.distance_to(mark), root.distance_to(player)) + 120.0)

## The angle arm `index` points at along its length (t): the whip's tip lags behind mid-sweep.
func lash_angle(index: int, t: float) -> float:
	var a0: float = lash_from[index]
	var a1: float = lash_to[index]
	var a := lerpf(a0, a1, smoothstep(0.0, 1.0, lash_progress))
	if phase == "lash":
		a -= signf(a1 - a0) * 0.3 * sin(PI * lash_progress) * t * t
	return clampf(a, minf(a0, a1), maxf(a0, a1))

## How many marked lash wedges a point (on screen) lies in (with a margin): 0 is safe.
func lash_danger(point: Vector2) -> float:
	if phase != "lash_tell" and phase != "lash": return 0.0
	var d := 0.0
	for index in range(active_arms.size()):
		var v := point - (locked_origin + root_at(active_arms[index]))
		var r := v.length()
		if r > lash_reach[index] + 50.0 or r < 1.0: continue
		var a := fposmod(v.angle(), TAU)
		var lo := minf(lash_from[index], lash_to[index])
		var hi := maxf(lash_from[index], lash_to[index])
		var pad := 55.0 / r
		# (The wedge may straddle angle 0/TAU; test the point's angle both ways.)
		for w in [a, a + TAU, a - TAU]:
			if w > lo - pad and w < hi + pad:
				d += 1.0
				break
	return d

const FORECAST_PHASES := ["windup","thrust","hold","retract","frenzy","special_warning"]
func curve_point(i: int, t: float, forecast: bool = false) -> Vector2:
	var root := root_at(i)
	if forecast and not phase in LASH_PHASES and phase in FORECAST_PHASES:
		# (A forecast lane is the straight line to its target: skip the curl it would blend away.)
		var at := active_arms.find(i)
		if at >= 0: return root.lerp(warn_target(at) - locked_origin, t)
	var size := body_size()
	var side := 1.0 if root.y < 0 else -1.0
	var twitch := pow(sin(clock*3.7+i*2.1),9)*11
	var sway := sin(clock*0.85+i*1.7)*20 + sin(clock*2.3+i)*6 + twitch
	var bend := root+Vector2(-220-(i%3)*14+sin(clock*0.7+i)*8,side*20+sway*0.6)*size
	var curled: Vector2
	if t < 0.65:
		curled = bezier(root,root+Vector2(-90,-side*40)*size,bend+Vector2(10,-side*70)*size,bend,t/0.65)
	else:
		curled = bezier(bend,bend+Vector2(-10,side*90)*size,root+Vector2(-95,side*110+sway*0.6)*size,root+Vector2(-155,side*30+sway*0.6)*size,(t-0.65)/0.35)
	curled.y += sin(t*TAU*2.2-clock*2.4+i)*sin(t*PI)*8*size
	var index := active_arms.find(i)
	if index >= 0 and phase in LASH_PHASES:
		# Out straight along the lash, reared up while it tells, whipping as it sweeps.
		var straight := root + Vector2.from_angle(lash_angle(index, t)) * lash_reach[index] * t
		straight += Vector2.from_angle(lash_angle(index, t) + PI * 0.5) * sin(t * TAU * 1.5 - clock * 9.0) * 5.0 * sin(t * PI) * size
		return curled.lerp(straight, lash_blend)
	if index >= 0 and phase in ["windup","thrust","hold","retract","frenzy","special_warning"]:
		var amount := 1.0 if forecast else limb_extension(index)
		var destination := targets[index] - locked_origin
		# Uncoil into the exact straight warning lane; recoil restores the curl.
		return curled.lerp(root.lerp(destination,t),amount)
	return curled

func bezier(root: Vector2, p1: Vector2, p2: Vector2, tip: Vector2, t: float) -> Vector2:
	var q := 1.0-t
	return root*q*q*q + p1*3*q*q*t + p2*3*q*t*t + tip*t*t*t

## One arm's centreline, STEPS + 1 points: curve_point() at every step, with the per-arm terms worked
## out once (sf75: rebuilding the limbs was the Warden's biggest cost on phones).
func arm_path(i: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	path.resize(STEPS + 1)
	var root := root_at(i)
	var size := body_size()
	var side := 1.0 if root.y < 0 else -1.0
	var twitch := pow(sin(clock*3.7+i*2.1),9)*11
	var sway := sin(clock*0.85+i*1.7)*20 + sin(clock*2.3+i)*6 + twitch
	var bend := root+Vector2(-220-(i%3)*14+sin(clock*0.7+i)*8,side*20+sway*0.6)*size
	var a1 := root+Vector2(-90,-side*40)*size
	var a2 := bend+Vector2(10,-side*70)*size
	var b1 := bend+Vector2(-10,side*90)*size
	var b2 := root+Vector2(-95,side*110+sway*0.6)*size
	var b3 := root+Vector2(-155,side*30+sway*0.6)*size
	var index := active_arms.find(i)
	var mode := 0
	var amount := 0.0
	var destination := Vector2.ZERO
	if index >= 0 and phase in LASH_PHASES:
		mode = 1
	elif index >= 0 and phase in ["windup","thrust","hold","retract","frenzy","special_warning"]:
		mode = 2
		amount = limb_extension(index)
		destination = targets[index] - locked_origin
	for j in range(STEPS + 1):
		var t := float(j)/STEPS
		var curled: Vector2
		if t < 0.65: curled = bezier(root, a1, a2, bend, t/0.65)
		else: curled = bezier(bend, b1, b2, b3, (t-0.65)/0.35)
		curled.y += sin(t*TAU*2.2-clock*2.4+i)*sin(t*PI)*8*size
		if mode == 1:
			var angle := lash_angle(index, t)
			var straight := root + Vector2.from_angle(angle) * lash_reach[index] * t
			straight += Vector2.from_angle(angle + PI * 0.5) * sin(t * TAU * 1.5 - clock * 9.0) * 5.0 * sin(t * PI) * size
			curled = curled.lerp(straight, lash_blend)
		elif mode == 2:
			curled = curled.lerp(root.lerp(destination, t), amount)
		path[j] = curled
	return path

## The arm's radius at every step (radius_at() for each).
func arm_radii(i: int) -> PackedFloat32Array:
	var radii := PackedFloat32Array()
	radii.resize(STEPS + 1)
	var size := body_size()
	var lashing_arm := lash_blend > 0.0 and phase in LASH_PHASES and active_arms.has(i)
	var thick := 34.0 if i == 3 else 21.0
	for j in range(STEPS + 1):
		var t := float(j)/STEPS
		var r := lerpf(thick, 1.5, t)
		if lashing_arm: r = lerpf(r, lerpf(29.0, 5.0, t * t), lash_blend)
		radii[j] = r*size
	return radii

## (sf77) The physics step only works out the limbs' centre lines (collisions use them); the
## mesh is built from them when the Warden is drawn (ensure_mesh), once a frame at most, however
## many physics steps the frame took.
var mesh_dirty := true
var mesh_radii: Array[PackedFloat32Array] = []
func rebuild() -> void:
	curves.clear()
	mesh_radii.clear()
	for i in range(count()):
		curves.append(arm_path(i))
		mesh_radii.append(arm_radii(i))
	mesh_dirty = true

## Each limb is a grid: four rows along its length (its two edges and the two band lines, shaded
## c0 → c1 → c2 → c3 across) sharing their vertices, then two bent, tapered hairs on every other
## segment. The layout never changes, so the triangle list and colours are worked out once.
const BODY_VERTS := (STEPS + 1) * 4
const HAIRS := 11
const ARM_VERTS := BODY_VERTS + HAIRS * 2 * 5
static var layout_idx := {}
static var layout_cols := {}
func mesh_layout(arms: int) -> PackedInt32Array:
	if not layout_idx.has(arms):
		var idx := PackedInt32Array()
		for i in range(arms):
			var o := i * ARM_VERTS
			for j in range(STEPS):
				for band in range(3):
					var a := o + j * 4 + band
					var b := a + 4
					idx.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))
			for h in range(HAIRS * 2):
				var base := o + BODY_VERTS + h * 5
				idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3, base + 1, base + 4, base + 2]))
		layout_idx[arms] = idx
	return layout_idx[arms]

func mesh_colors(arms: int) -> PackedColorArray:
	var key := arms * 10 + stage
	if not layout_cols.has(key):
		var evolve := (stage - 1) / 4.0
		var row := [Color("020407"), Color("101b20").lerp(Color("1c1230"), evolve), Color("23363c").lerp(Color("5a2a78"), evolve), Color("05090d")]
		var hair := Color("0b1117")
		var cols := PackedColorArray()
		for i in range(arms):
			for j in range(STEPS + 1):
				for e in range(4): cols.append(row[e])
			for h in range(HAIRS * 2 * 5): cols.append(hair)
		layout_cols[key] = cols
	return layout_cols[key]

func ensure_mesh() -> void:
	if not mesh_dirty: return
	mesh_dirty = false
	var arms := curves.size()
	var vertices := PackedVector2Array()
	vertices.resize(arms * ARM_VERTS)
	var size := body_size()
	var third := 2.0/3.0
	var w1 := -1.0 + third
	var w2 := -1.0 + 2.0 * third
	for i in range(arms):
		var path: PackedVector2Array = curves[i]
		var radii: PackedFloat32Array = mesh_radii[i]
		var o := i * ARM_VERTS
		var hv := o + BODY_VERTS
		for j in range(STEPS + 1):
			var tangent := (path[mini(STEPS, j + 1)] - path[maxi(0, j - 1)]).normalized()
			var normal := Vector2(-tangent.y, tangent.x)
			var n := normal * radii[j]
			var p := path[j]
			var v := o + j * 4
			vertices[v] = p - n
			vertices[v + 1] = p + n * w1
			vertices[v + 2] = p + n * w2
			vertices[v + 3] = p + n
			if j % 2 == 1 and j < STEPS - 2:
				var t0 := float(j)/STEPS
				for side: float in [-1.0, 1.0]:
					var edge: Vector2 = p + normal * radii[j] * side
					var length := (11+float((i*7+j*11)%13))*(1-t0*0.5)*size
					var drift := sin(clock*2.6+j*0.8+i)*5*size
					var middle: Vector2 = edge+normal*length*0.55*side-tangent*3
					vertices[hv] = edge - tangent * 1.1
					vertices[hv + 1] = middle - tangent * 0.7
					vertices[hv + 2] = middle + tangent * 0.7
					vertices[hv + 3] = edge + tangent * 1.1
					vertices[hv + 4] = edge + normal * length * side + tangent * drift
					hv += 5
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = mesh_colors(arms)
	arrays[Mesh.ARRAY_INDEX] = mesh_layout(arms)
	limb_mesh.clear_surfaces()
	limb_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

func hits(point: Vector2, origin: Vector2) -> bool:
	# Every visible limb is a contact hazard, including curled or recovering arms.
	for i in range(curves.size()):
		if arm_hits(i,point,origin): return true
	return false

func arm_hits(index: int, point: Vector2, origin: Vector2) -> bool:
	var local := point-origin
	var path := curves[index]
	for j in range(STEPS):
		var radius := 15+radius_at(index,float(j)/STEPS)
		if Geometry2D.get_closest_point_to_segment(local,path[j],path[j+1]).distance_to(local)<radius: return true
		if previous.size() == curves.size():
			if Geometry2D.get_closest_point_to_segment(local,previous[index][j],path[j]).distance_to(local)<radius: return true
	return false

## How much a marked lane (one whose strike is coming) or a frenzy limb that is out threatens a
## point (screen), for the autopilot: 1 on it, fading out 45-50 px beyond its edge.
func lane_danger(point: Vector2, origin: Vector2) -> float:
	var d := 0.0
	# (sf84) An ordinary strike's lane stays dangerous while the limb shoots out along it and holds
	# there, not only while it is marked: the autopilot used to fly back into it mid-strike.
	var striking := not special_active and phase in ["thrust", "hold"]
	for index in range(active_arms.size()):
		if not warning_visible(index) and not striking: continue
		var i := active_arms[index]
		var a := locked_origin + root_at(i)
		var b: Vector2 = warn_target(index)
		var off := Geometry2D.get_closest_point_to_segment(point, a, b).distance_to(point)
		var half := radius_at(i, 0.5) + 15.0
		d = maxf(d, clampf(1.0 - (off - half) / 50.0, 0.0, 1.0))
	# And a margin round the frenzy's limbs that are out (they stay out a moment and pull back).
	if special_active:
		var local := point - origin
		for index in range(active_arms.size()):
			var i := active_arms[index]
			if limb_extension(index) <= 0.05 or i >= curves.size(): continue
			var path := curves[i]
			for j in range(0, STEPS, 3):
				var off2 := Geometry2D.get_closest_point_to_segment(local, path[j], path[mini(j + 3, STEPS)]).distance_to(local)
				var r := radius_at(i, float(j) / STEPS) + 15.0
				d = maxf(d, clampf(1.0 - (off2 - r) / 45.0, 0.0, 1.0))
	return d

func warning_visible(index: int) -> bool:
	if index < 0 or index >= active_arms.size(): return false
	if not special_active: return phase == "windup"
	var remaining := next_strike_time(index)-special_timer
	return remaining > 0.000001 and remaining <= interval+0.000001

func draw_warning(n) -> void:
	if phase == "lash_tell":
		draw_lash_warning(n)
		return
	if phase != "windup" and not special_active: return
	# The same warning language as every other boss: a pulsing red band along the path with a
	# dashed red centre line and red edges, and a red reticle on the locked spot.
	var pulse := 0.5 + 0.5 * sin(clock * 16.0)
	for index in range(active_arms.size()):
		if not warning_visible(index): continue
		var i := active_arms[index]
		# (Each lane point once, sf77: it was worked out twice a segment.)
		var lane := PackedVector2Array()
		for j in range(STEPS + 1): lane.append(curve_point(i, float(j) / STEPS, true))
		# The band, its two edges and the dashed centre, as strips (sf77: 100 separate lines).
		var half := PackedFloat32Array()
		var band_cols := PackedColorArray()
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var band_col := Color(1.0,0.25,0.2,0.08+0.08*pulse)
		for j in range(STEPS + 1):
			var h := radius_at(i, float(j)/STEPS)+15
			half.append(h)
			band_cols.append(band_col)
			var normal := (lane[mini(j + 1, STEPS)] - lane[maxi(j - 1, 0)]).normalized().orthogonal()
			left.append(lane[j] + normal * h)
			right.append(lane[j] - normal * h)
		n.ribbon(lane, half, band_cols)
		var edge := Color(1.0,0.35,0.3,0.3+0.25*pulse)
		n.strip(left, 1.5, edge)
		n.strip(right, 1.5, edge)
		var dash := Color(1.0,0.45,0.35,0.4+0.4*pulse)
		for j in range(0, STEPS, 2): n.line(lane[j], lane[j + 1], 2.0, dash)
		var mark := warn_target(index)-locked_origin
		var r := radius_at(i,1)+15
		n.draw_circle(mark,r,Color(1.0,0.25,0.2,0.1+0.08*pulse))
		n.draw_arc(mark,r+4.0*pulse,0,TAU,28,Color(1.0,0.3,0.25,0.85),2.5)
		for k in range(4):
			var d := Vector2.from_angle(k*PI*0.5)
			n.draw_line(mark+d*(r*0.6),mark+d*(r+14.0),Color(1.0,0.3,0.25,0.85),2.0)

## The whip's smear while it sweeps: a dark translucent fan trailing behind the tentacle.
func draw_smear(n) -> void:
	if phase != "lash" or lash_progress <= 0.02: return
	for index in range(active_arms.size()):
		var i := active_arms[index]
		var path: PackedVector2Array = curves[i]
		var root := root_at(i)
		var back := lash_angle(index, 1.0) + (lash_from[index] - lash_to[index]) * 0.16 * sin(PI * lash_progress)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for j in range(0, STEPS + 1, 3):
			pts.append(path[j])
			cols.append(Color(0.1, 0.16, 0.2, 0.45))
		for j in range(STEPS, -1, -3):
			pts.append(root + Vector2.from_angle(back) * lash_reach[index] * j / STEPS)
			cols.append(Color(0.1, 0.16, 0.2, 0.0))
		n.draw_polygon(pts, cols)

## The lash's mark: the wedge it will sweep (a pulsing red fan with red edges), its final line as
## a band as wide as the tentacle with a dashed centre, and an arrow round the sweep.
func draw_lash_warning(n) -> void:
	var pulse := 0.5 + 0.5 * sin(clock * 16.0)
	var edge := Color(1.0, 0.35, 0.3, 0.3 + 0.25 * pulse)
	for index in range(active_arms.size()):
		var i := active_arms[index]
		var root := root_at(i)
		var a0: float = lash_from[index]
		var a1: float = lash_to[index]
		var reach: float = lash_reach[index]
		var fan := PackedVector2Array([root])
		for k in range(17):
			fan.append(root + Vector2.from_angle(lerpf(a0, a1, k / 16.0)) * reach)
		n.draw_colored_polygon(fan, Color(1.0, 0.25, 0.2, 0.09 + 0.07 * pulse))
		fan.append(root)
		n.draw_polyline(fan, edge, 1.5)
		# The final line: where the tentacle ends up, as wide as it is (plus the contact margin).
		var dir := Vector2.from_angle(a1)
		var tip := root + dir * reach
		var half := radius_at(i, 0.0) + 15.0
		var normal := dir.orthogonal()
		n.draw_colored_polygon(PackedVector2Array([root + normal * half, tip + normal * 16.0, tip - normal * 16.0, root - normal * half]), Color(1.0, 0.25, 0.2, 0.12 + 0.1 * pulse))
		for k in range(0, 20, 2):
			n.draw_line(root + dir * reach * k / 20.0, root + dir * reach * (k + 1) / 20.0, Color(1.0, 0.45, 0.35, 0.45 + 0.4 * pulse), 2.0)
		# The arrow round the sweep.
		var arc := PackedVector2Array()
		var ar := reach * 0.72
		for k in range(13):
			arc.append(root + Vector2.from_angle(lerpf(a0, a1, 0.15 + 0.75 * k / 12.0)) * ar)
		var ink := Color(1.0, 0.4, 0.3, 0.55 + 0.4 * pulse)
		n.draw_polyline(arc, ink, 3.0)
		var head: Vector2 = arc[12]
		var back: Vector2 = (arc[11] - head).normalized() * 18.0
		n.draw_line(head, head + back.rotated(0.5), ink, 3.0)
		n.draw_line(head, head + back.rotated(-0.5), ink, 3.0)

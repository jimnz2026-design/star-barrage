extends RefCounted
## LEVIATHAN (World 9 boss): a colossal armoured sea serpent that swims through the whole screen.
## A painted crown and hinged jaw lead a ribbon of scale hide, overlapping scutes and swept fins.
## The twin uses the same artwork and both lanes draw over the two bodies.
##
## Entrance, "Something stirs in the deep" (harmless): a vast shadow crosses the far background,
## turns, and swims up out of the dark toward you, then roars with its frills flared.
## Attacks (every path is marked in red before it is swum; its body follows the head exactly):
##   sweep:     it swims a great U-shaped loop through your side of the screen; its body is a
##              moving wall. The whole path is marked first.
##   lunge:     it lines up at the right edge, a red lane locks onto your height, and it lunges
##              straight across the screen; it comes back round out of sight.
##   flash (sector 2+): its photophores flare and the sea goes dark; only its markings and its
##              volleys of glowing orbs light the water.
##   constrict (sector 3+): it swims a spiral around you that tightens into a closed coil; get out
##              through the gap between its head and tail before it closes, then it bites the middle.
## Super attack, AMBUSH (sf89, Jim: "some attack where he attacks the ship several times from
## different parts of the screen"; it replaced TIDAL COIL): it dives out of sight, then strikes
## from the edges: the right, the top or the bottom, from behind (the right again in sectors 1–2),
## and last from the corners in an X (five strikes until sf93, both the top and the bottom). Before each strike
## the water churns where it will burst in and a red lane through the ship follows it, locking
## AMBUSH_LOCK s before it strikes straight along it; a lane only shows once the last strike's head
## has left the screen, and its body is gone before the next strike. Then it swims home.
## (sf93, Jim: "make ambush of leviathan two leviathans attacking") A second leviathan, its twin
## (`twin`, run by game.gd), joins it: as each of its first four strikes bursts in, the twin's lane
## shows from the side across it and follows the ship, locking AMBUSH_LOCK s before the twin strikes
## along it, so the strikes come as a one-two from two directions. The X is the first one's alone.
## Weak points: the armour plates along its spine. Shooting a plate cracks it; a broken plate bares
## the glowing flesh beneath, which takes damage until the plate grows back. The rest of the body
## blocks shots.
const CROWN = preload("res://assets/lev-abyss-crown.png")
const MANDIBLE = preload("res://assets/lev-abyss-mandible.png")
const SCALES = preload("res://assets/lev-abyss-hide.png")
const SCUTE = preload("res://assets/lev-abyss-scute.png")
const SAIL = preload("res://assets/lev-abyss-sail.png")
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## Head sprite layout (head units: the skull at the origin, facing +x).
const CROWN_RECT := Rect2(-90,-59,292,85)
const JAW_RECT := Rect2(-56,-5,253,48)
const JAW_PIVOT := Vector2(-24,20)
const EYE := Vector2(96,-5)
const MOUTH := Vector2(122, 22)
const NECK := 64.0
const BODY_LEN := 1000.0
const SPINE_STEP := 14.0
const TRAIL_STEP := 6.0
const ROUTE_STEP := 6.0
const TEX_LEN := 104.0
const PLATE_COUNT := 10
const EXPOSE_TIME := 7.0
## (sf71) Its bare flesh is a window of OPEN_PLATES plates that moves along its spine, a step every
## OPEN_STEP s, back and forth; a plate broken outside it stays open BROKEN_TIME s. (From sf57 all
## ten stood open all fight, so a ship with many projectiles melted it.)
## (sf89, Jim: "too easy to target", harder rather than more HP) Two plates open, not three; the
## window steps every 1.1 s (was 1.6); and it runs only over the back nine plates (from
## WINDOW_FROM), away from the head, so it trails behind the coils and off the screen more often.
const OPEN_PLATES := 2
const OPEN_STEP := 1.1
const WINDOW_FROM := 1
const BROKEN_TIME := 3.5
## A shot at a plate does this share of its damage to the Leviathan (bared flesh takes full damage;
## 1.5× until sf71).
const PLATE_CHIP := 0.5
const SCALES_K := [0.88, 0.92, 0.96, 1.0, 1.04]
## The screen in local units (the entity sits at the screen centre).
const LEFT := -640.0
const RIGHT := 640.0
const TOP := -270.0
const FLOOR := 252.0
const BACKS := [Color("#205364"), Color("#333d60")]
const BELLIES := [Color("#c4d6bd"), Color("#b3c6ba")]
const GLOWS := [Color(0.35, 1.0, 0.9), Color(0.55, 0.85, 1.0)]
const FOG := Color(0.04, 0.13, 0.2)
const FLESH := Color(1.0, 0.42, 0.62)
const WARN := Color(1.0, 0.3, 0.25)

var stage := 1
var k := 1.0
var form := 0
var phase := "enter"
var ptime := 0.0
var timer := 0.0
var clock := 0.0
var events: Array = []
var fraction_left := 1.0
var ship := Vector2.ZERO
var attack_index := 0
var rng := RandomNumberGenerator.new()
## The head: position (the skull's centre), heading, depth (0 far away, 1 in the fight), jaw and
## frills (0..1), and how its sprite is flipped so its back stays up.
var head_pos := Vector2(760, 150)
var heading := PI
var depth := 0.25
var jaw := 0.0
var frill := 0.0
var flip := -1.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
var glow_boost := 0.0
var dark := 0.0
## AMBUSH (its super attack): running; the strikes still to come; the lane's lock point and where
## it will burst in (both local); how long this strike's tell lasts.
var ambush := false
var ambush_plan: Array = []
var ambush_side := ""
var ambush_lock := Vector2.ZERO
var ambush_entry := Vector2.ZERO
var ambush_tell := 1.0
const AMBUSH_LOCK := 0.4
const AMBUSH_MARGIN := 170.0
## The path it swims: points ROUTE_STEP apart, how far along it is, speed and depth change.
var route := PackedVector2Array()
var route_s := 0.0
var route_speed := 300.0
var route_d0 := 1.0
var route_d1 := 1.0
## During a tell: where it brakes to a stop, and the attack path to be swum from there.
var brake_s := 0.0
var brake_v := 0.0
var pending := PackedVector2Array()
var pending_speed := 0.0
var warn_ahead := false
var bite_s := -1.0
## The path its head has swum (TRAIL_STEP apart, newest last) and the body's spine along it.
var trail := PackedVector2Array()
var trail_d := PackedFloat32Array()
var spine := PackedVector2Array()
var spine_d := PackedFloat32Array()
## Armour plates along the spine.
var plate_hp: Array = []
var plate_max := 6.0
var exposed: Array = []
var regrow: Array = []
var crack: Array = []
## Attacks.
var lane_y := 0.0
var lane_on := false
var ring_c := Vector2.ZERO
var ring_r := 230.0
var volleys := 0
var volley_t := 0.0
## Coarse body circles (x, y, r) for contact and the autopilot, worked out once per step.
var danger_cache: Array = []
## (sf98) Everything a shot can touch lies in this box (the body, its plates, the head), and each
## plate's centre and hit radius, worked out once per step: shots far from it skip every test.
## ~140 shots a frame against it took 2.8 ms; this is the Leviathan's share of the frame budget.
var hit_box := Rect2()
var plate_c := PackedVector2Array()
var plate_r := PackedFloat32Array()
## (sf98) The body circles sorted into columns COL wide from cols_x0, so a shot only tests the
## few circles in the columns it crosses.
const COL := 48.0
var cols_x0 := 0.0
var cols: Array = []
## Chip damage from shots on its plates, carried until it adds up to a whole point.
var chip := 0.0
var mesh: FlatMesh = null

func _init() -> void:
	rng.seed = 9090

func configure(sector: int) -> void:
	stage = clampi(sector, 1, 5)
	k = SCALES_K[stage - 1]
	form = 1 if stage >= 5 else 0
	plate_max = roundf(4.5 + 1.5 * stage)
	for i in range(PLATE_COUNT):
		plate_hp.append(plate_max)
		exposed.append(0.0)
		regrow.append(1.0)
		crack.append(0.0)
	# It starts far off to the right, in the deep, its body trailing out of sight behind it.
	head_pos = Vector2(760, 160)
	heading = PI
	for i in range(int((BODY_LEN + NECK + 60.0) * k / TRAIL_STEP), 0, -1):
		trail.append(head_pos + Vector2(i * TRAIL_STEP, 0))
		trail_d.append(depth)
	set_route(head_pos, heading, [Vector2(300, 120), Vector2(-250, 50), Vector2(-520, -60), Vector2(-420, -210), Vector2(-60, -170), Vector2(300, -60), Vector2(430, 40)], 520.0, 1.0)
	rebuild_spine()

## Poses it in plain view (for warming up its 3D view before the fight).
func pose_in_view() -> void:
	head_pos = Vector2(-300.0, 0.0)
	heading = PI
	depth = 1.0
	trail.clear()
	trail_d.clear()
	for i in range(int((BODY_LEN + NECK + 60.0) * k / TRAIL_STEP), 0, -1):
		trail.append(head_pos + Vector2(i * TRAIL_STEP, 0))
		trail_d.append(depth)
	rebuild_spine()

## --- the path ------------------------------------------------------------------------------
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

## Evenly spaced points along a polyline.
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

## A smooth path from `from` (leaving along `dir`) through the waypoints.
func make_path(from: Vector2, dir: float, way: Array) -> PackedVector2Array:
	var pts := PackedVector2Array([from, from + Vector2.from_angle(dir) * 90.0])
	for w in way: pts.append(w)
	return resample(catmull(pts), ROUTE_STEP)

func set_route(from: Vector2, dir: float, way: Array, speed: float, d1: float) -> void:
	route = make_path(from, dir, way)
	route_s = 0.0
	route_speed = speed
	route_d0 = depth
	route_d1 = d1

func path_len(p: PackedVector2Array) -> float:
	return (p.size() - 1) * ROUTE_STEP

static func path_at(p: PackedVector2Array, s: float) -> Vector2:
	var f := clampf(s / ROUTE_STEP, 0.0, p.size() - 1.001)
	var i := int(f)
	return p[i].lerp(p[mini(i + 1, p.size() - 1)], f - i)

## Moves the head along its path; true once it has reached the end.
func follow(delta: float) -> bool:
	var total := path_len(route)
	route_s = minf(route_s + route_speed * delta, total)
	place(delta)
	return route_s >= total - 0.01

func place(delta: float) -> void:
	var total := path_len(route)
	head_pos = path_at(route, route_s)
	var ahead: Vector2 = path_at(route, minf(route_s + 18.0, total)) - path_at(route, maxf(route_s - 6.0, 0.0))
	if ahead.length() > 1.0: heading = lerp_angle(heading, ahead.angle(), minf(1.0, delta * 16.0))
	depth = lerpf(route_d0, route_d1, smoothstep(0.55, 1.0, route_s / maxf(1.0, total)))

## Idle: loops through the deep water on the right, where your ship cannot follow.
func idle_route() -> void:
	var way: Array = []
	for i in range(3):
		way.append(Vector2(rng.randf_range(240.0, 520.0), rng.randf_range(-170.0, 150.0)))
	# A slow, lingering cruise: its plates are something you can hit between attacks.
	set_route(head_pos, heading, way, 135.0 + 8.0 * stage, 1.0)

## Brakes to a stop along the current path over half a second; returns where and which way it
## will face when it stops, so the attack path can be marked from there.
func start_brake() -> Array:
	brake_s = route_s
	brake_v = route_speed
	var stop_s := minf(route_s + route_speed * 0.25, path_len(route))
	var p := path_at(route, stop_s)
	var d: Vector2 = path_at(route, minf(stop_s + 12.0, path_len(route))) - path_at(route, maxf(stop_s - 12.0, 0.0))
	return [p, d.angle() if d.length() > 1.0 else heading]

func brake(delta: float) -> void:
	var t := minf(ptime, 0.5)
	route_s = minf(brake_s + brake_v * (t - t * t), path_len(route))
	place(delta)

## --- the body ------------------------------------------------------------------------------
func push_trail() -> void:
	var last: Vector2 = trail[trail.size() - 1]
	var d := head_pos.distance_to(last)
	while d >= TRAIL_STEP:
		last = last + (head_pos - last).normalized() * TRAIL_STEP
		trail.append(last)
		trail_d.append(depth)
		d = head_pos.distance_to(last)
	var keep := int((BODY_LEN + NECK + 40.0) * k / TRAIL_STEP) + 4
	if trail.size() > keep + 40:
		trail = trail.slice(trail.size() - keep)
		trail_d = trail_d.slice(trail_d.size() - keep)

func rebuild_spine() -> void:
	var n := trail.size()
	var g0 := head_pos.distance_to(trail[n - 1])
	var count := int(BODY_LEN * k / SPINE_STEP) + 1
	spine.resize(count)
	spine_d.resize(count)
	for i in range(count):
		var s: float = NECK * k + i * SPINE_STEP
		if s <= g0 and g0 > 0.01:
			spine[i] = head_pos.lerp(trail[n - 1], s / g0)
			spine_d[i] = lerpf(depth, trail_d[n - 1], s / g0)
		else:
			var f := (s - g0) / TRAIL_STEP
			var i0 := n - 1 - int(f)
			var fr := f - int(f)
			if i0 <= 0:
				spine[i] = trail[0]
				spine_d[i] = trail_d[0]
			else:
				spine[i] = trail[i0].lerp(trail[i0 - 1], fr)
				spine_d[i] = lerpf(trail_d[i0], trail_d[i0 - 1], fr)
	danger_cache.clear()
	# Circles along the body: every other point where it is thick, every point along the thin
	# tail (so the tail has no holes).
	var i := 0
	while i < count:
		var f := float(i) / (count - 1)
		if spine_d[i] >= 0.8:
			danger_cache.append(Vector3(spine[i].x, spine[i].y, maxf(half_width(f) * 0.85, 10.0 * k)))
		i += 2 if f < 0.5 else 1
	if depth >= 0.8:
		# The head (drawn 1.3× its model): skull, snout and the tip of the snout.
		for c in [[30.0, 52.0], [120.0, 36.0], [185.0, 22.0]]:
			var hc := head_pos + Vector2.from_angle(heading) * float(c[0]) * k
			danger_cache.append(Vector3(hc.x, hc.y, float(c[1]) * k))
	# (sf98) The box round all of it, and the plates' centres and radii.
	plate_c.resize(PLATE_COUNT)
	plate_r.resize(PLATE_COUNT)
	for p in range(PLATE_COUNT):
		plate_c[p] = plate_point(p)
		plate_r[p] = plate_radius(p)
	var lo := spine[0]
	var hi := spine[0]
	for q in spine:
		lo = lo.min(q)
		hi = hi.max(q)
	hit_box = Rect2(lo, hi - lo).grow(60.0 * k)
	for v: Vector3 in danger_cache:
		hit_box = hit_box.merge(Rect2(v.x - v.z, v.y - v.z, v.z * 2.0, v.z * 2.0))
	cols_x0 = hit_box.position.x
	var ncol := int(hit_box.size.x / COL) + 1
	cols.resize(ncol)
	for c in range(ncol): cols[c] = PackedInt32Array()
	for di in range(danger_cache.size()):
		var v: Vector3 = danger_cache[di]
		for c in range(clampi(int((v.x - v.z - cols_x0) / COL), 0, ncol - 1), clampi(int((v.x + v.z - cols_x0) / COL), 0, ncol - 1) + 1):
			cols[c].append(di)

## (sf98) Could the segment from..to (with `pad`) touch it at all?
func near(from: Vector2, to: Vector2, pad: float = 0.0) -> bool:
	return not (minf(from.x, to.x) > hit_box.end.x + pad or maxf(from.x, to.x) < hit_box.position.x - pad or minf(from.y, to.y) > hit_box.end.y + pad or maxf(from.y, to.y) < hit_box.position.y - pad)

## (sf98) Does the segment a..b pass within r of c? (No call per test: the quick box first.)
static func seg_within(c: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	if minf(a.x, b.x) > c.x + r or maxf(a.x, b.x) < c.x - r or minf(a.y, b.y) > c.y + r or maxf(a.y, b.y) < c.y - r: return false
	return Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) < r * r

## Half the body's width at fraction f from neck (0) to tail (1).
func half_width(f: float) -> float:
	var w := 42.0 + 9.0 * sin(clampf(f / 0.3, 0.0, 1.0) * PI * 0.5)
	w *= 1.0 - 0.86 * smoothstep(0.35, 1.0, f)
	return w * k

func depth_scale(d: float) -> float:
	return lerpf(0.34, 1.0, d)

func plate_index(i: int) -> int:
	return int((0.1 + i * 0.068) * (spine.size() - 1))

func plate_point(i: int) -> Vector2:
	return spine[plate_index(i)]

func plate_radius(i: int) -> float:
	var j := plate_index(i)
	return half_width(float(j) / (spine.size() - 1)) * depth_scale(spine_d[j])

## --- state for the game --------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

## Is plate i in the open window right now? It sweeps along the spine, back and forth.
func in_window(i: int) -> bool:
	var span := PLATE_COUNT - WINDOW_FROM - OPEN_PLATES
	var step := int(clock / OPEN_STEP) % (2 * span)
	var start := WINDOW_FROM + (step if step <= span else 2 * span - step)
	return i >= start and i < start + OPEN_PLATES

func exposed_any() -> bool:
	for e in exposed:
		if float(e) > 0.0: return true
	return false

func weak_radius() -> float:
	return 30.0 * k

## What to aim at: the bared flesh nearest the ship, else the nearest plate, else the head.
func weak_point() -> Vector2:
	var best := head_pos
	var best_d := INF
	var any := exposed_any()
	for i in range(PLATE_COUNT):
		if any != (float(exposed[i]) > 0.0): continue
		if spine_d[plate_index(i)] < 0.8: continue
		var p := plate_point(i)
		var d := p.distance_squared_to(ship)
		if d < best_d:
			best_d = d
			best = p
	return best

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not active() or not near(from, to): return false
	for i in range(PLATE_COUNT):
		if float(exposed[i]) <= 0.0: continue
		if seg_within(plate_c[i], from, to, plate_r[i] * 1.2): return true
	return false

## A player shot against its armour: 1 plate hit, 2 plate broken, 3 blocked by its body, 0 miss.
func shoot(from: Vector2, to: Vector2, damage: float) -> int:
	if not active() or not near(from, to): return 0
	for i in range(PLATE_COUNT):
		if float(exposed[i]) > 0.0 or spine_d[plate_index(i)] < 0.8: continue
		if seg_within(plate_c[i], from, to, plate_r[i] * 1.05):
			plate_hp[i] = float(plate_hp[i]) - damage
			crack[i] = 0.12
			if float(plate_hp[i]) <= 0.0:
				exposed[i] = EXPOSE_TIME if in_window(i) else BROKEN_TIME
				events.append("plate:%d" % i)
				return 2
			return 1
	var n := cols.size()
	var x0 := minf(from.x, to.x)
	var x1 := maxf(from.x, to.x)
	var y0 := minf(from.y, to.y)
	var y1 := maxf(from.y, to.y)
	for c in range(clampi(int((x0 - cols_x0) / COL), 0, n - 1), clampi(int((x1 - cols_x0) / COL), 0, n - 1) + 1):
		for di in cols[c]:
			var v: Vector3 = danger_cache[di]
			if x0 > v.x + v.z or x1 < v.x - v.z or y0 > v.y + v.z or y1 < v.y - v.z: continue
			var cc := Vector2(v.x, v.y)
			if Geometry2D.get_closest_point_to_segment(cc, from, to).distance_squared_to(cc) < v.z * v.z: return 3
	return 0

func body_hit(p: Vector2, pad: float) -> bool:
	if not active() or not near(p, p, pad): return false
	for v: Vector3 in danger_cache:
		if p.distance_to(Vector2(v.x, v.y)) < v.z + pad: return true
	return false

func hit() -> void:
	hurt = 0.25

## Points the head will pass in the next `seconds` (for the autopilot).
func ahead_points(seconds: float) -> Array:
	var out: Array = []
	var p: PackedVector2Array = pending if phase.ends_with("_tell") and not pending.is_empty() else route
	var s0: float = 0.0 if phase.ends_with("_tell") else route_s
	var speed: float = pending_speed if phase.ends_with("_tell") else route_speed
	var s := s0
	var end := minf(s0 + speed * seconds, path_len(p))
	# At most about 40 points (the autopilot checks every one of them many times a frame).
	var step := maxf(36.0, (end - s0) / 40.0)
	while s < end:
		out.append(path_at(p, s))
		s += step
	return out

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.85 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.6, 1.5 - 0.12 * stage) * pace()

func next_attack() -> String:
	var order: Array = ["sweep", "lunge"]
	if stage == 2: order = ["sweep", "flash", "lunge"]
	elif stage >= 3 and stage <= 4: order = ["sweep", "lunge", "constrict", "flash"]
	elif stage >= 5: order = ["sweep", "constrict", "lunge", "flash", "sweep", "constrict"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func begin(next: String) -> void:
	phase = next
	ptime = 0.0

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: nothing.
func cut_short() -> void:
	match phase:
		"sweep_tell", "constrict_tell", "sweep", "constrict", "lunge_tell", "lunge", "flash_tell", "flash":
			# It turns off onto a slow cruise from where it is, slowing as it recovers.
			var speed := route_speed
			pending = PackedVector2Array()
			lane_on = false
			volleys = 0
			end_attack()
			route_speed = speed

func step(delta: float, fraction: float, ship_local: Vector2) -> void:
	clock += delta
	ptime += delta
	timer += delta
	events.clear()
	fraction_left = fraction
	ship = ship_local
	hurt = maxf(0.0, hurt - delta)
	for i in range(PLATE_COUNT):
		crack[i] = maxf(0.0, float(crack[i]) - delta)
		if float(exposed[i]) > 0.0:
			exposed[i] = float(exposed[i]) - delta
			if float(exposed[i]) <= 0.0:
				exposed[i] = 0.0
				plate_hp[i] = plate_max
				regrow[i] = 0.0
		regrow[i] = move_toward(float(regrow[i]), 1.0, delta * 2.5)
		# A window of plates along its spine stands open, the glowing flesh bare, moving along it
		# (sf71); they all close for its super attack.
		if active():
			if super_on or ambush: exposed[i] = 0.0
			elif in_window(i): exposed[i] = EXPOSE_TIME
			elif float(exposed[i]) > BROKEN_TIME: exposed[i] = 0.0 if float(plate_hp[i]) > 0.0 else BROKEN_TIME
	var jaw_goal := 0.08 + 0.05 * sin(clock * 1.7)
	var frill_goal := 0.2
	# (Its super attack was ended from outside: it cruises again.)
	if phase in ["ambush_dive", "ambush_tell", "ambush", "ambush_wait"] and not ambush: end_attack()
	match phase:
		"enter":
			if follow(delta):
				events.append("roar")
				begin("roar")
			if route_s > path_len(route) - 300.0: frill_goal = 1.0
		"roar":
			jaw_goal = 1.0
			frill_goal = 1.0
			idle_drift(delta)
			if ptime >= 0.9:
				begin("idle")
				timer = -idle_time()
		"idle":
			if follow(delta): idle_route()
			if timer >= 0.0 and not ambush:
				start(next_attack())
		"sweep_tell", "constrict_tell":
			brake(delta)
			jaw_goal = 0.55
			frill_goal = 1.0
			if ptime >= tell_time():
				route = pending
				route_s = 0.0
				route_speed = pending_speed
				route_d0 = 1.0
				route_d1 = 1.0
				pending = PackedVector2Array()
				events.append("charge")
				begin(phase.trim_suffix("_tell"))
		"sweep":
			jaw_goal = 0.7
			frill_goal = 0.8
			if follow(delta): end_attack()
		"constrict":
			jaw_goal = 0.35
			frill_goal = 1.0
			if bite_s > 0.0 and route_s < bite_s and route_s + route_speed * delta >= bite_s:
				events.append("bite")
			if bite_s > 0.0 and absf(route_s - bite_s) < 90.0: jaw_goal = 1.0
			if follow(delta): end_attack()
		"lunge_tell":
			# It swings round to the right edge and lines up with the ship; the lane locks
			# 0.3 s before it lunges.
			jaw_goal = 0.6
			frill_goal = 1.0
			if follow(delta): pass
			var tell := 1.05 * pace()
			if ptime < tell - 0.3:
				lane_y = clampf(ship.y, TOP + 40.0, FLOOR - 40.0)
			lane_on = true
			if ptime >= tell:
				set_route(head_pos, heading, [Vector2(head_pos.x - 160.0, lane_y), Vector2(-900.0, lane_y), Vector2(-1020.0, 430.0), Vector2(0.0, 480.0), Vector2(900.0, 430.0), Vector2(880.0, 0.0), Vector2(470.0, -20.0)], 1250.0 + 40.0 * stage, 1.0)
				events.append("lunge")
				begin("lunge")
		"lunge":
			jaw_goal = 1.0 if head_pos.x > LEFT - 60.0 and head_pos.x < RIGHT and ptime < 1.2 else 0.2
			if ptime > 1.2: lane_on = false
			if follow(delta):
				lane_on = false
				end_attack()
		"flash_tell":
			idle_drift(delta)
			glow_boost = move_toward(glow_boost, 1.0, delta * 2.0)
			frill_goal = 1.0
			if ptime >= 0.75 * pace():
				volleys = 3 + (1 if stage >= 5 else 0)
				volley_t = 0.35
				begin("flash")
		"flash":
			idle_drift(delta)
			dark = move_toward(dark, 1.0, delta * 3.0)
			jaw_goal = 0.85
			frill_goal = 1.0
			volley_t -= delta
			if volleys > 0 and volley_t <= 0.0:
				events.append("orbs")
				volleys -= 1
				volley_t = 0.62
			if volleys == 0 and ptime >= 2.8: end_attack()
		"ambush_dive":
			frill_goal = 1.0
			follow(delta)
			if not on_screen(head_pos, 80.0): next_ambush()
		"ambush_tell":
			# The last strike's body swims on out of sight while the next lane follows the ship.
			follow(delta)
			frill_goal = 1.0
			# (sf93) Held while its twin strikes: no lane until the twin has gone.
			if hold:
				ptime = 0.0
				pending = PackedVector2Array()
			if ptime < ambush_tell - AMBUSH_LOCK: aim_ambush()
			if ptime >= ambush_tell and route_s >= path_len(route) - 0.01: strike_ambush()
		"ambush":
			jaw_goal = 1.0
			frill_goal = 1.0
			# (Out of sight between the X's two strikes it swims round twice as fast.)
			route_speed = ambush_speed() * (2.0 if ambush_side == "x" and not on_screen(head_pos, 140.0) else 1.0)
			follow(delta)
			# Once its head has left the screen, the next lane may show.
			if route_s >= ambush_out: next_ambush()
		"ambush_wait":
			# (The twin, out of sight: its last strike's body swims on out of view.)
			follow(delta)
		"ambush_home":
			route_speed = move_toward(route_speed, 420.0, delta * 2600.0)
			# Back in sight, the super attack is over (it swims on home as it recovers).
			if on_screen(head_pos, -60.0) and not ambush_done:
				ambush_done = true
				events.append("ambush_done")
			if follow(delta): end_attack()
		"recover":
			if follow(delta): idle_route()
			route_speed = move_toward(route_speed, 135.0 + 8.0 * stage, delta * 900.0)
			if ptime >= 0.6:
				begin("idle")
				timer = -idle_time()
	if phase != "flash": dark = move_toward(dark, 0.0, delta * 1.5)
	if phase not in ["flash", "flash_tell"]: glow_boost = move_toward(glow_boost, 0.0, delta * 1.5)
	jaw = move_toward(jaw, jaw_goal, delta * (6.0 if jaw_goal > jaw else 3.0))
	frill = move_toward(frill, frill_goal, delta * 3.0)
	var want_flip := clampf(cos(heading) * 3.0, -1.0, 1.0)
	flip = move_toward(flip, want_flip, delta * 5.0)
	push_trail()
	rebuild_spine()
	# (While a path is marked the autopilot reads all of it, as a player reads the whole mark.)
	ahead_cache = ahead_points(4.0 if phase.ends_with("_tell") else 1.6)

## Where the head is about to swim (the autopilot reads this many times a frame).
var ahead_cache: Array = []

## Keeps swimming slowly round the deep while it does something else.
func idle_drift(delta: float) -> void:
	route_speed = move_toward(route_speed, 120.0, delta * 400.0)
	if follow(delta): idle_route()

func end_attack() -> void:
	idle_route()
	begin("recover")

func tell_time() -> float:
	if phase.begins_with("constrict"): return 1.15 * pace()
	return 1.1 * pace()

func start(kind: String) -> void:
	match kind:
		"sweep":
			var stop: Array = start_brake()
			# A great U through your side of the screen: in along one line, round the far end,
			# back along another, your ship between them.
			var gap := 150.0
			var ya := clampf(ship.y - gap, TOP + 40.0, FLOOR - 40.0)
			var yb := clampf(ship.y + gap, TOP + 40.0, FLOOR - 40.0)
			if yb - ya < 220.0:
				if ya <= TOP + 40.5: yb = ya + 260.0
				else: ya = yb - 260.0
			if rng.randf() < 0.5:
				var t := ya
				ya = yb
				yb = t
			var turn_x := clampf(ship.x - 230.0, LEFT + 150.0, -380.0)
			pending = make_path(stop[0], stop[1], [Vector2(80.0, ya), Vector2(turn_x + 90.0, ya), Vector2(turn_x - 60.0, (ya + yb) * 0.5), Vector2(turn_x + 90.0, yb), Vector2(80.0, yb), Vector2(420.0, yb * 0.5), Vector2(520.0, 0.0)])
			pending_speed = 640.0 + 30.0 * stage
			begin("sweep_tell")
		"lunge":
			# Round to the right edge, facing left, level with the ship.
			var y := clampf(ship.y, TOP + 40.0, FLOOR - 40.0)
			lane_y = y
			set_route(head_pos, heading, [Vector2(560.0, clampf(y - 120.0, TOP + 20.0, FLOOR - 20.0)), Vector2(600.0, y), Vector2(520.0, y)], 520.0, 1.0)
			begin("lunge_tell")
		"flash":
			begin("flash_tell")
		"constrict":
			var stop: Array = start_brake()
			ring_r = 235.0
			ring_c = Vector2(clampf(ship.x, LEFT + ring_r + 10.0, -60.0), clampf(ship.y, TOP + ring_r - 10.0, FLOOR - ring_r + 10.0))
			var way: Array = [ring_c + Vector2(ring_r + 60.0, -40.0)]
			var turns := 1.9
			var steps := 30
			for j in range(steps + 1):
				var a := float(j) / steps
				var r := lerpf(ring_r, 125.0, a)
				way.append(ring_c + Vector2.from_angle(-a * turns * TAU) * r)
			way.append(ring_c + Vector2(40.0, 10.0))
			way.append(ring_c + Vector2(-20.0, 30.0))
			way.append(Vector2(ring_c.x + 260.0, ring_c.y * 0.5 + 40.0))
			way.append(Vector2(480.0, 0.0))
			pending = make_path(stop[0], stop[1], way)
			# Where the head reaches the middle (the bite).
			bite_s = -1.0
			var nearest := INF
			var bite_at: Vector2 = ring_c + Vector2(40.0, 10.0)
			for i in range(pending.size() / 2, pending.size()):
				var dd: float = pending[i].distance_to(bite_at)
				if dd < nearest:
					nearest = dd
					bite_s = i * ROUTE_STEP
			pending_speed = 560.0 + 20.0 * stage
			begin("constrict_tell")

## --- AMBUSH (its super attack) ----------------------------------------------------------
## How far along the strike's path its head leaves the screen.
var ambush_out := 0.0
var ambush_done := false
## (sf93) The twin: only ever in AMBUSH, out of sight waiting ("ambush_wait") until game.gd sends
## it in (twin_strike), and it strikes from the side across the first one's strike.
var twin := false
## (Set by game.gd on the first one while the twin's strike is under way: its next lane waits.)
var hold := false
const TWIN_SIDES := {"right": "top", "top": "right", "bottom": "right", "left": "bottom"}
const TWIN_TELL := 0.85

## Sets this rig up as the twin: out of sight off the right edge, waiting.
func start_twin() -> void:
	twin = true
	ambush = true
	pending = PackedVector2Array()
	head_pos = Vector2(RIGHT + AMBUSH_MARGIN + 900.0, 0.0)
	heading = PI
	depth = 1.0
	trail.clear()
	trail_d.clear()
	for i in range(int((BODY_LEN + NECK + 60.0) * k / TRAIL_STEP), 0, -1):
		trail.append(head_pos + Vector2(i * TRAIL_STEP, 0))
		trail_d.append(depth)
	set_route(head_pos, heading, [head_pos + Vector2(-20.0, 0.0), head_pos + Vector2(-40.0, 0.0)], 1000.0, 1.0)
	begin("ambush_wait")

## The twin's strike across `main_side` (the first one's): its lane shows now and follows the ship.
func twin_strike(main_side: String) -> bool:
	if phase != "ambush_wait" or not TWIN_SIDES.has(main_side): return false
	ambush_side = TWIN_SIDES[main_side]
	ambush_tell = TWIN_TELL * pace()
	begin("ambush_tell")
	aim_ambush()
	return true

## Is a (local) point on screen (grown by `pad`)?
static func on_screen(p: Vector2, pad: float) -> bool:
	return p.x > LEFT - pad and p.x < RIGHT + pad and p.y > TOP - pad and p.y < FLOOR + pad

func ambush_speed() -> float:
	return 2000.0 + 50.0 * stage

func start_ambush() -> void:
	var mid: Array = ["top", "bottom"]
	if rng.randf() < 0.5: mid.reverse()
	# (sf93) With its twin striking across each, one of the top and bottom strikes is left out.
	ambush_plan = ["right", mid[0], "left" if stage >= 3 else "right", "x"]
	ambush_done = false
	pending = PackedVector2Array()
	lane_on = false
	volleys = 0
	# It dives away off the right edge, out of sight; the first lane shows once its head is gone.
	var out := Vector2(RIGHT + AMBUSH_MARGIN, clampf(head_pos.y * 0.5, TOP, FLOOR))
	set_route(head_pos, heading, [out, out + Vector2((BODY_LEN + NECK + 60.0) * k, 0.0)], 1900.0, 1.0)
	begin("ambush_dive")

## The next strike's tell (or home, after the last).
func next_ambush() -> void:
	if twin:
		# The twin waits out of sight for its next call.
		begin("ambush_wait")
		return
	if ambush_plan.is_empty():
		# Home: round off the right edge and back into view low down, then a slow loop up on the
		# right, so its body is in view (and its plates can be shot) as it recovers.
		set_route(head_pos, heading, [Vector2(RIGHT + AMBUSH_MARGIN + 60.0, 170.0), Vector2(RIGHT - 60.0, 160.0), Vector2(200.0, 140.0), Vector2(80.0, 40.0), Vector2(200.0, -70.0), Vector2(430.0, -20.0)], route_speed, 1.0)
		begin("ambush_home")
		return
	ambush_side = ambush_plan.pop_front()
	var n := 4 - ambush_plan.size()
	ambush_tell = [0.85, 0.7, 0.65, 0.85][clampi(n - 1, 0, 3)]
	# (From behind: a longer tell.)
	if ambush_side == "left": ambush_tell += 0.25
	ambush_tell *= pace()
	begin("ambush_tell")
	aim_ambush()

## The lane follows the ship (until it locks).
func aim_ambush() -> void:
	ambush_lock = Vector2(clampf(ship.x, LEFT + 60.0, RIGHT - 60.0), clampf(ship.y, TOP + 40.0, FLOOR - 40.0))
	pending = ambush_path(ambush_side, ambush_lock)
	pending_speed = ambush_speed()
	ambush_entry = pending[0]

## How far from p along d until it is AMBUSH_MARGIN outside the screen.
static func ray_out(p: Vector2, d: Vector2) -> float:
	var t := INF
	if d.x > 0.001: t = minf(t, (RIGHT + AMBUSH_MARGIN - p.x) / d.x)
	if d.x < -0.001: t = minf(t, (LEFT - AMBUSH_MARGIN - p.x) / d.x)
	if d.y > 0.001: t = minf(t, (FLOOR + AMBUSH_MARGIN - p.y) / d.y)
	if d.y < -0.001: t = minf(t, (TOP - AMBUSH_MARGIN - p.y) / d.y)
	return t

## A strike's path through the lock point: straight across from its edge, on out of sight until its
## body has left the screen. The X: down from the top right, round out of sight, and down from the
## top left, both through the lock point.
func ambush_path(side: String, at: Vector2) -> PackedVector2Array:
	var tail := (BODY_LEN + NECK + 60.0) * k
	var d := Vector2.LEFT
	match side:
		"left": d = Vector2.RIGHT
		"top": d = Vector2.DOWN
		"bottom": d = Vector2.UP
		"x":
			var a := Vector2(-1.0, 0.62).normalized()
			var b := Vector2(1.0, 0.62).normalized()
			var a_in := at - a * ray_out(at, -a)
			var a_out := at + a * ray_out(at, a)
			var b_in := at - b * ray_out(at, -b)
			var b_out := at + b * ray_out(at, b)
			var loop_x := LEFT - AMBUSH_MARGIN - 60.0
			var pts := PackedVector2Array([a_in, at, a_out, a_out + a * 150.0, Vector2(loop_x, FLOOR + AMBUSH_MARGIN), Vector2(loop_x, TOP - AMBUSH_MARGIN), b_in - b * 150.0, b_in, at, b_out, b_out + b * 150.0])
			return resample(catmull(pts), ROUTE_STEP)
	var from := at - d * ray_out(at, -d)
	var to := at + d * ray_out(at, d)
	return resample(PackedVector2Array([from, to, to + d * tail]), ROUTE_STEP)

## It bursts in: out of sight it is already at its edge, its body straight out behind it.
func strike_ambush() -> void:
	route = pending
	route_s = 0.0
	route_speed = ambush_speed()
	route_d0 = 1.0
	route_d1 = 1.0
	depth = 1.0
	head_pos = route[0]
	var d: Vector2 = (route[1] - route[0]).normalized()
	heading = d.angle()
	trail.clear()
	trail_d.clear()
	for i in range(int((BODY_LEN + NECK + 60.0) * k / TRAIL_STEP), 0, -1):
		trail.append(head_pos - d * (i * TRAIL_STEP))
		trail_d.append(1.0)
	# Where its head leaves the screen (the next lane may show then).
	ambush_out = path_len(route)
	for i in range(route.size() - 1, 0, -1):
		var p: Vector2 = route[i]
		if p.x > LEFT - 80.0 and p.x < RIGHT + 80.0 and p.y > TOP - 80.0 and p.y < FLOOR + 80.0:
			ambush_out = i * ROUTE_STEP + 80.0
			break
	if ambush_side == "x": ambush_out = path_len(route) - 0.01
	pending = PackedVector2Array()
	events.append("lunge")
	begin("ambush")

## Is a strike's lane showing (for the tests)?
func ambush_lane() -> bool:
	return phase == "ambush_tell" and not pending.is_empty()

## --- drawing -------------------------------------------------------------------------------
static func body_colour(rig: RefCounted, up: float, d: float, lit: bool) -> Color:
	var back: Color = BACKS[rig.form]
	var belly: Color = BELLIES[rig.form]
	var c: Color = (belly * 0.62).lerp(back * 1.45, clampf(up * 0.5 + 0.5, 0.0, 1.0))
	c = c.lerp(FOG, (1.0 - d) * 0.9)
	if lit: c = c.lerp(Color(1.4, 1.5, 1.5), 0.35)
	c.a = 1.0
	return c

static func draw(n: Node2D, rig: RefCounted, flash_t: float) -> void:
	if rig.mesh == null: rig.mesh = FlatMesh.new()
	var m: FlatMesh = rig.mesh
	var k: float = rig.k
	# Under the serpent: the sea going dark while its photophores blaze, and the final form's aura.
	if rig.dark > 0.01:
		m.quad(Vector2(LEFT, TOP - 30.0), Vector2(RIGHT, TOP - 30.0), Vector2(RIGHT, FLOOR + 80.0), Vector2(LEFT, FLOOR + 80.0), Color(0.0, 0.02, 0.05, 0.74 * rig.dark))
	m.flush(n)
	if rig.stage >= 5 and not rig.twin:
		Evolution.aura(n, rig.head_pos, 240.0 * k, Color(0.45, 0.8, 1.0), rig.clock, Evolution.sprout(n.evolve_age))
	if rig.hit_box.intersects(Rect2(-820,-510,1640,1020)):
		draw_flat(n,rig,flash_t)

## Both Ambush lanes stay above both bodies, including when either serpent is offscreen.
class WarningLayer extends Node2D:
	var marks := FlatMesh.new()
	func _draw() -> void:
		var boss = get_parent()
		boss.leviathan.draw_warnings(marks,boss.leviathan)
		if is_instance_valid(boss.lev_twin):
			boss.leviathan.draw_warnings(marks,boss.lev_twin.leviathan)
		marks.flush(self)

## Over the 3D serpent: halos round its eyes, bubbles from its gills, and the
## warnings (the path it is about to swim, the lunge lane).
static func draw_top(n: Node2D, rig: RefCounted, view: Node2D) -> void:
	if rig.mesh == null: rig.mesh = FlatMesh.new()
	var m: FlatMesh = rig.mesh
	var k: float = rig.k
	var d: float = rig.depth
	var glow: Color = GLOWS[rig.form]
	var sp: PackedVector2Array = rig.spine
	# (Its bare flesh has no halo since sf89: Jim, "dont make it circle ... just make the body
	# highlighted". The 3D body lights up along its open plates instead.)
	var hunting: bool = rig.phase.ends_with("_tell") or rig.phase in ["sweep", "lunge", "constrict"]
	var iris: Color = Color(1.0, 0.35, 0.2) if hunting else glow
	var hs: float = k * rig.depth_scale(d)
	for s in [1.0, -1.0]:
		var ep: Vector2 = view.head_point(Vector3(54.0, 13.0, 30.0 * s))
		m.soft(ep, 24.0 * hs, Color(iris, 0.3 * d))
	if rig.phase in ["flash", "flash_tell"] or rig.glow_boost > 0.1:
		m.soft(view.head_point(Vector3(96.0, -22.0, 0.0)), 34.0 * hs, Color(glow, 0.6 * rig.glow_boost))
	for b in range(6):
		var t := fposmod(rig.clock * 0.7 + b / 6.0, 1.0)
		var p: Vector2 = view.head_point(Vector3(-44.0, -6.0, 36.0)) + Vector2(sin(t * 9.0 + b) * 8.0, -t * 90.0)
		m.disc(p, (1.5 + 2.5 * t) * k, Color(0.75, 1.0, 1.0, 0.45 * (1.0 - t) * d))
	draw_warnings(m, rig)
	m.flush(n)

static func draw_flat(n: Node2D, rig: RefCounted, flash_t: float) -> void:
	var m: FlatMesh = rig.mesh
	var lit: bool = flash_t > 0.0 or rig.hurt > 0.18
	var sp: PackedVector2Array = rig.spine
	var sd: PackedFloat32Array = rig.spine_d
	var count := sp.size()
	var glow: Color = GLOWS[rig.form]
	var tang := PackedVector2Array()
	var nrm := PackedVector2Array()
	var hw := PackedFloat32Array()
	tang.resize(count)
	nrm.resize(count)
	hw.resize(count)
	for i in range(count):
		var t: Vector2 = (sp[maxi(i - 1, 0)] - sp[mini(i + 1, count - 1)])
		t = t.normalized() if t.length() > 0.001 else Vector2.from_angle(rig.heading)
		tang[i] = t
		nrm[i] = t.orthogonal()
		var f := float(i) / (count - 1)
		hw[i] = rig.half_width(f) * rig.depth_scale(sd[i]) * (1.0 + 0.035 * sin(rig.clock * 3.0 - f * 12.0))
	draw_fins(n, rig, sp, sd, nrm, hw, tang)
	m.flush(n)
	draw_ribbon(n, rig, sp, sd, nrm, hw, lit)
	draw_plates(n, rig, sp, sd, tang, nrm, hw, lit)
	draw_lights(m, rig, sp, sd, tang, nrm, hw, glow)
	m.flush(n)
	draw_head(m, n, rig, lit, glow)
	m.flush(n)

## Low swept sails follow the spine. Their roots sit inside the textured body.
static func draw_fins(n: Node2D, rig: RefCounted, sp: PackedVector2Array, sd: PackedFloat32Array, nrm: PackedVector2Array, hw: PackedFloat32Array, tang: PackedVector2Array) -> void:
	var last := sp.size()-1
	for i in range(4,last,7):
		var outward: Vector2 = nrm[i] if nrm[i].y<0 else -nrm[i]
		var height := hw[i]*(1.05 if rig.form==1 else .80)*(1.0+.065*sin(rig.clock*4-i*.3))
		var base := sp[i]+outward*hw[i]*.72
		var pose := Transform2D(tang[i],-outward,base)
		var span := hw[i]*2.0
		n.draw_set_transform_matrix(pose)
		n.draw_texture_rect(SAIL,Rect2(-span*.7,-height,span,height),false,Color.WHITE.lerp(FOG,(1.-sd[i])*.87))
	for side in [-1.0,1.0]:
		var tail: Vector2 = tang[last].rotated(side*(.38+.07*sin(rig.clock*4.0)))
		n.draw_set_transform_matrix(Transform2D(tail,tail.orthogonal()*side,sp[last]))
		n.draw_texture_rect(SAIL,Rect2(-55*rig.k,-13*rig.k,58*rig.k,16*rig.k),false,Color("#89a6a6").lerp(FOG,(1.-sd[last])*.87))
	n.draw_set_transform(Vector2.ZERO)

## The body: one textured ribbon, three vertices across, lit from above as it curls. Its
## triangle indices and texture coordinates never change, so they are built once.
var ribbon_idx := PackedInt32Array()
var ribbon_uvs := PackedVector2Array()
var ribbon_pts := PackedVector2Array()
var ribbon_cols := PackedColorArray()

static func draw_ribbon(n: Node2D, rig: RefCounted, sp: PackedVector2Array, sd: PackedFloat32Array, nrm: PackedVector2Array, hw: PackedFloat32Array, lit: bool) -> void:
	var count := sp.size()
	if rig.ribbon_uvs.size() != count * 3:
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for i in range(count):
			var u: float = i * SPINE_STEP / 284.0
			uv.append(Vector2(u, 0.0))
			uv.append(Vector2(u, 0.5))
			uv.append(Vector2(u, 1.0))
		for i in range(count - 1):
			var a := i * 3
			var b := a + 3
			for q in range(2):
				ix.append_array(PackedInt32Array([a + q, b + q, b + q + 1, a + q, b + q + 1, a + q + 1]))
		rig.ribbon_uvs = uv
		rig.ribbon_idx = ix
		rig.ribbon_pts.resize(count * 3)
		rig.ribbon_cols.resize(count * 3)
	var pts: PackedVector2Array = rig.ribbon_pts
	var cols: PackedColorArray = rig.ribbon_cols
	var back: Color = Color.WHITE if rig.form==0 else Color("#d5deff")
	var belly: Color = Color("#a9c8ce") if rig.form==0 else Color("#acb2cf")
	var flashc := Color(1.4, 1.5, 1.5)
	var collar: Vector2 = rig.head_pos - Vector2.from_angle(rig.heading)*36.*rig.k*rig.depth_scale(rig.depth)
	var neck_offset: Vector2 = collar-sp[0]
	for i in range(count):
		var p: Vector2 = sp[i] + neck_offset*maxf(1.0-float(i)/3.,0.)
		var o: Vector2 = nrm[i] * hw[i]
		var t: float = clampf(-nrm[i].y * 0.5 + 0.5, 0.0, 1.0)
		var fog: float = (1.0 - sd[i]) * 0.9
		var c_top: Color = belly.lerp(back, t).lerp(FOG, fog)
		var c_bot: Color = belly.lerp(back, 1.0 - t).lerp(FOG, fog)
		if lit:
			c_top = c_top.lerp(flashc, 0.35)
			c_bot = c_bot.lerp(flashc, 0.35)
		c_top.a = 1.0
		c_bot.a = 1.0
		var j := i * 3
		pts[j] = p + o
		pts[j + 1] = p
		pts[j + 2] = p - o
		cols[j] = c_top
		cols[j + 1] = c_top.lerp(c_bot, 0.5) * 1.15
		cols[j + 2] = c_bot
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), rig.ribbon_idx, pts, cols, rig.ribbon_uvs, PackedInt32Array(), PackedFloat32Array(), SCALES.get_rid())

## The armour plates: one textured batch; regrowing plates swell back in.
static func draw_plates(n: Node2D, rig: RefCounted, sp: PackedVector2Array, sd: PackedFloat32Array, tang: PackedVector2Array, nrm: PackedVector2Array, hw: PackedFloat32Array, lit: bool) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var k: float = rig.k
	for i in range(PLATE_COUNT):
		if float(rig.exposed[i]) > 0.0: continue
		var j: int = rig.plate_index(i)
		var g: float = float(rig.regrow[i])
		var c: Vector2 = sp[j]
		var along: Vector2 = tang[j] * minf(42.0*k*rig.depth_scale(sd[j]), hw[j]*1.25) * g
		var across: Vector2 = nrm[j] * hw[j] * .98 * g
		var up: float = -nrm[j].y
		# Plates are lit like the body (bright on top, shadowed beneath) and sink into the fog.
		var fogf: float = (1.0 - sd[j]) * 0.8
		var ct: Color = Color(1.35, 1.4, 1.45).lerp(Color(1.0, 1.0, 1.0), 0.5 - 0.5 * up).lerp(FOG * 2.0, fogf)
		var cb: Color = Color(0.75, 0.8, 0.9).lerp(Color(1.0, 1.0, 1.0), 0.5 + 0.5 * up).lerp(FOG * 2.0, fogf)
		if float(rig.crack[i]) > 0.0:
			ct = ct.lerp(Color(1.6, 1.6, 1.6), 0.5)
			cb = cb.lerp(Color(1.6, 1.6, 1.6), 0.5)
		ct.a = 1.0
		cb.a = 1.0
		var q := pts.size()
		pts.append(c + along + across)
		pts.append(c - along + across)
		pts.append(c - along - across)
		pts.append(c + along - across)
		uvs.append(Vector2(1, 0))
		uvs.append(Vector2(0, 0))
		uvs.append(Vector2(0, 1))
		uvs.append(Vector2(1, 1))
		cols.append(ct)
		cols.append(ct)
		cols.append(cb)
		cols.append(cb)
		idx.append_array(PackedInt32Array([q, q + 1, q + 2, q, q + 2, q + 3]))
	if idx.is_empty(): return
	var tex: Texture2D = SCUTE
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

## Photophores down both flanks (a pulse runs along them; they blaze in the dark), cracks in
## damaged plates, and the glowing flesh under broken ones.
static func draw_lights(m: FlatMesh, rig: RefCounted, sp: PackedVector2Array, sd: PackedFloat32Array, tang: PackedVector2Array, nrm: PackedVector2Array, hw: PackedFloat32Array, glow: Color) -> void:
	var count := sp.size()
	var k: float = rig.k
	var boost: float = rig.glow_boost
	var light_col: Color = glow.lerp(Color.WHITE, 0.3 * boost)
	for i in range(3, count - 4, 4):
		var f := float(i) / (count - 1)
		var d: float = sd[i]
		var pulse := 0.5 + 0.5 * sin(rig.clock * 4.0 - f * 16.0)
		var a := (0.35 + 0.55 * pulse) * (0.3 + 0.7 * d) * (1.0 - 0.6 * f)
		var r: float = (2.6 + 1.4 * boost) * k * (0.34 + 0.66 * d)
		var dx: Vector2 = tang[i] * r
		var dy: Vector2 = nrm[i] * r
		var c := Color(light_col, clampf(a + boost * 0.4, 0.0, 1.0))
		for side: float in [0.5, -0.5]:
			var p: Vector2 = sp[i] + nrm[i] * hw[i] * side
			if boost > 0.05: m.soft(p, r * 5.0, Color(glow, 0.35 * boost * a))
			m.quad(p + dx, p + dy, p - dx, p - dy, c)
	for i in range(PLATE_COUNT):
		var j: int = rig.plate_index(i)
		var c: Vector2 = sp[j]
		if float(rig.exposed[i]) > 0.0:
			# The light follows the visible length and width of the swimming body.
			var beat := (0.82+0.18*sin(rig.clock*7.0))*sd[j]
			var flash := clampf(rig.hurt,0,.25)*2.0
			var pale := FLESH.lerp(Color("#ffe2df"),.34+flash)
			for jj in range(maxi(0,j-2),mini(count-1,j+2)):
				var fade_a := 1.0-absf(float(jj-j))*.44
				var fade_b := 1.0-absf(float(jj+1-j))*.44
				var v0 := nrm[jj]*hw[jj]*.84
				var v1 := nrm[jj+1]*hw[jj+1]*.84
				var mid_a := Color(pale,fade_a*beat*.95)
				var mid_b := Color(pale,fade_b*beat*.95)
				var rim_a := Color(FLESH,fade_a*beat*.38)
				var rim_b := Color(FLESH,fade_b*beat*.38)
				m.quad4(sp[jj]-v0,sp[jj+1]-v1,sp[jj+1],sp[jj],rim_a,rim_b,mid_b,mid_a)
				m.quad4(sp[jj],sp[jj+1],sp[jj+1]+v1,sp[jj]+v0,mid_a,mid_b,rim_b,rim_a)
		elif float(rig.plate_hp[i]) < rig.plate_max and float(rig.regrow[i]) > 0.99:
			# Cracks glowing through a damaged plate.
			var dmg: float = 1.0 - float(rig.plate_hp[i]) / rig.plate_max
			var n0: Vector2 = nrm[j] * hw[j]
			var t0: Vector2 = tang[j] * 12.0 * k
			m.polyline(PackedVector2Array([c - n0 * 0.8, c - n0 * 0.3 + t0 * 0.5, c + n0 * 0.1 - t0 * 0.3, c + n0 * 0.7 * dmg + t0 * 0.4]), 1.8, Color(1.0, 0.6, 0.75, 0.4 + 0.6 * dmg))

## The head: frills behind, the jaw and mouth, the painted head, then its eye, gills and bubbles.
static func draw_head(m: FlatMesh, n: Node2D, rig: RefCounted, lit: bool, glow: Color) -> void:
	var k: float = rig.k
	var d: float = rig.depth
	var hs: float = k * rig.depth_scale(d)
	var fl: float = rig.flip
	var sy: float = (-1.0 if fl < 0.0 else 1.0) * lerpf(.8,1.0,absf(fl))
	var hx := Transform2D(rig.heading, Vector2(hs, hs * sy), 0.0, rig.head_pos)
	var fogc: Color = Color.WHITE.lerp(FOG * 2.0, (1.0 - d) * 0.9)
	var tint: Color = fogc if rig.form==0 else fogc*Color("#d3e4ff")
	if lit: tint=tint.lightened(.25)
	tint.a = 1.0
	# The mouth's dark inside, glowing when it charges its orbs.
	var jaw_a: float = rig.jaw * 0.62
	var jaw_xf := Transform2D(0.0, JAW_PIVOT) * Transform2D(jaw_a, Vector2.ZERO) * Transform2D(0.0, -JAW_PIVOT)
	m.flush(n)
	n.draw_set_transform_matrix(hx * jaw_xf)
	n.draw_texture_rect(MANDIBLE,JAW_RECT,false,tint)
	n.draw_set_transform_matrix(hx)
	n.draw_texture_rect(CROWN,CROWN_RECT,false,tint)
	n.draw_set_transform(Vector2.ZERO)
	# The eye: a glowing iris with a slit pupil; it burns red while it hunts.
	var hunting: bool = rig.phase.ends_with("_tell") or rig.phase in ["sweep", "lunge", "constrict"]
	var iris: Color = Color(1.0, 0.35, 0.2) if hunting else glow
	var ep: Vector2 = hx * EYE
	# Tint the painted iris at its socket during a tell. Keep the skull detail visible at rest.
	if hunting:
		m.soft(ep,10.0*hs,Color(iris,.55*d))
		m.disc(ep,2.4*hs,Color(iris,d))
	# Bubbles streaming from its gills.
	for b in range(6):
		var t := fposmod(rig.clock * 0.7 + b / 6.0, 1.0)
		var p: Vector2 = hx * Vector2(-40, 10) + Vector2(sin(t * 9.0 + b) * 8.0, -t * 90.0)
		m.disc(p, (1.5 + 2.5 * t) * k, Color(0.75, 1.0, 1.0, 0.45 * (1.0 - t) * d))

## Warnings: the path it is about to swim (a red band as wide as its body, with arrows), and the
## lunge lane.
static func draw_warnings(m: FlatMesh, rig: RefCounted) -> void:
	var k: float = rig.k
	var blink := 0.5 + 0.5 * sin(rig.clock * 16.0)
	var path: PackedVector2Array = PackedVector2Array()
	var from_s := 0.0
	if rig.phase in ["sweep_tell", "constrict_tell", "ambush_tell"]:
		path = rig.pending
	elif rig.phase in ["sweep", "constrict", "ambush"]:
		path = rig.route
		from_s = rig.route_s
	if rig.phase == "ambush_tell":
		# The water churns where it will burst in.
		var e: Vector2 = rig.ambush_entry
		var at := Vector2(clampf(e.x, LEFT + 10.0, RIGHT - 10.0), clampf(e.y, TOP + 10.0, FLOOR + 30.0))
		m.glow(at, 90.0 * k, Color(0.55, 0.95, 1.0, 0.28 + 0.12 * blink))
		for j in range(3):
			var f: float = fposmod(rig.clock * 1.6 + j / 3.0, 1.0)
			m.arc(at, (16.0 + 70.0 * f) * k, 0.0, TAU, 20, 2.5, Color(0.8, 1.0, 1.0, 0.6 * (1.0 - f)))
		for j in range(6):
			var a: float = rig.clock * 2.0 + j * 1.7
			m.disc(at + Vector2(cos(a), sin(a * 1.3)) * 34.0 * k, (3.0 + 2.0 * sin(a * 3.0)) * k, Color(0.85, 1.0, 1.0, 0.5))
	if path.size() > 2:
		var half := 44.0 * k
		var i0 := int(from_s / ROUTE_STEP)
		# (An ambush lane burns brighter once it has locked.)
		var locked: bool = rig.phase == "ambush_tell" and rig.ptime >= rig.ambush_tell - AMBUSH_LOCK
		# (A path that leaves the screen and comes back, like the X, is marked in pieces.)
		var runs: Array = []
		var run := PackedVector2Array()
		for i in range(i0, path.size(), 4):
			var p: Vector2 = path[i]
			if p.x < LEFT - 60.0 or p.x > RIGHT + 60.0 or p.y < TOP - 60.0 or p.y > FLOOR + 80.0:
				if run.size() > 1: runs.append(run)
				run = PackedVector2Array()
				continue
			run.append(p)
		if run.size() > 1: runs.append(run)
		for centre: PackedVector2Array in runs:
			var hws := PackedFloat32Array()
			var cs := PackedColorArray()
			for i in range(centre.size()):
				hws.append(half)
				cs.append(Color(WARN, (0.08 + 0.06 * blink) * (1.8 if locked else 1.0)))
			m.ribbon(centre, hws, cs)
			for i in range(0, centre.size() - 1, 2):
				m.line(centre[i], centre[i + 1], 2.0, Color(1.0, 0.45, 0.35, 0.35 + 0.35 * blink))
			for i in range(3, centre.size() - 1, 6):
				var dirv: Vector2 = (centre[i + 1] - centre[i]).normalized()
				var p: Vector2 = centre[i]
				var sidev := dirv.orthogonal() * 12.0
				m.polyline(PackedVector2Array([p - dirv * 8.0 + sidev, p + dirv * 6.0, p - dirv * 8.0 - sidev]), 2.5, Color(1.0, 0.4, 0.3, 0.55 + 0.3 * blink))
	if rig.lane_on:
		var y: float = rig.lane_y
		var right: float = minf(rig.head_pos.x - 60.0, RIGHT)
		var h := 46.0 * k
		if rig.phase == "lunge_tell":
			m.quad(Vector2(LEFT, y - h), Vector2(right, y - h), Vector2(right, y + h), Vector2(LEFT, y + h), Color(WARN, 0.08 + 0.07 * blink))
			var x := LEFT
			while x < right:
				m.line(Vector2(x, y), Vector2(minf(x + 18.0, right), y), 2.0, Color(1.0, 0.45, 0.35, 0.35 + 0.35 * blink))
				x += 34.0
			for side in [-1.0, 1.0]:
				m.line(Vector2(LEFT, y + side * h), Vector2(right, y + side * h), 1.0, Color(1.0, 0.35, 0.3, 0.3))

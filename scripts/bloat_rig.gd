extends RefCounted
## BLOATMAW, the World 2 boss (redesigned from Jim's painting): a big round armoured puffer head
## of cracked sea-green stone plates over dark flesh, a crown of stone spikes, one huge cyan eye
## and a mouth full of fangs. It is painted in parts: the head, the hinged lower jaw and the
## iris; the game draws the pupil (it follows the ship), the glints and the eyelids, and bends
## the head and jaw as meshes so it can swell up into a round spiny ball.
## Its weak point is its great brow horn: its core glows through the cracks, and shots at the horn
## hurt it, except while it squints and charges (the glow goes out and the horn is solid stone).
## Attacks (in turn, faster as it weakens):
##   charge  its jaws gape, its row is marked, then it charges right across the screen and
##           comes back round from the right; (sf93) from sector 3 it turns round off the left
##           edge and charges back from behind along the ship's new row (marked again), then
##           comes back round from the right;
##   volley  its crown spikes light up one by one and launch high; they drop on marked spots;
##   puff    it swells into a spiny ball and bursts a ring of spikes (always with gaps), then
##           (sf93) a second ring a moment later filling the first one's gaps (sector 5: a third),
##           and deflates (sf93, Jim: "remove the dizzy time totally": it is no longer dizzy
##           after it, and never takes double damage);
##   gulp    (sector 3+) it gapes and sucks the water in, dragging the ship toward its mouth,
##           (sf93) spitting spikes at the ship along the pull.
## Super attack: MAELSTROM (it swells up and sprays a spiral of spikes, then deflates).
## It evolves: stone spikes sprout on its back sector by sector; from sector 3 its cracks and
## pores glow cyan; in sector 5 the ABYSSAL BLOATMAW is charred basalt split by lava, its eye red.
## Positions are boss-local: the entity sits on the head's centre (CENTER), scaled by k.
const Evolution = preload("res://scripts/evolution.gd")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
const BODIES := [preload("res://assets/bloat3-body1.png"), preload("res://assets/bloat3-body3.png"), preload("res://assets/bloat3-body5.png")]
const JAWS := [preload("res://assets/bloat3-jaw1.png"), preload("res://assets/bloat3-jaw3.png"), preload("res://assets/bloat3-jaw5.png")]
const IRISES := [preload("res://assets/bloat3-iris1.png"), preload("res://assets/bloat3-iris3.png"), preload("res://assets/bloat3-iris5.png")]
const RAGE_IRIS := preload("res://assets/bloat3-rage.png")
## Its fins, cut from the painting: they sway gently (faster as it swims, limp when dizzy).
## [textures by form, pivot (head sprite px), sprite origin (head sprite px), in front?, amplitude, speed, phase]
const FINS := [
	[[preload("res://assets/bloat3-tail1.png"), preload("res://assets/bloat3-tail3.png"), preload("res://assets/bloat3-tail5.png")], Vector2(427.0, 222.5), Vector2(412.5, 139.0), false, 0.3, 2.0, 0.0],
	[[preload("res://assets/bloat3-pelvic1.png"), preload("res://assets/bloat3-pelvic3.png"), preload("res://assets/bloat3-pelvic5.png")], Vector2(230.0, 419.5), Vector2(208.5, 409.0), true, 0.36, 3.1, 2.2],
	[[preload("res://assets/bloat3-pec1.png"), preload("res://assets/bloat3-pec3.png"), preload("res://assets/bloat3-pec5.png")], Vector2(268.0, 377.5), Vector2(250.5, 346.5), true, 0.3, 2.6, 1.0],
]
## The great brow horn at the front of its head (painted in 3D, scratchpad bloat/horn.py): its
## weak point. It turns to aim at the ship as it charges. Its core's light shows through the
## cracks (HORN_GLOW, tinted and faded in code).
const HORNS := [preload("res://assets/bloat3-horn1.png"), preload("res://assets/bloat3-horn3.png"), preload("res://assets/bloat3-horn5.png")]
const HORN_GLOW := preload("res://assets/bloat3-hornglow.png")
## Where the horn grows from (head sprite px) and its base in the horn sprite.
const HORN_PIVOT := Vector2(60.0, 140.5)
const HORN_BASE := Vector2(246.0, 170.0)
## Its centreline (horn sprite px) root to tip, with the radius at each point.
const HORN_LINE := [Vector2(246.0, 170.0), Vector2(213.8, 164.2), Vector2(182.7, 152.9), Vector2(152.5, 136.0), Vector2(123.3, 113.6), Vector2(95.2, 85.6), Vector2(68.0, 52.0)]
const HORN_R := [42.5, 36.8, 30.8, 24.7, 18.2, 11.2, 2.5]
## The horn's own direction in the painting (root to tip), as a head-sprite point.
const HORN_TIP := HORN_PIVOT + (Vector2(68.0, 52.0) - HORN_BASE)
const SHARDS := [preload("res://assets/bloat3-shard1.png"), preload("res://assets/bloat3-shard3.png"), preload("res://assets/bloat3-shard5.png")]
## Key points of the head sprite (492×460 px).
const SIZE := Vector2(492, 460)
const CENTER := Vector2(220.6, 235.1)
const EYE := Vector2(168.0, 167.5)
const EYE_R := Vector2(59.5, 41.0)
const IRIS_AT := Vector2(106.5, 124.5)
const PUPIL_REST := Vector2(148.0, 170.5)
const PUPIL_R := Vector2(18.0, 29.0)
const GLINTS := [[Vector2(168.0, 154.5), 9.0], [Vector2(125.0, 161.5), 5.5]]
const HINGE := Vector2(165.0, 275.5)
const JAW_AT := Vector2(5.0, 236.0)
const MOUTH := Vector2(114.0, 271.0)
const LIP := [Vector2(20.0, 278.0), Vector2(54.0, 277.5), Vector2(79.0, 253.5), Vector2(134.0, 244.5), Vector2(159.0, 256.0)]
## The crown spikes' tips (they light up for the volley and the shards fly from them).
const CROWN := [Vector2(20.0, 114.5), Vector2(119.0, 69.5), Vector2(264.0, 12.5), Vector2(374.0, 43.5), Vector2(474.0, 148.5)]
## The round core of the head (spikes trimmed off): its radius every 1/64 turn from the centre.
const CORE := [193.0, 191.7, 189.7, 187.1, 184.3, 181.6, 179.5, 178.1, 177.5, 177.8, 178.8, 180.5, 182.6, 185.0, 187.2, 189.1, 190.8, 192.2, 193.7, 195.2, 197.0, 198.9, 200.7, 202.3, 203.6, 204.6, 205.3, 206.0, 206.5, 206.9, 207.3, 207.4, 207.3, 207.0, 206.4, 205.2, 203.3, 200.5, 197.0, 193.0, 189.0, 185.4, 182.3, 179.5, 176.7, 174.1, 172.0, 170.8, 170.9, 172.4, 174.5, 176.7, 178.4, 179.6, 180.5, 181.8, 183.5, 185.7, 188.1, 190.3, 192.0, 193.1, 193.6, 193.6]
const CORE_MEAN := 190.0
## Puffed up, the core swells into a ball this big (sprite px).
const BALL_R := 208.0
## The stone spike sprite (its base and tip), used for the shards and the sprouting spines.
const SHARD_BASE := Vector2(48.0, 76.0)
const SHARD_TIP := Vector2(114.0, 3.0)
## Evolution growths [x, y, angle_deg, size, from_stage, piece]: stone spikes on its back.
const HEAD_GROWTHS := [
	[352.7, 124.2, -40, 0.42, 2, "spike"], [382.7, 294.1, 20, 0.42, 2, "spike"],
	[397.9, 203.8, -10, 0.42, 3, "spike"],
	[326.9, 361.7, 50, 0.42, 4, "spike"], [263.0, 77.0, -75, 0.42, 4, "spike"],
	[265.3, 401.9, 75, 0.5, 5, "spike"], [398.3, 250.6, 5, 0.5, 5, "spike"],
]
const SCALES := [0.66, 0.71, 0.76, 0.81, 0.86]
## Timings (seconds). Readable tells; the attacks follow quickly (harder, not longer).
const CHARGE_TELL := 1.0
const CHARGE_SPEED := 1250.0
const RETURN_SPEED := 900.0
const VOLLEY_TELL := 1.0
const SHARD_FLIGHT := 1.05
const PUFF_TELL := 1.1
const PUFF_HOLD := 0.3
const DEFLATE_TIME := 0.6
const GULP_TELL := 0.7
## (sf93) The charge back from behind: its tell (longer: it comes from out of sight), and the
## gulp's spikes (one every GULP_SPIT s, by sector).
const BACK_TELL := 1.15
const GULP_SPIT := [0.5, 0.5, 0.45, 0.4, 0.34]
const LID := Color("0b1418")
const CYAN := Color(0.45, 1.0, 0.92)
const LAVA := Color(1.0, 0.55, 0.18)

var stage := 1
var k := 0.66
var phase := "enter"
var timer := 0.0
var clock := 0.0
var events: Array[String] = []
var attack_index := 0
var arrived := false
var fraction_left := 1.0
## Where the pupil looks (unit vector toward the ship, set by the game).
var look := Vector2.LEFT
## 0..1 states the drawing and the contact tests share.
var gape := 0.0
var swell := 0.0
var squint := 0.0
var rage := 0.0
var tired := 0.0
## Blinking: time to the next blink, time since the current one began (<0: none), and blinks
## left in this run (it sometimes blinks twice).
var blink_wait := 1.5
var blink_t := -1.0
var blinks_left := 0
var inhale := 0.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## Fin beat (runs faster while it charges or swims back).
var fin_clock := 0.0
## The brow horn's turn from its painted angle (radians); it aims at the ship when it charges.
var horn_turn := 0.0
## The whole fish tilts (radians, about the head's centre) so its horn points at the ship in every
## attack; it rights itself between attacks.
var tilt := 0.0
## Charge: the head's offset while it charges across and comes back round.
var shift := Vector2.ZERO
## (sf93) Which way it faces: 1 (left, as painted) or -1 while it charges back from behind. The
## game mirrors the boss's node to draw it; its contact and weak-point tests mirror the query
## (ext()), and points it gives the game are mirrored with ext() too.
var facing := 1.0
var spit_timer := 0.0
var left_x := -1000.0
var right_x := 300.0
## The row it charges along (boss-local y of the band's middle) — set when the tell locks on.
var charge_y := 0.0
## Crown spikes lit for the volley (0..1 each), and the volley's landing marks (screen points,
## time to impact).
var crown_glow := PackedFloat32Array([0, 0, 0, 0, 0])
var marks: Array = []
## Puffed-up spines: out (growing with the swell) until the burst fires them.
var needles_out := true
var rings_left := 0
var ring_timer := 0.0
## MAELSTROM (its super attack, run by the game): puffed up, spraying spikes.
var maelstrom := false
## Which sprites it wears (0 plain, 1 glowing scars, 2 abyssal); set while drawing.
var form := 0
## Mesh grids of the head and jaw (sprite px), built once.
var body_grid := PackedVector2Array()
var body_index := PackedInt32Array()
var jaw_grid := PackedVector2Array()
var jaw_index := PackedInt32Array()
## The head grid in polar form round CENTER (unit direction, radius, core radius that way),
## worked out once so the swelling head costs no trigonometry per frame.
var body_dir := PackedVector2Array()
var body_r := PackedFloat32Array()
var body_rc := PackedFloat32Array()
var body_uv := PackedVector2Array()
var body_cols := PackedColorArray()
var body_pts := PackedVector2Array()

func configure(value: int) -> void:
	stage = clampi(value, 1, 5)
	k = SCALES[stage - 1]
	form = [0, 0, 1, 1, 2][stage - 1]
	phase = "enter"
	timer = 0.0
	var built := grid(SIZE, 24.0)
	body_grid = built[0]
	body_index = built[1]
	body_dir.clear()
	body_r.clear()
	body_rc.clear()
	body_uv.clear()
	for q in body_grid:
		var d: Vector2 = q - CENTER
		var r := d.length()
		body_dir.append(d / r if r > 0.001 else Vector2.ZERO)
		body_r.append(r)
		body_rc.append(core_radius(atan2(d.y, d.x)))
		body_uv.append(q / SIZE)
	body_pts.resize(body_grid.size())
	body_cols.resize(body_grid.size())
	var jaw_size: Vector2 = Vector2(JAWS[0].get_size())
	built = grid(jaw_size, 20.0)
	jaw_grid = built[0]
	jaw_index = built[1]

static func grid(size: Vector2, cell: float) -> Array:
	var cols := int(ceil(size.x / cell))
	var rows := int(ceil(size.y / cell))
	var pts := PackedVector2Array()
	for j in range(rows + 1):
		for i in range(cols + 1):
			pts.append(Vector2(minf(i * cell, size.x), minf(j * cell, size.y)))
	var idx := PackedInt32Array()
	for j in range(rows):
		for i in range(cols):
			var a := j * (cols + 1) + i
			idx.append_array([a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1])
	return [pts, idx]

## --- size and shape ---------------------------------------------------------------------------
func size() -> float:
	return k

func puff() -> float:
	return smoothstep(0.0, 1.0, swell)

## Radius of the head's round core in direction `a` (sprite px).
func core_radius(a: float) -> float:
	var t := fposmod(a, TAU) / TAU * 64.0
	var i := int(t) % 64
	var f := t - floorf(t)
	return lerpf(float(CORE[i]), float(CORE[(i + 1) % 64]), f)

## Sprite point → boss-local position: the head swells into a ball (the core stretches round,
## everything outside it is pushed out), breathes, and moves with its charge.
func warp(p: Vector2) -> Vector2:
	var d := p - CENTER
	var s := puff()
	if s > 0.001:
		var r := d.length()
		if r > 0.001:
			var rc := core_radius(atan2(d.y, d.x))
			var target := lerpf(rc, BALL_R, s)
			var nr := pow(r / rc, 1.0 - 0.2 * s) * target if r <= rc else r - rc + target
			d = d / r * nr
	d.y *= 1.0 + 0.012 * sin(clock * 2.2)
	return d.rotated(tilt) * k + shift

## The whole head grid through the warp (the same as warp() on each point, without the trig).
func warp_body(shake: Vector2) -> PackedVector2Array:
	var s := puff()
	var breath := 1.0 + 0.012 * sin(clock * 2.2)
	var e := 1.0 - 0.2 * s
	var off := shift + shake
	var tc := cos(tilt)
	var ts := sin(tilt)
	for i in range(body_r.size()):
		var r: float = body_r[i]
		var nr := r
		if s > 0.001 and r > 0.001:
			var rc: float = body_rc[i]
			var target := lerpf(rc, BALL_R, s)
			nr = pow(r / rc, e) * target if r <= rc else r - rc + target
		var d: Vector2 = body_dir[i] * nr
		d.y *= breath
		body_pts[i] = Vector2(d.x * tc - d.y * ts, d.x * ts + d.y * tc) * k + off
	return body_pts

## The lower jaw's sprite point (jaw pixels) → head sprite point, swung open about the hinge.
func jaw_point(q: Vector2) -> Vector2:
	return HINGE + (q + JAW_AT - HINGE).rotated(jaw_angle())

func jaw_angle() -> float:
	return -0.42 * gape

func local(p: Vector2) -> Vector2:
	return warp(p)

## A boss-local point as seen on screen (mirrored while it faces right), and back.
func ext(p: Vector2) -> Vector2:
	return Vector2(p.x * facing, p.y)

## The screen's far edge on the side it charges toward (boss-local, its own frame).
func far_x() -> float:
	return left_x if facing > 0.0 else -right_x

## --- the horn (its weak point) -------------------------------------------------------------
func eye_offset() -> Vector2:
	return warp(EYE)

## A horn-sprite point → boss-local (it grows from the brow and turns with horn_turn).
func horn_point(q: Vector2) -> Vector2:
	return warp(HORN_PIVOT) + (q - HORN_BASE).rotated(horn_turn) * k

## Where to aim: the thick of the horn, just clear of its root.
func weak_point() -> Vector2:
	return ext(horn_point(HORN_LINE[1]))

func weak_radius() -> float:
	return float(HORN_R[1]) * 1.1 * k

func guarded() -> bool:
	return squint > 0.55 or not active()

## (Dizzy, taking double damage, until sf93; never now.)
func exhausted() -> bool:
	return false

## A shot anywhere on the horn (a chain of tapering capsules along its centreline).
## (sf98) The horn's points and the box round them, worked out once per step (every player shot
## asks; ~140 a frame each worked out all seven points).
var _horn := PackedVector2Array()
var _horn_box := Rect2()
var _horn_clock := -1.0
func horn_cache() -> void:
	if _horn_clock == clock and _horn.size() == HORN_LINE.size(): return
	_horn_clock = clock
	_horn.resize(HORN_LINE.size())
	for i in range(HORN_LINE.size()): _horn[i] = horn_point(HORN_LINE[i])
	var lo := _horn[0]
	var hi := _horn[0]
	for p in _horn:
		lo = lo.min(p)
		hi = hi.max(p)
	_horn_box = Rect2(lo, hi - lo).grow(float(HORN_R[0]) * k + 6.0)

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if guarded(): return false
	from = ext(from)
	to = ext(to)
	horn_cache()
	if minf(from.x, to.x) > _horn_box.end.x or maxf(from.x, to.x) < _horn_box.position.x or minf(from.y, to.y) > _horn_box.end.y or maxf(from.y, to.y) < _horn_box.position.y: return false
	var a := _horn[0]
	for i in range(1, HORN_LINE.size()):
		var b := _horn[i]
		var pair := Geometry2D.get_closest_points_between_segments(from, to, a, b)
		var t: float = clampf((pair[1] - a).length() / maxf(1.0, (b - a).length()), 0.0, 1.0)
		if pair[0].distance_to(pair[1]) < lerpf(float(HORN_R[i - 1]), float(HORN_R[i]), t) * k + 4.0: return true
		a = b
	return false

## The glow of its core through the horn's cracks: out while it squints (guarded), blazing
## while it is dizzy, flaring when hit, flickering when it is nearly beaten.
func core_light() -> float:
	var light := (0.8 + 0.2 * sin(clock * 3.0)) * (1.0 - smoothstep(0.25, 0.6, squint))
	if phase == "dizzy": light = 1.0 + 0.3 * sin(clock * 9.0)
	light += hurt * 2.0
	if fraction_left < 0.3 and fposmod(clock * 2.3 + sin(clock * 7.1), 1.7) < 0.14: light *= 0.35
	return light

func active() -> bool:
	return arrived and phase != "enter"

func hit() -> void:
	hurt = 0.25

## Its eye glows in the dark trench (dimmer as it squints, flickering when it is nearly beaten).
func eye_light() -> float:
	var light := (0.85 + 0.15 * sin(clock * 3.0)) * (1.0 - 0.7 * squint)
	if fraction_left < 0.3 and fposmod(clock * 2.3 + sin(clock * 7.1), 1.7) < 0.14: light *= 0.3
	return light

## --- contact ---------------------------------------------------------------------------------
func body_center() -> Vector2:
	return warp(CENTER)

func body_radius() -> float:
	return lerpf(CORE_MEAN * 0.86, BALL_R * 0.86, puff()) * k

func mouth_offset() -> Vector2:
	return warp(MOUTH.lerp(jaw_point(Vector2(90, 40)), 0.4 * gape))

func bite_center() -> Vector2:
	return warp(Vector2(70, 285).lerp(jaw_point(Vector2(60, 60)), 0.5))

func bite_radius() -> float:
	return 70.0 * k

## Contact circles [centre, radius], boss-local: the head (or ball), the jaw and the horn.
func hide_circles(with_horn: bool = true) -> Array:
	var out := [[body_center(), body_radius()]]
	var jaw_mid := jaw_point(Vector2(85, 80))
	out.append([warp(jaw_mid), 62.0 * k])
	if with_horn:
		for i in [1, 2, 3, 4, 5]:
			out.append([horn_point(HORN_LINE[i]), float(HORN_R[i]) * 0.9 * k])
	return out

func body_hit(from: Vector2, to: Vector2, padding: float) -> bool:
	if not active(): return false
	from = ext(from)
	to = ext(to)
	for c in hide_circles():
		if Geometry2D.get_closest_point_to_segment(c[0], from, to).distance_to(c[0]) < c[1] + padding: return true
	return false

## The band of rows its hide covers (boss-local y), for the charge warning.
## (The horn counts only for the charge, when it points along the row; the rest of the time the
## tilting horn is left out, so the clear strip beside it is judged by its head.)
func band() -> Vector2:
	var top := INF
	var bottom := -INF
	for c in hide_circles(charging()):
		top = minf(top, c[0].y - c[1])
		bottom = maxf(bottom, c[0].y + c[1])
	return Vector2(top, bottom)

## Is it in a charge (or its tell), either way?
func charging() -> bool:
	return phase in ["charge_tell", "charge", "back_tell", "back"]

## Heights the head's centre may take (it stays on screen).
func safe_band() -> Vector2:
	var r := body_radius()
	return Vector2(118.0 + r * 0.55, 602.0 - r * 0.55)

## Nudges a height so a strip at least GAP px tall stays clear above or below its hide.
const GAP := 150.0
func keep_gap(y: float) -> float:
	var b := band()
	var top_ok := 112.0 + GAP - b.x
	var bottom_ok := 608.0 - GAP - b.y
	if y >= top_ok or y <= bottom_ok: return y
	return top_ok if top_ok - y < y - bottom_ok else bottom_ok

## How hard the gulp drags the ship toward its mouth (px/s at full breath).
func pull_speed() -> float:
	return 115.0 + 18.0 * stage

## --- behaviour ---------------------------------------------------------------------------------
func pace() -> float:
	return 0.8 if fraction_left < 0.35 else 1.0

func idle_time() -> float:
	return [2.0, 1.85, 1.7, 1.55, 1.4][stage - 1] * pace()

func order() -> Array:
	match stage:
		1: return ["volley", "charge", "puff"]
		2: return ["volley", "charge", "puff", "charge"]
		5: return ["volley", "charge", "gulp", "charge", "puff"]
	return ["volley", "charge", "gulp", "puff"]

func blink_length() -> float:
	return 0.5 if phase == "dizzy" else 0.22

## How far the lids are drawn shut: the squint, or a blink (shut and open again).
func lid() -> float:
	var b := 0.0
	if blink_t >= 0.0:
		b = sin(PI * clampf(blink_t / blink_length(), 0.0, 1.0))
		b = minf(1.0, b * 1.25)
	return maxf(squint, b)

## The idle jaw: a slow chew (a little open, a little shut).
func breathe_gape() -> float:
	return 0.11 + 0.11 * sin(clock * 1.9) + 0.03 * sin(clock * 5.3)

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func volley_count() -> int:
	return [3, 4, 4, 5, 5][stage - 1]

func ring_count() -> int:
	return 12 + 2 * stage

## Is the head steering onto the ship's row (the charge tell, the gulp)?
func tracking() -> bool:
	return (phase == "charge_tell" and timer < CHARGE_TELL * pace() - 0.4) or (phase == "back_tell" and timer < BACK_TELL * pace() - 0.4) or phase == "gulp_tell"

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a charge under way.
func cut_short() -> void:
	match phase:
		"charge_tell", "volley_tell", "puff_tell", "puff_hold", "deflate", "gulp_tell", "gulp":
			rings_left = 0
			needles_out = true
			begin("idle", 0.6)
		"back_tell":
			# (Out of sight off the left: it comes back round from the right instead.)
			facing = 1.0
			shift.x = right_x + CENTER.x * k + 80.0
			begin("return")

func step(delta: float, fraction: float, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	fraction_left = fraction
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	hurt = maxf(0.0, hurt - delta)
	fin_clock += delta * (3.2 if phase in ["charge", "back", "return", "enter"] else (1.8 if phase in ["gulp", "charge_tell", "back_tell"] else 1.0)) * (1.0 - 0.6 * tired)
	for m in marks: m.t -= delta
	marks = marks.filter(func(m): return m.t > -0.25)
	var gape_goal := 0.0
	var swell_goal := 0.0
	var squint_goal := 0.0
	var rage_goal := 0.0
	var inhale_goal := 0.0
	var glow_goal := -1
	match phase:
		"enter":
			if arrived:
				events.append("ready")
				begin("idle", idle_time())
		"idle":
			# At rest its jaw works slowly open and shut, as if it were breathing.
			gape_goal = breathe_gape()
			if maelstrom:
				swell_goal = 1.0
				gape_goal = 0.6
				rage_goal = 1.0
			elif timer >= 0.0:
				start(order()[attack_index % order().size()])
				attack_index += 1
		"charge_tell":
			# Jaws creak open and the eye narrows; the row is marked; then it charges.
			gape_goal = 0.35 + 0.15 * sin(clock * 30.0)
			rage_goal = 1.0
			squint_goal = 0.35
			if timer >= CHARGE_TELL * pace():
				events.append("charge")
				begin("charge")
		"charge":
			gape_goal = 1.0
			rage_goal = 1.0
			squint_goal = 1.0
			shift.x -= CHARGE_SPEED * delta
			if shift.x + (SIZE.x - CENTER.x) * k < left_x - 60.0:
				events.append("chomp")
				if stage >= 3:
					# (sf93) It turns round out of sight and comes back from behind: just off the left
					# edge, facing right (its own frame mirrored), its new row marked.
					facing = -1.0
					shift.x = -left_x + CENTER.x * k + 80.0
					events.append("turn")
					begin("back_tell")
				else:
					# Round again from the right.
					shift.x = right_x + CENTER.x * k + 80.0
					begin("return")
		"back_tell":
			gape_goal = 0.35 + 0.15 * sin(clock * 30.0)
			rage_goal = 1.0
			squint_goal = 0.35
			if timer >= BACK_TELL * pace():
				events.append("charge")
				begin("back")
		"back":
			gape_goal = 1.0
			rage_goal = 1.0
			squint_goal = 1.0
			# (Its own frame is mirrored: on across the screen to the right.)
			shift.x -= CHARGE_SPEED * delta
			if shift.x + (SIZE.x - CENTER.x) * k < -right_x - 60.0:
				events.append("chomp")
				facing = 1.0
				shift.x = right_x + CENTER.x * k + 80.0
				begin("return")
		"return":
			squint_goal = 0.3
			shift.x = move_toward(shift.x, 0.0, RETURN_SPEED * delta)
			if shift.x <= 0.0:
				shift.x = 0.0
				begin("idle", idle_time())
		"volley_tell":
			gape_goal = breathe_gape()
			glow_goal = int(timer / (VOLLEY_TELL * pace()) * 5.0)
			if timer >= VOLLEY_TELL * pace():
				events.append("volley")
				begin("idle", idle_time() + 0.3)
		"puff_tell":
			swell_goal = 1.0
			rage_goal = 1.0
			if timer >= PUFF_TELL * pace(): begin("puff_hold")
		"puff_hold":
			swell_goal = 1.0
			rage_goal = 1.0
			if timer >= PUFF_HOLD:
				events.append("burst")
				needles_out = false
				# (sf93) A second ring (sector 5: a third) fills the gaps.
				rings_left = 2 if stage >= 5 else 1
				ring_timer = 0.35
				begin("deflate")
		"deflate":
			swell_goal = 0.0
			if rings_left > 0:
				ring_timer -= delta
				if ring_timer <= 0.0:
					events.append("burst2" if rings_left % 2 == 1 else "burst")
					rings_left -= 1
					ring_timer = 0.35
			# (No longer dizzy after it, sf93: straight back to its rest.)
			if timer >= DEFLATE_TIME and rings_left <= 0:
				needles_out = true
				begin("idle", idle_time())
		"gulp_tell":
			gape_goal = 1.0
			rage_goal = 1.0
			if timer >= GULP_TELL * pace():
				events.append("gulp")
				begin("gulp")
		"gulp":
			gape_goal = 1.15
			rage_goal = 1.0
			inhale_goal = 1.0
			# (sf93) Spikes spat along the pull.
			spit_timer -= delta
			if spit_timer <= 0.0 and timer > 0.3:
				spit_timer = GULP_SPIT[stage - 1] * pace()
				events.append("spit")
			if timer >= 2.2 + 0.2 * stage:
				events.append("chomp")
				begin("idle", idle_time())
	# Blinks now and then when calm.
	# It blinks every few seconds (a slow, heavy blink when dizzy; never mid-charge or puffed up).
	var can_blink: bool = active() and not maelstrom and phase not in ["charge_tell", "charge", "back_tell", "back", "puff_tell", "puff_hold"]
	if blink_t >= 0.0:
		blink_t += delta
		if blink_t >= blink_length():
			blink_t = -1.0
			if blinks_left > 0:
				blinks_left -= 1
				blink_wait = 0.12
	blink_wait -= delta
	if blink_wait <= 0.0 and blink_t < 0.0:
		if can_blink:
			blink_t = 0.0
			blinks_left = 1 if int(clock * 7.0) % 3 == 0 else 0
		blink_wait = 2.2 + fposmod(clock * 1.37, 2.2)
	gape = move_toward(gape, gape_goal, delta * (9.0 if gape_goal < gape else 3.5))
	swell = move_toward(swell, swell_goal, delta * (1.0 / (PUFF_TELL * pace()) if swell_goal > swell else 1.0 / DEFLATE_TIME))
	# Its horn stays lit all fight (a charge only narrows its eye): it squints shut only for its
	# super attack.
	squint_goal = 1.0 if super_on else minf(squint_goal, 0.4)
	squint = move_toward(squint, squint_goal, delta * 8.0)
	rage = move_toward(rage, rage_goal, delta * (4.0 if rage_goal > rage else 3.0))
	tired = move_toward(tired, 1.0 if phase == "dizzy" else 0.0, delta * 3.0)
	inhale = move_toward(inhale, inhale_goal, delta * 2.5)
	# In every attack the whole fish tilts so its horn points at the ship (the horn is fixed on its
	# brow); between attacks it rights itself, rocking gently.
	var tilt_goal := 0.05 * sin(clock * 1.3)
	if attacking():
		var axis := (HORN_TIP - HORN_PIVOT).angle()
		tilt_goal = clampf(wrapf(look.angle() - axis, -PI, PI), -1.0, 1.0)
	tilt = move_toward(tilt, tilt_goal, delta * (3.2 if attacking() else 1.6))
	horn_turn = tilt
	for i in range(5):
		var lit := 1.0 if i <= glow_goal and phase == "volley_tell" else 0.0
		crown_glow[i] = move_toward(crown_glow[i], lit, delta * (6.0 if lit > 0.0 else 2.0))

## Is it in one of its attacks (from the tell on)? It tilts its horn at the ship then.
func attacking() -> bool:
	return maelstrom or phase in ["charge_tell", "charge", "back_tell", "back", "volley_tell", "puff_tell", "puff_hold", "deflate", "gulp_tell", "gulp"]

func start(attack: String) -> void:
	match attack:
		"volley":
			events.append("marks")
			begin("volley_tell")
		"charge":
			begin("charge_tell")
			events.append("brace")
		"puff":
			needles_out = true
			begin("puff_tell")
		"gulp":
			begin("gulp_tell")

## The super attack ends: it deflates (no longer dizzy after it, sf93).
func end_maelstrom() -> void:
	maelstrom = false
	needles_out = false
	begin("deflate")

## The spine directions of the puffed-up ball (none over its mouth).
func needle_angles() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := ring_count()
	var mouth_a := (MOUTH - CENTER).angle()
	for i in range(n):
		var a := -PI + (i + 0.5) * TAU / n
		if absf(wrapf(a - mouth_a, -PI, PI)) < 0.3: continue
		out.append(a)
	return out

## Where spine `a` sticks out of the ball (boss-local root).
func needle_root(a: float) -> Vector2:
	return warp(CENTER + Vector2.from_angle(a) * core_radius(a) * 0.9)

## --- drawing -------------------------------------------------------------------------------
## Back to front: the charge warning, sprouting spines, the head, the jaw, the spines of the
## ball, the eye; then the crown glow, the gulp current and the volley marks.
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var k: float = rig.k
	var stage: int = rig.stage
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	rig.form = [0, 0, 1, 1, 2 if grow > 0.5 else 1][stage - 1]
	var form: int = rig.form
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var shake: Vector2 = Vector2(sin(rig.clock * 61.0), cos(rig.clock * 53.0)) * (2.5 * rig.inhale + (2.0 if rig.phase == "puff_hold" else 0.0))
	n.draw_set_transform(Vector2.ZERO)
	if rig.charging(): draw_charge_band(n, rig)
	if stage >= 5:
		Evolution.aura(n, rig.body_center(), rig.body_radius() * 1.4, Color(1.0, 0.35, 0.15), rig.clock, grow)
	# Stone spikes sprouting on its back, and the spines of the ball pushing out as it swells
	# (behind the head): one textured batch.
	var spikes := [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	for g in HEAD_GROWTHS:
		if int(g[4]) > stage: continue
		var amt: float = grow if int(g[4]) == 5 else 1.0
		if amt <= 0.01: continue
		var root: Vector2 = rig.warp(Vector2(g[0], g[1]))
		shard_quad(spikes, root + shake, Vector2.from_angle(deg_to_rad(float(g[2])) + rig.tilt), float(g[3]) * k * 0.9 * amt, tint)
	var s: float = rig.puff()
	if rig.needles_out and s > 0.2:
		var out := smoothstep(0.2, 0.9, s)
		for a in rig.needle_angles():
			shard_quad(spikes, rig.needle_root(a) + shake, Vector2.from_angle(a + rig.tilt), 0.62 * k * out, tint)
	if not spikes[3].is_empty():
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), spikes[3], spikes[0], spikes[2], spikes[1], PackedInt32Array(), PackedFloat32Array(), SHARDS[form].get_rid())
	# The tail fin (behind), the head and the jaw as bent meshes, then the fins in front.
	for f in FINS:
		if not f[3]: draw_fin(n, rig, f, form, shake, tint)
	rig.body_cols.fill(tint)
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), rig.body_index, rig.warp_body(shake), rig.body_cols, rig.body_uv, PackedInt32Array(), PackedFloat32Array(), BODIES[form].get_rid())
	mesh(n, rig, JAWS[form], rig.jaw_grid, rig.jaw_index, true, shake, tint)
	for f in FINS:
		if f[3]: draw_fin(n, rig, f, form, shake, tint)
	draw_horn(n, rig, form, shake, tint)
	draw_eye(n, rig, shake, flash)
	var fm := FlatMesh.new()
	draw_crown(fm, rig, shake)
	if rig.inhale > 0.02: draw_current(fm, rig)
	draw_marks(fm, n, rig)
	fm.flush(n)

## The great horn: the stone, then its core's light through the cracks (cyan, or lava for the
## abyssal form), a halo round it while it glows.
static func draw_horn(n: Node2D, rig: RefCounted, form: int, shake: Vector2, tint: Color) -> void:
	var k: float = rig.k
	var root: Vector2 = rig.warp(HORN_PIVOT) + shake
	var glow: float = rig.core_light()
	var col := LAVA if form == 2 else CYAN
	if glow > 0.02:
		var halo := FlatMesh.new()
		for i in [1, 2, 3]:
			halo.soft(rig.horn_point(HORN_LINE[i]) + shake, float(HORN_R[i]) * k * 2.1, Color(col.r, col.g, col.b, 0.22 * minf(glow, 1.3)))
		halo.flush(n)
	n.draw_set_transform(root, rig.horn_turn, Vector2(k, k))
	n.draw_texture(HORNS[form], -HORN_BASE, tint)
	if glow > 0.02:
		n.draw_texture(HORN_GLOW, -HORN_BASE, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, clampf(glow, 0.0, 1.0)))
	n.draw_set_transform(Vector2.ZERO)

## A fin swaying about its root (it droops when the fish is dizzy).
static func draw_fin(n: Node2D, rig: RefCounted, f: Array, form: int, shake: Vector2, tint: Color) -> void:
	var tex: Texture2D = f[0][form]
	var pivot: Vector2 = f[1]
	var beat: float = sin(rig.fin_clock * float(f[5]) + float(f[6]))
	var angle: float = float(f[4]) * beat + 0.3 * rig.tired + rig.tilt
	var root: Vector2 = rig.warp(pivot) + shake
	# It flexes as it beats: a little longer on the down-stroke, a little shorter on the up-stroke.
	var flex: float = 1.0 + 0.07 * beat * (1.0 - rig.tired)
	n.draw_set_transform(root, angle, Vector2(rig.k * flex, rig.k * (2.0 - flex)))
	n.draw_texture(tex, f[2] - pivot, tint)
	n.draw_set_transform(Vector2.ZERO)

## A stone spike sprite as a quad in a batch [points, uvs, colours, indices].
static func shard_quad(batch: Array, root: Vector2, dir: Vector2, scale: float, tint: Color) -> void:
	var rot := dir.angle() - (SHARD_TIP - SHARD_BASE).angle()
	var size := Vector2(SHARDS[0].get_size())
	var i: int = batch[0].size()
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		batch[0].append(root + ((c * size - SHARD_BASE) * scale).rotated(rot))
		batch[1].append(c)
		batch[2].append(tint)
	batch[3].append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))

static func shard(n: Node2D, tex: Texture2D, root: Vector2, dir: Vector2, scale: float, tint: Color) -> void:
	var rot := dir.angle() - (SHARD_TIP - SHARD_BASE).angle()
	n.draw_set_transform(root, rot, Vector2(scale, scale))
	n.draw_texture(tex, -SHARD_BASE, tint)
	n.draw_set_transform(Vector2.ZERO)

## A stone spike spinning round its own long axis like a drill bit as it flies: a cone of the
## boss's stone with spiral grooves that wind down toward the point as it turns, a lit edge on top
## and a shadowed one below. Colours by form: 0 sea-green stone, 1 with glowing cyan grooves,
## 2 charred basalt with lava in the grooves.
const DRILL_STONE := [Color("7fa598"), Color("6f9a92"), Color("4a4043")]
const DRILL_DARK := [Color("20383a"), Color("1c3438"), Color("140e10")]
const DRILL_GROOVE := [Color("12262a"), Color("5ff0e0"), Color("ff7a28")]
static func drill(m: RefCounted, root: Vector2, dir: Vector2, length: float, half_w: float, spin: float, form: int) -> void:
	# (m is a FlatMesh: the game gathers every spike into one batch.)
	var d := dir.normalized()
	var side := d.orthogonal()
	var tip := root + d * length
	var stone: Color = DRILL_STONE[form]
	var dark: Color = DRILL_DARK[form]
	# The cone: shadowed underside, lit top, with a rounded collar at its root.
	m.tri(root - side * (half_w + 1.5), root + side * (half_w + 1.5), tip + d * 1.5, Color(0.02, 0.04, 0.05))
	m.tri3(root - side * half_w, root, tip, stone.lightened(0.25), stone, stone.lightened(0.1))
	m.tri3(root, root + side * half_w, tip, stone, dark, dark)
	# Spiral grooves: slanted bands that march toward the point as it spins.
	var bands := 5
	var groove: Color = DRILL_GROOVE[form]
	for k in range(bands):
		var t := fposmod(float(k) / bands + spin / TAU, 1.0)
		var t2 := minf(1.0, t + 0.07)
		var w1 := half_w * (1.0 - t)
		var w2 := half_w * (1.0 - t2)
		var a1 := root + d * length * t
		var a2 := root + d * length * t2
		var lean := d * half_w * 0.9
		m.quad(a1 - side * w1 + lean * (1.0 - t), a2 - side * w2 + lean * (1.0 - t2), a2 + side * w2, a1 + side * w1, groove)
	# A glint along the lit edge that flickers as the facets turn.
	var glint := 0.5 + 0.5 * sin(spin * 3.0)
	m.line(root - side * half_w * 0.75 + d * 2.0, tip - d * 3.0, 1.2, Color(1, 1, 1, 0.25 + 0.35 * glint))
	m.ellipse(root, half_w * 0.55, half_w * 0.55, 0.0, dark, dark)

## A sprite drawn as a bent mesh (every vertex through the rig's warp; the jaw also swings).
static func mesh(n: Node2D, rig: RefCounted, tex: Texture2D, grid_pts: PackedVector2Array, index: PackedInt32Array, is_jaw: bool, shake: Vector2, tint: Color) -> void:
	var pts := PackedVector2Array()
	pts.resize(grid_pts.size())
	var uvs := PackedVector2Array()
	uvs.resize(grid_pts.size())
	var size := Vector2(tex.get_size())
	for i in range(grid_pts.size()):
		var q: Vector2 = grid_pts[i]
		var p: Vector2 = rig.jaw_point(q) if is_jaw else q
		pts[i] = rig.warp(p) + shake
		uvs[i] = q / size
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(tint)
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), index, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

## A textured quad (sprite rect corners through the warp).
static func quad(n: Node2D, rig: RefCounted, tex: Texture2D, at: Vector2, shake: Vector2, col: Color) -> void:
	var size := Vector2(tex.get_size())
	var pts := PackedVector2Array([rig.warp(at) + shake, rig.warp(at + Vector2(size.x, 0)) + shake, rig.warp(at + size) + shake, rig.warp(at + Vector2(0, size.y)) + shake])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var cols := PackedColorArray([col, col, col, col])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())

## The eye: the painted iris (red when it rages), a pupil that follows the ship (a slit when it
## rages, rolling when it is dizzy), wet glints, and stone lids that close as it squints.
static func draw_eye(n: Node2D, rig: RefCounted, shake: Vector2, flash: float) -> void:
	var form: int = rig.form
	var tint := Color(1.5, 1.5, 1.5) if flash > 0.0 else Color.WHITE
	var rage: float = rig.rage if form < 2 else 0.0
	quad(n, rig, IRISES[form], IRIS_AT, shake, tint)
	if rage > 0.02: quad(n, rig, RAGE_IRIS, IRIS_AT, shake, Color(tint.r, tint.g, tint.b, rage))
	# The pupil: rests where it was painted (looking ahead) and follows the ship.
	var gaze: Vector2 = rig.look * Vector2(EYE_R.x * 0.42, EYE_R.y * 0.38)
	var rest := PUPIL_REST - EYE
	var at := EYE + rest.lerp(gaze, 0.8)
	if rig.tired > 0.01:
		at = at.lerp(EYE + Vector2(cos(rig.clock * 7.0), sin(rig.clock * 7.0)) * EYE_R * 0.4, rig.tired)
	var slit: float = 1.0 - 0.5 * rig.rage
	var rx: float = PUPIL_R.x * slit * (1.0 - 0.35 * rig.tired)
	var ry: float = PUPIL_R.y * (1.0 - 0.35 * rig.tired)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(20):
		var a := i * TAU / 20.0
		var e := Vector2(cos(a), sin(a))
		outer.append(rig.warp(at + e * Vector2(rx + 3.0, ry + 3.0)) + shake)
		inner.append(rig.warp(at + e * Vector2(rx, ry)) + shake)
	n.draw_colored_polygon(outer, Color(0.02, 0.2, 0.24, 0.8) if form < 2 else Color(0.3, 0.02, 0.02, 0.8))
	n.draw_colored_polygon(inner, Color(0.01, 0.03, 0.05))
	var s: float = k_of(rig)
	for g in GLINTS:
		var gp: Vector2 = rig.warp(g[0]) + shake
		n.draw_circle(gp, float(g[1]) * s * 1.6, Color(1, 1, 1, 0.18))
		n.draw_circle(gp, float(g[1]) * s, Color(1, 1, 1, 0.92))
	# Stone lids slide down and up over it as it squints (painted plate, slid over the eye).
	var u: float = rig.lid()
	# (Barely closed, the lid is a sliver too thin to draw.)
	if u > 0.1:
		var drop: float = EYE_R.y * 1.08 * u
		for side in [-1.0, 1.0]:
			var poly := PackedVector2Array()
			var uvs := PackedVector2Array()
			var edge_y: float = EYE.y + side * (EYE_R.y + 4.0) - side * drop
			for i in range(13):
				var t := i / 12.0
				var a: float = PI + t * PI if side < 0.0 else t * PI
				var p := EYE + Vector2(cos(a), sin(a)) * (EYE_R + Vector2(5, 5))
				if side < 0.0: p.y = minf(p.y, edge_y)
				else: p.y = maxf(p.y, edge_y)
				poly.append(rig.warp(p) + shake)
				uvs.append((p + Vector2(0, side * drop)) / SIZE)
			var cols := PackedColorArray()
			cols.resize(poly.size())
			cols.fill(tint * Color(0.8, 0.8, 0.8))
			# (Nearly open, the clipped lid can fold flat; skip a shape that will not triangulate.)
			if Geometry2D.triangulate_polygon(poly).is_empty(): continue
			n.draw_polygon(poly, cols, uvs, BODIES[form])
			var lip := PackedVector2Array()
			for i in range(1, 12): lip.append(poly[i])
			n.draw_polyline(lip, LID, 3.0 * s)

static func k_of(rig: RefCounted) -> float:
	return rig.k * (1.0 + 0.15 * rig.puff())

## The volley tell: its crown spikes light up one after another.
static func draw_crown(m: RefCounted, rig: RefCounted, shake: Vector2) -> void:
	var col := LAVA if rig.form == 2 else CYAN
	for i in range(5):
		var g: float = rig.crown_glow[i]
		if g <= 0.01: continue
		var p: Vector2 = rig.warp(CROWN[i]) + shake
		var r: float = 26.0 * rig.k * (0.85 + 0.15 * sin(rig.clock * 18.0 + i))
		m.disc(p, r * 1.8, Color(col.r, col.g, col.b, 0.14 * g))
		m.disc(p, r, Color(col.r, col.g, col.b, 0.35 * g))
		m.disc(p, r * 0.4, Color(1, 1, 1, 0.8 * g))

## The charge warning: a red band across the screen along the row it is about to charge.
static func draw_charge_band(n: Node2D, rig: RefCounted) -> void:
	var b: Vector2 = rig.band()
	var pulse: float = 0.5 + 0.5 * sin(rig.clock * 14.0)
	var telling: bool = rig.phase in ["charge_tell", "back_tell"]
	var alpha: float = (0.1 + 0.08 * pulse) if telling else 0.07
	var from_x: float = rig.far_x()
	n.draw_rect(Rect2(Vector2(from_x, b.x), Vector2(rig.shift.x + 40.0 - from_x, b.y - b.x)), Color(1.0, 0.25, 0.2, alpha))
	for y in [b.x, b.y]:
		n.draw_line(Vector2(from_x, y), Vector2(rig.shift.x, y), Color(1.0, 0.35, 0.3, 0.55 + 0.3 * pulse), 2.0)
	# Chevrons pointing the way it will charge.
	if telling:
		var mid: float = (b.x + b.y) * 0.5
		for i in range(5):
			var x: float = rig.shift.x - 300.0 - i * 170.0 - fmod(rig.clock * 240.0, 170.0)
			if x < from_x + 20.0: continue
			n.draw_polyline(PackedVector2Array([Vector2(x + 26, mid - 30), Vector2(x, mid), Vector2(x + 26, mid + 30)]), Color(1.0, 0.4, 0.35, 0.5 * pulse + 0.2), 4.0)

## The gulp: streaks of water rushing into its open mouth.
static func draw_current(n: RefCounted, rig: RefCounted) -> void:
	var mouth: Vector2 = rig.mouth_offset()
	var w: float = rig.inhale
	for i in range(36):
		var seed := i * 12.9898
		var lane := fmod(sin(seed) * 43758.5453, 1.0)
		var t := fposmod(rig.clock * (0.8 + 0.5 * absf(lane)) + i * 0.137, 1.0)
		var start := mouth + Vector2(-700.0 + 200.0 * absf(fmod(seed, 1.0)), (lane * 2.0 - 0.0) * 260.0 * (1.0 if i % 2 == 0 else -1.0))
		var p := start.lerp(mouth, t * t)
		var q := start.lerp(mouth, minf(1.0, (t + 0.06) * (t + 0.06)))
		n.line(p, q, 2.0, Color(0.75, 0.92, 1.0, 0.35 * w * (1.0 - t * 0.6)))
		if i % 4 == 0: n.disc(p, 3.0 + 2.0 * absf(lane), Color(0.85, 0.95, 1.0, 0.3 * w))

## Where the volley will land: rings that close in until the spike hits.
static func draw_marks(fm: RefCounted, n: Node2D, rig: RefCounted) -> void:
	var col := LAVA if rig.form == 2 else Color(1.0, 0.45, 0.35)
	for m in rig.marks:
		var at: Vector2 = m.p - n.position
		var left: float = clampf(m.t / SHARD_FLIGHT, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(rig.clock * 16.0)
		fm.disc(at, 44.0, Color(col.r, col.g, col.b, 0.1 + 0.08 * pulse))
		fm.arc(at, 44.0, 0, TAU, 32, 2.0, Color(col.r, col.g, col.b, 0.7))
		fm.arc(at, 12.0 + 32.0 * left, 0, TAU, 28, 2.5, Color(col.r, col.g, col.b, 0.9))

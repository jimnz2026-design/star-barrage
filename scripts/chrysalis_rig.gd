extends RefCounted
## The Chrysalis (World 5 boss, sectors 1–4): a heavy armored pupa, painted solid and shaded, that
## hangs from the cave roof on thick silk strands. It is built from six ring segments that hang in
## a chain (so it can wriggle, breathe and twitch), a glossy wing case on its front that hinges
## open, and the glowing soft core under that case.
##
## Entrance, "It drops from the silk" (3.4 s, harmless): it falls from the roof, the strands snap
## taut and it bounces heavily in a puff of silk dust, writhes as it steadies, and its eye flashes
## open.
## Attacks: web nets spun at marked lanes, spore volleys through the cracked case and, from
## sector 3, a burst ring of shell shards. After every attack its wing case swings open for a
## moment and the core is exposed — the only weak point. Its BLOOM keeps the case wide open for
## the whole attack: the core pulses and sprays a sweeping stream of spores, and can be shot the
## entire time.
const CombatArt = preload("res://scripts/combat_art.gd")
const SEGS := [preload("res://assets/chrysalis-seg0.png"), preload("res://assets/chrysalis-seg1.png"), preload("res://assets/chrysalis-seg2.png"), preload("res://assets/chrysalis-seg3.png"), preload("res://assets/chrysalis-seg4.png"), preload("res://assets/chrysalis-seg5.png")]
const CASE = preload("res://assets/chrysalis-case.png")
const CORE = preload("res://assets/chrysalis-core.png")
const Quality = preload("res://scripts/quality.gd")
const TENDRIL_TEX = preload("res://assets/chrysalis-tendril.png")
const Evolution = preload("res://scripts/evolution.gd")
## Metamorphosis, sector by sector (the Veilwing hatches for sector 5): glowing cracks split the
## wing case, the moth's eyespot glows through it, its antennae poke out of the head and at last
## its wing tips push out from behind the body.
const WING_FORE = preload("res://assets/veilwing-forewing.png")
const WING_HIND = preload("res://assets/veilwing-hindwing.png")
const WING_ANTENNA = preload("res://assets/veilwing-antenna.png")
## Cracks in the wing case (case pixels), unlocked by sector: [from_stage, points...].
const CRACKS := [
	[2, Vector2(25, 30), Vector2(20, 45), Vector2(27, 58), Vector2(22, 72)],
	[3, Vector2(30, 90), Vector2(24, 104), Vector2(31, 118), Vector2(26, 130)],
	[3, Vector2(15, 60), Vector2(24, 66), Vector2(33, 62)],
	[4, Vector2(18, 110), Vector2(28, 112), Vector2(36, 106)],
	[4, Vector2(22, 72), Vector2(28, 82), Vector2(30, 90)],
]
const GLOW := Color(0.85, 0.6, 1.0)
## Painted layout in art pixels (1 art pixel = 1 local pixel at scale 1). Each segment has its
## texture origin and its top joint, where it hangs from the segment above.
const SEG_O := [Vector2(44, -1), Vector2(28, 65), Vector2(22, 134), Vector2(25, 190), Vector2(32, 234), Vector2(36, 274)]
const SEG_TOP := [Vector2(96, 0), Vector2(100.8, 84), Vector2(99.8, 152), Vector2(96.1, 208), Vector2(93.2, 252), Vector2(83.7, 292)]
## Half-widths of the body at each seam (for the seam glow).
const SEAM_R := [0.0, 58.0, 75.0, 71.0, 61.0, 46.0]
const CASE_O := Vector2(35, 95)
const CASE_HINGE := Vector2(68.1, 98)
const CORE_C := Vector2(64.7, 172)
const CORES := [Vector2(64, 138), Vector2(64, 206)]
const CORE_RADIUS := 26.0
const EYE := Vector2(68, 44)
const ROOT_TOP := Vector2(58.3, 64)
const ROOT_BOT := Vector2(57.2, 336)
const ANCHOR := Vector2(96, 0)
const SCALES := [0.8, 0.87, 0.93, 1.0, 1.0]
const ENTER_TIME := 3.4
const SNAP_TIME := 1.25
const CYAN := Color(0.47, 0.93, 0.93)
const RED := Color(1.0, 0.36, 0.3)
const INK := Color(0.02, 0.02, 0.05)
## The bloom: the case splits wide and stays open while the core sprays spores.
const BLOOM_TELL := 0.9
const BLOOM_TIME := 3.6
const BLOOM_EVERY := 0.2
## attack_index that makes the next attack a bloom (for previews and tests).
const ORDER_BLOOM_INDEX := 1

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Body pose.
var drop := -620.0
var sway := 0.0
var sway_v := 0.0
var shift := Vector2.ZERO
var writhe := 0.0
var open := 0.0
var open_goal := 0.0
var eye := 0.0
var eye_flash := 0.0
var twitch := 0.0
var twitch_timer := 3.0
var pulse := -1.0
var shudder := 0.0
var charge := 0.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its core has turned to grey stone (while it cannot be hurt, sf68).
var stone := 0.0
## 0 = tightly curled, 1 = unfurled and writhing.
var uncurl := 0.0
## Lashes: each {cluster, y (local)}.
var lanes: Array = []
## Silk gathering at its spinneret before it casts a web (0..1).
var spin := 0.0
var spore_waves := 0
## Time to the next spore in the bloom's stream.
var bloom_timer := 0.0
## Time to the bloom's next core-lane blast (the ship cannot sit in line with the open core).
var lane_timer := 0.0
## Screen edges in local coordinates.
var left_x := -1000.0
var top_y := -350.0
## Silk dust from the snap.
var dust: Array = []
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 5150

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]

## --- pose ----------------------------------------------------------------------------------
## Art space → the entity's local space (the pupa's centre sits near the entity's origin).
func base() -> Transform2D:
	var jolt := Vector2(sin(clock * 61.0), cos(clock * 53.0)) * (twitch * 4.0 + shudder * 3.0)
	var at := Vector2(0, drop - 176.0 * k) + shift + jolt
	return Transform2D(0.0, at) * Transform2D(sway, Vector2(k, k), 0.0, Vector2.ZERO) * Transform2D(0.0, -ANCHOR)

func point(p: Vector2) -> Vector2:
	return base() * p

## How far segment j bends at its top joint: a slow wriggle travelling down the body, stronger
## while it writhes, jolted by twitches, tight and trembling while it charges its shards.
func seg_angle(j: int) -> float:
	if j == 0: return 0.0
	var amp := 0.014 + 0.05 * writhe + 0.04 * twitch
	var a := sin(clock * 2.1 - j * 0.8) * amp * (1.0 + 0.25 * j)
	a += sin(clock * 40.0 + j) * 0.012 * (shudder + charge)
	return a

## Segment i's pose relative to the pupa: the chain of joints above it.
func chain(i: int) -> Transform2D:
	var t := Transform2D.IDENTITY
	for j in range(1, i + 1):
		var top: Vector2 = SEG_TOP[j]
		t = t * Transform2D(0.0, top) * Transform2D(seg_angle(j), Vector2.ZERO) * Transform2D(0.0, -top)
	return t

func seg_point(i: int, p: Vector2) -> Vector2:
	return base() * (chain(i) * p)

## Breathing: each ring swells and relaxes a little, out of step with its neighbours.
func swell(i: int) -> Transform2D:
	if i == 0 or i == 5: return Transform2D.IDENTITY
	var s := 1.0 + 0.016 * sin(clock * 1.3 - i * 0.6) + 0.035 * charge
	var top: Vector2 = SEG_TOP[i]
	return Transform2D(0.0, top) * Transform2D(0.0, Vector2(s, 1.0), 0.0, Vector2.ZERO) * Transform2D(0.0, -top)

## The wing case hinges at its top and swings out toward the player.
func case_xf() -> Transform2D:
	var o := open + twitch * 0.04
	return chain(1) * Transform2D(0.0, CASE_HINGE) * Transform2D(1.2 * o, Vector2(1.0 - 0.3 * o, 1.0), 0.0, Vector2.ZERO) * Transform2D(0.0, -CASE_HINGE)

func core_point(i: int) -> Vector2:
	return seg_point(2, CORES[i])

func weak_point() -> Vector2:
	return seg_point(2, CORE_C)

func weak_radius() -> float:
	return CORE_RADIUS * k

func exposed() -> bool:
	return active() and open > 0.45 and not super_on

## Direction of the bloom's spore stream: it sweeps up and down across the ship's side.
func bloom_angle(stream: int) -> float:
	var sweep := sin(clock * 1.6) * 0.95
	return PI + (sweep if stream == 0 else -sweep)

## Streams in the bloom (two mirrored streams from sector 3).
func bloom_streams() -> int:
	return 2 if stage >= 3 else 1

func active() -> bool:
	return phase != "enter"

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.75 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	# Rests between attacks are 15% shorter than they were (harder, shorter fights).
	return maxf(0.6, 1.4 - 0.12 * stage) * pace() * 0.85

func next_attack() -> String:
	var order: Array = ["web", "bloom", "spores", "shards", "bloom"] if stage >= 3 else ["web", "bloom", "spores", "bloom"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func spore_count() -> int:
	return 4 + stage

func shard_count() -> int:
	return 12 + 2 * stage

func hit() -> void:
	hurt = 0.25

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: nothing.
func cut_short() -> void:
	match phase:
		"web_tell", "web", "spore_tell", "spores", "shard_tell", "shards", "bloom_tell", "bloom", "bloom_end", "open":
			lanes.clear()
			spin = 0.0
			charge = 0.0
			spore_waves = 0
			begin("idle", 0.6)

func step(delta: float, fraction: float, ship: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	fraction_left = fraction
	left_x = -entity_pos.x + 30.0
	top_y = -entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	twitch = maxf(0.0, twitch - delta * 4.0)
	shudder = maxf(0.0, shudder - delta * 3.0)
	eye_flash = maxf(0.0, eye_flash - delta * 2.5)
	update_dust(delta)
	# It swings on its strands like a heavy pendulum.
	sway_v += (-sway * 5.0 - sway_v * 1.2) * delta
	sway += sway_v * delta
	match phase:
		"enter":
			enter(delta)
		"idle":
			open_goal = 0.0
			charge = move_toward(charge, 0.0, delta * 3.0)
			twitch_timer -= delta
			if twitch_timer <= 0.0:
				# A sharp jolt from inside: the rings kick and a pulse runs down the seams.
				twitch = 1.0
				pulse = 0.0
				twitch_timer = rng.randf_range(2.2, 4.5)
			if timer >= 0.0:
				match next_attack():
					"web": start_web(ship)
					"spores": begin("spore_tell")
					"shards": begin("shard_tell")
					"bloom": begin("bloom_tell")
		"web_tell":
			# Silk gathers into a glowing ball at its spinneret; the lanes follow the ship until
			# just before it casts.
			if timer < 0.9 * pace() - 0.3:
				lanes[0].y = ship.y
				if lanes.size() > 1: lanes[1].y = clampf(ship.y + (150.0 if ship.y < 0.0 else -150.0), -250.0, 240.0)
			spin = smoothstep(0.0, 0.9 * pace(), timer)
			if timer >= 0.9 * pace():
				events.append("web")
				spin = 0.0
				begin("web")
		"web":
			# The nets fly out along the lanes (the game moves them); a moment later the case opens.
			if timer >= 0.5:
				lanes.clear()
				begin("open")
		"spore_tell":
			# The shell shudders and the case cracks: light and spores leak out.
			shudder = 1.0
			open_goal = 0.16
			if pulse < 0.0 or pulse > 1.0: pulse = 0.0
			if timer >= 0.8 * pace():
				events.append("spores")
				spore_waves = 2 if stage >= 4 else 1
				begin("spores")
		"spores":
			if spore_waves > 1 and timer >= 0.5:
				events.append("spores")
				spore_waves = 1
			if timer >= (0.6 if stage >= 4 else 0.2): begin("open")
		"shard_tell":
			# It tenses: the rings swell, tremble and glow along every seam, then burst.
			charge = minf(1.0, timer / (1.0 * pace()))
			if timer >= 1.0 * pace():
				events.append("shards")
				twitch = 1.0
				charge = 0.0
				begin("shards")
		"shards":
			if timer >= 0.25: begin("open")
		"bloom_tell":
			# The case creaks open a crack and light floods out of the seams.
			shudder = 0.6
			open_goal = 0.35
			charge = minf(1.0, timer / (BLOOM_TELL * pace()))
			if timer >= BLOOM_TELL * pace():
				charge = 0.0
				twitch = 1.0
				bloom_timer = 0.0
				lane_timer = 0.6
				begin("bloom")
		"bloom":
			# The case swings wide and stays open; the core sprays a sweeping stream of spores.
			open_goal = 1.0
			bloom_timer -= delta
			if bloom_timer <= 0.0 and timer < BLOOM_TIME - 0.3:
				bloom_timer = BLOOM_EVERY * pace()
				events.append("bloom")
			lane_timer -= delta
			if lane_timer <= 0.0 and timer < BLOOM_TIME - 0.7:
				# (A little more room between blasts in sectors 1–2.)
				lane_timer = (1.1 + 0.15 * maxi(0, 3 - stage)) * pace()
				events.append("lane")
			if timer >= BLOOM_TIME:
				begin("bloom_end")
		"bloom_end":
			open_goal = 0.0
			if timer >= 0.5: begin("idle", idle_time())
		"open":
			# The wing case swings open after attacking: the core is exposed for a moment.
			open_goal = 1.0 if timer < 2.2 else 0.0
			if timer >= 2.6: begin("idle", idle_time())
	if pulse >= 0.0:
		pulse += delta * 2.0
		if pulse > 1.0: pulse = -1.0
	# Its wing case stands open all fight. While it cannot be hurt (its super attack) its core
	# turns to grey stone instead (sf68; the case used to shut).
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	if active(): open_goal = 1.0
	open = move_toward(open, open_goal, delta * (5.0 if open_goal > open else 3.0))

## The entrance timeline (see the header).
func enter(delta: float) -> void:
	var t := timer
	if t < SNAP_TIME:
		# Free fall from the roof…
		var u := t / SNAP_TIME
		drop = lerpf(-620.0, 26.0, u * u)
	else:
		# …then the strands snap taut and it bounces, heavy and damped.
		var s := t - SNAP_TIME
		drop = 26.0 * exp(-3.2 * s) * cos(9.0 * s)
		if t - delta < SNAP_TIME:
			events.append("snap")
			sway_v += 0.22
			shudder = 1.0
			puff()
	writhe = smoothstep(1.2, 1.5, t) * (1.0 - smoothstep(2.3, 3.0, t))
	uncurl = smoothstep(1.7, 2.7, t)
	if t > 2.1 and t - delta <= 2.1: pulse = 0.0
	eye = smoothstep(2.75, 3.0, t)
	if t > 2.75 and t - delta <= 2.75: eye_flash = 1.0
	if t >= ENTER_TIME:
		drop = 0.0
		writhe = 0.0
		eye = 1.0
		uncurl = 1.0
		events.append("ready")
		begin("idle", idle_time())

func puff() -> void:
	for i in range(26):
		var a := rng.randf_range(-PI, 0.0)
		dust.append({"p": point(ANCHOR) + Vector2(rng.randf_range(-40, 40), rng.randf_range(-30, 10)), "v": Vector2.from_angle(a) * rng.randf_range(40, 160), "life": rng.randf_range(0.6, 1.3), "spin": rng.randf() * TAU, "silk": i % 2 == 0})
		if Quality.drop(): dust.pop_back()

func update_dust(delta: float) -> void:
	for i in range(dust.size() - 1, -1, -1):
		var d: Dictionary = dust[i]
		d.life -= delta
		d.v *= 1.0 - 1.5 * delta
		d.v.y += 30.0 * delta
		d.p += d.v * delta
		d.spin += delta * 3.0
		if d.life <= 0.0: dust.remove_at(i)

func start_web(ship: Vector2) -> void:
	lanes = [{"y": ship.y}]
	if stage >= 3: lanes.append({"y": 0.0})
	begin("web_tell")

## Where its webs are spun from: the spinneret under its head.
func spinneret() -> Vector2:
	return seg_point(0, ROOT_TOP) + Vector2(-10, 6) * k

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

## --- contact -------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	var c := point(Vector2(86, 176))
	return ((p - c) / Vector2(70.0 * k + pad, 172.0 * k + pad)).length() < 1.0

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not exposed(): return false
	var pts := Geometry2D.get_closest_points_between_segments(core_point(0), core_point(1), from, to)
	return pts[0].distance_to(pts[1]) < weak_radius()

## Where its webs will fly (for warnings and the autopilot).
func danger_lanes() -> Array:
	if phase in ["web_tell", "web"]: return lanes.map(func(l): return float(l.y))
	return []

## --- drawing -------------------------------------------------------------------------------
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	# The thick silk strands it hangs from.
	var ceiling_y: float = rig.top_y + 70.0
	for s in [-14.0, 0.0, 12.0]:
		var a: Vector2 = rig.point(ANCHOR + Vector2(s * 0.6, 6))
		var b := Vector2(a.x + s * 1.5 - rig.sway * 300.0, ceiling_y)
		n.draw_line(a, b, Color(0.66, 0.72, 0.78, 0.28), 5.0)
		n.draw_line(a, b, Color(0.86, 0.9, 0.94, 0.55), 2.0)
	# The body: ring segments from the tail up, each hanging from the one above.
	var b: Transform2D = rig.base()
	var stage: int = rig.stage
	var evolve: float = Evolution.level(stage)
	draw_emerging(n, rig, b, stage, tint)
	# The shell takes on the moth's violet sector by sector.
	tint = tint * Color(1.0, 1.0, 1.0).lerp(Color(0.94, 0.86, 1.08), evolve)
	for i in range(5, -1, -1):
		n.draw_set_transform_matrix(b * rig.chain(i) * rig.swell(i))
		n.draw_texture(SEGS[i], SEG_O[i], tint)
	# Light along the seams: a pulse running down the body, the glow of a charge.
	for j in range(1, 6):
		var light := 0.0
		if rig.pulse >= 0.0: light = maxf(light, 1.0 - absf(rig.pulse * 5.0 - (j - 1)) * 0.8)
		light = maxf(light, rig.charge * (0.6 + 0.4 * sin(rig.clock * 20.0 + j)))
		if light > 0.03:
			n.draw_set_transform_matrix(b * rig.chain(j))
			n.draw_polyline(seam_curve(j), Color(CYAN, 0.75 * light), 2.0 + 3.0 * light)
	# The core under the wing case, swelling out as the case opens.
	var o: float = rig.open
	if o > 0.02:
		var beat := 0.85 + 0.15 * sin(rig.clock * 7.0)
		var cx: Transform2D = b * rig.chain(2) * Transform2D(0.0, Vector2(0.3 + 0.7 * o, 0.55 + 0.45 * o), 0.0, CORE_C)
		n.draw_set_transform_matrix(cx)
		n.draw_colored_polygon(ellipse(Vector2.ZERO, Vector2(40, 94)), Color(INK, 0.9))
		n.draw_texture(CORE, -Vector2(CORE.get_size()) * 0.5, Color(beat, beat, beat) * tint)
		n.draw_colored_polygon(ellipse(Vector2.ZERO, Vector2(18, 44)), Color(CYAN, 0.25 * o * beat * (1.0 - rig.stone)))
		if rig.stone > 0.01:
			# Grey stone: the core's long oval, dull, lighter to the upper left.
			var st: float = rig.stone
			n.draw_colored_polygon(ellipse(Vector2.ZERO, Vector2(34, 84)), Color(0.3, 0.31, 0.34, st))
			n.draw_colored_polygon(ellipse(Vector2(-4, -6), Vector2(27, 70)), Color(CombatArt.STONE, st))
			n.draw_colored_polygon(ellipse(Vector2(-11, -32), Vector2(8, 16)), Color(0.7, 0.71, 0.74, st))
	n.draw_set_transform_matrix(b * rig.case_xf())
	n.draw_texture(CASE, CASE_O, tint)
	draw_cracks(n, rig, b * rig.case_xf(), stage)
	# The eye glows in its socket: cyan, burning red while it winds up an attack.
	n.draw_set_transform_matrix(b)
	var angry: bool = rig.phase in ["web_tell", "spore_tell", "shard_tell", "bloom_tell"]
	var eye_col := CYAN.lerp(RED, 0.75 if angry else 0.0)
	var e: float = rig.eye
	if e > 0.02:
		n.draw_colored_polygon(ellipse(EYE, Vector2(15, 11) * (0.6 + 0.4 * e)), Color(eye_col, 0.18 * e + 0.5 * rig.eye_flash))
		n.draw_colored_polygon(ellipse(EYE, Vector2(8, 5.5 * e)), Color(eye_col, 0.9))
		n.draw_colored_polygon(ellipse(EYE + Vector2(-1, 0), Vector2(3.5, 3.0 * e)), Color(0.92, 1.0, 1.0, e))
	if rig.eye_flash > 0.02:
		n.draw_circle(EYE, 40.0 * (1.2 - rig.eye_flash), Color(CYAN, 0.35 * rig.eye_flash))
	n.draw_set_transform(Vector2.ZERO)
	# Silk dust from the snap.
	for d in rig.dust:
		var p: Vector2 = d.p
		var fade: float = clampf(d.life, 0.0, 1.0)
		if d.silk:
			var dd := Vector2.from_angle(d.spin) * 9.0
			n.draw_line(p - dd, p + dd, Color(0.86, 0.9, 0.95, 0.6 * fade), 1.5)
		else:
			n.draw_circle(p, 3.0, Color(0.7, 0.74, 0.78, 0.35 * fade))
	# Casting a web: silk gathers into a glowing ball at its spinneret, and the lanes are marked.
	if rig.phase == "web_tell":
		var sp: Vector2 = rig.spinneret()
		var g: float = rig.spin
		for i in range(7):
			var a: float = rig.clock * 3.0 + i * TAU / 7.0
			var from: Vector2 = sp + Vector2.from_angle(a) * (60.0 - 40.0 * g) * rig.k
			n.draw_line(from, sp, Color(0.86, 0.9, 0.95, 0.5 * g), 1.2)
		n.draw_circle(sp, (6.0 + 16.0 * g) * rig.k, Color(0.86, 0.92, 0.96, 0.35 + 0.4 * g))
		n.draw_circle(sp, (3.0 + 7.0 * g) * rig.k, Color(CYAN, 0.6 * g))
		for lane in rig.lanes:
			var y: float = lane.y
			var alpha := 0.12 + 0.1 * sin(rig.clock * 18.0)
			n.draw_rect(Rect2(rig.left_x - 30.0, y - 55.0, sp.x - rig.left_x + 30.0, 110.0), Color(1.0, 0.3, 0.25, alpha))

## Behind the body: the wing tips (sector 4) and, in front of the head, the antennae (sector 3+).
static func draw_emerging(n: Node2D, rig: RefCounted, b: Transform2D, stage: int, tint: Color) -> void:
	var flutter: float = sin(rig.clock * 3.1) * 0.05
	if stage >= 4:
		var dark := Color(0.78, 0.74, 0.86) * tint
		n.draw_set_transform_matrix(b * rig.chain(3) * Transform2D(-0.25 + flutter, Vector2(0.36, 0.36), 0.0, Vector2(132, 214)))
		n.draw_texture(WING_HIND, Vector2(-3.0, -148.3), dark)
		n.draw_set_transform_matrix(b * rig.chain(1) * Transform2D(0.9 + flutter, Vector2(0.42, 0.42), 0.0, Vector2(136, 124)))
		n.draw_texture(WING_FORE, Vector2(-17.5, -263.0), dark)
	if stage >= 3:
		var size: float = 0.36 if stage == 3 else 0.5
		for side in [0, 1]:
			var sway: float = sin(rig.clock * 2.0 + side * 1.4) * 0.08
			n.draw_set_transform_matrix(b * rig.chain(0) * Transform2D(-0.55 - 0.3 * side + sway, Vector2(size, size), 0.0, Vector2(52 + 6 * side, 22)))
			n.draw_texture(WING_ANTENNA, -Vector2(10, 118), tint * Color(1, 1, 1, 0.9 - 0.25 * side))
	n.draw_set_transform_matrix(Transform2D.IDENTITY)

## Glowing violet cracks across the wing case, and the moth's eyespot glowing through it.
static func draw_cracks(n: Node2D, rig: RefCounted, cx: Transform2D, stage: int) -> void:
	if stage < 2: return
	var beat: float = 0.7 + 0.3 * sin(rig.clock * 2.6)
	n.draw_set_transform_matrix(cx * Transform2D(0.0, CASE_O))
	if stage >= 3:
		n.draw_circle(Vector2(26, 80), 16.0, Color(0.2, 0.75, 0.8, 0.18 * beat * (1.0 - rig.open)))
		n.draw_circle(Vector2(26, 80), 7.0, Color(0.3, 0.9, 0.95, 0.22 * beat * (1.0 - rig.open)))
	for c in CRACKS:
		if stage < int(c[0]): continue
		var pts := PackedVector2Array(c.slice(1))
		var wide: float = 1.0 + 0.6 * (stage - int(c[0]))
		n.draw_polyline(pts, Color(GLOW, 0.3 * beat), 4.0 * wide)
		n.draw_polyline(pts, Color(1.0, 0.9, 1.0, 0.85 * beat), 1.3 * wide)
	n.draw_set_transform_matrix(Transform2D.IDENTITY)

static func seam_curve(j: int) -> PackedVector2Array:
	var top: Vector2 = SEG_TOP[j]
	var r: float = SEAM_R[j]
	var pts := PackedVector2Array()
	for i in range(13):
		var u := -1.0 + i / 6.0
		pts.append(Vector2(top.x + u * r * 0.96, top.y + 7.0 * sqrt(maxf(0.0, 1.0 - u * u)) - 7.0))
	return pts

static func ellipse(c: Vector2, r: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := i * TAU / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts

## A ringed chitin tube along a polyline: a dark outline, then the painted strip (TENDRIL_TEX,
## rings along its length) mapped quad by quad, tapering from w0 to w1, with a glowing tip.
static func draw_tube(n: Node2D, pts: PackedVector2Array, w0: float, w1: float, alpha: float, tex: Texture2D = TENDRIL_TEX, tip: bool = true) -> void:
	var count := pts.size()
	if count < 2: return
	var widths: Array = []
	for i in range(count):
		widths.append(lerpf(w0, w1, float(i) / (count - 1)))
	for i in range(count - 1):
		n.draw_line(pts[i], pts[i + 1], Color(INK, alpha), widths[i] + 3.0)
		n.draw_circle(pts[i + 1], (widths[i + 1] + 3.0) * 0.5, Color(INK, alpha))
	# Keep the painted highlight on the side that faces the light (up and left).
	var d := pts[count - 1] - pts[0]
	var flip := 1.0 if d.orthogonal().dot(Vector2(-0.6, -0.8)) >= 0.0 else -1.0
	var normals: Array = []
	for i in range(count):
		var a := pts[maxi(0, i - 1)]
		var b := pts[mini(count - 1, i + 1)]
		normals.append((b - a).normalized().orthogonal() * flip)
	var v := 0.0
	var c := Color(1, 1, 1, alpha)
	for i in range(count - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var ha: float = widths[i] * 0.5
		var hb: float = widths[i + 1] * 0.5
		var v1 := v + a.distance_to(b) / maxf(4.0, (ha + hb) * 4.0)
		var na: Vector2 = normals[i]
		var nb: Vector2 = normals[i + 1]
		n.draw_primitive(PackedVector2Array([a + na * ha, b + nb * hb, b - nb * hb, a - na * ha]), PackedColorArray([c, c, c, c]), PackedVector2Array([Vector2(0, v), Vector2(0, v1), Vector2(1, v1), Vector2(1, v)]), tex)
		v = v1
	if tip:
		n.draw_circle(pts[count - 1], maxf(2.0, w1 * 0.7), Color(CYAN, 0.9 * alpha))

extends RefCounted
## The Veilwing (World 5, sector 5): a huge eye-winged moth seen from the side, head toward the
## player. It is painted solid in parts: a near forewing and hindwing standing up from its back
## (the far pair uses the same paintings, darker, behind the body), a furred thorax, an armored
## head with one big compound eye, a ringed, plated abdomen split along its side into a back and
## a belly half that open, feathery antennae and chitin legs.
## The wings flap by turning about their roots on its back: they foreshorten, sweep back and
## darken on the downstroke and rise full and bright on the upstroke; the far pair lags behind.
##
## Entrance, "Eyes in the dark" (3.4 s, harmless): the cave goes dark; the great forewing eyes
## open in the darkness, then the hindwing eyes, then its own burning eye. One huge wingbeat
## throws glowing dust everywhere and the darkness lifts.
## Weak point (sf58): the great eyespot on its near forewing, open all fight (closed only for its
## super attack; see game.gd, update_open_core). A gold ring marks it.
## Attacks: glowing scale volleys from its forewing eyespots, diving charges along a marked lane,
## its FLARE (its eyespot pulses out rings of light), and two wing attacks, the only times it
## rears up (about 60°, head raised) on its wings:
##   gust:   tornadoes whipped up by huge wingbeats that twist across the screen at your height;
##   poison: its wings glow sickly green and drip, then each great downstroke flings a fan of
##           poison motes drifting across the screen (weave through the gaps; each fan is offset
##           from the last).
const ChrysalisRig = preload("res://scripts/chrysalis_rig.gd")
const Quality = preload("res://scripts/quality.gd")
const FORE = preload("res://assets/veilwing-forewing.png")
const HIND = preload("res://assets/veilwing-hindwing.png")
const ABD_TOP = preload("res://assets/veilwing-abd-top.png")
const ABD_BOT = preload("res://assets/veilwing-abd-bot.png")
const THORAX = preload("res://assets/veilwing-thorax.png")
const HEAD = preload("res://assets/veilwing-head.png")
const ANTENNA = preload("res://assets/veilwing-antenna.png")
const LEG = preload("res://assets/veilwing-leg.png")
const CORE = preload("res://assets/chrysalis-core.png")
## The flare: abdomen held open while the core pulses rings of light.
const FLARE_TELL := 0.8
const FLARE_TIME := 3.8
const FLARE_EVERY := 0.75
## attack_index that makes the next attack a flare (for previews and tests).
const FLARE_INDEX := 1
## Painted layout, in moth pixels relative to the thorax (head toward -x). Wing textures are placed
## relative to their own root. Index 0 = near side, 1 = far side.
const FORE_ROOT := [Vector2(-10, -26), Vector2(12, -40)]
const FORE_O := Vector2(-17.5, -263.0)
const FORE_SPOT := Vector2(74, -150)
const FORE_SPOT_R := Vector2(30, 34)
const HIND_ROOT := [Vector2(14, -22), Vector2(36, -34)]
const HIND_O := Vector2(-3.0, -148.3)
const HIND_SPOT := Vector2(182, -96)
const HIND_SPOT_R := Vector2(20, 22)
const ABD_TOP_O := Vector2(21, -29)
const ABD_BOT_O := Vector2(21, 2)
const ABD_JOINT := Vector2(30, 4)
const ABD_CORE := Vector2(120, 11)
const THORAX_O := Vector2(-42, -39)
const HEAD_O := Vector2(-102, -22)
const EYES := [Vector2(-70, -2)]
const ANTENNA_BASE := Vector2(10, 118)
const ANTENNA_ROOT := [Vector2(-66, -18), Vector2(-58, -22)]
const LEGS := [Vector2(-30, 26), Vector2(-8, 32), Vector2(16, 30)]
## Its size (it was 0.8 until sf58).
const KM := 1.05
## How far it tilts while its core is open (clockwise, 60°: head raised toward the ship, the tail
## and its open core swung down below the body, in the clear).
const STAND_ANGLE := 1.047
const HOME := Vector2(-110, 60)
const ENTER_TIME := 3.4
const BEAT_TIME := 2.6
const CORE_RADIUS := 26.0
## The weak point on its near forewing (the eyespot), px.
const SPOT_RADIUS := 32.0
## POISON: wingbeats and motes per beat, and their speed.
const POISON_BEATS := 3
const POISON_MOTES := 9
const POISON_SPEED := 165.0
const GREEN := Color(0.55, 1.0, 0.35)
## Where it moves to rear up for a wing attack (left and down of its rest, so it stays on screen).
const REAR_SHIFT := Vector2(-170, 70)
const CYAN := Color(0.47, 0.93, 0.93)
const RED := Color(1.0, 0.32, 0.28)
const INK := Color(0.02, 0.02, 0.05)
const FAR := Color(0.55, 0.55, 0.62)

var stage := 5
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
var pos := HOME + Vector2(70, 0)
var tilt := 0.0
## 0 = flying level, 1 = standing upright with the open core at the bottom.
var stand := 0.0
var flap := 0.0
var flap_speed := 1.0
## 1 = wings raised high (held before a gust), negative = the end of a huge downstroke.
var raise := 0.0
var sweep_back := 0.0
var abd_open := 0.0
var spot_glow := 0.0
## Time to the flare's next ring of light, and how many rings it has sent.
var flare_timer := 0.0
var flare_rings := 0
## Time to the flare's next core-lane blast (the ship cannot sit in line with the open core).
var lane_timer := 0.0
var rage := 0.0
## Entrance: how dark the cave is, and how far each pair of eyes has opened in the dark.
var dark := 0.0
var fore_eyes := 0.0
var hind_eyes := 0.0
var head_eyes := 1.0
var gust := 0.0
## Tornadoes still to throw from this wingbeat, and the time to the next.
var twisters_left := 0
## TORNADO STORM (its super attack, run by the game): its wings beat on and on.
var storm := false
var twister_timer := 0.0
var lane_y := 0.0
var dive_from := Vector2.ZERO
var bursts_left := 0
var burst_timer := 0.0
var hurt := 0.0
var left_x := -1000.0
var right_x := 300.0
var top_y := -350.0
var dust: Array = []
var rng := RandomNumberGenerator.new()
## POISON: wingbeats left, time to the next, and how green its wings glow (0..1).
var poison_left := 0
var poison_timer := 0.0
var poison_glow := 0.0
var poison_fans := 0
## Its weak point is open all fight; set while its super attack runs (see game.gd).
var super_on := false
## (sf87) The dive that chains into a scale volley.
var combo := false

func _init() -> void:
	rng.seed = 808

## --- pose ----------------------------------------------------------------------------------
func frame() -> Transform2D:
	var bob := Vector2(0, 5.0 * sin(flap))
	var up := smoothstep(0.0, 1.0, stand)
	var lean := tilt - 0.12 * sweep_back * (1.0 - up) + STAND_ANGLE * up
	return Transform2D(lean, Vector2(KM, KM), 0.0, pos + bob + Vector2(0, -55) * up)

## How much of a wing's span shows from the side (1 = standing straight up, full) — it
## foreshortens on the downstroke.
func wing_open(lag: float) -> float:
	var s := sin(flap - lag)
	return clampf(0.72 + 0.26 * s + 0.3 * raise - 0.25 * sweep_back, 0.35, 1.05)

func wing_xf(root: Vector2, lag: float) -> Transform2D:
	var o := wing_open(lag)
	var angle := 0.35 * (1.0 - o) + 0.45 * sweep_back - 0.15 * maxf(0.0, raise)
	return Transform2D(0.0, root) * Transform2D(angle, Vector2(1.0, o), 0.0, Vector2.ZERO)

func fore_xf(side: int) -> Transform2D:
	return wing_xf(FORE_ROOT[side], 0.35 * side)

func hind_xf(side: int) -> Transform2D:
	return wing_xf(HIND_ROOT[side], 0.35 * side + 0.45)

func point(p: Vector2) -> Vector2:
	return frame() * p

func weak_point() -> Vector2:
	return spots()[0]

func weak_radius() -> float:
	return SPOT_RADIUS

func exposed() -> bool:
	return active() and not storm and not super_on

func active() -> bool:
	return phase != "enter"

## The two great forewing eyespots (scale volleys pour out of them).
func spots() -> Array:
	var f := frame()
	return [f * (fore_xf(0) * FORE_SPOT), f * (fore_xf(1) * FORE_SPOT)]

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.75 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	# Rests between attacks are 15% shorter than they were (harder, shorter fights); sf87 a little
	# shorter again.
	return 0.75 * pace()

func next_attack() -> String:
	var pick: String = ["scales", "flare", "dive", "gust", "poison", "dive"][attack_index % 6]
	# (sf87) The second dive chains into a scale volley.
	combo = attack_index % 6 == 5
	attack_index += 1
	return pick

## Tornadoes per wingbeat: two, three when it is frantic.
func tornado_count() -> int:
	return 3 if fraction_left < 0.3 else 2

func hit() -> void:
	hurt = 0.25

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: a dive under way (it comes round home).
func cut_short() -> void:
	combo = false
	match phase:
		"gust_tell", "gust", "scale_tell", "scales", "dive_tell", "flare_tell", "flare", "poison_tell", "poison":
			twisters_left = 0
			bursts_left = 0
			poison_left = 0
			spot_glow = 0.0
			raise = 0.0
			begin("idle", 0.6)

func step(delta: float, fraction: float, ship: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	fraction_left = fraction
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = -entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	flap += delta * TAU * 1.1 * flap_speed / pace()
	gust = maxf(0.0, gust - delta * 0.8)
	update_dust(delta)
	var drift := HOME + Vector2(sin(clock * 0.7) * 50.0, sin(clock * 1.4) * 45.0)
	match phase:
		"enter":
			enter(delta)
		"idle":
			flap_speed = 1.0
			if storm:
				flap_speed = 0.3
				raise = sin(clock * 10.5) * 0.95
			sweep_back = move_toward(sweep_back, 0.0, delta * 3.0)
			rage = move_toward(rage, 0.0, delta * 2.0)
			pos = pos.lerp(drift, minf(1.0, delta * 2.0))
			if timer >= 0.0: start(next_attack())
		"gust_tell":
			# Wings rise high and hold: a storm is coming.
			flap_speed = 0.15
			raise = move_toward(raise, 1.0, delta * 3.0)
			pos = pos.lerp(drift + REAR_SHIFT, minf(1.0, delta * 2.0))
			if timer >= 0.9 * pace():
				# One huge downstroke whips up the first tornado; more follow on the next beats.
				events.append("tornado")
				twisters_left = tornado_count() - 1
				twister_timer = 0.6
				begin("gust")
		"gust":
			# Big wingbeats keep the storm going: the wings sweep up, then slam down to throw each
			# tornado (every 0.6 s).
			flap_speed = 0.2
			var beat := 1.0 - twister_timer / 0.6
			if twisters_left > 0:
				raise = move_toward(raise, -0.9, delta * 14.0) if beat < 0.2 else move_toward(raise, 1.0, delta * 5.0)
			else:
				raise = move_toward(raise, -0.9, delta * 14.0) if timer < 0.2 else move_toward(raise, 0.0, delta * 2.0)
			twister_timer -= delta
			if twisters_left > 0 and twister_timer <= 0.0:
				events.append("tornado")
				twisters_left -= 1
				twister_timer = 0.6
			if timer >= 1.3 and twisters_left <= 0:
				raise = 0.0
				begin("idle", idle_time())
		"scale_tell":
			spot_glow = minf(1.0, timer / (0.7 * pace()))
			pos = pos.lerp(drift, minf(1.0, delta * 2.0))
			if timer >= 0.7 * pace():
				# (sf87) Three volleys, four when it is frantic (it was two and three).
				bursts_left = 4 if fraction_left < 0.3 else 3
				burst_timer = 0.0
				begin("scales")
		"scales":
			burst_timer -= delta
			if burst_timer <= 0.0 and bursts_left > 0:
				events.append("scales")
				bursts_left -= 1
				burst_timer = 0.35
			if bursts_left <= 0 and burst_timer <= -0.2:
				spot_glow = 0.0
				begin("idle", idle_time())
		"dive_tell":
			# Draws back with its wings swept, eyes burning red, and marks the lane.
			rage = minf(1.0, timer * 2.0)
			sweep_back = minf(1.0, timer * 2.0)
			if timer < 1.0 * pace() - 0.3: lane_y = clampf(ship.y, -200.0, 230.0)
			pos = pos.lerp(HOME + Vector2(90, lane_y * 0.3 - 20.0), minf(1.0, delta * 3.0))
			if timer >= 1.0 * pace():
				dive_from = pos
				events.append("dive")
				begin("dive")
		"dive":
			var t := minf(1.0, timer / (0.85 * pace()))
			var e := t * t
			pos = Vector2(lerpf(dive_from.x, left_x - 420.0, e), lerpf(dive_from.y, lane_y, smoothstep(0.0, 0.35, t)))
			flap_speed = 1.8
			if t >= 1.0:
				pos = Vector2(right_x + 420.0, HOME.y)
				begin("return")
		"return":
			# Comes back round from the right and settles.
			var t := minf(1.0, timer / 0.9)
			pos = Vector2(right_x + 420.0, HOME.y).lerp(HOME, 1.0 - pow(1.0 - t, 2.0))
			sweep_back = move_toward(sweep_back, 0.0, delta * 2.0)
			rage = move_toward(rage, 0.0, delta * 2.0)
			flap_speed = 1.0
			if t >= 1.0:
				# (sf87) Its second dive of each round comes straight back into a scale volley,
				# with a shorter tell (the eyespots kindle as it settles).
				if combo:
					combo = false
					begin("scale_tell", -0.35 * pace())
				else:
					begin("idle", idle_time())
		"flare_tell":
			# It hovers, wings slowing, and its eyespots kindle.
			flap_speed = 0.5
			rage = move_toward(rage, 0.5, delta * 2.0)
			spot_glow = minf(1.0, timer / (FLARE_TELL * pace()))
			pos = pos.lerp(HOME + Vector2(10, 0), minf(1.0, delta * 2.0))
			if timer >= FLARE_TELL * pace():
				flare_timer = 0.2
				flare_rings = 0
				lane_timer = 0.7
				begin("flare")
		"flare":
			# Its eyespot sends out a ring of light every beat.
			spot_glow = 1.0 if timer < FLARE_TIME - 0.3 else 0.0
			flap_speed = 0.6
			rage = move_toward(rage, 0.0, delta * 2.0)
			pos = pos.lerp(HOME + Vector2(0, sin(clock * 1.2) * 30.0), minf(1.0, delta * 2.0))
			flare_timer -= delta
			if flare_timer <= 0.0 and timer < FLARE_TIME - 0.5:
				flare_timer = FLARE_EVERY * pace()
				flare_rings += 1
				events.append("flare")
			lane_timer -= delta
			if lane_timer <= 0.0 and timer < FLARE_TIME - 0.7:
				lane_timer = 1.1 * pace()
				events.append("lane")
			if timer >= FLARE_TIME:
				spot_glow = 0.0
				begin("idle", idle_time())
		"poison_tell":
			# It rears up on its wings; they rise high and glow sickly green, dripping poison.
			flap_speed = 0.15
			raise = move_toward(raise, 1.0, delta * 3.0)
			poison_glow = minf(1.0, timer / (0.9 * pace()))
			pos = pos.lerp(drift + REAR_SHIFT, minf(1.0, delta * 2.0))
			if rng.randf() < 0.5: drip()
			if timer >= 0.9 * pace():
				poison_left = POISON_BEATS + (1 if fraction_left < 0.3 else 0)
				poison_timer = 0.0
				begin("poison")
		"poison":
			# Great slow wingbeats: each downstroke flings a fan of poison motes.
			flap_speed = 0.2
			var beat_t := 0.75 * pace()
			var into := 1.0 - poison_timer / beat_t
			raise = move_toward(raise, -0.9, delta * 12.0) if into < 0.25 else move_toward(raise, 1.0, delta * 4.0)
			poison_timer -= delta
			if poison_left > 0 and poison_timer <= 0.0:
				events.append("poison")
				poison_fans += 1
				poison_left -= 1
				poison_timer = beat_t
			if rng.randf() < 0.4: drip()
			if poison_left <= 0 and poison_timer <= 0.2:
				raise = 0.0
				begin("idle", idle_time())
	abd_open = 0.0
	poison_glow = move_toward(poison_glow, 1.0 if phase in ["poison_tell", "poison"] else 0.0, delta * 3.0)
	# It rears up on its wings only for its wing attacks (the gust and the poison).
	var upright := phase in ["gust_tell", "gust", "poison_tell", "poison"]
	stand = move_toward(stand, 1.0 if upright else 0.0, delta * 3.0)

## The entrance timeline (see the header).
func enter(delta: float) -> void:
	var t := timer
	dark = smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(BEAT_TIME, BEAT_TIME + 0.6, t))
	fore_eyes = smoothstep(0.7, 1.2, t)
	hind_eyes = smoothstep(1.3, 1.7, t)
	head_eyes = smoothstep(1.9, 2.1, t)
	pos = (HOME + Vector2(70, 0)).lerp(HOME, smoothstep(0.0, BEAT_TIME, t))
	if t < BEAT_TIME:
		# Wings held half-raised in the dark, trembling.
		flap_speed = 0.0
		raise = 0.6 + 0.03 * sin(t * 30.0)
	else:
		if t - delta < BEAT_TIME:
			# One huge wingbeat: glowing dust everywhere, and the darkness lifts.
			events.append("beat")
			scatter()
		raise = lerpf(-0.8, 0.0, smoothstep(BEAT_TIME + 0.15, ENTER_TIME, t)) if t > BEAT_TIME + 0.15 else lerpf(0.6, -0.8, (t - BEAT_TIME) / 0.15)
		flap_speed = 1.0
	if t >= ENTER_TIME:
		dark = 0.0
		fore_eyes = 1.0
		hind_eyes = 1.0
		head_eyes = 1.0
		raise = 0.0
		pos = HOME
		events.append("ready")
		begin("idle", idle_time())

## A drop of poison falling from its wings (dust, drawn green).
func drip() -> void:
	var w := fore_xf(0) if rng.randf() < 0.6 else hind_xf(0)
	var at := point(w * Vector2(rng.randf_range(20.0, 160.0), rng.randf_range(-230.0, -40.0)))
	dust.append({"p": at, "v": Vector2(rng.randf_range(-60.0, 10.0), rng.randf_range(20.0, 90.0)), "life": rng.randf_range(0.6, 1.2), "size": rng.randf_range(1.5, 3.0), "poison": true})
	if Quality.drop(): dust.pop_back()

## Where a fan of poison motes flies from (its near forewing's trailing edge, entity-local).
func poison_from() -> Vector2:
	return point(fore_xf(0) * Vector2(40, -120))

func scatter() -> void:
	for i in range(40):
		var a := rng.randf() * TAU
		dust.append({"p": point(Vector2(rng.randf_range(-40, 200), rng.randf_range(-220, 220))), "v": Vector2.from_angle(a) * rng.randf_range(60.0, 320.0) + Vector2(-80, 0), "life": rng.randf_range(0.8, 1.7), "size": rng.randf_range(1.5, 3.5)})
		if Quality.drop(): dust.pop_back()

func update_dust(delta: float) -> void:
	for i in range(dust.size() - 1, -1, -1):
		var d: Dictionary = dust[i]
		d.life -= delta
		d.v *= 1.0 - 1.2 * delta
		d.p += d.v * delta
		if d.life <= 0.0: dust.remove_at(i)

func start(attack: String) -> void:
	match attack:
		"gust": begin("gust_tell")
		"scales": begin("scale_tell")
		"dive": begin("dive_tell")
		"flare": begin("flare_tell")
		"poison": begin("poison_tell")

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

## --- contact -------------------------------------------------------------------------------
## Its head, thorax and abdomen hurt to touch; the wings are soft membranes.
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	var local := frame().affine_inverse() * p
	var pad_local := pad / KM
	if ((local - Vector2(-45, 0)) / Vector2(62.0 + pad_local, 40.0 + pad_local)).length() < 1.0: return true
	if ((local - Vector2(140, 18)) / Vector2(115.0 + pad_local, 30.0 + pad_local)).length() < 1.0: return true
	return false

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not exposed(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < CORE_RADIUS

func danger_lanes() -> Array:
	if phase in ["dive_tell", "dive"]: return [lane_y]
	return []

## --- drawing -------------------------------------------------------------------------------
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	if rig.gust > 0.02:
		draw_wind(n, rig)
	draw_moth(n, rig, flash)
	if rig.dark > 0.01:
		# The cave goes dark; only its eyes show.
		n.draw_rect(Rect2(rig.left_x - 20.0, rig.top_y - 20.0, 1320.0, 760.0), Color(0.005, 0.005, 0.02, 0.9 * rig.dark))
		draw_dark_eyes(n, rig)
	for d in rig.dust:
		var fade: float = clampf(d.life, 0.0, 1.0)
		var col: Color = GREEN if d.get("poison", false) else CYAN
		n.draw_circle(d.p, d.size * 2.2, Color(col, 0.15 * fade))
		n.draw_circle(d.p, d.size, Color(col.lerp(Color.WHITE, 0.6), 0.8 * fade))
	if rig.phase == "dive_tell":
		var y: float = rig.lane_y
		var alpha := 0.12 + 0.1 * sin(rig.clock * 18.0)
		n.draw_rect(Rect2(rig.left_x, y - 50.0, rig.point(Vector2(-90, 0)).x - rig.left_x, 100.0), Color(1.0, 0.3, 0.25, alpha))

## Wings darken as they tilt away (foreshorten).
static func shade(open_amount: float, tint: Color) -> Color:
	var s := lerpf(0.68, 1.0, clampf((open_amount - 0.35) / 0.6, 0.0, 1.0))
	return Color(tint.r * s, tint.g * s, tint.b * s, tint.a)

static func draw_moth(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var f: Transform2D = rig.frame()
	# Its wings glow sickly green while it gathers and flings poison.
	var wtint: Color = tint * Color.WHITE.lerp(Color(0.8, 1.2, 0.62), rig.poison_glow)
	# The far side: its wings (darker) and antenna, behind the body.
	n.draw_set_transform_matrix(f * rig.hind_xf(1))
	n.draw_texture(HIND, HIND_O, shade(rig.wing_open(0.8), wtint) * FAR)
	n.draw_set_transform_matrix(f * rig.fore_xf(1))
	n.draw_texture(FORE, FORE_O, shade(rig.wing_open(0.35), wtint) * FAR)
	draw_spot(n, FORE_SPOT, FORE_SPOT_R, rig)
	draw_antenna(n, rig, f, 1, tint * FAR)
	# Legs hang below; they tuck back during a dive.
	n.draw_set_transform(Vector2.ZERO)
	for i in range(LEGS.size()):
		var root: Vector2 = LEGS[i]
		var tuck: float = rig.sweep_back
		var swing := sin(rig.clock * 3.0 + i * 1.1) * 0.2 * (1.0 - tuck)
		var knee: Vector2 = root + Vector2.from_angle(lerpf(PI * 0.68, PI * 0.25, tuck) + swing) * 34.0
		var foot: Vector2 = knee + Vector2.from_angle(lerpf(PI * 0.42, PI * 0.05, tuck) + swing * 1.4) * 38.0
		ChrysalisRig.draw_tube(n, PackedVector2Array([f * root, f * knee, f * foot]), 7.0 * KM, 4.0 * KM, 1.0, LEG, false)
	# The core between the abdomen halves, then the halves.
	n.draw_set_transform_matrix(f)
	var o: float = rig.abd_open
	var sway := sin(rig.clock * 1.6) * 0.04
	if o > 0.02:
		var beat := 0.85 + 0.15 * sin(rig.clock * 8.0)
		n.draw_set_transform_matrix(f * Transform2D(0.0, ABD_JOINT) * Transform2D(sway, Vector2.ZERO) * Transform2D(0.0, -ABD_JOINT) * Transform2D(PI * 0.5 + 0.15, Vector2(0.25 + 0.5 * o, 0.85), 0.0, ABD_CORE))
		n.draw_colored_polygon(ChrysalisRig.ellipse(Vector2.ZERO, Vector2(40, 100)), Color(INK, 0.9))
		n.draw_texture(CORE, -Vector2(CORE.get_size()) * 0.5, Color(beat, beat, beat) * tint)
	for half in range(2):
		var turn := sway + (-0.2 * o if half == 0 else 0.2 * o)
		n.draw_set_transform_matrix(f * Transform2D(0.0, ABD_JOINT) * Transform2D(turn, Vector2.ZERO) * Transform2D(0.0, -ABD_JOINT))
		n.draw_texture([ABD_TOP, ABD_BOT][half], [ABD_TOP_O, ABD_BOT_O][half], tint)
	# Thorax and head, then the near wings (hindwing, then forewing) and the near antenna.
	n.draw_set_transform_matrix(f)
	n.draw_texture(THORAX, THORAX_O, tint)
	n.draw_texture(HEAD, HEAD_O, tint)
	var eye_col := CYAN.lerp(RED, rig.rage)
	for e in EYES:
		n.draw_colored_polygon(ChrysalisRig.ellipse(e, Vector2(12, 11) * rig.head_eyes), Color(eye_col, 0.3))
		n.draw_colored_polygon(ChrysalisRig.ellipse(e, Vector2(6.5, 6) * rig.head_eyes), Color(eye_col.lightened(0.4), 1.0))
	n.draw_set_transform_matrix(f * rig.hind_xf(0))
	n.draw_texture(HIND, HIND_O, shade(rig.wing_open(0.45), wtint))
	draw_spot(n, HIND_SPOT, HIND_SPOT_R, rig)
	n.draw_set_transform_matrix(f * rig.fore_xf(0))
	n.draw_texture(FORE, FORE_O, shade(rig.wing_open(0.0), wtint))
	draw_spot(n, FORE_SPOT, FORE_SPOT_R, rig)
	if rig.exposed():
		# Its weak point: the near forewing's eyespot burns bright.
		var beat := 0.8 + 0.2 * sin(rig.clock * 8.0)
		n.draw_colored_polygon(ChrysalisRig.ellipse(FORE_SPOT, FORE_SPOT_R * 0.9), Color(CYAN, 0.35 * beat))
		n.draw_colored_polygon(ChrysalisRig.ellipse(FORE_SPOT, FORE_SPOT_R * 0.45), Color(0.9, 1.0, 1.0, 0.8 * beat))
	draw_antenna(n, rig, f, 0, tint)
	n.draw_set_transform(Vector2.ZERO)

## A feathery antenna sweeping up and forward from the top of its head.
static func draw_antenna(n: Node2D, rig: RefCounted, f: Transform2D, side: int, tint: Color) -> void:
	var twitch: float = sin(rig.clock * 2.3 + side * 2.0) * 0.06 - 0.25 * rig.sweep_back
	n.draw_set_transform_matrix(f * Transform2D(0.0, ANTENNA_ROOT[side]) * Transform2D(-0.75 + 0.2 * side + twitch, Vector2.ONE, 0.0, Vector2.ZERO))
	n.draw_texture(ANTENNA, -ANTENNA_BASE, tint)

## Eyespots glow brighter while it winds up a scale volley.
static func draw_spot(n: Node2D, at: Vector2, r: Vector2, rig: RefCounted) -> void:
	var glow: float = rig.spot_glow
	if glow <= 0.02: return
	var beat := 0.8 + 0.2 * sin(rig.clock * 9.0)
	n.draw_colored_polygon(ChrysalisRig.ellipse(at, r * (1.1 + 0.3 * glow)), Color(CYAN, 0.16 * glow * beat))
	n.draw_colored_polygon(ChrysalisRig.ellipse(at, r * 0.72), Color(CYAN, 0.45 * glow * beat))

## In the dark, its eyes open one pair at a time: the forewing eyespots, the hindwing eyespots,
## then its own burning eye.
static func draw_dark_eyes(n: Node2D, rig: RefCounted) -> void:
	var f: Transform2D = rig.frame()
	var sets := [[FORE_SPOT, FORE_SPOT_R, rig.fore_eyes, "fore"], [HIND_SPOT, HIND_SPOT_R, rig.hind_eyes, "hind"]]
	for s in sets:
		var amount: float = s[2]
		if amount <= 0.01: continue
		for side in range(2):
			var xf: Transform2D = f * (rig.fore_xf(side) if s[3] == "fore" else rig.hind_xf(side))
			var c: Vector2 = xf * s[0]
			var r: Vector2 = s[1] * KM * (1.0 if side == 0 else 0.8)
			var open_r := Vector2(r.x, r.y * amount)
			var dim := 1.0 if side == 0 else 0.6
			n.draw_colored_polygon(ChrysalisRig.ellipse(c, open_r * 1.9), Color(CYAN, 0.12 * amount * dim))
			n.draw_colored_polygon(ChrysalisRig.ellipse(c, open_r), Color(0.6 * dim, 0.56 * dim, 0.46 * dim, 0.85))
			n.draw_colored_polygon(ChrysalisRig.ellipse(c, open_r * 0.8), Color(0.1 * dim, 0.62 * dim, 0.64 * dim))
			n.draw_colored_polygon(ChrysalisRig.ellipse(c, open_r * 0.36), INK)
	if rig.head_eyes > 0.01:
		for e in EYES:
			var c: Vector2 = f * e
			n.draw_colored_polygon(ChrysalisRig.ellipse(c, Vector2(11, 10) * rig.head_eyes), Color(CYAN, 0.4))
			n.draw_colored_polygon(ChrysalisRig.ellipse(c, Vector2(5, 4.5) * rig.head_eyes), Color(0.9, 1.0, 1.0))

static func draw_wind(n: Node2D, rig: RefCounted) -> void:
	for i in range(30):
		var y := -270.0 + fposmod(i * 41.0, 540.0)
		var x: float = rig.right_x - fposmod(rig.clock * 1400.0 + i * 173.0, rig.right_x - rig.left_x)
		var length := 120.0 + fposmod(i * 53.0, 90.0)
		n.draw_line(Vector2(x, y), Vector2(x + length, y + 6.0), Color(0.8, 0.95, 0.95, 0.45 * rig.gust), 3.0)
		n.draw_line(Vector2(x + 20.0, y + 1.0), Vector2(x + length * 0.6, y + 4.0), Color(1, 1, 1, 0.5 * rig.gust), 1.0)

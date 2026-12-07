extends "res://scripts/skills.gd"
## A read-only snapshot of the pilot's cards. Runtime counters belong to the copy.
const MAX_PATTERN := 7
const MAX_LIVE := 18
var pattern: Array = []
var muzzle_offsets := PackedVector2Array()
var burst_number := 0
var barriers := 0
var shield_spares := 0
var recharge_at := INF
var intercept_at := 0.0
var repairs := 0
var repair_at := 0.0
var seeker_at := 0.0
var gun_x := 0.0
var aim_turn := 0.0

func capture(cards: Dictionary, volley: Array, muzzle_x: float) -> void:
	levels = cards.duplicate()
	gun_x = muzzle_x
	# Recorded volley directions already include spread. Keep one of each distinct lane,
	# including parallel guns. Exclude distant duplicate-ship origins.
	for shot in volley:
		var offset: Vector2 = shot[0]
		var heading: Vector2 = shot[1]
		if absf(offset.y) <= 32 and heading.x > 0.0:
			add_lane(clampf(offset.y * 3.0, -90, 90), Vector2(-heading.x, heading.y).normalized())
	var straight: Array = pattern.filter(func(lane): return absf(lane[1].y) < 0.04)
	if straight.is_empty():
		# The pilot's compact volley recording can omit its centre when duplicates fire.
		if pattern.size() == MAX_PATTERN: pattern.pop_back()
		add_lane(0, Vector2.LEFT)
		straight.append(pattern.back())
	if has("twin") and straight.size() == 1:
		if pattern.size() == MAX_PATTERN:
			for i in range(pattern.size()-1, -1, -1):
				if absf(pattern[i][1].y) >= 0.04:
					pattern.remove_at(i)
					break
		straight[0][0] -= 20.0
		add_lane(straight[0][0] + 40.0, Vector2.LEFT)
	for angle in spread_angles():
		var dir := Vector2.LEFT.rotated(-float(angle))
		if not pattern.any(func(lane): return absf(dir.angle_to(lane[1])) < 0.04):
			add_lane(0, dir)
	# A spread fan has several lanes but charges only one light at their shared gun.
	for lane in pattern:
		var offset := gun(Vector2.ZERO, lane)
		if not muzzle_offsets.has(offset): muzzle_offsets.append(offset)
	barriers = int(has("deflector")) + lv("shieldcell")
	shield_spares = maxi(0, lv("deflector") - 1)
	repairs = lv("repair") * 2 + lv("magnet")

func add_lane(y: float, dir: Vector2) -> void:
	if pattern.size() >= MAX_PATTERN: return
	for lane in pattern:
		if absf(lane[0] - y) < 2.0 and absf(dir.angle_to(lane[1])) < 0.025: return
	pattern.append([y, dir])

func gun(centre: Vector2, lane: Array) -> Vector2:
	return centre + Vector2(gun_x, lane[0])

func lock(centre: Vector2, ship: Vector2) -> void:
	var to_ship := ship - gun(centre, pattern[0])
	aim_turn = clampf(atan2(-to_ship.y, maxf(1.0, -to_ship.x)), -0.55, 0.55)

func wing(centre: Vector2, index: int) -> Vector2:
	return centre + Vector2(43, -76 if index == 0 else 76)

func orb(centre: Vector2, index: int, clock: float) -> Vector2:
	return centre + Vector2.from_angle(clock * 2.6 + TAU * index / maxi(1, orbiter_count())) * Vector2(105, 79)

func shoot(game, centre: Vector2, charged: bool, echo: bool) -> void:
	var live := 0
	for b in game.bullets:
		if not b.friendly and b.get("mirrorshot", false): live += 1
	var room := (MAX_LIVE if charged else MAX_LIVE - MAX_PATTERN) - live
	if room <= 0: return
	# Reserve room for the full finisher. Ordinary bursts leave a breathing space.
	var fired := 0
	for lane in pattern:
		if fired >= room: break
		var dir: Vector2 = lane[1]
		if charged: dir = dir.rotated(aim_turn)
		emit_bolt(game, gun(centre,lane), dir, charged, false)
		fired += 1
	if charged or echo: return
	burst_number += 1
	if burst_number % 2 == 1:
		for i in wingmen():
			if fired >= room: break
			emit_bolt(game, wing(centre,i), Vector2.LEFT, false, false)
			fired += 1
	if fired < room and (has("seekers") or has("rockets")) and seeker_at <= 0.0:
		emit_bolt(game, centre + Vector2(-30,35), Vector2.LEFT, false, true)
		seeker_at = 2.4 - 0.35 * lv("seekers")

func emit_bolt(game, at: Vector2, dir: Vector2, charged: bool, rocket: bool) -> void:
	var critical: bool = game.rng.randf() < crit_chance()
	var speed: float = 345.0 + 15.0 * game.stage
	if charged: speed += 45.0 + 25.0 * lv("capacitor")
	if rocket: speed = 265.0
	var impact := 20 if charged else 10
	if rocket: impact += 3 * lv("rockets")
	if critical: impact += 4
	var radius := 5.0 + (3.0 + 2.0 * lv("bombbay") if charged else 0.0)
	var bolt := {"p":at, "v":dir*speed, "friendly":false, "damage":1, "hit":mini(25,impact),
		"mirrorshot":true, "age":0.0, "life":4.2, "charged":charged, "critical":critical,
		"burn_tail":10.0*lv("burn"), "mirror_chain":lv("chain"), "mirror_pierce":has("pierce"),
		"bounce":lv("ricochet"), "seeking":rocket and has("seekers"), "rocket_copy":rocket,
		"mirror_radius":radius}
	game.add_bullet(bolt)

static func move_bolt(b: Dictionary, delta: float, player: Vector2, visible_target: bool) -> void:
	b.age += delta
	if b.seeking and visible_target and b.age < 0.8:
		var turn: float = b.v.angle_to(b.p.direction_to(player))
		b.v = b.v.rotated(clampf(turn, -0.75*delta, 0.75*delta))
	if b.bounce > 0:
		var vy: float = b.v.y
		if b.p.x <= 8.0 and b.v.x < 0.0:
			b.v.x = absf(b.v.x)
		elif (b.p.y <= 86.0 and vy < 0.0) or (b.p.y >= 646.0 and vy > 0.0):
			b.v.y = -vy
		else: return
		b.v *= 0.75 + 0.10 * int(b.bounce)
		b.bounce = 0

static func draw_bolt(fx, b: Dictionary) -> void:
	var dir: Vector2 = b.v.normalized()
	var r: float = b.mirror_radius
	var colour := Color("#ff769f")
	if b.rocket_copy: colour = Color("#ffa063")
	if b.critical: colour = Color("#ffd19b")
	if b.rocket_copy:
		var fin := dir.orthogonal() * 5.0
		fx.line(b.p - dir * 6.0, b.p - dir * 16.0 + fin, 3.0, colour)
		fx.line(b.p - dir * 6.0, b.p - dir * 16.0 - fin, 3.0, colour)
	if b.burn_tail > 0:
		fx.line(b.p - dir * r, b.p - dir * (r + b.burn_tail), 5.0, Color("#ed7747"))
	fx.line(b.p, b.p - dir * (r + 10), r, colour)
	fx.disc(b.p, r, colour)
	fx.disc(b.p, r * 0.48, Color("#fff2fa"))

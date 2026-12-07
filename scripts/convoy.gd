extends RefCounted
## Five ambushes along Pip's route home. Times use the world clock so ice,
## skill choices and pausing hold Pip and the attackers together.
const Whale = preload("res://scripts/starwhale.gd")
const Ui = preload("res://scripts/ui_style.gd")
const DURATION := 72.0
const HEARTS := 5
const AMBER := Color("#ffbb62")
const MINT := Color("#96efda")
const RESCUE_RADIUS := 200.0
const THANKS_TIME := 1.25
const PINCER_WAVE := 4
const PINCER_DELAY := 4.0
const PINCER_GAP := 0.85
const STARTS := [3.0, 16.0, 29.0, 43.0, 56.0]
const PINCER_AT: float = STARTS[PINCER_WAVE] + PINCER_DELAY
# Each order gives the time after the wave starts and the height of the incoming drone.
# Later waves open with a decoy before the gunner and its opposite-lane escort arrive.
const BOARDERS := [
	[Vector2(0.85, 260), Vector2(3.10, 470)],
	[Vector2(0.65, 515), Vector2(2.10, 205), Vector2(4.35, 465)],
	[Vector2(0.65, 188), Vector2(2.75, 525), Vector2(3.65, 205), Vector2(6.25, 485)],
	[Vector2(0.70, 505), Vector2(1.65, 195), Vector2(4.0, 510), Vector2(4.95, 195), Vector2(7.0, 470)],
	[Vector2(0.65, 515), Vector2(1.85, 210), Vector2(PINCER_DELAY, 208), Vector2(PINCER_DELAY + PINCER_GAP, 536)]
]
const GUNNER_DELAY := [0.0, 1.45, 2.45, 3.4, 2.15]
# A boarder slips out of the wrecks behind the escort in the last three waves.
const REAR_ORDERS := {2: Vector2(6.1, 190), 3: Vector2(6.25, 515), 4: Vector2(5.3, 225)}
const REAR_WARNING := 1.6
var hearts := HEARTS
var position := Vector2(138, 366)
var wave := -1
var launched := 0
var gunner_launched := false
var rear_launched := false
var flash := 0.0
var intercepted := 0
var rescues := 0
var thanks := 0.0
var look := Vector2.ZERO
var rescue_at := Vector2.ZERO

func fly(game, delta: float) -> void:
	if delta <= 0.0: return
	var t: float = game.elapsed
	var reunion := smoothstep(66.0, 70.8, t)
	position.x = 138.0 + 412.0 * minf(t / 66.0, 1.0) + 324.0 * reunion
	position.y = lerpf(366.0 + 78.0 * sin(t * 0.115), 343.0 + sin(t * 2.3) * 2.0, reunion)
	thanks = maxf(0.0, thanks - delta)
	var response := sin(PI * thanks / THANKS_TIME) * (1.0 - reunion)
	position.y += response * 13.0 * look.y
	flash = maxf(0.0, flash - delta)
	if wave + 1 < STARTS.size() and t >= STARTS[wave + 1]:
		wave += 1
		launched = 0
		gunner_launched = false
		rear_launched = false
		if wave >= 2: game.spawn("ray", Vector2(1360, 225 if wave % 2 == 0 else 500))
	if wave < 0: return
	var wave_time: float = t - STARTS[wave]
	if not gunner_launched and wave_time >= GUNNER_DELAY[wave]:
		gunner_launched = true
		var hunter = game.spawn("bristleback", Vector2(1264, 510 if wave % 2 == 0 else 218))
		hunter.gunner.first = wave % 2
		if wave >= 2:
			hunter.gunner.clock = 2.25
			hunter.hp += 4
			hunter.max_hp = hunter.hp
	if REAR_ORDERS.has(wave) and not rear_launched:
		var rear: Vector2 = REAR_ORDERS[wave]
		if wave_time >= rear.x:
			rear_launched = true
			var flanker = game.spawn("drone", Vector2(-26, rear.y))
			flanker.scale.x = -1.0
			flanker.velocity.x = 185.0
	if launched >= BOARDERS[wave].size(): return
	var order: Vector2 = BOARDERS[wave][launched]
	var pincer := wave == PINCER_WAVE and launched >= 2
	if wave_time >= order.x:
		var drone = game.spawn("drone", Vector2(1264, order.y))
		if pincer: drone.set_meta(&"pincer", true)
		drone.velocity.x = 218.0 + 11.0 * wave
		drone.hp = 3
		drone.max_hp = drone.hp
		launched += 1

func steer_boarder(e, delta: float) -> void:
	# The final pair hold opposite lanes until their last turn toward Pip.
	var turn_distance := 225.0 if e.has_meta(&"pincer") else 440.0
	var speed: float = e.velocity.x if e.velocity.x > 0.0 else 218.0
	if e.position.x > position.x + turn_distance:
		e.position.x -= speed * delta
		e.position.y = e.base_y + 12.0 * sin(e.age * 3.0)
	else:
		var direction: Vector2 = e.position.direction_to(position)
		e.position += direction * (speed + 2.0) * delta
		e.rotation = clampf(-direction.y * 0.45, -0.34, 0.34)

func hits_calf(at: Vector2) -> bool:
	return ((at - position) / Vector2(62, 26)).length_squared() <= 1.0

func shell_hits_calf(from: Vector2, to: Vector2) -> bool:
	var radii := Vector2(62, 26)
	var start := (from - position) / radii
	var end := (to - position) / radii
	if start.is_equal_approx(end): return start.length_squared() <= 1.0
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO, start, end).length_squared() <= 1.0

func take_hit(game) -> void:
	if hearts <= 0 or game.state != "playing": return
	hearts -= 1
	flash = 0.45
	game.audio.play("hurt", 0.76)
	if hearts == 0: game.finish_convoy()

func pincer_lane(index: int) -> float:
	return BOARDERS[PINCER_WAVE][index].y

func in_rescue_range(at: Vector2) -> bool:
	return at.distance_squared_to(position) <= RESCUE_RADIUS * RESCUE_RADIUS

func rescue_sweep(game, from: Vector2, to: Vector2) -> void:
	if from.is_equal_approx(to): return
	for i in range(game.enemies.size() - 1, -1, -1):
		var e = game.enemies[i]
		if e.kind != "drone" or not in_rescue_range(e.position): continue
		if not e.body_hit(from, to, game.ship_pad(28)): continue
		rescue_at = e.position
		look = position.direction_to(rescue_at)
		thanks = THANKS_TIME
		rescues += 1
		game.burst(rescue_at, MINT, 10)
		game.audio.play("pip_chirp")
		game.remove_enemy(e)

func draw(n: Node2D, enemies: Array, time: float) -> void:
	if time >= 64.0:
		var arrival := smoothstep(64.0, 69.5, time)
		var mother := Vector2(lerpf(1420.0, 1029.0, arrival), 338.0 + sin(time * 2.3) * 2.0)
		Whale.draw(n, mother, time, true, 0, 1.88, time >= 70.8)
	Whale.draw(n, position, time, false, flash / 0.45, 1.0, time >= 70.8, look * sin(PI * thanks / THANKS_TIME))
	if thanks > 0.0:
		var age := THANKS_TIME - thanks
		if age < 0.32:
			n.draw_arc(rescue_at, 12.0 + age * 90.0, 0, TAU, 24, Color(MINT, 1.0 - age / 0.32), 3.0)
		Ui.icon(n, "heart", position + Vector2(23, -44 - age * 10), 7.0, Color(MINT, minf(1.0, thanks * 3.0)))
	if wave == PINCER_WAVE and time >= PINCER_AT - 1.35:
		for index in range(maxi(2, launched), 4):
			var tip := Vector2(1248, pincer_lane(index))
			n.draw_line(tip, tip + Vector2(14, -8), AMBER, 4.0)
			n.draw_line(tip, tip + Vector2(14, 8), AMBER, 4.0)
	if not rear_launched and REAR_ORDERS.has(wave):
		var rear: Vector2 = REAR_ORDERS[wave]
		var until_entry: float = STARTS[wave] + rear.x - time
		if until_entry >= 0.0 and until_entry <= REAR_WARNING:
			var tip := Vector2(32.0 + 5.0 * sin(time * 9.0), rear.y)
			n.draw_line(tip - Vector2(14, 8), tip, AMBER, 4.0)
			n.draw_line(tip - Vector2(14, -8), tip, AMBER, 4.0)
			Ui.text(n, tip + Vector2(12, 6), "REAR DRONE", 16, AMBER, true)
	for i in HEARTS:
		var heart_at := position + Vector2((i - 2) * 10, 43)
		Ui.icon(n, "heart", heart_at, 4.2, Color("#ffd1d3") if i < hearts else Color("#506171"))
	for e in enemies:
		if e.kind == "drone":
			var p: Vector2 = e.position + Vector2(0, -22)
			n.draw_line(p + Vector2(-6, -4), p, AMBER, 2.0)
			n.draw_line(p, p + Vector2(6, -4), AMBER, 2.0)
			if in_rescue_range(e.position):
				n.draw_arc(e.position, 35.0 + 2.0 * sin(time * 12.0), -1.1, 1.1, 10, MINT, 3.0)
				n.draw_arc(e.position, 35.0 + 2.0 * sin(time * 12.0), PI - 1.1, PI + 1.1, 10, MINT, 3.0)

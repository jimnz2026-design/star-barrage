extends RefCounted
## Each pressure blast drives a fresh slab across the field. Positions are in playfield pixels.
const HIT := 38
const BREAK_TIME := 0.44
const DEPTH := 224.0
var beat := -1
var cast_time := 0.0
var age := 0.0
var stage := 1
var start := Vector2.ZERO
var finish := Vector2.ZERO
var drift := Vector2.LEFT

static func warning(sector: int) -> float:
	return 1.82 - 0.06 * (sector - 1)

static func blast_time(sector: int) -> float:
	return 1.48 + 0.035 * (sector - 1)

func cast(ship: Vector2, sector: int, index: int, at: float) -> void:
	stage = sector
	beat = index
	age = 0.0
	cast_time = at
	var vertical := 1.0 if ship.y < 360.0 else -1.0
	var horizontal := 1.0 if ship.x < 390.0 else -1.0
	drift = Vector2(-1.0, 0.29 if index % 2 == 0 else -0.29).normalized()
	start = (ship + Vector2(horizontal * 86.0, vertical * 115.0)).clamp(Vector2(125, 174), Vector2(970, 536))
	var climb := 1.0 if start.y < 360.0 else -1.0
	finish = (start + Vector2(horizontal * 55.0, climb * (139.0 + 16.0 * stage))).clamp(Vector2(120, 153), Vector2(930, 558))

func blasting() -> bool:
	return beat >= 0 and age >= warning(stage) and age < warning(stage) + blast_time(stage)

func broken() -> bool:
	return age >= warning(stage) + blast_time(stage)

func travel() -> float:
	return clampf((age - warning(stage)) / blast_time(stage), 0.0, 1.0)

func target() -> Vector2:
	return start.lerp(finish, smoothstep(0.0, 1.0, travel()))

func slab() -> Vector2:
	return target() - drift * (DEPTH * 0.5)

func width_at(depth: float) -> float:
	return lerpf(95.0, 60.0, depth / DEPTH) - 3.5 * (stage - 1)

func sheltered(ship: Vector2, pad: float) -> bool:
	var offset := ship - slab()
	var depth := offset.dot(drift)
	return depth >= pad and depth <= DEPTH - pad and absf(offset.cross(drift)) + pad <= width_at(depth)

func draw(m: RefCounted, clock: float) -> void:
	if beat < 0: return
	var at := slab()
	var side := drift.orthogonal()
	var live := blasting()
	var debris := clampf((age - warning(stage) - blast_time(stage)) / BREAK_TIME, 0.0, 1.0)
	var alpha := 1.0 - smoothstep(0.0, 1.0, debris)
	var grow := lerpf(0.18, 1.0, smoothstep(0.0, 0.34, age))
	var front := side * width_at(0.0)
	var rear := side * width_at(DEPTH)
	var back := at + drift * DEPTH
	var guide := Color(0.49, 1.0, 0.86, alpha * (0.80 if live else 0.66))
	var lee := Color(0.01, 0.09, 0.17, alpha * 0.46)
	var open_end := Color(0.03, 0.19, 0.23, alpha * 0.18)
	m.quad4(at-front, at+front, back+rear, back-rear, lee, lee, open_end, open_end)
	for sign_side in [-1.0, 1.0]:
		m.line(at + front * sign_side, back + rear * sign_side, 2.4, guide)
	m.line(back-rear, back-rear * 0.7, 2.0, guide)
	m.line(back+rear, back+rear * 0.7, 2.0, guide)
	if not live and not broken():
		var aim := start.direction_to(finish)
		var across := aim.orthogonal()
		for i in 3:
			var tip := target() + aim * (22.0 + i * 18.0 + fposmod(age * 22, 12))
			m.line(tip - aim * 7.0 + across * 5.0, tip, 2.0, guide)
			m.line(tip - aim * 7.0 - across * 5.0, tip, 2.0, guide)
	# Three pieces of the same striated glacier separate along their faults under pressure.
	for j in 3:
		var c := at + side * (j - 1) * (width_at(0.0) - 39.0) * grow
		c += (side * (j-1) * 66.0 + drift * (44.0 + 12.0 * j)) * debris
		var axis := (side + drift * (0.22 * (j - 1) + 0.10)).normalized()
		var thick := axis.orthogonal()
		var tip := c + axis * (46.0 if j == 1 else 39.0) * grow
		var foot := c - axis * 41.0 * grow
		var left := c + thick * (19.0 + j * 3.0) * grow
		var right := c - thick * 24.0 * grow
		var ridge := c + axis * 13.0 * grow
		m.tri3(tip, left, ridge, Color(0.87,1,1,alpha), Color(0.14,0.50,0.72,alpha), Color(0.51,0.95,1,alpha))
		m.tri3(tip, ridge, right, Color(0.9,1,1,alpha), Color(0.25,0.72,0.82,alpha), Color(0.06,0.23,0.44,alpha))
		m.tri3(left, foot, ridge, Color(0.22,0.72,0.81,alpha), Color(0.04,0.18,0.35,alpha), Color(0.33,0.86,0.93,alpha))
		m.tri3(ridge, foot, right, Color(0.12,0.42,0.61,alpha), Color(0.05,0.23,0.40,alpha), Color(0.26,0.61,0.74,alpha))
		m.line(tip, left, 2.4, Color(0.81,0.99,1.0,alpha))
		var load := smoothstep(0.16 + j * 0.14, 0.91, travel())
		m.line(left.lerp(tip, 0.3), ridge, 2.2, Color(0.91,0.99,1,load*alpha))
		m.line(ridge, right.lerp(foot, 0.22), 1.8, Color(0.91,0.99,1,load*alpha))
	if live:
		for j in 12:
			var u := fposmod(clock * 1.9 + 0.37 * j, 1.0)
			var s := 1.0 if j % 2 == 0 else -1.0
			var chip := at + side * s * (width_at(0) + 35.0 * u) + drift * (u * 82.0 - 12.0)
			m.line(chip, chip - drift * 9.0, 2.5, Color(0.82,0.98,1.0,1.0-u))

extends RefCounted
## Bristleback. Its shell rides the swell while the two gun sockets turn independently.
const BODY = preload("res://assets/trench-isopod.png")
const BARREL = preload("res://assets/foundry-turret-gun.png")
const MOUNTS := [Vector2(12, -17), Vector2(-7, 6)]
const LENGTH := 40.0
const CHARGE := 1.0
var bearings := PackedFloat32Array([4.4, 2.0])
var fired := 0
var first := 0
var clock := 3.1
var flash := 0.0

func muzzle(pod: int) -> Vector2:
	return MOUNTS[pod] + Vector2.from_angle(bearings[pod]) * LENGTH

func step(game, e, delta: float) -> void:
	if delta <= 0.0: return
	if game.elapsed >= 63.0: fired = 2
	if fired >= 2:
		e.position.x += 170.0 * delta
	else:
		e.position.x -= (152.0 if e.position.x > 970.0 else 36.0) * delta
	e.position.y = e.base_y + sin(e.age * 0.87) * 55.0
	clock -= delta
	flash = maxf(0.0, flash - delta)
	var active := (first + fired) % 2
	for i in 2:
		var target: float = (game.convoy.position - e.position - MOUNTS[i]).angle()
		bearings[i] = rotate_toward(bearings[i], target, 1.75 * delta)
	if fired >= 2 or clock > 0.0: return
	var direction := Vector2.from_angle(bearings[active])
	game.add_bullet({"p": e.position + muzzle(active), "v": direction * 370.0,
		"friendly": false, "damage": 1, "slug": true, "convoy_shell": true})
	flash = 0.15
	fired += 1
	clock = 3.4

func draw(e: Node2D) -> void:
	var tint := Color.WHITE if e.flash <= 0.0 else Color(1.7, 1.5, 1.4)
	draw_pod(e, 0, tint)
	for j in 4:
		var root := Vector2(-27 + j * 15, 8)
		var kick := sin(e.age * 5.0 - j * 0.85)
		var knee := root + Vector2(3 + 4 * kick, 11)
		e.draw_line(root, knee, Color("#534a66"), 4.0)
		e.draw_line(knee, knee + Vector2(-7 + 3 * kick, 5), Color("#ae9aaa"), 2.0)
	e.draw_texture_rect(BODY, Rect2(-49, -23, 98, 46), false, tint)
	e.draw_circle(Vector2(-35, -1), 2.5, Color("#ffb965"))
	draw_pod(e, 1, tint)

func draw_pod(e: Node2D, i: int, tint: Color) -> void:
	var pivot: Vector2 = MOUNTS[i]
	var active := (first + fired) % 2
	var heat := clampf(1.0 - clock / CHARGE, 0, 1) if i == active and fired < 2 else 0.0
	var recoil := flash / 0.15 if fired > 0 and i != active else 0.0
	var axis := Vector2.from_angle(bearings[i])
	e.draw_circle(pivot, 9.0, Color("#232739"))
	e.draw_set_transform(pivot - axis * recoil * 3.0, bearings[i] - PI, Vector2.ONE * (LENGTH / 33.0))
	e.draw_texture(BARREL, -Vector2(34, 7), tint)
	e.draw_set_transform(Vector2.ZERO)
	e.draw_circle(pivot, 5.0, Color("#697382"))
	e.draw_circle(pivot + Vector2(-1, -1), 2.3, Color("#b2c1bf"))
	if heat > 0.0 or recoil > 0.0:
		var intensity := maxf(heat, recoil)
		var tip := muzzle(i) - axis * recoil * 3.0
		e.draw_circle(tip, 3.0 + 5.0 * intensity, Color(1, 0.45, 0.18, 0.34 * intensity))
		e.draw_circle(tip, 1.5 + 2.0 * intensity, Color(1, 0.85, 0.58, intensity))

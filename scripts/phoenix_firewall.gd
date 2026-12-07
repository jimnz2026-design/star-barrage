extends RefCounted
## Each wingbeat sweeps two banks of fire across the arena. Every bank, including its growing ends,
## uses the same coordinates for painting and damage.
const MeshBatch = preload("res://scripts/flat_mesh.gd")
const HIT := 36
const WIDTH := 56.0
const TOP := -300.0
const BOTTOM := 290.0
const LEFT := -640.0
const LANE_LIMIT := 150.0

var gap_y := 0.0
var half_gap := 58.0
var origin := Vector2.ZERO
var age := 0.0
var remaining := 0
var stage := 1
var beat := 0
var direction := -1.0
var charge_time := 1.30
var speed := 740.0

func start(sector: int, ship_y: float, lane_side: float) -> void:
	stage = sector
	remaining = 3 if sector >= 3 else 2
	beat = 0
	set_beat()
	var from := clampf(ship_y, -LANE_LIMIT, LANE_LIMIT)
	if absf(from + lane_side * 132.0) > LANE_LIMIT: lane_side = -lane_side
	gap_y = from + lane_side * 132.0

func next_lane() -> void:
	beat += 1
	set_beat()
	var shift := 179.0 + 5.0 * (stage - 1)
	gap_y += -shift if gap_y >= 0.0 else shift
	gap_y = clampf(gap_y, -LANE_LIMIT, LANE_LIMIT)

func set_beat() -> void:
	direction = -1.0 if beat % 2 == 0 else 1.0
	charge_time = 1.30 - 0.025 * (stage - 1) if beat == 0 else 1.06 - 0.025 * (stage - 1)
	speed = 740.0 + 34.0 * (stage - 1) + 56.0 * beat
	half_gap = 58.0 - 3.0 * (stage - 1) - 4.0 * beat

func release(at: Vector2) -> void:
	# Give the flame time to unfurl before reaching even a ship hugging the incoming edge.
	origin = Vector2(direction * (LEFT - 185.0), at.y)
	age = 0.0
	remaining -= 1

func edge_x(y: float) -> float:
	var bend := (y - gap_y) / 440.0
	return origin.x + direction * (age * speed - 42.0 * bend * bend - 5.0 * sin(y * 0.043 - age * 6.0))

func depth(y: float) -> float:
	var curl := sin(y * 0.067 - age * 6.4) + 0.63 * sin(y * 0.12 + age * 9.2)
	var tongue := smoothstep(-0.65, 1.1, curl)
	var tip := smoothstep(0.0, 20.0, absf(y - gap_y) - half_gap)
	return (31.0 + WIDTH * tongue) * lerpf(0.32, 1.0, tip)

func cleared() -> bool:
	return minf(direction * edge_x(TOP), direction * edge_x(BOTTOM)) > -LEFT + 108.0

func bank(upper: bool) -> Vector2:
	var reach := smoothstep(0.0, 0.19, age)
	if upper: return Vector2(lerpf(origin.y, TOP, reach), minf(gap_y - half_gap, lerpf(origin.y, BOTTOM, reach)))
	return Vector2(maxf(gap_y + half_gap, lerpf(origin.y, TOP, reach)), lerpf(origin.y, BOTTOM, reach))

func hits(p: Vector2, pad: float) -> bool:
	for upper in [true, false]:
		var span := bank(upper)
		if span.y <= span.x: continue
		var y := clampf(p.y, span.x, span.y)
		var x := edge_x(y)
		var behind := (x - p.x) * direction
		var dx := behind - clampf(behind, 0.0, depth(y))
		if dx * dx + (y - p.y) * (y - p.y) <= pad * pad:
			return true
	return false

func draw_charge(m: MeshBatch, chest: Vector2, t: float, solar: bool) -> void:
	var ember := Color("96cdff") if solar else Color("ffb250")
	var power := smoothstep(0.0, charge_time, t)
	# The two streams converge only by the bird. On the player's side the opening is clear.
	for upper in [true, false]:
		var sign_y := -1.0 if upper else 1.0
		var lip := gap_y + sign_y * half_gap
		var rim := TOP if upper else BOTTOM
		var shoulder := chest + Vector2(19.0, 28.0 * sign_y)
		m.glow(shoulder, 27.0 + 14.0 * power, Color(ember, 0.19 + 0.33 * power))
		for i in 22:
			var u := fposmod(t * (0.55 + power * 0.40) + i * 0.618, 1.0)
			var y := lerpf(lip + 8.0 * sign_y, rim, fposmod(i * 0.382 + 0.14, 1.0))
			var bend := smoothstep(0.7, 1.0, u)
			var point := Vector2(lerpf(LEFT - 15.0, chest.x, u), lerpf(y, chest.y + 28.0 * sign_y, bend))
			var flow := Vector2(1.0, (chest.y - y) * bend / 115.0).normalized()
			var fade := sin(PI * u) * (0.48 + 0.45 * power)
			m.line(point - flow * (6.0 + 20.0 * u), point, 2.8, Color(ember, fade))
			m.dot(point, 2.3, Color(ember.lightened(0.48), fade))
		# Broken mint marks sit on the fire side of the safe opening.
		var guide := Color(0.68, 1.0, 0.88, 0.80 + 0.16 * power)
		for i in 22:
			var x := LEFT + 18.0 + i * 58.0
			m.line(Vector2(x, lip), Vector2(x + 25.0, lip), 2.8, guide)
			if i % 4 == 1:
				var arrow := Vector2(x + 10.0 + 8.0 * direction * fposmod(t * 2.0, 1.0), lip)
				m.line(arrow + Vector2(-8.0 * direction, 5.0), arrow, 2.4, guide)
				m.line(arrow, arrow + Vector2(-8.0 * direction, -5.0), 2.4, guide)

## Two strips, one draw call. The fixed triangles and UV storage are reused each frame.
class Front extends Node2D:
	const MATERIAL = preload("res://scripts/phoenix_flame.gdshader")
	const CORONA = preload("res://assets/phoenix-corona.png")
	const PAINT_WIDTH := 170.0
	const STEPS := 68
	var verts := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var paint := ShaderMaterial.new()

	func _ready() -> void:
		paint.shader = MATERIAL
		paint.set_shader_parameter("solar", float(get_parent().rig.form))
		material = paint
		texture_filter = TEXTURE_FILTER_LINEAR
		verts.resize(4 * (STEPS + 1))
		uv.resize(verts.size())
		colors.resize(verts.size())
		for side in 2:
			for i in STEPS:
				var a := 2 * (side * (STEPS + 1) + i)
				indices.append_array(PackedInt32Array([a, a+1, a+2, a+2, a+1, a+3]))

	func refresh(active: bool) -> void:
		visible = active
		if active: queue_redraw()

	func _draw() -> void:
		var wall = get_parent().rig.wall
		paint.set_shader_parameter("travel", wall.age)
		for side in 2:
			var span: Vector2 = wall.bank(side == 0)
			for i in STEPS + 1:
				var y := lerpf(span.x, maxf(span.x, span.y), float(i) / STEPS)
				var x: float = wall.edge_x(y)
				var width: float = wall.depth(y)
				var lip := smoothstep(0.0, 42.0, absf(y - wall.gap_y) - wall.half_gap)
				var wake := width + lerpf(7.0, 76.0, lip)
				var a := 2 * (side * (STEPS + 1) + i)
				verts[a] = Vector2(x + 12.0 * wall.direction, y)
				verts[a+1] = Vector2(x - wake * wall.direction, y)
				uv[a] = Vector2(-12.0 / PAINT_WIDTH, y / 338.0)
				uv[a+1] = Vector2(wake / PAINT_WIDTH, y / 338.0)
				colors[a] = Color(width / PAINT_WIDTH, lip, 0.0)
				colors[a+1] = colors[a]
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, verts, colors, uv, bones, weights, CORONA.get_rid())

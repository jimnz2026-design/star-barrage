extends Node2D
## Painted plumage over the same projected joints that the Phoenix uses for wing contact.
const Rig = preload("res://scripts/phoenix_rig.gd")
const FlightWing = preload("res://scripts/phoenix_wing.gd")
const ATLAS = preload("res://assets/phoenix-plumage.png")
const EGG = preload("res://assets/phoenix-egg.png")
const BODY := Rect2(4, 4, 500, 292)
const WING := Rect2(516, 4, 500, 265)
const STREAMER := Rect2(4, 311, 500, 46)
const BODY_BOUNDS := Rect2(-153, -101, 278, 162)
const BEAK_REGION := Rect2(518, 311, 63, 29)
const BEAK_PLACE := Rect2(436, 92, 63, 29)
const BEAK_HINGE := Vector2(442, 98)
const HEART_REGION := Rect2(640, 275, 104, 104)
const HEART_PLACE := Rect2(281, 141, 104, 104)
const SOLAR_ROW := 384
const TAIL_SECTIONS := 10

## UVs and triangles are fixed for the lifetime of each strip. Only its contour moves.
class FeatherStrip:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	var colors := PackedColorArray([Color.WHITE])
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()

	func _init(columns: PackedFloat32Array, region: Rect2, atlas_size: Vector2) -> void:
		points.resize(columns.size() * 2)
		for i in columns.size():
			var x := region.position.x + columns[i] * region.size.x
			uv.append(Vector2(x, region.position.y) / atlas_size)
			uv.append(Vector2(x, region.end.y) / atlas_size)
			if i > 0:
				var a := 2 * (i - 1)
				triangles.append_array(PackedInt32Array([a, a + 1, a + 2, a + 2, a + 1, a + 3]))

	func section(i: int, top: Vector2, bottom: Vector2) -> void:
		points[i * 2] = top
		points[i * 2 + 1] = bottom

	func paint(canvas: RID, texture: RID, tint: Color) -> void:
		colors[0] = tint
		RenderingServer.canvas_item_add_triangle_array(canvas, triangles, points, colors, uv, bones, weights, texture)

var rig: Rig
var body_region := BODY
var beak_region := BEAK_REGION
var heart_region := HEART_REGION
var sprite_to_model := Transform2D.IDENTITY
var wing: FeatherStrip
var pinions: FlightWing
var torso_points := PackedVector2Array()
var torso_rest := PackedVector2Array()
var torso_uv := PackedVector2Array()
var torso_indices := PackedInt32Array()
var torso_colors := PackedColorArray()
var torso_relief := PackedFloat32Array()
var torso_normals := PackedVector3Array()
var streamer: FeatherStrip
var fire := Node2D.new()
var front := Rig.Firewall.Front.new()
var warnings := Node2D.new()
var tail_centres := PackedVector2Array()
var painted_form := 0
var solar_uvs: Array[PackedVector2Array] = []
var shell_halves: Array[FeatherStrip] = []
var fracture := PackedVector2Array()
var egg_fire: Sprite2D

func _ready() -> void:
	rig = get_parent().phoenix
	texture_filter = TEXTURE_FILTER_LINEAR
	var pixel := BODY_BOUNDS.size / BODY.size
	sprite_to_model = Transform2D(Vector2(pixel.x, 0), Vector2(0, pixel.y), BODY_BOUNDS.position - BODY.position * pixel)
	wing = FeatherStrip.new(PackedFloat32Array([0, 0.25, 0.52, 0.76, 1]), WING, ATLAS.get_size())
	pinions = FlightWing.new(0)
	build_torso()
	var columns := PackedFloat32Array()
	for i in TAIL_SECTIONS + 1:
		columns.append(float(i) / TAIL_SECTIONS)
	streamer = FeatherStrip.new(columns, STREAMER, ATLAS.get_size())
	tail_centres.resize(columns.size())
	if rig.form == 1:
		# Both atlas rows are ready before the shell opens.
		for coords in [torso_uv, wing.uv, streamer.uv, pinions.uv]:
			var shifted: PackedVector2Array = coords.duplicate()
			for i in shifted.size():
				shifted[i].y += 0.5
			solar_uvs.append(shifted)
		build_shell()
		egg_fire = Sprite2D.new()
		egg_fire.texture = Rig.Firewall.Front.CORONA
		egg_fire.scale = Vector2(220, 280) / egg_fire.texture.get_size()
		egg_fire.position = Rig.EGG_PERCH - Vector2(0, 39)
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/phoenix_egg_fire.gdshader")
		paint.set_shader_parameter("shell", EGG)
		egg_fire.material = paint
		egg_fire.hide()
		add_child(egg_fire)
		update_plumage()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fire.material = additive
	fire.draw.connect(func(): Rig.draw_glow(fire, rig))
	warnings.draw.connect(func(): Rig.draw_top(warnings, rig))
	add_child(fire)
	front.visible = false
	add_child(front)
	add_child(warnings)

func refresh() -> void:
	update_plumage()
	if egg_fire != null:
		var burn := rig.shell_opacity()
		if rig.phase == "hatch":
			burn *= 1.0 - smoothstep(0.0, 0.57, rig.ptime)
		egg_fire.visible = burn > 0.005
		if egg_fire.visible:
			var paint: ShaderMaterial = egg_fire.material
			var blue := 1.0 if rig.phase == "hatch" else 0.0
			if rig.phase == "incubate": blue = smoothstep(Rig.INCUBATION - 0.95, Rig.INCUBATION, rig.ptime)
			paint.set_shader_parameter("age", rig.clock)
			paint.set_shader_parameter("strength", burn)
			paint.set_shader_parameter("blue", blue)
	queue_redraw()
	fire.queue_redraw()
	front.refresh(rig.phase == "super_wave")
	warnings.queue_redraw()

func update_plumage() -> void:
	if painted_form == 1 or rig.plumage_form() == 0: return
	painted_form = 1
	var row := Vector2(0, SOLAR_ROW)
	beak_region.position += row
	heart_region.position += row
	torso_uv = solar_uvs[0]
	wing.uv = solar_uvs[1]
	streamer.uv = solar_uvs[2]
	pinions.uv = solar_uvs[3]

func build_shell() -> void:
	# Cutting both pieces along the same edge lets the intact markings line up exactly.
	var seam := PackedFloat32Array([0.53, 0.54, 0.46, 0.52, 0.43, 0.57, 0.51, 0.56, 0.44, 0.49, 0.46])
	var columns := PackedFloat32Array()
	var size := Vector2(112, 150)
	for i in seam.size():
		var u := float(i) / (seam.size() - 1)
		columns.append(u)
		fracture.append((Vector2(u, seam[i]) - Vector2(0.5, 0.5)) * size)
	for half in 2:
		var strip := FeatherStrip.new(columns, Rect2(0, 0, 1, 1), Vector2.ONE)
		for i in columns.size():
			var top := Vector2(columns[i], 0.0 if half == 0 else seam[i])
			var bottom := Vector2(columns[i], seam[i] if half == 0 else 1.0)
			strip.uv[i * 2] = top
			strip.uv[i * 2 + 1] = bottom
			strip.section(i, (top - Vector2(0.5, 0.5)) * size, (bottom - Vector2(0.5, 0.5)) * size)
		shell_halves.append(strip)

func draw_shell() -> void:
	var alpha := rig.shell_opacity()
	if alpha <= 0.001: return
	var age := rig.ptime
	var hatch := age * 0.74 if rig.phase == "hatch" else 0.0
	var crack := smoothstep(Rig.INCUBATION - 1.30, Rig.INCUBATION - 0.10, age) if rig.phase == "incubate" else 0.0
	var rock := sin(age * 19.0) * crack * 0.055
	var size := lerpf(0.80, 1.0, alpha) if rig.phase == "molt" else 1.0
	for half in 2:
		var velocity := Vector2(76, -206) if half == 0 else Vector2(-57, 38)
		var offset := velocity * hatch + Vector2.DOWN * 270.0 * hatch * hatch
		var angle := rock + hatch * (2.0 if half == 0 else -1.48)
		draw_set_transform(Rig.EGG_PERCH + offset, angle, Vector2.ONE * size)
		shell_halves[half].paint(get_canvas_item(), EGG.get_rid(), Color(1, 1, 1, alpha))
	if crack > 0.0:
		# The fissure travels outward from its first blue spark.
		for i in range(1, fracture.size() - 2):
			var light := clampf(crack * 2.3 - absf(i - 4.5) * 0.32, 0.0, 1.0)
			draw_line(fracture[i], fracture[i+1], Color(0.31, 0.81, 1.0, light * 0.5), 5.0, true)
			draw_line(fracture[i], fracture[i+1], Color(0.84, 0.96, 1.0, light), 1.7, true)
	draw_set_transform(Vector2.ZERO)

## A shallow convex breast under the painting gives the flank parallax and a travelling
## highlight when it banks. Leave the throat seam and heart registered to their overlays.
func build_torso() -> void:
	const COLS := 15
	const ROWS := 10
	for y in ROWS + 1:
		for x in COLS + 1:
			var uv := Vector2(float(x) / COLS, float(y) / ROWS)
			var pixel := BODY.position + BODY.size * uv
			var local := (uv - Vector2(0.60, 0.67)) / Vector2(0.41, 0.36)
			var depth := sqrt(maxf(0.0, 1.0 - local.length_squared()))
			var anchored := smoothstep(48.0, 95.0, pixel.distance_to(HEART_PLACE.get_center()))
			torso_relief.append(depth * anchored)
			torso_normals.append(Vector3(local.x, -local.y, maxf(0.3, depth)).normalized())
			torso_rest.append(pixel)
			torso_uv.append((body_region.position + body_region.size * uv) / ATLAS.get_size())
			if x == 0 or y == 0: continue
			var i := y * (COLS + 1) + x
			torso_indices.append_array(PackedInt32Array([i-COLS-2, i-COLS-1, i, i-COLS-2, i, i-1]))
	torso_colors.resize(torso_rest.size())
	torso_points.resize(torso_rest.size())

func draw_torso(tint: Color, bank: float) -> void:
	var light := Vector3(-0.28 + bank * 0.8, 0.65, 0.72).normalized()
	var shoulder_shadow := Vector2(278.0 - 24.0 * bank, 163.0 + rig.theta * 12.0)
	for i in torso_rest.size():
		torso_points[i] = torso_rest[i] + Vector2(11.0 * bank, -5.0 * bank) * torso_relief[i]
		var under_wing := (torso_rest[i] - shoulder_shadow) / Vector2(102.0, 48.0)
		var shadow := maxf(0.0, 1.0 - under_wing.length_squared())
		var shade := 0.94 + 0.19 * torso_normals[i].dot(light) - shadow * 0.22
		torso_colors[i] = tint * Color(shade, shade, 0.08 + shade * 0.92)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), torso_indices, torso_points, torso_colors, torso_uv, wing.bones, wing.weights, ATLAS.get_rid())

func _draw() -> void:
	if rig == null: return
	if rig.shown > 0.01: draw_bird()
	if not shell_halves.is_empty(): draw_shell()

func draw_bird() -> void:
	var sheen := 0.12 * rig.heat
	var tint := Color(1.0 + sheen, 1.0 + sheen, 1.0 + sheen, rig.shown)
	if rig.phase == "hatch":
		tint *= Color(0.66, 1.12, 1.48).lerp(Color.WHITE, smoothstep(0.80, 1.62, rig.ptime))
	var near_side := 1.0 if rig.basis.z.z >= 0.0 else -1.0
	var layout := rig.wing_layout()
	draw_tail(tint)
	draw_wing(-near_side, layout, tint * Color(0.66, 0.68, 0.75))
	# A point in the painting uses the same screen axes as the heart and breath origin.
	var forward := rig.point(Vector3.RIGHT) - rig.pos
	var down := rig.point(Vector3.DOWN) - rig.pos
	var bank := cos(rig.flap - 0.25) * rig.flap_amp * rig.spread
	var keel := Vector2(Rig.HEART_M.x, -Rig.HEART_M.y)
	var pitch := -bank * 0.12
	var rock := Transform2D(pitch, keel - keel.rotated(pitch))
	var body_pose := Transform2D(forward, down, rig.pos) * rock * sprite_to_model
	var gape := Transform2D(0.0, BEAK_HINGE) * Transform2D(0.50 * rig.beak, Vector2.ZERO) * Transform2D(0.0, -BEAK_HINGE)
	draw_set_transform_matrix(body_pose)
	if rig.beak > 0.15:
		var tip := Vector2(494, 114)
		draw_colored_polygon(PackedVector2Array([BEAK_HINGE, tip, gape * tip]), Color(0.19, 0.046, 0.055, rig.shown))
	draw_set_transform_matrix(body_pose * gape)
	draw_texture_rect_region(ATLAS, BEAK_PLACE, beak_region, tint)
	draw_set_transform_matrix(body_pose)
	draw_torso(tint, bank)
	draw_set_transform(Vector2.ZERO)
	draw_wing(near_side, layout, tint)
	var exposure := rig.heart * (1.0 - rig.stone) * rig.shown
	if exposure > 0.01 and rig.active():
		var pulse := 0.9 + 0.1 * sin(rig.clock * 6.0)
		var hit := clampf(float(get_parent().core_flash) / 0.1, 0.0, 1.0)
		var light := Color(1.0 + hit * 0.35, 1.0 + hit * 0.42, 1.0 + hit * 0.48, exposure * pulse)
		draw_set_transform_matrix(body_pose)
		draw_texture_rect_region(ATLAS, HEART_PLACE, heart_region, light)
		draw_set_transform(Vector2.ZERO)

func draw_wing(side: float, layout: Array, tint: Color) -> void:
	pinions.pose(rig, side, layout, tint)
	pinions.paint(get_canvas_item())
	for i in pinions.projected_lead.size():
		wing.section(i, pinions.projected_lead[i], pinions.projected_trail[i])
	wing.paint(get_canvas_item(), ATLAS.get_rid(), tint)

func draw_tail(tint: Color) -> void:
	if rig.trail.size() < 2: return
	var base := rig.point(Rig.TAIL_M)
	var back := Vector2.from_angle(rig.heading + PI)
	var scale_factor := rig.k * rig.scale_in
	for plume in 3:
		var length := (234.0 if plume == 1 else 185.0) * scale_factor
		var index := rig.trail.size() - 1
		var previous := base
		var distance := 0.0
		for i in TAIL_SECTIONS + 1:
			var u := float(i) / TAIL_SECTIONS
			var target := u * length
			# Break the history at rebirth so a plume never bridges two sides of the arena.
			while index >= 0:
				var step := previous.distance_to(rig.trail[index])
				if step > 64.0 * rig.k:
					index = -1
					break
				if distance + step > target: break
				distance += step
				previous = rig.trail[index]
				index -= 1
			var direction := previous.direction_to(rig.trail[index]) if index >= 0 else back
			var splay := (plume - 1) * 36.0 * u + sin(rig.clock * 3.5 - u * 5.0 + plume) * 7.0 * u
			tail_centres[i] = previous + direction * (target - distance) + direction.orthogonal() * splay * scale_factor
		for i in TAIL_SECTIONS + 1:
			var tangent := tail_centres[maxi(0, i - 1)].direction_to(tail_centres[mini(TAIL_SECTIONS, i + 1)])
			var half_width := tangent.orthogonal() * 13.0 * scale_factor
			streamer.section(i, tail_centres[i] - half_width, tail_centres[i] + half_width)
		streamer.paint(get_canvas_item(), ATLAS.get_rid(), tint)

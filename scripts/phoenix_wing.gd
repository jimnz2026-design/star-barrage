extends RefCounted
## The flight feathers share a draw call per wing. Their roots ride the combat joints,
## while their shafts bend in model space. Only the last projection is two-dimensional.
const Rig = preload("res://scripts/phoenix_rig.gd")
const FLIGHT = preload("res://assets/phoenix-flight.png")
const SECONDARIES := 8
const PRIMARIES := 8
const COUNT := SECONDARIES + PRIMARIES
const SECTIONS := 4
const ROWS := 3
const LIGHT := Vector3(-0.36, 0.65, 0.67)

var points := PackedVector2Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var joints := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var projected_lead := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var projected_trail := projected_lead.duplicate()

func _init(form: int) -> void:
	points.resize(COUNT * (SECTIONS + 1) * ROWS)
	colors.resize(points.size())
	for feather in COUNT:
		var kind := 2 if feather < SECONDARIES else (1 if feather < SECONDARIES + 4 else 0)
		for col in SECTIONS + 1:
			for row in ROWS:
				uv.append(Vector2(3.0 + 378.0 * col / SECTIONS, form * 192 + kind * 64 + 3.0 + row * 29.0) / FLIGHT.get_size())
				if col == 0 or row == 0: continue
				var b := feather * (SECTIONS + 1) * ROWS + col * ROWS + row
				indices.append_array(PackedInt32Array([b-ROWS-1, b-ROWS, b, b-ROWS-1, b, b-1]))

func pose(rig: Rig, side: float, layout: Array, tint: Color) -> void:
	var wrist: Vector2 = layout[1]
	joints[0] = Vector3(Rig.SHOULDER.x, Rig.SHOULDER.y, Rig.SHOULDER.z * side)
	for j in 3:
		joints[j+1] = rig.wing_point(side, layout[j], j == 2, wrist.x)
	var raised := sin(rig.flap)
	var recovery := cos(rig.flap) * rig.flap_amp
	# The wrist stays forward as the elbow starts down; then the fingers sweep through.
	joints[1] += Vector3(-4.0, 3.0, 0.0)
	joints[2] += Vector3(-14.0 - 8.0 * recovery, 6.0 * recovery, 0.0) * rig.spread
	joints[3] += Vector3(-28.0 - 20.0 * recovery, 10.0 * recovery, 0.0) * rig.spread
	var last_root := Vector3.ZERO
	var last_tip := Vector3.ZERO
	var shoulder_screen := rig.point(joints[0])
	var shoulder_depth := (rig.basis * joints[0]).z
	var eye_distance := 940.0 * rig.k * rig.scale_in
	for feather in COUNT:
		var outer := feather >= SECONDARIES
		var f := float(feather - SECONDARIES) / (PRIMARIES - 1) if outer else float(feather) / SECONDARIES
		var root: Vector3
		if outer:
			root = joints[2].lerp(joints[3], 0.05 + 0.95 * f)
		elif f < 0.5:
			root = joints[0].lerp(joints[1], f * 2.0)
		else:
			root = joints[1].lerp(joints[2], f * 2.0 - 1.0)
		var fan := lerpf(0.45, 1.09, f) if outer else lerpf(-0.18, 0.45, f)
		fan = lerpf(0.05 + fan * 0.22, fan - recovery * 0.21, rig.spread)
		var vane_length := lerpf(131.0, 153.0, f) if outer else lerpf(92.0, 139.0, f)
		vane_length *= lerpf(0.78, 1.0, rig.spread)
		var half_width := lerpf(24.0, 15.0, f) if outer else lerpf(29.0, 25.0, f)
		var delay := (0.6 + 0.55 * f) if outer else (0.25 + 0.3 * f)
		var sweep_phase := rig.flap - delay
		var loaded_stroke := sin(sweep_phase - 0.28 * sin(sweep_phase))
		var angle := rig.flap_base - 0.27 + rig.flap_amp * 1.6 * loaded_stroke
		var outward := Vector3(0.0, sin(angle), side * cos(angle))
		var dorsal := Vector3(0.0, cos(angle), -side * sin(angle))
		var along := Vector3.LEFT * cos(fan) + outward * sin(fan)
		var across := Vector3.RIGHT * sin(fan) + outward * cos(fan)
		if rig.wing_cup > 0.0:
			along = along.lerp(Vector3(-0.25 + 0.45 * f, -0.88, side * 0.18), rig.wing_cup)
			across = across.lerp(Vector3.RIGHT, rig.wing_cup * 0.83)
			vane_length *= 1.0 - 0.33 * rig.wing_cup
		# Rotate the vane about its shaft. The downstroke presents the broad surface;
		# on the recovery the feathers twist, leaving slots between the outer fingers.
		var twist := rig.spread * (0.22 + recovery * (0.9 if outer else 0.5))
		across = across * cos(twist) + dorsal * sin(twist)
		var normal := (rig.basis * along.cross(across)).normalized()
		if normal.z < 0.0: normal = -normal
		var lit := clampf(0.95 + normal.dot(LIGHT) * 0.37, 0.65, 1.30)
		var backlit := smoothstep(-0.18, 0.66, -(rig.basis * dorsal).normalized().z)
		var feather_tint := tint * Color(1.0 + 0.19 * backlit, 1.0 + 0.08 * backlit, 1.0 - 0.10 * backlit)
		var bend := (sin(rig.flap - delay - 0.8) - raised) * rig.flap_amp * (42.0 if outer else 23.0)
		var vane_width := rig.basis * across * half_width
		var raised_shaft := rig.basis * dorsal * 4.5
		for col in SECTIONS + 1:
			var u := float(col) / SECTIONS
			var centre := root + along * vane_length * u
			centre += dorsal * (bend * u * u + 7.0 * sin(PI * u))
			var view := rig.basis * centre
			# A mild perspective projection gives the approaching wing breadth. Magnification
			# is one at the shoulder, so the attachment stays registered to the torso.
			var perspective := clampf(eye_distance / (eye_distance - view.z + shoulder_depth), 0.85, 1.20)
			var mid := shoulder_screen + (rig.pos + Vector2(view.x, -view.y) - shoulder_screen) * perspective
			var width := Vector2(vane_width.x, -vane_width.y) * perspective
			var ridge := Vector2(raised_shaft.x, -raised_shaft.y) * (sin(PI * u) * perspective)
			var v := (feather * (SECTIONS + 1) + col) * ROWS
			points[v] = mid - width
			points[v+1] = mid + ridge
			points[v+2] = mid + width
			var illumination := lit * lerpf(0.78, 1.12, u)
			colors[v] = feather_tint * Color(illumination, illumination, illumination)
			colors[v+1] = feather_tint * Color(illumination * 1.12, illumination * 1.08, illumination * 1.02)
			colors[v+2] = feather_tint * Color(illumination * 0.81, illumination * 0.84, illumination * 0.91)
			if feather == COUNT - 1 and col == SECTIONS:
				last_root = root
				last_tip = centre
	# A domed mantle of smaller coverts overlaps the quills. It is wide at the shoulder
	# and tapers back into the outer hand, leaving the moving primaries exposed.
	for i in 5:
		var lead := joints[mini(i, 3)]
		if i == 4: lead = last_root.lerp(last_tip, 0.49)
		var u := i / 4.0
		var depth := sin(PI * u) * 15.0 + 6.0
		var fold := lerpf(0.68, 1.0, rig.spread)
		var aft := Vector3(-lerpf(79.0, 44.0, u) * fold, -12.0 - 5.0 * recovery, side * 7.0)
		var depth_shift := (rig.basis * lead).z - shoulder_depth
		var perspective := clampf(eye_distance / (eye_distance - depth_shift), 0.85, 1.20)
		projected_lead[i] = shoulder_screen.lerp(rig.point(lead + Vector3(5.0, depth, 0.0)), perspective)
		projected_trail[i] = shoulder_screen.lerp(rig.point(lead + aft), perspective)

func paint(canvas: RID) -> void:
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, points, colors, uv, bones, weights, FLIGHT.get_rid())

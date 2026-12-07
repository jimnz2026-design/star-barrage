extends RefCounted
## Brood Jelly: pixel bell on a small deforming grid, plus procedural stingers and
## frilled mouth-arms drawn as snapped pixels so they match the painted sprites.
const BELL = preload("res://assets/brood-jelly.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A jelly was ~60 draw calls (every strand piece and speck its own): now about 10. The
## six stingers are drawn as a few multi-lines (one per outline/body width), their specks as rects
## (which batch), the two mouth-arms and the knot in a FlatMesh batch.
static var fm: RefCounted = null
const PX := 1.5                      # screen units per art pixel
const BELL_SIZE := Vector2(62, 70)*PX
const COLUMNS := 8
const ROWS := 8
const STINGERS := 6
const SEGMENTS := 16
const OUTLINE := Color("040b0f")
const STINGER := Color("163c42")
const ARM := Color("234f52")
const ARM_EDGE := Color("5f9a8c")
const NEMATOCYST := Color("7ef0cf")
## The bell's squeeze repeats every PULSE seconds, so its meshes are built once (FRAMES of them,
## shared by every jelly) and each jelly just picks the frame for its age.
const PULSE := 1.0 / 0.62
const FRAMES := 48
static var frames: Array = []
var mesh: ArrayMesh

func _init() -> void:
	if frames.is_empty():
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		for y in range(ROWS+1):
			for x in range(COLUMNS+1):
				uv.append(Vector2(float(x)/COLUMNS, float(y)/ROWS))
		for y in range(ROWS):
			for x in range(COLUMNS):
				var a := y*(COLUMNS+1)+x
				indices.append_array(PackedInt32Array([a,a+1,a+COLUMNS+2,a,a+COLUMNS+2,a+COLUMNS+1]))
		for f in range(FRAMES):
			frames.append(build(PULSE * f / FRAMES, uv, indices))
	update(0.0)

## 0 relaxed, 1 fully squeezed. A quick squeeze, then a slow relaxation.
static func contraction(age: float) -> float:
	var p := fposmod(age*0.62, 1.0)
	if p < 0.2: return smoothstep(0.0, 0.2, p)
	return 1.0-smoothstep(0.2, 0.85, p)

## Forward thrust follows each squeeze.
static func thrust(age: float) -> float:
	var p := fposmod(age*0.62, 1.0)
	return smoothstep(0.04, 0.2, p)*exp(-5.0*maxf(0.0, p-0.2))

## Smooth, lagging version of the pulse for trailing strands.
static func trail(age: float) -> float:
	return 0.5-0.5*cos(TAU*(fposmod(age*0.62, 1.0)-0.12))

## Dome faces left (u = 0), the scalloped mouth rim faces right (u = 1).
static func point(u: float, v: float, age: float) -> Vector2:
	var c := contraction(age)
	var p := (Vector2(u, v)-Vector2(0.5, 0.5))*BELL_SIZE
	# The rim squeezes hardest; the crown bulges forward as water is expelled.
	p.y *= 1.0-c*0.3*pow(u, 1.2)
	p.x -= c*7.0*(1.0-u)
	p.x += c*5.0*u
	# The rim ripples twice per pulse (locked to the pulse so the bell's frames repeat).
	p.y += sin(fposmod(age*0.62, 1.0)*TAU*2.0+u*5.0)*c*1.4*u
	return p

static func build(age: float, uv: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	for y in range(ROWS+1):
		for x in range(COLUMNS+1):
			var p := point(float(x)/COLUMNS, float(y)/ROWS, age)
			vertices.append(Vector3(p.x, p.y, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func update(age: float) -> void:
	mesh = frames[int(fposmod(age / PULSE, 1.0) * FRAMES) % FRAMES]

## Stinger centreline. Streams straight during thrust, bunches as the bell relaxes,
## and trails opposite to vertical travel.
static func stinger(i: int, age: float, velocity: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	var v := lerpf(0.12, 0.88, float(i)/(STINGERS-1))
	var anchor := point(0.9, v, age)
	var lag := trail(age)
	var segment := 7.2*(1.0-0.16*lag)+float(i % 3)*0.6
	for k in range(SEGMENTS):
		var t := float(k)/(SEGMENTS-1)
		var wave := sin(age*3.1-k*0.55+i*1.7)*pow(t, 1.2)*(13.0-5.0*lag)
		var drag := -velocity.y*0.07*pow(t, 1.4)
		path.append(anchor+Vector2(k*segment, wave+drag+(v-0.5)*t*18.0))
	return path

static func snap(p: Vector2) -> Vector2:
	return (p/PX).floor()*PX

## Continuous tapered strand: dark outline pass, then body, drawn as short segments.
## (Drawn as a few connected polylines, each a little thinner than the last, instead of a line
## and a joint circle per segment: the same look for a fraction of the draw work.)
const STRAND_CHUNKS := 3
static func draw_strand(n, path: PackedVector2Array, width: Array, color: Color, edge: Color) -> void:
	var count := path.size()
	for pass_index in range(2):
		var col := OUTLINE if pass_index == 0 else color
		for c in range(STRAND_CHUNKS):
			var a := c * (count - 1) / STRAND_CHUNKS
			var b := (c + 1) * (count - 1) / STRAND_CHUNKS
			var w: float = width[(a + b) / 2]*PX+(2.0*PX if pass_index == 0 else 0.0)
			n.draw_polyline(path.slice(a, b + 1), col, w)
	# Sparse lighter speckles give the flesh a pixel texture.
	for k in range(1, path.size(), 2):
		n.draw_rect(Rect2(snap(path[k])-Vector2(0, PX), Vector2(PX, PX)), edge)

static func draw_jelly(n: Node2D, rig: RefCounted, age: float, flash: float, velocity: Vector2) -> void:
	var c := contraction(age)
	if fm == null: fm = FlatMesh.new()
	# The stingers: every strand's piece c (of STRAND_CHUNKS) has the same width, so each pass and
	# piece is one multi-line for all six.
	var lines: Array[PackedVector2Array] = []
	for j in range(STRAND_CHUNKS): lines.append(PackedVector2Array())
	var specks := PackedVector2Array()
	var cells := PackedVector2Array()
	var cell_a := PackedFloat32Array()
	var count := SEGMENTS
	for i in range(STINGERS):
		var path := stinger(i, age, velocity)
		for j in range(STRAND_CHUNKS):
			var a := j * (count - 1) / STRAND_CHUNKS
			var b := (j + 1) * (count - 1) / STRAND_CHUNKS
			for k in range(a, b):
				lines[j].append(path[k])
				lines[j].append(path[k + 1])
		for k in range(1, count, 2): specks.append(snap(path[k]) - Vector2(0, PX))
		# Stinging cells flicker along each strand.
		for k in range(3, count, 3):
			cells.append(snap(path[k]))
			cell_a.append(0.35 + 0.6 * (0.5 + 0.5 * sin(age * 6.0 - k * 0.9 + i)))
	for pass_index in range(2):
		var col := OUTLINE if pass_index == 0 else STINGER
		for j in range(STRAND_CHUNKS):
			var a := j * (count - 1) / STRAND_CHUNKS
			var b := (j + 1) * (count - 1) / STRAND_CHUNKS
			var w: float = lerpf(1.8, 0.8, float((a + b) / 2) / (count - 1)) * PX + (2.0 * PX if pass_index == 0 else 0.0)
			n.draw_multiline(lines[j], col, w)
	var speck := STINGER.lightened(0.15)
	for p in specks: n.draw_rect(Rect2(p, Vector2(PX, PX)), speck)
	for k in range(cells.size()): n.draw_rect(Rect2(cells[k], Vector2(PX, PX)), Color(NEMATOCYST, cell_a[k]))
	# Two frilled mouth-arms from under the bell, shorter and heavier than the stingers.
	for side in [-1, 1]:
		var path := PackedVector2Array()
		var widths := []
		var root := point(0.78, 0.5+side*0.07, age)
		for k in range(11):
			var t := k/10.0
			var curl := sin(age*2.2-k*0.8+side)*pow(t, 1.1)*12.0
			path.append(root+Vector2(k*4.4*(1.0-0.25*c), side*t*14.0+curl-velocity.y*0.05*t))
			widths.append(maxf(1.4, (4.6-t*3.0)*(0.85+0.25*sin(k*1.9+age*5.0))))
		draw_strand(fm, path, widths, ARM, ARM_EDGE)
	fm.flush(n)
	var tint := Color(1.7, 1.9, 1.8) if flash > 0 else Color.WHITE
	n.draw_mesh(rig.mesh, BELL, Transform2D.IDENTITY, tint)
	# The nerve knot brightens as each squeeze fires.
	var knot := point(0.25, 0.49, age)
	fm.draw_circle(knot, 7.0+4.0*c, Color(NEMATOCYST, 0.08+0.14*c))
	fm.draw_rect(Rect2(snap(knot)-Vector2(PX, PX), Vector2(PX, PX)*2), Color(0.9, 1, 0.95, 0.35+0.5*c))
	fm.flush(n)

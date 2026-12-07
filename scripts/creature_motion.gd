extends RefCounted
## A small continuous texture grid moves the beetle's legs without cut seams.
## The leg cycle repeats every PERIOD seconds, so its meshes are built once (FRAMES of them,
## shared by every beetle) and each beetle just picks the frame for its age. Rebuilding a mesh
## per beetle per frame was a big part of World 1's lag.
const COLUMNS := 12
const ROWS := 8
const FRAMES := 32
const PERIOD := TAU / 10.0
static var frames: Array = []
var mesh: ArrayMesh

func _init() -> void:
	if frames.is_empty():
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		for y in range(ROWS+1):
			for x in range(COLUMNS+1):
				uv.append(Vector2(float(x)/COLUMNS*0.5,float(y)/ROWS))
		for y in range(ROWS):
			for x in range(COLUMNS):
				var a := y*(COLUMNS+1)+x
				indices.append_array(PackedInt32Array([a,a+1,a+COLUMNS+2,a,a+COLUMNS+2,a+COLUMNS+1]))
		for f in range(FRAMES):
			frames.append(build(PERIOD * f / FRAMES, uv, indices))
	update(0)

static func point(u: float, v: float, age: float) -> Vector2:
	var p := Vector2((u-0.5)*72,(v-0.5)*72)
	# Armor remains stable. Alternating leg groups flex from the lower joints.
	var legs := smoothstep(0.53,0.83,v)*smoothstep(0.2,0.4,u)
	p.x += sin(age*10+u*TAU*3)*legs*5
	p.y += cos(age*10+u*TAU*3)*legs*3
	return p

static func build(age: float, uv: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	for y in range(ROWS+1):
		for x in range(COLUMNS+1):
			var p := point(float(x)/COLUMNS,float(y)/ROWS,age)
			vertices.append(Vector3(p.x,p.y,0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return m

func update(age: float) -> void:
	mesh = frames[int(fposmod(age / PERIOD, 1.0) * FRAMES) % FRAMES]

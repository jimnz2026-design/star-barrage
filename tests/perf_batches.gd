extends SceneTree
## FRAME-TIME BATCHES (sf77): the faster ways of drawing draw the same thing.
##   - the Warden's limbs: built once a drawn frame from a shared vertex grid, the same triangles
##     as the old quad-by-quad build;
##   - plain player shots: one MultiMesh instance each, in place and heading (sf85: plasma bolts);
##   - the Orrery's rings: vertices copied out in depth order, one quad after another;
##   - growths and barbs: one textured batch per texture, the same quads.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

const Rig = preload("res://scripts/tentacle_attack.gd")
const Evolution = preload("res://scripts/evolution.gd")

## The limb mesh as it was built until sf77 (quad by quad, bands then hairs per segment).
func legacy_triangles(rig) -> Array:
	var tris := []
	var size: float = rig.body_size()
	var third := 2.0/3.0
	for i in range(rig.count()):
		var path: PackedVector2Array = rig.arm_path(i)
		var radii: PackedFloat32Array = rig.arm_radii(i)
		for j in range(Rig.STEPS):
			var t0 := float(j)/Rig.STEPS
			var p0: Vector2 = path[j]
			var p1: Vector2 = path[j+1]
			var tangent0 := (p1-path[maxi(0,j-1)]).normalized()
			var tangent1 := (path[mini(Rig.STEPS,j+2)]-p0).normalized()
			var n0 := Vector2(-tangent0.y,tangent0.x)*radii[j]
			var n1 := Vector2(-tangent1.y,tangent1.x)*radii[j+1]
			for band in range(3):
				var left := -1.0 + band * third
				var right := left + third
				var a := p0+n0*left
				var b := p1+n1*left
				var c := p1+n1*right
				var d := p0+n0*right
				tris.append([a, b, c])
				tris.append([a, c, d])
			if j % 2 == 1 and j < Rig.STEPS-2:
				var normal0 := Vector2(-tangent0.y,tangent0.x)
				for side in [-1.0, 1.0]:
					var edge: Vector2 = p0+normal0*radii[j]*side
					var length := (11+float((i*7+j*11)%13))*(1-t0*0.5)*size
					var drift := sin(rig.clock*2.6+j*0.8+i)*5*size
					var middle: Vector2 = edge+normal0*length*0.55*side-tangent0*3
					var tip: Vector2 = edge+normal0*length*side+tangent0*drift
					var h0 := edge-tangent0*1.1
					var h1 := middle-tangent0*0.7
					var h2 := middle+tangent0*0.7
					var h3 := edge+tangent0*1.1
					tris.append([h0, h1, h2])
					tris.append([h0, h2, h3])
					tris.append([h1, tip, h2])
	return tris

func key(t: Array) -> String:
	return "%.2f,%.2f|%.2f,%.2f|%.2f,%.2f" % [t[0].x, t[0].y, t[1].x, t[1].y, t[2].x, t[2].y]

func run_checks() -> void:
	# The Warden's limbs.
	for stage in [1, 5]:
		var rig = Rig.new()
		rig.configure(stage)
		rig.clock = 3.7
		rig.rebuild()
		check(rig.mesh_dirty, "S%d: a physics step only works out the limbs' lines (the mesh waits to be drawn)" % stage)
		var arrays: Array = rig.mesh.surface_get_arrays(0)
		check(not rig.mesh_dirty, "S%d: drawing builds it" % stage)
		var v: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var mine := {}
		for k in range(0, idx.size(), 3): mine[key([v[idx[k]], v[idx[k + 1]], v[idx[k + 2]]])] = true
		var old := legacy_triangles(rig)
		var same := old.size() == idx.size() / 3
		for t in old:
			if not mine.has(key(t)): same = false
		check(same, "S%d: the same %d triangles as before, from %d vertices instead of %d" % [stage, old.size(), v.size(), rig.count() * (Rig.STEPS * 12 + Rig.HAIRS * 10)])
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		check(cols.size() == v.size() and cols[0] == Color("020407") and cols[3] == Color("05090d"), "S%d: shaded dark edge to dark edge across, as before" % stage)
	# Plain player shots (sf85: plasma bolts, one instance each, in their look's MultiMesh).
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	var p := Vector2(400, 300)
	var dir := Vector2.from_angle(0.4)
	for sb in game.shot_batches: sb.n = 0
	game.add_plain_shot(p, dir * 900.0, 0)
	var b: PackedFloat32Array = game.shot_batches[0].buf
	var xf := Transform2D(Vector2(b[0], b[4]), Vector2(b[1], b[5]), Vector2(b[3], b[7]))
	var side: Vector2 = xf * Vector2(0, 5) - p
	check((xf * Vector2(-21, 0)).is_equal_approx(p - dir * 21.0) and (xf * Vector2.ZERO).is_equal_approx(p) and absf(side.length() - 5.0) < 0.01 and absf(side.dot(dir)) < 0.01, "A plasma bolt: its tail 21 px back along its heading, its tip on the shot")
	game.add_plain_shot(p, dir * 900.0, 0, 1.25, 0.8, game.SHOT_DIM)
	var o := 12
	check(absf(Vector2(b[o], b[o + 4]).length() - 1.25) < 0.001 and absf(Vector2(b[o + 1], b[o + 5]).length() - 0.8) < 0.001, "A piercing bolt is drawn longer and slimmer (the shot itself is unchanged)")
	b = game.shot_batches[0].buf
	check(is_equal_approx(b[o + 11], game.SHOT_DIM.a), "A secondary bolt is dimmer")
	game.add_plain_shot(p, dir * 900.0, 2)
	check(game.shot_batches[0].n == 2 and game.shot_batches[2].n == 1, "Each plain shot is one instance, in its look's batch (plain, overcharged, critical, needle)")
	for sb in game.shot_batches: sb.n = 0
	# The bolt's decoration never reaches wider than its own few pixels round the shot.
	var ShotFx = load("res://scripts/shot_fx.gd")
	var widest := 0.0
	for look in range(4):
		var arrs: Array = ShotFx.bolt_mesh(look, false).surface_get_arrays(0)
		for v in arrs[Mesh.ARRAY_VERTEX]: widest = maxf(widest, absf(v.y))
	check(widest <= 8.0, "A bolt's glow stays within %.1f px of its line" % widest)
	# The Orrery's rings.
	var O = load("res://scripts/orrery_rig.gd")
	var q: PackedInt32Array = O.quad_indices(3)
	check(q == PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7, 8, 9, 10, 8, 10, 11]), "The rings' triangle list is quad after quad")
	# Growths batch per texture, and a batch inside a batch is the outer one's.
	var own: bool = Evolution.begin_pieces()
	var inner: bool = Evolution.begin_pieces()
	check(own and not inner and Evolution.batching, "Pieces batch (a nested batch joins the outer one)")
	Evolution.end_pieces(inner)
	check(Evolution.batching, "…and only the outer one sends it")
	Evolution.end_pieces(own)
	check(not Evolution.batching and Evolution.b_idx.is_empty(), "…then it is sent and cleared")
	# The shader warm-up: specks for the first second, then gone.
	var specks: int = game.get_children().filter(func(c): return c is Node2D and c.material != null and c.get_script() == null and c.get_child_count() == 0).size()
	check(specks >= 3, "The fight's 2D shaders are warmed up at launch (%d specks)" % specks)
	await create_timer(1.2).timeout
	var left: int = game.get_children().filter(func(c): return c is Node2D and c.material != null and c.get_script() == null and c.get_child_count() == 0).size()
	check(left == specks - 3, "…for a second only")
	game.queue_free()
	await process_frame
	quit(failures)

extends RefCounted
## World 3 (The Hollow Moon) creatures, drawn from painted parts and animated in code:
##   Dust Moth   — small; wings beat and flip, antennae sway, it sheds glowing dust.
##   Tomb Ray    — medium; a stone manta whose wings ripple front-to-back, with a whip tail.
##   Geode Mortar — medium; a rock clam that cracks open to show a crystal eye and fires shards.
## Plus the Hollow Moon projectiles (crystal shards and the Regent's scales).
const MOTH_BODY = preload("res://assets/moth-body.png")
const MOTH_WING = preload("res://assets/moth-wing.png")
const MOTH_HIND = preload("res://assets/moth-hindwing.png")
const RAY = preload("res://assets/tomb-ray.png")
const GEODE_TOP = preload("res://assets/geode-top.png")
const GEODE_BOTTOM = preload("res://assets/geode-bottom.png")
const GEODE_CORE = preload("res://assets/geode-core.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A moth's dust and a ray's tail drawn in one batch each (fewer draw calls in swarms).
static var fm: RefCounted = null
const CYAN := Color(0.38, 0.96, 0.91)
const CYAN_DEEP := Color(0.11, 0.55, 0.57)
const STONE := Color("587a78")
## Moth: texture pixels of the wing roots.
const MOTH_SHOULDER := Vector2(-14, -10)
const WING_ROOT := Vector2(6, 54)
const HIND_ROOT := Vector2(4, 38)
const RAY_STRIPS := 16
const GEODE_HINGE := Vector2(52, 0)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

## ---------------------------------------------------------------- Dust Moth
static func moth(n: Node2D) -> void:
	var t: float = n.age*15.0+n.base_y*0.1
	var beat := sin(t)
	var col := tint(n)
	# Glowing dust shed behind it.
	if fm == null: fm = FlatMesh.new()
	for i in range(6):
		var life := fposmod(n.age*1.6+i*0.17, 1.0)
		var p := Vector2(20.0+life*70.0, sin(i*2.3+n.age*3.0)*10.0+life*16.0)
		fm.draw_circle(p, 2.2*(1.0-life), Color(CYAN, 0.55*(1.0-life)))
	fm.flush(n)
	# Hind wing (behind the body), beating a little out of step.
	var hind := sin(t-0.5)
	n.draw_set_transform(MOTH_SHOULDER+Vector2(6, 2), 0.25+0.55*hind, Vector2(1.0, 0.15+0.85*absf(hind))*Vector2(1, signf(hind+0.2)))
	n.draw_texture(MOTH_HIND, -HIND_ROOT, Color(col.r*0.7, col.g*0.7, col.b*0.75))
	var bob := Vector2(0, -2.0*beat)
	n.draw_set_transform(bob, sin(n.age*2.0)*0.06)
	n.draw_texture(MOTH_BODY, -Vector2(MOTH_BODY.get_size())*0.5, col)
	# Fore wing: sweeps from high over the back to low under the body, flipping as it goes.
	var sy := 0.12+0.88*absf(beat)
	n.draw_set_transform(MOTH_SHOULDER+bob, 0.15+0.6*beat, Vector2(1.0, sy*(1.0 if beat > -0.25 else -1.0)))
	n.draw_texture(MOTH_WING, -WING_ROOT, col)
	n.draw_set_transform(Vector2.ZERO)

## ---------------------------------------------------------------- Tomb Ray
static func ray(n: Node2D) -> void:
	var col := tint(n)
	var size := Vector2(RAY.get_size())
	var dive: float = clampf(n.velocity.y/260.0, -1.0, 1.0)
	# Whip tail with a crystal barb, drawn behind the body.
	var tail := PackedVector2Array()
	for k in range(12):
		var u := k/11.0
		tail.append(Vector2(52.0+u*78.0, sin(n.age*5.0-u*4.0)*16.0*u-dive*u*18.0))
	if fm == null: fm = FlatMesh.new()
	fm.draw_polyline(tail, Color("0b1820"), 5.0)
	fm.draw_polyline(tail, Color("6f8f8a"), 2.5)
	var barb: Vector2 = tail[11]
	var dir: Vector2 = (tail[11]-tail[10]).normalized()
	fm.draw_colored_polygon(PackedVector2Array([barb+dir*12.0, barb+dir.orthogonal()*5.0, barb-dir*4.0, barb-dir.orthogonal()*5.0]), CYAN_DEEP)
	fm.draw_line(barb, barb+dir*9.0, CYAN, 2.0)
	fm.flush(n)
	# Body in vertical strips: a wave runs from the nose to the trailing edge, folding the wings
	# up and down (foreshortened), so it swims like a manta.
	var strip := size.x/RAY_STRIPS
	for i in range(RAY_STRIPS):
		var x0 := i*strip
		var u := (x0+strip*0.5)/size.x
		var wave := sin(n.age*4.2-u*3.4)
		var squash := 1.0-0.32*(0.5+0.5*wave)*smoothstep(0.05, 0.4, u)
		var lift := wave*6.0*u+dive*u*10.0
		var h := size.y*squash
		n.draw_texture_rect_region(RAY, Rect2(Vector2(x0-size.x*0.5, -h*0.5+lift), Vector2(strip+0.6, h)), Rect2(Vector2(x0, 0), Vector2(strip, size.y)), col)
	# Eyes glow brighter when it dives.
	for sgn in [-1.0, 1.0]:
		var e := Vector2(24-size.x*0.5, sgn*10.0*(1.0-0.2*absf(dive)))
		n.draw_circle(e, 5.0+3.0*absf(dive), Color(CYAN, 0.18+0.3*absf(dive)))

## ---------------------------------------------------------------- Geode Mortar
static func geode(n: Node2D) -> void:
	var col := tint(n)
	var open: float = n.gape
	var bob := sin(n.age*2.4)*3.0
	# Crystal thrusters under it.
	for i in range(4):
		var x := -40.0+i*24.0
		var flame := 6.0+4.0*absf(sin(n.age*23.0+i))
		n.draw_line(Vector2(x, 34+bob), Vector2(x-3, 34+bob+flame), Color(CYAN, 0.6), 3.0)
	var core_size := Vector2(GEODE_CORE.get_size())
	var top_size := Vector2(GEODE_TOP.get_size())
	var hinge := Vector2(top_size.x*0.5-4, bob)
	# Core: a crystal eye that blazes as the shell cracks open.
	var glow := 0.3+0.7*open
	n.draw_circle(Vector2(-4, 4+bob), 28.0*glow, Color(CYAN, 0.12*glow))
	var cs := 0.6+0.4*open
	n.draw_texture_rect(GEODE_CORE, Rect2(Vector2(-core_size.x*0.5*cs-4, -core_size.y*0.5*cs+6+bob), core_size*cs), false, Color(1, 1, 1, 0.4+0.6*open))
	# Lower shell drops a little, upper shell swings wide on the rear hinge.
	n.draw_set_transform(hinge, -0.35*open)
	n.draw_texture(GEODE_BOTTOM, Vector2(-top_size.x+4, 0), col)
	n.draw_set_transform(hinge, 0.85*open+sin(n.age*9.0)*0.03*open)
	n.draw_texture(GEODE_TOP, Vector2(-top_size.x+4, -top_size.y+4), col)
	n.draw_set_transform(Vector2.ZERO)
	if n.cooldown < 0.5 and open < 0.2:
		# About to open: the seam glows.
		n.draw_line(Vector2(-top_size.x*0.5, 4+bob), Vector2(top_size.x*0.5-6, 4+bob), Color(CYAN, 0.8*(1.0-n.cooldown*2.0)), 2.0)

## ---------------------------------------------------------------- projectiles
static func crystal(n, p: Vector2, v: Vector2, age: float) -> void:
	var spin := age*14.0
	var a := Vector2.from_angle(spin)*9.0
	var b := Vector2.from_angle(spin+PI*0.5)*4.0
	n.draw_circle(p, 9.0, Color(CYAN, 0.18))
	n.draw_colored_polygon(PackedVector2Array([p+a, p+b, p-a, p-b]), CYAN_DEEP)
	n.draw_colored_polygon(PackedVector2Array([p+a*0.8, p+b*0.6, p-a*0.2]), CYAN)
	n.draw_line(p-v.normalized()*16.0, p, Color(CYAN, 0.25), 3.0)

static func scale_shot(n, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	var wobble := sin(age*18.0)*0.4
	var f := d.rotated(wobble)*10.0
	var s := f.orthogonal()*0.55
	n.draw_colored_polygon(PackedVector2Array([p+f, p+s, p-f*0.7, p-s]), Color("0c1a22"))
	n.draw_colored_polygon(PackedVector2Array([p+f*0.8, p+s*0.7, p-f*0.5, p-s*0.7]), Color("7fa9a2"))
	n.draw_line(p-f*0.4, p+f*0.6, CYAN, 1.5)

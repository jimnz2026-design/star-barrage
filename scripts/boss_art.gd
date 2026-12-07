extends RefCounted
const SPRITE = preload("res://assets/warden-shell.png")
const EYE_SHADER = preload("res://scripts/warden_eye.gdshader")
const Evolution = preload("res://scripts/evolution.gd")
## Evolution growths in shell texture pixels: [x, y, angle_deg, size, from_stage, piece, flip].
## Bone spikes crowd the dome and chin sector by sector, swept-back horns from sector 4, and
## the Elder Warden's crown horns, chin tusk and beak barbs in sector 5. None cover the eye or
## the tube mouths.
const GROWTHS := [
	[697, 37, 245, 1.9, 2, "spike"], [541, 145, 236, 2.1, 2, "spike"], [678, 1645, 108, 2.0, 2, "spike"],
	[620, 88, 240, 1.6, 3, "spike"], [465, 200, 234, 1.8, 3, "spike"], [496, 1541, 135, 1.9, 3, "spike"], [300, 545, 250, 1.3, 2, "spike"],
	[391, 259, 228, 1.6, 4, "spike"], [590, 1600, 122, 1.7, 4, "spike"], [560, 130, 248, 2.4, 4, "horn"], [430, 225, 238, 2.0, 4, "horn"],
	[650, 60, 258, 3.2, 5, "horn"], [500, 170, 243, 2.7, 5, "horn"], [600, 1605, 118, 2.6, 5, "horn", true], [220, 590, 240, 1.2, 5, "spike"], [340, 470, 215, 1.3, 5, "spike"],
]
const FINAL_GLOW := Color(0.78, 0.35, 1.0)
## Shell texture coordinates for wet details. Drawn above the shell sprite.
const DRIPS := [Vector2(0.14,0.478), Vector2(0.36,0.268), Vector2(0.40,0.70), Vector2(0.42,0.842), Vector2(0.53,0.655), Vector2(0.60,0.66)]
const BOILS := [Vector2(0.66,0.19), Vector2(0.83,0.33), Vector2(0.74,0.77), Vector2(0.9,0.58), Vector2(0.62,0.9)]
## Tube mouths and the maw under the eye, where bug volleys crawl out.
const HOLES := [Vector2(0.39,0.245), Vector2(0.40,0.68), Vector2(0.415,0.825), Vector2(0.5,0.635)]
const SLIME := Color(0.62,0.95,0.78,0.85)
const BOIL_DARK := Color("06120f")
const BOIL := Color("587a52")
const BOIL_LIGHT := Color("b9d596")

static func make_shell(size: float) -> Sprite2D:
	var shell := Sprite2D.new()
	shell.texture = SPRITE
	shell.position = Vector2(-6,-13)*size
	shell.scale = Vector2(400,600)*size/Vector2(SPRITE.get_size())
	shell.set_meta("base_scale", shell.scale)
	var surface := ShaderMaterial.new()
	surface.shader = EYE_SHADER
	shell.material = surface
	return shell

## Frame mapping shell texture pixels to the boss's local space (follows the breathing scale).
static func shell_frame(shell: Sprite2D) -> Transform2D:
	return Transform2D(0.0, shell.scale, 0.0, shell.position - Vector2(SPRITE.get_size()) * shell.scale * 0.5)

static func draw_boss(n: Node2D, age: float, _hp: int, _cooldown: float, flash: float, rig: RefCounted = null) -> void:
	var stage: int = rig.stage if rig != null else 1
	var evo: float = Evolution.level(stage)
	if stage >= 5:
		Evolution.aura(n, Vector2(-60, 0) * rig.body_size(), 330.0 * rig.body_size(), FINAL_GLOW, age, Evolution.sprout(n.evolve_age))
	if rig != null:
		rig.draw_smear(rig.warn_mesh)
		rig.warn_mesh.flush(n)
		n.draw_mesh(rig.mesh, null)
	if rig != null and stage >= 4: draw_barbs(n, rig, stage)
	# Growths sit behind the shell sprite, so their bases vanish into it. During a spine nova they
	# glow white-hot, then shoot off and regrow.
	var tint := Color(1, 1, 1).lerp(Color(1.8, 1.4, 2.0), n.nova_glow())
	Evolution.draw_growths(n, shell_frame(n.shell), GROWTHS, stage, "chitin", tint, Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0, "magma", 1.0, n.regrow)
	var material0: ShaderMaterial = n.shell.material
	material0.set_shader_parameter("evolve", evo)
	material0.set_shader_parameter("final_eye", stage >= 5 and Evolution.sprout(n.evolve_age) > 0.5)
	var special: bool = rig != null and rig.special_active
	var openness := 1.0 if special else blink_openness(age)
	# A smoothed wince: repeated hits hold a pained squint instead of strobing.
	openness = minf(openness, 1.0-n.wince*0.6)
	# Shut tight while its tentacles attack (it cannot be hurt then).
	openness = minf(openness, 1.0-n.lid)
	var throb := breath(age)
	var base_scale: Vector2 = n.shell.get_meta("base_scale")
	var shiver := sin(age*57.0)*0.006 if rig != null and rig.phase == "windup" else 0.0
	n.shell.scale = base_scale*Vector2(1.0+0.012*throb+shiver+n.wince*0.01, 1.0-0.016*throb-n.wince*0.012)
	var material: ShaderMaterial = n.shell.material
	material.set_shader_parameter("pain",n.wince)
	material.set_shader_parameter("openness",openness)
	material.set_shader_parameter("red_eye",special)
	material.set_shader_parameter("hit_flash",1.0 if flash>0 else 0.0)
	material.set_shader_parameter("look",n.eye_look)
	material.set_shader_parameter("age",age)
	material.set_shader_parameter("throb",throb*0.5+0.5)
	if rig != null:
		rig.draw_warning(rig.warn_mesh)
		rig.warn_mesh.flush(n)

## Bone barbs along the limbs from sector 4 (every fourth segment; every third in sector 5).
static func draw_barbs(n: Node2D, rig: RefCounted, stage: int) -> void:
	var every := 3 if stage >= 5 else 4
	var own := Evolution.begin_pieces()
	for i in range(rig.curves.size()):
		var path: PackedVector2Array = rig.curves[i]
		for j in range(3, path.size() - 3, every):
			var tangent: Vector2 = (path[j + 1] - path[j - 1]).normalized()
			var side := 1.0 if (j / every + i) % 2 == 0 else -1.0
			var normal := Vector2(-tangent.y, tangent.x) * side
			var t := float(j) / (path.size() - 1)
			var at: Vector2 = path[j] + normal * rig.radius_at(i, t) * 0.5
			Evolution.piece(n, Transform2D.IDENTITY, Evolution.SPIKE["chitin"], at, (normal - tangent * 0.5).angle(), 0.75 * rig.body_size() * (1.0 - 0.5 * t), Color(0.7, 0.75, 0.8))
	Evolution.end_pieces(own)

## Spine nova launch points (entity-local) and directions: the spikes burst off the shell and
## eleven spines fan out around the face, 11 degrees apart, leaving lanes to slip through.
static func nova_points(n: Node2D) -> Array:
	var out := []
	var eye: Vector2 = n.eye_position() - n.position
	for i in range(11):
		var dir := Vector2.from_angle(deg_to_rad(125.0 + 11.0 * i))
		out.append([eye + dir * 150.0 * n.tentacles.body_size(), dir])
	return out

## A spine flung by the spine nova: a black thorn like the ones on its tentacles, shaded dark to
## a violet sheen down its middle, bristling with fine black hairs that stream back as it flies.
const THORN_EDGE := Color("020407")
const THORN_MID := Color("1c1230")
const THORN_SHEEN := Color("5a2a78")
const THORN_HAIR := Color("0b1117")
static func thorn(n, p: Vector2, v: Vector2, clock: float) -> void:
	var d := v.normalized()
	var side := Vector2(-d.y, d.x)
	var length := 34.0
	var width := 6.5
	var tail := p - d * length * 0.55
	var tip := p + d * length * 0.45
	# Fine hairs first, so their roots tuck under the thorn.
	for k in range(5):
		var t := 0.12 + k * 0.17
		var at := tail.lerp(tip, t)
		var w := width * (1.0 - t)
		for s: float in [-1.0, 1.0]:
			var edge: Vector2 = at + side * w * s
			var hair_len: float = (7.0 + 3.0 * ((k * 5 + (1 if s > 0 else 0)) % 3)) * (1.0 - 0.4 * t)
			var wave: float = sin(clock * 18.0 + k * 1.7 + s) * 1.6
			var mid: Vector2 = edge + side * s * hair_len * 0.55 - d * (3.0 + hair_len * 0.25)
			var end: Vector2 = edge + side * s * hair_len - d * (6.0 + hair_len * 0.45) + side * wave
			n.draw_polyline(PackedVector2Array([edge, mid, end]), THORN_HAIR, 1.2)
	# The thorn: dark edges, a violet sheen down the middle, a rounded black root.
	n.draw_circle(tail, width + 1.0, THORN_EDGE)
	var outer := PackedVector2Array([tail + side * (width + 1.0), tip + d * 1.5, tail - side * (width + 1.0)])
	n.draw_colored_polygon(outer, THORN_EDGE)
	n.draw_polygon(PackedVector2Array([tail + side * width, tail + d * 2.0, tip]), PackedColorArray([THORN_MID, THORN_SHEEN, THORN_MID]))
	n.draw_polygon(PackedVector2Array([tail - side * width, tail + d * 2.0, tip]), PackedColorArray([THORN_EDGE, THORN_SHEEN, THORN_MID]))
	n.draw_line(tail + d * 4.0 + side * 1.5, tip - d * 4.0, Color(0.55, 0.35, 0.75, 0.55), 1.2)
	n.draw_circle(tail, width * 0.7, THORN_MID)

static func breath(age: float) -> float:
	# Slow heave with a small catch, like wet laboured breathing.
	return sin(age*2.3)+0.25*sin(age*4.6+1.1)

static func blink_openness(age: float) -> float:
	var cycle := fposmod(age,4.6)
	if cycle < 3.8: return 1.0
	if cycle < 3.94: return 1.0-smoothstep(3.8,3.94,cycle)
	if cycle < 4.02: return 0.0
	if cycle < 4.22: return smoothstep(4.02,4.22,cycle)
	return 1.0

static func shell_point(shell: Sprite2D, uv: Vector2) -> Vector2:
	return shell.position+(uv-Vector2(0.5,0.5))*Vector2(SPRITE.get_size())*shell.scale

static func pixel_disc(n: Node2D, center: Vector2, radius: float, px: float, color: Color) -> void:
	var cells := int(ceil(radius/px))
	for y in range(-cells,cells+1):
		for x in range(-cells,cells+1):
			if Vector2(x,y).length()*px <= radius:
				n.draw_rect(Rect2((center/px).floor()*px+Vector2(x,y)*px,Vector2(px,px)),color)

## Swelling boils and slime drips over the shell. Bounded: 7 boils, 6 drips.
static func draw_overlay(n: Node2D, shell: Sprite2D, age: float, wince: float) -> void:
	var px := maxf(1.5, 6.0*shell.scale.x)
	var size := shell.scale.x*Vector2(SPRITE.get_size()).x/400.0
	for i in range(BOILS.size()):
		# Clusters of three small pustules that swell out of step with each other.
		for bead in range(3):
			var at := shell_point(shell,BOILS[i])+Vector2.from_angle(i*1.9+bead*2.1)*px*(2.8 if bead > 0 else 0.0)
			var swell := 0.5+0.5*sin(age*(1.4+bead*0.45+i*0.13)+i*2.1+bead*1.7)
			var r := px*(1.6+0.8*(2-bead)+1.4*swell+wince*0.8)
			pixel_disc(n,at,r+px,px,BOIL_DARK)
			pixel_disc(n,at,r,px,BOIL.lerp(Color("7d9c58"),swell))
			n.draw_rect(Rect2(((at-Vector2(r*0.4,r*0.4))/px).floor()*px,Vector2(px,px)),Color(BOIL_LIGHT,0.6+0.4*swell))
	for i in range(DRIPS.size()):
		var lip := shell_point(shell,DRIPS[i])
		var period := 2.4+0.37*i
		var t := fposmod(age+i*0.83,period)/period
		var reach := 34.0*size
		if t < 0.62:
			# A bead fattens as its strand stretches.
			var grow := smoothstep(0.0,0.62,t)
			var length := reach*grow
			for k in range(int(length/px)):
				n.draw_rect(Rect2(((lip+Vector2(0,k*px))/px).floor()*px-Vector2(px*0.5,0),Vector2(px*2,px)),Color(SLIME,0.6))
			pixel_disc(n,lip+Vector2(0,length),px*(1.3+2.2*grow),px,SLIME)
			n.draw_rect(Rect2(((lip+Vector2(-px,length-px))/px).floor()*px,Vector2(px,px)),Color(0.95,1,0.95,0.9))
		else:
			# Detached drop falls; the strand snaps back.
			var fall := (t-0.62)/0.38
			var drop := lip+Vector2(0,reach+fall*fall*140.0*size)
			var alpha := 1.0-smoothstep(0.55,1.0,fall)
			pixel_disc(n,drop,px*2.8,px,Color(SLIME,SLIME.a*alpha))
			n.draw_rect(Rect2((drop/px).floor()*px-Vector2(px,px),Vector2(px,px)),Color(0.95,1,0.95,alpha))
			var snap := reach*(1.0-smoothstep(0.0,0.35,fall))*0.4
			for k in range(int(snap/px)):
				n.draw_rect(Rect2(((lip+Vector2(0,k*px))/px).floor()*px,Vector2(px,px)),Color(SLIME,0.45))

static func hole_point(shell: Sprite2D, index: int) -> Vector2:
	return shell_point(shell, HOLES[index % HOLES.size()])

## Warden projectile: a glossy black cockroach that scurries out of a hole toward the ship.
## Drawn at `p`, facing `velocity`. The player can squash it.
const ROACH_SHELL := Color("0b1117")
const ROACH_WING := Color("101b20")
const ROACH_SHEEN := Color("4f6a70")
const GRIME := Color(0.18, 0.2, 0.06, 0.55)
const ROACH_DARK := Color("020407")
const ROACH_MARK := Color("23363c")

static func oval(center: Vector2, radius: Vector2, points: int = 14) -> PackedVector2Array:
	var result := PackedVector2Array()
	for k in range(points):
		result.append(center+Vector2.from_angle(TAU*k/points)*radius)
	return result

static func bug(n, p: Vector2, velocity: Vector2, age: float, phase: float) -> void:
	var grow := smoothstep(0.0, 0.3, age)
	# Black like the Warden's tentacles (same palette), a little smaller than before.
	var size := (0.6+0.4*grow)*0.8
	n.draw_set_transform(p, velocity.angle()+sin(age*19.0+phase)*0.12, Vector2(size, size))
	# Greasy smear left behind as it scurries.
	for k in range(3):
		var back := Vector2(-22-k*7, sin(age*9.0+phase+k)*2.0)
		n.draw_colored_polygon(oval(back, Vector2(4.5-k, 2.6-k*0.6), 8), Color(GRIME, GRIME.a*(1.0-k*0.3)))
	# Long spiny legs in a fast alternating tripod gait.
	for k in range(3):
		var swing := sin(age*42.0+(k%2)*PI+phase)*0.45
		for side in [-1, 1]:
			var gait := swing*(1 if side > 0 else -1)
			var root := Vector2(6-k*7, side*4)
			var knee := root+Vector2.from_angle(side*(1.2+gait)+(k-1)*0.6)*10
			var foot := knee+Vector2.from_angle(side*(0.5+gait*0.6)+PI*(0.9 if k == 2 else 0.3))*10
			n.draw_line(root, knee, ROACH_DARK, 2.4)
			n.draw_line(knee, foot, ROACH_DARK, 1.6)
			for spine in [0.35, 0.7]:
				var at := knee.lerp(foot, spine)
				n.draw_line(at, at+Vector2(-1.5, side*2.4), ROACH_DARK, 1.0)
	# Very long, restless antennae.
	for side in [-1, 1]:
		var whip := PackedVector2Array()
		for k in range(9):
			var t := k/8.0
			var twitch := sin(age*27.0+phase+side*1.7+t*4.0)*t*6.0
			whip.append(Vector2(14+t*22, side*(1.5+t*12)+twitch))
		n.draw_polyline(whip, ROACH_DARK, 1.3)
	# Tail spikes (cerci).
	for side in [-1, 1]:
		n.draw_line(Vector2(-17, side*2), Vector2(-23, side*4.5), ROACH_DARK, 1.6)
	# Flat, elongated body: dark abdomen, long split wing covers with an oily sheen.
	n.draw_colored_polygon(oval(Vector2(-3, 0), Vector2(16, 8.2)), ROACH_DARK)
	n.draw_colored_polygon(oval(Vector2(-3, 0), Vector2(14.6, 7.0)), ROACH_SHELL)
	for side in [-1, 1]:
		var wing := PackedVector2Array([Vector2(6, 0), Vector2(4, side*6.4), Vector2(-8, side*6.8), Vector2(-17, side*2.6), Vector2(-17.5, side*0.3)])
		n.draw_colored_polygon(wing, ROACH_WING)
	n.draw_line(Vector2(6, 0), Vector2(-17.5, 0), ROACH_DARK, 1.3)
	var gloss := 0.5+0.5*sin(age*7.0+phase)
	n.draw_line(Vector2(3, -4.0), Vector2(-13, -3.0), Color(ROACH_SHEEN, 0.5+0.4*gloss), 1.6)
	n.draw_line(Vector2(-2, -2.2), Vector2(-9, -1.8), Color(0.7, 0.88, 0.9, 0.3*gloss), 1.0)
	n.draw_line(Vector2(0, 3.6), Vector2(-11, 3.0), Color(ROACH_SHEEN, 0.22+0.2*gloss), 1.3)
	# Grime flecks on the wings.
	for fleck in [Vector2(-6, -4.5), Vector2(-11, 2.5), Vector2(-2, 4.5)]:
		n.draw_rect(Rect2(fleck, Vector2(1.6, 1.6)), GRIME)
	# Big head shield with pale rim markings, small dark head tucked beneath.
	n.draw_colored_polygon(oval(Vector2(9.5, 0), Vector2(5.8, 7.4), 12), ROACH_DARK)
	n.draw_colored_polygon(oval(Vector2(9.5, 0), Vector2(4.8, 6.4), 12), Color("05090d"))
	n.draw_arc(Vector2(9.5, 0), 4.6, -PI*0.5, PI*0.5, 10, ROACH_MARK, 1.2)
	n.draw_rect(Rect2(Vector2(8.6, -1.2), Vector2(2.2, 2.4)), Color(ROACH_MARK, 0.7))
	n.draw_circle(Vector2(14.2, 0), 2.3, ROACH_DARK)
	n.draw_set_transform(Vector2.ZERO)

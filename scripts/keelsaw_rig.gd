extends RefCounted
## Local origin is the scenario's fixed boss anchor. Pose is the gills, the pivot of the fish.
const TEX = preload("res://assets/keelsaw.png")
const SALVAGE = preload("res://assets/keelsaw-salvage.png")
# The two tightly cropped pieces share the intact wreck's pivot at the saw cut.
const BOW_SOURCE := Rect2(2,3,324,297)
const STERN_SOURCE := Rect2(330,3,318,297)
const BOW_RECT := Rect2(-202,-129,216,198)
const STERN_RECT := Rect2(-10,-129,212,198)
const ANCHOR_SOURCE := Rect2(652,4,112,112)
const ANCHOR_RECT := Rect2(-38,-40,76,78)
const ANCHOR_DROP_TIME := 0.90
const WRECK_GROWTH := 1.35
const WRECK_SCALE := .92 * WRECK_GROWTH
const WATER = preload("res://scripts/keelsaw_water.gdshader")
const BASE := Vector2(900,370)
const AMBER := Color("#ffb85a")
const WATERLINE := Color("#82dbcf")
const ENTRY_CUT := Vector2(892, 490)
const ENTRY_CUT_TIME := 2.15
const ENTRY_END := 4.05
var stage := 1
var phase := "enter"
var timer := 0.0
var clock := 0.0
var length_px := 660.0
var pos := Vector2(1320,460)
var angle := 0.0
var target := Vector2.ZERO
var launch := Vector2.ZERO
var destination := Vector2.ZERO
var attack_count := 0
var supers := 0
var keel_active := false
var flash := 0.0
var material: ShaderMaterial
var shape: ArrayMesh
var event := ""
var engine_x := 330.0
var keel_center := 350.0
var bank_start := 0.0
var bank_sign := 1.0
const WRECK_X := 561.0
const COIL_TIME := 1.25
const IMPACT_TIME := 0.48
const PASS_TIME := 2.25
var turns := 1

func configure(s: int):
	stage=s
	length_px=lerpf(660,930,(s-1)/4.0)
	pose_entrance()
	material=ShaderMaterial.new()
	material.shader=WATER
	material.set_shader_parameter("maturity",(s-1)/4.0)
	var verts:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	for row in 5:
		for col in 29:
			var u:=Vector2(col/28.0,row/4.0)
			uv.append(u)
			verts.append(Vector3((u.x-0.473)*length_px,(u.y-0.696)*length_px*TEX.get_height()/TEX.get_width(),0))
	for row in 4:
		for col in 28:
			var a:=row*29+col
			idx.append_array(PackedInt32Array([a,a+1,a+29,a+1,a+30,a+29]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=idx
	shape=ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

func active() -> bool: return phase!="enter"
func core_open() -> bool: return active() and not keel_active
func weak_point() -> Vector2: return pos-BASE
func weak_radius() -> float: return length_px*0.032
func weak_hit(a:Vector2,b:Vector2) -> bool:
	return core_open() and Geometry2D.get_closest_point_to_segment(weak_point(),a,b).distance_to(weak_point())<weak_radius()
func hit(): flash=1
func dazed() -> bool: return phase=="lodged"
func change(p:String):
	phase=p
	timer=0
	event=p

func rest() -> Vector2:
	return Vector2(885+sin(clock*.76)*16,370+sin(clock*1.02)*53)
func bill_offset() -> Vector2: return Vector2(-length_px*.465,-length_px*.018)
func tip() -> Vector2: return pos+bill_offset().rotated(angle)

func pose_entrance() -> void:
	const strike_angle := 0.34
	if timer <= ENTRY_CUT_TIME:
		# Move the actual tip to the keel, independent of the form's bill length.
		var u := clampf(timer / ENTRY_CUT_TIME, 0.0, 1.0)
		angle = lerpf(0.47, strike_angle, u)
		pos = ENTRY_CUT + Vector2(455,330)*(1.0-u*u) - bill_offset().rotated(angle)
	else:
		var u := clampf((timer-ENTRY_CUT_TIME)/(ENTRY_END-ENTRY_CUT_TIME),0.0,1.0)
		var contact := ENTRY_CUT - bill_offset().rotated(strike_angle)
		var follow := 1.0-(1.0-u)*(1.0-u)
		pos = contact.lerp(rest(), follow)
		angle = lerp_angle(strike_angle, 0.0, follow)

func entrance_wreck_pose(bow: bool) -> Transform2D:
	# Both halves ride the same drift until the bill strikes the seam.
	var until_cut := maxf(ENTRY_CUT_TIME-timer,0.0)
	var after := maxf(timer-ENTRY_CUT_TIME,0.0)
	var center := ENTRY_CUT + Vector2(until_cut*(150.0+100.0*until_cut)-150.0*after, 12.0*(until_cut-after))
	var split := clampf(after/(ENTRY_END-ENTRY_CUT_TIME),0.0,1.0)
	var side := -1.0 if bow else 1.0
	center += Vector2(side*145.0*split, 490.0*split*split)
	var roll := side*0.40*(1.0-(1.0-split)*(1.0-split))
	return Transform2D(roll,Vector2(1.30,1.0)*WRECK_GROWTH,0,center-BASE)
func anchor() -> Vector2: return Vector2(engine_x,83)
func resting_anchor() -> Vector2:
	return anchor()+Vector2(sin(-.92),cos(-.92))*291.0

func suspension_point() -> Vector2:
	if phase!="chain": return anchor()
	# The loose chain pays out vertically, then pulls taut toward the swing pivot.
	var catch_up:=smoothstep(ANCHOR_DROP_TIME-.32,ANCHOR_DROP_TIME+.12,timer)
	return Vector2(resting_anchor().x,-132).lerp(anchor(),catch_up)

func pendulum() -> Vector2:
	if phase=="chain":
		var rest_end:=resting_anchor()
		var u:=clampf(timer/ANCHOR_DROP_TIME,0,1)
		var end_y:=lerpf(-72.0,rest_end.y,u*u)
		var settle:=clampf((timer-ANCHOR_DROP_TIME)/.24,0,1)
		return Vector2(rest_end.x,end_y+8*sin(PI*settle)*(1-settle))
	var swing:= -0.92*cos(timer*2.3)
	return anchor()+Vector2(sin(swing)*291,cos(swing)*291)
func keel_contact_pose() -> Vector2:
	return Vector2(WRECK_X,keel_center) - Vector2(-length_px*.465,-length_px*.018)

func fragment_pose(upper:bool) -> Transform2D:
	var dir:= -1.0 if upper else 1.0
	var center := Vector2(WRECK_X,keel_center)
	var roll := -.12
	if phase == "keel_tell":
		var lift := smoothstep(0,COIL_TIME,timer)
		center.y = lerpf(980,keel_center,lift)
		roll = lerpf(-.34,-.12,lift)
	elif phase == "keel_pass":
		var u := clampf(timer/PASS_TIME,0,1)
		center += Vector2(-150*u,dir*(630*u-60*u*u))
		roll += dir*u*2.1
	return Transform2D(roll,Vector2.ONE*WRECK_SCALE,0,center-BASE)

static func iron_outline(bow:bool) -> PackedVector2Array:
	if bow: return PackedVector2Array([Vector2(-189,-44),Vector2(0,-45),Vector2(10,-10),Vector2(-6,8),Vector2(6,27),Vector2(-3,67),Vector2(-104,60),Vector2(-155,44)])
	return PackedVector2Array([Vector2(0,-45),Vector2(86,-46),Vector2(90,-82),Vector2(178,-82),Vector2(196,-46),Vector2(201,18),Vector2(165,62),Vector2(-3,67),Vector2(6,27),Vector2(-6,8),Vector2(10,-10)])

func wreck_contact(local:Vector2,pad:float) -> bool:
	for bow in [true,false]:
		var p:Vector2=fragment_pose(bow).affine_inverse()*local
		if absf(p.x)>206+pad/WRECK_SCALE or absf(p.y)>90+pad/WRECK_SCALE: continue
		var poly:=iron_outline(bow)
		if Geometry2D.is_point_in_polygon(p,poly): return true
		for j in poly.size():
			if Geometry2D.get_closest_point_to_segment(p,poly[j],poly[(j+1)%poly.size()]).distance_to(p)<pad/WRECK_SCALE: return true
	return false
func body_hit(local:Vector2,pad:float) -> bool:
	if not active(): return false
	var p:=(local+BASE-pos).rotated(-angle)
	if ((p-Vector2(length_px*.093,-length_px*.030))/Vector2(length_px*.265+pad,length_px*.081+pad)).length()<1: return true
	return Geometry2D.get_closest_point_to_segment(p,Vector2(-.464,-.018)*length_px,Vector2(-.17,-.018)*length_px).distance_to(p)<length_px*.016+pad
func hurts(local:Vector2,pad:float) -> bool:
	var p:=local+BASE
	if body_hit(local,pad): return true
	if phase=="swing": return p.distance_to(pendulum())<39+pad
	if phase=="keel_pass":
		return wreck_contact(local,pad)
	return false
func threat(local:Vector2) -> float:
	var p:=local+BASE
	if hurts(local,34): return 12
	if phase in ["listen","run"] and absf(p.y-target.y)<75: return 8
	if phase in ["raise","cut"] and p.x>505-length_px*.47-44 and p.x<790 and absf(p.y-pos.y)<length_px*.32+35: return 8
	if phase in ["chain","swing"] and p.distance_to(pendulum())<115: return 6
	if keel_active and p.x < 850 and absf(p.y-keel_center)<length_px*.085+40: return 10
	return 0

func begin_keel(ship: Vector2):
	launch = pos
	keel_center = clampf(ship.y, 218, 518)
	bank_start = angle
	bank_sign = 1.0 if keel_center>=360 else -1.0
	keel_active = true
	change("keel_tell")

func step(dt:float, ship:Vector2, shielded:bool):
	event=""
	if dt <= 0.0: return
	timer+=dt
	clock+=dt
	flash=move_toward(flash,0,dt*5)
	match phase:
		"enter":
			pose_entrance()
			if timer >= ENTRY_END: change("idle")
		"idle":
			pos=pos.lerp(rest(),minf(1,dt*4))
			angle=lerp_angle(angle,sin(clock)*.035,minf(1,dt*5))
			if timer>.64:
				launch=pos
				var moves:=["raise","listen","chain"] if stage>=3 else ["raise","listen"]
				var next:String=moves[attack_count % moves.size()]
				attack_count+=1
				turns=2 if stage>=5 else 1
				target=ship
				engine_x=clampf(ship.x+145,245,695)
				change(next)
		"raise":
			pos=launch.lerp(Vector2(775,clampf(target.y+28,265,460)),smoothstep(0,.9,timer))
			angle=lerp_angle(angle,.69,minf(1,dt*5))
			if timer>=1.05: change("cut")
		"cut":
			var u:=smoothstep(0,.72,timer)
			pos.x=775-260*sin(u*PI*.7)
			angle=lerpf(.69,-.76,u)
			if timer>=.9:
				launch=pos
				change("return")
		"listen":
			pos=pos.lerp(rest(),minf(1,dt*4))
			if timer<.84: target=ship
			angle=lerp_angle(angle,clampf(wrapf((target-pos).angle()-PI,-PI,PI),-.22,.22),minf(1,dt*4))
			if timer>=1.56:
				launch=pos
				destination=Vector2(clampf(target.x+length_px*.19,210,685),clampf(target.y,130,591))
				change("run")
		"run":
			pos=launch.lerp(destination,smoothstep(0,.62,timer))
			angle=clampf(wrapf((destination-launch).angle()-PI,-PI,PI),-.45,.45)
			if timer>=.68: change("lodged")
		"lodged":
			angle+=sin(timer*37)*.0008
			if timer>=1.0:
				launch=pos
				change("return")
		"return":
			pos=launch.lerp(rest(),smoothstep(0,1,timer))
			angle=lerp_angle(angle,0,minf(1,dt*4))
			if timer>=1.05: change("idle")
		"chain":
			var bite:=anchor()+Vector2(length_px*.465,0).rotated(.30)+Vector2(20,42)
			pos=launch.lerp(bite,smoothstep(0,.95,timer))
			angle=.30*smoothstep(0,.75,timer)
			if timer>=ANCHOR_DROP_TIME+.27:
				launch=pos
				change("swing")
		"swing":
			pos=launch.lerp(rest(),smoothstep(0,1.0,timer))
			angle=lerp_angle(angle,0,minf(1,dt*3))
			if timer>=1.37*turns+.35: change("idle")
		"keel_tell":
			var u := smoothstep(0,COIL_TIME,timer)
			var windup := keel_contact_pose()+Vector2(150,bank_sign*96)
			pos = launch.lerp(windup,u) + Vector2(0,bank_sign*36*sin(PI*u))
			angle = lerp_angle(bank_start,.36*bank_sign,u)
			if timer>=COIL_TIME:
				launch=pos
				bank_start=angle
				change("keel_strike")
		"keel_strike":
			var u := clampf(timer/IMPACT_TIME,0,1)
			pos = launch.lerp(keel_contact_pose(),u*u)
			angle = lerp_angle(bank_start,0,smoothstep(0,1,u))
			if timer >= IMPACT_TIME:
				launch = pos
				change("keel_pass")
		"keel_pass":
			# Follow through the cut, then carve upward/downward and coast to a stop.
			var drive := clampf(timer/1.48,0,1)
			var travel := 1.0-pow(1.0-drive,2)
			var bank := smoothstep(.56,1.9,timer)
			pos = launch.lerp(Vector2(290,keel_center),travel)
			pos.y += bank_sign*54*bank
			angle = -.32*bank_sign*bank
			if timer>=PASS_TIME:
				keel_active=false
				supers+=1
				launch=pos
				change("return")
	material.set_shader_parameter("swim",clock)
	material.set_shader_parameter("sealed",float(keel_active or shielded))
	material.set_shader_parameter("impact",flash)
	var charge := 0.0
	if phase=="keel_tell": charge=smoothstep(0,COIL_TIME,timer)
	elif phase=="keel_strike": charge=1.0
	elif phase=="keel_pass": charge=1.0-smoothstep(.36,1.6,timer)
	material.set_shader_parameter("saw_charge",charge)

func draw_breach(n: Node2D):
	var origin:=Vector2(WRECK_X,keel_center)-BASE
	if phase in ["keel_tell","keel_strike"]:
		# A fixed amber lane leaves the water above and below clear.
		for side in [-1,1]:
			var y:float=keel_center-BASE.y+side*(length_px*.085+12)
			n.draw_dashed_line(Vector2(-BASE.x,y),Vector2(WRECK_X-BASE.x,y),Color(AMBER,.62),2,17)
	plate(n,fragment_pose(true),true)
	plate(n,fragment_pose(false),false)
	if phase=="keel_strike" or phase=="keel_pass":
		var fade:=1.0 if phase=="keel_strike" else 1.0-smoothstep(.52,1.45,timer)
		for side in [-1,1]:
			var trail:=PackedVector2Array()
			for j in 13:
				var u:=float(j)/12
				trail.append(weak_point()+Vector2(length_px*(.04+.56*u),side*(12+26*u)+9*sin(u*6-clock*8)).rotated(angle))
			n.draw_polyline(trail,Color(WATERLINE,.64*fade),3,true)
	if phase=="keel_pass" and timer<.85:
		var age:=timer/.85
		var r:=12+age*210
		for s in [-1,1]:
			var heading:float=s*PI*.5
			n.draw_arc(origin,r,heading-.92,heading+.92,20,Color(WATERLINE,.9*(1-age)),4,true)
		for j in 12:
			var dir:=Vector2.from_angle(TAU*j/12+.22)
			var p:=origin+dir*(16+age*(80+22*(j%4)))
			n.draw_line(p,p+dir*12*(1-age),Color(AMBER,1-age),3,true)

static func plate(n:Node2D, pose:Transform2D, bow:bool):
	n.draw_set_transform_matrix(pose)
	if bow:
		n.draw_texture_rect_region(SALVAGE,BOW_RECT,BOW_SOURCE)
	else:
		n.draw_texture_rect_region(SALVAGE,STERN_RECT,STERN_SOURCE)
	n.draw_set_transform(Vector2.ZERO)

func paint(n:Node2D):
	if phase=="enter":
		plate(n,entrance_wreck_pose(true),true)
		plate(n,entrance_wreck_pose(false),false)
	if phase=="listen":
		for delay in [0.0,.78]:
			var age:float=timer-delay
			if age>=0 and age<.68:
				n.draw_arc(weak_point(),40+age*1250,PI-.72,PI+.72,40,Color(WATERLINE,(1-age/.68)*.9),3,true)
		if timer>=.78:
			n.draw_arc(target-BASE,30,0,TAU,24,Color(AMBER,.8),2,true)
	if phase=="raise":
		var path:=PackedVector2Array()
		for j in 27:
			var u:=j/26.0
			var pivot:=Vector2(775-260*sin(u*PI*.7),pos.y)
			path.append(pivot+Vector2(-length_px*.465,-length_px*.018).rotated(lerpf(.69,-.76,u))-BASE)
		n.draw_polyline(path,Color(AMBER,.64),2,true)
	if phase in ["chain","swing"]:
		var a:=suspension_point()-BASE
		var end:=pendulum()-BASE
		var hanging := (end-a).normalized()
		var ring := end-hanging*30
		n.draw_line(a,ring,Color("#152a31"),6,true)
		n.draw_dashed_line(a,ring,Color("#a1b6a9"),3,9)
		if phase=="chain" and timer>ANCHOR_DROP_TIME-.04:
			var taut:=smoothstep(ANCHOR_DROP_TIME-.04,ANCHOR_DROP_TIME+.10,timer)
			n.draw_dashed_line(ring,anchor()-BASE+Vector2(22,40),Color(AMBER,.8*taut),2,9)
		n.draw_circle(anchor()-BASE,8,Color("#917a63"))
		n.draw_set_transform(end,(end-a).angle()-PI/2)
		n.draw_texture_rect_region(SALVAGE,ANCHOR_RECT,ANCHOR_SOURCE)
		n.draw_set_transform(Vector2.ZERO)
	if keel_active:
		draw_breach(n)
	if not n.has_node("Body"):
		var body:=MeshInstance2D.new()
		body.name="Body"
		body.mesh=shape
		body.texture=TEX
		body.material=material
		body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		n.add_child(body)
	var body:MeshInstance2D=n.get_node("Body")
	body.position=weak_point()
	body.rotation=angle

extends RefCounted
## Local coordinates are relative to the fixed encounter origin. Armour, fins and the
## furnace socket all use the same pose for rendering and contact.
const SKIN := preload("res://assets/kilnray.png")
const Glasswake := preload("res://scripts/glasswake.gd")
const SIZE := Vector2(540,360)
const PORT := Vector2(.289,.417)
const REST := Vector2(-100,0)
const GRID := Vector2i(17,12)
const GLASS := Color("87e7da")
const GOLD := Color("ffc07b")
const TAIL := [Vector2(.62,.46),Vector2(.75,.472),Vector2(.87,.438),Vector2(.95,.36),Vector2(.988,.265),Vector2(.987,.19),Vector2(.955,.13)]
const OUTLINE := [Vector2(.014,.49),Vector2(.18,.34),Vector2(.28,.31),Vector2(.45,.19),Vector2(.68,.10),Vector2(.79,.035),Vector2(.57,.38),Vector2(.66,.44),Vector2(.80,.47),Vector2(.67,.52),Vector2(.57,.54),Vector2(.68,.77),Vector2(.84,.95),Vector2(.65,.90),Vector2(.43,.78),Vector2(.29,.67),Vector2(.18,.66),Vector2(.055,.55)]
var stage := 1
var k := 1.0
var clock := 0.0
var timer := 0.0
var phase := "enter"
var super_on := false
var heat := 0.0
var wound := 0.0
var center := REST
var aim := Vector2.LEFT
var stroke := 0.0
var fold := 0.0
var attack_index := 0
var dive_y := 0.0
var anchor := Vector2(970,360)
var wake := Glasswake.new()
var pitch := 0.0
var jaw_angle := 0.0
var horn_sweep := 0.0
var horn_counter := 0.0
var lower_lip := PackedByteArray()
var splinters: Array[Dictionary] = []
var events: Array[String] = []
var uv := PackedVector2Array()
var mesh_points := PackedVector2Array()
var indices := PackedInt32Array()
var silhouette := PackedVector2Array()
var tail_points := PackedVector2Array()

func configure(sector: int) -> void:
	stage = clampi(sector,1,5)
	k = .73 + .0675 * (stage - 1)
	center = REST + Vector2(690, -76)
	# Two coincident rows at the lip let the painted jaw swing away from the cheek.
	# Add vertices around the horn curls without subdividing the whole animal.
	var xs := PackedFloat32Array([.022,.041,.081,.097,.145,.202])
	for x in GRID.x+1: xs.append(float(x)/GRID.x)
	xs.sort()
	var rows := PackedFloat32Array([0,.10,.20,.30,.34,.37,.40,.43,.46,.49,.52,.55,.55,.62,.69,.78,.88,1])
	for y in rows.size():
		for x in xs.size():
			var v := lip_y(xs[x]) if y in [11,12] else rows[y]
			uv.append(Vector2(xs[x],v))
			lower_lip.append(1 if y==12 else 0)
			if x+1 < xs.size() and y+1 < rows.size() and y!=11:
				var i := y*xs.size()+x
				indices.append_array(PackedInt32Array([i,i+1,i+xs.size(),i+1,i+xs.size()+1,i+xs.size()]))
	mesh_points.resize(uv.size())
	silhouette.resize(OUTLINE.size())
	tail_points.resize(TAIL.size())
	update_silhouette()

func lip_y(u: float) -> float:
	return .553+.028*smoothstep(.06,.20,u)

func pose(at: Vector2, lip: bool = false) -> Vector2:
	var p := (at - PORT) * SIZE
	var dist := at.y - .45
	var wing := smoothstep(.07,.38,absf(dist)) * smoothstep(.23,.59,at.x)
	var tail := smoothstep(.63,.95,at.x) * (1.0-smoothstep(.065,.21,absf(dist)))
	var bend := sin(stroke - at.x*2.2) * 14.0
	p.y += wing * (bend - signf(dist)*fold*64.0) + tail * sin(stroke*1.4-at.x*7.0)*14.0
	p.x += wing * (bend*.65 + fold*26.0)
	p.y += wing * wake.feint(stage) * (48 if dist>0 else -12)
	if at.x<.21:
		if lip or at.y>lip_y(at.x)+.0001:
			var hinge := (Vector2(.20,.58)-PORT)*SIZE
			p = hinge+(p-hinge).rotated(-jaw_angle*(1.0-smoothstep(.13,.21,at.x)))
		elif at.y<.47:
			var near_horn := smoothstep(.065,.095,at.x)
			var root_uv := Vector2(.087,.445).lerp(Vector2(.175,.426),near_horn)
			var hinge := (root_uv-PORT)*SIZE
			var weight := (1.0-smoothstep(root_uv.y-.045,root_uv.y+.008,at.y))*(1.0-smoothstep(.173,.208,at.x))
			p=hinge+(p-hinge).rotated(lerpf(horn_counter,horn_sweep,near_horn)*weight)
	return center + p.rotated(pitch)*k

func update_silhouette() -> void:
	for i in OUTLINE.size(): silhouette[i] = pose(OUTLINE[i])
	for i in TAIL.size(): tail_points[i] = pose(TAIL[i])

func active() -> bool: return phase != "enter"
func core_open() -> bool: return active() and not super_on
func dazed() -> bool: return phase in ["vent","fractured"] and core_open()
func exposed() -> bool: return core_open()
func weak_point() -> Vector2: return pose(PORT)
func weak_radius() -> float: return 21.5*k
func hit() -> void: wound = 1.0
func weak_hit(a: Vector2, b: Vector2) -> bool:
	if not core_open(): return false
	return Geometry2D.get_closest_point_to_segment(weak_point(),a,b).distance_to(weak_point()) <= weak_radius()
func body_hit(p: Vector2, pad: float) -> bool:
	if not active() or absf(p.x-center.x)>410*k+pad or absf(p.y-center.y)>230*k+pad: return false
	if Geometry2D.is_point_in_polygon(p,silhouette): return true
	for i in silhouette.size():
		if Geometry2D.get_closest_point_to_segment(p,silhouette[i],silhouette[(i+1)%silhouette.size()]).distance_squared_to(p) <= pad*pad: return true
	for i in tail_points.size()-1:
		var radius := (7.0-i)*k+pad
		if Geometry2D.get_closest_point_to_segment(p,tail_points[i],tail_points[i+1]).distance_squared_to(p)<=radius*radius: return true
	return false

func idle(delay: float) -> void:
	phase = "idle"
	timer = -delay

func step(delta: float, ship: Vector2, origin: Vector2, engine: Vector2) -> void:
	anchor = origin
	clock += delta
	timer += delta
	var breath := .5+.5*sin(clock*2.7)
	jaw_angle = .032+.098*breath
	horn_sweep = .18*sin(clock*2.7-.7)
	horn_counter = -.17*sin(clock*2.7+.35)
	if phase=="draw" or phase=="bank":
		horn_sweep += .24
		jaw_angle += .12
	if wake.state in ["sight","reclaim"]:
		jaw_angle = .27+.035*breath
	elif wake.state in ["lock","ram"]:
		jaw_angle = 0
	stroke += delta * (4.3 if phase == "bank" or super_on else 2.3)
	wound = move_toward(wound,0,delta*4)
	heat = move_toward(heat,1.0 if core_open() else 0.0,delta*3.8)
	fold = move_toward(fold,1.0 if phase in ["bank","skim"] or super_on else 0.0,delta*2.0)
	events.clear()
	update_hazards(delta)
	if phase == "glasswake":
		wake.step(delta,engine,ship,self)
		if wake.state == "shattered":
			phase = "fractured"
			timer = 0
			heat = .85
		elif wake.state == "": idle(.8)
		update_silhouette()
		return
	var hover := REST + Vector2(sin(clock*.87)*13,sin(clock*1.17)*39)
	match phase:
		"enter":
			var entry := smoothstep(0,2.7,timer)
			center = hover + Vector2(690*(1.0-entry),-76*(1.0-entry)+45*sin(PI*entry))
			if timer>=2.7: idle(.65)
		"idle":
			center = center.move_toward(hover,delta*200)
			if timer>=0 and not super_on:
				if attack_index%2==0:
					phase = "draw"
					events.append("draw")
					aim = (ship-weak_point()).normalized()
				else:
					phase = "bank"
					events.append("bank")
					dive_y = clampf(ship.y,-168,168)
				attack_index += 1
				timer = 0
		"draw":
			if timer < .55: aim = (ship-weak_point()).normalized()
			if timer >= 1.0:
				shed(0.0)
				phase = "echo" if stage >= 3 else "idle"
				timer = 0.0 if stage >= 3 else -1.65
		"echo":
			if timer >= .52:
				shed(.095)
				idle(1.45)
		"bank":
			center = center.move_toward(Vector2(REST.x+35,dive_y),delta*330)
			if timer >= 1.18:
				phase = "skim"
				timer = 0.0
				events.append("skim")
		"skim":
			var pass_t := clampf(timer/1.6,0,1)
			center = Vector2(REST.x+35-(570+stage*21)*pow(sin(PI*pass_t),2),dive_y-24*sin(TAU*pass_t))
			if pass_t>=1:
				phase = "vent"
				timer = 0
		"fractured":
			wake.t = timer
			pitch = move_toward(pitch,-.15,delta*.65)
			if timer >= 2.0:
				wake.change("")
				phase = "glide_back"
		"glide_back":
			pitch = move_toward(pitch,0,delta)
			center = center.move_toward(hover,delta*380)
			if center.distance_to(hover)<2: idle(.8)
		"reforged":
			center = center.move_toward(hover,delta*200)
			if timer>=1.1: idle(.3)
		"vent":
			center = center.move_toward(hover,delta*175)
			if timer>=1.25: idle(.55)
	update_silhouette()

func shed(offset: float) -> void:
	var count := 3 if stage<4 else 5
	for i in count:
		var dir := aim.rotated((i-(count-1)*.5)*.185+offset)
		var start := weak_point()+dir*22
		splinters.append({"p":start,"prev":start,"v":dir*(315+stage*15),"r":8.5})
	events.append("shed")

func begin_wake(ship: Vector2) -> void:
	splinters.clear()
	phase = "glasswake"
	timer = 0
	wake.begin(self,ship)

func update_hazards(delta: float) -> void:
	for i in range(splinters.size()-1,-1,-1):
		var s:=splinters[i]
		s.prev=s.p
		s.p=Vector2(s.p)+Vector2(s.v)*delta
		if not Rect2(-110,-10,1500,750).has_point(Vector2(s.p)+anchor): splinters.remove_at(i)
func hurts(p: Vector2,pad: float) -> bool:
	if body_hit(p,pad): return true
	if wake.bead_hurts(p,pad): return true
	if wake.recall_hurts(p,pad): return true
	for s in splinters:
		if Geometry2D.get_closest_point_to_segment(p,s.prev,s.p).distance_to(p)<=pad+float(s.r): return true
	return false

func threat(p: Vector2) -> float:
	if hurts(p,16): return 3.0
	for s in splinters:
		if Geometry2D.get_closest_point_to_segment(p,s.p,Vector2(s.p)+Vector2(s.v)*.48).distance_to(p)<32: return 1.2
	if phase=="bank" and absf(p.y-dive_y)<85: return 1.8
	return 0.0

func paint(n: CanvasItem, flash: float) -> void:
	wake.draw_ribbon(n,self)
	if stage>=3:
		for j in (5 if stage==5 else 3):
			var root := pose(Vector2(.205+j*.039,.339-j*.029))
			var tip := root+Vector2(9+j*1.2,-27-j*2.0)*k
			var ridge := root+Vector2(6,-9)*k
			var left := root+Vector2(-7,4)*k
			var right := root+Vector2(13,1)*k
			n.draw_colored_polygon(PackedVector2Array([left,tip,ridge]),Color("9cd8d6"))
			n.draw_colored_polygon(PackedVector2Array([ridge,tip,right]),Color("386474"))
			n.draw_line(left,tip,GOLD if stage==5 else GLASS,1.5,true)
	for i in uv.size(): mesh_points[i]=pose(uv[i],lower_lip[i]!=0)
	var tone:=Color.WHITE.lerp(Color("96beac"),.16*(5-stage)/4.0)
	tone=tone.lightened(minf(.32,maxf(flash,wound*.22)))
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(),indices,mesh_points,PackedColorArray([tone]),uv,PackedInt32Array(),PackedFloat32Array(),SKIN.get_rid())
	var c:=weak_point()
	if heat>.015:
		var glow := (1.0+.12*sin(clock*6.0)+wound*.32)*k*heat
		n.draw_circle(c,24*glow,Color(1,.47,.12,.16))
		n.draw_circle(c,16*k*heat,Color("af4023"))
		n.draw_circle(c,12*glow,Color("ff9a46"))
		n.draw_circle(c+Vector2(-2,-2)*k,6.8*glow,Color("fff1ad"))
	if phase=="fractured":
		for i in 4:
			var edge := c+Vector2.from_angle(i*1.6-.7)*19*k
			var kink := edge+(edge-c)*.5+Vector2(2,-2)*k
			n.draw_polyline(PackedVector2Array([edge,kink,kink+(edge-c)*.52]),Color("ffbf79"),2,true)
	if phase in ["draw","bank","echo"] or wake.state in ["sight","lock","reclaim"]:
		var eye := pose(Vector2(.131,.473))
		var lit := .75+.25*sin(clock*9)
		var cue := GLASS if phase in ["draw","echo"] else GOLD
		if wake.state=="lock": cue=Color.WHITE
		n.draw_circle(eye,9*k,Color(cue,.23*lit))
		n.draw_circle(eye,4*k,Color(cue,lit))
	for s in splinters:
		var p:Vector2=s.p
		var dir:Vector2=Vector2(s.v).normalized()
		var side:=dir.orthogonal()
		var a:=p+dir*14
		var b:=p-dir*13
		n.draw_colored_polygon(PackedVector2Array([a,p+side*7,b,p-side*7]),GLASS)
		n.draw_colored_polygon(PackedVector2Array([a,b,p-side*7]),Color("38788d"))
		n.draw_line(a,p+side*7,Color("e9fff1"),1.6,true)

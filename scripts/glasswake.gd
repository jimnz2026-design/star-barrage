extends RefCounted
## All points live in encounter coordinates, fixed to the arena during the ram.
const POUR := 4.0
const COOL := .72
const DELAY := .48
const SAMPLE := .055
const LOCK := .46
const MOUTH := Vector2(.051,.477)
const ICE := Color("88ecda")
const HOT := Color("ff973f")
const COLD_FACES := [ICE,Color("e1fff2"),ICE,Color("689daa"),Color("376171"),Color("477b87")]
var state := ""
var t := 0.0
var age := 0.0
var next_sample := 0.0
var history := PackedVector2Array()
var trace := PackedVector2Array()
var born := PackedFloat32Array()
var bead := Vector2.ZERO
var launch := Vector2.ZERO
var target := Vector2.ZERO
var direction := Vector2.LEFT
var distance_left := 0.0
var pass_number := 0
var impact := Vector2.ZERO
var broken := -1
var hits := 0
const RECLAIM_TIME := 2.15
var chips := PackedVector2Array()
var chip_pos := PackedVector2Array()
var chip_prev := PackedVector2Array()
var chip_live := PackedByteArray()
var restored_hp := 0
var facet_vertices := PackedVector2Array()
var facet_colors := PackedColorArray()
var facet_indices := PackedInt32Array()
var chilled := 0

func heal_fraction(sector: int) -> float:
	return .08+.02*(clampi(sector,1,5)-1)

func begin(rig, ship: Vector2) -> void:
	state = "pour"
	t = 0
	age = 0
	next_sample = SAMPLE
	history = PackedVector2Array([ship])
	trace.clear()
	born.clear()
	launch = rig.pose(MOUTH)
	bead = launch
	pass_number = 1
	broken = -1
	hits = 0
	restored_hp = 0
	chips.clear()
	facet_vertices.clear()
	facet_colors.clear()
	facet_indices.clear()
	chilled=0

func change(next: String) -> void:
	state = next
	t = 0

func bead_hurts(p: Vector2, pad: float) -> bool:
	return state == "pour" and t >= .82 and p.distance_squared_to(bead) < pow(10+pad,2)

func step(dt: float, ship: Vector2, sight_target: Vector2, rig) -> void:
	if dt<=0: return
	t += dt
	age += dt
	match state:
		"pour":
			while age >= next_sample:
				history.append(ship)
				next_sample += SAMPLE
			var index := maxf(0, (age-DELAY)/SAMPLE)
			var i := mini(floori(index),history.size()-1)
			var following := history[i].lerp(history[mini(i+1,history.size()-1)],fposmod(index,1))
			bead = launch.lerp(following,smoothstep(0,.82,t))
			if t>=.82 and (trace.is_empty() or trace[-1].distance_squared_to(bead)>=100):
				trace.append(bead)
				born.append(age)
				if trace.size()>1: add_facet(trace[-2],bead)
			if t>=POUR: change("sight")
		"sight":
			target = sight_target
			var aim_angle := wrapf((target-Vector2(rig.pose(MOUTH))).angle()-PI,-PI,PI)
			rig.pitch = move_toward(rig.pitch,clampf(aim_angle,-.52,.52),dt*1.7)
			if t >= sight_time(rig.stage):
				direction = rig.pose(MOUTH).direction_to(target)
				if direction==Vector2.ZERO: direction = Vector2.LEFT
				var end: Vector2 = target + direction*120
				end = (end+rig.anchor).clamp(Vector2(32,96),Vector2(1250,630))-rig.anchor
				distance_left = maxf(0.0,(end-Vector2(rig.pose(MOUTH))).dot(direction))
				change("lock")
				rig.events.append("snap")
		"lock":
			if t>=LOCK:
				change("ram")
				rig.events.append("ram")
		"ram":
			var nose: Vector2 = rig.pose(MOUTH)
			var travel := minf(distance_left,dt*(630+40*int(rig.stage)))
			var to := nose + direction*travel
			var segment := first_contact(nose,to)
			if segment>=0:
				rig.center += impact-nose
				broken = segment
				hits += 1
				change("shattered")
				rig.events.append("shatter")
			else:
				rig.center += direction*travel
				distance_left -= travel
				if distance_left<=.01: change("return")
		"return":
			rig.pitch = move_toward(rig.pitch,0,dt)
			rig.center = rig.center.move_toward(rig.REST,dt*515)
			if rig.center.distance_to(rig.REST)<1:
				if pass_number==1 and rig.stage>=3:
					pass_number+=1
					change("sight")
				else:
					begin_reclaim()
					rig.events.append("inhale")
		"reclaim":
			advance_chips(rig.pose(MOUTH))
			if t>=RECLAIM_TIME:
				change("")
				rig.events.append("wake_missed")

func begin_reclaim() -> void:
	change("reclaim")
	chips.clear()
	# A pilot who leaves very little glass still leaves the molten bead.
	chips.append(bead)
	var count := mini(11,trace.size())
	for i in count:
		var point:=trace[floori(i*float(trace.size()-1)/maxi(1,count-1))]
		if point.distance_squared_to(bead)>4: chips.append(point)
	chip_pos=chips.duplicate()
	chip_prev=chips.duplicate()
	chip_live.resize(chips.size())
	chip_live.fill(0)

func advance_chips(mouth: Vector2) -> void:
	for i in chips.size():
		var u := clampf((t-.48-i*.042)/1.05,0,1)
		chip_prev[i]=chip_pos[i]
		var bend := Vector2(12,(-1 if i%2 else 1)*(30+i%4*11))
		chip_pos[i]=chips[i].lerp(mouth,u*u)+sin(PI*u)*bend
		chip_live[i]=int(u>0 and u<1)

func recall_hurts(p: Vector2,pad: float) -> bool:
	if state!="reclaim": return false
	for i in chips.size():
		if not chip_live[i]: continue
		var near:=chip_pos[i]
		if chip_prev[i].distance_squared_to(near)>.0001:
			near=Geometry2D.get_closest_point_to_segment(p,chip_prev[i],near)
		if near.distance_squared_to(p)<pow(9+pad,2): return true
	return false

func sight_time(sector: int) -> float:
	return 2.0 if sector==5 else (1.95 if pass_number==2 else 1.65)

func feint(sector: int) -> float:
	if sector!=5 or state!="sight": return 0.0
	return sin(PI*clampf((t-.40)/.60,0,1))

## Find the first cooled facet crossed by the swept nose. A stationary bead has no facet.
func first_contact(a: Vector2, b: Vector2) -> int:
	var nearest := INF
	var found := -1
	for i in range(1,trace.size()):
		if age-born[i]<COOL: break
		var cross_at = Geometry2D.segment_intersects_segment(a,b,trace[i-1],trace[i])
		var point: Vector2 = b
		if cross_at != null:
			point = cross_at
		else:
			var pair := Geometry2D.get_closest_points_between_segments(a,b,trace[i-1],trace[i])
			if pair[0].distance_squared_to(pair[1])>49: continue
			point = pair[0]
		var distance := a.distance_squared_to(point)
		if distance<nearest:
			nearest=distance
			impact=point
			found=i
	return found

func add_facet(a: Vector2,b: Vector2) -> void:
	var side:=a.direction_to(b).orthogonal()
	var mid:=a.lerp(b,.58)
	var index:=facet_vertices.size()
	var width:=5.0+float(trace.size()%3)*1.4
	var s:=a.lerp(b,.02)
	var e:=a.lerp(b,.98)
	facet_vertices.append_array(PackedVector2Array([s,mid+side*width,e,s,e,mid-side*(width*.8)]))
	facet_colors.append_array(PackedColorArray([HOT,Color("ffe5a4"),HOT,HOT,Color("a94737"),Color("a94737")]))
	for i in 6: facet_indices.append(index+i)

func draw_ribbon(n: CanvasItem, rig) -> void:
	if state=="": return
	var opacity := 1.0-smoothstep(.16,.77,t) if state=="shattered" else 1.0
	if state=="reclaim": opacity=1.0-smoothstep(.12,.55,t)
	if opacity>.001 and not facet_indices.is_empty():
		while chilled+1<born.size() and age-born[chilled+1]>=COOL:
			var start:=6*chilled
			for j in 6:
				facet_colors[start+j]=COLD_FACES[j]
			chilled+=1
		if opacity>.999:
			RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(),facet_indices,facet_vertices,facet_colors)
		else:
			var faded:=facet_colors.duplicate()
			for i in faded.size(): faded[i].a=opacity
			RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(),facet_indices,facet_vertices,faded)
	if state=="pour":
		n.draw_circle(bead,17,Color(HOT,.23))
		n.draw_circle(bead,10,HOT)
		n.draw_circle(bead+Vector2(-2,-2),4,Color("fff4bb"))
	elif state=="reclaim":
		var mouth: Vector2=rig.pose(MOUTH)
		var flare := smoothstep(.1,1.5,t)
		n.draw_circle(mouth,13+26*flare,Color(HOT,.17*flare))
		for i in chips.size():
			var p:=chip_pos[i]
			if t>.48+i*.042+1.05: continue
			var axis:=p.direction_to(mouth)
			if axis==Vector2.ZERO: continue
			var side:=axis.orthogonal()
			var tint:=ICE.lerp(HOT,smoothstep(.25,1.35,t))
			n.draw_colored_polygon(PackedVector2Array([p-axis*13,p+side*7,p+axis*14,p-side*7]),tint)
			n.draw_colored_polygon(PackedVector2Array([p-axis*13,p+side*7,p+axis*14]),tint.darkened(.43))
	elif state in ["sight","lock"]:
		var locked := state=="lock"
		var col := Color("ffdfaa") if locked else Color("dba375")
		var radius := 12.0 if locked else 20.0
		for j in 4:
			n.draw_arc(target,radius,j*PI/2+.12,j*PI/2+1.12,8,col,2,true)
	elif state=="shattered" and t<.85:
		for j in 16:
			var dir:=Vector2.from_angle(j*2.399)
			var p:=impact+dir*(12+t*(46+j%5*24))+Vector2.DOWN*t*t*48
			var v:=dir.rotated(t*(j%3-1)*5)
			n.draw_colored_polygon(PackedVector2Array([p+v*8,p+v.orthogonal()*3,p-v*5]),Color(ICE,1-t/.85))

extends SceneTree
const Motion = preload("res://scripts/creature_motion.gd")
const Rig = preload("res://scripts/tentacle_attack.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func run_checks() -> void:
	var game=load("res://scenes/main.tscn").instantiate()
	game.profile_path=""
	game.mobile_mode=true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	game.apply_power("laser")
	game._physics_process(0.1)
	check(game.laser==1 and game.beams.is_empty() and game.bullets.size()==1,"Collecting laser stores it; auto fire remains bullets")
	game._physics_process(1)
	check(game.laser==1,"Stored laser does not expire")
	game.boss=game.spawn("boss",Vector2(1120,360))
	var full: int = game.boss.max_hp
	var zap: int = game.laser_damage(game.boss)
	game.activate_laser()
	check(game.laser==0 and game.boss.hp==full-zap and game.beam_flash>0,"Activation spends charge and hits eye once for 5%% of its health")
	game.activate_laser()
	check(game.boss.hp==full-zap,"Holding/repeating activation without a charge cannot deal more damage")
	game.bullets.clear() # Isolate beam persistence from older pulse projectiles.
	game._physics_process(0.05)
	check(game.boss.hp==full-zap and game.beams.size()==1,"Visible beam does not tick damage or disappear on auto fire")
	game.apply_power("laser")
	game.paused=true
	game.activate_laser()
	check(game.laser==1,"Paused activation cannot consume charge")
	game.paused=false
	game.mobile_controls.sync()
	var touch:=InputEventScreenTouch.new()
	touch.pressed=true
	touch.index=1
	touch.position=game.mobile_controls.center+Vector2(50,0)
	game.mobile_controls._input(touch)
	touch.index=2
	touch.position=game.mobile_controls.LASER_CENTER
	game.mobile_controls._input(touch)
	check(game.laser==0 and game.mobile_controls.direction.x>0,"Second finger activates laser while steering")
	game.hull_hp=60
	game.apply_power("health")
	check(game.hull_hp==85,"Health capsule repairs 25")
	game.hull_hp=game.max_hull_hp()
	game.apply_power("health")
	check(game.hull_hp==game.max_hull_hp(),"Health cannot exceed upgraded maximum")
	var bug=Motion.new()
	check(bug.point(0.6,0.3,0)==bug.point(0.6,0.3,0.2),"Bug armor remains rigid")
	check(bug.point(0.6,0.85,0).distance_to(bug.point(0.6,0.85,0.2))>2,"Bug legs flex visibly")
	var Jelly = load("res://scripts/jelly_art.gd")
	var minimum_y := INF
	var maximum_y := -INF
	var max_step := 0.0
	var previous_tail: Vector2 = Jelly.stinger(2,0.0,Vector2.ZERO)[-1]
	for frame in range(180):
		var tail: Vector2 = Jelly.stinger(2,float(frame)/60,Vector2.ZERO)[-1]
		minimum_y=minf(minimum_y,tail.y)
		maximum_y=maxf(maximum_y,tail.y)
		max_step=maxf(max_step,tail.distance_to(previous_tail))
		previous_tail=tail
	check(maximum_y-minimum_y>12 and max_step<2.5,"Jelly stingers sway visibly without abrupt frame-to-frame jumps")
	var rig=Rig.new()
	rig.configure(5)
	var path=rig.curves[0]
	var furthest:=0.0
	for p in path: furthest=minf(furthest,p.x)
	check(furthest > -330 and path[-1].x>furthest+40,"Resting tentacle curls tightly near the body")
	rig.timer=0
	rig.step(0,Vector2(1120,360),Vector2(220,360),false,true)
	rig.phase="hold"
	rig.extension=1
	rig.rebuild()
	var straight:=true
	for p in rig.curves[rig.arm]:
		straight=straight and Geometry2D.get_closest_point_to_segment(p,rig.root_at(rig.arm),rig.target-rig.locked_origin).distance_to(p)<0.01
	check(straight,"Attacking tentacle straightens along locked warning lane")
	for level in range(1,6):
		rig.configure(level)
		rig.phase="idle"
		rig.timer=0
		rig.attack_count=0  # (a thrust, not the lash)
		rig.step(0,Vector2(1120,360),Vector2(720,360),false,true)
		check(rig.target.x==700,"Stage %d targets expanded flight corridor" % level)
		rig.phase="hold"
		rig.extension=1
		rig.rebuild()
		check(rig.hits(Vector2(720,360),Vector2(1120,360)),"Stage %d attack reaches forward player position" % level)
	var frenzy=Rig.new()
	frenzy.configure(2)
	check(frenzy.special_attack(Vector2(1120,360),Vector2(500,360),0.8),"Special can start at any health (sf88: game.gd's super attack clock decides when)")
	check(frenzy.special_active and frenzy.phase=="special_warning" and frenzy.active_arms.size()==5,"Special warns and arms every tentacle")
	check(not frenzy.warning_visible(0) and not frenzy.warning_visible(4),"Red-eye introduction does not reveal all whip paths")
	for warning_index in range(5):
		frenzy.special_timer=warning_index*0.3-0.15
		var visible:=0
		for candidate in range(5):
			if frenzy.warning_visible(candidate): visible+=1
		check(visible==1 and frenzy.warning_visible(warning_index),"Only the imminent whip %d shows its warning" % warning_index)
	frenzy.special_timer=-1.2
	check(not frenzy.hits(Vector2(500,360),Vector2(1120,360)),"Red-eye warning does not damage the distant target before launch")
	for k in range(5):
		var elapsed_target: float = 1.2+k*0.3+0.01
		var elapsed_now: float = frenzy.special_timer+1.2
		frenzy.step(elapsed_target-elapsed_now,Vector2(1120,360),Vector2(200,200),true,true,0.2)
		check(frenzy.limb_extension(k)>0 and frenzy.limb_dangerous(k),"Tentacle %d launches at its 0.3-second interval" % k)
		check(not frenzy.warning_visible(k),"Whip warning disappears once its tentacle launches")
		if k<4: check(frenzy.limb_extension(k+1)==0 and not frenzy.limb_dangerous(k+1),"Queued tentacle stays curled until its launch")
	frenzy.step(0.45,Vector2(1120,360),Vector2(200,200),true,true,0.2)
	check(frenzy.hits(frenzy.targets[4],Vector2(1120,360)),"Last special tentacle reaches its locked target and deals damage")
	frenzy.step(1,Vector2(1120,360),Vector2(200,200),true,true,0.2)
	check(frenzy.special_active and frenzy.volley==1 and frenzy.phase=="frenzy","(sf79) A second volley follows the first, with no gap (sf82)")
	# (sf82) Every volley is the original chase: in order, 0.3 s apart, each locking on the ship
	# where it is.
	var same_chase:=true
	var volleys:={}
	var length:=1.2+4*0.3+0.45+1.0
	var y:=200.0
	while frenzy.special_active and length<20.0:
		y=fposmod(y+3.0-112.0,480.0)+112.0
		var ship:=Vector2(260,y)
		var was_locked: Array = frenzy.locked_strike.duplicate()
		frenzy.step(1.0/60,Vector2(1120,360),ship,true,true,0.2)
		length+=1.0/60
		if not frenzy.special_active: break
		volleys[frenzy.volley]=true
		if not is_equal_approx(frenzy.interval,0.3) or frenzy.active_arms[0]!=0: same_chase=false
		for k in range(frenzy.locked_strike.size()):
			if k<was_locked.size() and frenzy.locked_strike[k]>int(was_locked[k]) and frenzy.next_targets[k]!=ship: same_chase=false
	check(volleys.has(1) and volleys.has(2) and same_chase,"All three volleys are the original chase: in order, 0.3 s apart, each locking on the ship where it is")
	check(absf(length-(1.2+14*0.3+1.3))<0.1,"The frenzy lasts %.1f s with 5 tentacles: three chases on one beat (3.7 s until sf79)" % length)
	check(not frenzy.special_active and frenzy.phase=="recover" and not frenzy.dangerous(),"Special clears red eyes and hitboxes after all arms retract")
	frenzy.step(1.4,Vector2(1120,360),Vector2(200,200),true,true,0.2)
	check(frenzy.phase=="idle" and not frenzy.special_attack(Vector2(1120,360),Vector2(500,360),0.2),"Cooldown prevents immediate special repetition")
	frenzy.step(8,Vector2(1120,360),Vector2(200,200),true,false,0.2)
	check(frenzy.special_attack(Vector2(1120,360),Vector2(500,360),0.2),"Special can occur again after cooldown")
	var art=load("res://scripts/boss_art.gd")
	check(art.blink_openness(0)==1 and art.blink_openness(3.98)==0 and art.blink_openness(4.3)==1,"Eyelids close fully and reopen")
	game.queue_free()
	await process_frame
	print("Weapon/animation checks: %d failures" % failures)
	quit(1 if failures else 0)

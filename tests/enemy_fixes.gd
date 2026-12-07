extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures+=1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func run_checks() -> void:
	var game=load("res://scenes/main.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	game.player=Vector2(720,360)
	var sentry=game.spawn("sentry",Vector2(650,450))
	sentry.cooldown=0
	for i in range(180): game.fire(Vector2(300,200),Vector2(900,0),true)
	game.update_enemies(0)
	check(game.bullets.size()==181 and not game.bullets[-1].friendly,"Sentry fires beside advanced ship even with full friendly bullet budget")
	check(game.bullets[-1].v.x>0 and game.bullets[-1].v.y<0,"Sentry aims toward ship on its right")
	game.bullets.clear()
	game.stealth=8
	sentry.cooldown=0
	game.update_enemies(0)
	check(game.bullets.is_empty(),"Stealth still suppresses Sentry tracking")
	game.stealth=0
	game.update_enemies(0)
	check(game.bullets.size()==1,"Sentry resumes firing after stealth")
	game.start_game()
	var jelly=game.spawn("jelly",Vector2(650,360))
	var relaxed: Vector2 = jelly.motion.point(1,1,1.55)-jelly.motion.point(1,0,1.55)
	check(relaxed.y > 95 and relaxed.y < 110,"Brood Jelly bell is medium sized")
	check(jelly.body_hit(Vector2(650,405),Vector2(650,405)),"Jelly hitbox covers the whole bell")
	check(not jelly.body_hit(Vector2(650,430),Vector2(650,430)) and not jelly.body_hit(Vector2(760,360),Vector2(760,360)),"Trailing stingers are decorative, not a giant hitbox")
	game.fire_laser(Vector2(220,400))
	check(not game.enemies.has(jelly),"Laser hits the jelly bell")
	game.start_game()
	var boss=game.spawn("boss",Vector2(1120,360))
	game.boss=boss
	for phase in ["idle","windup","recover"]:
		boss.tentacles.phase=phase
		boss.tentacles.timer=10
		boss.tentacles.rebuild()
		var contact: Vector2=boss.position+boss.tentacles.curves[0][12]
		check(boss.tentacles.hits(contact,boss.position),"Touching a curled tentacle damages during "+phase)
	game.player=boss.position+boss.tentacles.curves[0][12]
	game.invincible=0
	game.update_enemies(0)
	check(game.hull_hp==80,"Real idle contact costs a normal hit (20)")
	game.update_enemies(0)
	check(game.hull_hp==80,"Contact damage respects invulnerability window")
	# Monsters must not be killed before the player can see them.
	game.start_game()
	game.player=Vector2(600,360)
	var hidden=game.spawn("scout",Vector2(1330,360))
	for i in range(6): game.fire(Vector2(1150+i*30,360),Vector2(900,0),true)
	for i in range(30): game.update_bullets(1.0/60)
	check(hidden.hp==hidden.max_hp,"Off-screen monsters cannot be shot before they appear")
	check(game.bullets.is_empty(),"Player shots are removed once they leave the screen")
	check(game.nearest_enemy(Vector2(600,360))==null,"Homing missiles ignore monsters that are still off-screen")
	game.fire_laser(Vector2(600,360))
	check(game.enemies.has(hidden) and hidden.hp==hidden.max_hp,"Laser cannot hit monsters that are still off-screen")
	hidden.position.x=1200
	game.fire(Vector2(1100,360),Vector2(900,0),true)
	for i in range(10): game.update_bullets(1.0/60)
	check(hidden.hp<hidden.max_hp,"Monsters take damage once they are visible")
	game.start_game()
	game.elapsed=45.5
	game.wave_timer=0
	var before: int = game.enemies.size()
	game.update_level(1.0/60)
	check(game.enemies.size()>before,"Monster waves keep arriving during the Warden warning")
	# Warden cockroaches: fast, and the player can squash them.
	game.start_game()
	game.player=Vector2(300,360)
	game.invincible=999
	var warden=game.spawn("boss",Vector2(1120,360))
	warden.cooldown=0
	game.update_enemies(0)
	var roaches: Array = game.bullets.filter(func(b): return b.get("bug",false))
	check(roaches.size()>=3 and roaches[0].v.length()>=320,"Warden fires fast cockroaches from its holes")
	game.bullets.clear()
	var score_before: int = game.score
	game.fire(Vector2(700,360),Vector2(-330,0),false,true)
	game.fire(Vector2(560,360),Vector2(900,0),true)
	for i in range(12): game.update_bullets(1.0/60)
	check(game.bullets.filter(func(b): return b.get("bug",false)).is_empty() and game.score==score_before+25,"Player shots squash cockroaches")
	game.fire(Vector2(800,420),Vector2(-330,0),false,true)
	game.fire_laser(Vector2(300,420))
	game.update_bullets(1.0/60)
	check(game.bullets.filter(func(b): return b.get("bug",false)).is_empty(),"Laser fries cockroaches in its path")
	warden.queue_free()
	game.enemies.erase(warden)
	var late_boss=game.spawn("boss",Vector2(1420,360))
	game.fire_laser(Vector2(600,late_boss.eye_position().y))
	check(late_boss.hp==late_boss.max_hp,"Warden cannot be damaged before its eye is on screen")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

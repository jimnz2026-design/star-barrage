extends SceneTree
const Rig = preload("res://scripts/tentacle_attack.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run_checks")
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	game.apply_power("clone")
	game._physics_process(0.016)
	check(game.bullets.size()==3,"Two clones also fire bullets")
	game.bullets.clear()
	check(game.missiles==0,"(sf109) No stock missiles: only what the ARMORY sold")
	game.missiles = 3
	game.fire_missile()
	check(game.bullets.size()==1 and game.missiles==2,"Clones fire no rockets of their own (sf69): one missile, one charge")
	game.apply_power("missile")
	check(game.missiles==5,"Missile capsule adds three charges")
	game.invincible=0
	game.apply_power("stealth")
	game.damage_player()
	check(game.hull_hp==100,"Stealth prevents contact damage")
	game._physics_process(8.1)
	game.invincible=0
	game.damage_player()
	check(game.hull_hp==80,"Damage returns after stealth expires")
	game.start_game()
	check(game.clones==0 and game.laser==0 and game.stealth==0 and game.missiles==0,"Restart clears buffs and missiles (none aboard without the ARMORY, sf109)")
	game.boss=game.spawn("boss",Vector2(1120,360))
	game.fire(Vector2(1100,280),Vector2(900,0),true)
	game.update_bullets(0.1)
	var full: int = game.boss.max_hp
	check(game.boss.hp==full,"Shell hits do not damage boss")
	game.fire_laser(Vector2(220,280))
	check(game.boss.hp==full,"Laser cannot damage armored shell")
	game.fire_laser(Vector2(220,364))
	var zap: int = game.laser_damage(game.boss)
	check(game.boss.hp==full-zap and zap == int(round(full * 0.05)),"Laser deals 5%% of the boss's health (%d) to its exposed eye" % zap)
	game.bullets.clear()
	game.fire(Vector2(1100,364),Vector2(900,0),true)
	game.update_bullets(0.1)
	check(game.boss.hp==full-zap-1,"Bullets damage exposed eye")
	game.boss_spawned=true
	game.boss_pickup_timer=0
	game.update_level(0)
	check(game.enemies.size()==1,"No other monsters appear during boss encounters")
	game.start_game()
	# (Skill picks after each boss are covered by tests/skills.gd.)
	game.skills_enabled = false
	for level in range(1,6):
		var boss=game.spawn("boss",Vector2(1120,360))
		game.boss=boss
		var rig= boss.tentacles
		check(is_equal_approx(rig.body_size(),0.55+(level-1)*0.1125) and is_equal_approx(boss.eye_radius(),30*rig.body_size()),"Stage %d scales boss art and eye hitbox together" % level)
		check(game.stage==level and rig.count()==3+level,"Stage %d adds a tentacle" % level)
		rig.timer=0
		rig.step(0,boss.position,game.player,false,true,1)
		check(rig.active_arms.size()==level and not rig.active_arms.has(3),"Stage %d simultaneous attacks reserve lowest arm" % level)
		rig.phase="idle"
		rig.timer=0
		rig.attack_count=2  # (a thrust, not the lash)
		rig.step(0,boss.position,game.player,true,true,0.29)
		check(rig.active_arms.size()==level+1 and rig.active_arms.has(3),"Stage %d frenzy includes large lower arm" % level)
		boss.super_count = 1  # (its super attack has run)
		game.hurt_enemy(boss, boss.max_hp)
		if level<5:
			game.mobile_controls.sync()
			check(game.state=="transition" and not game.mobile_controls.launch.visible,"Stage clear hides restart controls")
			# (sf90) The results panel waits for CONTINUE.
			game._physics_process(3.1)
			check(game.state=="transition" and game.stage==level,"Stage %d: the results panel waits for CONTINUE" % level)
			game.continue_sector()
			game._physics_process(1.0/60)
		else: check(game.state=="won","Victory requires all five bosses")
	game.start_game()
	game.elapsed=10
	game.wave=3
	game.wave_timer=0
	game.update_level(0)
	check(game.enemies.size()>=4,"Swarm waves spawn several creatures")
	check(game.profile.shot_interval(false)<0.2,"Base firing cadence is faster")
	var rig=Rig.new()
	rig.configure(5)
	var start:=Time.get_ticks_usec()
	for i in range(600): rig.step(1.0/60,Vector2(1120,360),Vector2(220,360),true,true,0.2)
	print("Stage 5 rig mean CPU update: %.3f ms" % ((Time.get_ticks_usec()-start)/600000.0))
	check(rig.mesh.surface_get_array_len(0)<4100,"Eight hairy limbs retain bounded geometry")
	game.queue_free()
	await process_frame
	print("Campaign checks: %d failures" % failures)
	quit(1 if failures else 0)

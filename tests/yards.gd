extends SceneTree
## World 16 campaign continuity, creatures and the three Kilnray encounters.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func shoot_at(game, boss, at: Vector2, lead: float = 30.0) -> int:
	var hp: int = boss.hp
	game.bullets = game.bullets.filter(func(x): return not x.friendly)
	game.fire(at - Vector2(lead, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return hp - boss.hp
func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.core_pressure = false
	game.set_world(15)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 16 and game.backdrop.world == 16, "World select reaches World 16, The Glassworks")
	game._input(right)
	check(game.world == 17, "…and goes on to World 17")
	game.set_world(16)
	game.start_game()
	check(game.monster("scout") == "sparkdrone" and game.monster("jelly") == "teslabuoy" and game.monster("sentry") == "magcrawler", "Glassworks roles: Spark drone, Tesla buoy, Magnet crawler")
	check(game.stage_name(1) == "CINDER DOCK" and game.stage_name(5) == "THE LAST FURNACE", "Glassworks sectors are named")
	var planet: Dictionary = game.StarMapData.PLANETS[3]
	check(planet.id == "ferrum" and int(planet.regions[2].world) == 16, "It is Ferrum's third region on the star map")
	check(game.barrage_guests(16) == [4, 11] and game.barrage_guests(4).has(16), "Ferrum: worlds 4, 11 and 16 join each other's swarms")
	# --- Creatures.
	game.player = Vector2(300, 420)
	game.bullets.clear()
	var dr = game.spawn("sparkdrone", Vector2(1000, 300))
	var charged := false
	var sparks := 0
	for i in range(200):
		game.update_enemies(1.0/60)
		if dr.windup > 0.0 and game.bullets.is_empty(): charged = true
		sparks = game.bullets.filter(func(b): return b.get("yardspark", false)).size()
		if sparks > 0: break
	check(charged and sparks == 1, "Spark drones spark their prongs first (a tell), then fire one spark bolt")
	var sp: Dictionary = game.bullets.filter(func(b): return b.get("yardspark", false))[0] if sparks > 0 else {}
	check(not sp.is_empty() and (sp.v as Vector2).normalized().dot((Vector2(300, 420) - (sp.p as Vector2)).normalized()) > 0.8 and (sp.v as Vector2).length() > 450.0, "…fast, at the ship")
	game.bullets.clear()
	var bu = game.spawn("teslabuoy", Vector2(1000, 300))
	bu.cooldown = 0.0
	game.update_enemies(1.0/60)
	check(bu.windup > 0.0 and game.bullets.is_empty(), "A Tesla buoy crackles first (a tell)")
	for i in range(50): game.update_enemies(1.0/60)
	var balls: Array = game.bullets.filter(func(b): return b.get("ballspark", false))
	check(balls.size() == 3 and game.enemies.has(bu), "…then lets go three balls of lightning, and keeps bobbing")
	var d0: float = (balls[0].p as Vector2).distance_to(game.player) if balls.size() > 0 else 0.0
	game.player = Vector2(300, 200)
	for i in range(60): game.update_bullets(1.0/60)
	var turned := balls.size() > 0 and (balls[0].v as Vector2).normalized().dot((game.player - (balls[0].p as Vector2)).normalized()) > 0.7
	check(turned and (balls[0].v as Vector2).length() < 200.0, "…that drift slowly after the ship")
	game.bullets.clear()
	game.player = Vector2(300, 420)
	var cr = game.spawn("magcrawler", Vector2(1000, 300))
	check(cr.position.y > 560.0, "Magnet crawlers trundle along the deck")
	cr.cooldown = 0.0
	for i in range(50): game.update_enemies(1.0/60)
	var nut: Array = game.bullets.filter(func(b): return b.get("scrapnut", false))
	check(nut.size() == 1 and nut[0].has("g"), "A Magnet crawler's poles glow, then it lobs a scrap nut")
	var land := false
	for i in range(80):
		game.update_bullets(1.0/60)
		for s in nut:
			if (s.p as Vector2).distance_to(game.player) < 60.0: land = true
	check(land, "…in an arc onto the ship")
	game.start_game()
	game.force_drops = true
	game.hurt_enemy(game.spawn("teslabuoy", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("magcrawler", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("sparkdrone", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Tesla buoys and Magnet crawlers drop power-ups; drones add shards to the salvage tally")
	for sector in [1,3,5]:
		game.start_game()
		game.stage=sector
		game.player=Vector2(240,360)
		var b=game.spawn("boss",Vector2(1420,360))
		game.boss=b
		game.boss_spawned=true
		var rig=b.kilnray
		check(b.species=="kilnray" and not b.weak_open(),"Kilnray enters sector %d with its furnace dark"%sector)
		for f in 190: game.update_enemies(1.0/60)
		check(b.boss_arrived() and b.weak_open(),"The furnace opens when it arrives")
		check(shoot_at(game,b,b.eye_position(),6)>0,"Shots on the lit furnace hurt")
		check(not b.weak_hit(b.position+Vector2(50,20),b.position+Vector2(54,20)),"Armour protects the body")
		var seen:={}
		var splinters:=0
		for f in 600:
			game.invincible=999
			b.super_wait=999.0
			game.update_enemies(1.0/60)
			seen[rig.phase]=true
			if rig.events.has("shed"): splinters=maxi(splinters,rig.splinters.size())
		check(seen.has("draw") and seen.has("skim") and seen.has("vent") and splinters>=3,"A marked fan, a banking pass and a vulnerable recovery")
		check(seen.has("echo")==(sector>=3),"Crown and Sovereign add the offset second fan")
		rig.idle(-1.0)
		game.start_super(b)
		var stayed_closed:=true
		var sampled:=false
		var caught:=false
		for frame in 800:
			game.invincible=999
			var w=rig.wake
			if w.state=="pour":
				# Real ship samples produce a vertical facet across the line of the ram.
				game.player=Vector2(520,225+minf(1,w.t/3.5)*260)
			elif w.state=="sight": game.player=Vector2(230,355)
			elif w.state=="lock": game.player=Vector2(230,525)
			game.update_enemies(1.0/60)
			sampled=sampled or w.trace.size()>12
			if b.super_active: stayed_closed=stayed_closed and not b.weak_open()
			if not b.super_active:
				caught=rig.dazed() and w.broken>=0 and w.hits==1
				break
		check(sampled and stayed_closed and caught,"A cooled player-drawn trail breaks sector %d's ram and reopens its furnace"%sector)
		check(rig.wake.restored_hp==0,"Breaking the crown interrupts its reforging")
		var hp_before:int=b.hp
		game.hurt_enemy(b,3.0)
		check(hp_before-b.hp==6,"Cracked furnace takes double damage")
		for frame in 124: game.update_enemies(1.0/60)
		check(not rig.dazed(),"Double damage ends after two seconds")

		rig.idle(.5)
		b.hp=b.max_hp-2 if sector==3 else floori(b.max_hp*.5)
		var health_at_miss:int=b.hp
		game.start_super(b)
		var w=rig.wake
		var caught_bead:=false
		var caught_chip:=false
		var reclaim_safe:=true
		var previous_pass:=1
		game.player=Vector2(260,450)
		for frame in 1050:
			game.invincible=999
			game.update_enemies(1.0/60)
			if w.state=="reclaim":
				reclaim_safe=reclaim_safe and not b.weak_open() and w.chips.size()<=12 and not w.recall_hurts(Vector2(-2000,-2000),10)
				for i in w.chips.size():
					if w.chip_live[i]:
						caught_chip=caught_chip or w.recall_hurts(w.chip_prev[i].lerp(w.chip_pos[i],.5),10)
			caught_bead=caught_bead or w.bead_hurts(game.player-b.position,10)
			previous_pass=maxi(previous_pass,w.pass_number)
			if not b.super_active: break
		check(caught_bead and w.hits==0 and not b.super_active,"Holding still brings the bead to the ship and leaves no trap")
		check(previous_pass==(1 if sector==1 else 2),"The older forms ram a second time after a miss")
		var expected_heal:=mini(b.max_hp-health_at_miss,ceili(b.max_hp*w.heal_fraction(sector)))
		check(rig.phase=="reforged" and b.hp-health_at_miss==expected_heal and w.restored_hp==expected_heal,"A missed trap restores the sector's share of HP, capped at full")
		check(caught_chip and reclaim_safe,"Only moving recalled glass hurts, with a closed core and at most twelve pieces")
		var mouth:=Vector2(.06,rig.lip_y(.06))
		var small_gap:=INF
		var large_gap:=0.
		var horn_low:=INF
		var horn_high:=-INF
		rig.idle(5.)
		for frame in 145:
			rig.step(1./60,Vector2.LEFT*500,b.position,Vector2.LEFT*500)
			var gap:float=rig.pose(mouth).distance_to(rig.pose(mouth,true))
			var tip:Vector2=rig.pose(Vector2(.03,.34))-rig.center
			large_gap=maxf(large_gap,gap)
			small_gap=minf(small_gap,gap)
			horn_low=minf(horn_low,tip.x)
			horn_high=maxf(horn_high,tip.x)
		check(large_gap-small_gap>4 and horn_high-horn_low>4,"Idle jaw and horns move independently of the body's hover")
		w.trace=PackedVector2Array([Vector2(0,-30),Vector2(0,30)])
		w.born=PackedFloat32Array([w.age,w.age])
		check(w.first_contact(Vector2(-50,0),Vector2(50,0))==-1,"Fresh orange glass is too soft to break the crown")
		w.age+=w.COOL+.01
		check(w.first_contact(Vector2(-50,0),Vector2(50,0))==1,"Fast nose motion crosses the same cooled facet without tunneling")
	game.queue_free()
	await process_frame
	print("Glassworks checks finished: %d failures" % failures)
	quit(1 if failures>0 else 0)

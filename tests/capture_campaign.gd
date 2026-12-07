extends SceneTree
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	var game=load("res://scenes/main.tscn").instantiate()
	game.profile_path=""
	game.mobile_mode=true
	root.add_child(game)
	game.start_game()
	game.set_physics_process(false)
	game.invincible=0
	game.apply_power("clone")
	game.apply_power("laser")
	game.spawn("scout",Vector2(660,240))
	game.spawn("jelly",Vector2(830,440))
	game.spawn("sentry",Vector2(1050,300))
	for i in range(4): game.spawn("scout",Vector2(900+i*70,170+i*30))
	for i in range(6):
		var power=game.spawn("power",Vector2(425+i*100,580))
		power.power_type=game.POWERS[i]
	game.fire_missile()
	game.elapsed=2.2
	game.drop_shard(Vector2(500,350),20)
	game.drop_shard(Vector2(610,390),20)
	for e in game.enemies:
		e.age=2.2
		e.animate()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../campaign-powerups-preview.png")
	game.start_game()
	game.set_physics_process(false)
	game.stage=5
	game.elapsed=54
	game.invincible=0
	game.boss_spawned=true
	game.boss=game.spawn("boss",Vector2(1120,360))
	game.boss.tentacles.step(0.4,game.boss.position,game.player,false,false)
	game.boss.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../campaign-boss-preview.png")
	game.boss.tentacles.timer=0
	game.boss.tentacles.step(0,game.boss.position,game.player,false,true)
	game.boss.tentacles.phase="hold"
	game.boss.tentacles.extension=1
	game.boss.tentacles.rebuild()
	game.boss.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../campaign-boss-attack-preview.png")
	quit()

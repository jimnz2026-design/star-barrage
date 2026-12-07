extends SceneTree
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	var game=load("res://scenes/main.tscn").instantiate()
	game.profile_path=""
	root.add_child(game)
	game.start_game()
	game.set_physics_process(false)
	game.stage=5
	game.elapsed=55
	game.invincible=0
	game.boss_spawned=true
	game.boss=game.spawn("boss",Vector2(1120,360))
	game.boss.age=3.98
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../boss-blink-preview.png")
	game.boss.hp=60
	game.boss.tentacles.special_attack(game.boss.position,game.player,0.2)
	game.boss.tentacles.step(1.85,game.boss.position,game.player,true,true,0.2)
	game.boss.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../boss-special-preview.png")
	quit()

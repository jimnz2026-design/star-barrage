extends SceneTree
## Render the actual boss encounter for a visual reference.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.start_game()
	game.set_physics_process(false)
	game.elapsed = 54
	game.invincible = 0
	game.backdrop.distance = 3000
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1120, 370))
	game.boss.cooldown = 0.35
	game.fire(Vector2(450, 360), Vector2(790, 0), true)
	game.fire(Vector2(640, 360), Vector2(790, 0), true)
	for y in [270, 350, 430]:
		game.fire(Vector2(740, y), Vector2(-235, 0), false)
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../boss-preview.png")
	game.boss.hp = 40
	game.boss.age = 1.2
	game.boss.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../boss-enraged-preview.png")
	quit()

extends SceneTree
## Optional visual check: godot --path . --script tests/capture.gd
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.start_game()
	game.set_physics_process(false)
	game.elapsed = 25
	game.invincible = 0
	game.backdrop.distance = 1500
	game.spawn("scout", Vector2(750, 220))
	game.spawn("jelly", Vector2(920, 450))
	game.spawn("sentry", Vector2(1100, 310))
	game.spawn("power", Vector2(530, 365))
	game.fire(Vector2(450, 360), Vector2(790, 0), true)
	game.fire(Vector2(700, 360), Vector2(790, 0), true)
	game.fire(Vector2(860, 320), Vector2(-245, 0), false)
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../preview.png")
	quit()

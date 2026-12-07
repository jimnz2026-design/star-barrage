extends SceneTree
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.start_game()
	game.set_physics_process(false)
	game.elapsed = 58
	game.invincible = 0
	game.backdrop.distance = 3000
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1120, 370))
	var rig = game.boss.tentacles
	var dual := "--dual" in OS.get_cmdline_user_args()
	var health := 0.25 if dual else 1.0
	game.boss.hp = 25 if dual else 100
	var prefix := "dual-" if dual else ""
	rig.timer = 0
	rig.step(0, game.boss.position, game.player, dual, true, health)
	rig.step(0.5, game.boss.position, game.player, dual, true, health)
	game.boss.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../" + prefix + "tentacle-warning.png")
	game.player.y = 540 if dual else 480
	for i in range(68):
		rig.step(1.0 / 60, game.boss.position, game.player, dual, true, health)
	game.boss.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../" + prefix + "tentacle-attack.png")
	quit()

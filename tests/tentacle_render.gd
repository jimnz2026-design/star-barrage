extends SceneTree
## Run with a renderer (not --headless). Verifies actual opacity along each limb.
const Rig = preload("res://scripts/tentacle_attack.gd")
class LimbView extends Node2D:
	var rig: RefCounted
	func _draw() -> void:
		draw_mesh(rig.mesh, null)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var view := LimbView.new()
	view.rig = Rig.new()
	view.position = Vector2(1030, 360)
	viewport.add_child(view)
	var failures := 0
	for arm in range(Rig.ROOTS.size()):
		for pattern in range(3):
			var extended := pattern > 0
			view.rig.arm = arm
			view.rig.secondary_arm = (arm + 1) % Rig.ROOTS.size() if pattern == 2 else -1
			view.rig.secondary_target = Vector2(185, 450)
			view.rig.phase = "hold" if extended else "windup"
			view.rig.timer = 0.55
			view.rig.extension = 1.0 if extended else 0.0
			view.rig.locked_origin = view.position
			view.rig.target = Vector2(185, 360)
			view.rig.active_arms.assign([arm])
			view.rig.targets.assign([view.rig.target])
			if pattern == 2:
				view.rig.active_arms.append(view.rig.secondary_arm)
				view.rig.targets.append(view.rig.secondary_target)
			view.rig.rebuild()
			view.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var pixels := viewport.get_texture().get_image()
			var gaps := 0
			for path in view.rig.curves:
				for j in range(2, path.size() - 3):
					for k in range(5):
						var p: Vector2 = path[j].lerp(path[j + 1], k / 5.0) + view.position
						if pixels.get_pixel(int(p.x), int(p.y)).a < 0.95:
							gaps += 1
			if gaps > 0:
				failures += 1
				push_error("Arm %d, extended %s: %d transparent gaps" % [arm, extended, gaps])
			else:
				print("PASS: Arm %d, pattern %d: all rendered limbs are continuous" % [arm, pattern])
	viewport.queue_free()
	await process_frame
	print("Rendered continuity checks: %d failures" % failures)
	quit(1 if failures else 0)

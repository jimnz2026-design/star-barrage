extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	game.mobile_mode = true
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.start_game(false)
	game.hurt_hull(999)
	game.update_ad_buttons()
	check(not game.boss_tips_button.visible, "A wave defeat must not offer boss tips")

	var encountered := {}
	for world in range(1,game.WORLDS+1):
		for sector in ([1,5] if world==5 else [5]):
			game.set_world(world)
			game.start_game(false)
			game.stage = sector
			game.boss = game.spawn("boss",Vector2(1100,360))
			var species: String = game.boss.species
			encountered[species] = true
			var title: String = game.boss_name()
			game.hurt_hull(999)
			game._process(0)
			check(game.boss_tips_button.visible, "Missing tips button for "+title)
			game.boss_tips_button.pressed.emit()
			if game.tips_page == null:
				check(false,"Missing guide")
				quit(1)
				return
			var page = game.tips_page
			check(game.state=="boss_tips" and page.visible and page.heading.text==title and page.species==species, "Wrong page for "+title)
			check(not game.mobile_controls.launch.visible and not game.revive_button.visible, "Defeat actions behind the guide")
			check(not page.instructions[0].text.is_empty() and not page.instructions[1].text.is_empty() and not page.instructions[2].text.is_empty(), "Missing advice for "+title)
			var retry := InputEventKey.new()
			retry.pressed = true
			retry.physical_keycode = KEY_ENTER
			game._input(retry)
			check(game.state=="boss_tips", "Enter should not restart the fight")
			page.browse(1)
			check(page.species!=species, "Next boss should open another page")
			page.browse(-1)
			check(page.species==species, "Previous boss should return to the encounter")
			var credits: int = game.profile.credits
			game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			check(game.state=="lost" and not page.visible and game.mobile_controls.launch.visible and game.profile.credits==credits, "Back should restore the defeat screen")
	check(encountered.size()==game.BossTips.PAGES.size(), "Guide and campaign roster must match")
	game.queue_free()
	await process_frame
	print("Boss tips: %d bosses, %d failures" % [encountered.size(),failures])
	quit(1 if failures else 0)

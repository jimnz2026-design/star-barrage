extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("PASS: " + message)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	Input.action_press("right")
	for i in range(180):
		game._physics_process(1.0 / 60)
	Input.action_release("right")
	check(game.player.x == game.PLAYER_MAX_X, "Player can fly to the right edge of the screen but stays inside it")
	game.invincible = 0
	game.damage_player()
	game.damage_player()
	check(game.hull_hp == 80, "Damage invulnerability prevents consecutive hits")
	game.spawn("power", game.player)
	game.update_enemies(0)
	check(game.upgrade == game.T.DURATION.twin, "The pickup grants TWIN FIRE for a while")
	game.bullets.clear()
	Input.action_press("shoot")
	game.shot_timer = 0
	game._physics_process(1.0 / 60)
	Input.action_release("shoot")
	check(game.bullets.size() == 2 and game.shot_timer > game.profile.shot_interval(false) * 0.8, "TWIN FIRE: a second stream at the ship's own rate (sf69; OVERDRIVE fired 50% faster)")
	game.start_game()
	var target = game.spawn("scout", Vector2(500, 360))
	target.hp = 1
	game.fire(Vector2(400, 360), Vector2(1000, 0), true)
	game.update_bullets(0.2)
	check(not game.enemies.has(target) and game.score == 100, "Swept shot hits crossed enemy and awards score")
	game.start_game()
	game.invincible = 1000
	for i in range(3000):
		game._physics_process(1.0 / 60)
	check(game.boss_spawned and is_instance_valid(game.boss), "Full encounter schedule reaches boss")
	check(game.enemies.size() < 15 and game.bullets.size() < 60, "Offscreen cleanup bounds active objects")
	game.bullets.clear()
	game.boss.position = Vector2(1120, 370)
	game.boss.cooldown = 0
	game.update_enemies(0)
	check(game.bullets.size() == 3, "Boss first phase fires three-shot fan")
	game.bullets.clear()
	game.boss.hp = int(game.boss.max_hp * 0.4)
	game.boss.cooldown = 0
	game.update_enemies(0)
	check(game.bullets.size() == 5, "Boss second phase adds two cannon shots")
	game.bullets.clear()
	game.boss.super_count = 1  # (its super attack has run)
	game.boss.super_warn = 0.0  # (and no warning of the next: since sf104 that shields it too)
	game.boss.hp = 1
	game.fire(game.boss.position, Vector2.ZERO, true)
	game.update_bullets(0)
	check(game.state == "transition", "First boss death enters next-stage transition")
	game.start_game()
	for i in range(5):
		game.invincible = 0
		game.damage_player()
	check(game.state == "lost", "Five hits enter defeat state")
	game.start_game()
	check(game.hull_hp == 100 and game.score == 0 and game.enemies.is_empty() and not game.boss_spawned, "Restart clears encounter state")
	game.paused = true
	game._physics_process(1)
	check(game.elapsed == 0, "Pause freezes simulation")
	# --- The hull in HP (sf65): 20 per hull point; hits cost by what landed them.
	game.start_game()
	check(game.max_hull_hp() == 100 and game.hull_hp == 100 and game.hull_fraction() == 1.0, "The Kestrel's hull is 100 HP")
	# (sf107/sf108) Hull designs are looks only: every one is 100 HP.
	for hull in ["raptor", "seraph"]:
		game.profile.gear_owned.append(hull)
		game.profile.equip_gear(hull)
		game.start_game()
		check(game.max_hull_hp() == 100 and game.hull_hp == 100, "The %s hull is still 100 HP (looks only)" % hull)
	game.profile.equip_gear("standard")
	game.start_game()
	check(game.shot_hit({"spore": true}) == game.HIT_LIGHT and game.shot_hit({"snowball": true}) == game.HIT_NORMAL and game.shot_hit({"iceshard": true, "big": true}) == game.HIT_NORMAL and game.shot_hit({"spore": true, "hit": 30}) == 30, "Shots cost by their kind: an ordinary shot is light, a big one hits like an attack")
	game.invincible = 0
	game.damage_player(game.HIT_LIGHT)
	check(game.hull_hp == 90 and absf(game.invincible - game.GRACE_LIGHT) < 0.001, "A light hit costs 10, with a short grace (%.1f s)" % game.invincible)
	check(game.hull_lag > game.hull_fraction() and game.hull_flash > 0.0 and game.hull_last_hit == 10, "The hull bar keeps a trail of what the hit took, and flashes its cost")
	game.invincible = 0
	game.damage_player()
	check(game.hull_hp == 70 and absf(game.invincible - game.GRACE) < 0.001, "A normal hit costs 20, with the full grace")
	var sb = game.spawn("boss", Vector2(1120, 360))
	game.boss = sb
	sb.super_active = true
	game.invincible = 0
	game.damage_player(game.HIT_LIGHT)
	check(game.hull_hp == 45, "Anything that lands during a super attack costs 25")
	sb.super_active = false
	game.hull_hp = 90
	game.repair(game.HEAL_CAPSULE)
	check(game.hull_hp == 100, "Repairs never go past the max")
	game.hull_hp = 10
	game.invincible = 0
	game.damage_player(game.HIT_HEAVY)
	check(game.hull_hp == 0 and game.state == "lost", "Running out of hull ends the flight (never below 0)")
	print("Checks finished: %d failures" % failures)
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)


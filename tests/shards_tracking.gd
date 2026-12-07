extends SceneTree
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
	root.add_child(game)
	game.set_physics_process(false)
	game.start_game()
	var eel = game.spawn("jelly",Vector2(600,360))
	check(eel.hp == 5 and eel.motion != null,"Brood Jelly has a medium hull and its own animated rig")
	game.hurt_enemy(eel,3)
	check(game.enemies.has(eel),"Brood Jelly survives three base shots")
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(eel,2)
	game.force_drops = false
	check(game.shards.is_empty() and game.salvage == int(game.T.SHARDS_MEDIUM) and game.enemies.filter(func(x): return x.kind == "power").size() == 1,"Medium monster: %d shards to the tally, and a power-up when it drops one" % int(game.T.SHARDS_MEDIUM))
	var scout = game.spawn("scout",Vector2(600,360))
	game.hurt_enemy(scout,5)
	check(game.shards.is_empty() and game.salvage == int(game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL) and game.profile.credits == 0,"A kill adds its shards to the sector's salvage tally (nothing to chase, nothing banked yet)")
	check(game.gems.size() == 2 and int(game.gems[-1].value) == 1,"…and drops only an XP gem")
	game.start_game()
	check(game.profile.credits == 0 and game.run_credits == 0 and game.salvage == 0,"Restart clears the tally and the flight total")
	# Sector clear: the tally (with the boss's T.SHARDS_BOSS) is paid, +50% for no hull lost, +25% for a fast kill.
	for i in range(80): game.drop_shard(Vector2(900,360),20)
	check(game.salvage == 1600,"The tally is not capped")
	var boss = game.spawn("boss",Vector2(1120,360))
	boss.super_count = 1  # (its super attack has run)
	game.boss = boss
	game.boss_clock = 12.0
	game.hurt_enemy(boss,1000)
	var full: int = 1600 + int(game.T.SHARDS_BOSS)
	check(game.profile.credits == full + full / 2 + full / 4 and game.salvage == 0,"Sector clear pays the tally and the boss reward, +50%% no hit and +25%% fast kill (%d)" % game.profile.credits)
	check(game.tally.no_hit == full / 2 and game.tally.fast == full / 4,"…shown on the SECTOR CLEAR screen")
	game.next_stage()
	var paid: int = game.profile.credits
	game.drop_shard(Vector2(900,360),20)
	game.invincible = 0
	game.damage_player()
	var boss2 = game.spawn("boss",Vector2(1120,360))
	boss2.super_count = 1
	game.boss = boss2
	game.boss_clock = 50.0
	game.hurt_enemy(boss2,5000)
	# (sf107: no salvage scanner, so no +15% on top.)
	check(game.profile.credits == paid + 20 + int(game.T.SHARDS_BOSS),"Hit and slow: just the tally (%d)" % (game.profile.credits - paid))
	game.start_game()
	game.drop_shard(Vector2(900,360),20)
	var kept: int = game.profile.credits
	game.hull_hp = 20
	game.invincible = 0
	game.damage_player()
	check(game.state == "lost" and game.profile.credits == kept + 20,"Defeat still pays the tally (no bonuses)")
	var rig = load("res://scripts/tentacle_attack.gd").new()
	var origin := Vector2(1120,360)
	rig.special_attack(origin,Vector2(200,200),0.2)
	rig.step(0.9,origin,Vector2(400,300),true,true,0.2)
	check(rig.targets[0] == Vector2(400,300) and rig.special_locked[0],"First warning targets current ship position")
	rig.step(0.3,origin,Vector2(700,500),true,true,0.2)
	check(rig.targets[1] == Vector2(700,500),"Next whip reacquires moved ship")
	check(rig.targets[0] == Vector2(400,300),"Previous warning and strike remain aligned after movement")
	game.queue_free()
	quit(failures)

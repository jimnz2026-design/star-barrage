extends SceneTree
## BOSS TOWER (sf71, climb reworked sf74): floor after floor of bosses, every one in its sector-5
## form; they start weak (half HP, 60% hits) and climb to full strength on floor 10, then compound;
## the first round goes easiest first; a full repair between floors; clearing one gives a skill pick, shards and the best floor (never a
## campaign clear); the next floor brings another world's boss; a defeat restarts the tower; the
## campaign keeps its own world; the best floor is saved. (sf104) After a defeat, REMATCH flies the lost
## floor again from its start (same boss, same build, no supplies, best floor unchanged).
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func step(game, frames: int) -> void:
	for i in range(frames):
		game.invincible = 999
		game._physics_process(1.0 / 60)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(2)
	var campaign_world: int = game.world
	var cleared_before: Array = game.profile.cleared.duplicate()
	game.start_tower()
	check(game.tower and game.tower_floor == 1 and game.stage == game.TOWER_STAGE and game.TOWER_STAGE == 5, "The tower starts on floor 1, in sector 5")
	check(game.world == game.TOWER_FIRST_ROUND[0] and game.backdrop.world == game.world and game.backdrop.stage == 5, "Floor 1 is the easiest boss (W%d), with its weather" % game.world)
	check(game.backdrop.arena, "The tower is fought in the colosseum")
	check(game.build.pending == game.TOWER_START_PICKS, "Floor 1 starts with %d skill picks to choose" % game.TOWER_START_PICKS)
	game.build.pending = 0
	# (sf103) Every floor's boss arrives with the final boss's entrance: a 1.4 s build-up (it also
	# lets a 3D boss's view render a few frames first, sf75).
	check(game.intro_t == 0.0 and game.elapsed >= game.BOSS_TIME - game.FINAL_LEAD - 0.01, "Floor 1 opens with the entrance sequence")
	step(game, 100)
	check(game.boss_spawned and is_instance_valid(game.boss) and game.enemies.filter(func(e): return e.kind != "boss" and e.kind != "power").is_empty(), "The boss comes in after the build-up, with no waves before it")
	# The climb: half HP and 60% hits on floor 1, full sector-5 strength on floor 10, then compounding.
	check(absf(game.tower_hp_mult() - 0.5) < 0.001 and absf(game.tower_dmg_mult() - 0.6) < 0.001, "Floor 1: half HP, 60% hits")
	var hp_curve := []
	for f in range(1, 21):
		game.tower_floor = f
		hp_curve.append(game.tower_hp_mult())
	var rising := true
	for i in range(1, hp_curve.size()): if hp_curve[i] <= hp_curve[i - 1]: rising = false
	check(rising, "Every floor is tougher than the last")
	game.tower_floor = 5
	check(absf(game.tower_hp_mult() - 0.722) < 0.01 and absf(game.tower_dmg_mult() - 0.778) < 0.01, "Floor 5: HP ×%.2f, hits ×%.2f" % [game.tower_hp_mult(), game.tower_dmg_mult()])
	game.tower_floor = 10
	check(absf(game.tower_hp_mult() - 1.0) < 0.001 and absf(game.tower_dmg_mult() - 1.0) < 0.001, "Floor 10: full sector-5 strength")
	game.tower_floor = 20
	check(absf(game.tower_hp_mult() - pow(1.06, 10)) < 0.001 and absf(game.tower_dmg_mult() - pow(1.07, 10)) < 0.001, "Floor 20: HP ×%.2f, hits ×%.2f" % [game.tower_hp_mult(), game.tower_dmg_mult()])
	# Hits are scaled; a normal hit keeps its normal grace.
	game.tower_floor = 1
	game.invincible = 0.0
	game.stealth = 0.0
	game.build.shield_ready = false
	game.halo_timer = 99.0
	var hull0: int = game.hull_hp
	game.damage_player(game.HIT_NORMAL)
	var expect := int(round(game.HIT_NORMAL * 0.6))
	check(hull0 - game.hull_hp == expect and game.invincible == game.GRACE, "Floor 1: a normal hit costs %d HP instead of %d, with the normal grace" % [expect, game.HIT_NORMAL])
	game.tower_floor = 15
	game.invincible = 0.0
	hull0 = game.hull_hp
	game.damage_player(game.HIT_LIGHT)
	check(hull0 - game.hull_hp > game.HIT_LIGHT and game.invincible == game.GRACE_LIGHT, "Floor 15: a light hit costs more but keeps its light grace")
	game.tower_floor = 1
	game.hull_hp = game.max_hull_hp()
	# Clear floor 1.
	var world1: int = game.world
	var credits0: int = game.profile.credits
	var picks0: int = game.build.pending + game.build.picks_taken()
	var b = game.boss
	# (Past the 50% floor: the super attack must have run.)
	b.super_count = 1
	game.hurt_enemy(b, b.hp + 10)
	check(game.state == "transition", "Clearing a floor leads to the next one (state %s)" % game.state)
	check(game.build.pending + game.build.picks_taken() == picks0 + 1, "Clearing a floor gives a skill pick")
	check(game.profile.credits - credits0 >= game.TOWER_SHARDS, "…and shards (%d, with the floor's %d)" % [game.profile.credits - credits0, game.TOWER_SHARDS])
	check(game.profile.tower_best == 1, "…and the best floor (1)")
	check(game.profile.cleared == cleared_before, "A tower floor never counts as a campaign clear")
	check(game.tower_next == game.TOWER_FIRST_ROUND[1] and game.world == world1, "The next floor's boss is drawn at the clear (to warm it up then), the world changes later")
	# (sf75) A 3D boss's view is warmed up for the world asked for, not only this one.
	var V = load("res://scripts/view_3d.gd")
	V.spare.erase("mammoth")
	game.warm_boss_view(12)
	check(V.spare.has("mammoth") and is_instance_valid(V.spare["mammoth"]), "Rimetusk's view can be warmed ahead from another world")
	# The skill pick comes up between floors.
	step(game, 1)
	check(game.drafting, "The floor's skill pick comes up")
	var choice: String = game.draft.choices[0]
	game.draft.close()
	game.on_skill_picked(choice)
	game.hull_hp = 10
	game.transition = 0.01
	game.continue_sector()
	step(game, 2)
	check(game.state == "playing" and game.tower_floor == 2 and game.stage == 5 and game.world == game.TOWER_FIRST_ROUND[1], "Floor 2: the next-easiest boss (W%d after W%d), still sector 5" % [game.world, world1])
	check(game.hull_hp == 10 + game.tower_heal() and game.tower_heal() == int(round(game.max_hull_hp() * 0.4)), "Between floors the hull gets back 40%% of its maximum, not all of it (sf176: %d of %d)" % [game.hull_hp, game.max_hull_hp()])
	check(game.intro_t >= 0.0 and game.centre_title() == game.boss_name(), "Floor 2 opens with the entrance sequence (sf103)")
	step(game, 90)
	check(is_instance_valid(game.boss) and game.boss.max_hp > 0, "Floor 2's boss comes in after its build-up")
	# HP scaling, same boss on two floors.
	var w: int = game.world
	var hp2: int = game.boss.max_hp
	game.remove_enemy(game.boss)
	game.boss = null
	game.tower_floor = 1
	var fresh = game.spawn("boss", Vector2(1420, 360))
	var hp_floor1: int = fresh.max_hp
	game.remove_enemy(fresh)
	var ratio: float = lerpf(0.5, 1.0, 1.0 / 9.0) / 0.5
	check(hp2 > hp_floor1 and absf(float(hp2) / hp_floor1 - ratio) < 0.03, "W%d's boss: %d HP on floor 2 vs %d on floor 1" % [w, hp2, hp_floor1])
	game.tower_floor = 2
	# (sf181) One fixed tower: the first 18 floors meet every boss once, easiest first; then rounds of
	# all 18 again, the same for every climb, never the same boss twice in a row.
	var seen := {}
	for f in range(1, 19): seen[game.tower_boss(f)] = true
	check(seen.size() == 18 and game.tower_boss(1) == game.TOWER_FIRST_ROUND[0] and game.tower_boss(18) == game.TOWER_FIRST_ROUND[17], "The first round meets all eighteen bosses, easiest first")
	var back_to_back := false
	var same := true
	for f in range(1, 400):
		if game.tower_boss(f) == game.tower_boss(f + 1): back_to_back = true
		if game.tower_boss(f) != game.tower_boss(f): same = false
	var round2 := {}
	for f in range(19, 37): round2[game.tower_boss(f)] = true
	check(not back_to_back and same and round2.size() == 18, "…then rounds of all eighteen, fixed, never the same boss twice in a row")
	# (sf104) REMATCH: after a defeat, the floor that was lost again, from its start.
	game.start_tower()
	game.build.pending = 0
	game.drafting = false
	if game.draft != null: game.draft.close()
	game.state = "transition"
	game.next_stage()
	game.next_stage()
	var floor_n: int = game.tower_floor
	var floor_world: int = game.world
	var floor_levels: Dictionary = game.build.levels.duplicate()
	var floor_level: int = game.build.level
	var floor_missiles: int = game.missiles
	var floor_score: int = game.score
	var order_left: Array = game.tower_order.duplicate()
	game.profile.tower_best = 2
	game.profile.items = {"missile": 2, "laser": 1}
	step(game, 200)
	var first_species: String = game.boss.species if is_instance_valid(game.boss) else "?"
	game.missiles = 0
	game.score = floor_score + 5000
	game.build.levels["rapid"] = 1
	game.hull_hp = 0
	game.state = "lost"
	check(game.can_rematch(), "After a defeat on floor %d, a REMATCH is offered" % floor_n)
	game.play_again()
	check(game.tower and game.state == "playing" and game.tower_floor == floor_n and game.world == floor_world and game.stage == 5, "REMATCH: floor %d again, the same boss (W%d)" % [floor_n, floor_world])
	check(game.backdrop.arena and game.backdrop.world == floor_world and game.backdrop.stage == 5, "…over the same arena")
	# (sf139, Jim: "Remove all skills gained when player dies and decides to play again")
	check(game.build.levels.is_empty() and (not game.skills_enabled or game.build.pending == game.tower_start_picks(floor_n)), "…its skills gone: floor %d's %d starting picks instead (was %s)" % [floor_n, game.tower_start_picks(floor_n), floor_levels])
	game.build.pending = 0
	game.drafting = false
	if game.draft != null: game.draft.close()
	check(game.missiles == floor_missiles and game.score == floor_score, "…and its missiles (%d) and score as they were then" % floor_missiles)
	check(game.hull_hp == game.max_hull_hp(), "…on a full hull")
	check(game.profile.items == {"missile": 2, "laser": 1}, "A rematch packs no supplies (they stay in the hangar)")
	check(game.profile.tower_best == 2, "The best floor moves only on a clear")
	check(game.tower_draw() == game.tower_boss(floor_n + 1), "The bosses still to come are the same")
	check(game.intro_t >= 0.0 and game.elapsed == game.BOSS_TIME - game.FINAL_LEAD and not game.boss_spawned, "The boss makes its entrance again")
	step(game, 200)
	check(is_instance_valid(game.boss) and game.boss.species == first_species, "…and it is floor %d's boss (%s)" % [floor_n, first_species])
	game.hull_hp = 0
	game.state = "lost"
	game.play_again()
	check(game.tower_floor == floor_n and game.world == floor_world, "A second rematch is the same floor again")
	# A campaign launch drops the rematch.
	game.state = "lost"
	game.start_game()
	game.state = "lost"
	check(not game.can_rematch(), "A campaign run has no rematch")
	game.profile.items = {"missile": 0, "laser": 0}
	# Defeat: NEW TOWER (B, and the autopilot) restarts the tower.
	game.start_tower()
	game.state = "lost"
	game.tower_floor = 7
	game.relaunch()
	check(game.tower and game.tower_floor == game.profile.tower_best + 1 and game.state == "playing" and game.stage == 5, "(sf181) After a defeat, the tower climbs on from the next floor not yet cleared (%d)" % game.tower_floor)
	# The campaign keeps its own world.
	game.state = "lost"
	game.start_game()
	check(not game.tower and game.world == campaign_world and game.stage == 1, "A campaign launch leaves the tower and flies W%d again" % campaign_world)
	check(not game.backdrop.arena and game.backdrop.world == campaign_world, "…over its own world's scenery")
	game.stage = 2
	check(not game.boss_sector(), "The campaign's barrage sectors are back")
	# --- (sf181, Jim: a tower GUI showing the bosses defeated, with CONTINUE or a re-fight) ---------
	game.state = "lost"
	game.profile.tower_best = 4
	game.start_tower()
	check(game.tower and game.tower_floor == 5 and game.world == game.tower_boss(5) and not game.tower_refight, "CONTINUE climbs on from floor 5 (best 4), its boss W%d" % game.world)
	check(not game.skills_enabled or game.build.pending == game.TOWER_START_PICKS + 4, "…with the picks a climb to floor 5 would have (%d)" % game.build.pending)
	game.build.pending = 0
	game.drafting = false
	if game.draft != null: game.draft.close()
	game.state = "lost"
	game.start_tower(2, true)
	check(game.tower and game.tower_refight and game.tower_floor == 2 and game.world == game.tower_boss(2), "FIGHT AGAIN: floor 2's boss (W%d), a re-fight" % game.world)
	var rc0: int = game.run_credits
	game.bank_shards(100)
	check(game.run_credits - rc0 == 50, "…its shards are halved (%d of 100)" % (game.run_credits - rc0))
	game.build.pending = 0
	game.drafting = false
	if game.draft != null: game.draft.close()
	step(game, 100)
	var rb = game.boss
	check(is_instance_valid(rb) and rb.kind == "boss", "…its boss comes in")
	rb.super_count = 1
	var picks_before: int = game.build.pending + game.build.picks_taken()
	game.hurt_enemy(rb, rb.hp + 10)
	check(game.state == "won" and game.profile.tower_best == 4 and game.build.pending + game.build.picks_taken() == picks_before, "A re-fight ends with its one boss: no next floor, no pick, the best floor unchanged")
	check(game.again_label() == "BOSS TOWER", "…its end screen's button is BOSS TOWER")
	game.play_again()
	await process_frame
	check(game.state == "title" and game.dashboard_node.page == "tower" and game.dashboard_node.tower_sel == 5, "…which opens the tower page, on the next floor")
	game.state = "lost"
	game.start_tower(9, true)
	check(game.tower_floor == 9 and not game.tower_refight, "A floor not yet cleared is never a re-fight")
	game.state = "lost"
	game.go_home()
	var d = game.dashboard_node
	d.navigate("tower")
	var named := {}
	for c in d.controls: named[String(c.get_meta("label", c.text))] = c
	var tv = d.tower_view
	check(named.has("CONTINUE  ·  FLOOR 5") and not named.has("FIGHT AGAIN  ·  FLOOR 5") and tv != null and tv.visible and tv.clip_contents, "The tower page: its floors in a clipped view, CONTINUE · FLOOR 5 (%s)" % str(named.keys()))
	# (sf184, Jim: "make boss tower scrollable instead") Drag, wheel and tap.
	var vy := func(f): return d.TowerBoard.floor_y(f, tv.scroll) + d.TowerBoard.FLOOR_H * 0.5
	check(tv.floor_at(vy.call(5)) == 5 and tv.floor_at(vy.call(6)) == 6, "Floors 5 and 6 are in view (next floor and the one above)")
	var press := func(y: float, down: bool):
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = Vector2(200, y)
		tv._gui_input(e)
	var move := func(y: float):
		var e := InputEventMouseMotion.new()
		e.position = Vector2(200, y)
		tv._gui_input(e)
	var s0: float = tv.scroll
	press.call(300.0, true)
	move.call(260.0)
	move.call(200.0)
	press.call(200.0, false)
	check(tv.scroll < s0 and d.tower_sel == 5, "Dragging up scrolls down the tower, and picks nothing (%.0f → %.0f)" % [s0, tv.scroll])
	tv.set_scroll(-500.0)
	check(tv.scroll == 0.0, "…no further than floor 1")
	tv.set_scroll(9999.0)
	check(tv.scroll == d.TowerBoard.max_scroll(4) and tv.floor_at(5.0) == 7, "…nor past two floors above the next one (floor 7 at the top)")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	var s1: float = tv.scroll
	tv._gui_input(wheel)
	check(tv.scroll < s1, "The mouse wheel scrolls it too")
	tv.set_scroll(0.0)
	press.call(vy.call(3), true)
	press.call(vy.call(3) + 4.0, false)
	named = {}
	for c in d.controls: named[String(c.get_meta("label", c.text))] = c
	check(d.tower_sel == 3 and named.has("FIGHT AGAIN  ·  FLOOR 3"), "A tap on a cleared floor picks it: FIGHT AGAIN · FLOOR 3")
	named = {}
	for c in d.controls: named[String(c.get_meta("label", c.text))] = c
	named["FIGHT AGAIN  ·  FLOOR 3"].pressed.emit()
	check(game.state == "playing" and game.tower_refight and game.tower_floor == 3, "FIGHT AGAIN flies floor 3 again")
	game.state = "lost"
	game.go_home()
	d.navigate("home")
	for c in d.controls: if c.text == "CHALLENGES": c.pressed.emit()
	for c in d.controls: if c.text == "BOSS TOWER": c.pressed.emit()
	check(d.page == "tower", "Boss Tower opens from Challenges")
	d.navigate("home")
	# The best floor is saved.
	var P = load("res://scripts/progression.gd")
	var pilot = P.new()
	pilot.path = "user://test_tower_pilot.cfg"
	pilot.tower_best = 14
	pilot.save_profile()
	var again = P.new()
	again.path = pilot.path
	again.load_profile()
	check(again.tower_best == 14, "The best floor is saved with the pilot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pilot.path))
	game.queue_free()
	await process_frame
	quit(failures)

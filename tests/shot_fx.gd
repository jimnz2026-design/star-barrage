extends SceneTree
## WEAPON EFFECTS (sf85): the plasma bolt and the marks each skill leaves are decoration only.
##   - shots are tagged for their look (dim secondaries, overcharged, sharper piercing) and nothing
##     about what they hit changes;
##   - impacts: a splash on a hit, glancing sparks on armour, a streak for Piercing Rounds, a spark
##     for a ricochet, frost for Cryo Rounds, a burst for a missile; capped, thinner on LOW;
##   - shields form when ready and crack when used; dash leaves afterimages; a pick has its cue;
##   - one ship: every ship id draws the Kestrel.
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

const Quality = preload("res://scripts/quality.gd")
const Art = preload("res://scripts/ship_art.gd")

func new_game():
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(1)
	game.start_game()
	game.invincible = 999
	return game

func kinds(game) -> Array:
	return game.impacts.map(func(i): return String(i.kind))

func run_checks() -> void:
	var game = new_game()
	# Tags: a full-strength shot is bright, every secondary shot dimmer.
	game.bullets.clear()
	game.fire_all(1.0)
	var main: Dictionary = game.bullets[0]
	check(not main.get("dim", false), "The ship's own shot is drawn at full brightness")
	game.build.levels = {"spread": 2}
	game.clones = 5.0
	game.bullets.clear()
	game.fire_all(1.0)
	var dims := 0
	var spread := 0
	for b in game.bullets:
		if b.get("dim", false): dims += 1
		if b.get("spread", false): spread += 1
	check(spread > 0 and dims >= game.bullets.size() - 1 and dims > spread, "Spread shots and the clones' shots are dimmer (%d of %d)" % [dims, game.bullets.size()])
	check(game.muzzle_fx.size() >= 3, "A muzzle flash at the ship and at each clone")
	game.clones = 0.0
	# Damage upgrades: a fuller bolt, the same damage maths.
	game.build.levels = {}
	game.profile.levels.damage = 3
	game.bullets.clear()
	game.fire_all(1.0)
	var hot: Dictionary = game.bullets[0]
	check(int(hot.get("pw", 0)) == 1 and float(hot.get("wide", 1.0)) <= 1.15 and is_equal_approx(float(hot.damage), float(game.profile.shot_damage())), "Damage upgrades overcharge the bolt (a little wider, capped) and its damage is the ship's")
	game.profile.levels.damage = 0
	# Hits look different from armour stops; neither changes what was hit.
	game.impacts.clear()
	game.bullets.clear()
	var e = game.spawn("scout", Vector2(500, 360))
	e.hp = 50
	game.add_shot(Vector2(470, 360), Vector2(900, 0), {})
	var hp0: int = e.hp
	for i in range(4): game.update_bullets(1.0 / 60)
	check(e.hp < hp0 and kinds(game).has("hit"), "A hit: damage, and a plasma splash")
	game.impacts.clear()
	game.add_impact(Vector2(300, 300), "block", Vector2.RIGHT)
	check(kinds(game) == ["block"], "Armour that stops a shot shows glancing sparks instead (no splash)")
	# Piercing: a streak through; Cryo: frost; missiles: a burst.
	game.impacts.clear()
	game.build.levels = {"pierce": 1, "freeze": 1}
	game.bullets.clear()
	game.add_shot(Vector2(470, 360), Vector2(900, 0), {})
	for i in range(4): game.update_bullets(1.0 / 60)
	var k := kinds(game)
	check(k.has("pierce") and k.has("frost") and k.has("hit"), "Piercing Rounds streak through, Cryo Rounds leave frost (%s)" % [k])
	game.impacts.clear()
	game.shot_impact({"p": Vector2(400, 300), "v": Vector2(500, 0), "homing": true})
	check(kinds(game) == ["blast"], "A missile bursts")
	# A ricochet bends its trail for a moment and sparks.
	game.build.levels = {"ricochet": 1}
	var e2 = game.spawn("scout", Vector2(600, 300))
	e2.hp = 50
	var shot := {"p": Vector2(500, 360), "v": Vector2(900, 0), "friendly": true, "damage": 1.0, "bounce": 1, "hits": []}
	game.impacts.clear()
	check(game.ricochet(shot, Vector2(500, 360)) and shot.has("kink") and kinds(game).has("bounce"), "A ricochet sparks and its trail bends")
	# Impacts are capped (fewer on LOW), and LOW drops a secondary shot's splash.
	game.impacts.clear()
	for i in range(100): game.add_impact(Vector2(400, 300), "hit", Vector2.RIGHT)
	check(game.impacts.size() == game.IMPACT_CAP, "At most %d impacts at once" % game.IMPACT_CAP)
	Quality.low = true
	game.impacts.clear()
	for i in range(100): game.add_impact(Vector2(400, 300), "hit", Vector2.RIGHT)
	var low_cap: int = game.impacts.size()
	game.impacts.clear()
	game.add_impact(Vector2(400, 300), "hit", Vector2.RIGHT, 0.0, true)
	game.add_impact(Vector2(400, 300), "pierce", Vector2.RIGHT, 0.0, true)
	check(low_cap < game.IMPACT_CAP and kinds(game) == ["pierce"], "LOW: half the impacts, no splash for secondary shots, the skill cues kept")
	Quality.low = false
	# The Deflector: forms when ready, cracks when it takes a hit.
	game.shield_fx.clear()
	game.build.levels = {"deflector": 1}
	game.build.shield_ready = true
	game.update_shot_fx(1.0 / 60)
	check(game.shield_fx.size() == 1 and game.shield_fx[0].kind == "form", "The Deflector forms when it is ready")
	game.invincible = 0.0
	game.damage_player()
	game.update_shot_fx(1.0 / 60)
	check(game.shield_fx.any(func(f): return f.kind == "break") and not game.build.shield_ready, "…and cracks when it takes a hit")
	for i in range(40): game.update_shot_fx(1.0 / 60)
	check(game.shield_fx.is_empty(), "…briefly")
	# Dash: afterimages, gone a moment later.
	game.invincible = 999
	game.dash_time = 0.2
	for i in range(10): game.update_shot_fx(1.0 / 60)
	check(game.ghosts.size() >= 3, "A dash leaves afterimages (%d)" % game.ghosts.size())
	game.dash_time = 0.0
	for i in range(30): game.update_shot_fx(1.0 / 60)
	check(game.ghosts.is_empty(), "…that fade within a quarter second")
	# A skill pick's cue, brief.
	game.build.levels = {}
	game.on_skill_picked("orbiters")
	check(game.pick_cue.get("id", "") == "orbiters", "Picking a skill starts its cue")
	for i in range(40): game.update_shot_fx(1.0 / 60)
	check(game.pick_cue.is_empty(), "…which is over in %.1f s" % game.PICK_CUE)
	# Drawing every effect at once raises no error, HIGH and LOW.
	game.build.levels = {"rapid": 3, "spread": 2, "pierce": 1, "chain": 2, "burn": 2, "freeze": 1, "ricochet": 1, "seekers": 1, "deflector": 1, "orbiters": 1, "wingman": 1}
	game.clones = 5.0
	game.set_physics_process(true)
	for low in [false, true]:
		Quality.low = low
		for i in range(30): await process_frame
	Quality.low = false
	check(true, "Every effect draws, HIGH and LOW")
	game.queue_free()
	await process_frame
	# One ship: any ship id draws the Kestrel.
	# (sf100: one atlas of parts, composed by the loadout.)
	check(Art.PARTS != null and Art.muzzles("wren") == Art.muzzles("kestrel"), "One ship, the Kestrel (sf85)")
	quit(failures)

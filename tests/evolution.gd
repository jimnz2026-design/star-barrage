extends SceneTree
## Every world: sectors ramp up (swarms, fire rate, toughness), regular monsters drift slower,
## and every boss evolves sector by sector into a sector-5 final form with a signature attack.
var failures := 0
const Evolution = preload("res://scripts/evolution.gd")
const BossArt = preload("res://scripts/boss_art.gd")
const BloatRig = preload("res://scripts/bloat_rig.gd")
const OrreryRig = preload("res://scripts/orrery_rig.gd")
const HarvesterRig = preload("res://scripts/harvester_rig.gd")
const MirrorRig = preload("res://scripts/mirror_rig.gd")
const GolemRig = preload("res://scripts/golem_rig.gd")
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func step(game, seconds: float) -> void:
	for i in range(int(seconds*60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
func fresh(game, world: int, stage: int) -> void:
	for e in game.enemies.duplicate(): game.remove_enemy(e)
	game.bullets.clear()
	game.set_world(world)
	game.start_game()
	game.stage = stage
	game.player = Vector2(260, 330)
	game.stealth = 0.0
## Spawns the boss and records the phases it goes through in `seconds`.
func phases(game, world: int, stage: int, seconds: float) -> Array:
	fresh(game, world, stage)
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1420, 360))
	var seen := []
	for i in range(int(seconds*60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		var rig = null
		for key in ["mirror", "golem", "harvester", "orrery", "chrysalis", "bloat"]:
			if game.boss.get(key) != null: rig = game.boss.get(key)
		var ph: String = rig.phase if rig != null else game.boss.tentacles.phase
		if game.boss.nova_tell > 0.0: ph = "nova"
		if not seen.has(ph): seen.append(ph)
	return seen
func unlocked(list: Array, stage: int) -> int:
	return list.filter(func(g): return int(g[4]) <= stage).size()

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	# --- monsters and sectors -------------------------------------------------------------------
	fresh(game, 1, 1)
	var scout = game.spawn("scout", Vector2(1000, 300))
	var x0: float = scout.position.x
	for i in range(60): game.update_enemies(1.0/60)
	check(absf((x0 - scout.position.x) - 190.0 * game.DRIFT) < 3.0, "Regular monsters drift about 30 percent slower (a scout: %d px/s)" % int(x0 - scout.position.x))
	fresh(game, 3, 1)
	var moth = game.spawn("moth", Vector2(1000, 300))
	x0 = moth.position.x
	for i in range(60): game.update_enemies(1.0/60)
	check(x0 - moth.position.x < 160.0, "…in every world (a World 3 moth)")
	check(game.swarm_size() == 3, "Sector 1 swarms have 3 members")
	game.stage = 5
	check(game.swarm_size() == 7, "Sector 5 swarms have 7")
	var shapes1 := []
	var shapes5 := []
	for w in range(0, 24):
		game.stage = 1
		if not shapes1.has(game.swarm_shape(w)): shapes1.append(game.swarm_shape(w))
		game.stage = 5
		if not shapes5.has(game.swarm_shape(w)): shapes5.append(game.swarm_shape(w))
	check(shapes1.size() == 2 and shapes5.size() == 6, "Swarm formations unlock sector by sector (2 in sector 1, all 6 by sector 5)")
	var ok_points := true
	for shape in game.SWARM_SHAPES:
		for p in game.swarm_points(shape, 8, 360.0):
			if p.x < 1290.0 or p.y < 150.0 or p.y > 600.0: ok_points = false
	check(ok_points, "Every formation starts off screen, inside the playfield band")
	# Swarm cadence: more swarms in later sectors.
	var counted := []
	for st in [1, 5]:
		fresh(game, 1, st)
		game.surge_done = true  # (sf93: the ordinary waves, without the surge)
		var swarms := 0
		for i in range(int(40*60)):
			game.elapsed += 1.0/60
			var before: int = game.enemies.size()
			game.update_level(1.0/60)
			if game.enemies.size() - before >= 3: swarms += 1
			for e in game.enemies.duplicate():
				if e.kind != "boss": game.remove_enemy(e)
		counted.append(swarms)
	check(counted[0] >= 4 and counted[1] >= 2 * counted[0] - 1, "Swarms come more often each sector (%d in 40 s of sector 1, %d in sector 5)" % counted)
	game.stage = 1
	check(is_equal_approx(game.heat(), 1.0), "Monsters fire at the base rate in sector 1")
	game.stage = 5
	check(is_equal_approx(game.heat(), 1.2), "…and 20 percent faster by sector 5")
	# --- evolution ----------------------------------------------------------------------------
	var lists := {"Warden": BossArt.GROWTHS, "Bloatmaw": BloatRig.HEAD_GROWTHS, "Orrery": OrreryRig.CRYSTALS, "Harvester": HarvesterRig.HULL_GROWTHS, "Mirror Swarm": MirrorRig.CROWN, "Golem": GolemRig.TORSO_GROWTHS}
	for boss_name in lists:
		var list: Array = lists[boss_name]
		var counts := []
		for s in range(1, 6): counts.append(unlocked(list, s))
		check(counts[0] == 0 and counts[1] > 0 and counts[1] < counts[2] and counts[2] < counts[3] and counts[3] < counts[4], "%s grows more every sector %s" % [boss_name, str(counts)])
	check(is_equal_approx(Evolution.level(1), 0.0) and is_equal_approx(Evolution.level(5), 1.0), "Evolution level runs from 0 (sector 1) to 1 (sector 5)")
	check(Evolution.sprout(-1.0) == 0.0 and Evolution.sprout(Evolution.SPROUT_TIME) == 1.0, "Final-form growths burst out over %.1f s" % Evolution.SPROUT_TIME)
	var names := []
	for w in range(1, 10):
		fresh(game, w, 5)
		names.append(game.boss_name())
	# (sf99: the Silk Deep's sector 5 is the Veilwing's, named before it comes in.)
	check(names == ["ELDER WARDEN", "ABYSSAL BLOATMAW", "GRAND ORRERY", "HARVESTER TITAN", "VEILWING", "MIRROR OVERMIND", "MAGMA TITAN", "ABSOLUTE ZERO", "DEEP SOVEREIGN"], "Sector 5 bosses carry final-form names %s" % str(names))
	fresh(game, 1, 4)
	check(game.boss_name() == "WARDEN", "…earlier sectors keep the plain name")
	# The final form bursts out once the boss has arrived, harmlessly.
	fresh(game, 7, 5)
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1420, 360))
	check(game.boss.stage == 5 and game.boss.evolve_age < 0.0, "The final form waits for the entrance")
	var lives: int = game.hull_hp
	game.player = Vector2(700, 360)
	for i in range(int(6*60)):
		game.invincible = 0.0
		game.update_enemies(1.0/60)
		if game.boss.evolve_age >= 0.0: break
	check(game.boss.golem.active() and game.boss.evolve_age >= 0.0, "…and bursts out as soon as the boss is ready")
	check(game.hull_hp == lives, "The entrance and the burst do no damage")
	fresh(game, 7, 4)
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1420, 360))
	step(game, 6.0)
	check(game.boss.evolve_age < 0.0, "Only sector 5 has the final-form burst")
	# --- signature attacks --------------------------------------------------------------------
	var warden5 := phases(game, 1, 5, 16.0)
	check(warden5.has("nova"), "Elder Warden: spine nova (its spikes glow, then shoot off)")
	check(not phases(game, 1, 4, 16.0).has("nova"), "…only in sector 5")
	fresh(game, 1, 5)
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1420, 360))
	step(game, 6.0)
	game.boss.nova_wait = 0.0
	for i in range(int(14*60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if game.boss.nova_tell > 0.0: break
	check(game.boss.nova_tell > 0.0, "…with a tell before it fires")
	game.bullets.clear()
	for i in range(int(1.2*60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
	var spines: Array = game.bullets.filter(func(b): return b.get("spine", false) and b.v.x < 0.0)
	check(spines.size() >= 11, "…a fan of %d spines" % spines.size())
	check(spines.all(func(b): return b.get("thorn", false)), "…black hairy thorns like its tentacles'")
	check(game.boss.regrow < 0.2, "…and the spikes regrow afterwards")
	check(phases(game, 3, 5, 26.0).has("eclipse"), "Grand Orrery: the eclipse")
	check(not phases(game, 3, 4, 20.0).has("crown"), "…only in sector 5")
	check(phases(game, 4, 5, 16.0).has("salvo_tell"), "Harvester Titan: missile salvo")
	check(not phases(game, 4, 4, 30.0).has("salvo_tell"), "…only in sector 5")
	check(phases(game, 6, 5, 14.0).has("ring_tell"), "Mirror Overmind: ring nova")
	check(not phases(game, 6, 4, 30.0).has("ring_tell"), "…only in sector 5")
	check(phases(game, 7, 5, 14.0).has("erupt_tell"), "Magma Titan: eruption")
	check(not phases(game, 7, 4, 30.0).has("erupt_tell"), "…only in sector 5")
	# Salvo seekers only steer for a moment.
	fresh(game, 4, 5)
	game.bullets.clear()
	game.bullets.append({"p": Vector2(800, 300), "v": Vector2(-100, -170), "friendly": false, "damage": 1, "dart": true, "age": 0.0, "home": 1.8})
	for i in range(int(2*60)): game.update_bullets(1.0/60)
	var v1: Vector2 = game.bullets[0].v if game.bullets.size() > 0 else Vector2.ZERO
	game.player = Vector2(260, 600)
	for i in range(30): game.update_bullets(1.0/60)
	var v2: Vector2 = game.bullets[0].v if game.bullets.size() > 0 else Vector2.ONE
	check(game.bullets.size() > 0 and v1.is_equal_approx(v2), "Salvo seekers stop homing after 1.8 s")
	# Eruption marks and fountains.
	fresh(game, 7, 5)
	game.boss_spawned = true
	game.boss = game.spawn("boss", Vector2(1420, 360))
	var marked := 0
	var lava := 0
	for i in range(int(14*60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if game.boss.golem.phase == "erupt_tell": marked = maxi(marked, game.boss.golem.marks.size())
		if game.boss.golem.phase == "erupt":
			lava = maxi(lava, game.bullets.filter(func(b): return b.get("lava", false)).size())
		game.update_bullets(1.0/60)
	check(marked == 3, "The eruption marks three spots first")
	check(lava >= 12, "…then lava fountains out of them (%d drops)" % lava)
	print("Evolution checks finished: %d failures" % failures)
	quit(failures)

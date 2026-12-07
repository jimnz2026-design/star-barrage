extends SceneTree
## World 5 (The Silk Deep): its creatures, the Chrysalis of sectors 1–4 (drop entrance, lash,
## spores, shard ring, its open core) and the Veilwing of sector 5 (eyes in
## the dark, bigger, its weak point on its forewing, gust, scales, flare, poison, dive).
var failures := 0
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
func shoot_core(game, boss) -> bool:
	var hp: int = boss.hp
	game.bullets.clear()
	var core: Vector2 = boss.eye_position()
	game.fire(core - Vector2(30, 0), Vector2(900, 0), true)
	game.update_bullets(1.0/60)
	game.update_bullets(1.0/60)
	return boss.hp < hp

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(4)
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	game.state = "title"
	game._input(right)
	check(game.world == 5 and game.backdrop.world == 5, "World select reaches World 5, The Silk Deep")
	game._input(right)
	check(game.world == 6, "…and on to World 6")
	game.set_world(5)
	game.start_game()
	check(game.monster("scout") == "grub" and game.monster("jelly") == "weaver" and game.monster("sentry") == "sporepod", "Silk Deep roles: Silk Grub, Weaver, Spore Pod")
	check(game.stage_name(1) == "WEB GATE" and game.stage_name(5) == "THE VEIL", "Silk Deep sectors are named")
	# Creatures.
	var grub = game.spawn("grub", Vector2(900, 300))
	var ys: Array = []
	for i in range(90):
		game.update_enemies(1.0/60)
		ys.append(grub.position.y)
	check(grub.position.x < 900 and ys.max() - ys.min() > 30.0, "Silk Grub wriggles forward in a wave")
	game.bullets.clear()
	game.player = Vector2(300, 500)
	var weaver = game.spawn("weaver", Vector2(1000, 200))
	weaver.cooldown = 0.0
	for i in range(90): game.update_enemies(1.0/60)
	var webs: Array = game.bullets.filter(func(b): return b.get("web", false))
	check(weaver.position.y > 250.0 and webs.size() == 1, "Weaver rides its silk down toward the ship and spits a web")
	game.bullets.clear()
	var pod = game.spawn("sporepod", Vector2(1000, 300))
	pod.cooldown = 0.0
	var gaped := 0.0
	for i in range(60):
		game.update_enemies(1.0/60)
		gaped = maxf(gaped, pod.gape)
	var spores: Array = game.bullets.filter(func(b): return b.get("spore", false))
	check(gaped > 0.8 and spores.size() == 5, "Spore Pod splits open and puffs five spores")
	game.start_game()
	game.force_drops = true  # (a drop on every medium kill: the 25% roll is tested in drops.gd)
	game.hurt_enemy(game.spawn("weaver", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("sporepod", Vector2(600, 300)), 99)
	game.hurt_enemy(game.spawn("grub", Vector2(600, 200)), 99)
	var powers: Array = game.enemies.filter(func(x): return x.kind == "power")
	check(powers.size() == 2 and game.shards.is_empty() and game.salvage == 2 * game.T.SHARDS_MEDIUM + game.T.SHARDS_SMALL, "Weaver and Spore Pod drop power-ups; the grub adds shards to the salvage tally")
	# --- The Chrysalis.
	game.start_game()
	game.stage = 1
	game.player = Vector2(260, 330)
	var boss = game.spawn("boss", Vector2(1420, 360))
	boss.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = boss
	game.boss_spawned = true
	var rig = boss.chrysalis
	check(boss.species == "chrysalis" and boss.max_hp == int(100 * game.BOSS_HP_MULT[0] * game.WORLD_BOSS_HP[4]) and game.boss_name() == "CHRYSALIS", "Sector 1 boss is the Chrysalis (100 HP)")
	game.update_enemies(1.0/60)
	var top0: float = (boss.position + rig.point(rig.ANCHOR)).y
	check(rig.phase == "enter" and top0 < 0.0, "Entrance: it starts above the screen")
	step(game, 1.0)
	var top1: float = (boss.position + rig.point(rig.ANCHOR)).y
	check(top1 > top0 + 150.0 and rig.eye < 0.1, "Entrance: it drops from the roof with its eye still shut")
	game.invincible = 0
	var hull: int = game.hull_hp
	game.player = boss.position + rig.point(Vector2(90, 170))
	game.update_enemies(1.0/60)
	check(game.hull_hp == hull and not rig.body_hit(game.player - boss.position, 12.0), "Entrance: touching it does no damage")
	game.player = Vector2(260, 330)
	var snapped := false
	var writhed := false
	var flashed := false
	for i in range(int((rig.ENTER_TIME - 1.0) * 60) + 4):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.events.has("snap"): snapped = true
		if rig.writhe > 0.5: writhed = true
		if rig.eye_flash > 0.5: flashed = true
	check(snapped and writhed, "Entrance: the strands snap taut, it bounces and writhes")
	check(flashed and rig.phase == "idle" and rig.eye > 0.99 and absf(rig.drop) < 0.01, "Entrance: its eye flashes open in the final pose")
	# Its wing case stands open all fight: the core can be shot at once.
	game.core_pressure = false
	rig.timer = -9.0
	for i in range(30): game.update_enemies(1.0/60)
	check(shoot_core(game, boss), "Its case stands open: the core takes damage from the start")
	var order: Array = []
	for i in range(3): order.append(rig.next_attack())
	check(order == ["web", "bloom", "spores"], "Sectors 1–2: web nets, the bloom and spores in turn")
	# Web nets along a marked lane.
	game.bullets.clear()
	game.player = Vector2(260, 420)
	rig.attack_index = 0
	rig.timer = 0.0
	var lane_seen := false
	var gathered := false
	var reached := INF
	var off_lane := 0.0
	var net_size := 0.0
	for i in range(170):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if rig.phase == "web_tell" and rig.danger_lanes().size() > 0: lane_seen = true
		if rig.spin > 0.9: gathered = true
		for b in game.bullets:
			if b.get("webnet", false):
				reached = minf(reached, b.p.x)
				net_size = maxf(net_size, b.extra)
				if b.p.x < 700.0: off_lane = maxf(off_lane, absf(b.p.y - 420.0))
	check(lane_seen and gathered, "Web: silk gathers at its spinneret while a lane is marked")
	check(reached < 360.0 and off_lane < 10.0 and net_size > 40.0, "Web: the net swings into the lane, spreads wide and flies across the screen")
	game.bullets.clear()
	game.invincible = 0
	hull = game.hull_hp
	game.player = Vector2(400, 300)
	rig.start_web(game.player - boss.position)
	for i in range(160):
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
	check(game.hull_hp < hull, "The web net hits a ship left in the lane")
	game.invincible = 999
	rig.begin("web", 0.0)
	rig.lanes = [{"y": 0.0}]
	# After attacking, the wing case swings open and the core can be shot.
	var opened := false
	for i in range(120):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.exposed():
			opened = true
			break
	check(opened and shoot_core(game, boss), "After its attack the case is still open and the core takes damage")
	step(game, 3.0)
	check(rig.exposed(), "…and it stays open")
	# Spores.
	game.bullets.clear()
	rig.phase = "idle"
	rig.attack_index = 2
	rig.timer = 0.0
	for i in range(80):
		game.invincible = 999
		game.update_enemies(1.0/60)
	spores = game.bullets.filter(func(b): return b.get("spore", false))
	check(spores.size() == rig.spore_count() * 2, "Spore volley: %d spores through the cracked case" % (rig.spore_count() * 2))
	# The bloom: the case splits wide and stays open for the whole attack while the core sprays a
	# sweeping stream of spores.
	game.bullets.clear()
	rig.phase = "idle"
	rig.attack_index = rig.ORDER_BLOOM_INDEX
	rig.timer = 0.0
	var bloom_open := 0
	var bloom_frames := 0
	var bloom_hit := false
	var bloom_ys: Array = []
	var bloom_lanes := 0
	var lane_on_core := false
	for i in range(int((rig.BLOOM_TELL + rig.BLOOM_TIME + 1.0) * 60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if rig.events.has("lane"):
			bloom_lanes += 1
			var lane: Dictionary = game.core_lanes[-1]
			lane_on_core = absf(float(lane.y) - (boss.position + rig.weak_point()).y) < 2.0
		if rig.phase == "bloom":
			bloom_frames += 1
			if rig.exposed(): bloom_open += 1
			if not bloom_hit and rig.exposed() and rig.timer > 1.0:
				var saved: Array = game.bullets.duplicate()
				bloom_hit = shoot_core(game, boss)
				game.bullets = saved
		for b in game.bullets:
			if b.get("spore", false) and b.p.distance_to(boss.position + rig.weak_point()) < 60.0: bloom_ys.append(b.v.normalized().y)
	var bloom_spores: Array = game.bullets.filter(func(b): return b.get("spore", false))
	check(bloom_frames > 0 and bloom_open > bloom_frames * 0.85, "Bloom: the core stays exposed for the whole attack (%d%%)" % int(100.0 * bloom_open / maxf(1, bloom_frames)))
	check(bloom_hit, "Bloom: the open core takes damage mid-attack")
	check(bloom_lanes >= 2 and lane_on_core, "Bloom: %d times it marks the line out from its open core, then blasts along it" % bloom_lanes)
	# A core lane: sitting on the line gets blasted after the warning; beside it is safe.
	for on_line in [true, false]:
		game.core_lanes.clear()
		game.invincible = 0
		game.player = Vector2(300, 400.0 if on_line else 470.0)
		var before: int = game.hull_hp
		game.mark_core_lane(Vector2(900, 400))
		var hurt_in_warning := false
		for i in range(int((game.LANE_TELL + game.LANE_FIRE) * 60) + 2):
			game.update_bullets(1.0/60)
			if game.core_lanes.size() > 0 and float(game.core_lanes[0].age) < game.LANE_TELL and game.hull_hp < before: hurt_in_warning = true
		check((game.hull_hp < before) == on_line and not hurt_in_warning and game.core_lanes.is_empty(), "Core lane " + ("blasts a ship left on the line after its warning" if on_line else "misses a ship that moved off the line"))
	game.invincible = 999
	check(bloom_spores.size() >= 12 and bloom_ys.max() - bloom_ys.min() > 1.0, "Bloom: a sweeping stream of %d spores" % bloom_spores.size())
	check(rig.exposed() and rig.phase == "idle", "…and its case stays open")
	# It breathes and twitches.
	rig.phase = "idle"
	rig.timer = -20.0
	var twitched := false
	for i in range(360):
		game.update_enemies(1.0/60)
		if rig.twitch > 0.5: twitched = true
	check(twitched, "In combat it twitches sharply now and then")
	# Sector 3 adds the shard ring.
	game.start_game()
	game.stage = 3
	var pupa3 = game.spawn("boss", Vector2(1420, 360))
	pupa3.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = pupa3
	var r3 = pupa3.chrysalis
	r3.phase = "idle"
	r3.drop = 0.0
	r3.eye = 1.0
	r3.uncurl = 1.0
	r3.attack_index = 3
	r3.timer = 0.0
	game.bullets.clear()
	var charged := false
	for i in range(100):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if r3.charge > 0.9: charged = true
	var shells: Array = game.bullets.filter(func(b): return b.get("shard", false))
	var spread := 0.0
	for b in shells: spread = maxf(spread, absf(b.v.angle_to(shells[0].v)))
	check(pupa3.max_hp == int(160 * game.BOSS_HP_MULT[2] * game.WORLD_BOSS_HP[4]) and charged and shells.size() == r3.shard_count() and spread > 2.5, "Sector 3: it strains, then bursts a ring of %d shell shards" % r3.shard_count())
	check(r3.phase == "open" or r3.phase == "shards", "…and its case opens after the burst")
	# --- Sector 5: the Veilwing.
	game.start_game()
	game.stage = 5
	game.player = Vector2(260, 330)
	var final = game.spawn("boss", Vector2(1420, 360))
	final.super_wait = 999.0  # (sf88: no super attack on its clock while its own attacks are tested)
	game.boss = final
	game.boss_spawned = true
	var moth = final.veilwing
	check(final.species == "veilwing" and final.max_hp == int(game.VEILWING_HP * game.BOSS_HP_MULT[4] * game.WORLD_BOSS_HP[4]) and game.boss_name() == "VEILWING" and moth.phase == "enter", "Sector 5 boss is the Veilwing (%d HP)" % game.VEILWING_HP)
	var darkest := 0.0
	var eyes_in_dark := false
	var fore_first := false
	var beat := false
	var hurt_in_entrance := false
	game.invincible = 0
	hull = game.hull_hp
	for i in range(int(moth.ENTER_TIME * 60) + 3):
		game.player = final.position + moth.point(Vector2(-40, 0)) if moth.phase == "enter" else Vector2(260, 330)
		game.update_enemies(1.0/60)
		darkest = maxf(darkest, moth.dark)
		if moth.dark > 0.8 and moth.fore_eyes > 0.9: eyes_in_dark = true
		if moth.fore_eyes > 0.9 and moth.hind_eyes < 0.2: fore_first = true
		if moth.events.has("beat"): beat = true
		if moth.phase == "enter" and game.hull_hp != hull: hurt_in_entrance = true
	check(darkest > 0.9 and eyes_in_dark and fore_first, "Entrance: the cave goes dark and its eyes open in the darkness, pair by pair")
	check(beat and moth.dark == 0.0 and moth.phase == "idle", "Entrance: one huge wingbeat lifts the darkness and it takes its final pose")
	check(not hurt_in_entrance, "Entrance: no damage, even flying into it")
	game.player = Vector2(260, 330)
	# Bigger since sf58, and its weak point is the great eyespot on its near forewing, open all fight.
	moth.timer = -9.0
	check(moth.KM >= 1.0, "It is bigger than it was (%.2f× its paintings)" % moth.KM)
	check(moth.weak_point() == moth.spots()[0] and moth.exposed() and shoot_core(game, final), "Its weak point is the eyespot on its near forewing, open from the start")
	# Wingbeat: tornadoes twist across the screen; it rears up on its wings for it.
	game.bullets.clear()
	game.player = Vector2(300, 330)
	moth.start("gust")
	var twisters := 0
	var start_x := INF
	var far_x := INF
	var gust_stood := false
	var gust_open := true
	for i in range(int(3.2 * 60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if moth.events.has("tornado"): twisters += 1
		for b in game.bullets:
			if b.get("tornado", false):
				if start_x == INF: start_x = b.p.x
				far_x = minf(far_x, b.p.x)
		if moth.phase == "gust" and moth.stand > 0.8: gust_stood = true
		if moth.phase in ["gust_tell", "gust"] and not moth.exposed(): gust_open = false
	check(twisters == moth.tornado_count() and start_x - far_x > 400.0, "Wingbeat: %d tornadoes spin up and twist across the screen" % twisters)
	check(gust_stood and gust_open, "Wingbeat: it rears up on its wings for it, its weak point open")
	check(game.player == Vector2(300, 330), "The ship is not shoved around any more")
	# A tornado's funnel hurts along its height; beside it is safe.
	game.bullets.clear()
	var tw := {"p": Vector2(600, 360), "v": Vector2(-235, 0), "friendly": false, "damage": 1, "tornado": true, "lane_y": 360.0, "age": 1.0, "seed": 0.0}
	check(game.tornado_hits(tw, Vector2(600, 300)) and game.tornado_hits(tw, Vector2(600, 430)) and not game.tornado_hits(tw, Vector2(600, 510)) and not game.tornado_hits(tw, Vector2(700, 360)), "A tornado's funnel hurts along its whole height, not beside it")
	game.invincible = 0
	hull = game.hull_hp
	game.player = Vector2(560, 360)
	game.bullets.append(tw)
	for i in range(20): game.update_bullets(1.0/60)
	check(game.hull_hp < hull, "A tornado hits a ship in its path")
	game.invincible = 999
	game.bullets.clear()
	# Scale volleys.
	moth.phase = "idle"
	moth.start("scales")
	for i in range(110):
		game.invincible = 999
		game.update_enemies(1.0/60)
	var glims: Array = game.bullets.filter(func(b): return b.get("glim", false))
	check(glims.size() == 24, "Scale volley: three bursts of four glowing scales from both eyespots (sf87)")
	# (sf87) The second dive of each round comes straight back into a scale volley.
	moth.phase = "idle"
	moth.timer = 0.0
	moth.attack_index = 5
	var chained := false
	for i in range(360):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if moth.phase == "scale_tell": chained = true
		if moth.phase == "idle" and i > 30: break
	check(chained, "The second dive of a round chains into a scale volley")
	game.bullets.clear()
	# The flare: its eyespot pulses rings of light and marks its line; it stays level.
	game.bullets.clear()
	moth.phase = "idle"
	moth.start("flare")
	var flare_hit := false
	var rings := 0
	var flare_lanes := 0
	var flare_stood := false
	for i in range(int((moth.FLARE_TELL + moth.FLARE_TIME + 0.5) * 60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if moth.events.has("flare"): rings += 1
		if moth.events.has("lane"): flare_lanes += 1
		if moth.stand > 0.2: flare_stood = true
		if not flare_hit and moth.phase == "flare" and moth.timer > 1.0:
			var saved: Array = game.bullets.duplicate()
			flare_hit = shoot_core(game, final)
			game.bullets = saved
	var ring_glims: Array = game.bullets.filter(func(b): return b.get("glim", false))
	check(flare_hit, "Flare: its eyespot takes damage mid-attack")
	check(not flare_stood, "Flare: it stays level (it rears up only for its wing attacks)")
	check(flare_lanes >= 2, "Flare: %d times it marks and blasts the line out from its eyespot" % flare_lanes)
	check(rings >= 4 and ring_glims.size() == rings * 12, "Flare: %d rings of 12 lights pulse out of its eyespot" % rings)
	# POISON: it rears up, its wings glow green, then each downstroke flings a fan of poison motes.
	game.bullets.clear()
	game.player = Vector2(300, 360)
	moth.phase = "idle"
	moth.start("poison")
	var fans := 0
	var tell_frames := 0
	var poison_stood := false
	var fan_angles: Array = []
	var max_left := 0.0
	for i in range(int(5.0 * 60)):
		game.invincible = 999
		game.update_enemies(1.0/60)
		game.update_bullets(1.0/60)
		if moth.phase == "poison_tell":
			tell_frames += 1
			if moth.poison_glow > 0.5 and moth.stand > 0.5: poison_stood = true
		if moth.events.has("poison"):
			fans += 1
			var fresh: Array = game.bullets.filter(func(b): return b.get("poison", false) and float(b.age) < 0.02)
			var angs: Array = fresh.map(func(b): return (b.v as Vector2).angle())
			angs.sort()
			fan_angles.append(angs)
		for b in game.bullets:
			if b.get("poison", false): max_left = maxf(max_left, 1085.0 - b.p.x)
		if moth.phase == "idle" and fans > 0: break
	check(tell_frames >= 40 and poison_stood, "Poison: it rears up and its wings glow green first (%.1f s)" % (tell_frames / 60.0))
	check(fans == moth.POISON_BEATS and fan_angles.all(func(a): return a.size() == moth.POISON_MOTES), "Poison: %d wingbeats, each flinging a fan of %d motes" % [fans, moth.POISON_MOTES])
	var offset_ok: bool = fan_angles.size() >= 2 and absf(float(fan_angles[0][0]) - float(fan_angles[1][0])) > 0.02
	var widest_gap := 0.0
	if fan_angles.size() > 0:
		var a0: Array = fan_angles[0]
		widest_gap = (float(a0[1]) - float(a0[0])) * 500.0
	check(offset_ok and widest_gap > 3.0 * game.ship_pad(12), "Poison: each fan is offset from the last, with gaps to weave through (%.0f px apart at 500 px)" % widest_gap)
	for i in range(int(4.0 * 60)):
		game.invincible = 999
		game.update_bullets(1.0/60)
		for b in game.bullets:
			if b.get("poison", false): max_left = maxf(max_left, 1085.0 - b.p.x)
	check(max_left > 700.0, "Poison: the motes drift right across the screen")
	check(moth.stand < 0.5 or moth.phase == "idle", "…then it drops back level")
	# Dive along a marked lane.
	moth.timer = -9.0
	for i in range(60):
		game.invincible = 999
		game.update_enemies(1.0/60)
	game.bullets.clear()
	game.player = Vector2(300, 420)
	moth.phase = "idle"
	moth.start("dive")
	var left_most := INF
	var lane := false
	var dive_stood := false
	for i in range(300):
		game.invincible = 999
		game.update_enemies(1.0/60)
		if moth.phase == "dive_tell" and moth.danger_lanes().size() > 0: lane = true
		left_most = minf(left_most, (final.position + moth.point(Vector2.ZERO)).x)
		if moth.stand > 0.2: dive_stood = true
		if moth.phase == "idle": break
	check(lane and left_most < 0.0 and not dive_stood, "Dive: it marks a lane and charges across the whole screen, level")
	check(moth.body_hit(moth.point(Vector2(-60, 0)), 0.0) and not moth.body_hit(moth.point(Vector2(40, -200)), 0.0), "Its body hurts to touch; its wings are soft")
	# Beating the Veilwing clears the world.
	final.super_count = 1  # (its super attack has run)
	game.hurt_enemy(final, 9999)
	check(game.state == "won" and game.profile.cleared.has(5), "Beating the Veilwing clears World 5")
	game.queue_free()
	quit(failures)

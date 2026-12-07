extends SceneTree
## (sf92) Fusions: two owned skills transform (TESLA RING, WILDFIRE, REFLECTOR, COMET). Each one's
## mechanic, the draft's marking and bias, the autopilot completing them, and the cue.
const Skills = preload("res://scripts/skills.gd")
const T = preload("res://scripts/tuning.gd")
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")
func fresh(game, skills: Array) -> void:
	game.set_world(1)
	game.start_game()
	game.elapsed = 5.0
	game.wave_timer = 999.0
	game.invincible = 0.0
	game.bullets.clear()
	for e in game.enemies.duplicate(): game.remove_enemy(e)
	game.build.reset()
	for id in skills: game.build.take(id)
	game.player = Vector2(400, 360)
func monster(game, at: Vector2, hp: int = 50) -> Node2D:
	var e: Node2D = game.spawn("jelly", at)
	e.hp = hp
	e.max_hp = hp
	e.cooldown = 99.0
	return e
func steps(game, n: int) -> void:
	for i in range(n):
		game.invincible = 999.0 if i < n else 0.0
		game.hull_hp = game.max_hull_hp()
		game.wave_timer = 999.0
		game._physics_process(1.0 / 60)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.skills_enabled = false
	await process_frame
	var b = Skills.new()
	# --- the build: fusions, what completes one, the draft's bias, the autopilot ---
	b.take("orbiters")
	check(not b.fusion("tesla") and b.completes("chain") == "tesla" and b.completes("burn") == "", "Orbiters alone: Arc Lightning would complete TESLA RING")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := 0
	for i in range(400):
		if b.offer(rng, 3).has("chain"): seen += 1
	var plain = Skills.new()
	var seen_plain := 0
	rng.seed = 7
	for i in range(400):
		if plain.offer(rng, 3).has("chain"): seen_plain += 1
	check(seen > seen_plain * 1.6, "Holding its partner, Arc Lightning is offered more often (%d vs %d in 400)" % [seen, seen_plain])
	check(Skills.autopick(["rapid", "chain", "twin"], b) == "chain", "The autopilot takes the card that completes a fusion")
	b.take("chain")
	check(b.fusion("tesla") and b.fusions() == ["tesla"] and b.completes("chain") == "", "Both owned: TESLA RING is active")
	for f in Skills.FUSIONS:
		var parts: Array = Skills.FUSIONS[f].parts
		check(Skills.SKILLS.has(parts[0]) and Skills.SKILLS.has(parts[1]), "%s fuses two existing skills (%s + %s)" % [Skills.FUSIONS[f].name, parts[0], parts[1]])
	# --- TESLA RING ---
	fresh(game, ["orbiters", "chain"])
	check(is_equal_approx(game.build.orbit_radius(), T.TESLA_RADIUS), "TESLA RING widens the drones' circle to %d px" % int(T.TESLA_RADIUS))
	var on_ring := monster(game, game.player + Vector2(T.TESLA_RADIUS, 0) + Vector2(0, 30).rotated(0.5))
	on_ring.position = game.player + Vector2.from_angle(1.3) * T.TESLA_RADIUS
	var far := monster(game, game.player + Vector2(300, -40))
	var hp_ring: int = on_ring.hp
	var hp_far: int = far.hp
	game.fire(game.player + Vector2.from_angle(-2.0) * (T.TESLA_RADIUS + 20.0), Vector2.from_angle(-2.0) * -300.0, false)
	var shot: Dictionary = game.bullets[-1]
	steps(game, 90)
	check(on_ring.hp < hp_ring, "A monster on the ring is zapped (%d → %d)" % [hp_ring, on_ring.hp])
	check(shot.get("dead", false) or not game.bullets.has(shot), "A shot crossing the ring is destroyed")
	fresh(game, ["orbiters", "chain"])
	far = monster(game, game.player + Vector2(300, -40))
	hp_far = far.hp
	steps(game, 90)
	check(far.hp < hp_far, "The ring arcs out at a monster 300 px away (%d → %d)" % [hp_far, far.hp])
	fresh(game, ["orbiters"])
	var far2 := monster(game, game.player + Vector2(300, -40))
	var hp_far2: int = far2.hp
	steps(game, 90)
	check(far2.hp == hp_far2, "Orbiters alone do not reach that monster")
	# --- WILDFIRE ---
	fresh(game, ["burn", "ricochet"])
	var dying := monster(game, Vector2(800, 300), 1)
	var near := monster(game, Vector2(880, 330))
	var away := monster(game, Vector2(800, 520))
	dying.burn = 2.0
	dying.burn_stacks = 1
	game.hurt_enemy(dying, 5)
	steps(game, 2)
	check(game.fusion_rings.size() > 0 or game.wildfire_queue.is_empty(), "A burning monster that dies bursts into flame")
	check(near.burn > 0.0 and near.burn_stacks >= T.WILDFIRE_STACKS, "The burst sets a monster 85 px away alight (%d stacks)" % near.burn_stacks)
	check(away.burn <= 0.0, "A monster 300 px away is untouched")
	var target := monster(game, Vector2(900, 200))
	game.on_hit(target, {"p": target.position, "v": Vector2(700, 0), "friendly": true, "damage": 1.0, "bounced": true})
	check(target.burn_stacks == T.WILDFIRE_STACKS, "A bounced shot lands %d burning stacks at once" % T.WILDFIRE_STACKS)
	fresh(game, ["burn"])
	var dying2 := monster(game, Vector2(800, 300), 1)
	var near2 := monster(game, Vector2(880, 330))
	dying2.burn = 2.0
	game.hurt_enemy(dying2, 5)
	steps(game, 2)
	check(near2.burn <= 0.0, "Incendiary alone: no burst")
	# --- REFLECTOR ---
	fresh(game, ["deflector", "turret"])
	var mark := monster(game, Vector2(900, 360))
	game.fire(game.player + Vector2(60, 0), Vector2(-200, 0), false)
	var incoming: Dictionary = game.bullets[-1]
	game.build.turret_timer = 0.0
	steps(game, 1)
	var turned: Array = game.bullets.filter(func(x): return x.friendly and x.get("reflected", false))
	check(incoming.get("dead", false) and turned.size() == 1, "The turret turns a shot back instead of destroying it")
	if turned.size() == 1: check((turned[0].v as Vector2).normalized().dot((mark.position - turned[0].p).normalized()) > 0.95, "…aimed at the nearest monster")
	fresh(game, ["deflector", "turret"])
	monster(game, Vector2(1000, 300))
	for k in range(6): game.fire(game.player + Vector2.from_angle(k) * 200.0, Vector2.ZERO, false)
	game.build.turret_timer = 99.0
	game.invincible = 0.0
	game.damage_player()
	check(game.reflect_pending, "The shield breaks with REFLECTOR: a pulse is due")
	game.update_fusions(1.0 / 60)
	var back: Array = game.bullets.filter(func(x): return x.friendly and x.get("reflected", false))
	check(back.size() == 6, "The pulse turns back every shot within %d px (%d of 6)" % [int(T.REFLECT_PULSE), back.size()])
	# --- COMET ---
	fresh(game, ["thrusters", "afterburner"])
	var in_path := monster(game, game.player + Vector2(120, 0), 50)
	var hp_path: int = in_path.hp
	game.fire(game.player + Vector2(180, 4), Vector2.ZERO, false)
	var block: Dictionary = game.bullets[-1]
	game.dash_dir = Vector2.RIGHT
	game.dash()
	check(is_equal_approx(game.dash_cooldown, game.DASH_COOLDOWN * T.COMET_COOLDOWN), "COMET: the dash recharges in %d%% of the time" % int(T.COMET_COOLDOWN * 100))
	for i in range(14):
		game.hull_hp = game.max_hull_hp()
		game._physics_process(1.0 / 60)
	check(in_path.hp <= hp_path - int(T.COMET_RAM), "The comet rams a monster in its path (%d → %d)" % [hp_path, in_path.hp])
	check(block.get("dead", false) or not game.bullets.has(block), "…and smashes a shot in its path")
	check(game.comet_trail.size() > 5, "It leaves a burning trail (%d points)" % game.comet_trail.size())
	var crosser := monster(game, game.comet_trail[2].p, 50)
	var hp_cross: int = crosser.hp
	steps(game, 30)
	check(crosser.hp < hp_cross, "A monster on the trail is burned (%d → %d)" % [hp_cross, crosser.hp])
	steps(game, 80)
	check(game.comet_trail.is_empty(), "The trail fades after %.1f s" % T.COMET_TRAIL)
	fresh(game, ["thrusters"])
	game.dash()
	check(is_equal_approx(game.dash_cooldown, game.DASH_COOLDOWN), "Thrusters alone: the usual dash")
	# --- the cue ---
	fresh(game, ["thrusters"])
	game.on_skill_picked("afterburner")
	check(game.fusion_cue.get("id", "") == "comet", "Completing a fusion plays its cue")
	game.on_skill_picked("orbiters")
	check(game.fusion_cue.get("id", "") == "comet", "…a pick that completes none leaves it")
	print("Fusions: %d checks, %d failed." % [checks, failures])
	if failures == 0: print("Fusion checks passed.")
	quit(1 if failures > 0 else 0)

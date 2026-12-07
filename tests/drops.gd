extends SceneTree
## POWER-UP DROPS (sf69, tuning.gd): small monsters give XP and shards; medium ones XP, shards and
## (sf109) now and then a repair capsule, nothing else. The old power-up roll (kept, unused in a run) is a weighted roll with the
## safeguards (repair by health ratio, no ammunition at capacity, fewer repeats of a temporary
## effect, normalised weights and a shard fallback); pickups extend temporary effects up to caps.
const T = preload("res://scripts/tuning.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run_checks")

func powers(game) -> Array:
	return game.enemies.filter(func(e): return e.kind == "power")

func clear_powers(game) -> void:
	for e in powers(game): game.remove_enemy(e)

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	game.set_physics_process(false)
	game.set_world(1)
	game.start_game()
	# --- kill rewards.
	var small = game.spawn("scout", Vector2(700, 300))
	var gems0: int = game.gems.size()
	var sal0: int = game.salvage
	game.hurt_enemy(small, 99)
	check(game.gems.size() == gems0 + 1 and game.salvage == sal0 + T.SHARDS_SMALL and powers(game).is_empty(), "A small monster: XP and %d shards, never a power-up" % T.SHARDS_SMALL)
	sal0 = game.salvage
	var med = game.spawn("jelly", Vector2(700, 300))
	game.medium_drought = 0
	game.hurt_enemy(med, 99)
	check(game.salvage == sal0 + T.SHARDS_MEDIUM and game.gems[-1].value == T.XP_MEDIUM, "A medium monster: %d XP and %d shards" % [T.XP_MEDIUM, T.SHARDS_MEDIUM])
	clear_powers(game)
	# --- (sf109) Only repairs drop, only from medium monsters, only while the hull is not full:
	# about one a sector (REPAIR_DROP_BOSS a kill in a boss sector, REPAIR_DROP_SWARM in a barrage).
	game.rng.seed = 69
	game.hull_hp = game.max_hull_hp()
	var full_drops := 0
	for i in range(2000):
		game.medium_drop(Vector2(700, 300))
		full_drops += powers(game).size()
		clear_powers(game)
	check(full_drops == 0, "A full hull: nothing ever drops")
	game.hull_hp = int(game.max_hull_hp() * 0.6)
	for st in [1, 2]:
		game.stage = st
		var drops := 0
		var kinds := {}
		for i in range(6000):
			game.medium_drop(Vector2(700, 300))
			for e in powers(game): kinds[e.power_type] = true
			drops += powers(game).size()
			clear_powers(game)
		var rate := drops / 6000.0
		var want: float = T.REPAIR_DROP_BOSS if st == 1 else T.REPAIR_DROP_SWARM
		check(absf(rate - want) < want * 0.2 and kinds.keys() == ["health"], "Sector %d: a repair capsule %.3f of medium kills (want %.3f), nothing else" % [st, rate, want])
	game.stage = 1
	game.force_drops = true
	game.hull_hp = game.max_hull_hp()
	game.medium_drop(Vector2(700, 300))
	check(powers(game).size() == 1 and powers(game)[0].power_type == "health", "(Tests' force_drops: a repair capsule every time)")
	game.force_drops = false
	clear_powers(game)
	# An elite gives double shards, never a power-up.
	game.hull_hp = game.max_hull_hp()
	var elite = game.spawn("jelly", Vector2(700, 300))
	elite.elite = true
	var sal_e: int = game.salvage
	game.hurt_enemy(elite, 999)
	check(powers(game).is_empty() and game.salvage == sal_e + 2 * T.SHARDS_MEDIUM, "An elite: double shards, no power-up")
	clear_powers(game)
	game.medium_drought = 3
	game.start_game()
	check(game.medium_drought == 0 and game.last_power == "", "A new run resets the drought count")
	check(game.missiles == 0 and game.laser == 0 and game.armor_shield == 0 and game.bombs == 0, "(sf109) A launch without supplies: no missiles, laser, shield or bomb")
	# --- the weights.
	game.hull_hp = game.max_hull_hp()
	game.missiles = 3
	game.laser = 0
	game.last_power = ""
	var w: Dictionary = game.power_weights()
	var total := 0.0
	for k in w: total += w[k]
	check(absf(total - 1.0) < 0.0001, "Weights are normalised (they add up to 1)")
	check(not w.has("health"), "At full health repairs are excluded")
	game.upgrade = T.DURATION_CAP.twin
	game.stealth = T.DURATION_CAP.stealth
	game.clones = T.DURATION_CAP.clone
	game.missiles = T.MISSILE_CAP
	game.laser = game.MAX_LASERS
	check(game.power_weights().is_empty(), "Full health, ammunition and buff durations leave no wasted drops")
	var salvage_before: int = game.salvage
	game.drop_power(Vector2(700, 300))
	check(game.salvage == salvage_before + T.FALLBACK_SHARDS, "When everything is full, the drop becomes shards")
	game.upgrade = 0
	game.stealth = 0
	game.clones = 0
	game.missiles = 3
	game.laser = 0
	game.hull_hp = int(game.max_hull_hp() * 0.3)
	w = game.power_weights()
	check(w.health > 0.3, "Below 35%% health a repair is twice as likely (%.3f)" % w.health)
	game.hull_hp = int(game.max_hull_hp() * 0.6)
	var mid: float = game.power_weights().health
	check(mid > 0.05 and mid < 0.2, "In between it eases off (%.3f at 60%%)" % mid)
	# Ammunition at capacity rerolls.
	game.missiles = T.MISSILE_CAP
	game.laser = game.MAX_LASERS
	w = game.power_weights()
	var rolled_ammo := false
	for i in range(2000):
		var k: String = game.roll_power()
		if k == "missile" or k == "laser": rolled_ammo = true
	check(not w.has("missile") and not w.has("laser") and not rolled_ammo, "Full missiles and lasers are never dropped (they reroll)")
	game.missiles = 3
	game.laser = 0
	# Repeats of a temporary effect.
	game.last_power = ""
	var twin_fresh: float = game.power_weights().twin
	game.last_power = "twin"
	var twin_again: float = game.power_weights().twin
	check(twin_again < twin_fresh * 0.5, "The same temporary effect twice running is less likely (%.3f → %.3f)" % [twin_fresh, twin_again])
	# The fallback.
	game.missiles = T.MISSILE_CAP
	var sal1: int = game.salvage
	var n_before: int = powers(game).size()
	game.drop_power(Vector2(700, 300), {"missile": 30.0})
	check(powers(game).size() == n_before and game.salvage == sal1 + T.FALLBACK_SHARDS, "Nothing eligible: shards instead of a power-up")
	game.missiles = 3
	# The mix over many drops (full health aside, the base weights).
	game.hull_hp = int(game.max_hull_hp() * 0.5)
	game.rng.seed = 7
	var counts := {}
	for i in range(3000):
		game.last_power = ""
		var k: String = game.roll_power()
		counts[k] = int(counts.get(k, 0)) + 1
	check(counts.missile > counts.twin and counts.twin > counts.laser and counts.clone < counts.stealth, "The mix follows the weights (%s)" % str(counts))
	# --- temporary effects extend, up to their caps.
	game.upgrade = 0.0
	game.clones = 0.0
	game.stealth = 0.0
	for i in range(4):
		game.apply_power("twin")
		game.apply_power("clone")
		game.apply_power("stealth")
	check(game.upgrade == T.DURATION_CAP.twin and game.clones == T.DURATION_CAP.clone and game.stealth == T.DURATION_CAP.stealth, "Repeated pickups extend TWIN FIRE, clones and stealth up to %.0f / %.0f / %.0f s" % [T.DURATION_CAP.twin, T.DURATION_CAP.clone, T.DURATION_CAP.stealth])
	game.stealth = 0.0
	game.apply_power("stealth")
	check(game.stealth == T.DURATION.stealth, "…one pickup gives its base time (%.0f s)" % T.DURATION.stealth)
	game.missiles = 8
	game.apply_power("missile")
	check(game.missiles == T.MISSILE_CAP, "Missiles cap at %d" % T.MISSILE_CAP)
	game.queue_free()
	await process_frame
	quit(failures)

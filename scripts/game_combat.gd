extends "res://scripts/game_bosses.gd"
## --- game layer 4 of 6 (sf98: game.gd split into layers, each extending the one below) ----
## combat: the ship's weapons and shots, monster shots, hits and damage, skills and fusions,
## hull damage, XP gems and weapon effects.
var regen_timer := 0.0
const DASH_TIME := 0.22
const DASH_COOLDOWN := 1.4
var was_shield := false
var was_halo := false
var ghost_timer := 0.0
const IMPACT_CAP := 24
## Shards for clearing floor n: TOWER_SHARDS × n on top of the boss's 200 (and its bonuses).
const TOWER_SHARDS := 6

func apply_power(kind: String) -> void:
	audio.play("pickup")
	match kind:
		"laser": laser = mini(MAX_LASERS, laser + 1)
		"health": repair(T.CAPSULE_REPAIR)
		"missile": missiles = mini(T.MISSILE_CAP, missiles + T.MISSILES_PER_PICKUP)
		# Temporary effects: each pickup adds its time, up to a cap.
		"clone": clones = minf(clones + T.DURATION.clone, T.DURATION_CAP.clone)
		"stealth": stealth = minf(stealth + T.DURATION.stealth, T.DURATION_CAP.stealth)
		# TWIN FIRE (sf69; OVERDRIVE, fire 50% faster, from sf58): one more stream on every volley.
		"twin": upgrade = minf(upgrade + T.DURATION.twin, T.DURATION_CAP.twin)

## One volley from the ship and its clones (each clone's at CLONE_SHARE), every shot at `share`.
func fire_all(share: float) -> void:
	var origins := firing_positions()
	for i in range(origins.size()):
		fire_volley(origins[i], share * (1.0 if i == 0 else T.CLONE_SHARE))

func firing_positions() -> Array[Vector2]:
	var result: Array[Vector2] = [player]
	if clones > 0:
		result.append((player + Vector2(-42,-64)).clamp(Vector2(20,100),Vector2(PLAYER_MAX_X,630)))
		result.append((player + Vector2(-42,64)).clamp(Vector2(20,100),Vector2(PLAYER_MAX_X,630)))
	return result

func activate_laser() -> void:
	# (sf188) In LASER WARS the laser is the duel's (laser_wars.gd), fired on its next step.
	if duel:
		if state == "playing" and not paused: duel_fire = true
		return
	if laser <= 0 or state != "playing" or paused: return
	laser -= 1
	audio.play("laser_beam")
	beams.clear()
	# Clone beams share one activation: a boss is hit once per laser, by the ship's own beam only,
	# and clone beams hit monsters at CLONE_SHARE (sf69: clones used to fire full-strength beams).
	var struck := {}
	var origins := firing_positions()
	for i in range(origins.size()):
		fire_laser(origins[i], struck, 1.0 if i == 0 else T.CLONE_SHARE)
	queue_redraw()

func fire_laser(origin: Vector2, struck: Dictionary = {}, share: float = 1.0) -> void:
	beams.append(origin + Vector2(34,0))
	beam_flash = 0.4
	for e in enemies.duplicate():
		if e.kind == "power" or not e.on_screen(): continue
		var center: Vector2 = e.eye_position() if e.kind == "boss" else e.position
		var radius: float = e.eye_radius() if e.kind == "boss" else e.radius
		var hit: bool = center.x > origin.x and absf(center.y-origin.y) < radius if e.kind == "boss" else e.body_hit(origin+Vector2(34,0),Vector2(1280,origin.y))
		if e.kind == "boss": hit = e.weak_hit(origin+Vector2(34,0), Vector2(1280,origin.y))
		if hit and e.kind == "boss":
			if share < 1.0 or struck.has(e.get_instance_id()): continue
			struck[e.get_instance_id()] = true
		if hit:
			hurt_enemy(e, core_hit_damage(e, laser_damage(e) * share))
	# The beam also fries any cockroach in its path.
	for roach in bullets:
		if (roach.get("bug", false) or roach.get("puffer", false)) and not roach.get("dead", false) and roach.p.x > origin.x and absf(roach.p.y - origin.y) < 16 + float(roach.get("extra", 0.0)):
			squash(roach)

## --- THE BLAST BOMB (sf109; sf135, Jim: "make blast bomb a bomb that the main ship throws few
## spaces away and only kills the enemies around the cell it lands") A bought supply (the ARMORY's
## BLAST BOMB). The ship lobs it BOMB_THROW ahead (BOMB_FLIGHT s in the air, over an arc); where it
## lands, within BOMB_RADIUS: every monster shot is gone, every small and medium monster dies (with
## its usual shards and XP), and a boss caught in it takes BOMB_BOSS of its full health
## (BOMB_BOSS_OPEN while its weak point is open), unless a super attack shields it. Nothing outside
## the blast is touched. Several can be in the air at once.
const BOMB_BOSS := 0.15
const BOMB_BOSS_OPEN := 0.22
## (sf127) Raises a carried ARMORY shield (one at a time): SHIELD_HITS hits for SHIELD_TIME s.
func raise_shield() -> void:
	if shields <= 0 or armor_shield > 0 or state != "playing" or paused: return
	shields -= 1
	armor_shield = shield_hits()
	shield_full = armor_shield
	shield_time = SHIELD_TIME
	shield_flash = 1.0
	shield_age = 0.0
	shield_impacts.clear()
	shield_break = -1.0
	audio.play("shield_up")
	burst(player, hull_now().armory.shield.spark_colour(), 12)

## (sf147) The shield takes a hit: its flare and ripple where the blow came from (the nearest
## monster shot, else the nearest monster, else ahead), and it shatters on its last one.
func shield_struck() -> void:
	var from := Vector2.INF
	var best := 160.0 * 160.0
	for b in bullets:
		if b.friendly: continue
		var d: float = (b.p as Vector2).distance_squared_to(player)
		if d < best:
			best = d
			from = b.p
	if from == Vector2.INF:
		best = INF
		for e in enemies:
			if not is_instance_valid(e) or e.kind == "power": continue
			var d: float = e.position.distance_squared_to(player)
			if d < best:
				best = d
				from = e.position
	var angle := 0.0 if from == Vector2.INF else (from - player).angle()
	shield_impacts.append([angle, 0.0])
	if armor_shield <= 0: shatter_shield()

## (sf147) The shield is gone (its last hit, or its time): it shatters.
func shatter_shield() -> void:
	shield_break = 0.0
	shield_break_at = player

## Where a bomb thrown now would land.
func bomb_target() -> Vector2:
	return (player + Vector2(BOMB_THROW, 0)).clamp(Vector2(140, 130), Vector2(1220, 590))

func blast_bomb() -> void:
	if bombs <= 0 or state != "playing" or paused: return
	bombs -= 1
	var from := player + Vector2(30, -6)
	bomb_throws.append({"from": from, "to": bomb_target(), "t": 0.0, "spin": 0.0})
	audio.play("bomb_throw", 0.97 + randf() * 0.06)
	# (sf135b) The lob: a puff of smoke and a flash where it leaves the ship.
	for k in range(5):
		bomb_puff(from + Vector2(-4 + k * 3, 0), Vector2(-60 + k * 20, -20 - k * 12), 0.45, 9.0 + k, Color(0.75, 0.75, 0.78))
	burst(from, hull_now().armory.bomb.flame(), 6)
	queue_redraw()

func bomb_puff(at: Vector2, v: Vector2, life: float, r: float, col: Color) -> void:
	if bomb_puffs.size() >= 70 or Quality.low: return
	bomb_puffs.append({"p": at, "v": v, "age": 0.0, "life": life, "r": r, "col": col})

## The hull's look for its bombs (its missiles' paint) and its blasts (its missiles' flame).
func arsenal_now() -> Dictionary:
	return {}

## Bombs in the air fly on (the player's own: they fly through an ice bomb's freeze too) and go off.
func update_bombs(delta: float) -> void:
	for i in range(bomb_throws.size() - 1, -1, -1):
		var th: Dictionary = bomb_throws[i]
		th.t = float(th.t) + delta
		th.spin = float(th.spin) + delta * 7.0
		# A thin smoke trail behind it, and its fuse spitting sparks.
		var at := bomb_at(th)
		bomb_puff(at - (bomb_at({"from": th.from, "to": th.to, "t": float(th.t) + 0.02}) - at).normalized() * 10.0 * bomb_scale(th), Vector2(-10, -6), 0.45, 4.0, Color(0.62, 0.62, 0.66))
		if sparks.size() < 150 and not Quality.low:
			var tip := at + fuse_tip(th)
			sparks.append({"p": tip, "v": Vector2.from_angle(randf() * TAU) * 90.0 + Vector2(0, -40), "life": 0.22, "color": Color(1.0, 0.85, 0.45)})
		if th.t >= BOMB_FLIGHT:
			bomb_throws.remove_at(i)
			bomb_burst(th.to)
	for i in range(bomb_blasts.size() - 1, -1, -1):
		bomb_blasts[i].age = float(bomb_blasts[i].age) + delta
		if bomb_blasts[i].age >= BLAST_TIME + BLAST_SCORCH: bomb_blasts.remove_at(i)
	for i in range(bomb_puffs.size() - 1, -1, -1):
		var pf: Dictionary = bomb_puffs[i]
		pf.age = float(pf.age) + delta
		pf.p = (pf.p as Vector2) + (pf.v as Vector2) * delta
		pf.v = (pf.v as Vector2) * exp(-2.0 * delta) + Vector2(-30, -18) * delta
		if pf.age >= float(pf.life): bomb_puffs.remove_at(i)

## Where the fuse ends on a bomb in the air (from its centre; it turns with the bomb).
const FUSE_BASE := Vector2(15.0, -19.0)
func fuse_tip(th: Dictionary) -> Vector2:
	var k := 1.0 - 0.5 * clampf(float(th.t) / BOMB_FLIGHT, 0.0, 1.0)
	return (FUSE_BASE + Vector2(5, -7) * k).rotated(float(th.spin)) * bomb_scale(th)

## How big a bomb in the air is drawn: a little bigger at the top of its arc (closer).
func bomb_scale(th: Dictionary) -> float:
	var k := clampf(float(th.t) / BOMB_FLIGHT, 0.0, 1.0)
	return 0.8 + 0.28 * 4.0 * k * (1.0 - k)

## A thrown bomb's place in the air (t in seconds since the throw).
func bomb_at(th: Dictionary) -> Vector2:
	var k := clampf(float(th.t) / BOMB_FLIGHT, 0.0, 1.0)
	return (th.from as Vector2).lerp(th.to, k) + Vector2(0, -BOMB_ARC * 4.0 * k * (1.0 - k))

## The blast where a bomb lands.
func bomb_burst(at: Vector2) -> void:
	var reach := bomb_radius()
	bomb_flash = BOMB_FLASH
	bomb_blasts.append({"p": at, "age": 0.0})
	audio.play("bomb_blast", 0.96 + randf() * 0.08)
	# (sf135b) Debris and smoke thrown out of the blast, in the hull's own fire.
	var flame: Color = hull_now().armory.bomb.flame()
	if not Quality.low:
		for k in range(22):
			if sparks.size() >= 150: break
			var d := Vector2.from_angle(k * TAU / 22.0 + randf() * 0.25)
			sparks.append({"p": at + d * 20.0, "v": d * (260.0 + randf() * 260.0) + Vector2(0, -60), "life": 0.5 + randf() * 0.3, "color": flame.lerp(Color.WHITE, 0.35) if k % 3 else Color(0.25, 0.22, 0.2)})
		# The smoke that lingers after the fireball rises.
		for k in range(4):
			var d := Vector2(randf_range(-0.5, 0.5), randf_range(-0.4, 0.2))
			bomb_puff(at + d * reach * 0.6, Vector2(d.x * 30.0, -35.0 - randf() * 20.0), 1.6 + randf() * 0.4, 40.0 + randf() * 14.0, Color(0.3, 0.28, 0.28).lerp(flame, 0.1))
	var r2 := reach * reach
	for b in bullets:
		if b.friendly or b.p.distance_squared_to(at) > r2: continue
		if not b.get("dead", false) and sparks.size() < 150: sparks.append({"p": b.p, "v": Vector2.ZERO, "life": 0.3, "color": Color(1.0, 0.95, 0.8)})
	bullets = bullets.filter(func(b): return b.friendly or b.p.distance_squared_to(at) > r2)
	for e in enemies.duplicate():
		if not is_instance_valid(e) or e.kind == "power" or e.get_meta("bomb_proof", false): continue
		if e.kind == "boss":
			if e.super_shielded(): continue
			if not (e.body_hit(at, at, reach) or e.eye_position().distance_to(at) <= reach + 20.0): continue
			hurt_enemy(e, maxf(1.0, round(e.max_hp * (BOMB_BOSS_OPEN if e.weak_open() else BOMB_BOSS))))
			continue
		if not e.on_screen() or e.position.distance_to(at) > reach + e.radius: continue
		hurt_enemy(e, float(e.hp) + 1.0)
	burst(at, Color("ffb070"), 24)
	queue_redraw()

## --- THE ICE BOMB (sf135, Jim: "make an ice bomb where everything freezes for some time except you")
## A bought supply. For ICE_TIME s everything but the ship stands still: monsters, bosses (their
## attacks and super attacks too), their shots, the waves and the sector's clock. The ship flies and
## fires as usual, and frozen things can still be hit; what is frozen still hurts if flown into.
## One freeze at a time.
func ice_bomb() -> void:
	if ices <= 0 or ice_time > 0.0 or state != "playing" or paused: return
	ices -= 1
	ice_time = ice_length()
	ice_full = ice_time
	audio.play("ice")
	burst(player, Color("d6f2ff"), 20)
	queue_redraw()

## The world's own clock this frame: still while an ice bomb's freeze lasts.
func world_delta(delta: float) -> float:
	return 0.0 if ice_time > 0.0 else delta

## Laser damage: 40 to a monster, but only 5% of a boss's full health (it was far too strong
## against bosses, especially early sectors and stacked charges). Laser Capacitor multiplies both.
const LASER_BOSS_SHARE := 0.05
func laser_damage(e: Node2D) -> int:
	if e.kind == "boss": return maxi(1, roundi(e.max_hp * LASER_BOSS_SHARE))
	return 40

## Applied only to attacks that connect with the weak point. Bombs and ongoing burns keep their damage.
func core_hit_damage(e: Node2D, amount: float) -> float:
	if e.species == "snowman" and e.snowman != null and e.snowman.phase == "staggered": return amount * 2.0
	return amount

## Damage to `e`. Fractional amounts add up (sf69): extra projectiles deal a share of a shot, and
## what is below a whole point is kept on the monster until it adds up.
func hurt_enemy(e: Node2D, amount: float, source: StringName = &"") -> void:
	# (sf97) A monster still coming in cannot be hurt yet (Entity.on_screen).
	if e.kind != "boss" and e.kind != "power" and not e.on_screen(): return
	if build.hive_builds:
		if source == &"critical_core" and build.fusion("core_breaker"): amount *= 1.5
		if build.fusion("bulwark"): amount *= 0.8
	# A surge's fodder: any hit downs it.
	if e.fragile: amount = maxf(amount, float(e.hp) + 1.0)
	# Cryo Rounds: a chilled monster (never a boss) takes more.
	if e.kind != "boss" and e.chill > 0.0: amount *= T.CHILL_VULN
	if e.kind == "boss" and e.species == "harvester":
		if e.harvester.phase == "stuck": amount *= 2
		e.harvester.hit()
	if e.kind == "boss" and e.species == "chrysalis": e.chrysalis.hit()
	if e.kind == "boss" and e.species == "mirror": e.mirror.hit()
	if e.kind == "boss" and e.species == "golem":
		if e.golem.phase == "dazed": amount *= 2
		e.golem.hit()
	if e.kind == "boss" and e.species == "snowman": e.snowman.hit()
	if e.kind == "boss" and e.species == "leviathan": e.leviathan.hit()
	if e.kind == "boss" and e.species == "phoenix": e.phoenix.hit()
	if e.kind == "boss" and e.species == "colossus": e.colossus.hit()
	if e.kind == "boss" and e.species == "mammoth": e.mammoth.hit()
	if e.kind == "boss" and e.species == "mantis":
		# (sf105) Its scythes stuck after a strike, or hovering after a pounce: double damage.
		if e.mantis.dazed(): amount *= 2
		e.mantis.hit()
	if e.kind == "boss" and e.species == "crab":
		# (sf118) Its claw stuck after a crush, or dazed after a shell charge: double damage.
		if e.crab.dazed(): amount *= 2
		e.crab.hit()
	if e.kind == "boss" and e.species == "cantor":
		# (sf120) Its tongue stuck after a lash, or winded after a leap: double damage.
		if e.cantor.dazed(): amount *= 2
		e.cantor.hit()
	if e.kind == "boss" and e.species == "kilnray":
		# Its furnace stays hot after a skimming pass.
		if e.kilnray.dazed(): amount *= 2
		e.kilnray.hit()
	if e.kind == "boss" and e.species == "djinn":
		# (sf130) Reeling, scorched by its own fire sent home: double damage.
		if e.djinn.dazed(): amount *= 2
		e.djinn.hit()
	if e.kind == "boss" and e.species == "strix":
		# (sf129) Ruffled on its branch after a dive: double damage.
		if e.strix.dazed(): amount *= 2
		e.strix.hit()
	# (The Bloatmaw's dizzy double damage after its puff was removed in sf93.)
	if e.kind == "boss" and e.species == "veilwing": e.veilwing.hit()
	var total: float = amount + e.dmg_frac
	var whole := int(floor(total + 0.0001))
	e.dmg_frac = maxf(0.0, total - whole)
	if whole <= 0:
		# Not a whole point yet: a flicker, no more.
		if e.kind == "boss": e.core_flash = maxf(e.core_flash, CoreFx.FLASH_TIME * 0.5)
		else: e.flash = maxf(e.flash, 0.04)
		return
	var hp_before: int = e.hp
	var shielded: bool = e.kind == "boss" and e.super_shielded() and not pierce_shield
	e.hp -= whole
	# While a super attack runs it takes no damage at all. (sf89, Jim: "a boss must do a super at
	# least once in a fight") Until its first one has run its health stops at 50%: shielded there, it
	# starts it as soon as it can (update_super).
	# (sf104: through every super attack's warning too.)
	if shielded:
		e.hp = hp_before
		return
	elif e.kind == "boss" and e.super_count == 0: e.hp = maxi(e.hp, e.super_floor())
	if build.hive_builds:
		if source == &"critical_core":
			sector_build_stats.core_damage = sector_build_stats.get("core_damage", 0) + hp_before - maxi(0, e.hp)
		elif source == &"chain" and e.hp <= 0:
			sector_build_stats.arc_kills = sector_build_stats.get("arc_kills", 0) + 1
	# (A boss flashes its core only, sf77; the rest of it no longer flashes white.)
	if e.kind == "boss": e.core_flash = CoreFx.FLASH_TIME
	else: e.flash = 0.08
	if e.hp > 0 and e.kind != "boss": audio.play("shot_hit", 0.95 + randf() * 0.2)
	if e.kind == "boss": e.hurt = 0.28
	if e.kind == "boss" and e.species == "bloat": e.bloat.hit()
	if e.kind == "boss" and e.species == "orrery": e.orrery.hit()
	if e.kind == "angler" and e.hp > 0 and not e.enraged and e.hp <= e.max_hp * 0.3: enrage_angler(e)
	if e.hp > 0: return
	barrage_kill(e)
	# WILDFIRE: a burning monster bursts into flame as it dies.
	if e.kind != "boss" and e.kind != "power" and e.burn > 0.0 and build.fusion("wildfire"): wildfire_queue.append(e.position)
	if e.fragile:
		# A surge's fodder: a pop, a little salvage, an XP gem every few.
		surge_downed += 1
		score += 50
		drop_shard(e.position, T.SHARDS_FODDER)
		if surge_downed % T.SURGE_XP_EVERY == 0: drop_gem(e.position, T.XP_SMALL)
		burst(e.position, Color(0.85, 0.97, 1.0), 5)
		audio.play("explode", 1.2 + randf() * 0.3, -6.0)
		remove_enemy(e)
		return
	if e.kind != "boss" and e.kind != "power":
		# XP gems (tuning.gd): 1 from small monsters, 3 from medium ones.
		drop_gem(e.position, T.XP_MEDIUM if e.kind in MEDIUM_KINDS else T.XP_SMALL)
	if e.kind == "urchin":
		score += 100
		drop_shard(e.position, T.SHARDS_SMALL)
		urchin_burst(e)
		return
	score += 1500 if e.kind == "boss" else 100
	if e.kind != "boss": audio.play("explode", 0.9 + randf() * 0.3)
	if e.kind in MEDIUM_KINDS:
		# Medium monsters: shards, and now and then a repair capsule (sf109: nothing else drops).
		drop_shard(e.position, T.SHARDS_MEDIUM)
		medium_drop(e.position)
		if e.elite:
			# A surge's elite: double shards; the last one breaks the surge.
			drop_shard(e.position, T.SHARDS_MEDIUM)
			surge_elite_down(e)
	else:
		drop_shard(e.position, (T.SHARDS_FINAL_BOSS if final_sector() else T.SHARDS_BOSS) if e.kind == "boss" else T.SHARDS_SMALL)
	burst(e.position,Color("7af0cf"),24 if e.kind == "boss" else 8)
	if e.kind == "boss":
		core_lanes.clear()
		reset_open_core()
		# The Boss Tower: this floor's shards, and the best floor.
		if tower and tower_refight:
			# (sf181) A re-fight of a cleared floor: its shards (halved as they are banked, as all of
			# a re-fight's are); the climb does not move.
			salvage += TOWER_SHARDS * tower_floor
		elif tower:
			salvage += TOWER_SHARDS * tower_floor
			profile.tower_best = maxi(profile.tower_best, tower_floor)
			# Draw the next floor's boss now and warm its view during the FLOOR CLEAR screen.
			tower_next = tower_draw()
			warm_boss_view(tower_next)
		# The sector's salvage tally is paid, with its bonuses.
		pay_sector(true)
		boss = null
		# Every boss kill is worth a skill pick (and a repair with the Repair Drone).
		if (stage < 5 or tower) and not daily and not tower_refight: build.add_boss_pick()
		if build.has("repair"): repair(build.drone_repair())
		for g in gems: build.add_xp(int(g.value))
		gems.clear()
		state = "transition" if (stage < 5 or tower) and not daily and not tower_refight else "won"
		enter_results()
		if state == "won": audio.play("victory")
		# (sf128) The level flown is cleared (and with it the world): the next level opens.
		if state == "won" and not daily and not boss_rush and not tower: profile.mark_level(world, run_level())
		# (sf138) And the next region to fly, from any planet.
		next_suggest = NextRegion.suggest(profile, world) if state == "won" and not daily and not boss_rush and not tower else {}
		# (sf167, Jim: "the next expedition should be another region of same star") It is also the
		# home screen's NEXT EXPEDITION (at its level); the end screen keeps this world until home.
		if not next_suggest.is_empty():
			profile.world = int(next_suggest.world)
			profile.set_level_pick(profile.world, int(next_suggest.level))
			profile.save_profile()
		if daily: finish_daily()
		if boss_rush: finish_boss_rush()
		# (sf131) A goal met (a world, a level, a floor, a streak, a rush): its look is the pilot's.
		grant_unlocks()
		transition = 3.0
		profile.save_profile()
	remove_enemy(e)

## One volley from the selected ship's guns (the twin power-up adds a parallel stream).
## Twin Cannons (the skill): a second stream of fire.
func twin_active() -> bool:
	return build.has("twin")

## Seconds between volleys: the ship's rate and Rapid Fire. (`upgrade` is TWIN FIRE's time left.)
func fire_interval() -> float:
	return profile.shot_interval(false) * build.rate_mult()

## Max hull for this flight: the ship's, plus Hull Plating (in hull points, and in HP).
func max_hull() -> int:
	return profile.max_hull() + build.extra_hull()

func max_hull_hp() -> int:
	return max_hull() * HP_PER_HULL

func hull_fraction() -> float:
	return clampf(float(hull_hp) / max_hull_hp(), 0.0, 1.0)

## Repairs `amount` HP, up to the max.
func repair(amount: int) -> void:
	hull_hp = mini(max_hull_hp(), hull_hp + amount)
func record_volley(first: int) -> void:
	var shots: Array = []
	for i in range(first, bullets.size()):
		var b: Dictionary = bullets[i]
		if b.friendly: shots.append([b.p - player, (b.v as Vector2).normalized()])
	if shots.is_empty(): return
	if shots.size() > 7:
		var keep: Array = []
		for j in range(7): keep.append(shots[j * (shots.size() - 1) / 6])
		shots = keep
	last_volley = shots

## The streams a volley fires, as their damage shares: the main gun, Twin Cannons' second
## cannon on every other volley (TWIN_SKILL_SHARE), and TWIN FIRE's extra cannon on every volley
## while it lasts (TWIN_PICKUP_SHARE). With both, three streams.
func volley_streams() -> Array:
	var streams: Array = [1.0]
	if build.has("twin") and volley_count % 2 == 1: streams.append(T.TWIN_SKILL_SHARE)
	if upgrade > 0.0: streams.append(T.TWIN_PICKUP_SHARE)
	return streams

func fire_volley(origin: Vector2, share: float = 1.0) -> void:
	fire_skill_shots(origin, share)
	var streams := volley_streams()
	var n := streams.size()
	# (sf85) The muzzle flash (dimmer from a clone or a repeat volley), and Rapid Fire's vents flare.
	var flash_at: Array = [Vector2(34, -10), Vector2(34, 10)] if profile.weapon_mode() == "bastion" else Art.muzzles("kestrel")
	for m in flash_at: add_muzzle(origin - player + m, share < 0.95)
	if origin == player and share >= 0.95: vent_pulse = 1.0
	# Stream offsets: one centred, two ±9 px, three at -13, 0, 13.
	var offsets: Array = [Vector2.ZERO] if n == 1 else ([Vector2(0, -9), Vector2(0, 9)] if n == 2 else [Vector2(0, -13), Vector2.ZERO, Vector2(0, 13)])
	var muzzles: Array = [Vector2(34, -10), Vector2(34, 10)] if profile.weapon_mode() == "bastion" else Art.muzzles("kestrel")
	match profile.weapon_mode():
		"wren":
			for i in range(n): add_shot(origin + muzzles[0] + offsets[i], Vector2(1150, 0), {"needle": true}, share * streams[i])
		"bastion":
			for m in muzzles: add_shot(origin + m, Vector2(760, 0), {"shell": true, "hits": []}, share)
			for i in range(1, n): add_shot(origin + Vector2(44, (i - 1) * 14.0 - 0.0), Vector2(760, 0), {"shell": true, "hits": []}, share * streams[i])
		"wraith":
			var at: Vector2 = origin + muzzles[0]
			add_shot(at, Vector2(820, 0), {"orb": true}, share)
			for side in [-1.0, 1.0]: add_shot(at, Vector2(820, 0), {"orb": true, "wave": side * 42.0, "y0": at.y, "age": 0.0}, share)
			for i in range(1, n):
				for side in [-1.0, 1.0]: add_shot(at, Vector2(820, 0), {"orb": true, "wave": side * (42.0 + 34.0 * i), "y0": at.y, "age": 0.0}, share * streams[i] * 0.5)
		"seraph":
			for i in range(n): add_shot(origin + muzzles[0] + offsets[i], Vector2(760, 0), {"lance": true}, share * streams[i])
		_:
			for i in range(n): add_shot(origin + muzzles[0] + offsets[i], Vector2(900, 0), {}, share * streams[i])

## A player shot dealing `share` of the ship's shot damage (fractional: hurt_enemy keeps the rest).
func add_shot(at: Vector2, velocity: Vector2, extra: Dictionary, share: float = 1.0) -> void:
	if shots_full(true): return
	var shot := {"p": at, "v": velocity, "friendly": true, "damage": float(profile.shot_damage()) * share}
	shot.merge(extra)
	# (sf85, looks only) A secondary shot (a spread shot, a clone's, a repeat volley's, the second
	# cannon's) is drawn a little dimmer; damage upgrades give the plasma a fuller centre.
	if share < 0.95: shot.dim = true
	var dmg_level := int(profile.levels.get("damage", 0))
	if dmg_level >= 2: shot.pw = 1
	if dmg_level >= 1: shot.wide = 1.0 + 0.05 * mini(dmg_level, 3)
	# Skills: critical hits, piercing and ricochet ride on every shot.
	if build.crit_chance() > 0.0 and rng.randf() < build.crit_chance():
		shot.damage *= T.CRIT_MULT
		shot.crit = true
	if build.has("pierce") and not shot.has("hits"): shot.hits = []
	if build.has("pierce"): shot.pierce = true
	if build.bounces() > 0: shot.bounce = build.bounces()
	add_bullet(shot)

## Spread shots added to every volley (at SPREAD_SHARE). (Rear Gun's shots were here until sf69.)
func fire_skill_shots(origin: Vector2, share: float = 1.0) -> void:
	var muzzle: Vector2 = origin + Art.muzzles(profile.ship)[0]
	for ang in build.spread_angles():
		add_shot(muzzle, Vector2(900, 0).rotated(ang), {"spread": true}, share * T.SPREAD_SHARE)

## Dash (the Wren, or any ship with Dash Thrusters).
func can_dash() -> bool:
	# (sf192, Jim: "And put dash") In LASER WARS every pilot has the duel's own dash (laser_wars.gd).
	if duel or convoy != null: return true
	return profile.equipment.utility == "dash" or build.has("thrusters")

## Burst along the current heading, untouchable while it lasts.
func dash() -> void:
	if duel:
		if state == "playing" and not paused: duel_dash = true
		return
	if not can_dash() or dash_cooldown > 0.0 or state != "playing" or paused: return
	if convoy != null and drafting: return
	if convoy != null and mobile_controls != null and mobile_controls.direction.length() > 0.2:
		dash_dir = mobile_controls.direction.normalized()
	dash_time = DASH_TIME
	audio.play("comet" if build.fusion("comet") else "dash")
	dash_cooldown = DASH_COOLDOWN * (0.6 if profile.equipment.utility == "dash" and build.has("thrusters") else 1.0)
	# COMET: it recharges sooner, and rams each monster once a dash.
	if build.fusion("comet"):
		dash_cooldown *= T.COMET_COOLDOWN
		comet_rammed.clear()
	burst(player, Color("ffb050"), 6)

## Every shot, the player's and the monsters', goes through here: each side has its own budget
## (so a screen full of the player's shots never stops a boss's pattern, and no attack can flood
## the screen). A shot over budget is dropped.
const MAX_PLAYER_SHOTS := 180
const MAX_ENEMY_SHOTS := 240
var player_shots := 0
var enemy_shots := 0

func add_bullet(b: Dictionary) -> bool:
	var friendly: bool = b.friendly
	if shots_full(friendly): return false
	bullets.append(b)
	if friendly:
		player_shots += 1
		last_player_shot = elapsed
	else: enemy_shots += 1
	return true

func shots_full(friendly: bool) -> bool:
	var cap := MAX_PLAYER_SHOTS if friendly else MAX_ENEMY_SHOTS
	if (player_shots if friendly else enemy_shots) < cap: return false
	# A saturated spread volley can make dozens of requests in one tick.
	# Only recount after an external removal (bombs, shield, or scene reset).
	if player_shots + enemy_shots != bullets.size(): count_shots()
	return (player_shots if friendly else enemy_shots) >= cap

func count_shots() -> void:
	player_shots = 0
	enemy_shots = 0
	for b in bullets:
		if b.friendly: player_shots += 1
		else: enemy_shots += 1

func fire(at: Vector2, velocity: Vector2, friendly: bool, bug: bool = false, spine: bool = false) -> void:
	if shots_full(friendly): return
	var shot := {"p": at, "v": velocity, "friendly": friendly, "damage": profile.shot_damage() if friendly else 1}
	if spine:
		shot.spine = true
	if bug:
		shot.bug = true
		shot.age = 0.0
		shot.seed = rng.randf()*TAU
	add_bullet(shot)

## Hollow Moon projectiles: spinning crystal shards (Geode Mortar) and Regent scales.
func fire_crystal(at: Vector2, velocity: Vector2) -> void:
	if shots_full(false): return
	add_bullet({"p": at, "v": velocity, "friendly": false, "damage": 1, "crystal": true, "age": 0.0})

func fire_scale(at: Vector2, velocity: Vector2) -> void:
	if shots_full(false): return
	add_bullet({"p": at, "v": velocity, "friendly": false, "damage": 1, "scale": true, "age": 0.0})

func fire_missile() -> bool:
	if missiles <= 0 or state != "playing" or paused:
		return false
	var missile := {"p": player + Vector2(30, 0), "v": Vector2(430, 0), "friendly": true,
		"homing": true, "damage": 8.0, "life": 6.0}
	if not add_bullet(missile):
		return false
	missiles -= 1
	audio.play("missile_launch", 0.96 + randf() * 0.08)
	return true

func nearest_enemy(at: Vector2) -> Node2D:
	var closest: Node2D = null
	var distance := INF
	for enemy in enemies:
		# A boss whose weak point is shut is not a target: homing shots fly straight on instead of
		# circling its armour.
		if is_instance_valid(enemy) and enemy.kind == "boss" and not enemy.weak_open(): continue
		if is_instance_valid(enemy) and enemy.kind != "power" and enemy.on_screen() and enemy.position.distance_to(at) < distance:
			closest = enemy
			distance = enemy.position.distance_to(at)
	return closest
var cryo_aura := false
## Shots in a crowded wave only need the targets near their column. A 32 px
## sweep gets 16 px of extra reach on either side of its midpoint.
const HIT_COLUMN_WIDTH := 160.0
const HIT_COLUMN_PAD := 96.0
const HIT_COLUMNS := 8
var hit_columns: Array[Array] = []
var all_hit_indices := PackedInt32Array()

func update_bullets(delta: float) -> void:
	count_shots()
	cryo_aura = build.has("freeze")
	# Worked out once per frame instead of once per shot: the monsters player shots can hit, and
	# the Warden's live cockroaches (player shots squash them).
	var targets: Array[Node2D] = []
	for e in enemies:
		if e.kind != "power" and e.on_screen(): targets.append(e)
	# (sf144) Their centres and which are bosses, read once: in a swarm ~140 shots each test
	# ~20 monsters a frame, and most are rejected by the quick box test alone.
	hit_pos.resize(targets.size())
	hit_boss.resize(targets.size())
	if all_hit_indices.size() != targets.size():
		var old_size := all_hit_indices.size()
		all_hit_indices.resize(targets.size())
		for j in range(old_size, targets.size()): all_hit_indices[j] = j
	var crowded := targets.size() >= 8
	if crowded:
		if hit_columns.is_empty():
			for column in HIT_COLUMNS: hit_columns.append([])
		for column in hit_columns: column.clear()
	for j in range(targets.size()):
		hit_pos[j] = targets[j].position
		hit_boss[j] = 1 if targets[j].kind == "boss" else 0
		if crowded:
			var first := 0
			var last := HIT_COLUMNS - 1
			if hit_boss[j] == 0:
				first = hit_column(hit_pos[j].x - HIT_COLUMN_PAD)
				last = hit_column(hit_pos[j].x + HIT_COLUMN_PAD)
			for column in range(first, last + 1): hit_columns[column].append(j)
	var roaches: Array[Dictionary] = []
	# (sf130) Lamp wisps' fire orbs: a player shot sends one back.
	var fire_orbs: Array[Dictionary] = []
	for rb in bullets:
		if not rb.friendly and (rb.has("bug") or rb.has("puffer")): roaches.append(rb)
		if not rb.friendly and rb.has("pyreorb"): fire_orbs.append(rb)
	var djinn_rig: RefCounted = boss.djinn if is_instance_valid(boss) and boss.species == "djinn" else null
	var djinn_at: Vector2 = boss.position if djinn_rig != null else Vector2.ZERO
	var mirror = boss.mirror if is_instance_valid(boss) and boss.species == "mirror" and boss.mirror.phase == "image" else null
	var frost_radius := 0.0
	var frost_centre := Vector2.ZERO
	var wings: Array = []
	if mirror != null:
		frost_centre = boss.position + mirror.image_centre()
		if mirror.copy.has("freeze") or mirror.copy.has("cryocharge"):
			frost_radius = 82.0 + 30.0 * mirror.copy.lv("cryocharge")
	if is_instance_valid(boss) and boss.species == "mirror" and build.has("wingman"): wings = build.wing_points(player)
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		var previous: Vector2 = b.p
		# (sf135) Under an ice bomb's freeze monster shots hang where they are.
		b.life = b.get("life",6.0) - (delta if b.friendly or ice_time <= 0.0 else 0.0)
		if b.friendly:
			# Player shots only steer (lances, missiles) or ripple (Wraith orbs); the monster shot
			# types below never apply to them.
			if b.has("lance"):
				# Seraph lances curve gently toward the nearest target (boss: its weak point).
				var mark := nearest_enemy(b.p)
				if mark != null and mark.position.x > b.p.x - 40:
					var aim_at: Vector2 = mark.eye_position() if mark.kind == "boss" else mark.position
					b.v = b.v.lerp((aim_at - b.p).normalized() * 760.0, minf(1.0, delta * 3.2))
			elif b.has("homing"):
				var target := nearest_enemy(b.p)
				if target != null:
					var aim_point: Vector2 = target.eye_position() if target.kind == "boss" else target.position
					b.v = b.v.lerp((aim_point - b.p).normalized() * 520.0, minf(1.0, delta * 5.0))
			var flight_delta := delta
			if frost_radius > 0.0 and b.p.distance_squared_to(frost_centre) < frost_radius * frost_radius:
				flight_delta *= 0.65 if mirror.copy.has("freeze") else 0.80
			b.p += b.v * flight_delta
			if b.has("homing"):
				# (sf85) Its trail: the last few places its exhaust was.
				var tr: PackedVector2Array = b.get("trail", PackedVector2Array())
				tr.append(b.p - (b.v as Vector2).normalized() * (13.0 if b.get("seeker", false) else 20.0))
				if tr.size() > (4 if Quality.low else 8): tr.remove_at(0)
				b.trail = tr
			if b.has("kink"):
				b.kink_life = float(b.kink_life) - delta
				if b.kink_life <= 0.0:
					b.erase("kink")
					b.erase("kink_life")
			if b.has("wave"):
				# Wraith orbs ripple around the lane they were fired in.
				b.age += delta
				b.p.y = b.y0 + sin(b.age * 11.0) * b.wave * minf(1.0, b.age * 5.0)
		else:
			# Cryo Rounds: monster shots near the ship move (and tick) 30% slower.
			var cold: bool = cryo_aura and b.p.distance_squared_to(player) < CRYO_AURA * CRYO_AURA
			move_monster_shot(b, world_delta(delta) * (0.7 if cold else 1.0))
		var consumed := false
		if b.friendly and not b.has("pyreorb"):
			# (sf130) Return fire: a shot that meets the Pyre Djinn's orb, or a lamp wisp's, bats it back.
			if djinn_rig != null and djinn_rig.parry(previous - djinn_at, b.p - djinn_at, not b.get("dim", false)): consumed = true
			for fo in fire_orbs:
				if consumed: break
				if not fo.friendly and Geometry2D.get_closest_point_to_segment(fo.p, previous, b.p).distance_to(fo.p) < PyreArt.ORB_R + 6.0:
					fo.friendly = true
					player_shots += 1
					enemy_shots -= 1
					fo.v = -(fo.v as Vector2).normalized() * PyreArt.ORB_RETURN
					fo.damage = PyreArt.ORB_DAMAGE
					fo.erase("_look")
					fo.life = 3.0
					audio.play("zap", 1.8, -6.0)
					consumed = true
		if consumed:
			pass
		elif b.friendly:
			if not targets.is_empty(): consumed = shot_hits(b, previous, targets)
			if not consumed and not roaches.is_empty():
				# Player shots squash the Warden's cockroaches.
				for roach in roaches:
					var size: float = 12.0 + float(roach.get("extra", 0.0))
					if not roach.get("dead", false) and Geometry2D.get_closest_point_to_segment(roach.p, previous, b.p).distance_to(roach.p) < size:
						squash(roach)
						consumed = true
						break
		elif b.get("dead", false):
			consumed = true
		elif b.has("flak"):
			pass  # A lobbed flak shell flies over the ship; only its shrapnel hurts.
		elif b.has("tornado"):
			# The funnel hurts along its whole height (it keeps going after a hit).
			if tornado_hits(b, player): damage_player(HIT_NORMAL)
		elif b.get("mirrorshot", false):
			if not b.mirror_pierce or b.mirror_chain > 0:
				for wing: Vector2 in wings:
					if Geometry2D.get_closest_point_to_segment(wing, previous, b.p).distance_squared_to(wing) > 13.0 * 13.0: continue
					if b.mirror_chain > 0 and wing.distance_to(player) <= 66.0 + 12.0 * int(b.mirror_chain):
						arcs.append({"a":wing,"b":player,"life":0.16,"seed":rng.randf()*10.0,"by":"chain"})
						damage_player(HIT_LIGHT)
						b.mirror_chain = 0
					consumed = not b.mirror_pierce
					break
			var tail: Vector2 = previous - (b.v as Vector2).normalized() * float(b.burn_tail)
			var nearest := Geometry2D.get_closest_point_to_segment(player, tail, b.p)
			if not consumed and nearest.distance_to(player) < ship_pad(12) + float(b.mirror_radius):
				damage_player(shot_hit(b))
				consumed = true
			elif not consumed and b.charged and b.mirror_chain > 0 and nearest.distance_to(player) < ship_pad(12) + float(b.mirror_radius) + 6.0 * int(b.mirror_chain):
				arcs.append({"a":nearest,"b":player,"life":0.16,"seed":rng.randf()*10.0,"by":"chain"})
				damage_player(HIT_LIGHT)
				consumed = true
		else:
			var closest := Geometry2D.get_closest_point_to_segment(player, previous, b.p)
			if closest.distance_to(player) < ship_pad(18) + b.get("extra", 0.0):
				damage_player(shot_hit(b))
				if b.get("rock", false): shatter_rock(b)
				consumed = true
			elif convoy != null and b.get("convoy_shell", false) and ice_time <= 0.0 and convoy.shell_hits_calf(previous, b.p):
				convoy.take_hit(self)
				consumed = true
		if consumed or b.life<=0 or b.p.x < (-90 if b.has("tornado") else -40) or b.p.x > (1300 if b.friendly else 1400) or (b.p.y < 75 and not b.has("g")) or b.p.y < -600 or b.p.y > 660:
			bullets.remove_at(i)
			if b.friendly: player_shots -= 1
			else: enemy_shots -= 1
	update_core_lanes(delta)
	update_storm(delta)

## Is `at` inside a tornado's funnel (wide at the top, narrow at the base)?
func tornado_hits(b: Dictionary, at: Vector2) -> bool:
	var grow: float = SilkArt.tornado_grow(b.age)
	if grow < 0.6: return false
	var local: Vector2 = at - b.p
	var half: float = SilkArt.TORNADO_HALF * grow
	if absf(local.y) > half + ship_pad(10): return false
	var t: float = clampf((half - local.y) / (2.0 * half), 0.0, 1.0)
	var center: float = SilkArt.tornado_bend(b.age, b.seed, t)
	return absf(local.x - center) < SilkArt.tornado_width(clampf(local.y, -half, half), grow) * 0.85 + ship_pad(12)

## Moves one monster shot by its type (bugs, spores, darts, rocks, drills...).
func move_monster_shot(b: Dictionary, delta: float) -> void:
	var pace := 1.0
	if b.get("crystal", false) or b.get("scale", false):
		b.age += delta
	if b.get("poison", false):
		# Poison motes drift with a slow wobble.
		b.age += delta
		b.p.y += sin(b.age * 2.2 + float(b.seed)) * 22.0 * delta
	if b.get("bug", false):
		# Bugs squeeze out of the hole slowly, then scurry at full speed.
		b.age += delta
		pace = lerpf(0.3, 1.0, smoothstep(0.0, 0.3, b.age))
		# Cockroaches zig-zag as they scurry.
		b.p += b.v.orthogonal().normalized() * cos(b.age * 15.0 + b.seed) * 120.0 * delta * pace
	b.p += b.v * delta * pace
	if b.get("mirrorshot", false):
		MirrorRig.Loadout.move_bolt(b, delta, player, stealth <= 0)
	elif b.get("spore", false):
		# Spores drift on a slow wobble.
		b.age += delta
		b.p += b.v.orthogonal().normalized() * cos(b.age * 5.0 + b.twist) * 45.0 * delta
	elif b.get("web", false) or b.get("glim", false) or b.get("shard", false) or b.get("lightbolt", false) or b.get("lava", false) or b.get("fireball", false) or b.get("frag", false) or b.get("snowfrag", false) or b.get("icicle", false) or b.get("iceshard", false) or b.get("bioorb", false) or b.get("feather", false) or b.get("cinder", false) or b.get("hail", false) or b.get("frostbit", false):
		b.age += delta
	elif b.get("dart", false):
		# Darts turn toward the ship, slowly (a stream from the Mirror Swarm's mouth flies straight).
		b.age += delta
		# Seeker missiles with a "home" time stop steering after it.
		if not b.get("straight", false) and b.age < b.get("home", 1e9):
			var want: Vector2 = (player - b.p).normalized()
			var turn := clampf(b.v.angle_to(want), -1.6 * delta, 1.6 * delta)
			b.v = b.v.rotated(turn).normalized() * minf(300.0, b.v.length() + 90.0 * delta)
	elif b.get("flak", false):
		# A flak shell bursts into a ring of shrapnel when its fuse runs out.
		b.age += delta
		if b.age >= float(b.fuse):
			b.dead = true
			for j in range(8):
				var d := Vector2.from_angle(j * TAU / 8.0 + 0.2)
				add_bullet({"p": b.p + d * 6.0, "v": d * 230.0, "friendly": false, "damage": 1, "shrapnel": true, "life": 1.1})
			burst(b.p, Color("ffb060"), 8)
	elif b.get("bubble", false):
		# Small sideways oscillation about the heading chosen at launch.
		b.age += delta
		b.p += (b.v as Vector2).normalized().orthogonal() * sin(b.age * 3.0 + float(b.seed)) * 18.0 * delta
	elif b.get("tornado", false):
		# Tornadoes weave a little around their lane as they twist across.
		b.age += delta
		b.p.y = b.lane_y + sin(b.age * 1.6 + b.seed) * 38.0
	elif b.get("puffer", false):
		# Pufferfish waggle as they swim, slow down and swell up (a bigger target, and harder to
		# slip past); a swollen one about to burst shivers first.
		b.age += delta
		b.p += b.v.orthogonal().normalized() * sin(b.age * 7.0 + b.seed) * 28.0 * delta
		b.v *= 1.0 - 0.25 * delta
		b.extra = 10.0 * smoothstep(0.25, 0.9, b.age)
		if b.pops and b.age >= PUFFER_POP:
			pop_puffer(b)
	elif b.get("webnet", false):
		# It swings into its lane and spreads out as it flies.
		b.age += delta
		b.p.y = lerpf(b.p.y, b.lane_y, minf(1.0, delta * 7.0))
		b.extra = minf(28.0 if b.get("cage", false) else 46.0, b.age * 130.0)
	elif b.get("rock", false):
		b.age += delta
		if b.v.y > 0.0 and b.p.y >= b.goal_y:
			shatter_rock(b)
			b.dead = true
	elif b.get("petal", false):
		# (sf105) A petal blade curves out, then flies back to the Thornmantis.
		b.age += delta
		if b.age < float(b.ret):
			b.v = b.v.rotated(float(b.spin) * delta)
		else:
			var home: Vector2 = b.home
			b.v = b.v.lerp((home - b.p).normalized() * 470.0, minf(1.0, delta * 3.0))
			if b.p.distance_to(home) < 40.0: b.dead = true
	elif b.get("pollen", false):
		# Pollen drifts out and slows.
		b.age += delta
		b.v *= 1.0 - 0.55 * delta
	elif b.get("pitseed", false):
		b.age += delta
	elif b.get("chainshot", false) or b.get("snapbubble", false) or b.get("fennote", false) or b.get("fenhail", false) or b.get("fenshard", false):
		b.age += delta
	elif b.get("yardspark", false) or b.get("scrapnut", false) or b.get("icechunk", false) or b.get("glassglob", false) or b.get("pyreorb", false):
		b.age += delta
	elif b.get("ballspark", false):
		# (sf126) A tesla buoy's ball of lightning drifts after the ship.
		b.age += delta
		if stealth <= 0: b.v = b.v.lerp((player - b.p).normalized() * 125.0, minf(1.0, delta * 1.1))
	elif b.get("thornpod", false):
		b.age += delta
		if b.v.y > 0.0 and b.p.y >= b.goal_y:
			b.dead = true
			burst(b.p, Color("c8e080"), 10)
			for j in range(6):
				var d := Vector2.from_angle(j * TAU / 6.0 + 0.26)
				add_bullet({"p": b.p + d * 8.0, "v": d * 250.0, "friendly": false, "damage": 1, "thorn": true, "life": 1.4})
	elif b.get("shard", false):
		b.age += delta
		if b.has("goal_t") and b.age >= b.goal_t:
			land_shard(b)
			b.dead = true
	if b.has("g"):
		b.v.y += b.g * delta
	if b.get("debris", false):
		b.v.y += 820.0 * delta
		b.age += delta
	elif b.get("moonlet", false):
		# Slung moonlets curve after the ship, slowly.
		b.age += delta
		var want_m: Vector2 = (player - b.p).normalized()
		var turn_m := clampf(b.v.angle_to(want_m), -1.1 * delta, 1.1 * delta)
		if b.age < 2.2: b.v = b.v.rotated(turn_m)
	elif b.get("drill", false):
		# Launched drills turn toward the ship, but only slowly. (sf104: DRILL STORM's turn faster,
		# a pincer's after a moment's flight, and its closing wall flies straight.)
		b.age += delta
		if not b.get("straight", false) and b.age >= float(b.get("hold", 0.0)):
			var want: Vector2 = (player - b.p).normalized()
			var rate: float = b.get("turn", 1.7)
			var turn := clampf(b.v.angle_to(want), -rate * delta, rate * delta)
			b.v = b.v.rotated(turn).normalized() * minf(420.0, b.v.length() + 120.0 * delta)
	if b.has("wave"):
		b.age += delta
		b.p.y = b.y0 + sin(b.age * 11.0) * b.wave * minf(1.0, b.age * 5.0)

func hit_column(x: float) -> int:
	return clampi(floori(x / HIT_COLUMN_WIDTH), 0, HIT_COLUMNS - 1)

## The broad phase keeps spawn order, including bosses, for piercing and ricochet.
func shot_hits(b: Dictionary, previous: Vector2, targets: Array[Node2D]) -> bool:
	# The shot's swept box, for a quick reject before the exact shape test.
	var lo := Vector2(minf(previous.x, b.p.x), minf(previous.y, b.p.y))
	var hi := Vector2(maxf(previous.x, b.p.x), maxf(previous.y, b.p.y))
	var candidates: Variant = all_hit_indices
	if targets.size() >= 8 and hi.x - lo.x <= 32.0:
		candidates = hit_columns[hit_column((lo.x + hi.x) * 0.5)]
	for j: int in candidates:
		if hit_boss[j] == 0:
			# Every monster's hit shape fits within 80 px of its centre.
			var hc: Vector2 = hit_pos[j]
			if lo.x > hc.x + 80.0 or hi.x < hc.x - 80.0 or lo.y > hc.y + 80.0 or hi.y < hc.y - 80.0: continue
		var e: Node2D = targets[j]
		if e.is_queued_for_deletion(): continue
		if hit_boss[j] == 1:
			if e.species == "mirror" and e.mirror.shoot_drone(previous - e.position, b.p - e.position):
				burst(b.p, Color("c8d8ff"), 6)
				return true
			if e.species == "mammoth" and not e.weak_hit(previous, b.p):
				# Its crystal is the weak point; the rest of it is shaggy armour that stops shots.
				var mr: RefCounted = e.mammoth
				if mr.blocks(previous - e.position, b.p - e.position):
					burst(b.p, Color("c8e8ff"), 3)
					add_impact(b.p, "block", b.v)
					return true
				continue
			if e.species == "colossus" and e.colossus.knees_open() and e.weak_hit(previous, b.p):
				# (sf89) Its knees are its weak points while it stands: full damage, and the knee
				# cracks; a broken knee drops it, baring its chest.
				on_hit(e, b)
				hurt_enemy(e, b.damage)
				var hit_knee: int = e.colossus.knee_strike(previous - e.position, b.p - e.position, float(b.damage))
				burst(b.p, Color("ffd090"), 12 if hit_knee == 2 else 3)
				return true
			if e.species == "colossus" and not e.weak_hit(previous, b.p):
				# The rest of it is armour.
				if e.colossus.shoot(previous - e.position, b.p - e.position, float(b.damage)) == 0: continue
				burst(b.p, Color("b0b8c0"), 3)
				add_impact(b.p, "block", b.v)
				return true
			if e.species == "phoenix" and not e.weak_hit(previous, b.p):
				# Its burning body burns up shots; they pass through its wings.
				if e.phoenix.blocks(previous - e.position, b.p - e.position):
					burst(b.p, Color("ffc070"), 3)
					add_impact(b.p, "block", b.v)
					return true
				continue
			if e.species == "leviathan" and not e.weak_hit(previous, b.p):
				# Its armour: plates crack and break; the rest of its body stops the shot.
				var struck: int = e.leviathan.shoot(previous - e.position, b.p - e.position, float(b.damage))
				if struck == 0: continue
				burst(b.p, Color("ffb0c8") if struck == 2 else Color("a8d8e8"), 3 if struck != 2 else 12)
				if struck > 2: add_impact(b.p, "block", b.v)
				if struck <= 2:
					on_hit(e, b)
					# A shot that cracks a plate still wounds it a little (every hit counts).
					var lev: RefCounted = e.leviathan
					lev.chip += float(b.damage) * lev.PLATE_CHIP
					if lev.chip >= 1.0:
						var whole := int(lev.chip)
						lev.chip -= whole
						hurt_enemy(e, whole)
				return true
			# Only the weak point takes damage (the Warden's eye, the Bloatmaw's horn...).
			if e.weak_hit(previous, b.p):
				on_hit(e, b)
				# The Leviathan's bared flesh takes half as much again.
				# (The Leviathan's bare flesh took 1.5× until sf71, rounded up, so every 35–60% extra
				# projectile dealt a full point or more; with all ten wounds open it melted.)
				hurt_enemy(e, core_hit_damage(e, b.damage), &"critical_core" if b.get("crit", false) else &"")
				return true
			continue
		if not e.body_hit(previous, b.p, 4): continue
		# A piercing or ricocheting shot hits each monster once.
		if b.has("hits") and b.hits.has(e.get_instance_id()): continue
		if b.get("pierce", false) or (b.get("shell", false) and not e.kind in MEDIUM_KINDS):
			# Bastion shells punch through small monsters, Piercing Rounds through any
			# monster (each one once).
			b.hits.append(e.get_instance_id())
			on_hit(e, b)
			hurt_enemy(e, b.damage)
			# (Piercing and Ricochet together: it goes through, then turns toward the next one.)
			if int(b.get("bounce", 0)) > 0: ricochet(b, b.p)
			continue
		if int(b.get("bounce", 0)) > 0:
			# Ricochet: the shot bounces on to the next monster.
			if not b.has("hits"): b.hits = []
			b.hits.append(e.get_instance_id())
			var from_here: Vector2 = b.p
			on_hit(e, b)
			hurt_enemy(e, b.damage)
			return not ricochet(b, from_here)
		on_hit(e, b)
		hurt_enemy(e, b.damage)
		return true
	return false

## --- skills --------------------------------------------------------------------------------
func unavailable_supplies() -> Array:
	var unavailable := []
	if missiles + 3 > T.MISSILE_CAP: unavailable.append("rockets")
	if laser >= MAX_LASERS: unavailable.append("capacitor")
	if shields >= FLIGHT_SHIELD_CAP: unavailable.append("shieldcell")
	if bombs >= FLIGHT_BOMB_CAP: unavailable.append("bombbay")
	if ices >= FLIGHT_ICE_CAP: unavailable.append("cryocharge")
	return unavailable

func open_draft() -> void:
	var before_final := stage == 4 and state == "transition" and not (daily or tower or boss_rush or duel or bool(get("preview_sim")))
	var context := {"unavailable": unavailable_supplies(), "before_final": before_final}
	# (sf140) The daily run's first pick: today's two skills (not drawn from the run's rng).
	if not daily_offer.is_empty():
		var today: Array = daily_offer.filter(func(id): return build.offerable(id, context))
		daily_offer = []
		if not today.is_empty():
			open_offer(today, "TODAY'S SKILLS", true)
			return
	var offer: Array = build.offer(rng, 3, context)
	# (sf116) The Boss Rush's picks: the week's own three offers, in turn.
	var rush_pick := boss_rush and rush_offer_i < rush_offers.size()
	if rush_pick:
		var weekly: Array = rush_offers[rush_offer_i].filter(func(id): return build.offerable(id, context))
		if not weekly.is_empty(): offer = weekly
		rush_offer_i += 1
	if offer.is_empty():
		build.pending = 0
		return
	var title := "BOSS DOWN" if boss_sector() else "BARRAGE SURVIVED"
	if rush_pick: title = "BOSS RUSH  ·  PICK %d OF %d" % [rush_offer_i, rush_offers.size()]
	open_offer(offer, title, build.pending_boss > 0 or rush_pick)

func open_offer(offer: Array, title: String, titled: bool) -> void:
	drafting = true
	draft_wait = 0.0
	audio.play("levelup")
	draft.boss_title = title
	draft.first_time = coach != null and coach.take("draft")
	draft.open(offer, build, titled)
	queue_redraw()

func on_skill_picked(id: String) -> void:
	drafting = false
	if id in Skills.SUPPLIES and id in unavailable_supplies(): return
	var forms: String = build.completes(id)
	# (sf172) A pick that completes a fusion has its own sound.
	audio.play("pick" if forms.is_empty() else "fusion")
	if not build.take(id): return
	# (sf92) The pick completes a fusion: its cue (the two skills' colours spiral in, a flash).
	if not forms.is_empty():
		fusion_cue = {"id": forms, "t": 0.0}
		burst(player, FUSION_COL, 24)
	match id:
		"plating": repair(HP_PER_HULL)
		"rockets": missiles += 3
		"capacitor": laser += 1
		"shieldcell": shields += 1
		"bombbay": bombs += 1
		"cryocharge": ices += 1
	burst(player, Skills.KIND_COLORS[Skills.SKILLS[id].kind], 16)
	invincible = maxf(invincible, 0.8)
	# (sf85) A brief cue on the ship: a companion arriving, a ring in the skill's colour.
	pick_cue = {"id": id, "t": 0.0}
	queue_redraw()

## Elemental effects of a friendly hit on `e`.
func on_hit(e: Node2D, b: Dictionary) -> void:
	shot_impact(b)
	if b.get("homing", false) and not b.get("seeker", false): return
	if build.has("burn"):
		# Incendiary: a stack per hit, capped, the burn refreshed.
		e.burn = T.BURN_TIME
		e.burn_stacks = mini(e.burn_stacks + 1, build.burn_stacks())
		# WILDFIRE: a shot that has bounced lands WILDFIRE_STACKS stacks at once (a boss: one more).
		if b.get("bounced", false) and build.fusion("wildfire"):
			e.burn_stacks = mini(e.burn_stacks + (1 if e.kind == "boss" else T.WILDFIRE_STACKS - 1), build.burn_stacks())
	if build.has("freeze") and e.kind != "boss":
		e.chill = T.CHILL_TIME
	if build.chain_chance() > 0.0 and e.kind != "boss" and ((b.get("spread", false) and build.fusion("forked_arc")) or rng.randf() < build.chain_chance()):
		# Arc Lightning: it leaps from monster to monster, each jump weaker, never back to one it
		# struck (the arcs' own hits start no new arcs: they are not shots).
		var dmg: float = float(b.get("damage", 1.0)) * T.CHAIN_FIRST
		if arc_on(e, dmg, build.chain_targets(), &"chain"):
			audio.play("shock", 0.94 + randf() * 0.12)
const NOVA_TIME := 0.45
## Burning monsters that died with WILDFIRE (their bursts start next frame, a few at a time).
var wildfire_queue: Array[Vector2] = []
## The shield broke with REFLECTOR: turn the shots near the ship back (next frame).
var reflect_pending := false
var comet_rammed := {}
var comet_drop := 0.0

func clear_fusions() -> void:
	wildfire_queue.clear()
	fusion_rings.clear()
	reflect_pending = false
	comet_trail.clear()
	comet_rammed.clear()
	fusion_cue = {}

## An ordinary monster shot (not a rock, web net, tornado or flak): what orbiters, the turret and
## the fusions may stop or turn back.
func ordinary_shot(bb: Dictionary) -> bool:
	if bb.friendly or bb.get("dead", false): return false
	if bb.get("rock", false) or bb.get("webnet", false) or bb.get("tornado", false) or bb.get("flak", false): return false
	return shot_hit(bb) == HIT_LIGHT

func kill_shot(bb: Dictionary, col: Color) -> void:
	bb.dead = true
	if bb.get("bug", false) or bb.get("puffer", false): squash(bb)
	else: burst(bb.p, col, 3)

## A point a time-limited per-monster effect may hit again after (meta, on the game's clock).
func ready_again(e: Node2D, key: String, every: float) -> bool:
	if elapsed < float(e.get_meta(key, -99.0)): return false
	e.set_meta(key, elapsed + every)
	return true

func update_fusions(delta: float) -> void:
	if build.fusion("tesla"): update_tesla(delta)
	if not wildfire_queue.is_empty(): wildfire_bursts()
	if reflect_pending:
		reflect_pending = false
		reflect_pulse()
	if not comet_trail.is_empty(): update_comet_trail(delta)
	for i in range(fusion_rings.size() - 1, -1, -1):
		fusion_rings[i].t += delta
		if fusion_rings[i].t >= ring_life(fusion_rings[i]): fusion_rings.remove_at(i)
	if not fusion_cue.is_empty():
		fusion_cue.t += delta
		if fusion_cue.t >= FUSION_CUE: fusion_cue = {}

## TESLA RING: the ring zaps what touches it, stops shots crossing it, and arcs out.
func update_tesla(delta: float) -> void:
	var r := build.orbit_radius()
	var dmg := float(profile.shot_damage())
	for e in enemies:
		if not is_instance_valid(e) or e.kind in ["power", "boss"] or not e.on_screen() or e.hp <= 0: continue
		var d: float = e.position.distance_to(player)
		if absf(d - r) < e.radius + 8.0 and ready_again(e, "tesla_at", 0.3):
			deferred_hits.append([e, T.TESLA_TOUCH * dmg])
			arcs.append({"a": player + (e.position - player).normalized() * r, "b": e.position, "life": 0.12, "seed": rng.randf() * 10.0, "by": "tesla"})
	for bb in bullets:
		if not ordinary_shot(bb): continue
		if absf(bb.p.distance_to(player) - r) < 9.0: kill_shot(bb, Color("bfeaff"))
	build.tesla_timer -= delta
	if build.tesla_timer > 0.0: return
	var target: Node2D = null
	var aim := Vector2.ZERO
	var best := T.TESLA_REACH
	for e in enemies:
		if not is_instance_valid(e) or e.kind == "power" or not e.on_screen() or e.hp <= 0: continue
		if e.kind == "boss" and not e.weak_open(): continue
		var at: Vector2 = e.eye_position() if e.kind == "boss" else e.position
		var d2: float = at.distance_to(player) - (120.0 if e.kind == "boss" else 0.0)
		if d2 < best:
			best = d2
			target = e
			aim = at
	if target == null:
		build.tesla_timer = 0.15
		return
	build.tesla_timer = T.TESLA_EVERY[build.lv("chain")]
	var from := player + (aim - player).normalized() * r
	deferred_hits.append([target, core_hit_damage(target, T.TESLA_ARC * dmg)])
	arcs.append({"a": from, "b": aim, "life": 0.22, "seed": rng.randf() * 10.0, "by": "tesla"})
	if target.kind != "boss": arc_on(target, T.TESLA_ARC * dmg * T.CHAIN_FALLOFF, build.chain_targets())
	audio.play("tesla", 0.95 + randf() * 0.1)

## Arc Lightning's jumps, from monster `e` on (each weaker, never back to one already struck).
func arc_on(e: Node2D, dmg: float, jumps: int, source: StringName = &"") -> bool:
	# Damage is applied after the volley. Snapshot eligible neighbours once
	# for this chain and keep them in spawn order to resolve distance ties.
	var neighbours: Array[Node2D] = []
	var centres := PackedVector2Array()
	for other in enemies:
		if other == e or not is_instance_valid(other) or other.hp <= 0: continue
		if other.kind == "power" or other.kind == "boss" or not other.on_screen(): continue
		neighbours.append(other)
		centres.append(other.position)
	var at: Vector2 = e.position
	var connected := false
	for j in range(jumps):
		var best_index := -1
		var best := T.CHAIN_RANGE * T.CHAIN_RANGE
		for i in centres.size():
			var d := centres[i].distance_squared_to(at)
			if d < best:
				best = d
				best_index = i
		if best_index < 0: break
		connected = true
		var target := neighbours[best_index]
		var end := centres[best_index]
		centres[best_index] = Vector2.INF
		deferred_hits.append([target, dmg, source])
		arcs.append({"a": at, "b": end, "life": 0.2, "seed": rng.randf() * 10.0, "by": "chain"})
		at = end
		dmg *= T.CHAIN_FALLOFF
	return connected

## WILDFIRE: each burning monster that died bursts into flame and sets everything near it ablaze.
func wildfire_bursts() -> void:
	var n := 0
	var dmg := float(profile.shot_damage())
	while not wildfire_queue.is_empty() and n < T.WILDFIRE_PER_FRAME:
		var at: Vector2 = wildfire_queue.pop_front()
		n += 1
		fusion_rings.append({"p": at, "t": 0.0, "kind": "fire", "by": "wildfire"})
		burst(at, Color(1.0, 0.55, 0.2), 10)
		for e in enemies:
			if not is_instance_valid(e) or e.kind == "power" or e.hp <= 0: continue
			if e.kind == "boss":
				if e.weak_open() and e.eye_position().distance_to(at) < T.WILDFIRE_RADIUS + 60.0:
					e.burn = T.BURN_TIME
					e.burn_stacks = mini(e.burn_stacks + T.WILDFIRE_BOSS, build.burn_stacks())
				continue
			if e.position.distance_to(at) < T.WILDFIRE_RADIUS + e.radius and e.on_screen():
				e.burn = T.BURN_TIME
				e.burn_stacks = mini(e.burn_stacks + T.WILDFIRE_STACKS, build.burn_stacks())
				deferred_hits.append([e, T.WILDFIRE_HIT * dmg])
	if n > 0: audio.play("wildfire", 0.92 + randf() * 0.16)
	# (A long chain never builds up a backlog.)
	if wildfire_queue.size() > 12: wildfire_queue.resize(12)

## REFLECTOR: where a turned-back shot goes: a boss's open weak point or the nearest monster.
func reflect_aim(from: Vector2) -> Vector2:
	var best := INF
	var aim := from + Vector2(400, 0)
	for e in enemies:
		if not is_instance_valid(e) or e.kind == "power" or not e.on_screen() or e.hp <= 0: continue
		if e.kind == "boss" and not e.weak_open(): continue
		var at: Vector2 = e.eye_position() if e.kind == "boss" else e.position
		var d: float = at.distance_to(from)
		if d < best:
			best = d
			aim = at
	return aim

## Turns a monster's shot back: it is replaced by one of the ship's, aimed at a monster.
func reflect_shot(bb: Dictionary) -> void:
	bb.dead = true
	if bb.get("bug", false) or bb.get("puffer", false): squash(bb)
	var dir: Vector2 = (reflect_aim(bb.p) - bb.p).normalized()
	add_shot(bb.p, dir * T.REFLECT_SPEED, {"reflected": true}, T.REFLECT_SHARE)
	add_impact(bb.p, "bounce", dir)

## The shield broke: every ordinary shot near the ship is turned back.
func reflect_pulse() -> void:
	fusion_rings.append({"p": player, "t": 0.0, "kind": "reflect", "by": "reflector"})
	audio.play("reflect")
	var near := []
	for bb in bullets:
		if ordinary_shot(bb) and bb.p.distance_to(player) <= T.REFLECT_PULSE: near.append(bb)
	near.sort_custom(func(a, b): return a.p.distance_to(player) < b.p.distance_to(player))
	for k in range(mini(near.size(), T.REFLECT_MAX)): reflect_shot(near[k])

## COMET, each step of a dash: the trail, the ram, and the shots it smashes.
func comet_step(delta: float, from: Vector2) -> void:
	comet_drop -= delta
	if comet_drop <= 0.0:
		comet_drop = 0.018
		comet_trail.append({"p": player, "life": T.COMET_TRAIL})
		if comet_trail.size() > 70: comet_trail.pop_front()
	var reach := ship_pad(T.COMET_RADIUS)
	for e in enemies:
		if not is_instance_valid(e) or e.kind in ["power", "boss"] or not e.on_screen() or e.hp <= 0: continue
		if comet_rammed.has(e.get_instance_id()): continue
		if e.body_hit(from, player, reach):
			comet_rammed[e.get_instance_id()] = true
			deferred_hits.append([e, T.COMET_RAM * profile.shot_damage()])
			burst(e.position, Color(1.0, 0.7, 0.3), 8)
	for bb in bullets:
		if ordinary_shot(bb) and Geometry2D.get_closest_point_to_segment(bb.p, from, player).distance_to(bb.p) < reach + 6.0:
			kill_shot(bb, Color(1.0, 0.75, 0.4))

## COMET's trail burns what crosses it while it fades.
func update_comet_trail(delta: float) -> void:
	for i in range(comet_trail.size() - 1, -1, -1):
		comet_trail[i].life -= delta
		if comet_trail[i].life <= 0.0: comet_trail.remove_at(i)
	if comet_trail.is_empty(): return
	var dmg := T.COMET_BURN * profile.shot_damage()
	for e in enemies:
		if not is_instance_valid(e) or e.kind in ["power", "boss"] or not e.on_screen() or e.hp <= 0: continue
		for tp in comet_trail:
			if tp.p.distance_to(e.position) < 20.0 + e.radius * 0.6:
				if ready_again(e, "comet_at", 0.3):
					deferred_hits.append([e, dmg])
					if build.has("burn"):
						e.burn = T.BURN_TIME
						e.burn_stacks = mini(e.burn_stacks + 1, build.burn_stacks())
				break

## WILDFIRE's bursts and REFLECTOR's pulse.
## (A surge's closing sweep lasts longer than a burst.)
func ring_life(ring: Dictionary) -> float:
	return 0.9 if ring.kind == "clear" else NOVA_TIME

## POINT DEFENCE (sf69; it replaced Rear Gun, whose rear threats were too rare): the turret turns
## to the nearest threat around the ship. An ordinary enemy shot within TURRET_SHOT_RANGE is shot
## down; otherwise the nearest monster within TURRET_RANGE (a boss only at its open weak point)
## takes a bolt at TURRET_SHARE of a shot.
func update_turret(delta: float) -> void:
	if build.turret_interval() <= 0.0: return
	build.turret_timer -= delta
	if build.turret_timer > 0.0: return
	var near_shot = null
	var best := T.TURRET_SHOT_RANGE
	for bb in bullets:
		if bb.friendly or bb.get("dead", false) or shot_hit(bb) != HIT_LIGHT or bb.has("tornado") or bb.has("flak"): continue
		var d: float = bb.p.distance_to(player)
		if d < best:
			best = d
			near_shot = bb
	if near_shot != null:
		build.turret_angle = (near_shot.p - player).angle()
		if build.fusion("reflector"):
			# REFLECTOR: the shot is turned back at a monster instead.
			reflect_shot(near_shot)
			build.turret_timer = build.turret_interval()
			return
		near_shot.dead = true
		if near_shot.get("bug", false) or near_shot.get("puffer", false): squash(near_shot)
		arcs.append({"a": player + Vector2.from_angle(build.turret_angle) * 14.0, "b": near_shot.p, "life": 0.12, "seed": rng.randf() * 10.0, "by": "turret"})
		burst(near_shot.p, Color("9ff0ff"), 4)
		build.turret_timer = build.turret_interval()
		return
	var target: Node2D = null
	var aim := Vector2.ZERO
	best = T.TURRET_RANGE
	for e in enemies:
		if not is_instance_valid(e) or e.kind == "power" or not e.on_screen(): continue
		if e.kind == "boss" and not e.weak_open(): continue
		var at: Vector2 = e.eye_position() if e.kind == "boss" else e.position
		var d: float = at.distance_to(player)
		if d < best:
			best = d
			target = e
			aim = at
	if target == null:
		build.turret_timer = 0.1
		return
	var dir := (aim - player).normalized()
	build.turret_angle = dir.angle()
	add_shot(player + dir * 16.0, dir * 950.0, {"turret": true}, T.TURRET_SHARE)
	build.turret_timer = build.turret_interval()

## Sends a ricocheting shot on to the nearest other monster. False if there is none.
func ricochet(b: Dictionary, from: Vector2) -> bool:
	var best: Node2D = null
	var best_d := 460.0
	for other in enemies:
		if not is_instance_valid(other) or other.kind in ["power", "boss"] or not other.on_screen(): continue
		if b.hits.has(other.get_instance_id()) or other.hp <= 0: continue
		var d: float = other.position.distance_to(from)
		if d < best_d:
			best = other
			best_d = d
	if best == null: return false
	b.v = (best.position - from).normalized() * maxf(700.0, b.v.length())
	b.damage = float(b.damage) * T.RICOCHET_FALLOFF
	b.bounce = int(b.bounce) - 1
	b.bounced = true
	burst(from, Color("ffe8a0"), 3)
	# (sf85) A bounce spark, and the trail bends there for a moment.
	b.kink = from
	b.kink_life = 0.14
	add_impact(from, "bounce", b.v)
	return true

## Companions and status effects, every frame.
func update_skills(delta: float) -> void:
	build.tick(delta)
	# Orbiters hit monsters they touch and swallow ordinary enemy shots.
	var orbs: Array = build.orbit_points(player)
	for o in orbs:
		for e in enemies:
			if not is_instance_valid(e) or e.kind in ["power", "boss"] or not e.on_screen(): continue
			e.orbit_cd = maxf(0.0, e.orbit_cd - delta)
			if e.orbit_cd <= 0.0 and e.body_hit(o, o, 12.0):
				e.orbit_cd = 0.3
				deferred_hits.append([e, 1])
		for bb in bullets:
			if bb.friendly or bb.get("dead", false) or bb.get("rock", false) or bb.get("webnet", false) or bb.get("tornado", false): continue
			if bb.p.distance_to(o) < 16.0:
				bb.dead = true
				if bb.get("bug", false) or bb.get("puffer", false): squash(bb)
				else: burst(bb.p, Color("9ff0ff"), 3)
	update_turret(delta)
	update_fusions(delta)
	for i in range(bullets.size() - 1, -1, -1):
		if bullets[i].get("dead", false) and not bullets[i].get("bug", false) and not bullets[i].friendly and not bullets[i].get("rock", false): bullets.remove_at(i)
	# Repair Drone: between fights (no boss about), once no hit has landed for a while, it mends
	# the hull a little at a time, up to a share of the max.
	if build.has("repair") and state == "playing" and not is_instance_valid(boss) and elapsed - last_hurt >= T.REGEN_AFTER and hull_fraction() < build.regen_cap():
		regen_timer += delta
		if regen_timer >= T.REGEN_EVERY:
			regen_timer = 0.0
			hull_hp = mini(hull_hp + T.REGEN_HP, int(max_hull_hp() * build.regen_cap()))
	else:
		regen_timer = 0.0
	# The Seeker Pod launches small homing missiles.
	if build.seeker_interval() > 0.0:
		build.seeker_timer -= delta
		if build.seeker_timer <= 0.0:
			build.seeker_timer = build.seeker_interval()
			add_bullet({"p": player + Vector2(10, -18), "v": Vector2(200, -160), "friendly": true, "homing": true, "seeker": true, "damage": 5, "life": 5.0})
			audio.play("seeker", 0.95 + randf() * 0.1)
	# Burning monsters take 1 damage every half second (bosses only while their weak point is open).
	for e in enemies:
		if not is_instance_valid(e) or e.kind == "power": continue
		if e.chill > 0.0: e.chill = maxf(0.0, e.chill - delta)
		if e.burn > 0.0:
			e.burn -= delta
			e.burn_tick -= delta
			if e.burn <= 0.0: e.burn_stacks = 0
			if e.burn_tick <= 0.0:
				e.burn_tick = T.BURN_TICK
				if e.kind != "boss" or e.weak_open():
					# Each stack burns a share of the ship's own damage per second.
					deferred_hits.append([e, maxi(1, e.burn_stacks) * T.BURN_DPS_SHARE * T.BURN_TICK * profile.shot_damage() / profile.shot_interval(false)])
					burst(e.eye_position() if e.kind == "boss" else e.position, Color("ff9a40"), 3)
		var tint := Color.WHITE
		if e.chill > 0.0: tint = Color(0.65, 0.9, 1.25)
		elif e.burn > 0.0 and e.kind != "boss": tint = Color(1.3, 0.85, 0.6)
		elif e.fragile: tint = Color(0.82, 0.95, 1.05, 0.9)
		# (sf135) Frozen by an ice bomb: everything turns icy blue, the boss too.
		if ice_time > 0.0: tint = ICE_TINT
		if e.kind != "boss": e.modulate = tint
		else: e.modulate = ICE_TINT if ice_time > 0.0 else Color.WHITE
	apply_deferred_hits()
	for i in range(arcs.size() - 1, -1, -1):
		arcs[i].life -= delta
		if arcs[i].life <= 0.0: arcs.remove_at(i)

## XP gems pop out, then streak to the ship.
func update_gems(delta: float) -> void:
	for i in range(gems.size() - 1, -1, -1):
		var g: Dictionary = gems[i]
		g.age += delta
		if g.age < 0.3:
			g.p += g.v * delta
			g.v *= 0.9
		else:
			var speed: float = 500.0 + 1400.0 * (float(g.age) - 0.3)
			g.p = g.p.move_toward(player, speed * delta)
		if g.p.distance_to(player) < 24.0:
			build.add_xp(int(g.value))
			audio.play("gem", 1.0 + 0.4 * float(build.xp) / float(build.next_xp()))
			gems.remove_at(i)

## Hits queued during the bullet loop (arc lightning), applied once it is done.
func apply_deferred_hits() -> void:
	var queued := deferred_hits.duplicate()
	deferred_hits.clear()
	for h in queued:
		var e: Node2D = h[0]
		if is_instance_valid(e) and enemies.has(e) and e.hp > 0:
			hurt_enemy(e, float(h[1]), h[2] if h.size() > 2 else &"")

func squash(roach: Dictionary) -> void:
	roach.dead = true
	score += 25
	if roach.get("puffer", false):
		# A shot pufferfish just pops, harmlessly.
		burst(roach.p, Color("f0d078"), 7)
		burst(roach.p, Color("fff4d0"), 4)
		audio.play("hit", 1.5)
		return
	burst(roach.p, Color("8a9a32"), 7)
	burst(roach.p, Color("5a2a12"), 5)

## --- HULL DAMAGE -------------------------------------------------------------------------------
const HP_PER_HULL := 20
## Invincibility after a hit: long after a real blow, short after a light one.
const GRACE := 2.2
const GRACE_LIGHT := 1.0
## Shots that hit like a boss's attack; every other monster shot is light.
const NORMAL_SHOTS := ["snowball", "rock", "drill", "moonlet", "lance", "fireball", "webnet", "big"]

## What a monster shot costs: its own "hit" if it has one, else by its kind.
func shot_hit(b: Dictionary) -> int:
	if b.has("hit"): return int(b.hit)
	for k in NORMAL_SHOTS:
		if b.get(k, false): return HIT_NORMAL
	return HIT_LIGHT

func damage_player(amount: int = HIT_NORMAL) -> void:
	if invincible > 0 or stealth>0 or dash_time > 0.0 or state != "playing":
		return
	if build.shield_ready:
		if build.hive_builds: sector_build_stats.blocks = sector_build_stats.get("blocks", 0) + 1
		# The Deflector takes the hit, however big, and recharges.
		build.shield_ready = false
		build.shield_timer = 0.0
		audio.play("shield")
		invincible = 1.0
		burst(player, Color("9ff0ff"), 14)
		# REFLECTOR: the breaking shield turns the shots around the ship back (next frame).
		if build.fusion("reflector"): reflect_pending = true
		return
	if armor_shield > 0:
		# (sf109) The ARMORY's shield takes the hit, however big: SHIELD_HITS of them.
		armor_shield -= 1
		shield_flash = 1.0
		shield_struck()
		audio.play("shield_block", 0.96 + randf() * 0.1)
		invincible = 1.0
		burst(player, hull_now().armory.shield.spark_colour(), 14)
		return
	if profile.equipment.utility == "halo" and halo_timer <= 0.0:
		# The Seraph's halo takes the hit and recharges.
		halo_timer = Progression.HALO_COOLDOWN
		audio.play("shield", 0.8)
		invincible = 1.0
		burst(player, Color("ffe08a"), 14)
		return
	# A boss's super attack hits hard, whatever part of it lands.
	if is_instance_valid(boss) and boss.super_active: amount = maxi(amount, HIT_HEAVY)
	hurt_hull(amount)

## The hull takes `amount` (after the shields): the tower's scaling, the plating, grace, defeat.
func hurt_hull(amount: int) -> void:
	# The Boss Tower: its bosses hit harder floor by floor.
	# (Light or not is decided before the tower's scaling: it sets the grace and the plating.)
	var light := amount <= HIT_LIGHT
	if tower: amount = maxi(1, int(round(amount * tower_dmg_mult())))
	# (sf128) Higher levels: every hit costs more.
	if run_level() > 1: amount = int(round(amount * float(LEVEL_DAMAGE[run_level() - 1])))
	# Hull Plating softens big blows (never below a light hit).
	if not light and build.plating_soak() > 0: amount = maxi(mini(amount, HIT_LIGHT), amount - build.plating_soak())
	if build.fusion("bulwark"):
		var braced := maxi(1, roundi(amount * 0.65))
		sector_build_stats.absorbed = sector_build_stats.get("absorbed", 0) + amount - braced
		amount = braced
	last_hurt = elapsed
	hull_lag = maxf(hull_lag, hull_fraction())
	hull_hp -= amount
	hull_last_hit = amount
	hull_flash = 1.0
	sector_hull_lost += amount
	audio.play("hurt")
	invincible = GRACE_LIGHT if light else GRACE
	burst(player, Color("83e9f5"), 8 if light else 16)
	if hull_hp <= 0:
		hull_hp = 0
		audio.play("defeat")
		state = "lost"
		# The shards salvaged so far are kept (no bonuses).
		pay_sector(false)
		# (sf171) Kept for a REVIVE.
		keep_for_revive()
		on_defeat()
		profile.save_profile()

## --- weapon effects (sf85) ---------------------------------------------------------------------------
func clear_shot_fx() -> void:
	clear_fusions()
	impacts.clear()
	muzzle_fx.clear()
	shield_fx.clear()
	ghosts.clear()
	pick_cue = {}
	vent_pulse = 0.0
	salvage_ping = 0.0
	manta_shot_at = -9.0

func add_impact(p: Vector2, kind: String, dir: Vector2, power: float = 0.0, dim: bool = false, crit: bool = false) -> void:
	# (LOW: a secondary shot's splash is left out; every other impact, the cues, stays.)
	if dim and kind == "hit" and Quality.low: return
	if impacts.size() >= Quality.particles(IMPACT_CAP): impacts.pop_front()
	impacts.append({"p": p, "kind": kind, "dir": dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT, "life": ShotFx.IMPACT_LIFE, "power": power, "dim": dim, "crit": crit})

func add_muzzle(offset: Vector2, dim: bool) -> void:
	if dim and Quality.low: return
	if muzzle_fx.size() >= 12: muzzle_fx.pop_front()
	muzzle_fx.append({"off": offset, "life": MUZZLE_LIFE, "dim": dim})

## What a player shot's hit looks like: a plasma splash (fuller for a crit or an overcharged
## bolt), a missile's burst, a streak through for Piercing Rounds and frost for Cryo Rounds.
func shot_impact(b: Dictionary) -> void:
	if not b.has("p"): return
	var dir: Vector2 = b.get("v", Vector2.RIGHT)
	if b.get("homing", false):
		add_impact(b.p, "blast", dir, 0.0, b.get("seeker", false))
		return
	if b.get("pierce", false): add_impact(b.p, "pierce", dir)
	var power := 1.0 if b.get("crit", false) else (0.6 if int(b.get("pw", 0)) > 0 else 0.0)
	add_impact(b.p, "hit", dir, power, b.get("dim", false), b.get("crit", false))
	if build.has("freeze"): add_impact(b.p, "frost", dir)

func update_shot_fx(delta: float) -> void:
	for i in range(impacts.size() - 1, -1, -1):
		impacts[i].life -= delta
		if impacts[i].life <= 0.0: impacts.remove_at(i)
	for i in range(muzzle_fx.size() - 1, -1, -1):
		muzzle_fx[i].life -= delta
		if muzzle_fx[i].life <= 0.0: muzzle_fx.remove_at(i)
	vent_pulse = maxf(0.0, vent_pulse - delta * 9.0)
	salvage_ping = maxf(0.0, salvage_ping - delta * 2.5)
	# The Deflector and the halo: forming when ready again, cracking when used up.
	var shield: bool = build.shield_ready
	if shield != was_shield: shield_fx.append({"kind": "form" if shield else "break", "t": 0.0, "halo": false, "by": "deflector"})
	was_shield = shield
	var halo: bool = profile.equipment.utility == "halo" and halo_timer <= 0.0 and state == "playing"
	if halo != was_halo: shield_fx.append({"kind": "form" if halo else "break", "t": 0.0, "halo": true})
	was_halo = halo
	for i in range(shield_fx.size() - 1, -1, -1):
		shield_fx[i].t += delta
		if shield_fx[i].t >= SHIELD_ANIM: shield_fx.remove_at(i)
	# Dash afterimages: left behind while it dashes, fading.
	if dash_time > 0.0:
		ghost_timer -= delta
		if ghost_timer <= 0.0:
			ghost_timer = 0.035
			ghosts.append({"p": player, "life": GHOST_LIFE})
			if ghosts.size() > (2 if Quality.low else 5): ghosts.pop_front()
	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].life -= delta
		if ghosts[i].life <= 0.0: ghosts.remove_at(i)
	if not pick_cue.is_empty():
		pick_cue.t += delta
		if pick_cue.t >= PICK_CUE: pick_cue = {}

## Is a shield (the Deflector, or the halo) in the middle of forming or breaking?
func shield_animating(halo: bool) -> bool:
	for f in shield_fx:
		if f.halo == halo: return true
	return false

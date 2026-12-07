extends RefCounted
## Autopilot: flies the ship so a run can be watched without playing (toggle with T, or the
## AUTOPILOT button on the title screen). It flies every world. Modes: THIS WORLD relaunches the
## chosen world after a loss; ALL WORLDS also flies on to the next world after each win
## (World 1 → 2 → 3) and stops once all three are clear.
##
## Each frame it scores a fan of nearby spots for danger — shots over the next 0.6 s, monster
## and boss bodies, tentacles, the Orrery's beams and moonlets — and for value
## (lined up with the boss's weak point or the next monster, near power-ups), then steers to
## the best one. For the laser breath it waits above the beam and dives through a sputter; for the
## Bloatmaw it predicts where the charging body will be and keeps clear of its jaws.
## It fires constantly and saves its lasers and missiles for the boss's weak moments.
const LOOKAHEAD := [0.08, 0.18, 0.3, 0.45, 0.6]
const HOME_X := 250.0
const RELAUNCH_DELAY := 3.0
const NEXT_WORLD_DELAY := 4.0
var goal := Vector2(250, 360)
var think := 0.0
var restart_timer := 0.0
var missile_timer := 2.0
## How fast the boss's weak point is moving (px/s), used to predict charging bodies.
var boss_velocity := Vector2.ZERO
var last_weak := Vector2.INF
## Monster shots in flight, gathered once per think (player shots never matter for danger).
var hostile: Array = []
## (sf84) Committing to an escape. While the core beam is marked it keeps to the side of the line
## it chose (the beam turns after the ship, so weighing both sides afresh each moment made it dither
## inside the band until it fired).
var beam_side := 0.0
## (sf84) Through the Warden's TENTACLE FRENZY every strike locks on where the ship is, so it sweeps
## the screen top to bottom and back, a step further left each time it turns: the lanes it leaves
## behind end where it was, so the new column is clear of their tips.
var sweep := 0.0
var sweep_x := 0.0

## Movement for this frame (length ≤ 1), plus shooting and special weapons.
func steer(game: Node2D, delta: float) -> Vector2:
	think -= delta
	missile_timer -= delta
	track_boss(game, delta)
	if think <= 0.0:
		think = 1.0/30.0
		gather_shots(game)
		update_commitments(game)
		goal = choose(game)
	use_weapons(game)
	# With the Dash drive (or Dash Thrusters) it dashes out of trouble when its spot is about to be
	# hit. (sf85: this keyed on the Wren, so once ships became gear the autopilot never dashed.)
	if game.can_dash() and game.dash_cooldown <= 0.0:
		gather_shots(game)
	if game.can_dash() and game.dash_cooldown <= 0.0 and danger(game, game.player, game.player) > 1.5:
		game.dash_dir = (goal - game.player).normalized() if goal.distance_to(game.player) > 8.0 else Vector2.UP
		game.dash()
	var to: Vector2 = goal - game.player
	var speed: float = game.profile.move_speed()*(1.22 if game.mobile_mode else 1.0)
	return (to/maxf(1.0, speed*0.08)).limit_length(1.0)

func update_commitments(game: Node2D) -> void:
	# The side of the core beam's line: chosen once when it is marked, towards the roomier side.
	if game.core_beam_phase() in ["warn", "fire"]:
		if beam_side == 0.0:
			var ends: Array = game.core_beam_ends()
			var dir: Vector2 = (ends[1] - ends[0]).normalized()
			var side: float = (game.player - ends[0]).cross(dir)
			if absf(side) < 30.0:
				# On the line: go the way with more open screen (up or down).
				var up_room: float = game.player.y - 118.0
				var down_room: float = 602.0 - game.player.y
				var away: Vector2 = Vector2.UP if up_room > down_room else Vector2.DOWN
				side = away.cross(dir)
			beam_side = signf(side) if side != 0.0 else 1.0
	else:
		beam_side = 0.0
	# The frenzy's sweeps.
	var frenzy: bool = is_instance_valid(game.boss) and game.boss.species == "warden" and game.boss.tentacles != null and game.boss.tentacles.special_active
	if not frenzy:
		sweep = 0.0
	elif sweep == 0.0:
		sweep = -1.0 if game.player.y > 360.0 else 1.0
		sweep_x = clampf(game.player.x, SWEEP_LEFT, HOME_X + 120.0)
	elif (sweep < 0.0 and game.player.y < 165.0) or (sweep > 0.0 and game.player.y > 555.0):
		sweep = -sweep
		sweep_x = maxf(SWEEP_LEFT, sweep_x - SWEEP_STEP)

const SWEEP_LEFT := 70.0
const SWEEP_STEP := 90.0

func track_boss(game: Node2D, delta: float) -> void:
	if not is_instance_valid(game.boss) or delta <= 0.0:
		boss_velocity = Vector2.ZERO
		last_weak = Vector2.INF
		return
	var weak: Vector2 = game.boss.eye_position()
	if last_weak != Vector2.INF:
		boss_velocity = boss_velocity.lerp((weak-last_weak)/delta, 0.3)
	last_weak = weak

func use_weapons(game: Node2D) -> void:
	# (sf127) It raises a carried ARMORY shield when its hull runs low or a super attack is coming.
	if game.shields > 0 and game.armor_shield <= 0 and (game.hull_fraction() < 0.45 or (is_instance_valid(game.boss) and (game.boss.super_active or game.boss.super_pending()))):
		game.raise_shield()
	if not is_instance_valid(game.boss): return
	var weak: Vector2 = game.boss.eye_position()
	var lined_up: bool = absf(weak.y - game.player.y) < 18.0 and weak.x > game.player.x and weak.x < 1270.0
	# Save the specials so the fight plays out: lasers for an open weak point or a weakened boss,
	# a missile now and then once it is below 70%.
	var boss: Node2D = game.boss
	var fraction: float = float(boss.hp)/boss.max_hp
	var winded: bool = (boss.species == "bloat" and boss.bloat.exhausted()) or (boss.species == "orrery" and boss.orrery.exposed()) or (boss.species == "chrysalis" and boss.chrysalis.exposed()) or (boss.species == "veilwing" and boss.veilwing.exposed()) or (boss.species == "mirror" and boss.mirror.exposed()) or (boss.species == "golem" and boss.golem.exposed()) or (boss.species == "snowman" and boss.snowman.exposed()) or (boss.species == "leviathan" and boss.leviathan.exposed_any()) or (boss.species == "phoenix" and boss.phoenix.heart_open()) or (boss.species == "colossus" and boss.colossus.core_open()) or (boss.species == "mammoth" and boss.mammoth.core_open()) or (boss.species == "mantis" and boss.mantis.dazed()) or (boss.species == "crab" and boss.crab.dazed()) or (boss.species == "cantor" and boss.cantor.dazed()) or (boss.species == "kilnray" and boss.kilnray.dazed()) or (boss.species == "strix" and boss.strix.dazed()) or (boss.species == "djinn" and boss.djinn.dazed())
	if game.laser > 0 and lined_up and boss.weak_open() and (winded or fraction < 0.35):
		game.activate_laser()
	if game.missiles > 0 and missile_timer <= 0.0 and weak.x < 1250.0 and fraction < 0.7 and boss.weak_open():
		game.fire_missile()
		missile_timer = 7.0

## --- target selection --------------------------------------------------------------------------
## Draw the upright of a hook across the ram lane; curl back around its top.
## For Crown, draw the first pass wide, then use the same glass on its return.
func glasswake_goal(boss: Node2D) -> Vector2:
	var wake = boss.kilnray.wake
	var bait := Vector2(248,369)
	match wake.state:
		"pour":
			if wake.t < 1.35: return Vector2(525,493)
			if wake.t < 2.65: return Vector2(525,493).lerp(Vector2(525,240),clampf((wake.t-1.35)/1.0,0,1))
			var angle := -PI*clampf((wake.t-2.65)/1.2,0,1)
			return Vector2(435,240)+Vector2(cos(angle)*90,sin(angle)*54)
		"sight":
			return Vector2(642,146) if boss.stage==3 and wake.pass_number==1 else bait
		"lock","ram":
			return Vector2(646,320) if boss.stage==3 and wake.pass_number==1 else Vector2(222,510)
	return bait

func choose(game: Node2D) -> Vector2:
	var p: Vector2 = game.player
	if is_instance_valid(game.boss) and game.boss.species == "snowman" and game.boss.super_active:
		var cover = game.boss.snowman.cover
		if cover.beat >= 0: return cover.target()
	var want_y := desired_y(game)
	var herding: bool = is_instance_valid(game.boss) and game.boss.species == "mammoth" and not game.boss.mammoth.herd.is_empty()
	var cell := Vector2.INF
	if is_instance_valid(game.boss) and game.boss.species == "kilnray" and game.boss.super_active:
		return glasswake_goal(game.boss)
	# (sf129) The owl's stare calls for cover; its hoots call for the marked gap.
	if is_instance_valid(game.boss) and game.boss.species == "strix":
		var cv: Vector2 = game.boss.strix.cover_target(p - game.boss.position)
		if cv != Vector2.INF: cell = game.boss.position + cv
	var best := p
	var best_score := -INF
	for dx in [-120.0, -60.0, 0.0, 60.0, 120.0]:
		for dy in [-200.0, -140.0, -90.0, -50.0, -20.0, 0.0, 20.0, 50.0, 90.0, 140.0, 200.0]:
			var c := (p+Vector2(dx, dy)).clamp(Vector2(60, 118), Vector2(700, 602))
			var score := -danger(game, p, c)*1000.0
			score -= absf(c.y-want_y)*(12.0 if herding else 1.2)
			score -= absf(c.x-preferred_x(game))*0.35
			score -= c.distance_to(p)*0.05
			# Stick with the way it already chose, so two equally good escapes (up or down off
			# a marked line) never make it dither on the spot.
			score -= c.distance_to(goal)*0.12
			score += pickup_bonus(game, c)
			if cell != Vector2.INF: score -= c.distance_to(cell) * 3.0
			if score > best_score:
				best_score = score
				best = c
	return best

func preferred_x(game: Node2D) -> float:
	if sweep != 0.0: return sweep_x
	# (Nearer the Orrery its prism beams' gaps drift more slowly.)
	if not game.prism.is_empty(): return 460.0
	# (It keeps clear of Rimetusk's tusks, which reach far forward.)
	if is_instance_valid(game.boss) and game.boss.species == "mammoth" and game.boss.mammoth.facing > 0.0:
		return clampf(game.boss.position.x + game.boss.mammoth.front_x() - 110.0, 80.0, HOME_X)
	return HOME_X

## Where it would like to be vertically: in line with the boss's weak point or the nearest
## monster ahead, with special cases (it leaves the Orrery's beam line).
func desired_y(game: Node2D) -> float:
	var p: Vector2 = game.player
	if is_instance_valid(game.boss):
		var boss: Node2D = game.boss
		if boss.species == "orrery" and boss.orrery.phase == "align_tell":
			# Get off the beam's line while the gaps line up (it fires at the eye's height).
			var ey: float = boss.eye_position().y
			return ey + (150.0 if ey < 360.0 else -150.0)
		if boss.species == "mirror" and boss.mirror.wall_active():
			return boss.position.y + boss.mirror.gap()
		if boss.species == "phoenix" and boss.phoenix.phase in ["super_fold", "super_wave"]:
			return boss.position.y + boss.phoenix.wall.gap_y
		if sweep != 0.0: return 130.0 if sweep < 0.0 else 590.0
		if boss.species == "mammoth" and not boss.mammoth.herd.is_empty():
			# STAMPEDE: its route through the herd.
			var hy: float = boss.mammoth.herd_plan(p - boss.position)
			if not is_nan(hy): return boss.position.y + hy
		if boss.species == "djinn":
			# (sf130) Line up on its nearest fire orb, so the shots send it home.
			var oy: float = boss.djinn.orb_line(p - boss.position)
			if oy != INF: return boss.position.y + oy
		return boss.eye_position().y
	var target_y := p.y
	var nearest := INF
	for e in game.enemies:
		if not is_instance_valid(e) or e.kind == "power" or not e.on_screen(): continue
		var ahead: float = e.position.x - p.x
		if ahead < 40.0: continue
		if ahead < nearest:
			nearest = ahead
			target_y = e.position.y
	return target_y

func pickup_bonus(game: Node2D, c: Vector2) -> float:
	var bonus := 0.0
	for e in game.enemies:
		if is_instance_valid(e) and e.kind == "power":
			bonus += maxf(0.0, 260.0-c.distance_to(e.position))*0.9
	return bonus

## --- danger ----------------------------------------------------------------------------------
func gather_shots(game: Node2D) -> void:
	hostile.clear()
	for b in game.bullets:
		if b.friendly or b.get("dead", false): continue
		if b.has("tornado"):
			# A tall funnel: three wide danger points down its height.
			for dy in [-60.0, 0.0, 60.0]:
				hostile.append([b.p + Vector2(0, dy), b.v, 0.0, 46.0 + (40.0 if dy < 0.0 else 26.0)])
			continue
		hostile.append([b.p, b.v, float(b.get("g", 0.0)), 46.0 + float(b.get("extra", 0.0))])

func danger(game: Node2D, from: Vector2, c: Vector2) -> float:
	var d := 0.0
	# Enemy shots, projected ahead along the path from here to the candidate.
	for h in hostile:
		var p: Vector2 = h[0]
		var v: Vector2 = h[1]
		var g: float = h[2]
		var reach: float = h[3]
		# Too far to matter within the look-ahead (650 px: no shot covers that in 0.6 s).
		if p.distance_squared_to(c) > 422500.0 and p.distance_squared_to(from) > 422500.0: continue
		for t in LOOKAHEAD:
			var shot: Vector2 = p + v*t + Vector2(0, 0.5*g*t*t)
			var ship: Vector2 = from.lerp(c, minf(1.0, t/0.3))
			var gap := shot.distance_to(ship)
			if gap < reach: d += (reach-gap)/reach*(1.2-t)
	# Core lanes: a marked line from an open weak point that is about to blast.
	for lane in game.core_lanes:
		if c.x < float(lane.x):
			var off := absf(c.y - float(lane.y))
			# A blast is about to fire down it; a plain mark (the web cage) only warns of nets still
			# to come, so nets already flying matter more.
			if off < 70.0: d += (70.0 - off)/70.0*(5.0 if lane.get("blast", true) else 1.2)
			# Never cross the line to escape: leave it on the side the ship is already on.
			var was: float = from.y - float(lane.y)
			var now: float = c.y - float(lane.y)
			if lane.get("blast", true) and absf(was) > 6.0 and signf(was) != signf(now): d += 4.0
	# The core beam (sf76): leave its marked band before it fires, and never cross its line to do it.
	if game.core_beam_phase() in ["warn", "fire"]:
		var pad: float = game.ship_pad(12)
		if game.core_beam_touches(c, pad + 45.0):
			var ends: Array = game.core_beam_ends()
			var dir: Vector2 = (ends[1] - ends[0]).normalized()
			var off := absf((c - ends[0]).cross(dir))
			d += (game.CORE_HALF + pad + 45.0 - off) / (game.CORE_HALF + pad + 45.0) * 6.0
			var was: float = (from - ends[0]).cross(dir)
			var now: float = (c - ends[0]).cross(dir)
			if beam_side == 0.0 and absf(was) > 6.0 and signf(was) != signf(now): d += 4.0
		# Its chosen side of the line only (anywhere along it, in the band or not).
		if beam_side != 0.0:
			var ends2: Array = game.core_beam_ends()
			var dir2: Vector2 = (ends2[1] - ends2[0]).normalized()
			if signf((c - ends2[0]).cross(dir2)) != beam_side: d += 3.0
	# Column strikes (lightning, meteors): leave the marked band before it strikes.
	for col in game.columns:
		var off := absf(c.x - game.column_x_at(col, c.y))
		var band: float = float(col.w) * 0.5 + 45.0
		if off < band: d += (band - off)/band*5.0
	# Monster bodies, projected by their current drift.
	for e in game.enemies:
		if not is_instance_valid(e) or e.kind == "power": continue
		if e.kind == "boss":
			d += boss_danger(game, e, c)
			continue
		# (Regular monsters drift at DRIFT × their old speed.)
		var drift: Vector2 = Vector2(-190.0 * game.DRIFT, 0.0) if e.velocity == Vector2.ZERO else e.velocity
		for t in [0.0, 0.2, 0.4]:
			var at: Vector2 = e.position + drift*t
			var gap: float = at.distance_to(c)
			if gap < 70.0: d += (70.0-gap)/70.0*1.5
	return d

func boss_danger(game: Node2D, boss: Node2D, c: Vector2) -> float:
	var d := 0.0
	if boss.body_hit(c, c, 34.0): d += 3.0
	match boss.species:
		"warden":
			if boss.tentacles != null and boss.tentacles.hits(c, boss.position): d += 4.0
			# (sf79) And the marked lanes of strikes about to come (the frenzy's above all).
			if boss.tentacles != null: d += boss.tentacles.lane_danger(c, boss.position) * 4.0
			# The lash's marked wedges.
			if boss.tentacles != null: d += boss.tentacles.lash_danger(c) * 5.0
		"mirror":
			var rig: RefCounted = boss.mirror
			if rig.charge_locked and rig.image_left > rig.RELEASE:
				for lane in rig.copy.pattern:
					var gun: Vector2 = boss.position + rig.copy.gun(rig.image_centre(), lane)
					var dir: Vector2 = lane[1].rotated(rig.copy.aim_turn)
					if Geometry2D.get_closest_point_to_segment(c, gun, gun + dir * 1250.0).distance_to(c) < 38.0: d += 3.0
			# The squads' marks: they dash straight through them.
			for m in rig.danger_points():
				var mark: Vector2 = boss.position + m
				var gap := c.distance_to(mark)
				if gap < 150.0: d += (150.0-gap)/150.0*5.0
			# The kaleidoscope: keep off the arms (where they will be), on the safe ring.
			if rig.kaleido_active():
				var local: Vector2 = c - boss.position
				for t in [0.0, 0.25, 0.5, 0.8]:
					if rig.kaleido_hits(local, t, 34.0): d += 5.0 * (1.2 - t)
				var off := absf((local - rig.kalei_centre()).length() - rig.kalei_ring())
				if off > rig.KALEI_GAP * 0.5 - 30.0: d += 1.0 + off * 0.006
			# The wall: only its gap is safe once it gets close.
			if rig.wall_active():
				var wx: float = boss.position.x + rig.wall_x
				var gy: float = boss.position.y + rig.gap()
				if wx - c.x < 420.0 and wx - c.x > -60.0:
					var off := absf(c.y - gy)
					if off > rig.WALL_GAP*0.5 - 28.0: d += 4.0 + off*0.01
		"golem":
			var rig: RefCounted = boss.golem
			# Rock marks (while it winds up and while rocks fly).
			var marks: Array = rig.marks.map(func(m): return m.p)
			if rig.phase == "windup": marks.append(rig.aim)
			for m in marks:
				var gap := c.distance_to(boss.position + m)
				if gap < 130.0: d += (130.0-gap)/130.0*4.0
			# The boulder's path over the next moments (ballistic, before any bounce).
			if rig.ball > 0.5 and rig.phase == "roll":
				for t in [0.0, 0.15, 0.3, 0.45, 0.6]:
					var at: Vector2 = boss.position + rig.ball_pos + rig.ball_vel*t + Vector2(0, 750.0*t*t)
					var gap := c.distance_to(at)
					var r: float = rig.radius() + 80.0
					if gap < r: d += (r-gap)/r*5.0
		"snowman":
			var rig: RefCounted = boss.snowman
			# Snowball marks (while it winds up and while the pieces fly).
			for mk in rig.marks:
				var gap := c.distance_to(boss.position + mk.p)
				if gap < 130.0: d += (130.0-gap)/130.0*4.0
			for m in rig.aim_marks:
				var gap := c.distance_to(boss.position + m)
				if gap < 130.0: d += (130.0-gap)/130.0*4.0
			# The breath's cone, from its tell on.
			if rig.phase in ["breath_tell", "breath"]:
				var o: Vector2 = boss.position + rig.c_mouth
				var s: float = (c - o).dot(rig.breath_dir)
				if s > 0.0:
					var off: float = absf((c - o).cross(rig.breath_dir))
					var band: float = rig.breath_half(s) + 60.0
					if off < band: d += (band - off)/band*6.0
			# The thrown head: its mark, and wherever it is now.
			if rig.phase in ["head_tell", "head_throw", "head_fly"]:
				var gap := c.distance_to(boss.position + rig.head_goal)
				if gap < 170.0: d += (170.0-gap)/170.0*4.0
			if rig.head_away:
				var gap2 := c.distance_to(boss.position + rig.c_head)
				if gap2 < 150.0: d += (150.0-gap2)/150.0*5.0
		"colossus":
			# Its body, the cannon's line, missile marks, the shock waves and the landing zone.
			d += boss.colossus.threat(c - boss.position)
		"mantis":
			# (sf105) Its body, the slash's lane and blades, the strike's mark and path, the pounce's
			# zone, thorn spots, and the dance's lanes (their gaps are safe).
			d += boss.mantis.threat(c - boss.position)
		"crab":
			# (sf118) Its wreck and claw, the crush's mark and path, the gun's line, the broadside's
			# lanes, the charge's floor band and the FULL BROADSIDE's rows (the clear one is safe).
			d += boss.crab.threat(c - boss.position)
		"cantor":
			# (sf120) Its body, the tongue's lane, the landing ground, the floor waves, the echo
			# lanes, the rings (their gaps are safe), the hail's columns and the duet's loud bands.
			d += boss.cantor.threat(c - boss.position)
		"kilnray":
			d += boss.kilnray.threat(c - boss.position)
		"djinn":
			# (sf130) Its body, its fire orbs once close (before that it lines up to shoot them back),
			# the scimitar's bands, the cinders and the geysers.
			d += boss.djinn.threat(c - boss.position)
		"strix":
			# (sf129) Its body, its stare (outside the walls' shadows), the feathers, the dive's
			# path, the icicles' columns and the frost rings.
			d += boss.strix.threat(c - boss.position)
		"mammoth":
			# Its body, the charge band, the spray's sweep, the spikes and icicles, its trunk while
			# it inhales, the frost cone; through the STAMPEDE it follows its route through the herd
			# (herd_plan in desired_y).
			d += boss.mammoth.threat(c - boss.position)
		"phoenix":
			# Its body and wings, its fire trail, the marked dive arc, the breath cone, the pillars
			# and the nova's rings (their gaps are safe).
			d += boss.phoenix.threat(c - boss.position)
		"leviathan":
			var rig: RefCounted = boss.leviathan
			# Its body (a moving wall), a margin around it, and where its head is about to swim;
			# (sf93) the same for its twin in AMBUSH.
			var rigs: Array = [rig]
			var tw: RefCounted = game.lev_twin_rig(boss)
			if tw != null: rigs.append(tw)
			for lr in rigs:
				for v: Vector3 in lr.danger_cache:
					var gap := c.distance_to(boss.position + Vector2(v.x, v.y))
					var r: float = v.z + 60.0
					if gap < r: d += (r - gap) / r * 4.0
				for p: Vector2 in lr.ahead_cache:
					var gap2 := c.distance_to(boss.position + p)
					if gap2 < 110.0: d += (110.0 - gap2) / 110.0 * 5.0
			if rig.lane_on:
				var off := absf(c.y - (boss.position.y + rig.lane_y))
				if off < 100.0: d += (100.0 - off) / 100.0 * 6.0
			if rig.phase == "constrict":
				# Inside the tightening coil: get out through the gap.
				var gap3: float = c.distance_to(boss.position + rig.ring_c)
				if gap3 < rig.ring_r + 40.0: d += (rig.ring_r + 40.0 - gap3) / rig.ring_r * 3.0
		"chrysalis", "veilwing":
			var rig: RefCounted = boss.chrysalis if boss.species == "chrysalis" else boss.veilwing
			# Marked lanes: the web nets or the dive will sweep them.
			for y in rig.danger_lanes():
				var gap := absf(c.y - (boss.position.y + float(y)))
				var band := 90.0 if boss.species == "chrysalis" else 95.0
				if gap < band: d += (band - gap)/band*5.0
		"harvester":
			var rig: RefCounted = boss.harvester
			# Where the moving claw will be shortly, the grab mark and the slam column.
			for t in [0.15, 0.3]:
				var ahead: Vector2 = c - boss_velocity*t
				if boss.body_hit(ahead, ahead, 34.0): d += 2.0
			var zone: Dictionary = rig.danger_zone()
			if zone.has("point"):
				var gap := c.distance_to(boss.position + zone.point)
				if gap < zone.radius + 60.0: d += (zone.radius + 60.0 - gap)/(zone.radius + 60.0)*4.0
			if zone.has("column"):
				var gap := absf(c.x - (boss.position.x + zone.column))
				if gap < zone.half + 50.0: d += (zone.half + 50.0 - gap)/(zone.half + 50.0)*4.0
		"orrery":
			var rig: RefCounted = boss.orrery
			# GRAND ALIGNMENT's prism beams: where they are now and a moment from now.
			if not game.prism.is_empty():
				for ahead in [0.0, 0.3, 0.6, 0.9]:
					var gap: float = game.prism_gap(c, game.prism_angles(ahead))
					if gap < 80.0: d += (80.0 - gap) / 80.0 * 6.0
			# The eclipse's shadow (and where it is gathering).
			if rig.umbra_form > 0.0 and rig.phase in ["eclipse_tell", "eclipse"]:
				var ur: float = rig.umbra_radius() + 55.0
				var ug: float = rig.umbra_reach(c - boss.position)
				if ug < ur: d += (ur - ug) / ur * 6.0
			# The moonlets out on their eclipse orbit: where they will be shortly.
			if rig.orbit > 0.05 and rig.umbra_live:
				for i in range(rig.ring_count()):
					if rig.moon_gone[i] > 0.0: continue
					var r: float = rig.MOON_R * rig.k * rig.moonlet_scale(i) + 60.0
					for t in [0.15, 0.3, 0.5]:
						var gap := c.distance_to(boss.position + rig.moonlet_ahead(i, t))
						if gap < r: d += (r - gap)/r*4.0
		"bloat":
			var rig: RefCounted = boss.bloat
			# The charge: its marked band across the screen.
			if rig.charging():
				var band: Vector2 = rig.band()
				var top: float = boss.position.y + band.x - 40.0
				var bottom: float = boss.position.y + band.y + 40.0
				if c.y > top and c.y < bottom: d += 6.0
			# The volley's marks.
			for m in rig.marks:
				var gap: float = c.distance_to(m.p)
				if gap < 110.0: d += (110.0 - gap) / 110.0 * 5.0
			# Keep well away from its mouth while it gulps, and from its body.
			if rig.phase in ["gulp_tell", "gulp"]:
				var mouth: Vector2 = boss.position + rig.ext(rig.mouth_offset())
				var r: float = 330.0
				var gap2: float = c.distance_to(mouth)
				if gap2 < r: d += (r - gap2) / r * 4.0
			var body: Vector2 = boss.position + rig.ext(rig.body_center())
			var near: float = rig.body_radius() + 90.0
			var gap3: float = c.distance_to(body)
			if gap3 < near: d += (near - gap3) / near * 3.0
	return d

## After a lost run it flies again on its own. In ALL WORLDS mode a win leads on to the next world.
func after_run(game: Node2D, delta: float) -> void:
	if game.state == "lost":
		restart_timer += delta
		if restart_timer > RELAUNCH_DELAY:
			restart_timer = 0.0
			# (In the Boss Tower it climbs again from floor 1.)
			game.relaunch()
	elif game.state == "won" and game.autopilot_tour and (game.world < game.WORLDS or game.autopilot_bosses):
		restart_timer += delta
		if restart_timer > NEXT_WORLD_DELAY:
			restart_timer = 0.0
			# (BOSS FIGHTS loops back to World 1 after World 7.)
			game.set_world(game.world+1 if game.world < game.WORLDS else 1)
			game.start_game()
	else:
		restart_timer = 0.0

## Seconds until the next world launches (ALL WORLDS mode, on the win screen).
func next_world_in() -> float:
	return maxf(0.0, NEXT_WORLD_DELAY-restart_timer)

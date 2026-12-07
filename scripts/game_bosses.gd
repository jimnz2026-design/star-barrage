extends "res://scripts/game_sectors.gd"
## --- game layer 3 of 6 (sf98: game.gd split into layers, each extending the one below) ----
## monsters and bosses: every monster's and boss's behaviour each frame, super attacks, the
## Whiteout storm, open cores and the Orrery's prism.
const BARRAGE_SPIT_SPEED := 260.0
## The Foundry floor the Buzzsaws roll along.
const SAW_GROUND := 604.0
const Whiteout = preload("res://scripts/whiteout.gd")

## A shallow arc through the ship's current lane. Distant shots give time to move;
## nearby shooters can't cut the warning window short by lobbing at full speed.
func aimed_lob(origin: Vector2, target: Vector2, gravity: float) -> Vector2:
	var flight := clampf(origin.distance_to(target) / 320.0, 0.85, 3.8)
	return (target - origin) / flight - Vector2.DOWN * (0.5 * gravity * flight)

func update_enemies(delta: float) -> void:
	# (sf128) Higher levels: monsters and bosses act faster (their clocks run LEVEL_SPEED fast).
	delta *= float(LEVEL_SPEED[run_level() - 1])
	# Stragglers still on screen when a boss arrives hurry off (no monsters during boss fights).
	var drift := DRIFT if not boss_spawned else 2.0
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		if convoy != null and state != "playing": break
		e.age += delta
		e.animate()
		e.flash = maxf(0, e.flash - delta)
		e.hurt = maxf(0, e.hurt - delta)
		if e.kind == "boss" and e.species == "warden":
			# Fast attack, slow release: sustained fire holds a steady squint.
			e.wince = move_toward(e.wince, 1.0 if e.hurt > 0 else 0.0, delta*(12.0 if e.hurt > 0 else 2.6))
			var gaze: Vector2 = (player - e.eye_position()).limit_length(260.0)/260.0 if stealth <= 0 else Vector2(sin(e.age*0.7), sin(e.age*1.3)*0.6)*0.8
			e.eye_look = e.eye_look.lerp(gaze, minf(1.0, delta*6.0))
			# It squeezes its eye shut while its tentacles attack (untargetable), then opens it.
			e.lid = move_toward(e.lid, 1.0 if e.eye_shut() else 0.0, delta * (7.0 if e.eye_shut() else 5.0))
		e.cooldown -= delta * (heat() if e.kind != "boss" and e.kind != "power" else 1.0)
		if convoy != null and e.kind == "drone":
			convoy.steer_boarder(e, delta)
			if delta > 0.0 and dash_time <= 0.0 and e.body_hit(player, player, ship_pad(15)) and stealth <= 0.0:
				damage_player(HIT_NORMAL)
				convoy.intercepted += 1
			elif delta > 0.0 and convoy.hits_calf(e.position):
				convoy.take_hit(self)
			else:
				e.queue_redraw()
				continue
			burst(e.position, Convoy.AMBER, 8)
			remove_enemy(e)
			continue
		match e.kind:
			"moth":
				var beat := sin(e.age * 2.6 + e.base_y * 0.05)
				e.position.x -= (145.0 + 70.0 * maxf(beat, 0.0)) * drift * delta
				e.position.y = e.base_y + beat * 32.0 + sin(e.age * 7.1) * 6.0
				e.rotation = -cos(e.age * 2.6 + e.base_y * 0.05) * 0.18
			"ray":
				# Glides in on a slow wave; when the ship is ahead it banks and swoops at it,
				# then pulls up and away.
				e.lunge = maxf(0.0, e.lunge - delta)
				if e.lunge <= 0.0 and not e.enraged and stealth <= 0 and e.position.x < 1120 and e.position.x - player.x > 120 and e.position.x - player.x < 620:
					e.enraged = true
					e.lunge = 1.1
					e.velocity = (player - e.position).normalized() * 340.0
				if e.lunge > 0.0:
					var pull: float = smoothstep(0.55, 0.0, e.lunge)
					e.velocity = e.velocity.lerp(Vector2(-300.0 * drift, -e.velocity.y*0.6), pull*delta*4.0)
					e.position += e.velocity * delta
					e.base_y = e.position.y
				else:
					e.velocity = e.velocity.lerp(Vector2(-150.0 * drift, cos(e.age*1.6)*70.0), minf(1.0, delta*3.0))
					e.position.x += e.velocity.x * delta
					e.position.y = move_toward(e.position.y, e.base_y + sin(e.age*1.6)*44.0, 160.0*delta)
				e.position.y = clampf(e.position.y, 140.0, 600.0)
				e.rotation = clampf(e.velocity.y/900.0, -0.35, 0.35)
			"geode":
				# Drifts slowly; cracks open, fires three crystal shards at the ship, then shuts.
				e.position.x -= 70.0 * drift * delta
				e.position.y = e.base_y + sin(e.age*1.3)*16.0
				e.windup = maxf(0.0, e.windup - delta)
				if e.windup > 0.0:
					e.gape = move_toward(e.gape, 1.0, delta*5.0)
				else:
					e.gape = move_toward(e.gape, 0.0, delta*3.0)
				if e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.9
					e.cooldown = 2.6
					e.lunge = 0.25
				if e.lunge > 0.0:
					e.lunge -= delta
					if e.lunge <= 0.0 and stealth <= 0:
						var muzzle: Vector2 = e.position + Vector2(-26, 2)
						var aim: Vector2 = (player - muzzle).normalized()
						for angle in [-0.2, 0.0, 0.2]:
							fire_crystal(muzzle, aim.rotated(angle) * 235.0)
			"drone":
				# Throttle cuts before a short climb; each hover gives a firing window.
				var cycle := fposmod(e.age * 0.65 + e.base_y * 0.009, 1.0)
				var climb := smoothstep(0.24, 0.58, cycle) - smoothstep(0.68, 1.0, cycle)
				e.position.x -= (212.0 - 116.0 * climb) * drift * delta
				e.position.y = e.base_y - climb * 40.0
				e.rotation = -0.12 * climb
			"mite":
				# Slides sideways between two lanes and lingers in each.
				var wave := sin(e.age * 2.9 + e.base_y * 0.02)
				var lane := smoothstep(-0.5, 0.5, wave)
				e.position.x -= (190.0 + 60.0 * absf(wave)) * drift * delta
				e.position.y = e.base_y + (lane - 0.5) * 62.0
				e.rotation = -cos(e.age * 2.9 + e.base_y * 0.02) * 0.14
			"prism":
				# Drifts and turns; flares, then fires a fan of light bolts at the ship.
				e.position.x -= 70.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.2) * 18.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from: Vector2 = e.position + Vector2(-8, 0)
						var aim: Vector2 = (player - from).normalized()
						for angle in [-0.18, 0.0, 0.18]:
							add_bullet({"p": from, "v": aim.rotated(angle) * 270.0, "friendly": false, "damage": 1, "lightbolt": true, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.7
					e.cooldown = 2.8
			"relay":
				# Hangs in place and turns; its petals open to launch two seeking darts.
				e.position.x -= 55.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.0) * 10.0
				e.gape = move_toward(e.gape, 1.0 if e.windup > 0.0 else 0.0, delta * (5.0 if e.windup > 0.0 else 2.0))
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						for side in [-1.0, 1.0]:
							var from: Vector2 = e.position + Vector2(-10, 18.0 * side)
							add_bullet({"p": from, "v": from.direction_to(player).rotated(0.32 * side) * 185.0, "friendly": false, "damage": 1, "dart": true, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.6
					e.cooldown = 3.0
			"owl":
				# It sights one landing lane, folds its wings, then follows through.
				e.position.x -= (205.0 if e.windup <= 0.0 else 95.0) * drift * delta
				if not e.committed and stealth <= 0.0 and e.on_screen() and e.position.x - player.x < 560.0 and e.position.x > player.x:
					e.committed = true
					e.windup = 0.42
					e.attack_target = player
				if e.windup > 0.0:
					e.windup = maxf(0.0, e.windup - delta)
				elif e.committed:
					e.base_y = move_toward(e.base_y, clampf(e.attack_target.y, 130.0, 580.0), 150.0 * delta)
				e.position.y = e.base_y + sin(e.age * 2.2) * 13.0
			"hailcloud":
				# Five stones fan across the ship's lane; the middle stone follows the sightline.
				e.position.x -= 60.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.2) * 12.0
				if e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.cooldown = 2.4
					for i in range(5):
						var origin: Vector2 = e.position + Vector2(-28.0 + 14.0 * i, 18)
						var heading := origin.direction_to(player).rotated((i - 2) * 0.115)
						add_bullet({"p": origin, "v": heading * 255.0, "friendly": false, "damage": 1, "hail": true, "age": 0.0})
			"dartfly":
				# (sf105) Flits in on a wave; once the ship is ahead it hovers a moment, its eyes
				# glinting, then darts straight at where the ship was.
				if e.get_meta("darting", false):
					e.position += e.velocity * delta
				elif e.windup > 0.0:
					e.windup -= delta
					e.position.x -= 40.0 * drift * delta
					if e.windup <= 0.0:
						var to: Vector2 = (e.attack_target - e.position).normalized() if stealth <= 0 else Vector2.LEFT
						if to.x > -0.55: to = Vector2(-0.55, signf(to.y) * 0.835)
						e.velocity = to * 560.0
						e.rotation = clampf(wrapf(to.angle() - PI, -PI, PI), -0.6, 0.6)
						e.set_meta("darting", true)
				else:
					e.position.x -= 200.0 * drift * delta
					e.position.y = e.base_y + sin(e.age * 2.4 + e.base_y * 0.02) * 22.0
					if not e.get_meta("darted", false) and e.on_screen() and e.position.x - player.x > 120.0 and e.position.x - player.x < 600.0 and stealth <= 0:
						e.set_meta("darted", true)
						e.attack_target = player
						e.windup = GardenArt.DART_TELL
			"puffbloom":
				# Floats along; closes into a glowing bud, then bursts open and puffs a ring of
				# pollen that drifts out slowly.
				e.position.x -= 55.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.3) * 14.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var spin := rng.randf() * TAU
						for j in range(6):
							var d := Vector2.from_angle(spin + j * TAU / 6.0)
							add_bullet({"p": e.position + Vector2(0, -6) + d * 16.0, "v": d * 150.0, "friendly": false, "damage": 1, "pollen": true, "age": 0.0, "life": 3.2})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = GardenArt.BLOOM_TELL
					e.cooldown = 2.8
			"shrimp":
				# (sf118) Swims in on a wave; once the ship is ahead it stops, cocks its claw (it
				# glows), then snaps a fast bubble at where the ship is, and swims on.
				if e.windup > 0.0:
					e.windup -= delta
					e.position.x -= 30.0 * drift * delta
					if e.windup <= 0.0 and stealth <= 0:
						var to2: Vector2 = (e.attack_target - e.position).normalized()
						if to2.x > -0.4: to2 = Vector2(-0.4, signf(to2.y) * 0.917)
						add_bullet({"p": e.position + Vector2(-24, 8), "v": to2 * 520.0, "friendly": false, "damage": 1, "snapbubble": true, "age": 0.0})
						e.lunge = 0.22
						audio.play("zap", 1.4, -8.0)
				elif e.lunge > 0.0:
					e.lunge = maxf(0.0, e.lunge - delta)
					e.position.x += 110.0 * delta
				else:
					e.position.x -= 170.0 * drift * delta
					e.position.y = e.base_y + sin(e.age * 2.0 + e.base_y * 0.02) * 18.0
					if not e.get_meta("snapped", false) and e.on_screen() and e.position.x - player.x > 140.0 and e.position.x - player.x < 640.0 and stealth <= 0:
						e.set_meta("snapped", true)
						e.attack_target = player
						e.windup = ShoalsArt.SNAP_TELL
			"seamine":
				# Drifts along bobbing on its broken chain; its lamp blinks faster and faster, then
				# it spits a ring of eight rivets (it keeps drifting).
				e.position.x -= 50.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.1) * 16.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var spin2 := rng.randf() * TAU
						for j in range(8):
							var d2 := Vector2.from_angle(spin2 + j * TAU / 8.0)
							add_bullet({"p": e.position + Vector2(0, -4) + d2 * 22.0, "v": d2 * 175.0, "friendly": false, "damage": 1, "rivet": true, "life": 3.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = ShoalsArt.MINE_TELL
					e.cooldown = 3.0
			"cannoncrab":
				# Scuttles along the sand and passes with it; its fuse sparks, then it lobs a
				# cannonball in an arc onto the ship.
				e.position.x -= 80.0 * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from5: Vector2 = e.position + Vector2(-16, -24)
						var tt2: float = clampf(from5.distance_to(player) / 600.0, 0.75, 1.1)
						var v5: Vector2 = (player - from5) / tt2 - Vector2(0, 0.5 * 520.0 * tt2)
						add_bullet({"p": from5, "v": v5, "friendly": false, "damage": 1, "cannonball": true, "small": true, "g": 520.0, "age": 0.0})
						audio.play("hit", 1.3, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = ShoalsArt.FUSE_TELL
					e.cooldown = 3.0
			"glassfly":
				# (sf120) Darts in on a wave; once the ship is ahead it hovers, curls its tail (its
				# crystal tip glows), then flicks a fast needle at the ship, and darts on.
				if e.windup > 0.0:
					e.windup -= delta
					e.position.x -= 20.0 * drift * delta
					if e.windup <= 0.0 and stealth <= 0:
						var to6: Vector2 = (e.attack_target - e.position).normalized()
						if to6.x > -0.4: to6 = Vector2(-0.4, signf(to6.y) * 0.917)
						add_bullet({"p": e.position + Vector2(-20, 0), "v": to6 * 560.0, "friendly": false, "damage": 1, "needle": true})
						audio.play("zap", 1.6, -9.0)
				else:
					e.position.x -= 190.0 * drift * delta
					e.position.y = e.base_y + sin(e.age * 3.0 + e.base_y * 0.02) * 22.0
					if not e.get_meta("flicked", false) and e.on_screen() and e.position.x - player.x > 140.0 and e.position.x - player.x < 640.0 and stealth <= 0:
						e.set_meta("flicked", true)
						e.attack_target = player
						e.windup = FenArt.FLICK_TELL
			"chimebell":
				# Floats along, swaying; it swings and rings, then a ring of seven notes flies out
				# from its mouth (it keeps floating).
				e.position.x -= 50.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.3) * 14.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var spin3 := rng.randf() * TAU
						for j in range(7):
							var d3 := Vector2.from_angle(spin3 + j * TAU / 7.0)
							add_bullet({"p": e.position + Vector2(0, 4) + d3 * 20.0, "v": d3 * 165.0, "friendly": false, "damage": 1, "fennote": true, "age": 0.0, "life": 3.2})
						audio.play("zap", 1.9, -9.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = FenArt.BELL_TELL
					e.cooldown = 3.0
			"geodesnail":
				# Creeps along the bank and passes with it; its geode glows, then it spits a
				# crystal shard in an arc onto the ship.
				e.position.x -= 80.0 * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from6: Vector2 = e.position + Vector2(8, -16)
						var tt3: float = clampf(from6.distance_to(player) / 600.0, 0.75, 1.1)
						var v6: Vector2 = (player - from6) / tt3 - Vector2(0, 0.5 * 520.0 * tt3)
						add_bullet({"p": from6, "v": v6, "friendly": false, "damage": 1, "fenshard": true, "g": 520.0, "age": 0.0})
						audio.play("zap", 1.2, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = FenArt.GLOW_TELL
					e.cooldown = 3.0
			"sparkdrone":
				# (sf126) Zips in on a wave; once the ship is ahead it hangs, its prongs spark, then
				# it fires a fast spark bolt at the ship and zips on.
				if e.windup > 0.0:
					e.windup -= delta
					e.position.x -= 20.0 * drift * delta
					if e.windup <= 0.0 and stealth <= 0:
						var to7: Vector2 = (e.attack_target - e.position).normalized()
						if to7.x > -0.4: to7 = Vector2(-0.4, signf(to7.y) * 0.917)
						add_bullet({"p": e.position + Vector2(-24, 0), "v": to7 * 560.0, "friendly": false, "damage": 1, "yardspark": true, "age": 0.0})
						audio.play("zap", 1.7, -9.0)
				else:
					e.position.x -= 200.0 * drift * delta
					e.position.y = e.base_y + sin(e.age * 2.6 + e.base_y * 0.02) * 18.0
					if not e.get_meta("zapped", false) and e.on_screen() and e.position.x - player.x > 140.0 and e.position.x - player.x < 640.0 and stealth <= 0:
						e.set_meta("zapped", true)
						e.attack_target = player
						e.windup = YardArt.CHARGE_TELL
			"teslabuoy":
				# Bobs along; arcs crackle round its crown, then it lets go three balls of lightning
				# that drift after the ship (it keeps bobbing).
				e.position.x -= 50.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.6) * 12.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var base7: float = (player - e.position).angle()
						for j in range(3):
							var d7 := Vector2.from_angle(base7 + (j - 1) * 0.7)
							add_bullet({"p": e.position + Vector2(0, -25) + d7 * 12.0, "v": d7 * 150.0, "friendly": false, "damage": 1, "ballspark": true, "age": 0.0, "life": 3.4})
						audio.play("zap", 1.3, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = YardArt.ARC_TELL
					e.cooldown = 3.2
			"magcrawler":
				# Trundles along the deck and passes with it; its magnet's poles glow, then it lobs
				# a spinning scrap nut in an arc onto the ship.
				e.position.x -= 80.0 * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from7: Vector2 = e.position + Vector2(-8, -24)
						var tt7: float = clampf(from7.distance_to(player) / 600.0, 0.75, 1.1)
						var v7: Vector2 = (player - from7) / tt7 - Vector2(0, 0.5 * 520.0 * tt7)
						add_bullet({"p": from7, "v": v7, "friendly": false, "damage": 1, "scrapnut": true, "g": 520.0, "age": 0.0})
						audio.play("hit", 1.3, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = YardArt.MAGNET_TELL
					e.cooldown = 3.0
			"flamescarab":
				# (sf130) Zips in on a wave; once the ship is ahead it hangs, its horn glows, then it
				# spits a fast fire dart at the ship and zips on.
				if e.windup > 0.0:
					e.windup -= delta
					e.position.x -= 20.0 * drift * delta
					if e.windup <= 0.0 and stealth <= 0:
						var to9: Vector2 = (e.attack_target - e.position).normalized()
						if to9.x > -0.4: to9 = Vector2(-0.4, signf(to9.y) * 0.917)
						add_bullet({"p": e.position + Vector2(-27, -6), "v": to9 * 560.0, "friendly": false, "damage": 1, "firedart": true})
						audio.play("zap", 1.5, -9.0)
				else:
					e.position.x -= (305.0 if e.get_meta("spat", false) else 180.0) * drift * delta
					e.position.y = e.base_y + sin(e.age * 3.0 + e.base_y * 0.02) * 20.0
					if not e.get_meta("spat", false) and e.on_screen() and e.position.x - player.x > 140.0 and e.position.x - player.x < 640.0 and stealth <= 0:
						e.set_meta("spat", true)
						e.attack_target = player
						e.windup = PyreArt.HORN_TELL
			"lampwisp":
				# Floats along, swaying; its flame flares, then it lobs a fire orb at the ship (shot,
				# the orb flies back: friendly). It keeps floating.
				e.position.x -= 50.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.5) * 14.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var d9: Vector2 = (player - e.position).normalized()
						add_bullet({"p": e.position + d9 * 18.0, "v": d9 * PyreArt.ORB_SPEED, "friendly": false, "damage": 1, "pyreorb": true, "age": 0.0, "life": 5.0, "extra": 4.0})
						audio.play("zap", 1.0, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = PyreArt.FLARE_TELL
					e.cooldown = 3.4
			"kilnbeast":
				# Plods along the glass crust and passes with it; its mouth glows, then it lobs a glob
				# of molten glass in an arc onto the ship.
				e.position.x -= 80.0 * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from9: Vector2 = e.position + Vector2(-20, -12)
						var tt9: float = clampf(from9.distance_to(player) / 600.0, 0.75, 1.1)
						var v9: Vector2 = (player - from9) / tt9 - Vector2(0, 0.5 * 520.0 * tt9)
						add_bullet({"p": from9, "v": v9, "friendly": false, "damage": 1, "glassglob": true, "g": 520.0, "age": 0.0})
						audio.play("hit", 1.2, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = PyreArt.MOUTH_TELL
					e.cooldown = 3.0
			"snowfinch":
				# (sf129) Flits in on a wave; once the ship is ahead it hangs and puffs up, then it
				# spits a fast frost needle at the ship and flits on.
				if e.windup > 0.0:
					e.windup -= delta
					e.position.x -= 20.0 * drift * delta
					if e.windup <= 0.0 and stealth <= 0:
						var to8: Vector2 = (e.attack_target - e.position).normalized()
						if to8.x > -0.4: to8 = Vector2(-0.4, signf(to8.y) * 0.917)
						add_bullet({"p": e.position + Vector2(-26, -5), "v": to8 * 560.0, "friendly": false, "damage": 1, "rimeneedle": true})
						audio.play("zap", 1.8, -9.0)
				else:
					e.position.x -= 195.0 * drift * delta
					e.position.y = e.base_y + sin(e.age * 3.4 + e.base_y * 0.02) * 20.0
					if not e.get_meta("spat", false) and e.on_screen() and e.position.x - player.x > 140.0 and e.position.x - player.x < 640.0 and stealth <= 0:
						e.set_meta("spat", true)
						e.attack_target = player
						e.windup = RimeArt.PUFF_TELL
			"pinewisp":
				# Drifts along, turning; its core glows and its needles bristle, then it sprays a
				# fan of five pine needles at the ship (it keeps drifting).
				e.position.x -= 50.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.4) * 14.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var base8: float = (player - e.position).angle()
						for j in range(5):
							var d8 := Vector2.from_angle(base8 + (j - 2) * 0.26)
							add_bullet({"p": e.position + d8 * 18.0, "v": d8 * 240.0, "friendly": false, "damage": 1, "pineneedle": true, "life": 3.2})
						audio.play("zap", 1.4, -9.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = RimeArt.BRISTLE_TELL
					e.cooldown = 3.2
			"rimetortoise":
				# Plods along the snow and passes with it; its crystals glow, then it lobs a
				# spinning chunk of ice in an arc onto the ship.
				e.position.x -= 80.0 * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from8: Vector2 = e.position + Vector2(2, -34)
						var tt8: float = clampf(from8.distance_to(player) / 600.0, 0.75, 1.1)
						var v8: Vector2 = (player - from8) / tt8 - Vector2(0, 0.5 * 520.0 * tt8)
						add_bullet({"p": from8, "v": v8, "friendly": false, "damage": 1, "icechunk": true, "g": 520.0, "age": 0.0})
						audio.play("hit", 1.5, -8.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = RimeArt.CRYSTAL_TELL
					e.cooldown = 3.0
			"pitcher":
				# Grows on the ground and passes with it; lifts its lid, then lobs three seeds
				# in arcs onto the ship.
				e.position.x -= 80.0 * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from4: Vector2 = e.position + Vector2(0, -34)
						for j in range(3):
							var tt: float = 0.8 + 0.15 * j
							var goal: Vector2 = player + Vector2((j - 1) * 30.0, 0.0)
							var v4: Vector2 = (goal - from4) / tt - Vector2(0, 0.5 * 520.0 * tt)
							add_bullet({"p": from4, "v": v4, "friendly": false, "damage": 1, "pitseed": true, "g": 520.0, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = GardenArt.LID_TELL
					e.cooldown = 2.8
			"boar":
				# Runs along the ground, stops and tosses its head, flinging three ice shards up at
				# the ship.
				e.position.x -= (0.0 if e.windup > 0.0 else 95.0) * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from3: Vector2 = e.position + Vector2(-30, -10)
						var aim3: Vector2 = (player - from3).normalized()
						for j in range(3):
							add_bullet({"p": from3, "v": aim3.rotated((j - 1) * 0.2) * 320.0, "friendly": false, "damage": 1, "iceshard": true, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.6
					e.cooldown = 2.6
			"hornet":
				# A continuous triangular flight path with a bank at each corner.
				var cycle := fposmod(e.age * 0.72 + e.base_y * 0.01, 1.0)
				e.position.x -= 240.0 * drift * delta
				e.position.y = e.base_y + (1.0 - 4.0 * absf(cycle - 0.5)) * 47.0
				e.rotation = lerp_angle(e.rotation, -0.26 if cycle < 0.5 else 0.26, minf(1.0, delta * 12.0))
			"flak":
				# Hovers along slowly and lobs a flak shell that bursts where the ship was.
				e.position.x -= 55.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.6) * 10.0
				if e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.cooldown = 2.8
					var from: Vector2 = e.position + Vector2(-28, -4)
					var goal: Vector2 = player
					var speed := 300.0
					add_bullet({"p": from, "v": (goal - from).normalized() * speed, "friendly": false, "damage": 1, "flak": true, "fuse": clampf(from.distance_to(goal) / speed, 0.5, 2.6), "age": 0.0, "extra": 4.0})
			"strider":
				# Strides along the ground, crouches, then fires a burst up at the ship.
				e.position.x -= (0.0 if e.windup > 0.0 else 62.0) * drift * delta
				e.position.y = e.base_y
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from2: Vector2 = e.position + Vector2(-30, 2)
						var aim: Vector2 = (player - from2).normalized()
						for j in range(3):
							add_bullet({"p": from2 - aim * j * 18.0, "v": aim * 330.0, "friendly": false, "damage": 1, "tracer": true})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.6
					e.cooldown = 2.6
			"emberling":
				# Stoops fast, then coasts back up as its wings reopen.
				var stoop := pow(maxf(0.0, sin(e.age * 2.3 + e.base_y * 0.02)), 2.0)
				e.position.x -= (195.0 + 95.0 * stoop) * drift * delta
				e.position.y = e.base_y - 16.0 + stoop * 69.0
				e.rotation = -0.20 * sin(e.age * 4.6 + e.base_y * 0.04)
			"kite":
				# Throws two embers in shallow arcs on either side of the ship.
				e.position.x -= 70.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.1) * 22.0
				if e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.cooldown = 2.2
					for i in range(2):
						var origin: Vector2 = e.position + Vector2(-6.0 + 20.0 * i, 14)
						var target := player + origin.direction_to(player).orthogonal() * (i - 0.5) * 52.0
						add_bullet({"p": origin, "v": aimed_lob(origin, target, 55.0), "friendly": false, "damage": 1, "cinder": true, "g": 55.0, "age": 0.0, "extra": 2.0})
			"drake":
				# Beats along, draws breath (its throat glows), then spits three fireballs at the ship.
				e.position.x -= 56.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.3) * 14.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						# (From its jaws.)
						var from: Vector2 = e.position + Vector2(-50, -9)
						var aim: Vector2 = (player - from).normalized()
						for angle in [-0.2, 0.0, 0.2]:
							add_bullet({"p": from, "v": aim.rotated(angle) * 240.0, "friendly": false, "damage": 1, "fireball": true, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.7
					e.cooldown = 3.0
			"viper":
				# Coil once, then cross the recorded lane. A dodge after the coil is safe.
				if e.committed:
					if e.windup > 0.0:
						e.windup = maxf(0.0, e.windup - delta)
					else:
						e.position += e.velocity * delta
				else:
					e.position.x -= 205.0 * drift * delta
					e.position.y = e.base_y + sin(e.age * 2.7 + e.base_y * 0.02) * 23.0
					if stealth <= 0.0 and e.position.x - player.x > 160.0 and e.position.x - player.x < 560.0:
						e.committed = true
						e.windup = 0.55
						var rise := clampf((player.y - e.position.y) / (e.position.x - player.x), -0.42, 0.42)
						e.velocity = Vector2(-1.0, rise).normalized() * 370.0
						e.rotation = -atan(rise)
			"nautilus":
				# Releases a slow, wavering stream of bubbles into the ship's lane.
				e.position.x -= (45.0 + 40.0 * maxf(0.0, sin(e.age * 2.4))) * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.2) * 14.0
				if e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.cooldown = 2.4
					for i in range(3):
						var origin: Vector2 = e.position + Vector2(-20, 4)
						var aim := origin.direction_to(player).rotated((i - 1) * 0.17)
						add_bullet({"p": origin, "v": aim * (240.0 + 10.0 * i), "friendly": false, "damage": 1, "bubble": true, "age": 0.0, "life": 5.5, "extra": 2.0, "seed": rng.randf() * TAU})
			"isopod":
				# Swims along, hunches, then flings three spines at the ship.
				e.position.x -= 58.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.0) * 10.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from: Vector2 = e.position + Vector2(-30, -2)
						var aim: Vector2 = (player - from).normalized()
						for angle in [-0.18, 0.0, 0.18]:
							add_bullet({"p": from, "v": aim.rotated(angle) * 250.0, "friendly": false, "damage": 1, "spine": true})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.7
					e.cooldown = 3.0
			"flurry":
				var gust := smoothstep(0.25, 0.85, sin(e.age * 2.8 + e.base_y * 0.02))
				e.position.x -= (165.0 + 140.0 * gust) * drift * delta
				e.position.y = e.base_y + 30.0 * sin(e.age * 1.4 + e.base_y * 0.02)
				e.rotation = e.age * 2.2
			"wisp":
				# Its bell grows an icicle pointing at the ship, then releases it on that line.
				e.position.x -= 62.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.4) * 16.0
				var origin: Vector2 = e.position + Vector2(-14, 12)
				e.eye_look = origin.direction_to(player)
				if e.on_screen() and e.position.x < 1220 and e.cooldown <= 0 and stealth <= 0:
					e.cooldown = 1.5
					add_bullet({"p": origin + e.eye_look * 12.0, "v": e.eye_look * 285.0, "friendly": false, "damage": 1, "icicle": true, "age": 0.0})
			"sentinel":
				# Floats; its eye flares, then it fires a fan of three ice shards at the ship.
				e.position.x -= 55.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.0) * 12.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from: Vector2 = e.position + Vector2(-6, -2)
						var aim: Vector2 = (player - from).normalized()
						for angle in [-0.2, 0.0, 0.2]:
							add_bullet({"p": from, "v": aim.rotated(angle) * 250.0, "friendly": false, "damage": 1, "iceshard": true, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.7
					e.cooldown = 3.0
			"cinder":
				# The roller bounds through its lane and accelerates at the bottom of the arc.
				var hop := absf(sin(e.age * 2.25 + e.base_y * 0.01))
				e.position.y = e.base_y + 15.0 - hop * 43.0
				e.position.x -= (180.0 + 90.0 * (1.0 - hop)) * drift * delta
				e.rotation = e.age * -1.8
			"slag":
				# Slings one heavy molten glob into the lane the pilot occupied at release.
				e.position.x -= 60.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.6) * 14.0
				if e.on_screen() and e.position.x < 1220 and e.cooldown <= 0 and stealth <= 0:
					e.cooldown = 1.3
					var origin: Vector2 = e.position + Vector2(7, 42)
					add_bullet({"p": origin, "v": aimed_lob(origin, player, 70.0), "friendly": false, "damage": 1, "lava": true, "g": 70.0, "age": 0.0})
			"totem":
				# Floats; its runes ignite, then it lobs three fireballs in arcs at the ship.
				e.position.x -= 55.0 * drift * delta
				e.position.y = e.base_y + sin(e.age * 1.1) * 12.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from: Vector2 = e.position + Vector2(0, -20)
						for i in range(3):
							var t := 1.1 + 0.18 * i
							var goal: Vector2 = player + Vector2(-60.0 + 60.0 * i, 0)
							var v := (goal - from) / t - Vector2(0, 0.5 * 420.0 * t)
							add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "fireball": true, "g": 420.0, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.7
					e.cooldown = 3.0
			"grub":
				var flex := sin(e.age * 4.8 + e.base_y * 0.02)
				e.position.x -= (110.0 + 130.0 * maxf(flex, 0.0)) * drift * delta
				e.position.y = e.base_y + sin(e.age * 2.4 + e.base_y * 0.02) * 20.0
				e.rotation = -flex * 0.1
			"weaver":
				# Rides its silk line toward the ship's height and spits webs.
				e.position.x -= 62.0 * drift * delta
				if stealth <= 0: e.base_y = move_toward(e.base_y, clampf(player.y, 150.0, 590.0), 70.0 * delta)
				e.position.y = e.base_y + sin(e.age * 1.7) * 6.0
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from: Vector2 = e.position + Vector2(-30, 14)
						add_bullet({"p": from, "v": (player - from).normalized() * 260.0, "friendly": false, "damage": 1, "web": true, "age": 0.0})
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.5
					e.cooldown = 2.6
			"sporepod":
				# Sways on its thread; splits open and puffs a fan of spores at the ship.
				e.position.x -= 55.0 * drift * delta
				e.rotation = sin(e.age * 1.3) * 0.08
				e.gape = move_toward(e.gape, 1.0 if e.windup > 0.0 else 0.0, delta * (5.0 if e.windup > 0.0 else 2.0))
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0 and stealth <= 0:
						var from: Vector2 = e.position + Vector2(-16, 4)
						var aim: Vector2 = (player - from).normalized()
						for angle in [-0.4, -0.2, 0.0, 0.2, 0.4]:
							fire_spore(from, aim.rotated(angle) * 150.0)
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.6
					e.cooldown = 2.8
			"saw":
				# Drops to the ground and grinds along it; when the ship is overhead it rears up and
				# shrieks (0.3 s tell), then leaps at the ship once.
				e.velocity.y += 900.0 * delta
				if not e.enraged and e.windup <= 0.0 and stealth <= 0 and e.position.y >= SAW_GROUND - 1.0 and e.position.x - player.x > 60.0 and e.position.x - player.x < 360.0 and player.y < SAW_GROUND - 60.0:
					e.enraged = true
					e.windup = 0.3
					# The leap is aimed where the ship was when it reared (a locked tell).
					e.eye_look = player
				if e.windup > 0.0:
					e.windup -= delta
					e.velocity = Vector2.ZERO
					e.rotation = sin(e.age * 60.0) * 0.12
					if e.windup <= 0.0:
						# (A slow, readable arc: about a second in the air.)
						var air := 0.95
						var aim: Vector2 = e.eye_look
						e.velocity = Vector2(-(e.position.x - aim.x) / air, -(SAW_GROUND - aim.y) / air - 450.0 * air)
				e.position += e.velocity * delta
				if e.position.y >= SAW_GROUND:
					e.position.y = SAW_GROUND
					# (Buzzsaws keep their full rolling speed: lingering under the ship made them unfair.)
					if e.windup <= 0.0: e.velocity = Vector2(-150.0, 0.0)
				e.gape = 0.0 if e.position.y >= SAW_GROUND - 1.0 else 1.0
				if e.windup <= 0.0: e.rotation = lerpf(e.rotation, clampf(e.velocity.y * 0.0012, -0.5, 0.5) if e.gape > 0.5 else 0.0, minf(1.0, delta * 6.0))
			"bristleback":
				e.gunner.step(self, e, delta)
				if e.position.x > 1360.0:
					remove_enemy(e)
					continue
			"turret":
				# Floats in, tracks the ship with its gun, paints it with a laser sight, then fires.
				e.position.x -= (140.0 if e.position.x > 1060.0 else 34.0 * drift) * delta
				e.position.y = e.base_y + sin(e.age * 1.4) * 12.0
				e.lunge = maxf(0.0, e.lunge - delta)
				var sight: Vector2 = ((player if stealth <= 0 else Vector2(300, 360)) - (e.position + FoundryArt.gun_mount())).normalized()
				if e.windup <= 0.0 or e.windup > 0.25:
					e.eye_look = e.eye_look.lerp(sight, minf(1.0, delta * 4.0)).normalized()
				if e.windup > 0.0:
					e.windup -= delta
					if e.windup <= 0.0:
						var muzzle: Vector2 = e.position + FoundryArt.gun_mount() + e.eye_look * FoundryArt.GUN_LENGTH * FoundryArt.MEDIUM
						add_bullet({"p": muzzle, "v": e.eye_look * 560.0, "friendly": false, "damage": 1, "slug": true})
						e.lunge = 0.12
				elif e.on_screen() and e.position.x < 1200 and e.cooldown <= 0 and stealth <= 0:
					e.windup = 0.95
					e.cooldown = 2.8
			"scout":
				# A short scuttle between strides; the starting sector keeps its straight lanes.
				var stride := sin(e.age * TAU + e.base_y * 0.025)
				e.position.x -= (190.0 + 53.0 * stride) * drift * delta
			"jelly":
				# Jet-propelled: each squeeze lunges forward and steers toward the ship.
				var before: Vector2 = e.position
				var push: float = JellyArt.thrust(e.age)
				e.position.x -= (70.0 + 300.0 * push) * drift * delta
				var lane: float = player.y if stealth <= 0 else e.base_y
				e.position.y = move_toward(e.position.y, clampf(lane, 130, 590), (16.0 + 90.0 * push) * delta)
				if delta > 0:
					e.velocity = (e.position - before) / delta
				e.rotation = lerpf(e.rotation, clampf(-e.velocity.y * 0.004, -0.3, 0.3), minf(1.0, delta * 3.0))
			"sentry":
				e.position.x -= 95 * drift * delta
				if stealth > 0.0 or e.cooldown > 0.65:
					e.committed = false
					e.eye_look = Vector2.ZERO
				elif not e.committed:
					e.eye_look = (player - e.position).normalized()
					if e.cooldown <= 0.22:
						e.committed = true
						e.attack_target = player
				if stealth<=0 and e.cooldown <= 0 and e.position.x > 48 and e.position.x < 1240 and e.position.distance_to(player)>60:
					var aim: Vector2 = (e.attack_target - e.position).normalized()
					e.eye_look = Vector2.ZERO
					e.committed = false
					fire(e.position + aim*32, aim * 245, false)
					e.cooldown = 2.3
			"power":
				e.position.x -= 130 * delta
				e.position.y = e.base_y + sin(e.age * 2) * 20
				# Salvage Rig: power-ups nearby are drawn in to the ship.
				if build.has("magnet") and e.position.distance_to(player) < T.SALVAGE_PULL:
					e.base_y = move_toward(e.base_y, player.y, 240.0 * delta)
					e.position.x = move_toward(e.position.x, player.x, 240.0 * delta)
			"nibbler":
				# A school swims in two tail kicks followed by a glide.
				var stroke := sin(e.age * 4.2)
				e.position.x -= (195.0 + 80.0 * stroke * stroke) * drift * delta
				e.position.y = e.base_y + stroke * 24.0
				e.rotation = -cos(e.age * 4.2) * 0.15
			"urchin":
				e.position += e.velocity * delta
				e.velocity = e.velocity.move_toward(Vector2(-80.0 * drift, 0), 90 * delta)
				e.position.y += sin(e.age * 1.7) * 12 * delta
				if e.position.x < 1240 and e.position.distance_to(player) < 120 and stealth <= 0:
					urchin_burst(e)
					continue
			"angler":
				# Hangs with its lips parted. When the ship comes near it shudders and gapes wide,
				# then lunges maw-first at the ship and snaps its jaws shut. Below 30% HP it is
				# enraged: it stops waiting and attacks again and again.
				if not e.enraged and e.hp <= e.max_hp * 0.3: enrage_angler(e)
				var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
				var was_lunging: bool = e.lunge > 0
				e.lunge = maxf(0, e.lunge - delta)
				var winding: bool = e.windup > 0
				e.windup = maxf(0, e.windup - delta)
				if winding and e.windup <= 0:
					e.lunge = 0.75 if e.enraged else 0.6
					e.velocity = (aim_at - e.mouth_position()).normalized() * (560.0 if e.enraged else 400.0)
				if was_lunging and e.lunge <= 0:
					e.velocity = Vector2.ZERO
					# Enraged anglers chain straight into the next attack.
					if e.enraged and aim_at.x < e.position.x + 40: e.windup = 0.22
				var near: bool = absf(aim_at.y - e.position.y) < 170 and e.position.x - aim_at.x < 700 and e.position.x - aim_at.x > -80
				if e.windup <= 0 and e.lunge <= 0 and e.cooldown <= 0 and stealth <= 0 and near and e.position.x < 1180:
					e.windup = 0.5
					e.cooldown = 2.6
				var target_gape: float = 0.12 + 0.05 * sin(e.age * 1.7)
				var facing: float = 0.0
				if e.windup > 0:
					target_gape = 0.95
					e.position.x -= 10.0 * delta
					facing = (aim_at - e.position).angle() - PI
				elif e.lunge > 0:
					target_gape = 1.15
					# Homes a little on the ship while it charges.
					var want: Vector2 = (aim_at - e.mouth_position()).normalized() * e.velocity.length()
					e.velocity = e.velocity.slerp(want, clampf(delta * 1.6, 0.0, 1.0))
					e.position += e.velocity * delta
					facing = e.velocity.angle() - PI
				else:
					e.position.x -= (120.0 if e.enraged else 75.0) * drift * delta
					e.position.y = move_toward(e.position.y, e.base_y + sin(e.age) * 20, 90 * delta)
				e.gape = move_toward(e.gape, target_gape, delta * (9.0 if target_gape < e.gape else (8.0 if e.enraged else 4.5)))
				var shudder: float = sin(e.age * 55.0) * 0.05 if e.windup > 0 else 0.0
				e.rotation = clampf(wrapf(facing, -PI, PI), -0.7, 0.7) + shudder
				e.position.y = clampf(e.position.y, 150, 690)
				if e.lure_position().distance_to(player) < ship_pad(26):
					damage_player()
				elif e.lunge > 0 and e.gape > 0.6 and e.mouth_position().distance_to(player) < ship_pad(36):
					damage_player()
			"boss":
				# Sector 5: once the boss has arrived its final form bursts out.
				if e.stage >= 5 and e.evolve_age < 0.0 and e.boss_arrived():
					e.evolve_age = 0.0
					burst(e.eye_position(), Color(1, 1, 1), 18)
				elif e.evolve_age >= 0.0:
					e.evolve_age += delta
				update_super(e, delta)
				update_open_core(e, delta)
				update_core_fx(e, delta)
				if e.species == "mirror":
					update_mirror(e, delta)
					var local_ship: Vector2 = player - e.position
					if e.mirror.body_hit(local_ship, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "mantis":
					update_mantis(e, delta)
					if e.mantis.hurts(player - e.position, ship_pad(12)): damage_player(HIT_HEAVY if e.super_active else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "crab":
					update_keelsaw(e, delta)
					if e.crab.hurts(player - e.position, ship_pad(12)): damage_player(HIT_HEAVY if e.super_active else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "cantor":
					update_cantor(e, delta)
					if e.cantor.hurts(player - e.position, ship_pad(12)): damage_player(HIT_HEAVY if e.super_active else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "kilnray":
					update_kilnray(e, delta)
					if e.kilnray.hurts(player - e.position, ship_pad(12)): damage_player(HIT_HEAVY if e.super_active else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "djinn":
					update_djinn(e, delta)
					if e.djinn.hurts(player - e.position, ship_pad(12)): damage_player(HIT_HEAVY if e.super_active else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "strix":
					update_strix(e, delta)
					if e.strix.hurts(player - e.position, ship_pad(12)): damage_player(HIT_HEAVY if e.super_active else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "mammoth":
					update_mammoth(e, delta)
					if e.mammoth.hurts(player - e.position, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "colossus":
					update_colossus(e, delta)
					if e.colossus.hurts(player - e.position, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "phoenix":
					update_phoenix(e, delta)
					e.phoenix_art.refresh()
					var at_ship: Vector2 = player - e.position
					var padding := ship_pad(12)
					if e.phoenix.hurts(at_ship, padding):
						var in_fire: bool = e.phoenix.phase == "super_wave" and e.phoenix.wall.hits(at_ship, padding)
						damage_player(PhoenixRig.Firewall.HIT if in_fire else HIT_NORMAL)
					e.queue_redraw()
					continue
				if e.species == "leviathan":
					update_leviathan(e, delta)
					e.lev_warnings.queue_redraw()
					if e.leviathan.body_hit(player - e.position, ship_pad(12)): damage_player()
					elif lev_twin_rig(e) != null and lev_twin_rig(e).body_hit(player - e.position, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "snowman":
					update_snowman(e, delta)
					if e.snowman.body_hit(player - e.position, ship_pad(12)) or e.snowman.breath_hits(player - e.position, ship_pad(10)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "golem":
					update_golem(e, delta)
					if e.golem.body_hit(player - e.position, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "chrysalis":
					update_chrysalis(e, delta)
					if e.chrysalis.body_hit(player - e.position, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "veilwing":
					update_veilwing(e, delta)
					if e.veilwing.body_hit(player - e.position, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "harvester":
					update_harvester(e, delta)
					if e.body_hit(player, player, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "orrery":
					update_orrery(e, delta)
					if e.body_hit(player, player, ship_pad(12)): damage_player()
					e.queue_redraw()
					continue
				if e.species == "bloat":
					update_bloat(e, delta)
					if e.body_hit(player, player, ship_pad(15)): damage_player()
					e.queue_redraw()
					continue
				e.position.x = maxf(e.resting_x(),move_toward(e.position.x, e.resting_x(), delta * 130))
				if e.tentacles.phase == "idle":
					e.position.y = move_toward(e.position.y, 370 + sin(e.age * 0.75) * 6, 110 * delta)
				var fraction: float = float(e.hp)/e.max_hp
				# SUPER ATTACK: the all-tentacle frenzy, started by update_super (sf88: the one clock for
				# every boss's super attack).
				e.super_active = e.tentacles.special_active
				e.tentacles.step(delta, e.position, player if stealth<=0 else Vector2(300,360), fraction < 0.5, is_equal_approx(e.position.x,e.resting_x()), fraction)
				if e.tentacles.blocks_shooting():
					e.cooldown = maxf(e.cooldown, 1.2)
				if e.tentacles.hits(player, e.position):
					damage_player()
				if e.stage >= 5 and e.evolve_age > Evolution.SPROUT_TIME:
					update_nova(e, delta)
				if e.cooldown <= 0 and is_equal_approx(e.position.x,e.resting_x()) and not e.tentacles.blocks_shooting():
					# Each volley of bugs crawls out of the next hole in the Warden's body.
					var hole: Vector2 = e.position + BossArt.hole_point(e.shell, e.volley)
					e.volley += 1
					var aim: Vector2 = ((player if stealth <= 0 else Vector2(300,360)) - hole).normalized()
					for angle in [-0.26, 0.0, 0.26]:
						fire(hole, aim.rotated(angle) * 330, false, true)
					if fraction < 0.5:
						for index in [0, 2]:
							fire(e.position + BossArt.hole_point(e.shell, index), Vector2(-360, 0), false, true)
					e.cooldown = 1.65 if fraction < 0.5 else 2.2
		# A surge's elite holds its ground while the surge lasts.
		if e.elite and surge_active() and e.position.x < T.SURGE_HOLD_X: e.position.x = T.SURGE_HOLD_X
		if e.spit >= 0.0 and e.on_screen() and e.position.x < 1150.0 and e.position.x > player.x + 140.0:
			e.spit -= delta
			if e.spit < 0.0 and stealth <= 0:
				var spit_aim: Vector2 = (player - e.position).normalized()
				fire(e.position + spit_aim * 18.0, spit_aim * BARRAGE_SPIT_SPEED, false)
		if e.body_hit(player,player,15.0 if e.kind == "power" else ship_pad(15)):
			if e.kind == "power":
				apply_power(e.power_type)
				score += 100
				burst(e.position, Color("7af0cf"))
				remove_enemy(e)
				continue
			elif e.fragile:
				# Fodder: a light hit, and it is gone (no reward).
				damage_player(HIT_LIGHT)
				burst(e.position, Color(0.85, 0.97, 1.0), 4)
				remove_enemy(e)
				continue
			else:
				damage_player()
		if e.position.x < (-190 if e.kind in ["jelly", "angler", "ray"] else -130):
			remove_enemy(e)
		else:
			e.queue_redraw()

## The Elder Warden (World 1, sector 5): its spikes glow white-hot, then shoot off as a fan of
## spines and grow back.
func update_nova(e: Node2D, delta: float) -> void:
	e.regrow = minf(1.0, e.regrow + delta / 2.2)
	if e.nova_tell > 0.0:
		e.nova_tell -= delta
		e.cooldown = maxf(e.cooldown, 0.8)
		if e.nova_tell <= 0.0:
			for tip in BossArt.nova_points(e):
				fire(e.position + tip[0], tip[1] * 185.0, false, false, true)
				if not bullets.is_empty() and bullets[-1].get("spine", false): bullets[-1].thorn = true
			burst(e.eye_position(), Color(0.85, 0.5, 1.0), 14)
			e.regrow = 0.0
			e.nova_wait = 7.5
		return
	e.nova_wait -= delta
	if e.nova_wait <= 0.0 and e.tentacles.phase == "idle" and not e.tentacles.special_active and is_equal_approx(e.position.x, e.resting_x()):
		e.nova_tell = 1.1
		e.cooldown = maxf(e.cooldown, 1.4)

func fire_spore(at: Vector2, velocity: Vector2) -> void:
	if shots_full(false): return
	add_bullet({"p": at, "v": velocity, "friendly": false, "damage": 1, "spore": true, "age": 0.0, "twist": rng.randf() * TAU})

func update_chrysalis(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.chrysalis
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for event in rig.events:
		match event:
			"spores":
				# Spores burst from both seams, fanned at the ship.
				for i in range(2):
					var from: Vector2 = e.position + rig.core_point(i)
					var aim: Vector2 = (aim_at - from).normalized()
					var count: int = rig.spore_count()
					for j in range(count):
						var spread := (j - (count - 1) * 0.5) * 0.16
						fire_spore(from, aim.rotated(spread) * (150.0 + 10.0 * stage))
			"web":
				# A web net for each marked lane: cast from its spinneret, it swings into its lane and
				# spreads wide as it flies across the screen.
				var from: Vector2 = e.position + rig.spinneret()
				for lane in rig.lanes:
					add_bullet({"p": from, "v": Vector2(-540.0 - 20.0 * stage, 0.0), "friendly": false, "damage": 1, "webnet": true, "lane_y": e.position.y + float(lane.y), "age": 0.0, "extra": 0.0, "twist": rng.randf() * TAU})
				burst(from, Color("d8e2ea"), 8)
			"lane": mark_core_lane(e.position + rig.weak_point())
			"bloom":
				# The open core sprays a sweeping stream of spores (two mirrored streams from sector 3).
				var from: Vector2 = e.position + rig.weak_point()
				for stream in range(rig.bloom_streams()):
					var dir := Vector2.from_angle(rig.bloom_angle(stream))
					fire_spore(from + dir * 24.0, dir * (145.0 + 8.0 * stage))
			"snap":
				# The strands snap taut: silk dust puffs from the roof.
				burst(e.position + rig.point(ChrysalisRig.ANCHOR), Color("d8e2ea"), 10)
			"shards":
				# Its shell bursts: a ring of shell shards flies out in every direction.
				var from: Vector2 = e.position + rig.weak_point()
				var count: int = rig.shard_count()
				var turn := rng.randf() * TAU
				for j in range(count):
					var dir := Vector2.from_angle(turn + j * TAU / count)
					add_bullet({"p": from + dir * 30.0, "v": dir * (190.0 + 8.0 * stage), "friendly": false, "damage": 1, "shard": true, "age": 0.0})
				burst(from, Color("7ae8e8"), 12)

func update_veilwing(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.veilwing
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for event in rig.events:
		match event:
			"scales":
				# Glowing scales fan out of both eyespots.
				for spot in rig.spots():
					var from: Vector2 = e.position + spot
					var aim: Vector2 = (aim_at - from).normalized()
					# (sf87) Four scales a fan, a little faster (it was three at 235 px/s): the gaps
					# straddle the ship, so it must move rather than sit in the middle one.
					for angle in [-0.3, -0.1, 0.1, 0.3]:
						add_bullet({"p": from, "v": aim.rotated(angle) * 250.0, "friendly": false, "damage": 1, "glim": true, "age": 0.0})
			"beat":
				burst(e.position + rig.point(Vector2.ZERO), Color("7ae8e8"), 20)
			"tornado":
				# A tornado spins up in front of it at the ship's height and twists across the screen.
				var from: Vector2 = e.position + rig.point(Vector2(-90, 0))
				var lane: float = clampf(aim_at.y, 200.0, 520.0)
				add_bullet({"p": Vector2(from.x - 30.0, lane), "v": Vector2(-235.0, 0.0), "friendly": false, "damage": 1, "tornado": true, "lane_y": lane, "age": 0.0, "seed": rng.randf() * TAU})
				burst(from, Color("d8e2ea"), 10)
			"lane": mark_core_lane(e.position + rig.weak_point(), true, "light")
			"poison":
				# A fan of poison motes flung from its near forewing, drifting across the screen.
				# Each fan is offset half a step from the last, so the gaps move.
				var from: Vector2 = e.position + rig.poison_from()
				var n: int = rig.POISON_MOTES
				var half := 0.61
				var step := 2.0 * half / (n - 1)
				var shift: float = step * 0.5 if rig.poison_fans % 2 == 0 else 0.0
				for j in range(n):
					var a := PI - half + shift + j * step
					var v: Vector2 = Vector2.from_angle(a) * rig.POISON_SPEED * rng.randf_range(0.92, 1.08)
					add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "poison": true, "age": 0.0, "life": 9.0, "extra": 4.0, "seed": rng.randf() * TAU})
				burst(from, Color("8cff6a"), 10)
			"flare":
				# A ring of light pulses out of its eyespot, turned a little each time.
				var from: Vector2 = e.position + rig.weak_point()
				var count := 12
				var turn: float = rig.flare_rings * 0.26
				for j in range(count):
					var dir := Vector2.from_angle(turn + j * TAU / count)
					add_bullet({"p": from + dir * 20.0, "v": dir * 175.0, "friendly": false, "damage": 1, "glim": true, "age": 0.0})
				burst(from, Color("7ae8e8"), 8)

func update_mirror(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.mirror
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for event in rig.events:
		match event:
			"gaze":
				# Light bolts fan out (six per burst), in turn from its eye and the crystal in its forehead.
				var from: Vector2 = e.position + (rig.eye_point() if rig.gaze_count % 2 == 0 else rig.command_point())
				rig.gaze_count += 1
				var aim: Vector2 = (aim_at - from).normalized()
				# (sf177) Seven, one of them straight at the ship (the six of before left a gap right
				# where it was aimed, so a ship that never moved was never hit).
				for angle in [-0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3]:
					add_bullet({"p": from, "v": aim.rotated(angle) * 250.0, "friendly": false, "damage": 1, "lightbolt": true, "age": 0.0})
			"maw":
				# A stream of darts pours from its mouth, sweeping up and down.
				var from: Vector2 = e.position + rig.mouth_point()
				var sweep: float = sin(rig.clock * 7.0) * 0.45
				add_bullet({"p": from, "v": (aim_at - from).normalized().rotated(sweep) * 230.0, "friendly": false, "damage": 1, "dart": true, "age": 0.0, "straight": true})
				# (sf177) The Mirror Overmind's scream: every third dart flies straight at the ship.
				if stage >= 5 and rig.bursts_left % 3 == 0:
					add_bullet({"p": from, "v": (aim_at - from).normalized() * 250.0, "friendly": false, "damage": 1, "dart": true, "age": 0.0, "straight": true})
			"ring", "ring2":
				# Ring nova: every ring drone on the near side fires a bolt straight outward (sf177:
				# then a second wave between them).
				var half: float = PI / float(rig.ring_points().size()) if event == "ring2" else 0.0
				for p in rig.ring_points():
					var dir: Vector2 = (p - Vector2(0, -12) * rig.k).normalized().rotated(half)
					if dir.x < 0.1:
						add_bullet({"p": e.position + p, "v": dir * 230.0, "friendly": false, "damage": 1, "lightbolt": true, "age": 0.0})
			"burst", "wall", "kaleido", "image":
				burst(e.position + rig.command_point(), Color("9ff0ff"), 16)
			"popped":
				score += 15
			"image_volley", "image_echo", "image_final":
				rig.copy.shoot(self, e.position + rig.image_centre(), event == "image_final", event == "image_echo")
			"image_shatter":
				burst(e.position + rig.image_centre(), Color("ffb0c8"), 24)
			"reformed", "eyes":
				burst(e.position + rig.command_point(), Color("b8a8ff"), 10)
				# Home again after its mirror image: the super attack is over.
				if event == "reformed" and e.super_active: e.super_length = e.super_time

func update_golem(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.golem
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for event in rig.events:
		match event:
			"throw":
				# A rock hurled in an arc onto the marked spot; it bursts where it lands.
				var from: Vector2 = e.position + rig.release_point()
				var goal: Vector2 = e.position + rig.aim
				var t := clampf(from.distance_to(goal) / 700.0, 0.8, 1.3)
				var g := 900.0
				var v := (goal - from) / t - Vector2(0, 0.5 * g * t)
				add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "rock": true, "g": g, "goal_y": goal.y, "age": 0.0, "extra": 14.0, "scale": rig.k})
				rig.marks.append({"p": rig.aim, "t": t})
			"erupt":
				# Lava bursts up out of every marked spot in a fountain.
				for m in rig.marks:
					var at: Vector2 = e.position + m.p
					burst(at, Color("ffa040"), 12)
					for i in range(5):
						var v := Vector2(rng.randf_range(-70.0, 70.0), -rng.randf_range(640.0, 820.0))
						add_bullet({"p": at + Vector2(rng.randf_range(-18.0, 18.0), -8.0), "v": v, "friendly": false, "damage": 1, "lava": true, "g": 900.0, "age": 0.0})
				rig.marks.clear()
			"grab":
				burst(e.position + rig.fist_point(rig.arm), Color("8a7a70"), 10)
			"clack", "curled", "landed":
				burst(e.position + Vector2(0, 100), Color("8a7a70"), 12)
			"roar":
				burst(e.position + rig.head_xf() * Vector2.ZERO, Color("ffb050"), 18)
			"bounce", "wall":
				var at: Vector2 = e.position + rig.ball_pos + Vector2(0, rig.radius())
				burst(at, Color("ffa040"), 10)
				if event == "bounce" and stage >= 4:
					# From sector 4 each landing kicks up burning fragments.
					for side in [-1.0, 1.0]:
						add_bullet({"p": at + Vector2(0, -20), "v": Vector2(160.0 * side, -520.0), "friendly": false, "damage": 1, "frag": true, "g": 900.0, "age": 0.0})
func spawn_lev_twin(e: Node2D) -> void:
	remove_lev_twin(e)
	var t := LevTwin.new()
	t.leviathan = LeviathanRig.new()
	t.leviathan.configure(stage)
	t.leviathan.start_twin()
	t.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	e.add_child(t)
	e.lev_twin = t

func remove_lev_twin(e: Node2D) -> void:
	if e.lev_twin != null and is_instance_valid(e.lev_twin): e.lev_twin.queue_free()
	e.lev_twin = null
	if e.get("leviathan") != null: e.leviathan.hold = false

func lev_twin_rig(e: Node2D) -> RefCounted:
	return e.lev_twin.leviathan if e.lev_twin != null and is_instance_valid(e.lev_twin) else null

func update_leviathan(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.leviathan
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	var main_phase: String = rig.phase
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position)
	var tw: RefCounted = lev_twin_rig(e)
	if tw != null:
		# As each of the first one's strikes bursts in (not the X), the twin's lane shows across it.
		if rig.ambush and main_phase == "ambush_tell" and rig.phase == "ambush":
			tw.twin_strike(rig.ambush_side)
		tw.step(delta, float(e.hp)/e.max_hp, aim_at - e.position)
		e.lev_twin.queue_redraw()
		# The first one's next lane waits until the twin's strike has gone: one strike at a time.
		rig.hold = tw.phase in ["ambush_tell", "ambush"]
		for event in tw.events:
			if event == "lunge":
				burst(e.position + tw.head_pos + Vector2.from_angle(tw.heading) * 100.0 * tw.k, Color("bff6ff"), 12)
	for event in rig.events:
		var name: String = event
		if name == "orbs":
			fire_bioorbs(e.position + rig.head_pos + Vector2.from_angle(rig.heading) * 110.0 * rig.k, aim_at, 7 if stage < 5 else 9)
		elif name.begins_with("plate:"):
			var i := int(name.substr(6))
			burst(e.position + rig.plate_point(i), Color("ff8fb0"), 14)
		elif name == "ambush_done":
			if e.super_active: e.super_length = e.super_time
			remove_lev_twin(e)
		elif name in ["roar", "lunge", "charge", "bite"]:
			burst(e.position + rig.head_pos + Vector2.from_angle(rig.heading) * 100.0 * rig.k, Color("bff6ff"), 12)

## (sf105) The Thornmantis: its rig moves and marks; the game fires its petals and thorn pods.
func update_mantis(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.mantis
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for shot in rig.shots:
		var from: Vector2 = e.position + shot.from
		if shot.kind == "petal":
			# Petal blades curve out, then come back to it.
			add_bullet({"p": from, "v": shot.v, "friendly": false, "damage": 1, "petal": true, "spin": shot.spin, "home": from, "ret": 0.95, "g": 0.0, "age": 0.0, "extra": 4.0, "life": 6.0})
		elif shot.kind == "thornpod":
			# A thorn pod lobbed onto its marked spot; it bursts into thorns there.
			var goal: Vector2 = e.position + shot.to
			var t := clampf(from.distance_to(goal) / 650.0, 0.8, 1.25)
			var g := 900.0
			var v := (goal - from) / t - Vector2(0, 0.5 * g * t)
			add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "thornpod": true, "g": g, "goal_y": goal.y, "age": 0.0, "extra": 8.0})
			rig.marks.append({"p": shot.to, "t": t})
	for event in rig.events:
		match event:
			"slash":
				burst(e.position + rig.tip(rig.arm), Color("ffb0d8"), 8)
			"snap":
				burst(e.position + rig.aim, Color("ffd0e4"), 10)
			"impact":
				burst(e.position + rig.zone, Color("ffc0dc"), 20)
				# A ring of thorns flies out from where it struck (slow, with gaps to slip through).
				for j in range(10):
					var d := Vector2.from_angle(j * TAU / 10.0 + 0.3)
					add_bullet({"p": e.position + rig.zone + d * 40.0, "v": d * 220.0, "friendly": false, "damage": 1, "thorn": true, "life": 1.8})
			"land", "leap":
				burst(e.position + rig.waist + Vector2(0, 160.0 * rig.k), Color("d8b070"), 10)
			"display":
				burst(e.position + rig.gem_point(), Color("ff8ccc"), 14)

func update_keelsaw(e: Node2D, delta: float) -> void:
	var fish = e.crab
	var target := player if stealth <= 0 else Vector2(300,360)
	var was_cutting: bool = fish.keel_active
	fish.step(delta, target, e.super_shielded())
	if was_cutting and not fish.keel_active: end_super(e)

## (sf120) The Cantor: its rig moves, sings and marks; the game drops its hail.
func update_cantor(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.cantor
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for shot in rig.shots:
		add_bullet({"p": e.position + shot.from, "v": shot.v, "friendly": false, "damage": 1, "fenhail": true, "age": 0.0, "extra": 6.0})
	for event in rig.events:
		match event:
			"stick":
				burst(e.position + rig.tongue_tip(), Color("ff9ad0"), 10)
			"leap":
				burst(e.position + rig.waist, Color("b8a8d8"), 12)
			"land":
				burst(e.position + rig.waist + Vector2(-60.0 * rig.k, 0), Color("c8b8e8"), 18)
			"hail":
				for i in range(rig.PIPES.size()): burst(e.position + rig.pipe_point(i), Color("f0b8ff"), 5)
			"fork", "planted":
				burst(e.position + rig.fork, Color("f0d0ff"), 12)
			"display":
				burst(e.position + rig.sac_point(), Color("ff9af0"), 14)

## Its glass and ship contact share the same animated pose as the artwork.
func update_kilnray(e: Node2D, delta: float) -> void:
	var rig = e.kilnray
	var target := player if stealth <= 0 else Vector2(300,360)
	rig.step(delta, target - e.position, e.position, player - e.position)
	for event in rig.events:
		if event == "shatter" or event == "wake_missed":
			end_super(e)
			rig.super_on = false
			if event == "shatter":
				burst(e.position+rig.wake.impact,Color("92f5dc"),18)
			else:
				var restored := mini(e.max_hp-e.hp,ceili(e.max_hp*rig.wake.heal_fraction(e.stage)))
				e.hp += restored
				rig.wake.restored_hp = restored
				rig.phase = "reforged"
				rig.timer = 0
				burst(e.eye_position(),Color("ffc37c"),14)

## The Glacial Strix signals its stare, wing, talon and sonic attacks through its rig.
func update_strix(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.strix
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for event in rig.events:
		match event:
			"eyes":
				for i in range(2): burst(e.position + rig.eye_point(i), StrixRig.EYE_COL, 8)
			"walls":
				for w in rig.walls:
					if float(w.t) < 0.05: burst(e.position + Vector2(w.c), Color("d8f4ff"), 10)
			"shatter":
				burst(e.position + rig.waist, Color("e0f6ff"), 14)
			"land":
				burst(e.position + rig.waist + Vector2(0, 110.0 * rig.k), Color("e8f4ff"), 14)
			"icicles":
				for c in rig.columns: burst(e.position + Vector2(float(c.x), rig.top_y + 6.0), Color("d8f4ff"), 6)

## (sf130) The Pyre Djinn: its rig conjures, throws, swats and slashes; the game bursts an orb on
## the ship, and deals the blows of its own fire sent home (through its super, only those).
func update_djinn(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.djinn
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	var o: Dictionary = rig.orb_at(player - e.position, ship_pad(14))
	if not o.is_empty():
		burst(player, Color("ffa040"), 16)
		damage_player(HIT_HEAVY if bool(o.wish) else HIT_NORMAL)
	for s in rig.struck:
		burst(e.position + Vector2(s.at), Color("ffd070"), 24)
		pierce_shield = bool(s.wish)
		hurt_enemy(e, ceilf(float(e.max_hp) * float(s.frac)))
		pierce_shield = false
		if not rig.super_on: rig.scorch = rig.SCORCH_T
	rig.struck.clear()
	for event in rig.events:
		match event:
			"smoke":
				burst(e.position + rig.spout_point(), Color("ff9050"), 12)
			"eyes":
				burst(e.position + rig.eye_point(0), Color("ffd070"), 6)
			"swat":
				burst(e.position + rig.hand_point(true), Color("ffb060"), 10)
			"geysers":
				for g in rig.geysers: burst(e.position + Vector2(g.p), Color("ffa040"), 10)
			"wish":
				burst(e.position + rig.wish_point(), Color("ffe090"), 14)
			"shatter":
				burst(e.position + rig.shatter_at, Color("ffb050"), 16)

func update_mammoth(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.mammoth
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position)
	# Its trunk sucks the ship in while it inhales.
	if rig.pull != Vector2.ZERO:
		player = (player + rig.pull * delta).clamp(Vector2(48, 112), Vector2(PLAYER_MAX_X, 608))
	for shot in rig.shots:
		add_bullet({"p": e.position + shot.p, "v": shot.v, "friendly": false, "damage": 1, "frostbit": true, "age": 0.0, "extra": 2.0})
	# Grimfrost riding its herd: its own node under Rimetusk's 3D view, placed and scaled on its
	# animal's back.
	var rn: Node2D = e.get_node_or_null("Rider")
	if rig.rider_scale > 0.0:
		if rn == null:
			rn = Node2D.new()
			rn.name = "Rider"
			e.add_child(rn)
			e.move_child(rn, 0)
			var rider_node := rn
			rn.draw.connect(func() -> void: MammothRig.draw_rider(rider_node, e.mammoth))
		rn.visible = true
		rn.position = rig.rider_pos
		rn.scale = Vector2.ONE * rig.rider_scale
		rn.queue_redraw()
	elif rn != null:
		rn.visible = false
	for event in rig.events:
		var name: String = event
		if name.begins_with("shatter:"):
			burst(e.position + Vector2(float(name.substr(8)), rig.FLOOR - rig.SPIKE_H * rig.k - 10.0), Color("d8f6ff"), 12)
		elif name == "impact":
			burst(e.position + rig.tusk_tip(), Color("e8f8ff"), 18)
		elif name == "slam":
			burst(e.position + Vector2(rig.pos.x - 150.0 * rig.k, rig.FLOOR - 6.0), Color("d8f0ff"), 16)
		elif name == "blast":
			burst(e.position + rig.trunk_tip(), Color("e8f8ff"), 12)
		elif name == "lance":
			burst(e.position + rig.core_point(), Color("e8f8ff"), 16)

func update_colossus(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.colossus
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position)
	for shot in rig.shots:
		if shot.kind == "debris":
			add_bullet({"p": e.position + shot.p, "v": shot.v, "friendly": false, "damage": 1, "debris": true, "age": 0.0, "twist": rng.randf() * TAU})
		else:
			add_bullet({"p": e.position + shot.p, "v": shot.v, "friendly": false, "damage": 1, "tracer": true})
	for event in rig.events:
		var name: String = event
		if name.begins_with("knee:"):
			burst(e.position + rig.knee_point(int(name.substr(5))), Color("ffb060"), 18)
		elif name.begins_with("blast:"):
			var xy := name.substr(6).split(":")
			burst(e.position + Vector2(float(xy[0]), float(xy[1])), Color("ffa050"), 12)
		elif name == "fire":
			burst(e.position + rig.muzzle(), Color("ffe0a0"), 14)
		elif name in ["stomp", "land"]:
			burst(e.position + Vector2(rig.pos.x, rig.FLOOR - 10.0), Color("c8a080"), 16)

func update_phoenix(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.phoenix
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position)
	for shot in rig.shots:
		add_bullet({"p": e.position + shot.p, "v": shot.v, "friendly": false, "damage": 1, "feather": true, "age": 0.0, "extra": 2.0})
	for event in rig.events:
		var name: String = event
		if name.begins_with("pillar:"):
			burst(Vector2(e.position.x + float(name.substr(7)), 606), Color("ffb060"), 10)
		elif name in ["unfurl", "vanish"]:
			burst(e.position + rig.pos, Color("ffd080"), 22)
		elif name in ["volley", "breath", "nova", "dive"]:
			burst(e.position + rig.heart_point(), Color("ffe0a0"), 10)
		elif name == "wall_clear":
			end_super(e)

## A fan of the Leviathan's glowing orbs, aimed at the ship.
func fire_bioorbs(from: Vector2, at: Vector2, count: int) -> void:
	var aim: Vector2 = (at - from).normalized()
	for i in range(count):
		var a := (float(i) / (count - 1) - 0.5) * 1.0
		add_bullet({"p": from, "v": aim.rotated(a) * 235.0, "friendly": false, "damage": 1, "bioorb": true, "age": 0.0, "extra": 5.0})
	burst(from, Color("7affe0"), 10)

func update_snowman(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.snowman
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position, e.position)
	for event in rig.events:
		match event:
			"lob":
				# The snowball splits in flight; each piece arcs onto its mark and bursts.
				var from: Vector2 = e.position + rig.hand_point(1)
				for m in rig.aim_marks:
					var goal: Vector2 = e.position + m
					var t := clampf(from.distance_to(goal) / 720.0, 0.85, 1.3)
					var g := 900.0
					var v := (goal - from) / t - Vector2(0, 0.5 * g * t)
					add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "rock": true, "snowball": true, "g": g, "goal_y": goal.y, "age": 0.0, "extra": 12.0, "scale": rig.k})
					rig.marks.append({"p": m, "t": t})
				burst(from, Color("e8f6ff"), 10)
			"breath":
				burst(e.position + rig.mouth_point(), Color("c8f2ff"), 12)
			"nova":
				# A ring of ice shards bursts out of its core (the second ring is offset).
				var core: Vector2 = e.eye_position()
				var count := 16
				var half := 0.5 if rig.nova_left == 0 else 0.0
				for j in range(count):
					var dir := Vector2.from_angle((float(j) + half) * TAU / count)
					add_bullet({"p": core + dir * 30.0, "v": dir * 210.0, "friendly": false, "damage": 1, "iceshard": true, "big": true, "extra": 4.0, "age": 0.0})
				burst(core, Color("bff6ff"), 14)
			"thump", "catch":
				burst(e.position + Vector2(rng.randf_range(-60.0, 60.0), -10), Color("e8f6ff"), 12)
			"head_off":
				burst(e.position + rig.torso_point(Vector2(0, -80)), Color("e8f6ff"), 14)
			"head_thrown":
				burst(e.position + rig.head_c(), Color("e8f6ff"), 8)
			"ignite":
				for i in range(2): burst(e.position + rig.head_point(SnowmanRig.EYES[i]), Color("ff5a3a"), 6)
			"roar":
				burst(e.position + rig.mouth_point(), Color("c8f2ff"), 18)

## A thrown rock bursts into fragments where it lands (a snowball into chunks of snow).
func shatter_rock(b: Dictionary) -> void:
	if b.get("snowball", false):
		burst(b.p, Color("e8f6ff"), 14)
		for i in range(5):
			var a := -PI + (i + 0.5) * PI / 5.0
			add_bullet({"p": b.p, "v": Vector2.from_angle(a) * 240.0 + Vector2(0, -110), "friendly": false, "damage": 1, "snowfrag": true, "g": 900.0, "age": 0.0})
		return
	burst(b.p, Color("ffa040"), 12)
	for i in range(6):
		var a := -PI + i * PI / 5.0
		add_bullet({"p": b.p, "v": Vector2.from_angle(a) * 260.0 + Vector2(0, -120), "friendly": false, "damage": 1, "frag": true, "g": 900.0, "age": 0.0})

func update_harvester(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.harvester
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	rig.step(delta, float(e.hp)/e.max_hp, aim_at - e.position)
	for event in rig.events:
		var name: String = event
		if name.begins_with("bolt:"):
			# Nose cannons: aimed bolts, alternating barrels.
			var from: Vector2 = e.position + rig.muzzle(int(name.substr(5)))
			var dir: Vector2 = (aim_at - from).normalized().rotated(rng.randf_range(-0.06, 0.06))
			add_bullet({"p": from, "v": dir * (400.0 + 20.0 * stage), "friendly": false, "damage": 1, "bolt": true})
			burst(from, Color("8ee6f0"), 3)
		elif name == "impact":
			# The drills bite into the ground and throw debris up both ways.
			var at: Vector2 = e.position + rig.claw_point(HarvesterRig.DRILL_TIP) + Vector2(0, -8)
			for k in range(5 + stage):
				var side := -1.0 if k % 2 == 0 else 1.0
				var v := Vector2(side * rng.randf_range(70.0, 300.0), -rng.randf_range(380.0, 560.0))
				add_bullet({"p": at + Vector2(side * 10.0, 0), "v": v, "friendly": false, "damage": 1, "debris": true, "age": 0.0, "twist": rng.randf() * TAU})
			burst(at, Color("c9b69a"), 16)
		elif name.begins_with("drill:"):
			# A drill launches from the claw and homes in on the ship.
			var from: Vector2 = e.position + rig.drill_point(int(name.substr(6)))
			add_bullet({"p": from, "v": (aim_at - from).normalized() * 250.0, "friendly": false, "damage": 1, "drill": true, "age": 0.0, "life": 4.5})
			burst(from, Color("ff8a5a"), 6)
		elif name == "snap":
			burst(e.position + rig.claw_point(Vector2(-10, 100)), Color("d7efe6"), 8)
		elif name == "salvo":
			# Seeker missiles climb out of the bays, then home on the ship for a moment and fly on.
			for i in range(6):
				var bay: Vector2 = e.position + rig.bay_points()[i % 3]
				var v := Vector2(-60.0 - 25.0 * i, -170.0 + 12.0 * i)
				add_bullet({"p": bay, "v": v, "friendly": false, "damage": 1, "dart": true, "age": 0.0, "home": 1.8})
				burst(bay, Color("ff9a6a"), 4)
		elif name == "landed":
			for t in HarvesterRig.THRUSTERS:
				burst(e.position + rig.shoulder() + t + Vector2(0, 30), Color("8ee6f0"), 5)

## The Orrery floats in place; while its gaps line up it rises or sinks to the ship's height.
func update_orrery(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.orrery
	update_prism(e, delta)
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	# Keep every ring on screen as it moves.
	var room: float = minf(rig.reach, 250.0)
	var lo := 90.0 + room * 0.7
	var hi := 650.0 - room * 0.7
	if rig.tracking() and prism.is_empty():
		e.position.y = move_toward(e.position.y, clampf(aim_at.y, lo, hi), 420.0 * delta)
	elif not rig.holding():
		e.position.y = move_toward(e.position.y, clampf(360.0 + sin(e.age * 0.5) * 30.0, lo, hi), 50.0 * delta)
	e.position.y = clampf(e.position.y, lo, hi)
	rig.step(delta, float(e.hp) / e.max_hp, aim_at - e.position, e.position)
	# Inside the eclipse the ship burns.
	if rig.umbra_hits(player - e.position): damage_player()
	for event in rig.events:
		match event:
			"sling":
				for from in rig.sling_from:
					fire_moonlet(e.position + from, aim_at)
			"lane":
				# The beam down the lined-up gaps, at the eye's height.
				mark_core_lane(e.position + rig.eye_point() - Vector2(OrreryRig.EYE_R * rig.k, 0))
			"fault":
				mark_column(rig.fault_x, 70.0, "crystal")
			"eclipse", "eyes":
				burst(e.position + rig.eye_point(), Color("cfe8ff"), 14)

## A moonlet slung from the Orrery: it flies at the ship and curves after it, slowly.
func fire_moonlet(from: Vector2, at: Vector2) -> void:
	if shots_full(false): return
	var v: Vector2 = (at - from).normalized() * (230.0 + 12.0 * stage)
	add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "moonlet": true, "age": 0.0, "extra": 8.0, "spin": rng.randf() * TAU})
	burst(from, Color("ffb070"), 8)

func update_bloat(e: Node2D, delta: float) -> void:
	var rig: RefCounted = e.bloat
	e.position.x = maxf(e.resting_x(), move_toward(e.position.x, e.resting_x(), delta * 320))
	rig.arrived = rig.arrived or is_equal_approx(e.position.x, e.resting_x())
	var watched: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	if rig.tracking():
		# It steers its row onto the ship (the charge tell) or its mouth (the gulp).
		var want: float = watched.y - (rig.mouth_offset().y if rig.phase == "gulp_tell" else 0.0)
		e.position.y = move_toward(e.position.y, want, 170.0 * delta)
	elif rig.phase in ["idle", "dizzy", "volley_tell", "return"]:
		e.position.y = move_toward(e.position.y, 360.0 + sin(e.age * 0.6) * 18.0, 60.0 * delta)
	# Never close off both the top and the bottom of the screen: a wide strip stays clear.
	if rig.phase not in ["charge", "back"]:
		e.position.y = move_toward(e.position.y, rig.keep_gap(e.position.y), 260.0 * delta)
	var safe: Vector2 = rig.safe_band()
	e.position.y = clampf(e.position.y, safe.x, safe.y)
	rig.look = rig.look.lerp((watched - e.eye_position()).normalized(), minf(1.0, delta * 5.0))
	var fraction: float = float(e.hp) / e.max_hp
	rig.step(delta * (1.2 if fraction < 0.5 else 1.0), fraction, e.position)
	# (sf93) Mirrored while it charges back from behind (its tests mirror to match).
	e.scale.x = rig.facing
	for event in rig.events:
		match event:
			"marks": mark_volley(e)
			"spit":
				# The gulp: a spike spat at the ship along the pull.
				var spit_from: Vector2 = e.position + rig.ext(rig.mouth_offset())
				fire_shard(spit_from, (watched - spit_from).normalized() * (230.0 + 10.0 * stage))
			"volley": fire_volley_shards(e)
			"chomp":
				var bite: Vector2 = e.position + rig.ext(rig.bite_center())
				burst(bite, Color("e8dcb8"), 10)
				if rig.phase != "return" and player.distance_to(bite) < rig.bite_radius():
					damage_player()
			"gulp":
				burst(e.position + rig.mouth_offset(), Color("bfeaff"), 10)
			"burst", "burst2":
				# The ball bursts: every spine flies out (the second ring, sector 5, fills the gaps).
				var turn: float = 0.0 if event == "burst" else PI / rig.ring_count()
				for a in rig.needle_angles():
					var dir: Vector2 = rig.ext(Vector2.from_angle(a + turn + rig.tilt))
					fire_shard(e.position + rig.ext(rig.needle_root(a + turn)), dir * (185.0 + 10.0 * rig.stage))
				burst(e.position + rig.body_center(), Color("e8dcb8"), 14)
	# Between attacks it spits a pair of stone spikes at the ship (sf93: three from sector 3, one
	# straight at it).
	if rig.phase == "idle" and rig.active() and not rig.maelstrom and e.cooldown <= 0:
		var maw: Vector2 = e.position + rig.ext(rig.mouth_offset())
		var aim: Vector2 = (watched - maw).normalized()
		for angle in ([-0.2, 0.0, 0.2] if stage >= 3 else [-0.16, 0.16]):
			fire_shard(maw, aim.rotated(angle) * 225.0)
		e.cooldown = 2.2 if fraction < 0.5 else 2.7

## A stone spike flying straight (from its mouth or its bursting ball).
func fire_shard(at: Vector2, velocity: Vector2) -> void:
	if shots_full(false): return
	add_bullet({"p": at, "v": velocity, "friendly": false, "damage": 1, "shard": true, "extra": 4.0, "age": 0.0, "spin": rng.randf() * TAU})

## The volley's landing spots: a row across the ship (or a column through it), marked first.
func mark_volley(e: Node2D) -> void:
	var rig: RefCounted = e.bloat
	var aim: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	var n: int = rig.volley_count()
	var across: bool = rig.attack_index % 2 == 0
	for i in range(n):
		var off: float = (i - (n - 1) * 0.5) * 128.0
		var at: Vector2 = aim + (Vector2(off, rng.randf_range(-18.0, 18.0)) if across else Vector2(rng.randf_range(-18.0, 18.0), off * 0.85))
		at = at.clamp(Vector2(70, 140), Vector2(760, 590))
		rig.marks.append({"p": at, "t": rig.VOLLEY_TELL * rig.pace() + rig.SHARD_FLIGHT})

## The crown spikes launch high and drop onto the marks.
func fire_volley_shards(e: Node2D) -> void:
	var rig: RefCounted = e.bloat
	var g := 700.0
	var tips: Array = rig.CROWN
	for i in range(rig.marks.size()):
		var m: Dictionary = rig.marks[i]
		var from: Vector2 = e.position + rig.warp(tips[i % tips.size()])
		var t: float = maxf(0.4, float(m.t))
		var v: Vector2 = (m.p - from) / t - Vector2(0, 0.5 * g * t)
		add_bullet({"p": from, "v": v, "friendly": false, "damage": 1, "shard": true, "g": g, "goal_y": m.p.y, "goal_t": t, "age": 0.0, "extra": 6.0, "big": true, "spin": rng.randf() * TAU})

## A falling volley spike strikes its mark: anything close is hit, and it shatters.
func land_shard(b: Dictionary) -> void:
	burst(b.p, Color("cfe8e0"), 10)
	if player.distance_to(b.p) < ship_pad(18) + 34.0: damage_player()

## A swollen pufferfish bursts into a ring of spines.
func pop_puffer(b: Dictionary) -> void:
	b.dead = true
	var count := 6
	var turn: float = b.seed
	for k in range(count):
		var dir := Vector2.from_angle(turn + k * TAU / count)
		fire(b.p + dir * 14.0, dir * 150.0, false, false, true)
	burst(b.p, Color("f0d078"), 8)

func spine_ring(at: Vector2, count: int, turn: float) -> void:
	for k in range(count):
		var dir := Vector2.from_angle(k * TAU / count + turn)
		fire(at + dir * 26.0, dir * 165, false, false, true)

func urchin_burst(e: Node2D) -> void:
	for k in range(8):
		var dir := Vector2.from_angle(k * TAU / 8 + e.age)
		fire(e.position + dir * 20, dir * 210, false, false, true)
	burst(e.position, Color("b85a8a"), 10)
	remove_enemy(e)

## A badly hurt angler snaps into a frenzy and attacks straight away.
func enrage_angler(e: Node2D) -> void:
	e.enraged = true
	e.lunge = 0.0
	e.windup = 0.12
	e.cooldown = 0.0

## Scales a contact radius by the ship's hitbox (the Wren is small, the Bastion large).
func ship_pad(radius: float) -> float:
	return radius * profile.hitbox()
const SUPER_FIRST := 15.0
const SUPER_NEXT := Vector2(20.0, 25.0)
const SUPER_KICK := 6.0
const SUPER_WARN := 1.0
const MAELSTROM_SALVOS := 34
## Phases after an attack in which a due super attack may also start: the boss is winding down, not
## attacking (bosses with long attacks used to start theirs 4–7 s late).
const SUPER_READY_PHASES := ["recover", "aligned"]
const SUPER_NAMES := {"bloat": "MAELSTROM", "orrery": "GRAND ALIGNMENT", "harvester": "DRILL STORM", "chrysalis": "WEB CAGE", "veilwing": "TORNADO STORM", "mirror": "MIRROR IMAGE", "golem": "METEOR SHOWER", "snowman": "WHITEOUT", "leviathan": "AMBUSH", "phoenix": "SUPERNOVA", "colossus": "SHELLSTORM", "mammoth": "STAMPEDE", "mantis": "SCYTHE DANCE", "crab": "BREAK THE KEEL", "cantor": "GRAND CHORUS", "kilnray": "GLASSWAKE", "strix": "LONG NIGHT", "djinn": "THREE WISHES"}

## Is the boss between attacks (so a super attack may start)?
func boss_resting(e: Node2D) -> bool:
	match e.species:
		"warden": return e.tentacles.phase == "idle" and not e.tentacles.special_active
		"bloat": return e.bloat.phase == "idle" and e.bloat.active()
		"orrery": return e.orrery.phase == "idle" and e.boss_arrived()
		"harvester": return e.harvester.phase == "idle"
		"chrysalis": return e.chrysalis.phase == "idle"
		"veilwing": return e.veilwing.phase == "idle"
		"mirror": return e.mirror.phase == "idle"
		"golem": return e.golem.phase == "idle"
		"snowman": return e.snowman.phase == "idle"
		"leviathan": return e.leviathan.phase == "idle"
		"phoenix": return e.phoenix.phase == "idle"
		"colossus": return e.colossus.phase == "idle"
		"mammoth": return e.mammoth.phase == "idle"
		"mantis": return e.mantis.phase == "idle"
		"crab": return e.crab.phase == "idle"
		"cantor": return e.cantor.phase == "idle"
		"kilnray": return e.kilnray.phase == "idle"
		"strix": return e.strix.phase == "idle"
		"djinn": return e.djinn.phase == "idle"
	return false

## Keeps its own attacks waiting while the super attack runs.
func hold_rest(e: Node2D) -> void:
	match e.species:
		"warden": e.tentacles.timer = maxf(e.tentacles.timer, 0.6)
		"bloat": e.bloat.timer = minf(e.bloat.timer, -0.6)
		"orrery": e.orrery.timer = minf(e.orrery.timer, -0.6)
		"harvester": e.harvester.timer = minf(e.harvester.timer, -0.6)
		"chrysalis": e.chrysalis.timer = minf(e.chrysalis.timer, -0.6)
		"veilwing": e.veilwing.timer = minf(e.veilwing.timer, -0.6)
		"mirror":
			# (Its mirror image runs on the rig's own clock.)
			if e.mirror.phase == "idle": e.mirror.timer = minf(e.mirror.timer, -0.6)
		"golem": e.golem.timer = minf(e.golem.timer, -0.6)
		"snowman": e.snowman.timer = minf(e.snowman.timer, -0.6)
		"leviathan": e.leviathan.timer = minf(e.leviathan.timer, -0.6)
		"phoenix": e.phoenix.timer = minf(e.phoenix.timer, -0.6)
		"colossus": e.colossus.timer = minf(e.colossus.timer, -0.6)
		"mammoth": e.mammoth.timer = minf(e.mammoth.timer, -0.6)
		"mantis": e.mantis.timer = minf(e.mantis.timer, -0.6)
		"crab":
			if e.crab.phase == "idle": e.crab.timer = minf(e.crab.timer, -0.6)
		"cantor":
			# (Only its rest: a hop home cut short by the super must still land.)
			if e.cantor.phase == "idle": e.cantor.timer = minf(e.cantor.timer, -0.6)
		"kilnray":
			if e.kilnray.phase == "idle": e.kilnray.timer = minf(e.kilnray.timer, -0.6)
		"strix":
			if e.strix.phase == "idle": e.strix.timer = minf(e.strix.timer, -0.6)
		"djinn":
			if e.djinn.phase == "idle": e.djinn.timer = minf(e.djinn.timer, -0.6)

## (sf95) Ends the boss's rest: its next attack starts on its next step (a negative rig timer is
## its wait; the Warden's tentacles count down instead).
func kick_rest(e: Node2D) -> void:
	if e.species == "warden":
		e.tentacles.timer = minf(e.tentacles.timer, 0.0)
		return
	var rig = e.get(e.species)
	if rig != null and rig.phase == "idle": rig.timer = maxf(rig.timer, 0.0)

## (sf95) A wind-down it was held in through the super attack (its recover, the Orrery's aligned
## window) ends now: it goes to its rest, and kick_rest starts its next attack.
func end_wind_down(e: Node2D) -> void:
	if e.species == "warden":
		if e.tentacles.phase == "recover" and not e.tentacles.special_active: e.tentacles.timer = minf(e.tentacles.timer, 0.0)
		return
	var rig = e.get(e.species)
	if rig == null or not rig.phase in SUPER_READY_PHASES: return
	if "ptime" in rig: rig.ptime = 99.0
	else: rig.timer = 99.0

func update_super(e: Node2D, delta: float) -> void:
	if e.super_active:
		if e.species in ["crab", "phoenix", "kilnray"]: return # These rigs end their own supers.
		if e.species == "warden":
			# (The frenzy runs on the Warden's own tentacle clock; it is over when they are.)
			if not e.tentacles.special_active: end_super(e)
			return
		hold_rest(e)
		e.super_time += delta
		while not e.super_plan.is_empty() and e.super_time >= float(e.super_plan[0].t):
			super_step(e, e.super_plan.pop_front())
		if e.species == "snowman":
			var cover = e.snowman.cover
			var was_live: bool = cover.blasting()
			cover.age = e.super_time - cover.cast_time
			if cover.blasting():
				if not cover.sheltered(player, ship_pad(10)): damage_player(Whiteout.HIT)
			elif was_live:
				burst(cover.slab(), Color("a3f4ff"), 16)
				if e.stage == 5 and cover.beat == 2:
					end_super(e)
					# The rig advances later in this same tick. Start its two seconds at impact.
					e.snowman.begin("staggered", delta)
					return
		if e.super_time >= e.super_length:
			end_super(e)
		return
	if not e.boss_arrived(): return
	if not e.super_armed:
		# It has just become attackable: the clock starts. (A wait already set is kept: tests set
		# a long one to watch a boss's own attacks.)
		e.super_armed = true
		if e.super_wait <= 0.0: e.super_wait = SUPER_FIRST
	if e.super_kick > 0.0:
		# Just after one: no rest, its next attack starts as soon as it is between attacks.
		e.super_kick = maxf(0.0, e.super_kick - delta)
		if boss_resting(e):
			kick_rest(e)
			e.super_kick = 0.0
		else: end_wind_down(e)
	if e.super_warn > 0.0:
		# SUPER ATTACK INCOMING: it holds its attacks, then starts.
		e.super_warn -= delta
		hold_rest(e)
		if e.super_warn <= 0.0:
			e.super_warn = 0.0
			if not start_super(e): e.super_warn = 0.05  # (the Warden: a moment more)
		return
	e.super_wait -= delta
	# Its first one is due at once if it falls to 50% before its time.
	if e.first_super_held(): e.super_wait = minf(e.super_wait, 0.0)
	# (sf186, Jim: "Maybe finish an attack first before starting the super attack") Due, it finishes
	# the attack it is in (no new one starts: it is caught between attacks or as one winds down).
	if e.super_wait <= 0.0: e.super_due += delta
	if e.super_wait <= 0.0 and super_ready(e):
		e.super_due = 0.0
		core_beam = {}
		e.super_warn = SUPER_WARN
		hold_rest(e)

## May a due super attack start now? Between the boss's attacks, or as one winds down.
func super_ready(e: Node2D) -> bool:
	if boss_resting(e): return true
	var rig = e.tentacles if e.species == "warden" else e.get(e.species)
	return rig != null and rig.phase in SUPER_READY_PHASES

## Cuts short the attack the boss is in, the rig dropping into its rest (its shots and marks already
## out keep going; nothing new starts). (sf186: a due super attack no longer does this; it waits for
## the attack to finish.)
func cut_attack(e: Node2D) -> void:
	if e.species == "warden":
		e.tentacles.cut_short()
		return
	var rig = e.get(e.species)
	if rig != null and rig.has_method("cut_short"): rig.cut_short()

## Is a super attack running, about to start, or just over (so nothing else may start)?
func super_busy(e: Node2D) -> bool:
	return e.super_active or e.super_warn > 0.0

func start_super(e: Node2D) -> bool:
	if e.species == "kilnray":
		e.kilnray.begin_wake(player - e.position)
		e.super_active = true
		e.super_count += 1
		e.super_name = SUPER_NAMES[e.species]
		return true
	if e.species == "crab":
		e.crab.begin_keel(player if stealth <= 0 else Vector2(300,360))
		e.super_active = true
		e.super_count += 1
		e.super_name = SUPER_NAMES[e.species]
		return true
	if e.species == "warden":
		# TENTACLE FRENZY runs on the tentacles' own clock.
		if not e.tentacles.special_attack(e.position, player if stealth <= 0 else Vector2(300, 360), float(e.hp) / e.max_hp): return false
		e.super_active = true
		e.super_count += 1
		e.super_name = "TENTACLE FRENZY"
		return true
	e.super_active = true
	e.super_time = 0.0
	e.super_count += 1
	e.super_name = SUPER_NAMES.get(e.species, "SUPER ATTACK")
	e.super_plan = super_plan(e)
	e.super_length = float(e.super_plan[-1].t) + 1.2 if not e.super_plan.is_empty() else 3.0
	hold_rest(e)
	burst(e.eye_position(), Color(1.0, 0.85, 0.5), 20)
	match e.species:
		"bloat": e.bloat.maelstrom = true
		"veilwing": e.veilwing.storm = true
		"orrery": e.orrery.grand = true
		"snowman":
			e.snowman.whiteout = true
			e.super_length = float(e.super_plan[-1].t) + Whiteout.warning(e.stage) + Whiteout.blast_time(e.stage) + Whiteout.BREAK_TIME
		"leviathan": e.leviathan.ambush = true
		"phoenix":
			# Recall the outgoing volley before the new safe lane is marked.
			for i in range(bullets.size() - 1, -1, -1):
				var shot: Dictionary = bullets[i]
				if shot.get("feather", false) and not shot.friendly:
					burst(shot.p, Color("ffc977"), 3)
					bullets.remove_at(i)
			e.phoenix.super_nova()
		"colossus": e.colossus.shellstorm = true
		"mammoth": e.mammoth.herd_on = true
		"mantis": e.mantis.dance_on = true
	return true

func end_super(e: Node2D) -> void:
	e.super_active = false
	e.super_plan.clear()
	# No rest after it (sf95): its next attack starts as soon as it is between attacks.
	e.super_kick = SUPER_KICK
	e.super_wait = rng.randf_range(SUPER_NEXT.x, SUPER_NEXT.y)
	match e.species:
		"bloat": e.bloat.end_maelstrom()
		"veilwing": e.veilwing.storm = false
		"orrery":
			e.orrery.grand = false
			prism = {}
		"snowman":
			e.snowman.whiteout = false
			e.snowman.cover.beat = -1
		"leviathan":
			e.leviathan.ambush = false
			remove_lev_twin(e)
		"phoenix":
			e.phoenix.supernova = false
			e.phoenix.super_on = core_closed(e)
		"colossus": e.colossus.shellstorm = false
		"mammoth": e.mammoth.herd_on = false
		"mantis": e.mantis.dance_on = false
		"cantor": e.cantor.end_chorus()
		"strix": e.strix.end_night()
		"djinn": e.djinn.end_wishes()

## (sf105) SCYTHE DANCE: seconds between its waves, and where its clear spots may be.
const DANCE_GAP := 1.4
const DANCE_AREA := Rect2(140, 160, 720, 410)
## (sf104) DRILL STORM: seconds between salvos, how fast its drills turn (rad/s; a claw's own drills
## turn at 1.7), a pincer's aim above/below the ship and how long its drills fly on before turning,
## and how long the closing wall's lanes are marked.
const DRILL_SALVO_GAP := 1.2
const DRILL_TURN := 2.8
const PINCER_SPREAD := 160.0
const PINCER_HOLD := 0.35
const DRILL_WALL_TELL := 0.8

## The super attack's timeline for this boss (times in seconds from its start).
func super_plan(e: Node2D) -> Array:
	var plan: Array = []
	var k: int = clampi(stage, 1, 5)
	match e.species:
		"bloat":
			# MAELSTROM: it swells into its spiny ball and sprays a double spiral of stone spikes.
			for i in range(MAELSTROM_SALVOS):
				plan.append({"t": 1.1 + i * 0.12, "do": "spiral", "i": i})
		"orrery":
			# GRAND ALIGNMENT (sf60): its rings spin wild and its eye splits its beam through them
			# into a fan of prism beams that sweeps across the screen (marked first), then back the
			# other way. The break gives the ship time to find the next gap.
			plan.append({"t": 0.3, "do": "prism", "dir": 1.0})
			var second_sweep := 0.3 + PRISM_TELL + PRISM_FIRE + 0.8
			plan.append({"t": second_sweep, "do": "prism", "dir": -1.0})
			plan.append({"t": second_sweep + PRISM_TELL + PRISM_FIRE + 0.1, "do": "wait"})
		"harvester":
			# DRILL STORM: salvo after salvo of homing drills. (sf104, Jim: "buff drill storm, its too
			# easy compared to other supers"; it was three slow-turning fans.) Fans and pincers take
			# turns (a pincer's two streams go wide above and below the ship, then close in), the drills
			# turn faster, and from sector 3 it ends with a marked wall of straight drills with one gap.
			var salvos := 3 if k <= 2 else 4
			for i in range(salvos):
				plan.append({"t": 0.6 + i * DRILL_SALVO_GAP, "do": "drills" if i % 2 == 0 else "pincer", "n": 5 + (k + 1) / 2})
			if k >= 3:
				# Two walls, the second's gap one or two lanes from the first's.
				var wall_gap := rng.randi_range(0, 4)
				var t0 := 0.6 + salvos * DRILL_SALVO_GAP
				for wv in range(2):
					plan.append({"t": t0 + wv * 1.3, "do": "drill_wall_mark", "gap": wall_gap})
					plan.append({"t": t0 + wv * 1.3 + DRILL_WALL_TELL, "do": "drill_wall", "gap": wall_gap})
					wall_gap = clampi(wall_gap + (rng.randi_range(0, 1) * 2 - 1) * rng.randi_range(1, 2), 0, 4)
		"chrysalis":
			# WEB CAGE: waves of nets fill every lane but one; the gap moves each wave.
			var gap := rng.randi_range(1, 2)
			for i in range(3):
				plan.append({"t": 0.3 + i * 1.5, "do": "cage_mark", "gap": gap})
				plan.append({"t": 1.0 + i * 1.5, "do": "cage", "gap": gap})
				gap = clampi(gap + (rng.randi_range(0, 1) * 2 - 1) * rng.randi_range(1, 2), 0, 4)
		"veilwing":
			# TORNADO STORM: its wings beat on and on, throwing a tornado at your height every beat.
			for i in range(5 + k / 2): plan.append({"t": 0.5 + i * 0.6, "do": "tornado"})
		"mirror":
			# MIRROR IMAGE (sf68; SHATTER STORM before): its drones build a giant copy of your ship
			# that follows your height a moment late and fires your own volley back at you. It ends
			# when the copy shatters and the drones are home (update_mirror ends it then; the last
			# step only caps it).
			plan.append({"t": 0.1, "do": "mirror_image"})
			plan.append({"t": 30.0, "do": "none"})
		"golem":
			# METEOR SHOWER: burning rocks rain down around you.
			for i in range(10 + k): plan.append({"t": 0.3 + i * 0.3, "do": "meteor"})
		"leviathan":
			# AMBUSH (sf89): five strikes from different edges, each lane marked, on the rig's own
			# clock; it is over when it is home (the "ambush_done" event; 20 s at most).
			plan.append({"t": 0.1, "do": "ambush"})
			plan.append({"t": 20.0, "do": "none"})
		"mammoth":
			# STAMPEDE (sf78): it trumpets and its herd thunders across in rows at three depths, each
			# row's lane marked first: the near row (fly up), the far row while it still runs (the
			# space between them), the mid row (down, once the near row has passed), and from
			# sector 3 the near row again while the mid row runs (up, across the mid row ahead of
			# its animals or between them). In sector 5 Rimetusk leads that last row itself.
			var rows: Array = [[0.3, 2, 3, 80.0], [1.3 if k < 3 else 1.1, 0, 3, 40.0], [2.9 if k < 3 else 2.8, 1, 2 if k < 3 else 3, 400.0]]
			if k >= 3: rows.append([4.6, 2, 2, 80.0])
			var clear := 0.0
			for r in rows:
				# (Grimfrost rides the first row.)
				plan.append({"t": r[0], "do": "herd", "lane": r[1], "n": r[2], "gap": r[3], "rider": r == rows[0]})
				clear = maxf(clear, float(r[0]) + MammothRig.herd_row_time(int(r[1]), int(r[2]), float(r[3]), k))
			if k >= 5: plan.append({"t": 4.6, "do": "lead"})
			# (Until the last animal has left the screen.)
			plan.append({"t": clear, "do": "wait"})
		"mantis":
			# (sf105) SCYTHE DANCE: waves of diagonal blade lanes, every lane but one marked, then
			# swept. The lanes run "/" then "\" by turns, so the clear spot is a diamond that
			# moves; the first is where the ship is, each next one 160–260 px away. From sector
			# 3 the last wave crosses both ways at once, leaving the diamond where they cross.
			var waves := 3 + (1 if k >= 3 else 0) + (1 if k >= 5 else 0)
			var gap: Vector2 = player.clamp(DANCE_AREA.position, DANCE_AREA.end)
			for i in range(waves):
				plan.append({"t": 0.5 + i * DANCE_GAP, "do": "dance", "family": 1 if i % 2 == 0 else -1, "gap": gap, "both": k >= 3 and i == waves - 1})
				gap = (gap + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(160.0, 260.0)).clamp(DANCE_AREA.position, DANCE_AREA.end)
			plan.append({"t": 0.5 + (waves - 1) * DANCE_GAP + MantisRig.DANCE_TELL + 0.9, "do": "wait"})
		"cantor":
			# (sf120) GRAND CHORUS: a duet with its flung tuning fork. Two verses; in each the fork
			# flies to a spot in the sky (never near the ship), the interference fades in, then the
			# beats: the loud bands hurt on each beat and drift between them. From sector 3 a verse
			# has more beats, from sector 5 they come faster and drift further.
			var beats := 3 + (1 if k >= 3 else 0)
			var gap2 := 1.0 if k < 3 else (0.95 if k < 5 else 0.85)
			var rate := 0.3 if k < 3 else (0.32 if k < 5 else 0.36)
			var spots: Array = [Vector2(820, 170), Vector2(560, 140), Vector2(330, 190), Vector2(700, 250), Vector2(440, 260), Vector2(200, 150), Vector2(980, 150), Vector2(620, 340)]
			var picked: Array = []
			for v in range(2):
				var apart: Array = spots.filter(func(p): return picked.is_empty() or p.distance_to(picked[-1]) > 250.0)
				var options: Array = apart.filter(func(p): return p.distance_to(player) > 220.0)
				if options.is_empty():
					apart.sort_custom(func(a, b): return a.distance_to(player) > b.distance_to(player))
					options = [apart[0]]
				picked.append(options[rng.randi_range(0, options.size() - 1)])
			var verse := CantorRig.FORK_FLY + CantorRig.TUNE_T + beats * gap2 + 0.15
			for v in range(2):
				plan.append({"t": 0.3 + v * verse, "do": "fork", "at": picked[v], "beats": beats, "gap": gap2, "rate": rate})
			plan.append({"t": 0.3 + 2.0 * verse - 0.9, "do": "wait"})
		"strix":
			# Three calls, each with one marked opening.
			var nt: float = StrixRig.NIGHT_T[k - 1]
			plan.append({"t": 0.3, "do": "night", "time": nt})
			plan.append({"t": 0.3 + nt, "do": "wait"})
		"djinn":
			# (sf130) THREE WISHES: three great orbs, 3 s apart, each swatted back more often; only
			# the wishes it is struck by can hurt it.
			for w in range(3):
				plan.append({"t": 0.4 + w * 3.0, "do": "wish"})
			plan.append({"t": 0.4 + 9.0, "do": "wait"})
		"colossus":
			# SHELLSTORM: waves of missiles fall across the screen, each wave's marks leaving one
			# row clear (the clear row moves each wave).
			var gap := rng.randi_range(1, 2)
			for i in range(3 + k / 3):
				plan.append({"t": 0.3 + i * 1.35, "do": "shell_wave", "gap": gap})
				# The clear row jumps one or two rows each wave.
				var jump: int = [-2, -1, 1, 2][rng.randi_range(0, 3)]
				if gap + jump < 0 or gap + jump > 3: jump = -jump
				gap = clampi(gap + jump, 0, 3)
			plan.append({"t": 0.3 + (3 + k / 3) * 1.35 + 0.6, "do": "wait"})
		"snowman":
			var cycle := Whiteout.warning(k) + Whiteout.blast_time(k) + Whiteout.BREAK_TIME
			for i in (3 if k == 5 else 2):
				plan.append({"t": 0.04 + i * cycle, "do": "calve", "beat": i})
	plan.sort_custom(func(a, b): return float(a.t) < float(b.t))
	return plan

func super_step(e: Node2D, s: Dictionary) -> void:
	var aim_at: Vector2 = player if stealth <= 0 else Vector2(300, 360)
	match s.do:
		"spiral":
			var center: Vector2 = e.position + e.bloat.ext(e.bloat.body_center())
			for arm in range(2):
				var dir := Vector2.from_angle(float(s.i) * 0.32 + arm * PI)
				if dir.x > 0.35: dir = Vector2(-dir.x, dir.y)   # always out toward the ship's side
				fire_shard(center + dir * e.bloat.body_radius(), dir * 160.0)
		"lane_at":
			mark_core_lane(Vector2(e.position.x + e.orrery.eye_point().x - OrreryRig.EYE_R * e.orrery.k, s.y))
		"prism":
			start_prism(e, float(s.dir))
		"mirror_image":
			e.mirror.start_image(profile.ship, Art.muzzles(profile.ship), build.levels, last_volley)
		"bolt":
			mark_column(s.x, 70.0, "bolt")
		"bolt_at_ship":
			mark_column(aim_at.x, 80.0, "bolt")
		"drills":
			var from: Vector2 = e.eye_position()
			var n: int = s.n
			for j in range(n):
				var ang: float = PI + lerpf(-0.9, 0.9, float(j) / maxf(1, n - 1))
				add_bullet({"p": from, "v": Vector2.from_angle(ang) * 280.0, "friendly": false, "damage": 1, "drill": true, "age": 0.0, "life": 4.5, "turn": DRILL_TURN})
		"pincer":
			# Two streams, aimed well above and below the ship, that turn in on it after a moment.
			var from_p: Vector2 = e.eye_position()
			var np: int = s.n
			for j in range(np):
				var side := -1.0 if j % 2 == 0 else 1.0
				var aim := aim_at + Vector2(-40.0 * (j / 2), side * PINCER_SPREAD)
				add_bullet({"p": from_p, "v": (aim - from_p).normalized() * 320.0, "friendly": false, "damage": 1, "drill": true, "age": 0.0, "life": 4.5, "turn": DRILL_TURN, "hold": PINCER_HOLD + 0.05 * (j / 2)})
		"drill_wall_mark":
			for lane in range(5):
				if lane != int(s.gap): mark_core_lane(Vector2(1000, 170.0 + lane * 105.0), false)
		"drill_wall":
			# Straight drills down every marked lane; the gap is the way through.
			for lane in range(5):
				if lane == int(s.gap): continue
				for d in range(2):
					add_bullet({"p": Vector2(1180.0 + d * 70.0, 170.0 + lane * 105.0), "v": Vector2(-560.0, 0.0), "friendly": false, "damage": 1, "drill": true, "straight": true, "age": 0.0, "life": 4.0})
		"cage_mark":
			for lane in range(5):
				if lane != int(s.gap): mark_core_lane(Vector2(1000, 170.0 + lane * 105.0), false)
		"cage":
			var from2: Vector2 = e.position + e.chrysalis.spinneret()
			for lane in range(5):
				if lane == int(s.gap): continue
				add_bullet({"p": from2, "v": Vector2(-560.0 - 20.0 * stage, 0.0), "friendly": false, "damage": 1, "webnet": true, "lane_y": 170.0 + lane * 105.0, "age": 0.0, "extra": 0.0, "cage": true, "twist": rng.randf() * TAU})
			burst(from2, Color("d8e2ea"), 10)
		"tornado":
			var front: Vector2 = e.position + e.veilwing.point(Vector2(-90, 0))
			var lane_y: float = clampf(aim_at.y, 200.0, 520.0)
			add_bullet({"p": Vector2(front.x - 30.0, lane_y), "v": Vector2(-290.0, 0.0), "friendly": false, "damage": 1, "tornado": true, "lane_y": lane_y, "age": 0.0, "seed": rng.randf() * TAU})
		"ring":
			var core: Vector2 = e.eye_position()
			var count := 18
			for j in range(count):
				var dir := Vector2.from_angle((float(j) + (0.5 if int(s.i) % 2 == 1 else 0.0)) * TAU / count)
				add_bullet({"p": core + dir * 30.0, "v": dir * 215.0, "friendly": false, "damage": 1, "dart": true, "straight": true, "age": 0.0})
			burst(core, Color("c8d8ff"), 10)
		"rake":
			mark_core_lane(Vector2(e.eye_position().x, aim_at.y))
		"meteor":
			# Aimed where the slanted band crosses the ship's height (so the far left is not safe):
			# the landing spot is worked back from there and may lie off the left edge.
			var want := clampf(aim_at.x + rng.randf_range(-170.0, 170.0), 30.0, 720.0)
			mark_column(want - (612.0 - aim_at.y) * METEOR_SLOPE, 84.0, "meteor")
		"ambush":
			e.leviathan.start_ambush()
			spawn_lev_twin(e)
		"shell_wave":
			e.colossus.shell_wave(int(s.gap))
		"herd":
			e.mammoth.herd_row(int(s.lane), int(s.n), float(s.gap), bool(s.get("rider", false)))
		"lead":
			e.mammoth.lead_herd()
		"dance":
			e.mantis.dance_wave(int(s.family), Vector2(s.gap) - e.position, bool(s.both))
		"night":
			e.strix.night_begin(float(s.time))
		"wish":
			e.djinn.wish_begin()
		"fork":
			e.cantor.chorus_verse(Vector2(s.at) - e.position, int(s.beats), float(s.gap), float(s.rate))
		"wait":
			pass
		"calve":
			e.snowman.cover.cast(player, e.stage, int(s.beat), float(s.t))

## Marks the line straight out from an open weak point; it blasts after LANE_TELL.
func mark_core_lane(origin: Vector2, blast: bool = true, style: String = "beam") -> void:
	core_lanes.append({"y": clampf(origin.y, 112.0, 608.0), "x": origin.x, "age": 0.0, "blast": blast, "style": style})

func mark_column(x: float, w: float, style: String) -> void:
	# The Golem's meteors fall on a slant from its side of the screen (up right to down left).
	var slope := METEOR_SLOPE if style == "meteor" else 0.0
	var lo := -420.0 if style == "meteor" else 40.0
	columns.append({"x": clampf(x, lo, 740.0), "w": w, "age": 0.0, "style": style, "seed": rng.randf() * 10.0, "slope": slope})

## A column's centre at height y: `x` is where it meets the ground (y 612); slanted columns lean
## right by `slope` px per px of height.
func column_x_at(col: Dictionary, y: float) -> float:
	return float(col.x) + (612.0 - y) * float(col.get("slope", 0.0))

func lane_blasting(lane: Dictionary) -> bool:
	return lane.age >= LANE_TELL and lane.age < LANE_TELL + LANE_FIRE

func update_core_lanes(delta: float) -> void:
	for i in range(core_lanes.size() - 1, -1, -1):
		var lane: Dictionary = core_lanes[i]
		lane.age += delta
		var blast: bool = lane.get("blast", true)
		if blast and lane_blasting(lane) and player.x < lane.x and absf(player.y - lane.y) < 12.0 + ship_pad(12):
			damage_player(HIT_HEAVY)
		if lane.age >= LANE_TELL + (LANE_FIRE if blast else 0.0): core_lanes.remove_at(i)
	for i in range(columns.size() - 1, -1, -1):
		var col: Dictionary = columns[i]
		var tell: float = col.get("tell", COLUMN_TELL)
		var fire: float = col.get("fire", COLUMN_FIRE)
		var before: bool = col.age >= tell
		col.age += delta
		var striking: bool = col.age >= tell and col.age < tell + fire
		if striking and not before:
			burst(Vector2(col.x, 600), {"bolt": Color("c8b8ff"), "crystal": Color("bff6ff")}.get(col.style, Color("ff9a40")), 6 if col.style == "bolt" else 14)
		if striking and absf(player.x - column_x_at(col, player.y)) < float(col.w) * 0.5 + ship_pad(12):
			damage_player()
		if col.age >= tell + fire: columns.remove_at(i)

## Whiteout reads the same moving cover for the storm and ship contact.
func update_storm(delta: float) -> void:
	var on: bool = is_instance_valid(boss) and boss.species == "snowman" and boss.super_active
	storm_fog = move_toward(storm_fog, 1.0 if on else 0.0, delta * (2.0 if on else 4.0))
	if storm_rect == null: return
	storm_rect.visible = storm_fog > 0.005
	if not storm_rect.visible: return
	var paint: ShaderMaterial = storm_rect.material
	paint.set_shader_parameter("amount", storm_fog)
	paint.set_shader_parameter("t", elapsed)
	paint.set_shader_parameter("low", Quality.low)
	var pressure := 0.0
	if on:
		var cover = boss.snowman.cover
		paint.set_shader_parameter("slab", cover.slab())
		paint.set_shader_parameter("drift", cover.drift)
		paint.set_shader_parameter("wake_size", Vector3(cover.width_at(0.0), cover.width_at(Whiteout.DEPTH), Whiteout.DEPTH))
		if cover.blasting(): pressure = 1.0
		elif cover.broken(): pressure = 1.0 - smoothstep(0.0, 0.24, cover.age - Whiteout.warning(cover.stage) - Whiteout.blast_time(cover.stage))
		elif cover.beat >= 0: pressure = 0.45 * smoothstep(Whiteout.warning(cover.stage) - 0.55, Whiteout.warning(cover.stage), cover.age)
	paint.set_shader_parameter("pressure", pressure)

## Where the meteor hangs at the top of the screen while its column is marked, and how far its
## path leans (px right per px up): it comes in diagonally from the Golem's side.
const METEOR_SLOPE := 0.55


## --- open cores (every boss) -----------------------------------------------------------------
## Every boss's weak point is open all fight long; it closes only for its super attack (and while
## it waits to start its first one). It will not be camped (sf76, reworked from sf55/sf57/sf59):
##   - A ship that stays lined up with its weak point (in front of it, within CAMP_LANE px of its
##     height, firing) for CORE_ALIGN_TIME seconds in a row makes it charge a CORE BEAM down that
##     line. Brief crossings never add up: leaving the line resets the count.
##   - It charges only between its attacks, and never while something else already blocks the
##     ship's way out (marked lanes and columns, the Orrery's prism fan, a pull toward the boss).
##   - The strike is marked for CORE_WARN s with its travel lane (CORE_HALF px either side of its
##     line). The line first turns after the ship (no faster than CORE_TRACK px/s where the ship
##     is), then holds still for the last CORE_LOCK s. Each form sends its own hazard through the lane and hurts at most
##     once (CORE_HIT HP, through the usual grace, stealth, dash, Deflector and halo).
##   - The weak point stays open and can be shot throughout. The boss holds its attacks while it
##     charges, fires and for CORE_RECOVER s after, then the beam cannot charge again for
##     CORE_COOLDOWN s.
##   - A super attack (running or about to start) cancels a charge or a beam; the count starts
##     again after it.
## (Until sf76 camping filled a meter over 4 s and was answered with a stream of heavy shots or a
## blast, and an attack started with the ship near the line also sent two shots down it; that
## second rule is gone, so aiming at the core is no longer punished on every attack. Rimetusk's
## own frost lance is replaced by this beam too.)
const CAMP_LANE := 70.0
const CORE_ALIGN_TIME := 3.0
const CORE_LOCK := 0.35
const CORE_RECOVER := 0.4
const CORE_COOLDOWN := Vector2(6.0, 8.0)
const CORE_HIT := 18
const CORE_TRACK := 160.0
## The beam starts this far in front of the weak point, and the line may turn at most this far
## from straight left (radians).
const CORE_BEAM_START := 30.0
const CORE_BEAM_TURN := 0.55
const CoreStrike = preload("res://scripts/core_strike.gd")
const CORE_BEAM_LOOK := CoreStrike.LOOK
## (Tests that time a boss's own attacks switch the core beam off.)
var core_pressure := true

## Is the boss's weak point closed for its super attack (running, or about to start)?
func core_closed(e: Node2D) -> bool:
	if e.species == "warden": return e.tentacles.special_active or e.super_shielded()
	return e.super_shielded()

## Is the ship lined up with the weak point (in front of it, at its height, firing, visible)?
func core_aligned(e: Node2D) -> bool:
	var eye: Vector2 = e.eye_position()
	var firing: bool = elapsed - last_player_shot < 0.4
	return firing and stealth <= 0 and player.x < eye.x - 60.0 and absf(player.y - eye.y) < CAMP_LANE

## Each boss's hazards that outlast its attacks (marked spots, shock waves, fire, spikes...): the
## beam waits for them to clear.
const CORE_BLOCKERS := {
	"bloat": ["marks"],
	"phoenix": ["pillars", "rings", "fire_trail"],
	"colossus": ["marks", "waves"],
	"mammoth": ["spikes", "icicles", "herd"],
	"mantis": ["blades", "dance", "marks", "thorn_aim"],
	"cantor": ["lanes", "rings", "columns", "waves", "chorus"],
	"kilnray": ["splinters"],
	"strix": ["feathers", "icicles"],
	"djinn": ["orbs", "cinders", "geysers", "bands"],
	"snowman": ["marks", "aim_marks"],
	"golem": ["marks"],
	"chrysalis": ["lanes"],
	"mirror": ["squad_mark", "kalei"],
}

## Something that already blocks the ship's way out: the beam waits for it to clear.
func core_escape_blocked(e: Node2D) -> bool:
	if not columns.is_empty() or not core_lanes.is_empty() or not prism.is_empty(): return true
	var rig = e.get(e.species) if e.species != "warden" else null
	if rig != null:
		for key in CORE_BLOCKERS.get(e.species, []):
			var list = rig.get(key)
			if list is Array and not list.is_empty(): return true
	if e.species == "bloat" and e.bloat.inhale > 0.0: return true
	if e.species == "mammoth" and e.mammoth.pull != Vector2.ZERO: return true
	if e.species == "strix" and (e.strix.night_t >= 0.0 or e.strix.phase in ["stare_tell", "stare", "dive", "climb"]): return true
	if e.species == "warden" and e.tentacles.dangerous(): return true
	return false

## The beam's part: "warn" (marked; the line turns, then locks), "fire", "recover" or "".
func core_beam_phase() -> String:
	if core_beam.is_empty(): return ""
	var t: float = core_beam.t
	if t < CORE_WARN: return "warn"
	if t < CORE_WARN + float(core_beam.get("duration", CORE_FIRE)): return "fire"
	return "recover"

func core_beam_locked() -> bool:
	return not core_beam.is_empty() and float(core_beam.t) >= CORE_WARN - CORE_LOCK

## The beam's line: from its start in front of the weak point to past the screen's edge.
func core_beam_ends() -> Array:
	var from: Vector2 = core_beam.origin
	return [from, from + Vector2.from_angle(float(core_beam.angle)) * 2000.0]

## Does the beam's band (CORE_HALF either side of its line) touch a ship at p with this hit radius?
## The autopilot anticipates the entire path. Damage is tested against the moving pieces.
func core_beam_touches(p: Vector2, radius: float) -> bool:
	if core_beam.is_empty(): return false
	var ends := core_beam_ends()
	var a: Vector2 = ends[0]
	var b: Vector2 = ends[1]
	# (Only in front of the beam's start: the band ends square there.)
	if (p - a).dot(b - a) < 0.0: return false
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < CORE_HALF + radius

## Readable cores (sf77, core_fx.gd): the glow and cover layers ride on the boss, drawn over it
## (and over its 3D view), and follow its hit flash and its cover.
func update_core_fx(e: Node2D, delta: float) -> void:
	e.core_flash = maxf(0.0, e.core_flash - delta)
	var closed: bool = core_closed(e) and e.boss_arrived()
	e.cover_amt = move_toward(e.cover_amt, 1.0 if closed else 0.0, delta * (4.0 if closed else 3.0))
	if e.core_fx.is_empty():
		for layer in ["cover", "glow"]:
			var fx := CoreFx.new()
			fx.boss = e
			fx.layer = layer
			if layer == "glow":
				var mat := CanvasItemMaterial.new()
				mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				fx.material = mat
			e.add_child(fx)
			e.core_fx.append(fx)
	# (Kept last among the boss's children, so they draw over its 3D view.)
	var n: int = e.get_child_count()
	if e.core_fx[0].get_index() != n - 2 or e.core_fx[1].get_index() != n - 1:
		e.move_child(e.core_fx[0], -1)
		e.move_child(e.core_fx[1], -1)
	for fx in e.core_fx: fx.queue_redraw()

func update_open_core(e: Node2D, delta: float) -> void:
	var rig = e.get(e.species) if e.species != "warden" else null
	if rig != null and "super_on" in rig: rig.super_on = core_closed(e)
	# (Rimetusk's own frost lance gave way to the core beam, sf76.)
	if e.species == "mammoth": e.mammoth.own_lance = false
	if not core_pressure: return
	var eye: Vector2 = e.eye_position()
	if not e.boss_arrived() or core_closed(e):
		# A super attack cancels a charge or a beam; lining up counts from zero after it.
		core_beam = {}
		core_align = 0.0
		return
	core_cooldown = maxf(0.0, core_cooldown - delta)
	if core_beam.is_empty():
		core_align = core_align + delta if core_aligned(e) and core_cooldown <= 0.0 else 0.0
		if core_align >= CORE_ALIGN_TIME and boss_resting(e) and not super_busy(e) and not core_escape_blocked(e):
			start_core_beam(e, eye)
		return
	step_core_beam(e, eye, delta)

func start_core_beam(e: Node2D, eye: Vector2) -> void:
	var look: Dictionary = CORE_BEAM_LOOK[e.species]
	var origin := eye - Vector2(CORE_BEAM_START, 0.0)
	core_beam = {"t": 0.0, "origin": origin, "angle": PI, "hit": false, "style": look.style, "color": look.color, "look": look, "duration": look.duration, "fired": false}
	core_align = 0.0
	hold_rest(e)
	burst(eye, Color(look.color, 1.0), 10)

func step_core_beam(e: Node2D, eye: Vector2, delta: float) -> void:
	var previous_t: float = core_beam.t
	core_beam.t = previous_t + delta
	# The boss holds its own attacks while it charges, fires and recovers.
	hold_rest(e)
	var t: float = core_beam.t
	if t < CORE_WARN - CORE_LOCK:
		# Tracking: the start follows the weak point, and the line turns after the ship, no faster
		# than CORE_TRACK px/s where the ship is.
		var origin: Vector2 = eye - Vector2(CORE_BEAM_START, 0.0)
		core_beam.origin = origin
		var dist := maxf(160.0, origin.distance_to(player))
		var want := clampf(wrapf((player - origin).angle() - PI, -PI, PI), -CORE_BEAM_TURN, CORE_BEAM_TURN) + PI
		core_beam.angle = move_toward(float(core_beam.angle), want, CORE_TRACK / dist * delta)
	elif not core_beam.get("locked", false):
		core_beam.locked = true
	var duration: float = core_beam.duration
	if t >= CORE_WARN and previous_t < CORE_WARN + duration:
		var look: Dictionary = core_beam.look
		if not core_beam.fired:
			core_beam.fired = true
			burst(core_beam.origin, look.color, 8)
		var protected: bool = invincible > 0 or stealth > 0 or dash_time > 0.0 or state != "playing"
		if not core_beam.hit and not protected:
			var local := (player - Vector2(core_beam.origin)).rotated(-float(core_beam.angle))
			local.y = -local.y
			var from := clampf((previous_t - CORE_WARN) / duration, 0.0, 1.0)
			var until := clampf((t - CORE_WARN) / duration, 0.0, 1.0)
			if CoreStrike.hits(look,local,ship_pad(12),from,until,core_strike_reach()):
				core_beam.hit = true
				damage_player(CORE_HIT)
	if t >= CORE_WARN + duration + CORE_RECOVER:
		core_beam = {}
		core_cooldown = rng.randf_range(CORE_COOLDOWN.x, CORE_COOLDOWN.y)
		core_align = 0.0

## Continue just beyond the left screen edge even when the lane is tilted.
func core_strike_reach() -> float:
	return maxf(160.0, (core_beam.origin.x + 72.0) / -cos(float(core_beam.angle)))

const PRISM_HALF := 14.0
const PRISM_SWEEP := 0.12

func start_prism(e: Node2D, dir: float) -> void:
	var eye: Vector2 = e.position + e.orrery.eye_point()
	if dir > 0.0:
		e.orrery.prism_aim = PI + clampf(wrapf((player - eye).angle() - PI, -PI, PI), -0.45, 0.45)
	var aim: float = e.orrery.prism_aim
	var n := 2 if stage < 3 else (3 if stage < 5 else 4)
	prism = {"t": 0.0, "n": n, "spread": 0.38 if n == 4 else 0.44, "a0": aim + PRISM_SWEEP * dir, "a1": aim - PRISM_SWEEP * dir, "dir": dir}

func prism_eye() -> Vector2:
	return boss.position + boss.orrery.eye_point() if is_instance_valid(boss) and boss.species == "orrery" else Vector2(1000, 360)

func prism_firing() -> bool:
	return not prism.is_empty() and float(prism.t) >= PRISM_TELL and float(prism.t) < PRISM_TELL + PRISM_FIRE

## The beams' angles `ahead` seconds from now (they hold still while marked).
func prism_angles(ahead: float = 0.0) -> Array:
	if prism.is_empty(): return []
	var f := clampf((float(prism.t) + ahead - PRISM_TELL) / PRISM_FIRE, 0.0, 1.0)
	# Both sweeps traverse the same arc, leaving room to hold a gap at range.
	var base: float = lerpf(float(prism.a0), float(prism.a1), f)
	var out := []
	var n: int = prism.n
	for i in range(n): out.append(base + (i - (n - 1) * 0.5) * float(prism.spread))
	return out

## How far p is from the nearest beam (INF if it is behind the eye).
func prism_gap(p: Vector2, angles: Array) -> float:
	var eye := prism_eye()
	var best := INF
	for a in angles:
		var d := Vector2.from_angle(float(a))
		var rel := p - eye
		if rel.dot(d) < 30.0: continue
		best = minf(best, absf(rel.dot(d.orthogonal())))
	return best

func update_prism(e: Node2D, delta: float) -> void:
	if prism.is_empty(): return
	prism.t = float(prism.t) + delta
	if prism_firing() and prism_gap(player, prism_angles()) < PRISM_HALF + ship_pad(12): damage_player(HIT_HEAVY)
	if float(prism.t) >= PRISM_TELL + PRISM_FIRE: prism = {}

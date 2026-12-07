extends "res://scripts/game_combat.gd"
## --- game layer 5 of 6 (sf98: game.gd split into layers, each extending the one below) ----
## drawing: the playfield, the HUD and its top bar, the sector results panel, shot looks,
## graphics quality and frame stats.
const WORLD_NAMES := ["THE HIVE", "THE DROWNED MOON", "THE HOLLOW MOON", "THE FOUNDRY", "THE SILK DEEP", "THE MIRROR REACH", "THE MOLTEN CRAG", "THE FROZEN WASTE", "THE ABYSSAL TRENCH", "THE EMBER SKY", "THE IRON FRONT", "THE WHITE STEPPE", "THE THORN GARDEN", "THE WRECK SHOALS", "THE SINGING FEN", "THE GLASSWORKS", "THE RIME FOREST", "THE GLASS SEA"]
## The HUD's shapes are batched into one mesh and its text drawn after it (see flush_hud): a few
## draw calls instead of about ninety.
var hud := FlatMesh.new()
var hud_texts: Array = []
var font := ThemeDB.fallback_font
const Ui = preload("res://scripts/ui_style.gd")
const Portraits = preload("res://scripts/ship_portrait.gd")

func autopilot_mode() -> String:
	if not autopilot_on: return "OFF"
	if autopilot_bosses: return "BOSS FIGHTS"
	return "ALL WORLDS" if autopilot_tour else "THIS WORLD"

## The top bar's centre during a surge: how long it has left, how many are down, and its elites
## (a red diamond each, hollow once downed).
func draw_surge_bar(n: CanvasItem) -> void:
	var left := clampf(1.0 - surge / surge_duration(), 0.0, 1.0)
	centre_labels(n, "SURGE  %d" % stage, "%d DOWN" % surge_downed, Pal.WARN)
	var r := Rect2(CENTRE_BAR.position + Vector2(0, 4), Vector2(CENTRE_BAR.size.x - 90.0, 6))
	n.draw_rect(r, Color("1c2a38"))
	n.draw_rect(Rect2(r.position, Vector2(r.size.x * left, r.size.y)), Color(Pal.WARN, 0.85))
	for i in range(surge_elites()):
		var c := Vector2(r.end.x + 20.0 + i * 24.0, r.position.y + 3.0)
		var pts := PackedVector2Array([c + Vector2(0, -8), c + Vector2(7, 0), c + Vector2(0, 8), c + Vector2(-7, 0), c + Vector2(0, -8)])
		var down := i < surge_elites_down
		if not down and i < surge_elites_sent: n.draw_colored_polygon(pts, Pal.DANGER)
		n.draw_polyline(pts, Color(Pal.DANGER, 0.45 if down or i >= surge_elites_sent else 1.0), 1.5)

## An elite's mark: red chevrons over it and a slow red ring (danger: it is tougher and it fights).
func draw_elite_mark(e: Node2D) -> void:
	var top: Vector2 = e.position + Vector2(0, -e.radius * 1.3 - 26.0)
	var beat := 0.5 + 0.5 * sin(elapsed * 4.0)
	for k in range(2):
		var y := top.y - k * 8.0
		fx.polyline(PackedVector2Array([Vector2(top.x - 9, y + 4), Vector2(top.x, y - 3), Vector2(top.x + 9, y + 4)]), 3.0, Color(Pal.DANGER, 0.95 - 0.3 * k))
	fx.arc(e.position, e.radius * 1.3 + 14.0 + 3.0 * beat, 0.0, TAU, 32, 2.0, Color(Pal.DANGER, 0.35 + 0.25 * beat))
	# Its health, while it has taken some.
	if e.hp < e.max_hp:
		var w := 54.0
		var bar := Rect2(e.position + Vector2(-w * 0.5, e.radius * 1.3 + 14.0), Vector2(w, 4))
		fx.draw_rect(bar, Color(0.05, 0.08, 0.12, 0.85))
		fx.draw_rect(Rect2(bar.position, Vector2(w * float(e.hp) / e.max_hp, 4)), Pal.BOSS_FULL)

## A stone spike (the Bloatmaw's shards), pointing along its flight.
func draw_shard(b: Dictionary) -> void:
	var form := 0
	if is_instance_valid(boss) and boss.species == "bloat": form = boss.bloat.form
	var big: bool = b.get("big", false)
	# It flies point first, spinning round its own axis like a drill.
	var dir: Vector2 = b.v.normalized()
	var length := 40.0 if big else 30.0
	BloatRig.drill(fx, b.p - dir * length * 0.5, dir, length, 9.0 if big else 7.0, float(b.get("spin", 0.0)) + float(b.get("age", 0.0)) * 18.0, form)

## --- SUPER ATTACKS ---------------------------------------------------------------------------
## Every boss has a SUPER ATTACK: a long, dense attack that is hard to dodge, during which it cannot
## be hurt (its core turns to stone, the Warden shuts its eye). One clock decides when, for every
## boss, the Warden's tentacle frenzy included: update_super is the only thing that starts one, so
## two can never overlap. (sf89, Jim's rules; starting values to playtest:)
##   - the first comes when the boss falls to 50% (SUPER_TRIGGER) or SUPER_FIRST seconds after it
##     becomes attackable, whichever is first. Damage that would take it below 50% before then stops
##     at 50%: it is shielded at once and starts it as soon as it can;
##   - a due super attack starts between the boss's attacks or as one winds down. (sf186, Jim:
##     "Maybe finish an attack first before starting the super attack") The attack it is in always
##     finishes first (it used to be cut short after SUPER_CUT); no new one starts meanwhile;
##   - "SUPER ATTACK INCOMING" shows for SUPER_WARN seconds first, the boss holding its attacks;
##   - no rest after it (sf95, Jim: "remove the idle time every after super attack so the boss can
##     attack again immediately"): for up to SUPER_KICK s after one ends, the moment the boss is
##     back between attacks (some wind down first: the Bloatmaw deflates, the Leviathan swims
##     home) its next attack starts at once;
##   - the next comes SUPER_NEXT seconds after the last one ends. No
##     other health floor: after the first, a strong build can kill it before the next.
const SUPER_TRIGGER := 0.5

## --- how the fusions look (sf148: each is its look on the hull: hulls/skills/*.gd) ---------------
## Their rings (WILDFIRE's fire, REFLECTOR's pulse) and a broken surge's wave.
func draw_fusion_rings() -> void:
	var h := hull_now()
	for ring in fusion_rings:
		var k: float = ring.t / ring_life(ring)
		var grow := 1.0 - pow(1.0 - k, 3.0)
		if ring.has("by"):
			# (sf151) A skill's ring (WILDFIRE's fire, REFLECTOR's pulse): its look on the hull.
			h.skill(ring.by).draw_ring(self, ring, k, grow)
		elif ring.kind == "clear":
			# A surge broken: a wide white-mint wave sweeping the screen.
			var rad3: float = 1300.0 * grow
			fx.arc(ring.p, rad3, 0.0, TAU, 64, 10.0 * (1.0 - k) + 2.0, Color(Pal.MINT, 0.6 * (1.0 - k)))
			fx.arc(ring.p, rad3 * 0.97, 0.0, TAU, 64, 3.0, Color(1, 1, 1, 0.7 * (1.0 - k)))

## The fusion forming: its look's forming cue (hulls/skills/fusion.gd).
func draw_fusion_cue() -> void:
	if fusion_cue.is_empty() or not Skills.FUSIONS.has(fusion_cue.id): return
	hull_now().skill(fusion_cue.id).draw_forming(self, fusion_cue.t, FUSION_CUE)

## Orbiters, wingmen and the Deflector shield around the ship.
func draw_companions() -> void:
	# (sf148) The skills' looks round the ship are the hull's (hulls/skills/*.gd); (sf151) whatever
	# the build holds, under the companions and over them (skill.gd layer).
	draw_skill_layer("under")
	if profile.companion == "manta":
		# (sf100) The baby void manta in the Wingman's slot (one per Wingman level, like the
		# wingmen): cute at rest, a little feral while monsters are about; its eye brightens just
		# before each bolt.
		var feral: bool = not enemies.is_empty()
		var glow := manta_glow()
		var marks: int = profile.manta_markings()
		var wps: Array = build.companion_points(player)
		for i in range(wps.size()):
			MantaArt.draw(self, wps[i], elapsed + i * 0.6, marks, feral, glow)
	elif CompanionArt.has(profile.companion):
		# (sf107) The Puffling, Moon kit, Watcher or Skull wisp; the Watcher eyes the nearest monster.
		# (sf110) Every companion flies from launch (build.companion_points); it fires only with
		# the Wingman skill.
		var tell := manta_glow()
		var wps2: Array = build.companion_points(player)
		for i in range(wps2.size()):
			var look := Vector2.RIGHT
			if profile.companion == "watcher":
				var near := nearest_enemy(wps2[i])
				if is_instance_valid(near): look = near.position - wps2[i]
			CompanionArt.draw(self, profile.companion, wps2[i], elapsed + i * 0.6, tell, look)
	else:
		for wp in build.companion_points(player):
			Art.player_ship(self, wp, 15, profile.levels, Color(0.75, 1.0, 1.0, 0.9), elapsed, profile.ship, false, profile.equipment)
	draw_skill_layer("over")

## (sf151) The looks of the build's skills that draw in layer `where` (hull.gd looks).
func draw_skill_layer(where: String) -> void:
	for look in hull_now().looks(build, where):
		look.draw_ship(self)

## (sf100) The manta's eye: brightening over the last EYE_LEAD seconds before its next bolt (the
## companions fire with every other volley), dark when it has not fired for a second.
func manta_glow() -> float:
	if elapsed - manta_shot_at > 1.0 or paused: return 0.0
	var t_next: float = shot_timer + (0.0 if volley_count % 2 == 0 else fire_interval())
	return clampf(1.0 - t_next / MantaArt.EYE_LEAD, 0.0, 1.0)

## (sf102) The final boss's entrance overlay: letterbox bars, the heartbeat, the shockwave and the
## name card (final_intro.gd).
func draw_intro() -> void:
	if intro_t >= 0.0: FinalIntro.draw_overlay(intro_layer, self, intro_t, intro_arrived, font, Quality.low)

## A column strike: a flickering band from top to bottom, then a lightning bolt or a falling
## meteor down it.
func draw_column(col: Dictionary) -> void:
	if col.style == "crystal":
		draw_crystal_column(col)
		return
	var x: float = col.x
	var w: float = col.w
	var bolt: bool = col.style == "bolt"
	# Meteors come in on a slant (see column_x_at): the band and trail are sheared along it.
	var slope: float = col.get("slope", 0.0)
	var shear := Transform2D(Vector2(1, 0), Vector2(-slope, 1), Vector2(slope * 612.0, 0))
	var fall_angle: float = atan(slope)
	if col.age < COLUMN_TELL:
		var warn: float = 0.5 + 0.5 * sin(float(col.age) * 30.0)
		var tint := Color(0.75, 0.55, 1.0) if bolt else Color(1.0, 0.45, 0.2)
		draw_set_transform_matrix(shear)
		draw_rect(Rect2(x - w * 0.5, 84, w, 580), Color(tint, 0.07 + 0.07 * warn))
		for side in [-1.0, 1.0]:
			draw_line(Vector2(x + side * w * 0.5, 84), Vector2(x + side * w * 0.5, 664), Color(tint, 0.3 + 0.3 * warn), 1.5)
		draw_set_transform(Vector2.ZERO)
		if not bolt:
			# The meteor's shadow grows on the ground; the burning boulder appears at the top of its
			# slanted path, shaking, before it drops.
			var t: float = float(col.age) / COLUMN_TELL
			draw_circle(Vector2(x, 620), w * 0.45 * t, Color(0.1, 0.02, 0.0, 0.5))
			var shake := Vector2(sin(float(col.age) * 53.0), cos(float(col.age) * 47.0)) * 2.0 * t
			var hang_y: float = lerpf(40.0, METEOR_TOP, smoothstep(0.0, 0.6, t))
			draw_meteor(Vector2(column_x_at(col, hang_y), hang_y) + shake, w * lerpf(0.6, 1.0, smoothstep(0.0, 0.6, t)), float(col.age), float(col.seed), 0.5, smoothstep(0.0, 0.25, t), fall_angle)
	else:
		var fade: float = 1.0 - clampf((float(col.age) - COLUMN_TELL) / COLUMN_FIRE, 0.0, 1.0)
		if bolt:
			var pts := PackedVector2Array()
			for k in range(13):
				var yy := 84.0 + k * 48.0
				pts.append(Vector2(x + (sin(k * 2.3 + float(col.seed) + float(col.age) * 40.0) * w * 0.3 if k > 0 and k < 12 else 0.0), yy))
			draw_rect(Rect2(x - w * 0.5, 84, w, 580), Color(0.8, 0.7, 1.0, 0.22 * fade))
			draw_polyline(pts, Color(0.75, 0.65, 1.0, 0.5 * fade), 10.0)
			draw_polyline(pts, Color(1, 1, 1, fade), 3.0)
		else:
			# The burning boulder plummets down the column and smashes into the ground.
			var fall: float = clampf((float(col.age) - COLUMN_TELL) / (COLUMN_FIRE * 0.55), 0.0, 1.0)
			var y: float = lerpf(METEOR_TOP, 612.0, fall * fall)
			if fall > 0.05:
				# The burning trail it leaves down its slanted path.
				draw_set_transform_matrix(shear)
				draw_rect(Rect2(x - w * 0.22, 84, w * 0.44, minf(y, 612.0) - 84), Color(1.0, 0.45, 0.12, 0.28 * fade))
				draw_rect(Rect2(x - w * 0.08, 84, w * 0.16, minf(y, 612.0) - 84), Color(1.0, 0.85, 0.5, 0.35 * fade))
				draw_set_transform(Vector2.ZERO)
			if fall < 1.0:
				draw_meteor(Vector2(column_x_at(col, y), y), w, float(col.age), float(col.seed), 1.0, 1.0, fall_angle)
			else:
				# Impact: a flash, a ring of fire and a scorched crater.
				var t: float = clampf((float(col.age) - COLUMN_TELL - COLUMN_FIRE * 0.55) / (COLUMN_FIRE * 0.45), 0.0, 1.0)
				draw_circle(Vector2(x, 616), w * (0.6 + 1.1 * t), Color(1.0, 0.55, 0.15, 0.45 * (1.0 - t)))
				draw_circle(Vector2(x, 616), w * (0.35 + 0.5 * t), Color(1.0, 0.9, 0.55, 0.8 * (1.0 - t)))
				draw_arc(Vector2(x, 616), w * (0.5 + 1.4 * t), PI, TAU, 24, Color(1.0, 0.7, 0.3, 0.9 * (1.0 - t)), 4.0)
				draw_set_transform(Vector2(x, 630), 0.0, Vector2(1.0, 0.3))
				draw_circle(Vector2.ZERO, w * 0.7, Color(0.12, 0.04, 0.02, 0.8 * (1.0 - t * 0.5)))
				draw_set_transform(Vector2.ZERO)

## The Orrery's crystal fault: the ground cracks and glows along a marked column, then a spire
## of crystal bursts up out of it to the top of the screen and shatters.
func draw_crystal_column(col: Dictionary) -> void:
	var x: float = col.x
	var w: float = col.w
	var ground := 640.0
	var seed: float = x * 0.37
	if col.age < COLUMN_TELL:
		var warn: float = 0.5 + 0.5 * sin(float(col.age) * 30.0)
		var t: float = float(col.age) / COLUMN_TELL
		draw_rect(Rect2(x - w * 0.5, 84, w, 580), Color(0.45, 0.9, 1.0, 0.06 + 0.06 * warn))
		for side in [-1.0, 1.0]:
			draw_line(Vector2(x + side * w * 0.5, 84), Vector2(x + side * w * 0.5, 664), Color(0.5, 0.95, 1.0, 0.3 + 0.3 * warn), 1.5)
		# The ground cracks open and glows; crystal tips push up through it.
		fx.ellipse(Vector2(x, ground), w * 0.62, 9.0, 0.0, Color(0.55, 0.95, 1.0, 0.35 + 0.25 * warn), Color(0.4, 0.9, 1.0, 0.0))
		for c in range(5):
			var cx: float = x + (c - 2) * w * 0.2
			var h: float = (14.0 + 10.0 * ((c * 7) % 3)) * t
			crystal_prism(Vector2(cx, ground + 2.0), Vector2.from_angle(-PI * 0.5 + (c - 2) * 0.12), h, 5.0, 1.0)
		fx.line(Vector2(x - w * 0.5, ground - 2), Vector2(x + w * 0.5, ground - 2), 3.0, Color(0.7, 1.0, 1.0, 0.5 + 0.4 * warn))
		fx.flush(self)
	else:
		var u: float = clampf((float(col.age) - COLUMN_TELL) / COLUMN_FIRE, 0.0, 1.0)
		var rise: float = clampf(u / 0.35, 0.0, 1.0)
		# A little overshoot as it bursts up, then it settles; it fades out at the end.
		var grow: float = rise + 0.08 * sin(PI * clampf((u - 0.3) / 0.25, 0.0, 1.0))
		var fade: float = 1.0 - smoothstep(0.6, 1.0, u)
		var reach: float = ground - 84.0
		# A cold glow up the column behind the crystals.
		fx.quad4(Vector2(x - w * 0.5, ground - reach * rise), Vector2(x + w * 0.5, ground - reach * rise), Vector2(x + w * 0.5, ground), Vector2(x - w * 0.5, ground), Color(0.5, 0.95, 1.0, 0.0), Color(0.5, 0.95, 1.0, 0.0), Color(0.5, 0.95, 1.0, 0.2 * fade), Color(0.5, 0.95, 1.0, 0.2 * fade))
		fx.ellipse(Vector2(x, ground), w * 0.75, 12.0, 0.0, Color(0.7, 1.0, 1.0, 0.55 * fade), Color(0.4, 0.9, 1.0, 0.0))
		# A cluster of hexagonal crystal prisms, back ones first: a tall central spire and shorter
		# ones leaning out either side. [x offset (× w), height (× reach), radius (× w), lean]
		for blade in [[-0.44, 0.42, 0.17, -0.32], [0.46, 0.48, 0.17, 0.3], [-0.26, 0.68, 0.22, -0.14], [0.3, 0.76, 0.22, 0.16], [0.02, 1.0, 0.31, 0.02]]:
			var bx: float = x + float(blade[0]) * w
			var lean: float = float(blade[3]) + 0.03 * sin(seed + float(blade[0]) * 9.0)
			crystal_prism(Vector2(bx, ground + 4.0), Vector2.from_angle(-PI * 0.5 + lean), reach * float(blade[1]) * grow, w * float(blade[2]), fade)
		# Rubble kicked up round the base.
		for j in range(6):
			var rx: float = x + (float(j) - 2.5) * w * 0.2 + sin(seed + j) * 6.0
			var ry: float = ground - 4.0 - 26.0 * sin(PI * minf(1.0, u * 2.5)) * (0.5 + 0.5 * absf(sin(seed * 3.0 + j)))
			var s: float = 4.0 + 2.0 * absf(sin(seed + j * 2.0))
			fx.tri(Vector2(rx - s, ry + s * 0.6), Vector2(rx + s, ry + s * 0.3), Vector2(rx + s * 0.2, ry - s), Color(0.22, 0.3, 0.42, fade))
		fx.flush(self)

## A hexagonal crystal prism with a pointed tip, seen a little from above: three side faces lit
## left to right (bright, mid, dark), each brighter toward the tip where it glows, faceted tip,
## a glowing core and white edge glints. Drawn into the shared batch.
func crystal_prism(base: Vector2, up: Vector2, h: float, r: float, alpha: float) -> void:
	if h < 1.0 or alpha <= 0.01: return
	var side := Vector2(-up.y, up.x)  # (to the right of the axis)
	var cap := minf(h * 0.3, r * 2.4)
	var shoulder := base + up * (h - cap)
	var apex := base + up * h
	# The hexagon's visible half: its rim points left to right, with depth (down toward us).
	var xs := [-1.0, -0.5, 0.5, 1.0]
	var ds := [0.0, 0.87, 0.87, 0.0]
	var squash := 0.28
	var low: Array = []
	var high: Array = []
	for k in range(4):
		var off: Vector2 = side * r * float(xs[k]) - up * r * squash * float(ds[k])
		low.append(base + off)
		high.append(shoulder + off)
	var faces := [[Color(0.5, 0.88, 1.0), Color(0.88, 1.0, 1.0)], [Color(0.12, 0.42, 0.8), Color(0.4, 0.8, 1.0)], [Color(0.04, 0.12, 0.34), Color(0.14, 0.36, 0.7)]]
	for f in range(3):
		var cb: Color = faces[f][0]
		var ct: Color = faces[f][1]
		cb.a = 0.9 * alpha
		ct.a = 0.95 * alpha
		fx.quad4(low[f], low[f + 1], high[f + 1], high[f], cb, cb, ct, ct)
	# The tip: three facets up to the apex.
	var tips := [Color(0.95, 1.0, 1.0, alpha), Color(0.55, 0.88, 1.0, alpha), Color(0.16, 0.4, 0.78, alpha)]
	for f in range(3):
		var c: Color = tips[f]
		fx.tri3(high[f], high[f + 1], apex, c, c, Color(1.0, 1.0, 1.0, alpha))
	# The glowing core up the middle, and glints along the lit edges.
	fx.quad4(base - side * r * 0.12, base + side * r * 0.12, shoulder + side * r * 0.08, shoulder - side * r * 0.08, Color(0.6, 1.0, 1.0, 0.0), Color(0.6, 1.0, 1.0, 0.0), Color(0.9, 1.0, 1.0, 0.4 * alpha), Color(0.9, 1.0, 1.0, 0.4 * alpha))
	fx.line(high[1], low[1], 1.4, Color(1.0, 1.0, 1.0, 0.55 * alpha))
	fx.line(high[2], low[2], 1.0, Color(0.6, 0.85, 1.0, 0.35 * alpha))
	# Fracture lines across the front face.
	for q in [0.3, 0.62]:
		var y0: Vector2 = low[1].lerp(high[1], q)
		var y1: Vector2 = low[2].lerp(high[2], q + 0.06)
		fx.line(y0, y1, 1.0, Color(0.85, 1.0, 1.0, 0.3 * alpha))
	fx.line(high[1], apex, 1.4, Color(1.0, 1.0, 1.0, 0.8 * alpha))
	fx.line(high[0], apex, 1.0, Color(1.0, 1.0, 1.0, 0.45 * alpha))

## The slab and Grimfrost's eyes stay readable above the storm.
func draw_storm_marks() -> void:
	if not is_instance_valid(boss) or boss.species != "snowman" or not boss.super_active: return
	var rig = boss.snowman
	var cover = rig.cover
	if cover.beat < 0: return
	cover.draw(fx, rig.clock)
	var charge := smoothstep(0.0, Whiteout.warning(cover.stage), cover.age)
	for hand in 2:
		var palm: Vector2 = boss.position + rig.hand_point(hand)
		var cold := Color(0.58, 0.94, 1.0, charge * (0.26 if cover.broken() else 0.72))
		fx.glow(palm, 32.0 + 45.0 * charge, cold)
		if not cover.broken():
			for i in 3:
				var angle: float = rig.clock * (2.7 + hand * 0.5) + TAU * i / 3.0
				var r: float = 16.0 + 32.0 * charge
				fx.arc(palm, r, angle, angle + 0.95, 8, 2.5, cold)
	for eye in SnowmanRig.EYES:
		var ep: Vector2 = boss.position + rig.head_point(eye)
		fx.glow(ep, 29.0, Color(1.0, 0.30, 0.12, 0.68))
		fx.disc(ep, 4.0, Color(1.0, 0.82, 0.55))
	fx.flush(self)

const METEOR_TOP := 118.0

## A burning boulder: the Golem's own rock, spinning, wrapped in fire that streams up behind it,
## with embers peeling off. `size` is the column width; `heat` 0..1 (0.5 while it hangs, 1 falling).
func draw_meteor(at: Vector2, size: float, age: float, seed: float, heat: float, alpha: float, angle: float = 0.0) -> void:
	var r: float = size * 0.62
	# Drawn in its own frame, turned so the flames stream back along its path.
	var frame := Transform2D(angle, at)
	draw_set_transform_matrix(frame)
	at = Vector2.ZERO
	# Flames streaming up behind it (it is falling down the screen).
	for f in range(7):
		var off: float = (f - 3) / 3.0
		var flick: float = 0.75 + 0.25 * sin(age * 38.0 + f * 1.9 + seed)
		var tail: float = r * (1.4 + 1.6 * heat) * flick * (1.0 - 0.35 * absf(off))
		var base := at + Vector2(off * r * 0.8, -r * 0.2)
		var tip := at + Vector2(off * r * 0.45 + sin(age * 20.0 + f) * r * 0.15, -r - tail)
		var col := Color(1.0, 0.35 + 0.2 * (1.0 - absf(off)), 0.08, 0.55 * alpha)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-r * 0.32, 0), base + Vector2(r * 0.32, 0), tip]), col)
	for f in range(4):
		var off: float = (f - 1.5) / 1.5
		var tail: float = r * (0.9 + 0.9 * heat) * (0.8 + 0.2 * sin(age * 45.0 + f * 2.3))
		draw_colored_polygon(PackedVector2Array([at + Vector2(off * r * 0.5 - r * 0.2, -r * 0.1), at + Vector2(off * r * 0.5 + r * 0.2, -r * 0.1), at + Vector2(off * r * 0.3, -r - tail)]), Color(1.0, 0.85, 0.4, 0.6 * alpha))
	# Heat haze around it.
	draw_circle(at, r * 1.7, Color(1.0, 0.45, 0.1, 0.16 * alpha))
	draw_circle(at, r * 1.2, Color(1.0, 0.6, 0.2, 0.25 * alpha))
	# The rock itself, spinning, lit orange from its molten cracks.
	var tex: Texture2D = GolemRig.BOULDER
	draw_set_transform_matrix(frame * Transform2D(age * 5.0 + seed, Vector2.ONE * r / 100.0, 0.0, Vector2.ZERO))
	draw_texture(tex, GolemRig.BOULDER_O, Color(1.25, 0.8, 0.55, alpha))
	draw_set_transform_matrix(frame)
	draw_circle(at + Vector2(r * 0.15, r * 0.2), r * 0.45, Color(1.0, 0.5, 0.1, 0.2 * alpha))
	# Embers peeling off.
	for e in range(6):
		var t: float = fposmod(age * 2.2 + e * 0.17 + seed, 1.0)
		var p := at + Vector2(sin(e * 2.1 + seed) * r * 1.1, -r * 0.4 - t * r * 2.4)
		draw_circle(p, 2.5 * (1.0 - t) + 1.0, Color(1.0, 0.8, 0.3, (1.0 - t) * alpha))
	draw_set_transform(Vector2.ZERO)

## A core lane: a flickering red band while it is marked, then a searing blast along it.
func draw_core_lane(lane: Dictionary) -> void:
	var y: float = lane.y
	var x: float = lane.x
	if lane.age < LANE_TELL:
		var warn: float = 0.5 + 0.5 * sin(float(lane.age) * 30.0)
		draw_rect(Rect2(0, y - 22, x, 44), Color(1.0, 0.25, 0.2, 0.08 + 0.07 * warn))
		var k := 0.0
		while k < x:
			draw_line(Vector2(k, y), Vector2(minf(k + 18.0, x), y), Color(1.0, 0.45, 0.35, 0.35 + 0.35 * warn), 2.0)
			k += 34.0
		for side in [-1.0, 1.0]:
			draw_line(Vector2(0, y + side * 22.0), Vector2(x, y + side * 22.0), Color(1.0, 0.35, 0.3, 0.25), 1.0)
	elif lane.get("blast", true):
		var fade: float = 1.0 - clampf((float(lane.age) - LANE_TELL) / LANE_FIRE, 0.0, 1.0)
		match String(lane.get("style", "beam")):
			"tentacle":
				# The Warden's tentacle lashes out along the line, writhing, and pulls back.
				var reach := x * clampf((float(lane.age) - LANE_TELL) / 0.12, 0.0, 1.0)
				var pts := PackedVector2Array()
				var k2 := x
				while k2 >= x - reach:
					pts.append(Vector2(k2, y + sin(k2 * 0.035 + elapsed * 14.0) * 9.0 * (1.0 - (x - k2) / maxf(x, 1.0) * 0.5)))
					k2 -= 16.0
				if pts.size() >= 2:
					draw_polyline(pts, Color(0.12, 0.08, 0.1, fade), 26.0)
					draw_polyline(pts, Color(0.38, 0.2, 0.3, fade), 18.0)
					for j in range(0, pts.size(), 3): draw_circle(pts[j] + Vector2(0, 6), 3.5, Color(0.85, 0.6, 0.65, 0.8 * fade))
			"light":
				# The Veilwing's eyespot flashes a sheet of cold light down the line.
				draw_rect(Rect2(0, y - 24, x, 48), Color(0.45, 0.95, 0.95, 0.25 * fade))
				draw_rect(Rect2(0, y - 10, x, 20), Color(0.7, 1.0, 1.0, 0.7 * fade))
				draw_rect(Rect2(0, y - 3, x, 6), Color(1, 1, 1, fade))
			_:
				draw_rect(Rect2(0, y - 20, x, 40), Color(0.9, 0.7, 1.0, 0.28 * fade))
				draw_rect(Rect2(0, y - 9, x, 18), Color(1.0, 0.85, 1.0, 0.7 * fade))
				draw_rect(Rect2(0, y - 3, x, 6), Color(1, 1, 1, fade))

## A jagged lightning arc: the look of the skill that threw it (sf151: arc.by; skill.gd draw_arc).
func draw_arc_bolt(arc: Dictionary) -> void:
	hull_now().skill(String(arc.get("by", ""))).draw_arc(self, arc)

## XP bar, level and the skill row.
func draw_build_hud() -> void:
	var frac := float(build.xp) / float(build.next_xp())
	hud.draw_rect(Rect2(0, 79, 1280, 5), Color("0c1d27"))
	hud.draw_rect(Rect2(0, 79, 1280 * frac, 5), Color(0.35, 1.0, 0.55, 0.9))
	# (sf90) From the left: the controls hint that sat here is gone.
	var x := 106.0
	# The level badge sits in the bottom bar, just before the skill icons.
	hud.round_rect(Rect2(x - 78.0, 678, 60, 24), 8, Color(0.05, 0.15, 0.1, 0.9), Color(0.35, 1.0, 0.55, 0.5))
	hud_label_centered(x - 48.0, 696, "LV %d" % build.level, 16, Color(0.55, 1.0, 0.65))
	# (sf92) Fusions first: a pill with the fusion's name, edged in both skills' colours.
	for f in build.fusions():
		var name: String = Skills.FUSIONS[f].name
		var tw: float = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var parts: Array = Skills.FUSIONS[f].parts
		hud.round_rect(Rect2(x - 16, 677, tw + 32, 26), 13, Color(0.1, 0.06, 0.16, 0.95), Color(FUSION_COL, 0.7))
		hud.disc(Vector2(x - 7, 690), 3.0, Skills.KIND_COLORS[Skills.SKILLS[parts[0]].kind])
		hud.disc(Vector2(x + tw + 7, 690), 3.0, Skills.KIND_COLORS[Skills.SKILLS[parts[1]].kind])
		hud_label(Vector2(x, 696), name, 15, FUSION_COL)
		x += tw + 44.0
	for id in Skills.SKILLS:
		var l: int = build.lv(id)
		if l <= 0: continue
		if x > 900.0: break
		var col: Color = Skills.KIND_COLORS[Skills.SKILLS[id].kind]
		hud.disc(Vector2(x, 690), 15.0, Color(col, 0.14))
		SkillArt.icon(hud, id, Vector2(x, 690), 11.0, col)
		for k in range(l): hud.draw_rect(Rect2(x - 9 + k * 7, 707, 5, 3), col)
		x += 36.0

func label_at(at: Vector2, text: String, size: int, color: Color = Color("e0edf4")) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## (sf90) The top bar, simplified: hull on the left, the boss's (or the swarm's) bar in the centre
## (drawn every frame on its own layer: draw_live_hud), and on the right the missiles and laser with
## their keys and the pause key (touch: the counts are on their buttons and the pause button sits
## here). Score, shards, the weapon's name and the sector are on the pause screen and the results.
const HUD_DIM := Color("6d9aad")
const HULL_CARD := Rect2(24, 12, 300, 56)
## (sf106) Cutout insets in picture pixels (left, top, right, bottom), set by the touch controls.
var hud_inset := Vector4.ZERO
func draw_top_hud() -> void:
	hud.draw_rect(Rect2(0, 0, 1280, 78), Color("07111f"))
	hud.draw_rect(Rect2(0, 76, 1280, 2), Color(0.2, 0.45, 0.55, 0.35))
	# (sf106) A phone's cutout or rounded corner (rare: see ui_style.safe_insets) moves it in.
	var o := Vector2(hud_inset.x, hud_inset.y)
	var hc := Rect2(HULL_CARD.position + o, HULL_CARD.size)
	hud.round_rect(hc, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
	# Hull: a bar with its percentage. Mint when healthy, orange under half, pulsing red under a
	# quarter; a pale trail shows what the last hit took, and the card flashes with its cost.
	var frac := hull_fraction()
	var col := Pal.MINT if frac > 0.5 else (Pal.WARN if frac > 0.25 else Pal.DANGER)
	if frac <= 0.25: col.a = 0.65 + 0.35 * sin(elapsed * 8.0)
	if hull_flash > 0.0:
		hud.round_rect(hc, 8, Color(Pal.DANGER, 0.22 * hull_flash), Color(Pal.DANGER, 0.8 * hull_flash))
	# (sf106) A shield crest instead of a tiny HULL label; the number is the thing to read.
	hud_icons.append(["hull", Vector2(46, 28) + o, 8.0, Color(col, 1.0)])
	if hull_flash > 0.0 and hull_last_hit > 0:
		hud_label(Vector2(64, 35) + o, "-%d" % hull_last_hit, 17, Color(Pal.DANGER, hull_flash))
	var pct := "%d%%" % ceili(frac * 100.0)
	hud_label(Vector2(310 - Ui.width(pct, 22, true), 37) + o, pct, 22, Color(col, 1.0), true)
	var bar := Rect2(Vector2(38, 44) + o, Vector2(272, 12))
	hud.round_rect(bar.grow(1.0), 4, Color("1c2a38"), Color(0.3, 0.4, 0.5, 0.4))
	if hull_lag > frac: hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * hull_lag, bar.size.y)), Color(1.0, 0.92, 0.85, 0.5))
	if frac > 0.0:
		hud.round_rect(Rect2(bar.position, Vector2(maxf(4.0, bar.size.x * frac), bar.size.y)), 3, col)
		hud.draw_rect(Rect2(bar.position + Vector2(2, 2), Vector2(maxf(0.0, bar.size.x * frac - 4.0), 3)), Color(1, 1, 1, 0.3 * col.a))
	# A tick at every hull point (20 HP).
	for i in range(1, max_hull()):
		var x := bar.position.x + bar.size.x * float(i) / max_hull()
		hud.draw_rect(Rect2(x - 0.5, bar.position.y, 1.5, bar.size.y), Color(0.03, 0.07, 0.11, 0.8))
	# (sf109) The ARMORY's shield: a bubble and a pip for each hit it still blocks.
	if armor_shield > 0:
		hud_icons.append(["shield", Vector2(168, 28) + o, 7.5, SHIELD_COL])
		for i in range(maxi(shield_full, armor_shield)):
			var pc := Vector2(188 + i * 14, 28) + o
			if i < armor_shield: hud.round_rect(Rect2(pc - Vector2(5, 5), Vector2(10, 10)), 3, SHIELD_COL, Color(1, 1, 1, 0.5))
			else: hud.round_rect(Rect2(pc - Vector2(5, 5), Vector2(10, 10)), 3, Color(SHIELD_COL, 0.12), Color(SHIELD_COL, 0.45))
	if mobile_mode:
		# (sf165, Jim: "Display the number of shards on the screen") The shards to spend in the
		# ARMORY, right of the centre bar (left of PAUSE).
		var sc := Rect2(Vector2(1000 - hud_inset.z, 12 + o.y), Vector2(196, 56))
		hud.round_rect(sc, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
		var amount := grouped(profile.credits)
		var fs := 22
		while fs > 14 and Ui.width(amount, fs, true) > sc.size.x - 52: fs -= 1
		hud_icons.append(["shard", Vector2(sc.position.x + 22, sc.get_center().y), 8.0, Pal.GOLD])
		hud_label(Vector2(sc.position.x + 38, sc.get_center().y + fs * 0.36), amount, fs, Pal.GOLD, true)
		return
	# Keyboard: missiles (X), the laser (C) and pause (P), each with its key. (sf106) Each is an
	# icon and a count badge, the same badge as on the touch buttons; the dash (with the dash
	# drive) gets its cooldown ring, as on touch.
	# (sf110) The missile card shows only while a missile is aboard.
	var cards := [Rect2(1084, 12, 96, 56), Rect2(1190, 12, 66, 56)]
	if missiles > 0: cards.append(Rect2(924, 12, 150, 56))
	for card in cards:
		hud.round_rect(card, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
	var amber := Color("ffdc7a")
	if missiles > 0:
		hud_icons.append(["missile", Vector2(950, 44), 11.0, amber])
		hud_badges.append([Vector2(992, 44), missiles, amber])
		key_cap(Vector2(1052, 26), "X")
	hud_icons.append(["laser", Vector2(1104, 44), 10.0, Color(Pal.MINT, 1.0 if laser > 0 else 0.4)])
	hud_badges.append([Vector2(1146, 46), laser, Pal.MINT])
	key_cap(Vector2(1166, 24), "C")
	hud_icons.append(["pause", Vector2(1223, 50), 8.0, HUD_DIM])
	key_cap(Vector2(1223, 26), "P")
	if bombs > 0:
		# (sf109) Blast bombs (B), beside the hull card.
		var bcard := Rect2(Vector2(330, 12) + o, Vector2(58, 56))
		hud.round_rect(bcard, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
		hud_icons.append(["bomb", bcard.get_center() + Vector2(-13, 4), 8.0, BOMB_COL])
		hud_badges.append([bcard.get_center() + Vector2(13, 14), bombs, BOMB_COL])
		key_cap(bcard.position + Vector2(41, 14), "B")
	if shields > 0:
		# (sf127) ARMORY shields carried (F), beside the hull card: raise one when it counts.
		# (Under the bomb card when both are aboard: the boss bar takes the space to the right.)
		var scard := Rect2(Vector2(330, 74 if bombs > 0 else 12) + o, Vector2(58, 56))
		hud.round_rect(scard, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
		hud_icons.append(["shield", scard.get_center() + Vector2(-13, 4), 8.0, Color(SHIELD_COL, 1.0 if armor_shield <= 0 else 0.45)])
		hud_badges.append([scard.get_center() + Vector2(13, 14), shields, SHIELD_COL])
		key_cap(scard.position + Vector2(41, 14), "F")
	if ices > 0:
		# (sf135) Ice bombs (I), under the bomb and shield cards.
		var icard := Rect2(Vector2(330, 12 + 62 * ((1 if bombs > 0 else 0) + (1 if shields > 0 else 0))) + o, Vector2(58, 56))
		hud.round_rect(icard, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
		hud_icons.append(["ice", icard.get_center() + Vector2(-13, 4), 8.0, Color(ICE_COL, 1.0 if ice_time <= 0.0 else 0.45)])
		hud_badges.append([icard.get_center() + Vector2(13, 14), ices, ICE_COL])
		key_cap(icard.position + Vector2(41, 14), "I")
	if can_dash():
		var dcard := Rect2(856, 12, 58, 56)
		hud.round_rect(dcard, 8, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35))
		var ready := dash_cooldown <= 0.0
		hud_icons.append(["dash", dcard.get_center(), 9.0, Color(Pal.WARN, 1.0 if ready else 0.45)])
		hud_rings.append([dcard.get_center(), 21.0, 1.0 if ready else 1.0 - dash_cooldown / DASH_COOLDOWN, Pal.WARN])

## (sf109) The ARMORY's shield and blast bomb colours.
const SHIELD_COL := Color(0.55, 0.9, 1.0)
const BOMB_COL := Color("ff8a5c")

## A keyboard key's cap with its letter, centred on `at`.
func key_cap(at: Vector2, letter: String) -> void:
	hud.round_rect(Rect2(at - Vector2(10, 10), Vector2(20, 20)), 4, Color("12222e"), Color(0.45, 0.62, 0.72, 0.6))
	hud_label_centered(at.x, at.y + 5, letter, 14, Pal.TEXT)
var hud_sig := []
func draw_hud_layer(n: CanvasItem) -> void:
	var t0 := Time.get_ticks_usec()
	draw_top_hud()
	hud.draw_rect(Rect2(0, 663, 1280, 57), Color("07111f"))
	if state in ["playing", "transition"]: draw_build_hud()
	flush_hud(n)
	FrameStats.draw_us += Time.get_ticks_usec() - t0
	FrameStats.section("hud_redraw", t0)

## Everything the HUD bars show, as they show it (to the pixel): when it changes, they redraw.
func hud_signature() -> Array:
	var frac := hull_fraction()
	var bar_w := 272.0
	var pulse := snappedf(sin(elapsed * 8.0), 0.1) if frac <= 0.25 else 0.0
	var sig := [state, mobile_mode, ceili(frac * 100.0), int(bar_w * frac), pulse,
		snappedf(hull_flash, 0.05), hull_last_hit, int(bar_w * hull_lag) if hull_lag > frac else -1, max_hull(),
		laser, missiles, hud_inset, (snappedf(dash_cooldown, 0.05) if can_dash() and not mobile_mode else -1.0), armor_shield, bombs, shields, ices, ice_time > 0.0, profile.credits]
	if state in ["playing", "transition"]:
		sig.append(int(1280.0 * float(build.xp) / float(build.next_xp())))
		sig.append(build.level)
		sig.append(build.levels.hash())
	return sig

## HUD text, drawn after the HUD's shapes (flush_hud), grouped by size.
func hud_label(at: Vector2, text: String, size: int, color: Color = Color("e0edf4"), heavy: bool = false) -> void:
	hud_texts.append([size, at, text, color, heavy])

func hud_label_centered(x: float, y: float, text: String, size: int, color: Color) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	hud_texts.append([size, Vector2(x - w * 0.5, y), text, color, false])

## (sf106) Icons, count badges and cooldown rings (ui_style.gd), drawn after the batched shapes.
var hud_icons: Array = []
var hud_badges: Array = []
var hud_rings: Array = []
func flush_hud(n: CanvasItem = self) -> void:
	hud.flush(n)
	for r in hud_rings: Ui.cooldown_ring(n, r[0], r[1], r[2], r[3], 3.0)
	for ic in hud_icons: Ui.icon(n, ic[0], ic[1], ic[2], ic[3])
	for b in hud_badges: Ui.count_badge(n, b[0], b[1], b[2], 14.0)
	hud_rings.clear()
	hud_icons.clear()
	hud_badges.clear()
	hud_texts.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	for t in hud_texts:
		n.draw_string(Ui.bold() if t.size() > 4 and t[4] else font, t[1], t[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t[0], t[3])
	hud_texts.clear()

## Text centred on x.
func label_centered(x: float, y: float, text: String, size: int, color: Color) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(x - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## A rounded panel (HUD backing).
var _panel := StyleBoxFlat.new()
func panel(rect: Rect2, fill: Color, border: Color = Color(0, 0, 0, 0), radius: int = 6) -> void:
	_panel.bg_color = fill
	_panel.border_color = border
	_panel.set_border_width_all(1 if border.a > 0.0 else 0)
	_panel.set_corner_radius_all(radius)
	draw_style_box(_panel, rect)

## A warning or hint banner: centred over the open playfield on a dark pill, edged in its colour.
const CALLOUT_X := 560.0
func callout(y: float, text: String, size: int, color: Color) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := clampf(CALLOUT_X, w * 0.5 + 24.0, 1256.0 - w * 0.5)
	# On touch screens the autopilot's TAKE CONTROL button sits here: banners go under it.
	if mobile_mode: y += 46.0
	panel(Rect2(x - w * 0.5 - 14.0, y - size - 5.0, w + 28.0, size + 15.0), Color(0.02, 0.05, 0.1, 0.72), Color(color, 0.55), 9)
	draw_string(font, Vector2(x - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## --- the top bar's centre: the boss's health, the swarm's, or the approach (sf90) -------------
## Until sf90 the boss's bar floated over the boss and the swarm's sat in the upper right; now both
## take the top bar's centre, where the eye finds them in the same place every fight.
const CENTRE := Rect2(392, 8, 496, 62)
const CENTRE_BAR := Rect2(408, 44, 464, 14)
var boss_bar_lag := 1.0
var boss_bar_boss: Node2D = null

## What the centre of the top bar is showing: the boss's name, THE SWARM or APPROACH.
func centre_title() -> String:
	if is_instance_valid(boss) or final_sector() or (tower and intro_t >= 0.0): return boss_name()
	if barrage >= 0.0: return "THE SWARM"
	return "SURGE" if surge_active() else "APPROACH"

func draw_live_hud(n: CanvasItem) -> void:
	if state != "playing": return
	panel_on(n, CENTRE, Color(0.05, 0.1, 0.16, 0.9), Color(0.25, 0.42, 0.52, 0.35), 8)
	if convoy != null:
		centre_labels(n, "PIP  %d%%" % (convoy.hearts * 20), "HOME  %ds" % maxi(0, ceili(Convoy.DURATION - elapsed)), Convoy.MINT if convoy.hearts > 2 else Pal.WARN)
		centre_bar(n, convoy.hearts / float(Convoy.HEARTS), convoy.hearts / float(Convoy.HEARTS), Convoy.MINT if convoy.hearts > 2 else Pal.WARN, Convoy.HEARTS)
	elif is_instance_valid(boss): draw_boss_bar(n, boss)
	elif barrage >= 0.0: draw_swarm_bar(n)
	elif surge_active(): draw_surge_bar(n)
	elif final_sector() or (tower and intro_t >= 0.0): draw_final_bar(n)
	else: draw_approach_bar(n)
	# Power-ups running out (mint: pickups), in the bottom bar's right end after the skill row.
	# (TWIN FIRE's time was in the old WEAPON card.)
	var effects := []
	if upgrade > 0: effects.append("TWIN FIRE %ds" % ceili(upgrade))
	if clones > 0: effects.append("CLONES %ds" % ceili(clones))
	if stealth > 0: effects.append("STEALTH %ds" % ceili(stealth))
	if not effects.is_empty():
		var text := "   ".join(effects)
		n.draw_string(font, Vector2(1248 - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 697), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Pal.MINT)

func panel_on(n: CanvasItem, rect: Rect2, fill: Color, border: Color = Color(0, 0, 0, 0), radius: int = 6) -> void:
	_panel.bg_color = fill
	_panel.border_color = border
	_panel.set_border_width_all(1 if border.a > 0.0 else 0)
	_panel.set_corner_radius_all(radius)
	n.draw_style_box(_panel, rect)

## The name at the left of the centre card, and a state word (with its symbol) at the right.
func centre_labels(n: CanvasItem, title: String, state_text: String, state_col: Color) -> float:
	var r := CENTRE_BAR
	n.draw_string(Ui.bold(), r.position + Vector2(0, -12), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Pal.TEXT)
	var sw: float = Ui.width(state_text, 15, true)
	n.draw_string(Ui.bold(), Vector2(r.end.x - sw, r.position.y - 12), state_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, state_col)
	return r.end.x - sw

## A bar in the centre card: trough, a pale trail of recent damage, the fill, ticks every 10%.
func centre_bar(n: CanvasItem, frac: float, lag: float, fill: Color, ticks: int = 10) -> void:
	var r := CENTRE_BAR
	panel_on(n, r.grow(2.0), Color(0.03, 0.06, 0.1, 0.95), Color(0.5, 0.65, 0.75, 0.5), 4)
	n.draw_rect(Rect2(r.position, Vector2(r.size.x * lag, r.size.y)), Color(1.0, 0.95, 0.85, 0.55))
	n.draw_rect(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), fill)
	n.draw_rect(Rect2(r.position, Vector2(r.size.x * frac, 3)), Color(1, 1, 1, 0.3))
	for i in range(1, ticks):
		var x := r.position.x + r.size.x * i / float(ticks)
		n.draw_line(Vector2(x, r.position.y + 1), Vector2(x, r.end.y - 1), Color(0.02, 0.04, 0.08, 0.6), 1.0)

func draw_boss_bar(n: CanvasItem, e: Node2D) -> void:
	if boss_bar_boss != e:
		boss_bar_boss = e
		boss_bar_lag = float(e.hp) / e.max_hp
	var frac: float = clampf(float(e.hp) / e.max_hp, 0.0, 1.0)
	# (sf102) As the final boss comes in, its bar fills from empty.
	if intro_t >= 0.0 and intro_arrived < 0.0:
		frac = minf(frac, FinalIntro.bar_fill(intro_t, intro_arrived))
		boss_bar_lag = frac
	boss_bar_lag = move_toward(boss_bar_lag, frac, 0.006) if boss_bar_lag > frac else frac
	var shielded: bool = e.super_shielded()
	var open: bool = e.weak_open() and not shielded
	# Its state: OPEN (the weak point's brackets), GUARDED, or SHIELDED (a padlock).
	var state_text := "SHIELDED" if shielded else ("OPEN" if open else "GUARDED")
	var state_col := Pal.STEEL if shielded else (Pal.WEAK if open else Color(Pal.STEEL, 0.75))
	var x := centre_labels(n, ("%s   %s" % [boss_name(), BossRush.clock(rush_time)]) if boss_rush else ("%s  %d" % [boss_name(), stage]), state_text, state_col)
	var icon := Vector2(x - 18, CENTRE_BAR.position.y - 18)
	if shielded: Pal.padlock(n, icon, 11.0, Pal.STEEL)
	elif open: Pal.brackets(n, Rect2(icon - Vector2(2, 2), Vector2(4, 4)), elapsed, 1.0)
	centre_bar(n, frac, boss_bar_lag, Pal.STEEL if shielded else Pal.BOSS_LOW.lerp(Pal.BOSS_FULL, frac))
	# The 50% line, until its first super attack: it is held there until that has run (sf89).
	if e.super_count == 0:
		var r := CENTRE_BAR
		var sx := r.position.x + r.size.x * SUPER_TRIGGER
		n.draw_line(Vector2(sx, r.position.y - 3), Vector2(sx, r.end.y + 3), Color(Pal.WEAK, 0.9), 2.0)

## The barrage's bar (sf83): what is left of the swarm, and marks at the two thirds where it grows
## fiercer.
func draw_swarm_bar(n: CanvasItem) -> void:
	var frac := barrage_left()
	barrage_lag = move_toward(barrage_lag, frac, 0.006) if barrage_lag > frac else frac
	var phase_text: String = ["", "II", "III"][barrage_phase()] if barrage < BARRAGE_CAP else "SCATTERING"
	centre_labels(n, "THE SWARM  %d" % stage, phase_text, Pal.WARN)
	centre_bar(n, frac, barrage_lag, Pal.BOSS_LOW.lerp(Pal.BOSS_FULL, frac))
	var r := CENTRE_BAR
	for k in [1, 2]:
		var x: float = r.position.x + r.size.x * k / 3.0
		n.draw_line(Vector2(x, r.position.y - 3), Vector2(x, r.end.y + 3), Pal.WARN, 2.0)

## Before the boss (or the swarm): the sector, and how far through its approach.
## (sf99) Sector 5's top bar for the moment before its boss comes in: no approach, no countdown,
## just who is coming (its health bar takes over as it enters).
func draw_final_bar(n: CanvasItem) -> void:
	if tower: centre_labels(n, "FLOOR %d  /  BOSS TOWER" % tower_floor, "BOSS", Pal.DANGER)
	elif boss_rush: centre_labels(n, "BOSS RUSH  /  %s" % BossRush.boss_name(rush_week), "FINAL FORM", Pal.DANGER)
	else: centre_labels(n, "SECTOR 5  /  %s" % stage_name(5), "FINAL BOSS", Pal.DANGER)
	var r := Rect2(CENTRE_BAR.position + Vector2(0, 4), Vector2(CENTRE_BAR.size.x, 6))
	n.draw_rect(r, Color("1c2a38"))

func draw_approach_bar(n: CanvasItem) -> void:
	var title := ("FLOOR %d" % tower_floor) if tower else ("SECTOR %d  /  %s" % [stage, stage_name(stage)])
	# (sf128) Above level 1 the level shows too.
	if run_level() > 1: title += "  /  %s" % LEVEL_NAMES[run_level() - 1]
	centre_labels(n, title, "APPROACH", Pal.STEEL)
	var prog: float = 1.0 if boss_spawned else clampf(elapsed / approach_end(), 0.0, 1.0)
	var r := Rect2(CENTRE_BAR.position + Vector2(0, 4), Vector2(CENTRE_BAR.size.x, 6))
	n.draw_rect(r, Color("1c2a38"))
	n.draw_rect(Rect2(r.position, Vector2(r.size.x * prog, r.size.y)), Color(Pal.STEEL, 0.8))

## --- the sector results panel (sf90; sf106 redesign) ------------------------------------------
## After a sector (or a tower floor), once any skill pick is made. (sf106) The shards earned lead,
## counting up; the sector strip shows how far the expedition has come; the bonuses are compact
## badges; then where you go next and what the shards buy (with its picture), and CONTINUE (solid
## mint) beside SAVE & EXIT (outlined).
const RESULTS_RECT := Rect2(290, 88, 700, 576)
## How long the shards count up (s).
const COUNT_UP := 0.7

## One tally row (kept for callers; the panel itself now uses badges).
func results_row(y: float, label: String, amount: String, col: Color, note: String = "") -> void:
	var r := RESULTS_RECT
	Ui.text(self, Vector2(r.position.x + 40, y), label, 17, Pal.TEXT)
	if not note.is_empty(): Ui.text(self, Vector2(r.position.x + 52 + Ui.width(label, 17), y), note, 15, Ui.SUB)
	Ui.right(self, r.end.x - 40, y, amount, 18, col)

## (sf131) The loadout card on the results panel: {"id", "fresh": true, "more"} for a look a goal
## just unlocked, or {"id", "have", "need", "text"} for the nearest goal still to meet, or {} once
## every look is the pilot's. (Looks are earned now, not bought: unlocks.gd.)
func results_goal() -> Dictionary:
	if not fresh_unlocks.is_empty(): return {"id": fresh_unlocks[0], "fresh": true, "more": fresh_unlocks.size() - 1}
	var id: String = Unlocks.next_goal(profile)
	if id.is_empty(): return {}
	var pr: Array = Unlocks.progress(profile, id)
	return {"id": id, "have": mini(int(pr[0]), int(pr[1])), "need": int(pr[1]), "text": Unlocks.text(id)}

func draw_results() -> void:
	draw_rect(Rect2(0, 79, 1280, 584), Color(0.015, 0.035, 0.07, 0.8))
	var r := RESULTS_RECT
	var appear := smoothstep(0.0, 0.25, results_age)
	Ui.panel(self, r, Pal.PANEL, Pal.EDGE, 16)
	var cx := r.get_center().x
	# Where, and what was cleared.
	var where := ("BOSS TOWER  ·  BEST FLOOR %d" % profile.tower_best) if tower else ("%s  ·  %s  ·  LEVEL %d %s" % [WORLD_NAMES[world - 1], stage_name(stage).to_upper(), run_level(), LEVEL_NAMES[run_level() - 1]])
	Ui.centered(self, cx, r.position.y + 40, where, 16, Ui.SUB)
	Ui.centered(self, cx, r.position.y + 82, ("FLOOR %d CLEAR" % tower_floor) if tower else ("SECTOR %d CLEAR" % stage), 38, Pal.TEXT, true)
	if not tower:
		Ui.sector_strip(self, Vector2(cx - 180, r.position.y + 118), 360, stage, stage + 1 if stage < 5 else 0)
	# The payout, counting up.
	var base: int = int(tally.get("salvage", 0))
	var no_hit: int = int(tally.get("no_hit", 0))
	var fast: int = int(tally.get("fast", 0))
	var total: int = int(tally.get("total", 0))
	# (sf133) A watched ad's +50% joins the total (counted up from where it was).
	var shown := ad_bonus + int(round(total * ease(clampf(results_age / COUNT_UP, 0.0, 1.0), 0.4)))
	var hero_y := r.position.y + (166 if not tower else 140)
	Ui.centered(self, cx, hero_y, "SHARDS EARNED", 16, Ui.SUB, true)
	var earned := "+" + grouped(shown)
	var ew := Ui.width(earned, 54, true)
	var pop := 1.0 + 0.12 * (1.0 - smoothstep(COUNT_UP, COUNT_UP + 0.25, results_age)) * smoothstep(COUNT_UP - 0.1, COUNT_UP, results_age)
	Ui.icon(self, "shard", Vector2(cx - ew * 0.5 - 22, hero_y + 38), 13.0 * pop, Pal.GOLD)
	Ui.text(self, Vector2(cx - ew * 0.5 + 4, hero_y + 58), earned, 54, Pal.GOLD, true)
	Ui.centered(self, cx, hero_y + 86, "%s shards banked" % grouped(profile.credits), 17, Color(Pal.GOLD, 0.8))
	# The bonuses, as badges (earned in gold, missed ones faint with a dash).
	var chips := []
	chips.append(["SALVAGE  %s" % grouped(base), Pal.GOLD, "shard", true])
	chips.append(["NO-HIT  +%s" % grouped(no_hit) if no_hit > 0 else "NO-HIT  —", Pal.GOLD if no_hit > 0 else Ui.FAINT, "check" if no_hit > 0 else "", no_hit > 0])
	if boss_sector() or fast > 0:
		chips.append(["FAST KILL  +%s" % grouped(fast) if fast > 0 else "FAST KILL  —", Pal.GOLD if fast > 0 else Ui.FAINT, "check" if fast > 0 else "", fast > 0])
	var extra: int = total - (base + no_hit + fast)
	if extra > 0: chips.append(["SCANNER  +%s" % grouped(extra), Pal.GOLD, "plus", true])
	if ad_bonus > 0: chips.append(["AD BONUS  +%s" % grouped(ad_bonus), Pal.GOLD, "play", true])
	var widths := []
	var row := 0.0
	for c in chips:
		var w := Ui.width(String(c[0]), 15, true) + 20.0 + (17.0 if String(c[2]) != "" else 0.0)
		widths.append(w)
		row += w + 10.0
	var x := cx - (row - 10.0) * 0.5
	var chip_y := hero_y + 104
	for i in range(chips.size()):
		var c: Array = chips[i]
		var a := smoothstep(0.15 + i * 0.08, 0.35 + i * 0.08, results_age)
		Ui.badge(self, Vector2(x, chip_y + (1.0 - a) * 8.0), String(c[0]), Color(c[1], a), 15, String(c[2]), bool(c[3]))
		x += float(widths[i]) + 10.0
	# A brief tally of the sector.
	var payoff := ""
	if tally.get("absorbed", 0) > 0:
		payoff = "Bulwark absorbed %d hull damage" % tally.absorbed
	elif tally.get("core_damage", 0) > 0:
		payoff = "Critical hits dealt %d core damage" % tally.core_damage
	elif tally.get("arc_kills", 0) > 0:
		payoff = "Arc Lightning destroyed %d" % tally.arc_kills
	elif tally.get("blocks", 0) > 0:
		payoff = "Deflector blocked %d" % tally.blocks
	if not payoff.is_empty(): Ui.centered(self, cx, chip_y + 43, payoff, 17, Pal.MINT)
	var lost := "No hull lost" if sector_hull_lost == 0 else "Hull lost %d" % sector_hull_lost
	var brief := "Score %s   ·   %s" % [grouped(score), lost]
	if surge_spawned > 0: brief += "   ·   Surge %d down" % surge_downed
	if boss_sector() and boss_clock > 0.0: brief += "   ·   Boss down in %d s" % ceili(boss_clock)
	elif not boss_sector(): brief += "   ·   Swarm survived"
	Ui.centered(self, cx, chip_y + 64, brief, 17, Ui.SUB)
	# Next destination (left card) and what the shards buy (right card).
	var card_y := chip_y + 80
	# (sf163, Jim: "remove it when all are already unlocked") With every look owned there is no
	# goal to show: the NEXT card takes the whole width.
	var goal := results_goal()
	var lc := Rect2(r.position.x + 28, card_y, 314 if not goal.is_empty() else 644, 112)
	var rc := Rect2(r.position.x + 358, card_y, 314, 112)
	Ui.panel(self, lc, Ui.CARD_HI, Color(Ui.OUTLINE, 0.6), 12)
	Ui.icon(self, "arrow", lc.position + Vector2(30, 38), 10.0, Pal.MINT)
	Ui.text(self, lc.position + Vector2(52, 44), "NEXT", 16, Pal.MINT, true)
	if tower:
		Ui.text(self, lc.position + Vector2(20, 76), "FLOOR %d" % (tower_floor + 1), 21, Pal.TEXT, true)
		Ui.text(self, lc.position + Vector2(20, 100), "+%d hull" % tower_heal(), 16, Ui.SUB)
	else:
		var next_stage_no := mini(stage, 4) + 1
		Ui.text(self, lc.position + Vector2(20, 76), "SECTOR %d  ·  %s" % [next_stage_no, stage_name(next_stage_no).to_upper()], 19, Pal.TEXT, true)
		Ui.text(self, lc.position + Vector2(20, 100), "+%d hull" % HEAL_SECTOR, 16, Ui.SUB)
	var thumb := Rect2(rc.position + Vector2(10, 12), Vector2(112, 88))
	if not goal.is_empty():
		Ui.panel(self, rc, Ui.CARD_HI, Color(Ui.OUTLINE, 0.6), 12)
		var id: String = goal.id
		draw_look_thumb(thumb, id)
		var tx := thumb.end.x + 12
		var look_name: String = Unlocks.name_of(profile, id)
		if goal.has("fresh"):
			Ui.text(self, Vector2(tx, rc.position.y + 36), "UNLOCKED", 15, Pal.MINT, true)
			Ui.text(self, Vector2(tx, rc.position.y + 64), look_name, 19, Pal.TEXT, true)
			var more := ("+%d more in SHIP" % int(goal.more)) if int(goal.more) > 0 else "In SHIP"
			Ui.text(self, Vector2(tx, rc.position.y + 90), more, 16, Ui.SUB)
		else:
			Ui.text(self, Vector2(tx, rc.position.y + 36), "NEXT LOOK", 15, Ui.SUB, true)
			Ui.text(self, Vector2(tx, rc.position.y + 64), look_name, 19, Pal.TEXT, true)
			# How close: a mint bar toward its goal, and the goal itself.
			var bar := Rect2(tx, rc.position.y + 76, rc.end.x - tx - 18, 6)
			Ui.panel(self, bar, Color("1c2a38"), Color(0, 0, 0, 0), 3)
			var frac := clampf(float(goal.have) / maxf(1.0, float(goal.need)), 0.0, 1.0)
			Ui.panel(self, Rect2(bar.position, Vector2(maxf(6.0, bar.size.x * frac), 6)), Pal.MINT, Color(0, 0, 0, 0), 3)
			var line := String(goal.text) + ("  %d/%d" % [int(goal.have), int(goal.need)] if int(goal.need) > 1 else "")
			var fs := 16
			while fs > 12 and Ui.width(line, fs) > rc.end.x - tx - 14: fs -= 1
			Ui.text(self, Vector2(tx, rc.position.y + 100), line, fs, Pal.MINT)
	# Under the buttons: their keys, or the autopilot's countdown.
	var hint := ("AUTOPILOT CONTINUES IN %d" % ceili(maxf(transition, 0.0))) if autopilot_on else ("" if mobile_mode else "ENTER  /  SPACE  to continue")
	if not hint.is_empty(): Ui.centered(self, cx, r.end.y - 10, hint, 15, Ui.FAINT)
	if not profile.save_error.is_empty(): Ui.centered(self, cx, 684, profile.save_error, 15, Pal.WARN)
	if appear < 1.0: draw_rect(r, Color(Pal.PANEL, 1.0 - appear))

## (sf131) A look's picture: a hull's render, or the companion itself.
func draw_look_thumb(box: Rect2, id: String) -> void:
	if Progression.GEAR.has(id):
		draw_part_thumb(box, id)
		return
	Ui.panel(self, box, Color(0.02, 0.05, 0.08, 0.9), Color(Ui.OUTLINE, 0.5), 8)
	CompanionArt.draw_any(self, id, box.get_center(), box.size.y / 48.0, elapsed, profile.equipment, profile.manta_markings())

## A gear part's picture (a cached render of the ship at that part), or its flight sprite.
func draw_part_thumb(box: Rect2, id: String) -> void:
	Ui.panel(self, box, Color(0.02, 0.05, 0.08, 0.9), Color(Ui.OUTLINE, 0.5), 8)
	var svc := Portraits.service(self)
	var k := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 2.0)
	var pic: Dictionary = svc.part_pic(profile.equipment, id, Vector2i((box.size * k).round())) if svc != null else {}
	if pic.has("tex"):
		draw_texture_rect(pic.tex, box, false)
	elif not Portraits.can_render():
		var g: Dictionary = profile.equipment.duplicate()
		g[Progression.GEAR[id].slot] = id
		Portraits.stand_in(self, box, g)

## --- the flight card on the pause screen (sf90): what the top bar no longer shows ----------------
## (sf162, Jim: "On pause screen, display the skills") The run's skills on the pause screen: its
## fusions first, then each skill taken, with its icon, name and a pip per level (filled: taken).
## As many as fit; the rest are counted in the corner.
func pause_skill_items() -> Array:
	var items := []
	for f in build.fusions(): items.append([f, String(Skills.FUSIONS[f].name), FUSION_COL, 0, 0])
	for id in Skills.SKILLS:
		var l: int = build.lv(id)
		if l > 0: items.append([id, String(Skills.SKILLS[id].name), Skills.KIND_COLORS[Skills.SKILLS[id].kind], l, int(Skills.SKILLS[id].max)])
	return items

func draw_pause_skills(r: Rect2, cols: int) -> void:
	const ROW := 28.0
	var items := pause_skill_items()
	# (sf164, Jim: "Just leave skills blank") No skills yet: no panel at all.
	if items.is_empty(): return
	# (sf163) The panel only as tall as its rows (up to `r`).
	var rows_needed := maxi(1, ceili(float(items.size()) / cols))
	r.size.y = minf(r.size.y, 52.0 + rows_needed * ROW)
	Ui.panel(self, r, Pal.PANEL, Pal.EDGE, 12)
	Ui.text(self, r.position + Vector2(18, 27), "SKILLS  ·  LV %d" % build.level, 15, Ui.SUB, true)
	if items.is_empty(): return
	var fit := int((r.size.y - 44.0) / ROW) * cols
	var shown := items.size() if items.size() <= fit else fit - 1
	if shown < items.size():
		var more := "+%d MORE" % (items.size() - shown)
		Ui.text(self, Vector2(r.end.x - 18 - Ui.width(more, 14, true), r.position.y + 27), more, 14, Ui.SUB, true)
	var cw := (r.size.x - 20.0) / cols
	for i in range(shown):
		var it: Array = items[i]
		var at := r.position + Vector2(10 + (i % cols) * cw, 40 + (i / cols) * ROW)
		var col: Color = it[2]
		var c := at + Vector2(14, ROW * 0.5)
		draw_circle(c, 11.0, Color(col, 0.16))
		SkillArt.icon(self, String(it[0]), c, 8.5, col)
		var pips: int = it[4]
		var room := cw - 34.0 - (pips * 7.0 + 8.0 if pips > 0 else 6.0)
		var size := 15
		while size > 11 and Ui.width(String(it[1]), size, true) > room: size -= 1
		Ui.text(self, at + Vector2(30, ROW * 0.5 + 5), String(it[1]), size, FUSION_COL if pips == 0 else Pal.TEXT, true)
		for k in range(pips):
			var pr := Rect2(at + Vector2(cw - 12 - (pips - k) * 7.0, ROW * 0.5 - 3), Vector2(5, 6))
			draw_rect(pr, col if k < int(it[3]) else Color(col, 0.22))

## (sf166) The in-flight ARMORY (its BUY and BACK buttons and previews: game.gd): each supply's
## name, what it gives this flight, its live preview, how many are aboard, then BUY.
func draw_flight_armory() -> void:
	draw_rect(Rect2(0, 79, 1280, 584), Color(0.015, 0.035, 0.07, 0.94))
	Ui.text(self, Vector2(100, 132), "ARMORY", 30, Pal.TEXT, true)
	Ui.text(self, Vector2(100 + Ui.width("ARMORY", 30, true) + 16, 132), "BUY INTO THIS FLIGHT  ·  THE FLIGHT IS PAUSED", 16, Ui.SUB, true)
	for i in range(SHOP_ITEMS.size()):
		var item: String = SHOP_ITEMS[i]
		var x := flight_armory_x(i)
		Ui.text(self, Vector2(x, 180), String(Progression.ITEMS[item].name), 20, Pal.TEXT, true)
		var gives := armory_gives(item)
		var fs := 16
		while fs > 12 and Ui.width(gives, fs) > FLIGHT_ARMORY_W: fs -= 1
		Ui.text(self, Vector2(x, 206), gives, fs, Pal.MINT)
		var n := armory_aboard(item)
		Ui.text(self, Vector2(x, 500), ("ABOARD  %d" % n) if n > 0 else "NONE ABOARD", 15, Pal.TEXT if n > 0 else Ui.SUB, true)
	if not profile.save_error.is_empty(): Ui.text(self, Vector2(100, 532), profile.save_error, 15, Pal.WARN)

## (sf162) The pause screen's SETTINGS (its buttons: game.gd settings_controls).
func draw_pause_settings() -> void:
	draw_rect(Rect2(0, 79, 1280, 584), Color(0.015, 0.035, 0.07, 0.9))
	var n: int = settings_controls.size()
	Ui.panel(self, Rect2(360, 130, 560, 130 + n * 86), Pal.PANEL, Pal.EDGE, 14)
	Ui.centered(self, 640, 182, "SETTINGS", 34, Pal.TEXT, true)
	Ui.centered(self, 640, 214, "The flight stays paused.", 16, Ui.SUB)

func draw_flight_card(at: Vector2) -> void:
	var r := Rect2(at, Vector2(560, 124))
	Ui.panel(self, r, Pal.PANEL, Pal.EDGE, 12)
	var where := ("BOSS TOWER  ·  FLOOR %d" % tower_floor) if tower else ("WORLD %d  ·  %s  ·  SECTOR %d: %s  ·  LEVEL %d" % [world, WORLD_NAMES[world - 1], stage, stage_name(stage).to_upper(), run_level()])
	Ui.text(self, at + Vector2(20, 28), where, 16, Ui.SUB)
	Ui.text(self, at + Vector2(20, 54), "SCORE", 15, Ui.SUB)
	Ui.text(self, at + Vector2(20, 80), grouped(score), 21, Pal.TEXT, true)
	# (sf111, Jim: "Remove the shot descriptions everywhere") The hull flown.
	Ui.text(self, at + Vector2(170, 54), "HULL", 15, Ui.SUB)
	Ui.text(self, at + Vector2(170, 80), String(Progression.GEAR[profile.equipment.hull].name) if Progression.GEAR.has(profile.equipment.hull) else "Standard hull", 18, Pal.TEXT, true)
	Ui.text(self, at + Vector2(370, 54), "SHARDS", 15, Ui.SUB)
	Ui.icon(self, "shard", at + Vector2(378, 73), 7.0, Pal.GOLD)
	Ui.text(self, at + Vector2(392, 80), grouped(profile.credits), 21, Pal.GOLD, true)
	Ui.text(self, at + Vector2(20, 110), "Salvage this sector %s%s   ·   +%s this flight" % [grouped(salvage), "   ·   no hit so far" if sector_hull_lost == 0 else "", grouped(run_credits)], 15, Color(Pal.GOLD, 0.85))
const C_DFFFB0 := Color("dfffb0")
const C_EFDCFF := Color("efdcff")
const C_FFF2C4 := Color("fff2c4")
const FRIEND_LOOKS := ['homing', 'needle', 'shell', 'orb', 'lance', 'reflected', 'manta', 'pet', 'pyreorb']
const ENEMY_LOOKS := ['bug', 'tornado', 'puffer', 'thorn', 'spine', 'shard', 'crystal', 'bolt', 'slug', 'debris', 'spore', 'webnet', 'web', 'glim', 'lightbolt', 'dart', 'mirrorshot', 'lava', 'fireball', 'frostbit', 'hail', 'tracer', 'flak', 'shrapnel', 'feather', 'cinder', 'bioorb', 'bubble', 'snowball', 'snowfrag', 'icicle', 'iceshard', 'rock', 'frag', 'drill', 'moonlet', 'scale', 'poison', 'coreshot', 'petal', 'pitseed', 'pollen', 'thornpod', 'cannonball', 'chainshot', 'snapbubble', 'rivet', 'dshell', 'needle', 'fennote', 'fenshard', 'fenhail', 'yardspark', 'ballspark', 'scrapnut', 'rimeneedle', 'pineneedle', 'icechunk', 'firedart', 'pyreorb', 'glassglob']
## The index of a shot's look in FRIEND_LOOKS or ENEMY_LOOKS (the first flag it has, in that order),
## or -1 for the plain shot.
func shot_look(b: Dictionary) -> int:
	var list: Array = FRIEND_LOOKS if b.friendly else ENEMY_LOOKS
	for k in range(list.size()):
		if b.get(list[k], false): return k
	return -1
var shot_batches: Array = [ShotBatch.new(), ShotBatch.new(), ShotBatch.new(), ShotBatch.new()]
var spark_batch := ShotBatch.new()
var spark_mesh: ArrayMesh

## A burst can leave 150 sparks on screen. Share one hexagon and only
## upload each spark's position and fade as the cloud moves.
func draw_sparks() -> void:
	if sparks.is_empty(): return
	if spark_mesh == null:
		var shape := FlatMesh.new()
		shape.dot(Vector2.ZERO, 2.4, Color.WHITE)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = shape.pts
		arrays[Mesh.ARRAY_INDEX] = shape.idx
		spark_mesh = ArrayMesh.new()
		spark_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for spark in sparks:
		spark_batch.put(spark.p, Vector2.RIGHT, 1.0, 1.0, Color(spark.color, minf(1.0, spark.life * 2)))
	spark_batch.send(get_canvas_item(), spark_mesh)
const SHOT_DIM := Color(0.8, 0.86, 0.9, 0.72)
var projectile_world := -1
var projectile_planet := 0

## Ordinary monster fire shares the planet's material. All six silhouettes use the
## existing effects batch, including the little volleys in a crowded barrage.
func draw_planet_shot(p: Vector2, velocity: Vector2) -> void:
	if world != projectile_world:
		projectile_world = world
		projectile_planet = StarMap.find_world(world).x
	var d := velocity.normalized()
	var side := d.orthogonal()
	match projectile_planet:
		0: # Khepri: a forked amber stinger with a resin sac.
			fx.tri(p + d * 9, p - d * 12 + side * 6, p - d * 3, Color("e6ad49"))
			fx.tri(p + d * 9, p - d * 3, p - d * 12 - side * 6, Color("b5752b"))
			fx.dot(p, 3.8, Color("fff2a0"))
		1: # Thalassa: a pressure bubble, with a luminous pearl in the centre.
			TrenchArt.bubble(fx, p, elapsed)
			fx.dot(p, 3.0, Color("f7cfef"))
		2: # Prismara: a rotating, two-faced amethyst fragment.
			var facet := side * (3.2 + 2.0 * absf(sin(elapsed * 9.0 + p.y * 0.02)))
			fx.tri(p + d * 10, p + facet, p - d * 9, Color("edc2ff"))
			fx.tri(p + d * 10, p - d * 9, p - facet, Color("a66be3"))
		3: # Ferrum: twin copper rails with a hot rivet nose.
			fx.line(p - d * 10 + side * 3, p + side * 3, 2.5, Color("dfa77f"))
			fx.line(p - d * 10 - side * 3, p - side * 3, 2.5, Color("ad7865"))
			ShoalsArt.rivet(fx, p, velocity)
		4: # Pyrrha: an ember with a tapering exhaust.
			CragArt.fireball(fx, p, velocity, elapsed)
		5: # Boreas: a blue ice lance with two swept crystal barbs.
			FrostArt.icicle(fx, p, velocity)
			fx.line(p - d * 2, p - d * 7 + side * 6, 2.0, Color("b6eeff"))
			fx.line(p - d * 2, p - d * 7 - side * 6, 2.0, Color("82c9ed"))

## A plain shot at `p` heading along `v`: `look` 0–3, stretched `sx` along and `sy` across.
func add_plain_shot(p: Vector2, v: Vector2, look: int = 0, sx: float = 1.0, sy: float = 1.0, col: Color = Color.WHITE) -> void:
	var d := v.normalized()
	if d == Vector2.ZERO: d = Vector2.RIGHT
	shot_batches[look].put(p, d, sx, sy, col)

## (sf109) The equipped hull's arsenal looks (set as the frame starts drawing).
func arsenal_now() -> Dictionary:
	return arsenal if not arsenal.is_empty() else hull_now().arsenal

## (sf109) How long a bolt's radiant streak is (0: none, the stock bolt).
var shot_trail := 0.0

func flush_plain_shots() -> void:
	# (LOW has its own meshes, without the glow round the bolts; sf148: the hull's bolt meshes.)
	var item := get_canvas_item()
	var shots: RefCounted = hull_now().shots
	for look in range(4): shot_batches[look].send(item, shots.mesh(look, Quality.low))

## (sf148) The ARMORY's supplies are drawn by the hull's looks (hulls/armory/*.gd).
func draw_armor_shield() -> void:
	hull_now().armory.shield.draw(self)

func draw_bomb_flash() -> void:
	hull_now().armory.bomb.draw(self)

func blast_material() -> ShaderMaterial:
	return BombLook.material()

## The fireball's colours from the hull's missiles (the hull's bomb look sets them).
func set_blast_paint(m: ShaderMaterial) -> void:
	hull_now().armory.bomb.paint_material(m)

func draw_blasts(n: CanvasItem) -> void:
	hull_now().armory.bomb.draw_fireball(n, self)

## (sf138) The next region, suggested when a world is cleared: its boss's statue, its name, where it
## is (planet, world, level), its boss, and FLY THERE (a button over the card).
func draw_next_card() -> void:
	var c := NEXT_CARD
	var w := int(next_suggest.world)
	var lv := int(next_suggest.level)
	Ui.panel(self, c, Color(0.035, 0.085, 0.125, 0.95), Color(Pal.MINT, 0.6), 14, 2)
	var box := Rect2(c.position + Vector2(18, 18), Vector2(190, c.size.y - 36))
	Ui.panel(self, box, Color(0.02, 0.05, 0.08, 0.9), Color(Ui.OUTLINE, 0.4), 12)
	var statue: Texture2D = NextRegion.statue(w)
	if statue != null:
		var k := minf((box.size.x - 14.0) / statue.get_width(), (box.size.y - 14.0) / statue.get_height())
		var sz := statue.get_size() * k
		draw_texture_rect(statue, Rect2(box.get_center() - sz * 0.5, sz), false)
	var tx := box.end.x + 20.0
	var head := "NEXT REGION" if String(next_suggest.kind) == "new" else "NEXT CHALLENGE"
	Ui.text(self, Vector2(tx, c.position.y + 34), head, 18, Pal.MINT, true)
	var title := NextRegion.world_name(w)
	var fs := 36
	while fs > 22 and Ui.width(title, fs, true) > c.end.x - tx - 18.0: fs -= 1
	Ui.text(self, Vector2(tx, c.position.y + 76), title, fs, Pal.TEXT, true)
	var where := "%s  ·  WORLD %02d" % [NextRegion.planet_name(w), w]
	Ui.text(self, Vector2(tx, c.position.y + 104), where, 18, Ui.SUB)
	var lcol: Color = [Ui.SUB, Color("c9d6e0"), Pal.GOLD][clampi(lv - 1, 0, 2)]
	Ui.text(self, Vector2(tx, c.position.y + 130), "BOSS: %s" % NextRegion.boss_name(w), 18, Ui.SUB)
	if lv > 1: Ui.right(self, c.end.x - 18, c.position.y + 34, "LEVEL %d  %s" % [lv, NextRegion.LEVEL_NAMES[lv - 1]], 16, lcol, true)

## (sf135) An ice bomb's freeze: the hull's ice look (hulls/armory/ice.gd).
const ICE_COL := Color(0.84, 0.95, 1.0)
func draw_ice() -> void:
	hull_now().armory.ice.draw(self)

func draw_shield_fx() -> void:
	for f in shield_fx:
		var k: float = f.t / SHIELD_ANIM
		if f.has("by"):
			# (sf148) The Deflector's forming and breaking: its look on the hull (sf151: f.by).
			hull_now().skill(f.by).draw_fx(self, f.kind, k)
			continue
		var col := Color(1.0, 0.88, 0.55)
		if f.kind == "form": ShotFx.shield_form(fx, player, 40.0, col, k)
		else: ShotFx.shield_break(fx, player, 40.0, col, k)

## The cue when a skill is picked: companions arrive, the rest a ring in the skill's colour.
func draw_pick_cue() -> void:
	if pick_cue.is_empty() or not Skills.SKILLS.has(pick_cue.id): return
	var k: float = pick_cue.t / PICK_CUE
	var e := 1.0 - pow(1.0 - k, 3.0)
	var col: Color = Skills.KIND_COLORS[Skills.SKILLS[pick_cue.id].kind]
	# (sf148) Each skill's own cue, its look on the hull (hulls/skills/*.gd).
	hull_now().skill(String(pick_cue.id)).draw_cue(self, k, e, col)

func draw_everything() -> void:
	var ts := Time.get_ticks_usec()
	# (sf102) The final boss's entrance dims the world under the monsters, the boss and the ship.
	if intro_t >= 0.0: FinalIntro.draw_dim(self, self, intro_t, intro_arrived, Quality.low)
	draw_storm_marks()
	if convoy != null and state == "playing": convoy.draw(self, enemies, elapsed)
	# (sf188) LASER WARS: the two ships, their aim lines and beams (laser_wars.gd).
	if duel and lw != null and state != "title": LaserWars.draw(self, lw, profile)
	if state != "title" and hull_hp > 0 and not duel:
		# Dash: amber afterimages left along the burst, fading (sf85: they linger a moment), and the
		# engine flares.
		draw_skill_layer("world")
		for g in ghosts:
			var ga: float = float(g.life) / GHOST_LIFE
			Art.player_ship(self, g.p, 26, profile.levels, Color(1, 0.7, 0.35, 0.32 * ga), elapsed, profile.ship, false, profile.equipment)
		if dash_time > 0.0:
			var tail: Vector2 = player + Vector2(-44, 0)
			if not Quality.low: fx.glow(tail, 26.0, Color(1.0, 0.7, 0.3, 0.5))
			fx.poly(PackedVector2Array([tail + Vector2(2, -6), tail + Vector2(-34, 0), tail + Vector2(2, 6)]), Color(1.0, 0.75, 0.35, 0.9))
			fx.poly(PackedVector2Array([tail + Vector2(2, -3), tail + Vector2(-20, 0), tail + Vector2(2, 3)]), Color(1.0, 0.97, 0.85))
		if invincible <= 0 or int(invincible * 12) % 2 == 0:
			var ship_tint := Color(1,1,1,0.3) if stealth>0 else Color.WHITE
			Art.player_ship(self, player, 26, profile.levels, ship_tint, elapsed, profile.ship, profile.is_ace(), profile.equipment)
			# (sf100) The hull's plates are in the atlas now; the utility shows a restrained effect.
			Art.utility_fx(self, player, profile.equipment, salvage_ping, dash_time > 0.0, profile.equipment.utility == "halo" and halo_timer <= 0.0, elapsed, ship_tint.a)
			draw_skill_layer("hull")
		if clones > 0:
			# Clones: translucent, flickering copies (their shots are dimmer too).
			var copies := firing_positions().slice(1)
			for c in range(copies.size()):
				var ca := 0.36 + 0.08 * sin(elapsed * 9.0 + c * 2.0)
				Art.player_ship(self, copies[c], 26, profile.levels, Color(0.55, 1, 0.9, ca), elapsed, profile.ship, false, profile.equipment)
				var scan: float = fposmod(elapsed * 1.7 + c * 0.5, 1.0)
				fx.line(copies[c] + Vector2(-38, -14 + 28 * scan), copies[c] + Vector2(34, -14 + 28 * scan), 1.0, Color(0.7, 1.0, 0.95, 0.35))
		if profile.equipment.utility == "halo" and halo_timer <= 0.0 and not shield_animating(true):
			# A ready halo circles the Seraph.
			draw_arc(player, 40.0 + sin(elapsed * 3.0) * 2.0, 0, TAU, 40, Color(1.0, 0.88, 0.55, 0.45), 2.0)
		draw_armor_shield()
		for m in muzzle_fx:
			hull_now().shots.draw_muzzle(fx, player + m.off, float(m.life) / MUZZLE_LIFE, m.dim)
		draw_shield_fx()
		draw_pick_cue()
		draw_fusion_cue()
		if invincible > 0:
			draw_arc(player, 36, 0, TAU, 32, Color(0.5, 0.9, 1, 0.35), 1.5)
		draw_companions()
	# (sf109, sf148) The laser: the hull's laser look.
	if beam_flash > 0: hull_now().armory.laser.draw(self)
	ts = FrameStats.section("player", ts)
	var h := hull_now()
	var own_bolts: bool = h.shots.custom
	# (sf151) [field, look] for the build's looks that draw over the player's shots.
	var over_shots: Array = h.shot_looks(build)
	for b in bullets:
		# (What a shot looks like is worked out once, from its flags, and kept: sf77.)
		var look: int = b.get("_look", -9)
		if look == -9:
			look = shot_look(b)
			b["_look"] = look
		if b.friendly:
			# (sf151) The skills' looks over a shot (a WILDFIRE bounce, a ricochet's bend, a seeker,
			# a REFLECTOR shot turned back): each where the shot carries its field.
			for os in over_shots:
				if b.has(os[0]): os[1].draw_shot(self, b)
			if look < 0:
				# (sf154: first, most shots are these; added straight to their batch.)
				# The plasma bolt: critical, overcharged or plain; sharper with Piercing Rounds,
				# a touch smaller for spread shots, a touch wider with damage upgrades.
				# (Worked out once a shot and kept, like its look.)
				var pl = b.get("_pl")
				if pl == null:
					var sx := 1.0
					var sy: float = float(b.get("wide", 1.0))
					if b.get("pierce", false):
						sx = 1.25
						sy *= 0.8
					if b.get("spread", false):
						sx *= 0.9
						sy *= 0.9
					pl = [2 if b.get("crit", false) else int(b.get("pw", 0)), sx, sy, SHOT_DIM if b.get("dim", false) else Color.WHITE]
					b["_pl"] = pl
				# (sf148) A hull with bolts of its own draws every one (hulls/shots.gd).
				if own_bolts:
					h.shots.draw_bolt(self, b, pl)
					continue
				var tint: Color = pl[3] * Art.prism_tint(b.p, elapsed) if prism_shots and pl[0] != 2 else pl[3]
				# (sf109) A bought hull's bolts are radiant: a glowing streak behind each one (sf154:
				# part of the bolt's mesh, shot_fx.gd bolt_mesh).
				var bd: Vector2 = (b.v as Vector2).normalized()
				if bd == Vector2.ZERO: bd = Vector2.RIGHT
				shot_batches[pl[0]].put(b.p, bd, pl[1], pl[2], tint)
				continue
			if look == 0:
				# (sf148) A missile: the hull's own (armory look); a seeker's is its skill's (above).
				if not b.get("seeker", false): h.armory.missile.draw(fx, b, elapsed)
			elif look == 1:
				# The Needle gun: a slim amber plasma dart (a gold one on a crit).
				var nsx := 1.15 if b.get("pierce", false) else 1.0
				add_plain_shot(b.p, b.v, 2 if b.get("crit", false) else 3, nsx, float(b.get("wide", 1.0)) * (0.8 if b.get("crit", false) else 1.0), SHOT_DIM if b.get("dim", false) else Color.WHITE)
			elif look == 2:
				var fa: float = 0.72 if b.get("dim", false) else 1.0
				fx.disc(b.p, 9.0, Color(0.67, 1.0, 0.47, 0.2 * fa))
				fx.line(b.p - Vector2(14, 0), b.p, 6, Color(0.67, 1.0, 0.47, 0.35 * fa))
				fx.disc(b.p, 5.0, Color(C_DFFFB0, fa))
			elif look == 3:
				var fa: float = 0.72 if b.get("dim", false) else 1.0
				fx.disc(b.p, 8.0, Color(0.75, 0.47, 1.0, 0.25 * fa))
				fx.disc(b.p, 4.0, Color(C_EFDCFF, fa))
			elif look == 5:
				pass  # (sf92) REFLECTOR: a monster's shot turned back: its skill's look (above).
			elif look == 6:
				MantaArt.bolt(fx, b.p, b.v, b.get("dim", false))
			elif look == 7:
				CompanionArt.bolt(fx, b.p, b.v, String(b.pet), b.get("dim", false))
			elif look == 8:
				# (sf130) A lamp wisp's fire orb, shot back: gold.
				PyreArt.orb(fx, b.p, float(b.get("age", 0.0)), true)
			elif look == 4:
				var fa: float = 0.72 if b.get("dim", false) else 1.0
				var dir: Vector2 = b.v.normalized()
				fx.line(b.p - dir * 24.0, b.p, 7, Color(1.0, 0.88, 0.55, 0.28 * fa))
				fx.line(b.p - dir * 20.0, b.p + dir * 4.0, 2.5, Color(C_FFF2C4, fa))
		elif look == 0:
			if not b.get("dead", false):
				BossArt.bug(fx, b.p, b.v, b.age, b.seed)
		elif look == 1:
			SilkArt.tornado(fx, b.p, b.age, b.seed)
		elif look == 2:
			if not b.get("dead", false): World2Art.puffer(fx, b.p, b.v, b.age, b.extra / 10.0, b.pops and b.age > PUFFER_POP - 0.45)
		elif look == 3:
			BossArt.thorn(fx, b.p, b.v, elapsed)
		elif look == 4:
			World2Art.spine(fx, b.p, b.v)
		elif look == 5:
			draw_shard(b)
		elif look == 6:
			MoonArt.crystal(fx, b.p, b.v, b.age)
		elif look == 7:
			FoundryArt.bolt(fx, b.p, b.v)
		elif look == 8:
			FoundryArt.slug(fx, b.p, b.v)
		elif look == 9:
			FoundryArt.debris(fx, b.p, b.v, b.age, b.twist)
		elif look == 10:
			if not b.get("dead", false): SilkArt.spore(fx, b.p, b.age)
		elif look == 11:
			SilkArt.webnet(fx, b.p, b.age, b.extra + 18.0, b.twist)
		elif look == 12:
			SilkArt.web(fx, b.p, b.age)
		elif look == 13:
			SilkArt.glim(fx, b.p, b.v, b.age)
		elif look == -2 and false:
			SilkArt.shard(fx, b.p, b.v, b.age)
		elif look == 14:
			MirrorArt.lightbolt(fx, b.p, b.v, b.age)
		elif look == 15:
			MirrorArt.dart(self, b.p, b.v, b.age)
		elif look == 16:
			MirrorRig.Loadout.draw_bolt(fx, b)
		elif look == 17:
			CragArt.lava(fx, b.p, b.age)
		elif look == 18:
			CragArt.fireball(fx, b.p, b.v, b.age)
		elif look == 19:
			SteppeArt.frostbit(self, b.p, b.v, b.age)
		elif look == 20:
			SteppeArt.hail(self, b.p, b.age)
		elif look == 21:
			FrontArt.tracer(fx, b.p, b.v)
		elif look == 22:
			FrontArt.flak_shell(fx, b.p, b.age, b.fuse)
		elif look == 23:
			FrontArt.shrapnel(fx, b.p, b.v)
		elif look == 24:
			EmberArt.feather(fx, b.p, b.v, b.age)
		elif look == 25:
			EmberArt.cinder(fx, b.p, b.age)
		elif look == 26:
			TrenchArt.bioorb(fx, b.p, b.age)
		elif look == 27:
			TrenchArt.bubble(fx, b.p, b.age)
		elif look == 28:
			if not b.get("dead", false): FrostArt.snowball(self, b.p, b.v, b.age, b.get("scale", 1.0))
		elif look == 29:
			FrostArt.snowfrag(fx, b.p, b.age)
		elif look == 30:
			FrostArt.icicle(fx, b.p, b.v)
		elif look == 31:
			FrostArt.iceshard(fx, b.p, b.v, b.age, 1.6 if b.get("big", false) else 1.0)
		elif look == 32:
			if not b.get("dead", false): CragArt.rock(self, b.p, b.age, b.get("scale", 1.0))
		elif look == 33:
			CragArt.frag(self, b.p, b.age)
		elif look == 34:
			FoundryArt.drill(self, b.p, b.v, b.age)
		elif look == 35:
			OrreryRig.draw_shot(self, b.p, b.v, b.age, float(b.spin))
		elif look == 36:
			MoonArt.scale_shot(fx, b.p, b.v, b.age)
		elif look == 37:
			# A mote of the Veilwing's poison: a sickly green glow round a dark heart.
			var pulse := 0.85 + 0.15 * sin(float(b.age) * 7.0 + float(b.seed))
			fx.glow(b.p, 20.0 * pulse, Color(0.5, 1.0, 0.3, 0.45))
			fx.disc(b.p, 8.0, Color(0.55, 0.95, 0.35, 0.9))
			fx.disc(b.p, 4.0, Color(0.12, 0.25, 0.08))
		elif look == 39:
			GardenArt.petal(fx, b.p, b.age, float(b.spin))
		elif look == 40:
			GardenArt.seed(fx, b.p, b.age)
		elif look == 41:
			GardenArt.pollen(fx, b.p, b.age)
		elif look == 42:
			if not b.get("dead", false): GardenArt.thornpod(fx, b.p, b.age)
		elif look == 43:
			if b.get("ghost", false): ShoalsArt.ghostball(fx, b.p, b.v, b.p.y * 0.03)
			else: ShoalsArt.cannonball(fx, b.p, b.v, 8.0 if b.get("small", false) else 15.0)
		elif look == 44:
			ShoalsArt.chainshot(fx, b.p, float(b.age))
		elif look == 45:
			ShoalsArt.snapbubble(fx, b.p, b.v, float(b.age))
		elif look == 46:
			ShoalsArt.rivet(fx, b.p, b.v)
		elif look == 47:
			ShoalsArt.shell(fx, b.p, b.v)
		elif look == 48:
			FenArt.needle(fx, b.p, b.v)
		elif look == 49:
			FenArt.note(fx, b.p, b.v, float(b.age))
		elif look == 50:
			FenArt.shard(fx, b.p, b.v, float(b.age), false)
		elif look == 51:
			FenArt.shard(fx, b.p, b.v, float(b.age), true)
		elif look == 52:
			YardArt.spark(fx, b.p, b.v, float(b.age))
		elif look == 53:
			YardArt.ballspark(fx, b.p, float(b.age))
		elif look == 54:
			YardArt.nut(fx, b.p, float(b.age))
		elif look == 55:
			RimeArt.needle(fx, b.p, b.v)
		elif look == 56:
			RimeArt.pine(fx, b.p, b.v)
		elif look == 57:
			RimeArt.chunk(fx, b.p, float(b.age))
		elif look == 58:
			PyreArt.dart(fx, b.p, b.v)
		elif look == 59:
			PyreArt.orb(fx, b.p, float(b.age), false)
		elif look == 60:
			PyreArt.glob(fx, b.p, float(b.age))
		elif look == 38:
			# A hot bolt from a boss's weak point, flying straight down its line.
			fx.glow(b.p, 18.0, Color(1.0, 0.55, 0.35, 0.5))
			fx.line(b.p, b.p + Vector2(26, 0), 5.0, Color(1.0, 0.65, 0.45, 0.6))
			fx.disc(b.p, 5.5, Color(1.0, 0.93, 0.82))
		else:
			draw_planet_shot(b.p, b.v)
	# (Plain player shots first, so every monster shot draws over them.)
	flush_plain_shots()
	draw_bomb_flash()
	draw_ice()
	fx.flush(self)
	ts = FrameStats.section("bullets", ts)
	# (sf85) Skill marks on monsters (burning embers, frost) and the shots' impacts.
	for e in enemies:
		if not is_instance_valid(e) or e.kind == "power": continue
		if e.elite: draw_elite_mark(e)
		# (sf148) Burning and chilled: the skills' marks, their looks on the hull (sf151: hull.gd marks).
		for m in h.marks():
			if e.get(m[0]) > 0.0: m[1].draw_on(self, e)
	for imp in impacts:
		ShotFx.impact(fx, imp)
	draw_fusion_rings()
	fx.flush(self)
	draw_sparks()
	ts = FrameStats.section("sparks", ts)
	for lane in core_lanes:
		draw_core_lane(lane)
	draw_core_beam()
	draw_prism()
	for col in columns:
		draw_column(col)
	for cloud in inks:
		World2Art.ink(self, cloud)
	ts = FrameStats.section("hazards", ts)
	# XP gems and shards, batched.
	for g in gems:
		SkillArt.gem(fx, g.p, g.age, int(g.value) > 1)
	for shard in shards:
		var p: Vector2 = shard.p.round()
		var width := 6.0 + absf(sin(shard.age*2.5))*4.0
		fx.poly(PackedVector2Array([p+Vector2(0,-13),p+Vector2(width,0),p+Vector2(0,13),p+Vector2(-width,0)]),Color("866039"))
		fx.poly(PackedVector2Array([p+Vector2(0,-10),p+Vector2(width-2,0),p+Vector2(0,9)]),Color("dbb578"))
		fx.line(p+Vector2(0,-8),p+Vector2(0,6),2,Color("f3dca0"))
	fx.flush(self)
	ts = FrameStats.section("pickups", ts)
	for arc in arcs:
		draw_arc_bolt(arc)
	fx.flush(self)
	# The HUD bars are on their own layer, redrawn only when what they show changes (sf77).
	# (sf188) A duel has its own top bar instead: each ship's plates and the clock.
	hud_seen = not duel
	if duel and lw != null and state == "playing": LaserWars.draw_hud(self, lw, duel_rating, hud_inset, 84.0 if mobile_mode else 0.0)
	var sig := hud_signature()
	if sig != hud_sig:
		hud_sig = sig
		hud_layer.queue_redraw()
	ts = FrameStats.section("hud", ts)
	if state == "playing":
		# AUTO graphics has just switched to LOW: a quiet note for a moment.
		if auto_note > 0.0: label_at(Vector2(880, 652), "GRAPHICS: AUTO → LOW", 14, Color(0.56, 0.9, 0.85, minf(1.0, auto_note)))
		if autopilot_on:
			var mode := "AUTOPILOT" + (("  /  BOSS FIGHTS" if autopilot_bosses else "  /  ALL WORLDS") + "  /  WORLD %d OF %d" % [world, WORLDS] if autopilot_tour else "")
			label_at(Vector2(32, 112), mode + ("" if mobile_mode else "  /  T to take over"), 13, Color("ffdb91"))
		if not profile.save_error.is_empty():
			label_at(Vector2(32, 644), profile.save_error, 14, Color("ffc481"))
	if is_instance_valid(boss) and state == "playing":
		# The only banners in a fight: the super attack's warning, then its name while it runs.
		# Every other attack is read from the boss's pose and its marked area.
		if boss.super_pending():
			callout(150, "SUPER ATTACK INCOMING", 21, Color(1.0, 0.6, 0.35))
		elif boss.super_active:
			if boss.species == "snowman":
				var shelter = boss.snowman.cover
				var cue := "FOLLOW THE ICE" if shelter.blasting() else "TAKE COVER"
				if shelter.broken(): cue = "ICE BREAKING"
				callout(150, "WHITEOUT  /  " + cue, 19, Color("a5f4ef"))
			elif boss.species == "kilnray":
				var cue := "DRAW A GLASS TRAIL"
				match boss.kilnray.wake.state:
					"sight": cue = "LURE IT THROUGH THE GLASS"
					"lock", "ram": cue = "JAW LOCKED  ·  DODGE"
					"return": cue = "IT'S TURNING BACK"
					"reclaim": cue = "RECLAIMING GLASS"
				callout(150, "GLASSWAKE  /  " + cue, 19, Color("a5ecdc"))
			else:
				var pulse := 0.6 + 0.4 * sin(elapsed * 10.0)
				callout(150, boss.super_name, 21, Color(1.0, 0.45 + 0.3 * pulse, 0.35))
		elif boss.species == "kilnray" and boss.kilnray.phase == "fractured":
			callout(150, "CROWN SHATTERED  /  FURNACE ×2", 19, Color("ffda83"))
		elif boss.species == "kilnray" and boss.kilnray.phase == "reforged":
			var gain: int = boss.kilnray.wake.restored_hp
			callout(150, "CROWN REFORGED  /  +%d HP" % gain if gain>0 else "CROWN REFORGED",19,Color("ffca89"))
		elif boss.species == "snowman" and boss.snowman.phase == "staggered":
			callout(150, "STAGGERED  /  CORE ×2", 19, Color("ffda83"))
		# (Its health bar is in the top bar's centre since sf90: draw_live_hud.)
	if state == "transition" and not paused:
		draw_results()
		return
	if convoy != null and state == "playing" and elapsed < 5.5:
		callout(145, "Aim and dash through a drone when its mint ring appears.", 20, Convoy.MINT)
	elif convoy != null and state == "playing" and elapsed >= Convoy.PINCER_AT - 1.35 and elapsed < Convoy.PINCER_AT + 1.0:
		callout(145, "TWO LANES   /   HIGH THEN LOW", 20, Convoy.AMBER)
	elif elapsed < 8 and state == "playing" and not mobile_mode and not duel:
		label_at(Vector2(65, 625), "Stay mobile. Hold SPACE to fire. You can fly anywhere on screen.", 16, Color("8ab4c4"))
	if paused and state == "playing" and armory_open:
		draw_flight_armory()
		return
	if paused and state == "playing" and pause_settings:
		draw_pause_settings()
		return
	if mobile_mode and paused and state == "playing":
		# Touch pause keeps the battlefield readable so the player can plan the resume.
		draw_rect(Rect2(0, 79, 1280, 584), Color(0.015, 0.035, 0.07, 0.5))
		# (sf163, Jim: "Remove the circled part") No flight card (world, score, hull, shards) on the
		# touch pause: the ARMORY row at the top, the title, the buttons, then the skills.
		# (sf110) The ARMORY row (game.gd pause_shop): bought straight into this flight.
		if not duel: Ui.text(self, Vector2(332, 122), "ARMORY  ·  BUY INTO THIS FLIGHT", 15, Ui.SUB, true)
		Ui.centered(self, 640, 262, "DUEL PAUSED" if duel else "FLIGHT PAUSED", 40, Pal.TEXT, true)
		# (sf162) The quit warning takes the hint's place.
		if quit_armed > 0.0: Ui.centered(self, 640, 302, "The duel ends (no time on the board)." if duel else "Your shards are kept. The run ends.", 20, Color("ffb89e"))
		else: Ui.centered(self, 640, 302, "Touch the screen to keep flying", 22, Pal.MINT)
		if skills_enabled: draw_pause_skills(Rect2(330, 426, 620, 220), 3)
		return
	if state != "playing" or paused:
		draw_rect(Rect2(0, 79, 1280, 584), Color(0.015, 0.035, 0.07, 0.89))
		var title: String = WORLD_NAMES[world-1]
		var subtitle := "A small ship. A silent frontier. One way through." if world == 1 else "Beneath the ice, something is swelling. Dive."
		if paused:
			title = "DUEL PAUSED" if duel else "FLIGHT PAUSED"
			subtitle = "Tap RESUME when you are ready." if mobile_mode else ("Press P or ESC to resume." if duel else "Press P or ESC to resume.   SAVE & EXIT keeps this sector for later.")
		elif state == "won":
			title = "ALL FIVE SECTORS CLEAR"
			subtitle = ("The hive has fallen.   Score: %d" if world == 1 else "The Bloatmaw has burst.   Score: %d") % score
		elif state == "lost":
			title = "SIGNAL LOST"
			subtitle = "Watch for muzzle flashes and marked tentacle paths. Keep moving." if world == 1 else "Only its glowing horn can be hurt. Dodge the charge."
		label_at(Vector2(145, 205), "STAR BARRAGE    /    PROTOTYPE 01", 16, Color("8ee6d8"))
		if world == 3 and state != "transition" and not paused:
			subtitle = "The Orrery has stopped turning. Score: %d" % score if state == "won" else "Cross the shattered moon. Shoot the Orrery's eye; leave the red line first."
		if world == 5 and state != "transition" and not paused:
			if state == "won": subtitle = "The Veilwing has fallen. Score: %d" % score
			elif state == "lost": subtitle = "Shoot the core, keep moving off its line, and leave the red lane before the web or the dive."
			else: subtitle = "Something hangs in the silk, and something older watches from the dark."
		if world == 6 and state != "transition" and not paused:
			if state == "won": subtitle = "The Mirror Swarm is scattered for good. Score: %d" % score
			elif state == "lost": subtitle = "Shoot the crystal in its forehead, but not from one spot. Fly through the wall's gap; leave the red marks."
			else: subtitle = "A field of broken mirrors, and a girl of glass smiling at you from all of them."
		if world == 7 and state != "transition" and not paused:
			if state == "won": subtitle = "The Golem crumbles to rubble. Score: %d" % score
			elif state == "lost": subtitle = "Leave the mark before the rock lands, dodge the boulder, and keep hitting its heart."
			else: subtitle = "A burning crag, and the rocks here are not all dead."
		if world == 18 and state != "transition" and not paused:
			if state == "won": subtitle = "The Pyre Djinn sinks back into its lamp, and the glass cools. Score: %d" % score
			elif state == "lost": subtitle = "Shoot its fire orbs to send them home; leave the burning bands and the geysers."
			else: subtitle = "The Glass Sea on Pyrrha, where an old lamp still burns."
		if world == 17 and state != "transition" and not paused:
			if state == "won": subtitle = "The Glacial Strix's heart goes dark, and the forest sleeps. Score: %d" % score
			elif state == "lost": subtitle = "Hide behind the ice walls when it stares; leave the dive's path and the icicles' columns."
			else: subtitle = "The Rime Forest on Boreas, where something watches from the pines."
		if world == 16 and state != "transition" and not paused:
			if state == "won": subtitle = "The last kiln goes dark. The Glassworks are quiet. Score: %d" % score
			elif state == "lost": subtitle = "Draw a glass hook. Bait the ram through its cooled turquoise edge."
			else: subtitle = "Deep in Ferrum’s Glassworks, something feeds the last furnace."
		if world == 15 and state != "transition" and not paused:
			if state == "won": subtitle = "The Cantor's song breaks off, and the fen falls quiet. Score: %d" % score
			elif state == "lost": subtitle = "Leave the tongue's lane and the landing ground; in its duet, ride the quiet mint lines."
			else: subtitle = "The Singing Fen on Prismara, where the marsh sings back."
		if world == 14 and state != "transition" and not paused:
			if state == "won": subtitle = "Keelsaw slips beneath the broken hulks. Score: %d" % score
			elif state == "lost": subtitle = "Dodge across the saw's charge lane. Fire into the amber gills when it passes."
			else: subtitle = "The Wreck Shoals on Thalassa, where a giant sawfish hunts among the wrecks."
		if world == 13 and state != "transition" and not paused:
			if state == "won": subtitle = "The Thornmantis folds its scythes and falls among the orchids. Score: %d" % score
			elif state == "lost": subtitle = "Leave the red lane and the mark, get out from under its pounce, and shoot the gem in its chest."
			else: subtitle = "The Thorn Garden on Khepri, where one of the orchids is watching you."
		if world == 12 and state != "transition" and not paused:
			if state == "won": subtitle = "Rimetusk sinks into the snow and is still. Score: %d" % score
			elif state == "lost": subtitle = "Leave the red band and cone, fly above the spikes, pull away from its trunk, and shoot its crystal."
			else: subtitle = "The White Steppe on Boreas, where the last of the great herd still walks."
		if world == 11 and state != "transition" and not paused:
			if state == "won": subtitle = "The Colossus topples into the mud. Score: %d" % score
			elif state == "lost": subtitle = "Leave the red line and the marks, fly above the shock wave, break its knees and shoot its core."
			else: subtitle = "The battlefields of Ferrum, where a war machine still walks."
		if world == 10 and state != "transition" and not paused:
			if state == "won": subtitle = "The Phoenix falls as a shower of embers. Score: %d" % score
			elif state == "lost": subtitle = "Leave the red arc and cone, stand in the gaps, and shoot its heart when its wings spread."
			else: subtitle = "The burning sky over Pyrrha, where the firebird nests."
		if world == 9 and state != "transition" and not paused:
			if state == "won": subtitle = "The Leviathan sinks into the dark. Score: %d" % score
			elif state == "lost": subtitle = "Leave the red path before it swims it, break its plates, and shoot the flesh beneath."
			else: subtitle = "The deepest trench on Thalassa, and something vast is circling in it."
		if world == 8 and state != "transition" and not paused:
			if state == "won": subtitle = "Grimfrost melts into slush. Score: %d" % score
			elif state == "lost": subtitle = "Leave the marks and the red cone, find the icicles' gap, and hit its core when the lids open."
			else: subtitle = "A frozen waste under the aurora, and a snowman that is not smiling for you."
		if world == 4 and state != "transition" and not paused:
			if state == "won": subtitle = "The Harvester is scrap. Score: %d" % score
			elif state == "lost": subtitle = "Get off the claw's mark, clear the red column, and hit the core while the claw is stuck."
			else: subtitle = "A dead foundry, and something is coming down to harvest it."
		if state == "lost" and not defeated_by.is_empty():
			subtitle = "Boss encounter  ·  " + defeated_by_title.capitalize()
		if daily and state in ["won", "lost"] and not paused:
			title = "DAILY RUN CLEAR" if state == "won" else "DAILY RUN LOST"
			if state == "won":
				subtitle = ("+%d shards for today   /   STREAK %d   /   " % [daily_reward, profile.daily_streak] if daily_reward > 0 else "Already paid today   /   ") + ("NEW BEST %d" if daily_new_best else "Score %d") % score
			else:
				subtitle = "Fly it again as often as you like (a retry starts afresh): today's shards come with the first clear."
		if boss_rush and state in ["won", "lost"] and not paused:
			title = "BOSS RUSH  ·  %s" % BossRush.clock(rush_time) if state == "won" else "BOSS RUSH LOST"
			if state == "won":
				subtitle = ("NEW BEST   /   " if rush_new_best else "Best this week %s   /   " % BossRush.clock(rush_best_time())) + "PRACTICE BOARD #%d OF %d" % [rush_rank, BossRush.RIVALS + 1] + ("   /   +%d shards" % rush_reward if rush_reward > 0 else "")
			else:
				subtitle = "No time this run. Fly it again as often as you like: the week's shards come with the first kill."
		if duel and state in ["won", "lost"] and not paused:
			# (sf188, sf189, sf190) LASER WARS: the rounds, the rating won or lost, the tier and the
			# place on the ladder; under it (duel_line2) the shards, streak, promotion and new beam.
			var delta := int(duel_result.get("delta", 0))
			var rating := int(duel_result.get("new", duel_rating))
			var foe_name := String(lw.foe.name) if lw != null else "the rival"
			var rounds := "%d–%d" % [int(lw.rounds_me), int(lw.rounds_cpu)] if lw != null else ""
			title = ("VICTORY" if state == "won" else "SHOT DOWN") + ("  ·  %+d" % delta if delta != 0 else "")
			var place := "RATING %d  ·  %s   /   LADDER #%d OF %d" % [rating, LaserWars.tier(rating)[1], int(duel_result.get("rank", 0)), LaserWars.PILOTS.size() + 1]
			if state == "won": subtitle = "You beat %s (%d) %s.   " % [foe_name, int(lw.foe.rating), rounds] + place
			else: subtitle = "%s (%d) won %s.   " % [foe_name, int(lw.foe.rating), rounds] + place
		if tower and state == "lost" and not paused:
			title = "THE TOWER STANDS"
			# (sf181) The climb is saved: what this climb cleared, and where CONTINUE goes on from.
			var climbed := tower_floor - tower_start_floor
			subtitle = "This climb cleared %d floor%s (best: floor %d).   Score: %d" % [climbed, "" if climbed == 1 else "s", profile.tower_best, score]
			if tower_refight: subtitle = "Floor %d held.   The tower climbs on from floor %d.   Score: %d" % [tower_floor, profile.tower_best + 1, score]
			# (sf104) The rematch: the same boss on the same floor, with the build you had then.
			if can_rematch(): subtitle += "   /   REMATCH: %s again, with fresh skill picks." % boss_name()
		if tower and tower_refight and state == "won" and not paused:
			title = "FLOOR %d CLEARED AGAIN" % tower_floor
			subtitle = "%s down again   /   +%d shards (half pay on a re-fight)   /   Score: %d" % [Evolution.FINAL_NAMES[world - 1], run_credits, score]
		if state == "won" and autopilot_tour and not paused:
			if world < WORLDS:
				title = "WORLD %d CLEAR" % world
				subtitle = "Score: %d   /   Autopilot flies on to WORLD %d: %s in %ds" % [score, world+1, WORLD_NAMES[world], ceili(autopilot.next_world_in())]
			else:
				title = "ALL TWELVE WORLDS CLEAR"
				subtitle = "Every boss is down, from the Warden to Rimetusk. Score: %d" % score
		if convoy != null and not paused:
			if state == "won":
				title = "PIP FOUND HER MOM"
				Convoy.Whale.draw(self, Vector2(1032, 419), 0.6, true, 0, 2.15, true)
				Convoy.Whale.draw(self, Vector2(850, 421), 0.6, false, 0, 1.28, true)
				subtitle = "Pip kept %d of 5 hearts   /   %d rescue %s   /   +%d shards" % [convoy.hearts, convoy.rescues, "dash" if convoy.rescues == 1 else "dashes", run_credits]
			elif state == "lost":
				title = "PIP LOST CONTACT" if convoy.hearts <= 0 else "ESCORT SHOT DOWN"
				subtitle = "Dash through marked drones. Block turret shells before they reach Pip." if convoy.hearts <= 0 else "Shoot the turret creature before its barrels flash."
		label_at(Vector2(140, 281), title, 49)
		label_at(Vector2(145, 326), subtitle, 20, Color("96b2c2"))
		if duel and state in ["won", "lost"] and not paused and duel_line2() != "":
			label_at(Vector2(145, 470 if mobile_mode else 492), duel_line2(), 20, Color("ffd36b"))
		# (sf133) The end screen's ad bonus, once taken (where its button was).
		if state == "won" and ad_bonus > 0 and not paused:
			Ui.badge(self, ad_end_rect().position + Vector2(0, 12), "AD BONUS  +%s SHARDS" % grouped(ad_bonus), Pal.GOLD, 17, "shard")
		if next_shown(): draw_next_card()
		if paused and quit_armed > 0.0:
			label_at(Vector2(145, 600), "Quit this duel? It ends with no time on the board." if duel else "Quit this region? The run ends; your shards are kept.", 18, Color("ffb89e"))
		if paused and not duel:
			draw_flight_card(Vector2(145, 352))
			Ui.text(self, Vector2(782, 358), "ARMORY  ·  BUY INTO THIS FLIGHT", 15, Ui.SUB, true)
			if skills_enabled: draw_pause_skills(Rect2(780, 100, 410, 236), 2)
		if bare_end():
			# (sf141) The daily run's end screen: nothing but its buttons (and on a keyboard, their keys).
			if not mobile_mode and next_shown():
				# (sf145) The card takes the place under the title; the keys go top right.
				label_at(END_AGAIN.position + Vector2(0, 30), "ENTER  /  " + again_label(), 21, Color("8ee6d8"))
				label_at(END_HANGAR.position + Vector2(0, 30), "H  /  HANGAR", 21, Color("8ee6d8"))
			elif not mobile_mode:
				label_at(Vector2(145, 414), "ENTER  /  " + again_label(), 25, Color("8ee6d8"))
				label_at(Vector2(145, 450), "H  /  HANGAR", 21, Color("8ee6d8"))
		elif state in ["title", "won", "lost"] and not paused and not mobile_mode:
			# World select: both worlds are open from the start (touch uses the WORLD button).
			var pick := "WORLD %d  /  %s  /  BOSS: %s" % [world, WORLD_NAMES[world-1], boss_name()]
			label_at(Vector2(145, 360), "<  " + pick + "  >", 18, Color("ffdb91"))
			label_at(Vector2(145, 378), "LEFT / RIGHT  switch world     M  STAR MAP (planets and regions)     N  SOUND: %s     G  GRAPHICS: %s     F3  FRAME STATS: %s" % [audio.mode_name(), graphics_label(), "ON" if show_frame_stats else "OFF"], 14, Color("88a5b6"))
		if bare_end(): pass
		elif mobile_mode and not paused and state != "transition":
			label_at(Vector2(145, 485), "Move with the thumb pad. Your ship fires automatically.", 22)
			label_at(Vector2(145, 525), "Tap the pause button (top right) to pause.", 20, Color("96b2c2"))
			label_at(Vector2(145, 575), "%d SHARDS AVAILABLE FOR UPGRADES" % profile.credits, 22, Color("8ee6d8"))
		elif not paused and state != "transition":
			label_at(Vector2(145, 414), "ENTER  /  " + ("LAUNCH" if state == "title" else (("REMATCH FLOOR %d" % tower_floor) if can_rematch() else ("TOWER AGAIN" if tower else "FLY AGAIN"))), 25, Color("8ee6d8"))
			label_at(Vector2(145, 445), "Move: WASD / arrows     Fire: hold SPACE / Z", 17)
			label_at(Vector2(145, 477), "X: homing missile. C: laser. B: blast bomb. I: ice bomb. Cross capsules restore hull.", 17, Color("96b2c2"))
			var guide := "Five sectors. Each Warden grows another tentacle. Aim for the eye." if world == 1 else "Five sectors. The Bloatmaw gains a power each sector. Shoot its glowing horn."
			if world == 3: guide = "Five sectors. Shoot the Orrery's eye. Leave the red line when its rings line up."
			if world == 4: guide = "Five sectors. Shoot the core in the Harvester's claw. Dodge its grab and drill slam."
			if world == 5: guide = "Five sectors. Shoot the Chrysalis's core. Sector 5 belongs to the Veilwing."
			if world == 6: guide = "Five sectors. Shoot the crystal in the Mirror Swarm's forehead."
			if world == 7: guide = "Five sectors. Shoot the Golem's heart. Dodge its rocks and its bouncing boulder."
			if world == 8: guide = "Five sectors. Shoot Grimfrost's frost core."
			if world == 9: guide = "Five sectors. Shoot the glowing flesh along the Leviathan's spine."
			if world == 10: guide = "Five sectors. Shoot the Phoenix's heart."
			if world == 11: guide = "Five sectors. Shoot the Colossus's core; break a knee to bring it down."
			if world == 12: guide = "Five sectors. Shoot the frost crystal on Rimetusk's forehead."
			if world == 13: guide = "Five sectors. Shoot the gem in the Thornmantis's chest."
			if world == 14: guide = "Five sectors. Shoot Keelsaw's amber gills."
			if world == 15: guide = "Five sectors. Shoot the Cantor's glowing eye."
			if world == 16: guide = "Five sectors. Aim for the Kilnray’s copper furnace."
			if world == 17: guide = "Five sectors. Shoot the crystal heart in the Glacial Strix's breast."
			if world == 18: guide = "Five sectors. Shoot the Pyre Djinn's ruby heart, and its fire orbs back at it."
			label_at(Vector2(145, 508),guide,17,Color("96b2c2"))
			label_at(Vector2(145, 559), "H  /  HANGAR & UPGRADES     %d SHARDS AVAILABLE" % profile.credits, 21, Color("8ee6d8"))
			label_at(Vector2(760, 559), ("B  /  NEW TOWER   (best: floor %d)" if can_rematch() else "B  /  BOSS TOWER   (best: floor %d)") % profile.tower_best, 21, Color("ffb070"))
			label_at(Vector2(145, 630), "T  /  AUTOPILOT: %s  (T cycles off / this world / all worlds / boss fights only)" % autopilot_mode(), 17, Color("ffdb91") if autopilot_on else Color("96b2c2"))
			if state in ["won", "lost"]:
				label_at(Vector2(145, 595), "+%d shards collected this flight. Collected shards are kept after defeat." % run_credits, 17, Color("96b2c2"))
		# On touch screens the ship sits below the buttons instead of over them.
		Art.player_ship(self, Vector2(990, 585) if mobile_mode else Vector2(1030, 437), 52, profile.levels, Color.WHITE, elapsed, profile.ship, profile.is_ace(), profile.equipment)


## (sf190) LASER WARS end screen's second line: the shards a win paid (and why), the streak and a
## promotion.
func duel_line2() -> String:
	var parts: Array = []
	var won_shards := int(duel_result.get("shards", 0))
	if won_shards > 0:
		var why := ""
		if bool(duel_result.get("flawless", false)): why = "  (FLAWLESS)"
		parts.append("+%d SHARDS%s" % [won_shards, why])
	var streak := int(duel_result.get("streak", 0))
	if streak >= 2: parts.append("%d WINS IN A ROW" % streak)
	if String(duel_result.get("promoted", "")) != "": parts.append("PROMOTED TO %s" % String(duel_result.promoted))
	return "   /   ".join(parts)

## --- graphics quality and frame stats ----------------------------------------------------------
## Which moment of play this frame belongs to (for the frame stats).
func frame_context() -> String:
	if is_instance_valid(boss):
		if boss.super_active: return "super"
		if not boss.boss_arrived(): return "entrance"
		return "boss"
	return "waves"

## --- GRAPHICS: AUTO / HIGH / LOW (sf67) -----------------------------------------------------------
## AUTO (the default) sets the graphics for the device it runs on:
##   - A first guess from its graphics chip and memory (device_guess): computers and recent
##     flagship phones start on HIGH, everything else on LOW.
##   - Then it watches: if frames run slow on HIGH for a few seconds in flight (the median of the
##     last AUTO_WINDOW frames above AUTO_SLOW_MS, i.e. under 50 fps), or (sf144) the flight keeps
##     stuttering (a fifth of them at AUTO_STUTTER_MS or more: missed screen refreshes, as in a busy
##     swarm, even when most frames are on time), it switches to LOW for good
##     on this device and says so for a moment in the bottom bar. It never switches back up on its
##     own; choosing AUTO again (the GFX button, G) gives HIGH another try.
## HIGH and LOW are fixed choices.
const AUTO_SLOW_MS := 20.0
const AUTO_STUTTER_MS := 25.0
const AUTO_STUTTER_SHARE := 0.2
const AUTO_WINDOW := 150

## Is the graphics setting LOW right now?
func graphics_low() -> bool:
	match profile.graphics:
		"high": return false
		"low": return true
	return profile.auto_low == 1

## "AUTO (HIGH)", "HIGH", "LOW"...
func graphics_label() -> String:
	return ("AUTO (%s)" % Quality.label()) if profile.graphics == "auto" else Quality.label()

## The GFX button (G on a keyboard): AUTO → HIGH → LOW → AUTO (saved with the pilot).
func cycle_graphics() -> void:
	profile.graphics = {"auto": "high", "high": "low", "low": "auto"}[profile.graphics]
	if profile.graphics == "auto":
		profile.auto_low = 1 if device_guess(mobile_mode, RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", 0))) else 0
	set_quality(graphics_low())
	profile.save_profile()
	queue_redraw()

## In flight, every frame: on AUTO and HIGH, drops to LOW if frames have been running slow.
func check_auto_graphics() -> void:
	if profile.graphics != "auto" or Quality.low: return
	auto_frames += 1
	if auto_frames < AUTO_WINDOW or auto_frames % 30 != 0: return
	var n := frame_stats.recent.size()
	if n < AUTO_WINDOW: return
	var last := frame_stats.recent.slice(n - AUTO_WINDOW)
	last.sort()
	if last[AUTO_WINDOW / 2] <= AUTO_SLOW_MS and last[int(AUTO_WINDOW * (1.0 - AUTO_STUTTER_SHARE))] < AUTO_STUTTER_MS: return
	profile.auto_low = 1
	set_quality(true)
	profile.save_profile()
	auto_note = 4.0

func set_quality(low: bool) -> void:
	Quality.low = low
	# LOW draws the 2D playfield at its own 1280×720 and scales the picture up, instead of drawing
	# it at the screen's full resolution (a phone's 2.8K screen has nearly 4× the pixels).
	if is_inside_tree(): get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if low else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	View3D.apply_quality_all()
	if is_instance_valid(boss) and boss.get("view3d") != null: boss.view3d.apply_quality()
	backdrop.apply_quality()

## Cycles the touch sensitivity 100% → 50% → 75% → 100% (saved with the pilot).
func cycle_touch() -> void:
	profile.touch_sens = {50: 75, 75: 100, 100: 50}.get(profile.touch_sens, 50)
	profile.save_profile()
	queue_redraw()

func toggle_frame_stats() -> void:
	show_frame_stats = not show_frame_stats
	profile.frame_stats = show_frame_stats
	profile.save_profile()
	queue_redraw()

## (sf152) TESTING TOOLS > TEST PILOT: every achievement's look owned and the shards full, the real
## save set aside until it is turned off again (test_pilot.gd).
const TestPilot = preload("res://scripts/test_pilot.gd")
var internal_tools := OS.has_feature("editor") or OS.has_feature("internal_tools")

func test_pilot_on() -> bool:
	return internal_tools and TestPilot.on(profile)

func toggle_test_pilot() -> void:
	if not internal_tools: return
	if TestPilot.on(profile): TestPilot.disable(profile)
	else: TestPilot.enable(profile)
	# The title's ship is the pilot's own (the restored save may fly another hull).
	if not bool(get("preview_sim")): Art.fitted = profile.equipment
	queue_redraw()

## Writes the sector's frame times to user://frame_stats.txt, then starts afresh.
func save_frame_stats(result: String) -> void:
	var title := "%s  W%d S%d %s  %s graphics  %s  %s" % [Time.get_datetime_string_from_system(), world, stage, result, graphics_label(), "mobile" if mobile_mode else "desktop", profile.ship]
	if not profile.path.is_empty(): frame_stats.save(title)
	frame_stats.reset()

## Where the last frame's time went (see FrameStats.COSTS).
func frame_cost() -> Dictionary:
	var rs_cpu := RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
	var rs_gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if is_instance_valid(boss) and boss.get("view3d") != null and is_instance_valid(boss.view3d):
		var vrid: RID = boss.view3d.vp.get_viewport_rid()
		rs_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vrid)
		rs_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
	return {"logic": logic_us / 1000.0, "steps": float(logic_steps), "draw": FrameStats.draw_us / 1000.0, "render": rs_cpu, "gpu": rs_gpu, "calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}

## The FRAME STATS overlay: the last few seconds, and this sector's 99th percentile, worst frame
## and number of spikes (x) by moment of play (ms).
func draw_frame_stats() -> void:
	var live := FrameStats.summarize(frame_stats.recent)
	var t := "%2.0f FPS  %4.1f ms avg  p99 %4.1f  worst %5.1f  [%s]" % [1000.0 / maxf(live.avg, 0.1), live.avg, live.p99, live.worst, graphics_label()]
	var parts := []
	for c in FrameStats.CONTEXTS:
		var sm := frame_stats.summary(c)
		if sm.n > 0: parts.append("%s p99 %.0f max %.0f x%d" % [{"entrance": "ENTRY", "super": "SUPER", "boss": "BOSS", "waves": "WAVES"}[c], sm.p99, sm.worst, sm.spikes])
	draw_rect(Rect2(734, 84, 540, 70), Color(0, 0, 0, 0.55))
	label_at(Vector2(742, 100), t, 13, Color("c8f0ff"))
	label_at(Vector2(742, 117), "  ".join(parts), 11, Color("ffdb91"))
	# Where the time goes (the last second): the simulation, building the 2D picture, the renderer
	# and the graphics chip, and what is on screen.
	label_at(Vector2(742, 133), FrameStats.cost_line(FrameStats.average(frame_stats.recent_costs)), 11, Color("a5ffe0"))
	label_at(Vector2(742, 148), "%d shots  %d monsters  %s  %d fps cap" % [bullets.size(), enemies.size(), "LOW 720p" if Quality.low else "HIGH native", Engine.max_fps], 11, Color("8ab4c4"))

## Reveal the loaded attack while the lane tracks, then animate it along the locked direction.
func draw_core_beam() -> void:
	if core_beam.is_empty() or core_beam_phase() == "recover": return
	var look: Dictionary = core_beam.look
	var t: float = core_beam.t
	draw_set_transform(core_beam.origin, core_beam.angle, Vector2(1,-1))
	if t < CORE_WARN:
		CoreStrike.draw_warning(self, look, t / CORE_WARN, core_beam_locked(), core_strike_reach())
	else:
		CoreStrike.draw_attack(self, look, (t - CORE_WARN) / float(look.duration), core_strike_reach())
	draw_set_transform(Vector2.ZERO)

func draw_prism() -> void:
	if prism.is_empty(): return
	var eye := prism_eye()
	var t: float = prism.t
	var reach := 1700.0
	if t < PRISM_TELL:
		# Marked: thin aim lines where the beams will fire, the eye gathering light, and an arrow
		# at the end of the fan the way it will turn.
		var f := t / PRISM_TELL
		var blink := 0.5 + 0.5 * sin(t * 30.0)
		for a in prism_angles():
			var d := Vector2.from_angle(float(a))
			var k := 40.0
			while k < reach:
				draw_line(eye + d * k, eye + d * (k + 22.0), Color(1.0, 0.4, 0.3, 0.35 + 0.4 * blink), 3.0)
				k += 44.0
		var ends: Array = prism_angles()
		var lead: float = float(ends[0] if float(prism.dir) < 0.0 else ends[ends.size() - 1])
		var turn: float = -float(prism.dir) * 0.16
		var r := 380.0
		var pts := PackedVector2Array()
		for j in range(9): pts.append(eye + Vector2.from_angle(lead + turn * j / 8.0) * r)
		draw_polyline(pts, Color(1.0, 0.45, 0.35, 0.8), 4.0)
		var tip: Vector2 = pts[pts.size() - 1]
		var back: Vector2 = (pts[pts.size() - 2] - tip).normalized() * 16.0
		draw_line(tip, tip + back.rotated(0.5), Color(1.0, 0.45, 0.35, 0.9), 4.0)
		draw_line(tip, tip + back.rotated(-0.5), Color(1.0, 0.45, 0.35, 0.9), 4.0)
		draw_circle(eye, 20.0 + 40.0 * f, Color(1.0, 0.9, 0.55, 0.15 + 0.3 * f))
		draw_circle(eye, 8.0 + 14.0 * f, Color(1.0, 0.97, 0.85, 0.5 + 0.4 * f))
		return
	# Firing: each beam a hot core in a golden sheath, flickering, with light pulses racing out
	# along it; the eye flares.
	var fade := clampf((PRISM_TELL + PRISM_FIRE - t) / 0.25, 0.0, 1.0) * clampf((t - PRISM_TELL) / 0.08, 0.0, 1.0)
	var flick := 1.0 + 0.12 * sin(t * 57.0)
	for a in prism_angles():
		var d := Vector2.from_angle(float(a))
		var far := eye + d * reach
		draw_line(eye, far, Color(1.0, 0.7, 0.3, 0.14 * fade), 64.0 * flick)
		draw_line(eye, far, Color(1.0, 0.82, 0.45, 0.35 * fade), 34.0 * flick)
		draw_line(eye, far, Color(1.0, 0.93, 0.7, 0.8 * fade), 16.0)
		draw_line(eye, far, Color(1, 1, 1, fade), 6.0)
		for j in range(10):
			var along := fposmod(t * 1500.0 + j * 170.0 + float(a) * 400.0, reach)
			draw_circle(eye + d * along, 7.0, Color(1, 1, 0.95, 0.85 * fade))
	# The flare at the eye: a hot disc and a four-point star, turning.
	draw_circle(eye, 70.0, Color(1.0, 0.85, 0.5, 0.25 * fade))
	draw_circle(eye, 34.0, Color(1.0, 0.95, 0.8, 0.7 * fade))
	for q in range(4):
		var sd := Vector2.from_angle(t * 2.0 + q * PI * 0.5)
		draw_line(eye - sd * 120.0, eye + sd * 120.0, Color(1.0, 0.95, 0.8, 0.55 * fade), 3.0)

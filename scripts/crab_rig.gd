extends RefCounted
## The Scuttle Dread (World 14 boss, sf118): a colossal hermit crab wearing a sunken ironclad as
## its shell, in the Wreck Shoals of Thalassa. 2.5D like the Thornmantis: every part is modelled
## and lit in 3D offline (scratchpad w14/crab14.py) and baked to a sprite, then rigged here in 2D.
## The ironclad's broken bow is its doorway: its red body comes out of it, its eye stalks follow
## the ship and its crusher claw is as long as a cannon. Its walking legs are drawn live.
## Weak point: its maw, between its mouthparts, open all fight except while it is hidden in its
## shell (the shell charge) and through its super attack; double damage while its claw is stuck
## after a crush and while it is dazed after a shell charge.
##
## The wreck settles before six feet plant, extend and lift its keel; the crusher unfolds last.
## Keelbreaker sends a pressure front along the floor; Salvage Hook throws a tethered anchor
## on a locked heading; Mine Hoist releases buoyant contact mines in staggered columns.
## GHOST SHIP (super attack; sf182, Jim: "Change ironclad's super to ghost ship"; FULL BROADSIDE until
## then): the Dread hunkers in its shell (its maw stone) and summons the ghost of the warship it
## wears. Each pass: a band across the screen is marked at the ship's height (it follows the ship,
## then locks, chevrons showing the way it will sail); then a spectral galleon sails the length of
## the band, and its hull hurts. As it sails, its gunports fire ghostly cannonballs straight up and
## down out of the band. Passes alternate direction: 2 in sectors 1-2, 3 in sectors 3-4; the
## Ironclad Dread sends 4, the last a pair of ghost ships on two bands at once.
const CombatArt = preload("res://scripts/combat_art.gd")
const Evolution = preload("res://scripts/evolution.gd")
const SHELL = preload("res://assets/crab-shell.png")
const TURRET = preload("res://assets/crab-turret.png")
const BODY = preload("res://assets/crab-body.png")
const MERUS = preload("res://assets/crab-merus.png")
const PALM = preload("res://assets/crab-palm.png")
const DACTYL = preload("res://assets/crab-dactyl.png")
## Sprite offsets (scratchpad w14/crab.json): each puts its part's pivot on the origin.
const SHELL_O := Vector2(-32, -188)
const TURRET_O := Vector2(-120, -42)
const BODY_O := Vector2(-134, -72)
const MERUS_O := Vector2(-26, -34)
const PALM_O := Vector2(-14, -52)
const DACTYL_O := Vector2(-20, -22)
## Points in the parts' own pixels.
const PORTS := [Vector2(70, -2), Vector2(132, -2), Vector2(194, -2), Vector2(256, -4)]
const TURRET_AT := Vector2(150, -58)
const MUZZLE := Vector2(-108, -4)
const MAW := Vector2(-96, 14)
const EYES := [Vector2(-74, -42), Vector2(-50, -50)]
const HINGE := Vector2(118, -14)
const SHOULDER := Vector2(-62, 34)
const FAR_SHOULDER := Vector2(-44, 18)
const MERUS_L := 96.0
const CRUSH_AT := Vector2(150, 4)
const FINGER_TIP := Vector2(200, 22)
const FUNNEL := Vector2(232, -126)

const GROUND := 8.0
const LEG_H := 165.0
const SCALES := [0.8, 0.85, 0.9, 0.95, 1.0]
const ENTER_TIME := 4.25
const MAW_RADIUS := 24.0
const WAVE_H := 152.0
const WAVE_W := 54.0
const HOOK_RADIUS := 29.0
const MINE_RADIUS := 23.0
## GHOST SHIP: its band's height, the hull's length, its tell and lock, its speed, the second band's
## offset (the Ironclad Dread's pair), and its ghostly cannonballs' speed and the gap between volleys.
const GHOST_H := 136.0
const GHOST_LEN := 440.0
const GHOST_TELL := 1.1
const GHOST_LOCK := 0.35
const GHOST_SPEED := 600.0
const GHOST_PAIR := 236.0
const GHOST_BALL := 290.0
const GHOST_COL := Color(0.55, 1.0, 0.85)
## (Before sf182) FULL BROADSIDE: rows across the playfield, their tell, and how fast their balls sweep.
const ROW_H := 83.4
const ROWS := 7
const ROW_TELL := 0.9
const ROW_SPEED := 1300.0
const RED := Color(1.0, 0.3, 0.25)
const MAW_COL := Color(0.45, 1.0, 0.85)
const FAR := Color(0.55, 0.5, 0.52)
## The Ironclad Dread (sector 5): a darker, bloodier shell red.
const DREAD := Color(0.86, 0.72, 0.72)
## Evolution growths in part pixels: [x, y, angle_deg, size, from_stage, piece]. Iron spikes push out
## of the wreck's deck and stern sector by sector; the Ironclad Dread's claw grows a crown of horns.
const SHELL_GROWTHS := [
	[60, -42, 265, 0.6, 2, "spike"], [300, -82, 285, 0.65, 2, "spike"],
	[190, -42, 270, 0.6, 3, "spike"], [340, -60, 320, 0.6, 3, "spike"],
	[20, -36, 230, 0.55, 4, "spike"], [270, -84, 275, 0.6, 4, "spike"],
	[330, -84, 290, 0.85, 5, "horn"], [110, -42, 260, 0.8, 5, "horn"],
]
const BODY_GROWTHS := [
	[-40, -40, 250, 0.45, 3, "spike"], [-10, -42, 280, 0.45, 4, "spike"], [-70, -30, 225, 0.5, 5, "horn"],
]
const PALM_GROWTHS := [
	[40, -40, 275, 0.5, 3, "spike"], [80, -42, 285, 0.55, 4, "spike"], [60, -46, 280, 0.75, 5, "horn"],
]

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Shots for the game to fire: {kind: "shell"|"chain"|"ball", from, v} (local).
var shots: Array = []
var hurt := 0.0
var super_on := false
var stone := 0.0

## FULL BROADSIDE is running (its rows come from game_bosses.gd's plan).
var volley_on := false
## Pose.
var waist := Vector2.ZERO
var tilt := 0.0
var hide := 0.0
var arm := [2.5, PI]
var far_arm := [2.6, PI]
var gape := 0.3
var far_gape := 0.2
var turret_a := PI
var recoil := 0.0
var glow := 0.0
var ports_lit := 0.0
var shown := 0.0
var stride := 0.0
## Attacks.
var aim := Vector2.ZERO
var cast_from := Vector2.ZERO
var hook := Vector2.ZERO
var wave_x := 0.0
var mine_x := PackedFloat32Array()
## GHOST SHIP passes: {y, off, t, dir, fire, port} (off: the pair's second band, 0 for one ship).
var ghosts: Array = []
var ghost_passes := 0
## FULL BROADSIDE rows: {y, half, t, safe}.
var rows: Array = []
var row_waves := 0
var left_x := -1050.0
var right_x := 230.0
var top_y := -527.0
var bottom_y := 57.0
var ship := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 1414

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]
	waist = Vector2(rest_waist().x + 275.0, GROUND - 30.0 * k)
	hide = 1.0
	arm = [-0.42, 0.12]
	gape = 0.0

func rest_waist() -> Vector2:
	return Vector2(-116.0, GROUND - LEG_H * k)

## --- pose ----------------------------------------------------------------------------------
func shell_xf() -> Transform2D:
	var breathe := sin(clock * 1.6) * 2.5
	return Transform2D(tilt, Vector2(k, k), 0.0, waist + Vector2(0.0, breathe))

## The body comes out of the bow; hidden, it slides back in.
func body_xf() -> Transform2D:
	return shell_xf() * Transform2D(0.0, Vector2(100.0 * hide, 10.0 * hide))

func maw_point() -> Vector2:
	return body_xf() * MAW

func turret_point() -> Vector2:
	return shell_xf() * TURRET_AT

func turret_xf() -> Transform2D:
	return Transform2D(turret_a - PI + tilt, Vector2(k, k), 0.0, turret_point() + Vector2.from_angle(turret_a) * -recoil * 10.0 * k)

func muzzle_point() -> Vector2:
	return turret_xf() * MUZZLE

func port_point(i: int) -> Vector2:
	return shell_xf() * PORTS[i]

func shoulder() -> Vector2:
	return body_xf() * SHOULDER

## The claw is modelled along +x; it points left, so it is drawn mirrored.
func merus_xf() -> Transform2D:
	return Transform2D(float(arm[0]) - PI, Vector2(-k, k), 0.0, shoulder())

func wrist() -> Vector2:
	return shoulder() + Vector2.from_angle(arm[0]) * MERUS_L * k

func palm_xf() -> Transform2D:
	return Transform2D(float(arm[1]) - PI, Vector2(-k, k), 0.0, wrist())

func dactyl_xf() -> Transform2D:
	return Transform2D(float(arm[1]) + gape - PI, Vector2(-k, k), 0.0, palm_xf() * HINGE)

func claw_point() -> Vector2:
	return palm_xf() * CRUSH_AT

func far_shoulder() -> Vector2:
	return body_xf() * FAR_SHOULDER

## A walking leg (i 0..2 front to back; side 0 near, 1 far): hip, knee and foot.
func leg(i: int, side: int) -> Array:
	var hip: Vector2 = shell_xf() * Vector2(25.0 + i * 72.0 + side * 16.0, 25.0 - side * 6.0)
	var spread: float = [-56.0, 14.0, 84.0][i] + (20.0 if side == 1 else 0.0)
	var step_off := sin(stride + i * 2.1 + side * 1.3) * 18.0 * clampf(absf(waist.x - rest_waist().x) / 80.0 + (1.0 if phase in ["run", "back"] else 0.0), 0.0, 1.0)
	var foot_x := waist.x + (25.0 + i * 72.0 + side * 16.0 + spread - 30.0 + step_off) * k
	var foot := Vector2(foot_x, GROUND)
	var a := 99.0 * k
	var b := 111.0 * k
	var d := clampf(hip.distance_to(foot), absf(a - b) + 1.0, a + b - 1.0)
	var dir := (foot - hip).normalized()
	foot = hip + dir * d
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	# The knees bend up (whichever way lifts them).
	var k1 := hip + dir.rotated(acos(cos_a)) * a
	var k2 := hip + dir.rotated(-acos(cos_a)) * a
	var knee := k1 if k1.y < k2.y else k2
	return [hip, knee, foot]

## --- state ---------------------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.6, 1.4 - 0.12 * stage) * pace() * 0.85

func weak_point() -> Vector2:
	return maw_point()

func weak_radius() -> float:
	return MAW_RADIUS * k

## Committed: its claw stuck after a crush, or dazed out of its shell after a charge.
func dazed() -> bool:
	return phase == "beached"

func hidden() -> bool:
	return hide > 0.5

func core_open() -> bool:
	return active() and not super_on and not hidden()

func exposed() -> bool:
	return core_open()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not core_open(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func next_attack() -> String:
	var rotation := ["breaker", "hook"] if stage < 2 else ["breaker", "hook", "hoist"]
	var attack: String = rotation[attack_index % rotation.size()]
	attack_index += 1
	return attack

func cut_short() -> void:
	if phase not in ["recover", "enter", "idle"]:
		mine_x.clear()
		begin("recover")

func mine_point(i: int) -> Vector2:
	var rise := maxf(0.0, timer - i * 0.22)
	return Vector2(mine_x[i], GROUND - rise * (210.0 + stage * 12.0))

func clamp_play(p: Vector2, margin: float = 40.0) -> Vector2:
	return Vector2(clampf(p.x, left_x + margin, right_x - margin), clampf(p.y, top_y + margin, bottom_y - margin))

## --- behaviour -----------------------------------------------------------------------------
func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	shots.clear()
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 79.0 - entity_pos.y
	bottom_y = 663.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	recoil = maxf(0.0, recoil - delta * 4.0)
	glow = maxf(0.0, glow - delta * 2.0)
	update_rows(delta)
	update_ghosts(delta)
	var rest := rest_waist()
	match phase:
		"enter":
			enter(delta)
		"idle":
			pose_rest(delta)
			waist = waist.lerp(rest, minf(1.0, delta * 3.0))
			hide = move_toward(hide, 0.0, delta * 4.0)
			if timer >= 0.0 and not volley_on:
				match next_attack():
					"breaker": begin("breaker_lift")
					"hook":
						aim = ship
						begin("hook_aim")
					"hoist":
						mine_x.clear()
						var center := clampf(ship.x, left_x + 155.0, right_x - 155.0)
						mine_x.append(center)
						mine_x.append(center + (138.0 if center < left_x + 360.0 else -138.0))
						if stage >= 4: mine_x.append(2.0 * center - mine_x[1])
						begin("hoist_tell")
		"breaker_lift":
			arm_to(delta, -2.2, -2.55, 5.5)
			gape = move_toward(gape, 0.95, delta * 2.5)
			tilt = lerpf(tilt, 0.08, minf(delta * 5.0, 1.0))
			if timer >= 1.05: begin("breaker_slam")
		"breaker_slam":
			arm_to(delta, 2.3, 2.55, 25.0)
			gape = move_toward(gape, 0.03, delta * 8.0)
			waist.y = lerpf(waist.y, rest.y + 42.0 * k, minf(delta * 15.0, 1.0))
			if timer >= 0.23:
				wave_x = claw_point().x
				aim = Vector2(wave_x, GROUND)
				events.append("impact")
				begin("breaker_wave")
		"breaker_wave":
			wave_x -= delta * (400.0 + stage * 22.0)
			pose_rest(delta)
			waist = waist.lerp(rest,minf(1.0,delta * 3.0))
			if wave_x < left_x - WAVE_W: begin("recover")
		"hook_aim":
			if timer < 0.64: aim = clamp_play(ship, 16.0)
			arm_to(delta,-2.2, (aim - wrist()).angle(), 7.0)
			gape = move_toward(gape, 0.8, 3.0*delta)
			if timer >= 1.05:
				cast_from = claw_point()
				hook = cast_from
				events.append("cast")
				begin("hook_out")
		"hook_out":
			hook = cast_from.lerp(aim, smoothstep(0.0, 0.56, timer))
			if timer >= 0.56: begin("hook_reel")
		"hook_reel":
			arm_to(delta, 2.9, -2.9, 4.0)
			gape = move_toward(gape, 0.04, delta * 4.0)
			hook = aim.lerp(claw_point(), smoothstep(0.16, 1.1, timer))
			if timer >= 1.1: begin("beached")
		"beached":
			pose_rest(delta)
			if timer >= 0.85: begin("recover")
		"hoist_tell":
			arm_to(delta, -2.6, -2.0, 4.0)
			gape = move_toward(gape, 0.95, delta*3.0)
			if timer >= 1.0:
				events.append("release")
				begin("hoist_rise")
		"hoist_rise":
			pose_rest(delta)
			if mine_point(mine_x.size()-1).y < top_y - 48.0:
				mine_x.clear()
				begin("recover")
		"recover":
			pose_rest(delta)
			hide = move_toward(hide, 0.0, delta * 4.0)
			waist = waist.lerp(rest, minf(1.0, delta * 6.0))
			if timer >= 0.5: begin("idle", idle_time())
	if volley_on:
		# GHOST SHIP: hunkered down in its shell, every gunport burning a ghostly green.
		hide = move_toward(hide, 0.85, delta * 3.0)
		ports_lit = 0.6 + 0.4 * sin(clock * 12.0)
		tilt = lerpf(tilt, 0.05, minf(1.0, delta * 4.0))
	else:
		ports_lit = move_toward(ports_lit, 0.0, delta * 3.0)
	if phase not in ["enter", "breaker_lift"]: tilt = lerpf(tilt, 0.0, minf(1.0, delta * 2.0))
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	if absf(waist.x - rest.x) > 2.0 and phase != "enter": stride += delta * 8.0

## Its rest pose: the crusher held up before its face, the turret watching the ship.
func pose_rest(delta: float) -> void:
	var sway := sin(clock * 1.3) * 0.06
	arm_to(delta, 2.35 + sway, 2.95 - sway * 0.5, 5.0)
	gape = lerpf(gape, 0.25 + 0.15 * sin(clock * 2.2), minf(1.0, delta * 4.0))
	turn_turret(delta, (ship - turret_point()).angle(), 2.0)

func arm_to(delta: float, a0: float, a1: float, rate: float) -> void:
	var t := minf(1.0, delta * rate)
	arm[0] = lerp_angle(float(arm[0]), a0, t)
	arm[1] = lerp_angle(float(arm[1]), a1, t)

## The turret turns toward `a` (never down into the hull nor straight up).
func turn_turret(delta: float, a: float, rate: float) -> void:
	var want := clampf(fposmod(a, TAU), PI - 0.8, PI + 0.65)
	turret_a = lerp_angle(turret_a, want, minf(1.0, delta * rate))

## --- FULL BROADSIDE ------------------------------------------------------------------------
## One wave: every row of the playfield but `gap` (0..ROWS-1) is marked, then swept by a ball.
func broadside_wave(gap: int) -> void:
	for i in range(ROWS):
		rows.append({"y": top_y + (i + 0.5) * ROW_H, "half": ROW_H * 0.5, "t": 0.0, "safe": i == gap})
	row_waves += 1
	events.append("volley")

## --- GHOST SHIP (sf182) ------------------------------------------------------------------
## A pass: its band starts at the ship's height (and follows it until it locks); dir -1 sails from
## the right, 1 from the left; `pair` adds a second ghost ship on a band GHOST_PAIR away.
func ghost_pass(dir: float, pair: bool) -> void:
	var y := clampf(ship.y, top_y + GHOST_H * 0.5, bottom_y - GHOST_H * 0.5)
	ghosts.append({"y": y, "off": ghost_pair_off(y) if pair else 0.0, "t": 0.0, "dir": dir, "fire": 0.0, "port": 0})
	ghost_passes += 1
	events.append("ghost_mark")

## The pair's second band: GHOST_PAIR above or below, toward the middle of the playfield.
func ghost_pair_off(y: float) -> float:
	return GHOST_PAIR if y < (top_y + bottom_y) * 0.5 else -GHOST_PAIR

## How far the ghost ship has sailed past its starting edge (px; < 0 while its band is marked).
static func ghost_run(g: Dictionary) -> float:
	return (float(g.t) - GHOST_TELL) * GHOST_SPEED

## The ghost ship's centre x (local) now.
func ghost_x(g: Dictionary) -> float:
	var s := ghost_run(g)
	if float(g.dir) < 0.0: return right_x + GHOST_LEN * 0.5 + 40.0 - s
	return left_x - GHOST_LEN * 0.5 - 40.0 + s

func ghost_done(g: Dictionary) -> bool:
	return ghost_run(g) > (right_x - left_x) + GHOST_LEN + 100.0

## Its bands (one, or the pair's two).
static func ghost_bands(g: Dictionary) -> Array:
	return [float(g.y)] if float(g.off) == 0.0 else [float(g.y), float(g.y) + float(g.off)]

func update_ghosts(delta: float) -> void:
	for g in ghosts:
		var was: float = g.t
		g.t += delta
		# The band follows the ship until it locks.
		if g.t < GHOST_TELL - GHOST_LOCK:
			var want := clampf(ship.y, top_y + GHOST_H * 0.5, bottom_y - GHOST_H * 0.5)
			g.y = lerpf(float(g.y), want, minf(1.0, delta * 8.0))
			if float(g.off) != 0.0: g.off = ghost_pair_off(float(g.y))
		if was < GHOST_TELL and g.t >= GHOST_TELL: events.append("ghost_sail")
		if g.t < GHOST_TELL: continue
		# Sailing: a ghostly broadside up and down out of its band, from one gunport after another.
		g.fire -= delta
		var x := ghost_x(g)
		if g.fire <= 0.0 and x > left_x - 40.0 and x < right_x + 40.0:
			g.fire = 0.42 if stage < 3 else 0.32
			var port: float = [-0.3, 0.0, 0.3][int(g.port) % 3] * GHOST_LEN
			g.port = int(g.port) + 1
			for y in ghost_bands(g):
				for sgn in [-1.0, 1.0]:
					shots.append({"kind": "ghostball", "from": Vector2(x + port, y + sgn * GHOST_H * 0.3), "v": Vector2(float(g.dir) * GHOST_SPEED * 0.15, sgn * GHOST_BALL)})
			events.append("ghost_fire")
	ghosts = ghosts.filter(func(g): return not ghost_done(g))

## Does a ghost ship's hull touch local `p`?
func ghost_hits(p: Vector2, pad: float) -> bool:
	for g in ghosts:
		if float(g.t) < GHOST_TELL: continue
		var x := ghost_x(g)
		if absf(p.x - x) > GHOST_LEN * 0.5 + pad: continue
		for y in ghost_bands(g):
			if absf(p.y - y) < GHOST_H * 0.5 - 12.0 + pad: return true
	return false

## How far left of the right edge a row's ball has come (px; it starts just off screen).
static func row_ball(r: Dictionary) -> float:
	return (float(r.t) - ROW_TELL) * ROW_SPEED - 60.0

func update_rows(delta: float) -> void:
	for r in rows: r.t += delta
	rows = rows.filter(func(r): return row_ball(r) < (right_x - left_x) + 120.0 if not r.safe else float(r.t) < ROW_TELL + 0.6)

## --- contact -------------------------------------------------------------------------------
func capsule(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < r

## Its body: the wreck, the crab's front and its crusher (its thin legs do not hurt).
func body_hit(p: Vector2, pad: float) -> bool:
	if phase == "enter": return false
	var sx := shell_xf()
	var ls: Vector2 = sx.affine_inverse() * p
	if ((ls - Vector2(175, 0)) / Vector2(190.0 + pad / k, 60.0 + pad / k)).length() < 1.0: return true
	if absf(ls.x - 305.0) < 62.0 + pad / k and absf(ls.y + 52.0) < 30.0 + pad / k: return true
	if hide < 0.6 and p.distance_to(body_xf() * Vector2(-46, 0)) < 52.0 * k + pad: return true
	if capsule(p, shoulder(), wrist(), 16.0 * k + pad): return true
	if capsule(p, wrist(), palm_xf() * Vector2(110, 0), 36.0 * k + pad): return true
	if capsule(p, palm_xf() * Vector2(110, 0), palm_xf() * FINGER_TIP, 12.0 * k + pad): return true
	return false

## Does anything of it hurt a ship at local `p` (body, the crush, the broadside lanes' balls are
## bullets; the super's rows)?
func hurts(p: Vector2, pad: float) -> bool:
	if body_hit(p, pad): return true
	if ghost_hits(p, pad): return true
	if phase == "breaker_wave":
		if absf(p.x-wave_x) < WAVE_W + pad and p.y >= GROUND-WAVE_H-pad and p.y <= GROUND+pad: return true
	if phase in ["hook_out","hook_reel"] and p.distance_to(hook) < HOOK_RADIUS+pad: return true
	if phase == "hoist_rise":
		for i in mine_x.size():
			if p.distance_to(mine_point(i)) < MINE_RADIUS+pad: return true
	for r in rows:
		if r.safe: continue
		var s := row_ball(r)
		if s < -40.0: continue
		var x: float = right_x - s
		if absf(p.y - float(r.y)) < float(r.half) - 10.0 + pad and absf(p.x - x) < 48.0 + pad: return true
	return false

## For the autopilot: how dangerous local point `c` is.
func threat(c: Vector2) -> float:
	var d := 0.0
	if body_hit(c, 34.0): d += 3.0
	if phase in ["breaker_lift","breaker_slam","breaker_wave"] and c.y > GROUND-WAVE_H-30:
		if phase != "breaker_wave" or c.x < wave_x+80: d += 5.0
	if phase == "hook_aim" and capsule(c,claw_point(),aim,65): d += 5.0
	if phase in ["hook_out","hook_reel"] and c.distance_to(hook)<100: d += 5.0
	if phase in ["hoist_tell","hoist_rise"]:
		for i in mine_x.size():
			if absf(c.x-mine_x[i])<55 and (phase=="hoist_tell" or c.y<mine_point(i).y+44): d += 4.0
	for r in rows:
		if r.safe or row_ball(r) > (right_x - left_x) + 40.0: continue
		var off := absf(c.y - float(r.y))
		if off < float(r.half) + 22.0: d += 6.0 * (1.0 if off < float(r.half) else 0.5)
	# (sf182) A ghost ship's band, until its hull has sailed past this point.
	for g in ghosts:
		var gx := ghost_x(g)
		var ahead: bool = (c.x < gx + GHOST_LEN * 0.5 + 40.0) if float(g.dir) < 0.0 else (c.x > gx - GHOST_LEN * 0.5 - 40.0)
		if not ahead: continue
		for y in ghost_bands(g):
			var off2 := absf(c.y - y)
			if off2 < GHOST_H * 0.5 + 24.0: d += 6.0 * (1.0 if off2 < GHOST_H * 0.5 else 0.5)
	return d

## --- entrance ------------------------------------------------------------------------------
func enter(delta: float) -> void:
	var rest := rest_waist()
	var settle := smoothstep(0.0, 0.85, timer)
	var lift := smoothstep(1.15, 2.75, timer)
	var unfold := smoothstep(2.7, 3.85, timer)
	waist.x = rest.x + 275.0 * (1.0-settle)
	waist.y = lerpf(GROUND-30.0*k,rest.y,lift)
	tilt = lerpf(0.09,0.0,lift) - 0.055*sin(PI*lift)
	hide = 1.0-unfold
	arm[0] = lerpf(-0.42,-3.88,unfold)
	arm[1] = lerpf(0.12,-3.32,smoothstep(2.92,3.92,timer))
	gape = 0.92*smoothstep(3.40,3.93,timer) - 0.55*smoothstep(3.96,4.22,timer)
	if timer-delta < 1.15 and timer >= 1.15: events.append("land")
	if timer-delta < 3.95 and timer >= 3.95: events.append("display")
	if timer >= ENTER_TIME:
		events.append("ready")
		begin("idle", idle_time())

## --- drawing -------------------------------------------------------------------------------
static func draw_part(n: Node2D, xf: Transform2D, tex: Texture2D, origin: Vector2, c: Color, shake: Vector2) -> void:
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf)
	n.draw_texture(tex, origin, c)
	n.draw_set_transform(Vector2.ZERO)

static func draw_leg(n: Node2D, rig: RefCounted, i: int, side: int, c: Color, shake: Vector2) -> void:
	var l: Array = rig.leg(i, side)
	var hip: Vector2 = l[0] + shake
	var kn: Vector2 = l[1] + shake
	var ft: Vector2 = l[2] + shake
	var k: float = rig.k
	var dark := Color(c.r * 0.35, c.g * 0.12, c.b * 0.1, c.a)
	var red := Color(c.r * 0.9, c.g * 0.36, c.b * 0.2, c.a)
	n.draw_line(hip, kn, dark, 22.0 * k)
	n.draw_line(kn, ft, dark, 17.0 * k)
	n.draw_line(hip, kn, red, 16.0 * k)
	n.draw_line(kn, ft, red, 11.0 * k)
	# Pale undersides and a lighter stripe along the top of each segment.
	n.draw_line(hip + Vector2(0, -3) * k, kn + Vector2(0, -3) * k, Color(1.0, 0.7, 0.5, 0.55 * c.a), 3.0 * k)
	n.draw_circle(kn, 11.0 * k, dark)
	n.draw_circle(kn, 8.0 * k, red)
	# A dark pointed tip on the sand.
	var dir := (ft - kn).normalized()
	n.draw_colored_polygon(PackedVector2Array([ft + dir.orthogonal() * 5.0 * k, ft + dir * 14.0 * k, ft - dir.orthogonal() * 5.0 * k]), Color(0.12, 0.05, 0.05, c.a))

static func draw_claw(n: Node2D, rig: RefCounted, c: Color, shake: Vector2) -> void:
	var stage: int = rig.stage
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	draw_part(n, rig.merus_xf(), MERUS, MERUS_O, c, shake)
	draw_part(n, rig.dactyl_xf(), DACTYL, DACTYL_O, c, shake)
	Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.palm_xf(), PALM_GROWTHS, stage, "chitin", c, grow)
	draw_part(n, rig.palm_xf(), PALM, PALM_O, c, shake)

## The small cutter claw on its far side: the same claw, smaller and darker, held tucked.
static func draw_far_claw(n: Node2D, rig: RefCounted, c: Color, shake: Vector2) -> void:
	var k: float = rig.k * 0.66
	var s: Vector2 = rig.far_shoulder() + shake
	var a0: float = 2.5 + sin(rig.clock * 1.7) * 0.1
	var a1: float = 3.0 + sin(rig.clock * 2.3) * 0.12
	var m := Transform2D(a0 - PI, Vector2(-k, k), 0.0, s)
	var w := s + Vector2.from_angle(a0) * MERUS_L * k
	var p := Transform2D(a1 - PI, Vector2(-k, k), 0.0, w)
	var d := Transform2D(a1 + 0.3 + 0.2 * sin(rig.clock * 3.1) - PI, Vector2(-k, k), 0.0, p * HINGE)
	for pair in [[m, MERUS, MERUS_O], [d, DACTYL, DACTYL_O], [p, PALM, PALM_O]]:
		n.draw_set_transform_matrix(pair[0])
		n.draw_texture(pair[1], pair[2], c)
	n.draw_set_transform(Vector2.ZERO)

static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var stage: int = rig.stage
	if stage >= 5: tint = tint * DREAD
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * rig.hurt * 4.0
	var k: float = rig.k
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	# Its shadow on the sand.
	n.draw_set_transform(Vector2(rig.waist.x + 140.0 * k, GROUND + 4.0), 0.0, Vector2(1.0, 0.14))
	n.draw_circle(Vector2.ZERO, 260.0 * k, Color(0.02, 0.06, 0.08, 0.35))
	n.draw_set_transform(Vector2.ZERO)
	if stage >= 5:
		Evolution.aura(n, rig.shell_xf() * Vector2(140, -40), 360.0 * k, Color(0.35, 0.95, 0.85), rig.clock, grow)
	var far := tint * FAR
	# Far side first: walking legs and the cutter claw; then the body (it lives in the wreck's
	# broken bow, so the wreck covers its back half), the wreck, its near legs and its crusher.
	for i in range(3): draw_leg(n, rig, i, 1, far, shake)
	if rig.hide < 0.5: draw_far_claw(n, rig, far, shake)
	if rig.hide < 0.98:
		draw_eyes(n, rig, tint, shake)
		Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.body_xf(), BODY_GROWTHS, stage, "chitin", tint, grow)
		draw_part(n, rig.body_xf(), BODY, BODY_O, tint, shake)
		draw_maw(n, rig, shake)
	var claw_behind: bool = rig.hide > 0.5
	if claw_behind and rig.hide < 0.98: draw_claw(n, rig, tint * Color(0.85, 0.85, 0.85), shake)
	Evolution.draw_growths(n, Transform2D(0.0, shake) * rig.shell_xf(), SHELL_GROWTHS, stage, "steel", tint, grow)
	draw_part(n, rig.shell_xf(), SHELL, SHELL_O, tint, shake)
	draw_ports(n, rig, shake)
	# The deck turret, its muzzles glowing as it takes aim.
	draw_part(n, rig.turret_xf(), TURRET, TURRET_O, tint, shake)
	if rig.glow > 0.0:
		var mz: Vector2 = rig.muzzle_point() + shake
		n.draw_circle(mz, (10.0 + 10.0 * rig.glow) * k, Color(1.0, 0.6, 0.25, 0.35 * rig.glow))
		n.draw_circle(mz, 5.0 * k * rig.glow, Color(1.0, 0.92, 0.6, 0.9 * rig.glow))
	# Smoke curling from the broken funnel.
	var fp: Vector2 = rig.shell_xf() * FUNNEL + shake
	for i in range(3):
		var u := fposmod(rig.clock * 0.35 + i / 3.0, 1.0)
		n.draw_circle(fp + Vector2(-20.0 * u + sin(u * 6.0 + i) * 6.0, -70.0 * u) * k, (8.0 + 16.0 * u) * k, Color(0.75, 0.88, 0.9, 0.22 * (1.0 - u)))
	for i in range(3): draw_leg(n, rig, i, 0, tint * Color(1.0, 0.95, 0.92), shake)
	if not claw_behind: draw_claw(n, rig, tint, shake)
	draw_marks(n, rig)

## Its eye stalks, rising from its brow, their black eyes turned to the ship; and its antennae.
static func draw_eyes(n: Node2D, rig: RefCounted, tint: Color, shake: Vector2) -> void:
	var k: float = rig.k
	var bx: Transform2D = rig.body_xf()
	var look: Vector2 = (rig.ship - bx * Vector2(-60, -60)).normalized()
	for i in range(2):
		var root: Vector2 = bx * EYES[i] + shake
		var sway := Vector2(sin(rig.clock * 1.8 + i * 1.3) * 5.0, 0.0) * k
		var top: Vector2 = root + Vector2(-8.0 + 4.0 * i, -46.0 + 6.0 * i) * k + sway + look * 6.0 * k
		var stalk := Color(0.8, 0.3, 0.16) * tint * (0.75 if i == 1 else 1.0)
		n.draw_line(root, top, Color(0.25, 0.06, 0.04), 11.0 * k)
		n.draw_line(root, top, stalk, 7.0 * k)
		n.draw_circle(top, 10.0 * k, Color(0.06, 0.05, 0.07))
		n.draw_circle(top + look * 3.0 * k, 6.0 * k, Color(0.02, 0.02, 0.03))
		n.draw_circle(top + Vector2(-3, -4) * k, 2.6 * k, Color(1, 1, 1, 0.85))
	# Antennae, long and whippy, sweeping ahead of it.
	for i in range(2):
		var base: Vector2 = bx * Vector2(-96, -20 + 12 * i) + shake
		var pts := PackedVector2Array()
		for s in range(8):
			var u := s / 7.0
			pts.append(base + Vector2(-u * 150.0, -u * 60.0 + sin(rig.clock * 2.5 + i * 1.7 + u * 4.0) * 18.0 * u) * k)
		n.draw_polyline(pts, Color(0.85, 0.4, 0.25, 0.9), maxf(1.5, 2.5 * k))

## Its maw: a sea-green glow between its mouthparts (the weak point), grey stone through its super.
static func draw_maw(n: Node2D, rig: RefCounted, shake: Vector2) -> void:
	var k: float = rig.k
	var mp: Vector2 = rig.maw_point() + shake
	var beat := 0.85 + 0.15 * sin(rig.clock * (5.0 + 5.0 * float(rig.dazed())))
	var open := 1.35 if rig.dazed() else 1.0
	var a: float = (1.0 - rig.stone) * (1.0 - rig.hide)
	n.draw_circle(mp, 28.0 * k * beat * open, Color(MAW_COL, 0.25 * a))
	n.draw_circle(mp, 14.0 * k * beat, Color(MAW_COL, 0.9 * a))
	n.draw_circle(mp + Vector2(-4, -4) * k, 5.0 * k, Color(0.9, 1.0, 0.96, 0.9 * a))
	CombatArt.stone_core(n, mp, 15.0 * k, rig.stone)

## The gunports along its side, lit as it readies a broadside.
static func draw_ports(n: Node2D, rig: RefCounted, shake: Vector2) -> void:
	if rig.ports_lit <= 0.0: return
	var k: float = rig.k
	for i in range(PORTS.size()):
		var lit := clampf(rig.ports_lit * 4.0 - (3 - i), 0.0, 1.0)
		if lit <= 0.0: continue
		var p: Vector2 = rig.port_point(i) + shake
		n.draw_circle(p, 16.0 * k * lit, Color(1.0, 0.55, 0.2, 0.35 * lit))
		n.draw_circle(p, 7.0 * k * lit, Color(1.0, 0.9, 0.5, 0.9 * lit))

## The marks: the crush's reticle and path, the gun's line, the broadside's lanes, the charge's
## band and the FULL BROADSIDE's rows.
static func draw_marks(n: Node2D, rig: RefCounted) -> void:
	var sand := Color("e8b87f")
	var foam := Color("a5e8df")
	if rig.phase in ["breaker_lift","breaker_slam"]:
		var y := GROUND-WAVE_H
		n.draw_dashed_line(Vector2(rig.left_x,y),Vector2(rig.claw_point().x,y),Color(sand,0.7),2,18)
		for i in 8:
			var x: float = rig.left_x+50+i*96
			n.draw_polyline(PackedVector2Array([Vector2(x+9,y+25),Vector2(x,y+33),Vector2(x+9,y+41)]),sand,2)
	if rig.phase == "breaker_wave":
		var x: float = rig.wave_x
		var crest := PackedVector2Array([Vector2(x-52,GROUND),Vector2(x-40,GROUND-42),Vector2(x-26,GROUND-91),Vector2(x-38,GROUND-135),Vector2(x-48,GROUND-WAVE_H),Vector2(x-14,GROUND-146),Vector2(x+10,GROUND-115),Vector2(x+27,GROUND-62),Vector2(x+52,GROUND)])
		n.draw_colored_polygon(crest,Color(0.13,0.61,0.64,0.87))
		n.draw_polyline(crest,foam,4,true)
		for j in 3:
			var p := Vector2(x-32+j*14,GROUND-36-j*21)
			n.draw_line(p,p+Vector2(5,-18),Color(foam,0.7),3)
	if rig.phase == "hook_aim":
		var tint := Color.WHITE if rig.timer >= 0.64 else sand
		n.draw_dashed_line(rig.claw_point(),rig.aim,Color(tint,0.65),2,16)
		n.draw_arc(rig.aim,HOOK_RADIUS,0,TAU,24,tint,3)
	if rig.phase in ["hook_out","hook_reel"]:
		n.draw_dashed_line(rig.claw_point(),rig.hook,Color("8ca6ad"),3,7)
		var axis: Vector2 = (rig.aim-rig.cast_from).normalized()
		var h: Vector2 = rig.hook
		var crossbar := axis.orthogonal()*21.0
		n.draw_line(h-axis*21,h+axis*17,Color("d3c4a9"),7,true)
		n.draw_polyline(PackedVector2Array([h+crossbar-axis*7,h+crossbar,h+axis*17,h-crossbar,h-crossbar-axis*7]),sand,6,true)
	for i in rig.mine_x.size():
		var x: float = rig.mine_x[i]
		if rig.phase == "hoist_tell":
			n.draw_dashed_line(Vector2(x,GROUND),Vector2(x,rig.top_y),Color(foam,0.46),2,13)
			n.draw_arc(Vector2(x,GROUND),MINE_RADIUS,PI,TAU,20,foam,3)
		elif rig.phase == "hoist_rise":
			var m: Vector2 = rig.mine_point(i)
			n.draw_line(m+Vector2(0,18),m+Vector2(4,45),Color("77796a"),2)
			n.draw_circle(m,MINE_RADIUS-4,Color("273b41"))
			n.draw_arc(m,MINE_RADIUS-4,0,TAU,20,sand,3)
			for j in 6:
				var dir := Vector2.from_angle(j*TAU/6+rig.clock)
				n.draw_line(m+dir*16,m+dir*MINE_RADIUS,sand,4)
			n.draw_circle(m+Vector2(-4,-4),5,Color("ffac5f"))
	for r in rig.rows:
		draw_row(n, rig, r)
	for g in rig.ghosts:
		for y in ghost_bands(g): draw_ghost_band(n, rig, g, y)
	for g in rig.ghosts:
		if float(g.t) >= GHOST_TELL:
			for y in ghost_bands(g): draw_ghost_ship(n, rig, g, y)

## (sf182) A GHOST SHIP band: marked red (edges white once it locks, chevrons the way it will sail)
## until its ship has sailed past each part of it.
static func draw_ghost_band(n: Node2D, rig: RefCounted, g: Dictionary, y: float) -> void:
	var t: float = g.t
	var lx: float = rig.left_x
	var rx: float = rig.right_x
	var h := GHOST_H * 0.5
	var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
	# The part still ahead of the ship (all of it while it is marked).
	var a := lx
	var b := rx
	if t >= GHOST_TELL:
		var x: float = rig.ghost_x(g)
		if float(g.dir) < 0.0: b = minf(rx, x + GHOST_LEN * 0.5)
		else: a = maxf(lx, x - GHOST_LEN * 0.5)
	if b <= a: return
	n.draw_rect(Rect2(a, y - h + 4.0, b - a, (h - 4.0) * 2.0), Color(RED, 0.08 + 0.07 * blink + 0.08 * clampf(t / GHOST_TELL, 0.0, 1.0)))
	var locked := t >= GHOST_TELL - GHOST_LOCK
	var ec := Color(1, 1, 1, 0.8) if locked else Color(RED, 0.8)
	n.draw_line(Vector2(a, y - h + 4.0), Vector2(b, y - h + 4.0), ec, 2.5)
	n.draw_line(Vector2(a, y + h - 4.0), Vector2(b, y + h - 4.0), ec, 2.5)
	if t < GHOST_TELL:
		var dirx: float = g.dir
		var j := 120.0
		while j < (b - a) - 60.0:
			var cx := (b - j) if dirx < 0.0 else (a + j)
			n.draw_polyline(PackedVector2Array([Vector2(cx - 12.0 * dirx, y - 16), Vector2(cx, y), Vector2(cx - 12.0 * dirx, y + 16)]), Color(1, 1, 1, 0.55), 3.0)
			j += 260.0

## (sf182) The ghost ship: a spectral galleon, see-through and glowing sea-green, its tattered sails
## streaming, its gunports burning, mist trailing behind it. It faces the way it sails.
static func draw_ghost_ship(n: Node2D, rig: RefCounted, g: Dictionary, y: float) -> void:
	var x: float = rig.ghost_x(g)
	var d: float = g.dir
	var c: float = rig.clock
	var L := GHOST_LEN
	var bob := sin(c * 3.0 + y * 0.01) * 4.0
	var base := y + GHOST_H * 0.5 - 30.0 + bob
	var glow := 0.75 + 0.25 * sin(c * 7.0)
	# Mist trailing behind.
	for i in range(6):
		var u := fposmod(c * 0.9 + i / 6.0, 1.0)
		var mx := x - d * (L * 0.5 + 30.0 + u * 160.0)
		n.draw_circle(Vector2(mx, base - 10.0 + sin(u * 8.0 + i) * 10.0), 18.0 + 26.0 * u, Color(GHOST_COL, 0.16 * (1.0 - u)))
	# The hull: a long curved galleon, high at the stern, the bow pointing the way it sails.
	var hull := PackedVector2Array()
	var bow := x + d * L * 0.5
	var stern := x - d * L * 0.5
	hull.append(Vector2(bow + d * 20.0, base - 34.0))
	hull.append(Vector2(bow - d * 30.0, base + 4.0))
	hull.append(Vector2(x, base + 22.0))
	hull.append(Vector2(stern + d * 40.0, base + 14.0))
	hull.append(Vector2(stern, base - 30.0))
	hull.append(Vector2(stern + d * 10.0, base - 56.0))
	hull.append(Vector2(stern + d * 90.0, base - 52.0))
	hull.append(Vector2(stern + d * 100.0, base - 26.0))
	hull.append(Vector2(bow - d * 40.0, base - 26.0))
	# (A dark veil under it, so the pale ghost stands out on the sea-green water.)
	var veil := PackedVector2Array()
	for q in hull: veil.append(q + Vector2(0, 6))
	n.draw_colored_polygon(veil, Color(0.01, 0.05, 0.08, 0.55))
	n.draw_colored_polygon(hull, Color(0.62, 1.0, 0.9, 0.38))
	var outline := hull.duplicate()
	outline.append(hull[0])
	n.draw_polyline(outline, Color(GHOST_COL, 0.35), 9.0, true)
	n.draw_polyline(outline, Color(0.88, 1.0, 0.96, 0.95 * glow), 3.0, true)
	# Planks and gunports.
	n.draw_line(Vector2(stern + d * 30.0, base - 6.0), Vector2(bow - d * 50.0, base - 6.0), Color(GHOST_COL, 0.35), 2.0)
	for i in range(6):
		var px := stern + d * (70.0 + i * (L - 150.0) / 5.0)
		n.draw_rect(Rect2(px - 8.0, base - 20.0, 16.0, 11.0), Color(GHOST_COL, 0.55 + 0.4 * glow))
	# Three masts with tattered sails streaming back.
	for m in range(3):
		var mx2 := x + d * (L * (0.25 - m * 0.25))
		var top := base - 26.0 - (GHOST_H - 40.0) * (0.85 if m == 1 else 0.72)
		n.draw_line(Vector2(mx2, base - 26.0), Vector2(mx2, top), Color(0.02, 0.06, 0.09, 0.5), 6.0)
		n.draw_line(Vector2(mx2, base - 26.0), Vector2(mx2, top), Color(0.85, 1.0, 0.95, 0.9), 3.0)
		for sl in range(2):
			var sy0 := top + 8.0 + sl * (base - 34.0 - top) * 0.5
			var sy1 := sy0 + (base - 34.0 - top) * 0.42
			var flap := sin(c * 5.0 + m + sl) * 8.0
			var sail := PackedVector2Array([Vector2(mx2 - d * 4.0, sy0), Vector2(mx2 - d * (46.0 + flap), sy0 + 6.0), Vector2(mx2 - d * (54.0 - flap), sy1 - 4.0), Vector2(mx2 - d * 30.0, sy1 + 4.0), Vector2(mx2 - d * 18.0, sy1 - 6.0), Vector2(mx2 - d * 4.0, sy1)])
			n.draw_colored_polygon(sail, Color(0.02, 0.06, 0.09, 0.35))
			n.draw_colored_polygon(sail, Color(0.82, 1.0, 0.94, 0.3))
			var so := sail.duplicate()
			so.append(sail[0])
			n.draw_polyline(so, Color(0.85, 1.0, 0.95, 0.8), 2.0, true)
	# A lantern at the stern and a pale flag.
	n.draw_circle(Vector2(stern + d * 50.0, base - 66.0), 7.0, Color(0.85, 1.0, 0.7, 0.9 * glow))
	n.draw_circle(Vector2(stern + d * 50.0, base - 66.0), 16.0, Color(GHOST_COL, 0.25 * glow))

## A FULL BROADSIDE row: marked red until its ball has passed (the clear one edged in mint).
static func draw_row(n: Node2D, rig: RefCounted, r: Dictionary) -> void:
	var y: float = r.y
	var h: float = r.half
	var t: float = r.t
	var lx: float = rig.left_x
	var rx: float = rig.right_x
	if r.safe:
		var fade := clampf((ROW_TELL + 0.6 - t) / 0.3, 0.0, 1.0) * clampf(t / 0.2, 0.0, 1.0)
		for sgn in [1.0, -1.0]:
			n.draw_line(Vector2(lx, y + (h - 4.0) * sgn), Vector2(rx, y + (h - 4.0) * sgn), Color(0.5, 1.0, 0.75, 0.8 * fade), 3.0)
		return
	var s := row_ball(r)
	var x: float = rx - s
	var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
	if x > lx:
		var right := minf(rx, x)
		n.draw_rect(Rect2(lx, y - h + 6.0, right - lx, (h - 6.0) * 2.0), Color(RED, 0.1 + 0.08 * blink + 0.1 * clampf(t / ROW_TELL, 0.0, 1.0)))
		if t < ROW_TELL + 0.1:
			var ec := Color(1, 1, 1, 0.75) if t >= ROW_TELL - 0.3 else Color(RED, 0.75)
			n.draw_line(Vector2(lx, y - h + 6.0), Vector2(right, y - h + 6.0), ec, 2.0)
			n.draw_line(Vector2(lx, y + h - 6.0), Vector2(right, y + h - 6.0), ec, 2.0)
			if t < ROW_TELL:
				var j := 140.0
				while j < right - lx - 40.0:
					var cx := right - j
					n.draw_polyline(PackedVector2Array([Vector2(cx + 10, y - 12), Vector2(cx, y), Vector2(cx + 10, y + 12)]), Color(1, 1, 1, 0.5), 2.5)
					j += 330.0
	if s > -60.0 and x > lx - 60.0:
		# The ball and its smoke trail.
		for i in range(4):
			n.draw_circle(Vector2(x + 30.0 + i * 26.0, y + sin(i * 2.0 + t * 9.0) * 4.0), 16.0 - i * 2.0, Color(0.8, 0.86, 0.88, 0.3 - i * 0.06))
		n.draw_circle(Vector2(x, y), 22.0, Color(0.1, 0.1, 0.12))
		n.draw_circle(Vector2(x - 6, y - 7), 7.0, Color(0.55, 0.58, 0.6))
		n.draw_circle(Vector2(x, y), 26.0, Color(1.0, 0.55, 0.2, 0.25))

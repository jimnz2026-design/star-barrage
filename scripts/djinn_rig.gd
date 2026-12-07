extends RefCounted
## The Pyre Djinn of the Glass Sea. Painted glass and brass plates ride the
## same shoulder pivots as its casts. The plume, core and crown move in 2D.
## Weak point: the ruby heart in its medallion, open all fight except through its super attack;
## double damage while it reels, scorched by its own returned fire.
##
## Its mechanic is RETURN FIRE: its great fire orbs can be shot. A player shot that meets one bats
## it back: it turns gold and flies home to its heart (a big hit, and it reels). From sector 2 it
## swats some back again, faster, so the ship must return them again (a rally).
##
## Entrance, "It is summoned" (3.0 s, harmless): its lamp drifts in on the molten glass, smoke pours
## from the spout and it rises out of it, folding its arms open.
## Attacks (every one marked first; every mark turns white when it locks):
##   orb: a fire orb swells on its palm while its line follows the ship, then locks; it hurls it
##     (from sector 3, one from each hand). Shoot it to send it back.
##   scimitar: a blade of fire grows in its hand while a band across the field at the ship's height
##     follows, then locks; it slashes the band with fire (from sector 3 a second band, marked with
##     the first, burns just after it).
##   cinders: it spins, and a spiral of small embers pours from its heart (these cannot
##     be returned).
##   geysers (sector 3+): rings are marked in the glass, one at the ship; molten glass erupts there.
## THREE WISHES (super attack): its heart turns to stone; it rises and grants three wishes, three
## great orbs hurled in turn, swatted back more often. Through its super only its own returned
## wishes can hurt it. Each incoming wish arms in flight or on approaching the ship, then keeps
## its solid gold ring until returned. Hit before then and it shatters into cinders, a fan of them at
## the ship, and the wish is lost. Only the main gun's shots touch a wish (spread shots, a second
## cannon's, clones' and repeat volleys fly through it), so a wall of bullets no longer does it for
## you: keep your gun off it, let it come, then strike. A wish sent home right hits harder.
const Evolution = preload("res://scripts/evolution.gd")
const BODY = preload("res://assets/djinn-body.png")
const ARM_N = preload("res://assets/djinn-arm_near.png")
const ARM_F = preload("res://assets/djinn-arm_far.png")
const LAMP = preload("res://assets/djinn-lamp.png")
## Texture origins in the shared pose space.
const BODY_O := Vector2(-125, -215)
const ARM_N_O := Vector2(-298, -156)
const ARM_F_O := Vector2(36, -156)
const LAMP_O := Vector2(-179, -48)
const SHOULDER_N := Vector2(-80, -46)
const SHOULDER_F := Vector2(80, -50)
const HAND_N := Vector2(-250, -124)
const HAND_F := Vector2(250, -128)
const SPOUT := Vector2(-170, 1)
## Where its lamp floats (from its resting waist), its eyes and heart (body pixels).
const LAMP_AT := Vector2(40, 238)
const EYES := [Vector2(-38, -155)]
const HEART := Vector2(0, -18)
const HEART_R := 16.0

const SCALES := [0.8, 0.84, 0.88, 0.94, 1.0]
const REST := Vector2.ZERO
const ENTER_TIME := 3.0
## orb: the tell (per sector), its lock, speed (per sector), size, how often it swats a returned orb
## back (per sector), how fast a returned orb flies home, and the second orb's delay (sector 3+).
const ORB_TELL := [0.9, 0.9, 0.85, 0.8, 0.75]
const ORB_LOCK := 0.3
const ORB_SPEED := [300.0, 320.0, 340.0, 360.0, 380.0]
const ORB_R := 20.0
const RALLIES := [0, 1, 1, 2, 2]
const RETURN_SPEED := 640.0
const SWAT_GAIN := 1.3
const SECOND_ORB := 0.45
## A returned orb's blow (a share of its health, per sector: it throws more from sector 3) and how
## long it reels after (double damage).
const RETURN_FRAC := [0.04, 0.035, 0.03, 0.02, 0.012]
const SCORCH_T := 1.2
## scimitar: the tell, its lock, how long the band burns, its half-height, the second band's
## offset and delay (sector 3+).
const SLASH_TELL := 0.9
const SLASH_LOCK := 0.3
const SLASH_T := 0.35
const BAND_HALF := 42.0
const BAND_GAP := 170.0
const BAND_DELAY := 0.45
## cinders: how many, over how long, their speed and size.
const CINDERS := 24
const CINDER_T := 1.2
const CINDER_SPEED := 230.0
## How many arms its spiral has (per sector), and the ring of cinders a wish throws off (sector 2+).
const CINDER_ARMS := [2, 2, 3, 3, 3]
const WISH_RING := 12
const CINDER_R := 7.0
## geysers: the tell, its lock, how long they erupt, their radius, how many and how far apart.
const GEYSER_TELL := 0.9
const GEYSER_LOCK := 0.3
const GEYSER_T := 0.5
const GEYSER_R := 60.0
const GEYSERS := 3
const GEYSER_GAP := 220.0
## THREE WISHES: each wish's tell, its size, speed (per sector), its blow (a share of its health)
## and how often it is swatted back (by wish; one more from sector 4).
const WISH_TELL := 0.9
const WISH_R := 30.0
const WISH_SPEED := [320.0, 330.0, 340.0, 360.0, 380.0]
const WISH_FRAC := 0.08
const WISH_RALLIES := [0, 1, 1]
## Arm early near the ship, or after half the aimed flight (at most this many seconds).
const WISH_RIPE := 240.0
const WISH_ARM_MAX := 0.95
const SHATTER_RING := 10
const SHATTER_FAN := 5
const SHATTER_SPEED := 300.0

const RED := Color(1.0, 0.3, 0.25)
const FIRE := Color(1.0, 0.55, 0.15)
const GOLDEN := Color(1.0, 0.86, 0.45)
const HIGH := Color(1.08, 0.94, 0.9)
const PLUME = preload("res://assets/djinn-plume.png")
const PLUME_STEPS := 24
const RUBY := [Vector2(-15, -6), Vector2(-5, -16), Vector2(9, -13), Vector2(16, -2), Vector2(4, 17), Vector2(-12, 10)]
const RUBY_COLORS := [Color("#ee4664"), Color("#ffa487"), Color("#fe625c"), Color("#b3183f"), Color("#871235"), Color("#d92b50")]
var plume_outer := PackedVector2Array()
var plume_uv := PackedVector2Array()
var plume_indices := PackedInt32Array()

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
var hurt := 0.0
var super_on := false
var stone := 0.0
## Pose: its waist (body pivot), how high its arms are raised (near, far), a lean, a spin.
var waist := Vector2.ZERO
var raise_n := 0.0
var raise_f := 0.0
var lean := 0.0
var spin := 0.0
var rise := 0.0
var scorch := 0.0
var swat_t := 0.0
## Hazards.
var orbs: Array = []
var aim := Vector2.ZERO
var aim2 := Vector2.ZERO
var held := 0
var bands: Array = []
var cinders: Array = []
var cinder_t := -1.0
var geysers: Array = []
## THREE WISHES: the wishes made so far, and a wish swelling over its head.
var wishes := 0
var wish_tell := -1.0
## (sf137) A wish just shattered: its flash (s left) and where.
var shattered := 0.0
var shatter_at := Vector2.ZERO
## (Its "shatter" event, raised on its next step: shatter() runs from the game's bullets.)
var shatter_new := false
## (Its "wish" event, raised on its next step: wish_begin runs from the game's super plan.)
var wish_new := false
## Blows to deal (returned orbs that reached its heart): {"frac", "wish"}; the game takes them.
var struck: Array = []
var ship := Vector2.ZERO
var left_x := -1000.0
var right_x := 280.0
var top_y := -251.0
var bottom_y := 333.0
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 1818
	plume_outer.resize(PLUME_STEPS * 2)
	plume_uv.resize(PLUME_STEPS * 2)
	for i in PLUME_STEPS:
		var v := float(i) / (PLUME_STEPS - 1)
		plume_uv[i] = Vector2(0, v)
		var j := 2 * PLUME_STEPS - i - 1
		plume_uv[j] = Vector2(1, v)
		if i < PLUME_STEPS - 1:
			plume_indices.append_array(PackedInt32Array([i, j, i + 1, j, j - 1, i + 1]))

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]
	waist = REST + Vector2(0.0, 220.0)

func st() -> int:
	return clampi(stage, 1, 5) - 1

## --- pose ----------------------------------------------------------------------------------
func body_xf() -> Transform2D:
	var sway := sin(clock * 1.3) * 0.02
	return Transform2D(lean + sway + sin(spin) * 0.06, Vector2(k, k), 0.0, waist)

func arm_xf(near: bool) -> Transform2D:
	var sh := SHOULDER_N if near else SHOULDER_F
	var r: float = raise_n if near else raise_f
	# Raised: the arm swings up (its hand over its shoulder); lowered: out at its side.
	var a := (0.55 - r * 0.9) * (1.0 if near else -1.0) + (sin(clock * 2.0) * 0.04 if near else -sin(clock * 2.2) * 0.04)
	if near and swat_t > 0.0: a -= sin(swat_t / 0.3 * PI) * 0.9
	return body_xf() * Transform2D(0.0, sh) * Transform2D(a, Vector2.ZERO) * Transform2D(0.0, -sh)

func lamp_xf() -> Transform2D:
	return Transform2D(sin(clock * 0.9) * 0.03, Vector2(k, k), 0.0, REST + LAMP_AT * k + Vector2(0.0, sin(clock * 1.1) * 3.0))

func hand_point(near: bool) -> Vector2:
	return arm_xf(near) * ((HAND_N if near else HAND_F) + Vector2(0, -14))

func eye_point(i: int) -> Vector2:
	return body_xf() * EYES[i]

func heart_point() -> Vector2:
	return body_xf() * HEART

func spout_point() -> Vector2:
	return lamp_xf() * SPOUT

func crown_point() -> Vector2:
	return body_xf() * Vector2(0, -200)

## --- state ---------------------------------------------------------------------------------
func active() -> bool:
	return phase != "enter"

func pace() -> float:
	return 0.8 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	return maxf(0.6, 1.4 - 0.12 * stage) * pace() * 0.85

func weak_point() -> Vector2:
	return heart_point()

func weak_radius() -> float:
	return HEART_R * k

## Reeling, scorched by its own returned fire.
func dazed() -> bool:
	return scorch > 0.0

func core_open() -> bool:
	return active() and not super_on

func exposed() -> bool:
	return core_open()

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not core_open(): return false
	var c := heart_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

func next_attack() -> String:
	var order: Array = ["orb", "scimitar", "cinders", "orb"]
	if stage == 2: order = ["orb", "cinders", "scimitar", "orb"]
	elif stage >= 3 and stage < 5: order = ["orb", "geysers", "scimitar", "orb", "cinders"]
	elif stage >= 5: order = ["orb", "geysers", "cinders", "orb", "scimitar"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

## (sf89) A super attack is due: it drops what it is doing (what is already out keeps going).
func cut_short() -> void:
	match phase:
		"orb_tell", "slash_tell", "slash", "cinders", "geyser_tell", "geyser":
			held = 0
			bands.clear()
			geysers.clear()
			cinder_t = -1.0
			begin("recover")

func orb_tell() -> float:
	return float(ORB_TELL[st()]) * pace()

func rest() -> Vector2:
	return REST + Vector2(0.0, sin(clock * 1.1) * 4.0 - rise * 20.0)

func clamp_play(p: Vector2, margin: float = 40.0) -> Vector2:
	return Vector2(clampf(p.x, left_x + margin, right_x - margin), clampf(p.y, top_y + margin, bottom_y - margin))

## --- behaviour -----------------------------------------------------------------------------
func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	if wish_new:
		wish_new = false
		events.append("wish")
	if shatter_new:
		shatter_new = false
		events.append("shatter")
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 79.0 - entity_pos.y
	bottom_y = 663.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	scorch = maxf(0.0, scorch - delta)
	swat_t = maxf(0.0, swat_t - delta)
	update_orbs(delta)
	update_hazards(delta)
	var want_n := 0.0
	var want_f := 0.0
	match phase:
		"enter":
			enter(delta)
			want_n = clampf((timer - 1.6) / 1.0, 0.0, 1.0) * 0.5
			want_f = want_n
		"idle":
			waist = waist.lerp(rest(), minf(1.0, delta * 4.0))
			if timer >= 0.0 and not super_on:
				match next_attack():
					"orb":
						held = 2 if stage >= 3 else 1
						aim = clamp_play(ship, 30.0)
						aim2 = aim
						begin("orb_tell")
					"scimitar":
						bands = [{"y": clampf(ship.y, top_y + BAND_HALF, bottom_y - BAND_HALF), "t": -SLASH_TELL * pace(), "lead": true}]
						if stage >= 3:
							var off := BAND_GAP if ship.y < (top_y + bottom_y) * 0.5 else -BAND_GAP
							bands.append({"y": clampf(ship.y + off, top_y + BAND_HALF, bottom_y - BAND_HALF), "t": -SLASH_TELL * pace() - BAND_DELAY, "lead": false})
						begin("slash_tell")
					"cinders":
						cinder_t = 0.0
						begin("cinders")
					"geysers":
						set_geysers()
						begin("geyser_tell")
		"orb_tell":
			# An orb swells on its palm (two from sector 3) while its line follows the ship, then locks.
			want_n = 1.0
			want_f = 1.0 if held >= 2 else 0.2
			if timer < orb_tell() - ORB_LOCK: aim = aim.lerp(clamp_play(ship, 30.0), minf(1.0, delta * 8.0))
			if timer >= orb_tell():
				throw_orb(hand_point(true), aim, false)
				if held >= 2:
					aim2 = aim
					begin("orb_second")
				else:
					held = 0
					begin("recover")
		"orb_second":
			want_f = 1.0
			want_n = 0.4
			if timer < SECOND_ORB - 0.2: aim2 = aim2.lerp(clamp_play(ship, 30.0), minf(1.0, delta * 8.0))
			if timer >= SECOND_ORB:
				throw_orb(hand_point(false), aim2, false)
				held = 0
				begin("recover")
		"slash_tell":
			# A blade of fire grows in its hand; the band follows the ship, then locks.
			want_n = 1.0
			for b in bands:
				b.t = float(b.t) + delta
				if float(b.t) < -SLASH_LOCK and bool(b.lead): b.y = lerpf(float(b.y), clampf(ship.y, top_y + BAND_HALF, bottom_y - BAND_HALF), minf(1.0, delta * 8.0))
			# (The second band keeps its distance from the first while they follow.)
			if bands.size() > 1 and float(bands[1].t) < -SLASH_LOCK - BAND_DELAY:
				var off2 := BAND_GAP if float(bands[0].y) < (top_y + bottom_y) * 0.5 else -BAND_GAP
				bands[1].y = clampf(float(bands[0].y) + off2, top_y + BAND_HALF, bottom_y - BAND_HALF)
			if float(bands[0].t) >= 0.0:
				events.append("slash")
				begin("slash")
		"slash":
			want_n = 0.2
			lean = lerpf(lean, -0.12, minf(1.0, delta * 10.0))
			for b in bands:
				var was := float(b.t)
				b.t = was + delta
				if was < 0.0 and float(b.t) >= 0.0 and not bool(b.lead): events.append("slash")
			bands = bands.filter(func(b): return float(b.t) < SLASH_T)
			if bands.is_empty(): begin("recover")
		"cinders":
			# It spins; a spiral of embers pours from its heart.
			want_n = 0.7
			want_f = 0.7
			spin += delta * 9.0
			if timer >= CINDER_T:
				cinder_t = -1.0
				begin("recover")
		"geyser_tell":
			want_n = 0.6
			want_f = 0.6
			if timer < GEYSER_TELL * pace() - GEYSER_LOCK: set_geysers(delta)
			for g in geysers: g.t = timer - GEYSER_TELL * pace()
			if timer >= GEYSER_TELL * pace():
				events.append("geysers")
				begin("geyser")
		"geyser":
			for g in geysers: g.t = timer
			if timer >= GEYSER_T:
				geysers.clear()
				begin("recover")
		"recover":
			waist = waist.lerp(rest(), minf(1.0, delta * 6.0))
			if timer >= 0.5: begin("idle", idle_time())
	if wish_tell >= 0.0: update_wish(delta)
	shattered = maxf(0.0, shattered - delta)
	if super_on or wish_tell >= 0.0:
		want_n = maxf(want_n, 0.9)
		want_f = maxf(want_f, 0.9)
	if phase != "enter":
		waist = waist.lerp(rest(), minf(1.0, delta * 3.0))
	raise_n = lerpf(raise_n, want_n, minf(1.0, delta * 8.0))
	raise_f = lerpf(raise_f, want_f, minf(1.0, delta * 8.0))
	if phase != "slash": lean = lerpf(lean, 0.0, minf(1.0, delta * 5.0))
	if phase != "cinders": spin = lerpf(spin, roundf(spin / TAU) * TAU, minf(1.0, delta * 6.0))
	rise = move_toward(rise, 1.0 if super_on else 0.0, delta * 1.5)
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)

## --- the orbs --------------------------------------------------------------------------------
func throw_orb(from: Vector2, at: Vector2, wish: bool) -> void:
	var speed: float = WISH_SPEED[st()] if wish else ORB_SPEED[st()]
	var rallies: int = RALLIES[st()]
	if wish:
		rallies = int(WISH_RALLIES[clampi(wishes - 1, 0, 2)]) + (1 if stage >= 4 else 0)
	var o := {"p": from, "v": (at - from).normalized() * speed, "state": "out", "r": WISH_R if wish else ORB_R, "rallies": rallies, "speed": speed, "wish": wish, "t": 0.0, "dead": false}
	if wish: start_wish_pass(o, at)
	orbs.append(o)
	events.append("throw")
	if wish and stage >= 2:
		# A wish throws off a ring of cinders as it goes.
		var spin0 := rng.randf() * TAU
		for j in range(WISH_RING):
			cinders.append({"p": from, "v": Vector2.from_angle(spin0 + j * TAU / WISH_RING) * CINDER_SPEED * 0.8})

## A player shot from `from` to `to` (local): does it meet an orb flying at the ship? It bats it back.
## (sf137) `primary`: a shot from the main gun (not a spread shot, a second cannon's, a clone's or a
## repeat volley's): only those touch a wish; the rest fly through it.
func parry(from: Vector2, to: Vector2, primary: bool = true) -> bool:
	for o in orbs:
		if o.state != "out" or o.dead: continue
		if bool(o.wish) and not primary: continue
		var c: Vector2 = o.p
		if Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < float(o.r) + 6.0:
			if bool(o.wish) and not ripe(o):
				shatter(o)
				return true
			o.state = "back"
			o.v = (heart_point() - c).normalized() * RETURN_SPEED
			o.t = 0.0
			events.append("parry")
			return true
	return false

func start_wish_pass(o: Dictionary, target: Vector2) -> void:
	o.arm_left = minf(WISH_ARM_MAX, Vector2(o.p).distance_to(target) * 0.5 / float(o.speed))
	if Vector2(o.p).distance_to(ship) <= WISH_RIPE * k: o.arm_left = 0.0

func ripe(o: Dictionary) -> bool:
	return float(o.arm_left) <= 0.0

## A wish struck too soon: it bursts into cinders (a ring, and a fan at the ship) and is lost.
func shatter(o: Dictionary) -> void:
	o.dead = true
	var c: Vector2 = o.p
	var spin0 := rng.randf() * TAU
	for j in range(SHATTER_RING):
		cinders.append({"p": c, "v": Vector2.from_angle(spin0 + j * TAU / SHATTER_RING) * SHATTER_SPEED * 0.8})
	var aim := (ship - c).angle()
	for j in range(SHATTER_FAN):
		cinders.append({"p": c, "v": Vector2.from_angle(aim + (j - (SHATTER_FAN - 1) * 0.5) * 0.16) * SHATTER_SPEED})
	shattered = 0.35
	shatter_at = c
	shatter_new = true

## An orb flying at the ship that has reached it (local `p`, `pad`): it bursts. Returns the orb, or {}.
func orb_at(p: Vector2, pad: float) -> Dictionary:
	for o in orbs:
		if o.state == "out" and not o.dead and p.distance_to(Vector2(o.p)) < float(o.r) + pad:
			o.dead = true
			return o
	return {}

func update_orbs(delta: float) -> void:
	for o in orbs:
		if o.dead: continue
		o.t = float(o.t) + delta
		if o.state == "back":
			# Home to its heart (wherever it has moved).
			var to_heart: Vector2 = heart_point() - Vector2(o.p)
			o.v = Vector2(o.v).lerp(to_heart.normalized() * RETURN_SPEED, minf(1.0, delta * 6.0))
			if to_heart.length() < weak_radius() + float(o.r) + 30.0 * k:
				if int(o.rallies) > 0:
					# It swats it back at the ship, faster.
					o.rallies = int(o.rallies) - 1
					o.speed = float(o.speed) * SWAT_GAIN
					o.state = "out"
					o.v = (ship - Vector2(o.p)).normalized() * float(o.speed)
					o.t = 0.0
					if bool(o.wish): start_wish_pass(o, ship)
					swat_t = 0.3
					events.append("swat")
				else:
					o.dead = true
					# (The game deals the blow, then sets it reeling: scorch.)
					struck.append({"frac": WISH_FRAC if bool(o.wish) else float(RETURN_FRAC[st()]), "wish": bool(o.wish), "at": Vector2(o.p)})
					events.append("struck")
		o.p = Vector2(o.p) + Vector2(o.v) * delta
		if bool(o.wish) and o.state == "out" and not ripe(o):
			o.arm_left = maxf(0.0, float(o.arm_left) - delta)
			if Vector2(o.p).distance_to(ship) <= WISH_RIPE * k: o.arm_left = 0.0
	orbs = orbs.filter(func(o): return not o.dead and Vector2(o.p).x > left_x - 80.0 and Vector2(o.p).x < right_x + 80.0 and Vector2(o.p).y > top_y - 80.0 and Vector2(o.p).y < bottom_y + 80.0)

## --- the other hazards ------------------------------------------------------------------------
func set_geysers(delta: float = 1.0) -> void:
	var c := clamp_play(ship, 60.0)
	var spots: Array = [c]
	var dirs := [Vector2(-1, -0.6), Vector2(-0.4, 1), Vector2(1, -0.3), Vector2(0.2, -1)]
	for d in dirs:
		if spots.size() >= GEYSERS: break
		var p := clamp_play(c + Vector2(d).normalized() * GEYSER_GAP, 60.0)
		if p.x < right_x - 360.0 and spots.all(func(q): return p.distance_to(q) > GEYSER_R * 2.4): spots.append(p)
	if geysers.is_empty():
		for p in spots: geysers.append({"p": p, "t": -9.0})
	else:
		for i in range(mini(spots.size(), geysers.size())): geysers[i].p = Vector2(geysers[i].p).lerp(spots[i], minf(1.0, delta * 8.0))

func update_hazards(delta: float) -> void:
	if cinder_t >= 0.0:
		var was := cinder_t
		cinder_t += delta
		var n_was := int(was / CINDER_T * CINDERS)
		var n_now := mini(CINDERS, int(cinder_t / CINDER_T * CINDERS))
		for i in range(n_was, n_now):
			var arms: int = CINDER_ARMS[st()]
			for arm in range(arms):
				var a: float = float(i) / CINDERS * TAU * 1.5 + float(arm) * TAU / arms + PI
				cinders.append({"p": heart_point(), "v": Vector2.from_angle(a) * CINDER_SPEED})
	for c in cinders:
		c.p = Vector2(c.p) + Vector2(c.v) * delta
	cinders = cinders.filter(func(c): return Vector2(c.p).x > left_x - 30.0 and Vector2(c.p).x < right_x + 30.0 and Vector2(c.p).y > top_y - 30.0 and Vector2(c.p).y < bottom_y + 30.0)

## --- THREE WISHES ----------------------------------------------------------------------------
## The game's super plan grants a wish: a great orb swells over its head, then it hurls it.
func wish_begin() -> void:
	wishes += 1
	wish_tell = 0.0
	wish_new = true

func update_wish(delta: float) -> void:
	wish_tell += delta
	if wish_tell >= WISH_TELL:
		wish_tell = -1.0
		throw_orb(wish_point(), clamp_play(ship, 30.0), true)

func wish_point() -> Vector2:
	return body_xf() * Vector2(-150, -200)

func end_wishes() -> void:
	wish_tell = -1.0
	wishes = 0
	orbs = orbs.filter(func(o): return not bool(o.wish))

## --- contact -------------------------------------------------------------------------------
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	var lp := body_xf().affine_inverse() * p
	var pk := pad / k
	if Vector2(lp.x / 92.0, (lp.y + 10.0) / 80.0).length() < 1.0 + pk / 80.0: return true
	if Vector2(lp.x / 44.0, (lp.y + 140.0) / 54.0).length() < 1.0 + pk / 44.0: return true
	return false

## Does anything of it hurt a ship at local `p`? (Its orbs are dealt by the game: orb_at.)
func hurts(p: Vector2, pad: float) -> bool:
	if not active(): return false
	if body_hit(p, pad): return true
	for b in bands:
		if float(b.t) >= 0.0 and float(b.t) < SLASH_T and absf(p.y - float(b.y)) < BAND_HALF + pad: return true
	for c in cinders:
		if p.distance_to(Vector2(c.p)) < CINDER_R + pad: return true
	for g in geysers:
		if float(g.t) >= 0.0 and float(g.t) < GEYSER_T and p.distance_to(Vector2(g.p)) < GEYSER_R + pad: return true
	return false

## For the autopilot: how dangerous local point `c` is (an orb is only a danger once it is close:
## until then the autopilot lines up to shoot it back).
func threat(c: Vector2) -> float:
	var d := 0.0
	if body_hit(c, 34.0): d += 3.0
	for o in orbs:
		if o.state != "out": continue
		var rel: Vector2 = c - Vector2(o.p)
		var v: Vector2 = Vector2(o.v).normalized()
		# (sf137) A wish close enough to send back is met, not dodged (until the last moment).
		if bool(o.wish) and ripe(o) and rel.length() > 90.0: continue
		if rel.length() < 170.0 and rel.dot(v) > -20.0 and absf(rel.cross(v)) < float(o.r) + 30.0: d += 4.0
	for b in bands:
		if absf(c.y - float(b.y)) < BAND_HALF + 34.0: d += 5.0 if float(b.t) > -0.6 else 2.0
	for cd in cinders:
		var rel2: Vector2 = c - Vector2(cd.p)
		var v2: Vector2 = Vector2(cd.v).normalized()
		if rel2.length() < 200.0 and rel2.dot(v2) > -10.0 and absf(rel2.cross(v2)) < CINDER_R + 30.0: d += 3.0
	for g in geysers:
		if c.distance_to(Vector2(g.p)) < GEYSER_R + 36.0: d += 5.0
	return d

## For the autopilot: the height to line up on to shoot back the nearest orb flying at the ship
## (local), or INF when there is none worth meeting.
func orb_line(p: Vector2) -> float:
	var best := INF
	var best_d := INF
	# (sf137) A wish on its way home that it will swat back: get off the line from its heart, so
	# the swatted wish comes in at an angle instead of straight down the stream (and shattering).
	for o in orbs:
		if bool(o.wish) and o.state == "back" and int(o.rallies) > 0 and not o.dead:
			var hy: float = heart_point().y
			return hy + (150.0 if hy < (top_y + bottom_y) * 0.5 else -150.0)
	for o in orbs:
		if o.state != "out": continue
		var q: Vector2 = o.p
		if q.x < p.x + 160.0: continue
		var dd := q.distance_to(p)
		if dd < best_d:
			best_d = dd
			best = q.y
			# (sf137) A wish still too far to send back: keep the shots off it until it comes close.
			if bool(o.wish) and not ripe(o): best = q.y + (110.0 if q.y < (top_y + bottom_y) * 0.5 else -110.0)
	return best

## --- entrance ------------------------------------------------------------------------------
func enter(delta: float) -> void:
	var t := timer
	# Its lamp drifts in (drawn from lamp_xf, slid by `rise` below), smoke pours from the spout,
	# then it rises out of the smoke.
	var u := smoothstep(0.0, 1.0, clampf((t - 1.0) / 1.6, 0.0, 1.0))
	waist = (REST + Vector2(0.0, 220.0)).lerp(rest(), u)
	if t - delta < 1.0 and t >= 1.0: events.append("smoke")
	if t - delta < 2.4 and t >= 2.4: events.append("eyes")
	if t >= ENTER_TIME:
		events.append("ready")
		begin("idle", idle_time())

## How far its lamp is yet to drift in (the entrance's first second).
func lamp_slide() -> float:
	return 0.0 if phase != "enter" else (1.0 - smoothstep(0.0, 1.0, clampf(timer / 1.0, 0.0, 1.0))) * 520.0

## How much of it has risen out of the smoke (0..1).
func emerged() -> float:
	return 1.0 if phase != "enter" else clampf((timer - 1.0) / 1.4, 0.0, 1.0)

## --- drawing -------------------------------------------------------------------------------
static func part(n: Node2D, xf: Transform2D, tex: Texture2D, origin: Vector2, c: Color, shake: Vector2) -> void:
	n.draw_set_transform_matrix(Transform2D(0.0, shake) * xf)
	n.draw_texture(tex, origin, c)
	n.draw_set_transform(Vector2.ZERO)

static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var tint := Color(1.6, 1.6, 1.6) if flash > 0.0 else Color.WHITE
	var stage: int = rig.stage
	if stage >= 5: tint = tint * HIGH
	if rig.scorch > 0.0: tint = tint * Color(1.25, 0.9, 0.8)
	var shake: Vector2 = Vector2(sin(rig.clock * 57.0), cos(rig.clock * 49.0)) * maxf(rig.hurt, rig.scorch * 0.3) * 4.0
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	var em: float = rig.emerged()
	var lx: Transform2D = Transform2D(0.0, Vector2(rig.lamp_slide(), 0.0)) * rig.lamp_xf()
	draw_marks(n, rig)
	part(n, lx, LAMP, LAMP_O, tint, Vector2.ZERO)
	draw_tail(n, rig, lx, em)
	if em > 0.0:
		var a := Color(1, 1, 1, em)
		if stage >= 5:
			Evolution.aura(n, rig.heart_point(), 320.0 * rig.k, Color(1.0, 0.55, 0.25), rig.clock, grow)
		part(n, rig.arm_xf(false), ARM_F, ARM_F_O, tint * Color(0.82, 0.78, 0.78) * a, shake)
		draw_diadem(n, rig, shake, em, grow)
		part(n, rig.body_xf(), BODY, BODY_O, tint * a, shake)
		draw_eye(n, rig, shake, em)
		draw_heart(n, rig, shake, em)
		part(n, rig.arm_xf(true), ARM_N, ARM_N_O, tint * a, shake)
		draw_held(n, rig)
	draw_shots(n, rig)

## A strip of painted smoke connects the lamp to the waist even as both pivots move.
static func draw_tail(n: Node2D, rig: RefCounted, lx: Transform2D, em: float) -> void:
	var a: Vector2 = lx * SPOUT
	var b: Vector2 = rig.body_xf() * Vector2(-19, 65)
	var reach := smoothstep(0.0, 0.85, em)
	if reach <= 0.001: return
	var sway := sin(rig.clock * 2.0)
	var c1: Vector2 = a + Vector2(-44.0 + 15.0 * sway, -67.0) * rig.k * reach
	var c2: Vector2 = b + Vector2(46.0 + 19.0 * sway, 77.0) * rig.k * reach
	for i in PLUME_STEPS:
		var u := float(i) / (PLUME_STEPS - 1) * reach
		var p := a.bezier_interpolate(c1, c2, b, u)
		var tangent := a.bezier_derivative(c1, c2, b, u)
		var width: float = (2.0 + 16.0 * sin(u * PI) + 8.0 * u) * rig.k
		var side := Vector2(-tangent.y, tangent.x).normalized() * width
		var j := 2 * PLUME_STEPS - i - 1
		rig.plume_outer[i] = p - side
		rig.plume_outer[j] = p + side
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), rig.plume_indices, rig.plume_outer, PackedColorArray(), rig.plume_uv, PackedInt32Array(), PackedFloat32Array(), PLUME.get_rid())

## A single broken brass halo grows into a double astrolabe on the final form.
static func draw_diadem(n: Node2D, rig: RefCounted, shake: Vector2, em: float, grow: float) -> void:
	if rig.stage < 2: return
	n.draw_set_transform_matrix(Transform2D(0, shake) * rig.body_xf())
	var c := Vector2(0, -143)
	var r: float = 66.0 + rig.stage * 3.0
	n.draw_arc(c, r, -2.6, 0.65, 32, Color(Color("#573e39"), em), 6, true)
	n.draw_arc(c, r + 1, -2.6, 0.65, 32, Color(Color("#e3a455"), em), 2, true)
	for i in range(2 + rig.stage):
		var angle := lerpf(-2.55, 0.6, float(i) / (rig.stage + 1))
		var dir := Vector2.from_angle(angle)
		n.draw_line(c + dir * (r - 2), c + dir * (r + 6), Color(Color("#e4b76c"), em), 2, true)
	if rig.stage == 5:
		n.draw_arc(c, r + 8 * grow, -2.15, 0.45, 30, Color(Color("#f5c886"), em * grow), 2, true)
	n.draw_set_transform(Vector2.ZERO)

static func draw_eye(n: Node2D, rig: RefCounted, shake: Vector2, em: float) -> void:
	if rig.phase == "enter" and rig.timer < 2.4: return
	n.draw_set_transform_matrix(Transform2D(0, shake) * rig.body_xf())
	var c: Vector2 = EYES[0]
	n.draw_line(c - Vector2(5, -2), c + Vector2(5, -2), Color(1, 0.86, 0.52, em * (0.8 + 0.2 * sin(rig.clock * 3))), 2.5, true)
	n.draw_set_transform(Vector2.ZERO)

## The ruby fades into the painted breastplate as the super shields the heart.
static func draw_heart(n: Node2D, rig: RefCounted, shake: Vector2, em: float) -> void:
	var amount := (1.0 - float(rig.stone)) * em
	if amount <= 0.01: return
	var xf: Transform2D = Transform2D(0, shake) * rig.body_xf() * Transform2D(0, HEART)
	n.draw_set_transform_matrix(xf)
	n.draw_circle(Vector2.ZERO, 20.0 + 1.5 * sin(rig.clock * 4), Color(1, 0.19, 0.27, 0.23 * amount))
	for i in RUBY.size():
		var face := PackedVector2Array([RUBY[i], RUBY[(i + 1) % RUBY.size()], Vector2(-3,-4)])
		n.draw_colored_polygon(face, Color(RUBY_COLORS[i], amount))
	n.draw_line(Vector2(-10, -7), Vector2(-5, -12), Color(1, 0.9, 0.84, amount), 2.5)
	n.draw_set_transform(Vector2.ZERO)

## What it holds: an orb swelling on its palm, a blade of fire, a wish over its head.
static func draw_held(n: Node2D, rig: RefCounted) -> void:
	var t: float = rig.clock
	if rig.phase == "orb_tell":
		var u: float = clampf(rig.timer / rig.orb_tell(), 0.0, 1.0)
		orb(n, rig.hand_point(true), ORB_R * u, t, false)
		if rig.held >= 2: orb(n, rig.hand_point(false), ORB_R * u, t, false)
	elif rig.phase == "orb_second":
		orb(n, rig.hand_point(false), ORB_R, t, false)
	if rig.phase in ["slash_tell", "slash"]:
		var h: Vector2 = rig.hand_point(true)
		var u2: float = clampf((rig.timer + SLASH_TELL) / SLASH_TELL, 0.0, 1.0) if rig.phase == "slash_tell" else 1.0
		# A curved blade of fire: its back and its edge swept from the hilt to the point.
		var dir := Vector2.from_angle(-2.2 + (1.4 if rig.phase == "slash" else 0.0))
		var perp := dir.orthogonal()
		var L: float = 160.0 * u2 * rig.k
		var back := PackedVector2Array()
		var edge := PackedVector2Array()
		for j in range(9):
			var u := float(j) / 8.0
			var c: Vector2 = h + dir * L * u + perp * (sin(u * PI) * 16.0 + u * u * 26.0) * rig.k
			var w: float = (10.0 * (1.0 - u * u) + 1.0) * rig.k
			back.append(c - perp * w)
			edge.append(c + perp * w)
		edge.reverse()
		var blade := back + edge
		if L > 4.0:
			n.draw_colored_polygon(blade, Color(FIRE, 0.75))
			n.draw_polyline(back, Color(1.0, 0.95, 0.7), 3.0 * rig.k)
		n.draw_circle(h, 9.0 * rig.k, Color(0.95, 0.72, 0.28))
	if rig.wish_tell >= 0.0:
		var u3: float = clampf(rig.wish_tell / WISH_TELL, 0.0, 1.0)
		orb(n, rig.wish_point(), WISH_R * u3, t, false)
		n.draw_arc(rig.wish_point(), WISH_R * 1.6, 0.0, TAU * u3, 32, Color(GOLDEN, 0.8), 3.0)

## A fire orb: red-orange and roiling at the ship; gold-white flying home.
static func orb(n: Node2D, p: Vector2, r: float, t: float, back: bool) -> void:
	if r <= 0.5: return
	var outer := GOLDEN if back else FIRE
	n.draw_circle(p, r * 1.6, Color(outer, 0.25))
	n.draw_circle(p, r, Color(outer, 0.9))
	for i in range(5):
		var a := t * 4.0 + i * TAU / 5.0
		n.draw_circle(p + Vector2.from_angle(a) * r * 0.45, r * 0.38, Color(1.0, 0.4 if not back else 0.95, 0.15 if not back else 0.6, 0.8))
	n.draw_circle(p, r * 0.45, Color(1.0, 0.95, 0.75))

## The marks: the orb's line, the scimitar's bands, the geysers' rings.
static func draw_marks(n: Node2D, rig: RefCounted) -> void:
	var k: float = rig.k
	var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
	if rig.phase == "orb_tell" or rig.phase == "orb_second":
		var lines: Array = []
		if rig.phase == "orb_tell":
			lines.append([rig.hand_point(true), rig.aim, rig.timer >= rig.orb_tell() - ORB_LOCK])
			if rig.held >= 2: lines.append([rig.hand_point(false), rig.aim, rig.timer >= rig.orb_tell() - ORB_LOCK])
		else:
			lines.append([rig.hand_point(false), rig.aim2, rig.timer >= SECOND_ORB - 0.2])
		for ln in lines:
			var a: Vector2 = ln[0]
			var b: Vector2 = ln[1]
			var col := Color(1, 1, 1, 0.85) if bool(ln[2]) else Color(RED, 0.8)
			var d := (b - a).normalized()
			var L := a.distance_to(b)
			var s := 0.0
			while s < L:
				n.draw_line(a + d * s, a + d * minf(s + 16.0, L), col, 2.0)
				s += 30.0
			n.draw_arc(b, ORB_R * 1.4, 0.0, TAU, 24, col, 2.0)
	for band in rig.bands:
		var y: float = band.y
		var tt: float = band.t
		var r := Rect2(Vector2(rig.left_x, y - BAND_HALF), Vector2(rig.right_x - rig.left_x, BAND_HALF * 2.0))
		if tt < 0.0:
			var locked := tt >= -SLASH_LOCK
			var col2 := Color(1, 1, 1, 0.85) if locked else Color(RED, 0.8)
			n.draw_rect(r, Color(RED, 0.08 + 0.05 * blink))
			n.draw_line(r.position, Vector2(r.end.x, r.position.y), col2, 2.0)
			n.draw_line(Vector2(r.position.x, r.end.y), r.end, col2, 2.0)
		else:
			var u := tt / SLASH_T
			n.draw_rect(r, Color(FIRE, 0.55 * (1.0 - u * 0.5)))
			n.draw_rect(r.grow_individual(0, -BAND_HALF * 0.5, 0, -BAND_HALF * 0.5), Color(1.0, 0.9, 0.6, 0.7 * (1.0 - u)))
	for g in rig.geysers:
		var p: Vector2 = g.p
		var gt: float = g.t
		if gt < 0.0:
			var locked2 := gt >= -GEYSER_LOCK
			var col3 := Color(1, 1, 1, 0.85) if locked2 else Color(RED, 0.8)
			n.draw_circle(p, GEYSER_R, Color(RED, 0.1 + 0.06 * blink))
			n.draw_arc(p, GEYSER_R, 0.0, TAU, 32, col3, 2.0)
		else:
			# Molten glass erupts: a spike of glowing glass and spatter.
			var u2 := clampf(gt / GEYSER_T, 0.0, 1.0)
			var h := sin(u2 * PI) * 150.0 * k
			n.draw_circle(p, GEYSER_R, Color(FIRE, 0.5 * (1.0 - u2)))
			n.draw_colored_polygon(PackedVector2Array([p + Vector2(-GEYSER_R * 0.6, 20), p + Vector2(0, -h), p + Vector2(GEYSER_R * 0.6, 20)]), Color(1.0, 0.6, 0.2, 0.9))
			n.draw_colored_polygon(PackedVector2Array([p + Vector2(-GEYSER_R * 0.25, 10), p + Vector2(0, -h * 0.8), p + Vector2(GEYSER_R * 0.25, 10)]), Color(1.0, 0.95, 0.7, 0.9))

## The orbs in flight and the cinders.
static func draw_shots(n: Node2D, rig: RefCounted) -> void:
	for o in rig.orbs:
		var back: bool = o.state == "back"
		var p: Vector2 = o.p
		var d: Vector2 = -Vector2(o.v).normalized()
		for j in range(4):
			n.draw_circle(p + d * (10.0 + j * 9.0), float(o.r) * (0.8 - j * 0.16), Color(GOLDEN if back else FIRE, 0.35 - j * 0.07))
		orb(n, p, float(o.r), rig.clock + float(o.t), back)
		if bool(o.wish):
			# The same readiness check drives both the ring and the main gun's return.
			if not back and rig.ripe(o):
				var pulse: float = 0.5 + 0.5 * sin((float(rig.clock) + float(o.t)) * 18.0)
				n.draw_arc(p, float(o.r) * 1.35, 0.0, TAU, 32, Color("#522e26"), 8.0, true)
				n.draw_arc(p, float(o.r) * 1.35, 0.0, TAU, 32, Color("#ffe59a"), 4.5, true)
				n.draw_arc(p, float(o.r) * (1.6 + 0.35 * pulse), 0.0, TAU, 28, Color(GOLDEN, 0.6 * (1.0 - pulse) + 0.2), 2.5)
			elif not back:
				for j in range(6):
					var a0: float = float(j) * TAU / 6.0 + float(rig.clock) * 1.5
					n.draw_arc(p, float(o.r) * 1.35, a0, a0 + TAU / 6.0 * 0.55, 6, Color(GOLDEN, 0.35), 2.0)
			else:
				n.draw_arc(p, float(o.r) * 1.35, 0.0, TAU, 28, Color(GOLDEN, 0.7), 2.0)
		elif not back:
			# Ordinary fireballs can be returned from the instant they launch.
			n.draw_arc(p, float(o.r) * 1.35, 0.0, TAU, 28, Color("#ffe59a"), 3.0, true)
		if int(o.rallies) > 0 and not back:
			# Its pips: how many times it will swat this one back.
			for j in range(int(o.rallies)):
				n.draw_circle(p + Vector2(-6.0 + j * 12.0, -float(o.r) - 9.0), 3.5, Color(1, 1, 1, 0.9))
	if rig.shattered > 0.0:
		var u: float = float(rig.shattered) / 0.35
		n.draw_circle(rig.shatter_at, 30.0 + 60.0 * (1.0 - u), Color(1.0, 0.75, 0.35, 0.5 * u))
	for c in rig.cinders:
		var q: Vector2 = c.p
		n.draw_circle(q, CINDER_R * 1.6, Color(FIRE, 0.3))
		n.draw_circle(q, CINDER_R, Color(1.0, 0.7, 0.3))
		n.draw_circle(q, CINDER_R * 0.45, Color(1.0, 0.95, 0.8))

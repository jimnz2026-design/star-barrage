extends RefCounted
## The Mirror Swarm (World 6 boss): a face in profile, facing the ship, drawn ONLY by glowing
## drones, like a night-sky drone show (after Jim's photo): blue-white lights trace the outline of
## the head, green lights draw the brow, eye, nose, lips, cheek and ear, and a dim sprinkle of
## lights fills the skull. It smiles at first. In sector 3 some of its lights are dead (gaps in its
## cheek, flickering drones); in its final form (sector 5, the Mirror Overmind) it is broken, its
## lights jitter and burn red, and it screams. Its command unit, a big violet crystal drone, is set
## in its forehead: six small drones close over it like a shell, and part to lay it bare after
## every attack (and while the face is broken apart).
##
## Entrance, "The swarm assembles" (3.4 s, harmless): drones stream in from the right in a long
## spiral and click into place from the chin up; the face forms, its eye ignites, then the command
## unit lights.
## Attacks:
##   gaze: its eye and the crystal in its forehead flare, then light bolts fan from each in turn;
##   maw: its mouth opens (it sings; in its final form it screams) and a sweeping stream of drone
##     darts pours out;
##   kaleidoscope (from sector 3; replaced the drone wall in sf68): drones peel off its head into
##     arms of light around a point in front of it, mirrored top and bottom, and the two sets turn
##     against each other like a kaleidoscope. Every arm has a gap at the same distance from the
##     centre, so a ring there is safe; it is marked first, and it breathes in and out while the
##     arms turn. Drones can be shot out of the arms;
##   swarm (special): it bursts apart; the drones form four squads that each lock onto the ship (a
##     red mark) and dash through it one after another, then stream back and reassemble the face.
##     Drones can be shot down while they swarm.
## Super attack, MIRROR IMAGE (sf68): the face breaks up and its drones build a giant glowing copy
## of the player's own ship facing it (mirror_ships.gd). The copy follows the ship's height a
## moment late and fires the ship's own last volley back, mirrored; shooting its drones breaks it
## Its final volley charges at the copied guns. Breaking the copy cancels that volley.
## The command unit is the only weak point: after every attack its shell parts and it is bare, and
## it hangs bare while the face is broken apart (swarm and kaleidoscope).
##
## Performance: every drone is two soft glow sprites from one shared texture, so they batch.
const D = preload("res://scripts/mirror_data.gd")
const Ships = preload("res://scripts/mirror_ships.gd")
const Evolution = preload("res://scripts/evolution.gd")
## Evolution: a crown of golden lights gathers over its head, sector by sector (local px at scale 1:
## [x, y, angle_deg, size, from_stage, piece]); from sector 3 a ring of drones orbits it (8, 12, then
## 16). The Mirror Overmind (sector 5) fires its ring outward in a ring nova.
const CROWN := [
	[-130, -268, 262, 0.7, 2, "cluster"], [30, -276, 285, 0.7, 2, "cluster"],
	[-75, -282, 272, 0.8, 3, "cluster"],
	[-178, -236, 245, 0.7, 4, "cluster"], [118, -244, 280, 0.75, 4, "cluster"],
	[-22, -296, 272, 1.2, 5, "cluster"], [168, -196, 330, 0.9, 5, "cluster"], [75, -266, 300, 0.9, 5, "cluster"],
]
const RING_COUNT := [0, 0, 8, 12, 16]
const RING_RADIUS := Vector2(270, 300)
const SCALES := [0.72, 0.75, 0.78, 0.82, 0.86]
const ENTER_TIME := 3.4
const CYAN := Color(0.45, 0.95, 1.0)
const PINK := Color(1.0, 0.45, 0.8)
const RED := Color(1.0, 0.3, 0.3)
const VIOLET := Color(0.62, 0.5, 1.0)
const DRONE_SCALE := 0.62
const DRONE_RADIUS := 11.0
const COMMAND_RADIUS := 36.0
const WALL_COUNT := 26
const WALL_GAP := 170.0
## Kaleidoscope: arm pairs per sector, drones per arm, their spacing, the inner radius, the safe
## ring's width, and where its centre sits (local, scale 1).
const KALEI_PAIRS := [3, 3, 3, 3, 4]
const KALEI_PER := 24
const KALEI_STEP := 30.0
const KALEI_INNER := 70.0
const KALEI_GAP := 150.0
const KALEI_CENTRE := Vector2(-300.0, 0.0)
## Mirror image: its scale (sprite px to screen px), its centre's x (local), how late it follows
## the ship's height, and when its drones hurt.
const IMAGE_SCALE := 3.0
const IMAGE_X := -400.0
const Loadout = preload("res://scripts/mirror_loadout.gd")
const VOLLEY_CHARGE := 0.9
const RELEASE := 0.24
## Indices along the left-facing outline: forehead, nose bridge and hinged jaw.
const FACE_SHARDS := [32, 35, 46, 49, 62, 66, 70]
static var shard_top := PackedVector2Array([Vector2(-12,0), Vector2(2,-4), Vector2(12,0)])
static var shard_base := PackedVector2Array([Vector2(-12,0), Vector2(12,0), Vector2(-2,4)])
## While it is broken into drones no face is left (only the drones and the bare command unit).
const GHOST := 0.0
## Contact shape of the assembled face (local px at scale 1): [centre, radii] — the skull and the
## lower face.
const HIDE := [[Vector2(-45, -45), Vector2(200, 170)], [Vector2(-200, 70), Vector2(70, 80)]]
## Contact circles along the lower jaw (mouth shut; they swing with it): [centre, radius].
const JAW_HIDE := [[Vector2(-228, 150), 22.0], [Vector2(-192, 190), 22.0], [Vector2(-130, 180), 24.0]]
## Drone-show colours: outline, features, inner fill; and its golden crown.
const OUTLINE := Color(0.72, 0.92, 1.0)
const FEATURE := Color(0.45, 1.0, 0.55)
const FILL := Color(0.42, 0.58, 0.95)
const GOLD := Color(1.0, 0.85, 0.45)
const OPEN_BARE := 0.4
const OPEN_SING := 0.42
const OPEN_SCREAM := 0.56

var stage := 1
var k := 1.0
var phase := "enter"
var timer := 0.0
var clock := 0.0
var fraction_left := 1.0
var attack_index := 0
var events: Array = []
## Per drone: current position and velocity (local), whether it is alive, and its hover phase.
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var alive: Array[bool] = []
var seed_phase := PackedFloat32Array()
## Expression.
var jaw := 0.0
var eye_glow := 0.0
var anger := 0.0
var shield_open := 0.0
## Gaze bursts fired this attack: they alternate between its eye and the crystal in its forehead.
var gaze_count := 0
var command_light := 0.0
var hurt := 0.0
## Its weak point is open all fight; this is set while its super attack runs (or is about to):
## the weak point closes then (see game.gd, update_open_core).
var super_on := false
## 0..1: how far its crystal has turned grey (while it cannot be hurt, sf68).
var stone := 0.0
## 0..1: how assembled the face is (it is 0 while broken into drones).
var face := 0.0
## Swarm: squads (lists of drone indices), each drone's squad, their marks and dash progress.
var squads: Array = []
var squad_id := PackedInt32Array()
var squad_mark: Array = []
var squad_state: Array = []
var active_squad := -1
## Wall: which drones form it, its x (local) and its gap.
var wall: Array[int] = []
var wall_x := 0.0
var gap_y := 0.0
## Kaleidoscope: which drones form which arm (kalei[arm] = drone ids), the turn, the safe ring
## (its radius now and its centre), and how long it has turned.
var kalei: Array = []
var kalei_arm := PackedInt32Array()
var kalei_slot := PackedInt32Array()
var kalei_turn := 0.0
var kalei_r0 := 300.0
## How many of each arm's drones sit inside the safe ring (the rest sit outside it).
var kalei_in := 10
var kalei_time := 0.0
## Mirror image: the ship it copies, each drone's place in it (-1: not in it), its height (local)
## and the ship's recent heights, its fire timer, time left, drones at the start, and the flash
## of its guns.
var image_ship := "kestrel"
var image_slot := PackedInt32Array()
var image_y := 0.0
var image_vy := 0.0
var ship_trail: Array = []
var image_fire := 0.0
var image_left := 0.0
var image_total := 1
var image_muzzles: Array = [Vector2(44, 0)]
var copy: Loadout
var charge_locked := false
var echo_wait := -1.0
var dash_offset := 0.0
var shield_flash := 0.0
var muzzle_flash := 0.0
var bursts_left := 0
## (sf177) Time to the ring nova's second wave (0: none due).
var ring_second := 0.0
var burst_timer := 0.0
var left_x := -1000.0
var right_x := 300.0
var top_y := -350.0
var bottom_y := 350.0
var ship := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 6060
	var n: int = D.DRONES.size()
	pos.resize(n)
	vel.resize(n)
	seed_phase.resize(n)
	for i in range(n):
		alive.append(true)
		seed_phase[i] = rng.randf() * TAU
		# Start far off to the right, spread out, waiting to stream in.
		pos[i] = Vector2(rng.randf_range(420, 900), rng.randf_range(-260, 260))

func configure(sector: int) -> void:
	stage = sector
	k = SCALES[clampi(sector, 1, 5) - 1]

func count() -> int:
	return D.DRONES.size()

func part(i: int) -> int:
	return int(D.DRONES[i].z)

## How far her jaw is open (radians): shut while she smiles, open after every attack (the crystal
## bare), wide when she pours out darts, widest when she screams (sector 5).
func jaw_angle() -> float:
	var sing: float = OPEN_SCREAM if stage >= 5 else OPEN_SING
	var shake: float = 0.03 * anger * sin(clock * 30.0) if stage >= 5 else 0.0
	return jaw * sing + shake * jaw

## A point of the (shut) jaw, swung open about the hinge (local, scale 1).
func jaw_swing(p: Vector2) -> Vector2:
	return D.HINGE + (p - D.HINGE).rotated(-jaw_angle())

func breath() -> float:
	return 1.0 + 0.012 * sin(clock * 1.4)

## Where drone i belongs in her right now (the jaw's drones swing with it).
func home(i: int) -> Vector2:
	var d: Vector4 = D.DRONES[i]
	var p := Vector2(d.x, d.y)
	if int(d.z) == 3: p = jaw_swing(p)
	return p * k * breath()

## The crystal is set in its forehead, bobbing gently.
func command_point() -> Vector2:
	return D.COMMAND * k * breath() + Vector2(0, sin(clock * 1.4) * 2.0)

func weak_point() -> Vector2:
	return command_point()

func weak_radius() -> float:
	return COMMAND_RADIUS * k

func exposed() -> bool:
	return shield_open > 0.6 and phase != "enter" and not super_on

func active() -> bool:
	return phase != "enter"

func formed() -> bool:
	return phase in ["idle", "gaze_tell", "gaze", "maw_tell", "maw", "recover", "wall_tell"]

## Her eye (both "sides" of the gaze fire from it).
func eye_point(_side: int = 0) -> Vector2:
	return D.EYE * k * breath()

## The front of her mouth, between her lips.
func mouth_point() -> Vector2:
	return (D.LIP[0] + jaw_swing(D.JAW_TOP[0])) * 0.5 * k

## Which form it wears: 0 whole (sectors 1–2), 1 dead lights in its cheek (3–4), 2 broken (5).
func form() -> int:
	return 0 if stage <= 2 else (1 if stage <= 4 else 2)

## Her eye colour: cyan, flushing pink when she attacks; blood red in her final form.
func eye_color() -> Color:
	return CYAN.lerp(RED if stage >= 5 else PINK, maxf(anger, 0.6 if stage >= 5 else 0.0))

## --- behaviour -----------------------------------------------------------------------------
func pace() -> float:
	return 0.75 if fraction_left < 0.3 else 1.0

func idle_time() -> float:
	# Rests between attacks are 15% shorter than they were (harder, shorter fights).
	return maxf(0.7, 1.5 - 0.12 * stage) * pace() * 0.85

func next_attack() -> String:
	var order: Array = ["gaze", "kaleido", "maw", "swarm"] if stage >= 3 else ["gaze", "maw", "gaze", "swarm"]
	if stage >= 5: order = ["gaze", "ring", "kaleido", "maw", "swarm", "ring"]
	var pick: String = order[attack_index % order.size()]
	attack_index += 1
	return pick

func hit() -> void:
	hurt = 0.25

func begin(next: String, wait: float = 0.0) -> void:
	phase = next
	timer = -wait

## (sf89) A super attack is due (game.gd update_super): it cuts short the attack it is in and drops
## to its rest (anything already fired keeps going; nothing new starts). Left to finish: nothing.
func cut_short() -> void:
	ring_second = 0.0
	match phase:
		"gaze_tell", "gaze", "maw_tell", "maw", "ring_tell":
			bursts_left = 0
			begin("recover")
		"wall_tell", "wall":
			wall.clear()
			begin("recover")
		"kaleido_tell", "kaleido", "burst", "swarm":
			# The drones stream home (a quicker reform).
			kalei.clear()
			kalei_arm.fill(-1)
			begin("reform", -0.6 * pace())

func step(delta: float, fraction: float, ship_local: Vector2, entity_pos: Vector2) -> void:
	clock += delta
	timer += delta
	events.clear()
	fraction_left = fraction
	ship = ship_local
	left_x = -entity_pos.x
	right_x = 1280.0 - entity_pos.x
	top_y = 80.0 - entity_pos.y
	bottom_y = 660.0 - entity_pos.y
	hurt = maxf(0.0, hurt - delta)
	var open_goal := 0.0
	match phase:
		"enter":
			enter(delta)
		"idle":
			anger = move_toward(anger, 0.0, delta * 2.0)
			if timer >= 0.0: start(next_attack())
		"gaze_tell":
			eye_glow = minf(1.0, timer / (0.8 * pace()))
			anger = move_toward(anger, 1.0, delta * 3.0)
			if timer >= 0.8 * pace():
				bursts_left = 3 if fraction_left < 0.3 else 2
				# (sf177) The Mirror Overmind fires one more burst.
				if stage >= 5: bursts_left += 1
				burst_timer = 0.0
				begin("gaze")
		"gaze":
			burst_timer -= delta
			if burst_timer <= 0.0 and bursts_left > 0:
				events.append("gaze")
				bursts_left -= 1
				burst_timer = 0.4
			if bursts_left <= 0 and burst_timer <= -0.2:
				begin("recover")
		"maw_tell":
			jaw = move_toward(jaw, 1.0, delta * 2.5)
			anger = move_toward(anger, 1.0, delta * 3.0)
			if timer >= 0.7 * pace():
				bursts_left = 8 + stage
				burst_timer = 0.0
				begin("maw")
		"maw":
			burst_timer -= delta
			if burst_timer <= 0.0 and bursts_left > 0:
				events.append("maw")
				bursts_left -= 1
				burst_timer = 0.09
			if bursts_left <= 0: begin("recover")
		"wall_tell":
			# Its cheek drones peel away and stack into a column at the right edge; the gap is marked.
			if timer < 0.05: pick_wall()
			if timer < 0.9 * pace() - 0.3: gap_y = clampf(ship.y, top_y + 110.0, bottom_y - 110.0)
			wall_x = right_x - 60.0
			if timer >= 1.0 * pace():
				events.append("wall")
				begin("wall")
		"wall":
			# The column sweeps across the screen; the gap stays open.
			wall_x -= (520.0 + 40.0 * stage) / pace() * delta
			if wall_x < left_x - 60.0:
				wall.clear()
				begin("recover")
		"kaleido_tell":
			# Drones peel off its head into the arms; the safe ring is marked where the ship is.
			if timer < 0.9 * pace() - 0.3:
				kalei_r0 = clampf((ship - kalei_centre()).length(), 200.0, 520.0)
				set_kalei_split()
			if timer >= 1.1 * pace():
				kalei_time = 0.0
				events.append("kaleido")
				begin("kaleido")
		"kaleido":
			kalei_time += delta
			kalei_turn += kalei_speed() * delta
			if kalei_time >= kalei_length():
				kalei.clear()
				kalei_arm.fill(-1)
				begin("reform")
		"image_form":
			# Its drones fly into the shape of the ship; harmless until it is whole.
			track_ship(delta)
			if timer >= 1.2:
				image_fire = 0.3
				events.append("image_ready")
				begin("image")
		"image":
			muzzle_flash = maxf(0.0, muzzle_flash - delta * 5.0)
			var previous_left := image_left
			image_left -= delta
			if image_alive() < image_total * (0.45 - 0.025 * copy.lv("plating")) or image_left <= 0.0:
				charge_locked = false
				events.append("image_shatter")
				# The copy blows apart: every drone flies outward.
				var c := image_centre()
				for i in range(count()):
					if alive[i]: vel[i] = (pos[i] - c).normalized() * 520.0 + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
				begin("image_break")
			elif image_left <= VOLLEY_CHARGE + RELEASE:
				if not charge_locked:
					charge_locked = true
					echo_wait = -1.0
					copy.lock(image_centre(), ship)
					events.append("image_charge")
				if previous_left > RELEASE and image_left <= RELEASE:
					events.append("image_final")
					muzzle_flash = 1.0
			else:
				track_ship(delta)
				if copy.has("thrusters"):
					dash_offset = 45.0 * sin(PI * clampf((timer - 0.7) / 0.45, 0.0, 1.0))
				copy.seeker_at -= delta
				if echo_wait >= 0.0:
					echo_wait -= delta
					if echo_wait < 0.0: events.append("image_echo")
				image_fire -= delta
				if image_fire <= 0.0:
					events.append("image_volley")
					muzzle_flash = 1.0
					if copy.extra_volleys(copy.burst_number + 1) > 0: echo_wait = 0.14
					image_fire += image_interval()
			shield_flash = maxf(0.0, shield_flash - delta * 4.0)
			if copy.shield_spares > 0 and clock >= copy.recharge_at:
				copy.barriers += 1
				copy.shield_spares -= 1
				copy.recharge_at = INF
			if phase == "image" and copy.repairs > 0 and clock >= copy.repair_at:
				copy.repair_at = clock + (0.36 if copy.has("magnet") else 0.7)
				for i in range(count()):
					if not alive[i] and image_slot[i] >= 0:
						alive[i] = true
						pos[i] = image_centre()
						vel[i] = Vector2.ZERO
						copy.repairs -= 1
						break
		"image_break":
			if timer >= 0.6:
				image_slot.fill(-1)
				begin("reform")
		"burst":
			# The face flies apart; the squads gather around it.
			if timer >= 0.7:
				active_squad = 0
				squad_state[0] = 0.0
				begin("swarm")
		"swarm":
			swarm_step(delta)
		"reform":
			# The drones stream home and click back into the face.
			if timer >= 1.3 * pace():
				for i in range(count()):
					if not alive[i]:
						# Lost drones are rebuilt: they fly out of the command unit to their places.
						alive[i] = true
						pos[i] = command_point()
						vel[i] = Vector2.ZERO
				events.append("reformed")
				begin("recover")
		"ring_tell":
			# The orbiting ring slows and its lenses burn red, then every drone on the near side
			# fires outward.
			anger = move_toward(anger, 1.0, delta * 3.0)
			if timer >= 1.0 * pace():
				events.append("ring")
				# (sf177, Jim: "mirror overmind is weak ... I was able to defeat sector 5 without
				# moving") A second wave follows, its bolts between the first wave's.
				ring_second = 0.4 * pace()
				begin("recover")
		"recover":
			if ring_second > 0.0:
				ring_second -= delta
				if ring_second <= 0.0: events.append("ring2")
			# After every attack its shield drones part: the command unit is bare for a moment.
			jaw = move_toward(jaw, 0.0, delta * 2.0)
			eye_glow = move_toward(eye_glow, 0.0, delta * 2.0)
			anger = move_toward(anger, 0.0, delta * 2.0)
			open_goal = 1.0 if timer < 2.0 else 0.0
			if timer >= 2.4: begin("idle", idle_time())
	if phase in ["burst", "swarm", "reform", "wall", "wall_tell", "kaleido_tell", "kaleido"]: open_goal = 1.0
	# Her shield drones stay parted all fight. While she cannot be hurt (her super attack) the
	# crystal turns grey instead (sf68; the shield used to close over it).
	# (sf77) During its super its cage of drones closes over the dark gem again: its own cover.
	# (sf89, Jim: no obvious close during invulnerability) Its drones stay parted; only its gem
	# goes dark.
	if phase != "enter": open_goal = 1.0
	stone = move_toward(stone, 1.0 if super_on else 0.0, delta * 3.0)
	shield_open = move_toward(shield_open, open_goal, delta * (4.0 if open_goal > shield_open else 2.5))
	if phase != "enter": command_light = move_toward(command_light, 1.0, delta)
	# The painted face fades out when it bursts into drones and back in as they reassemble.
	var face_goal := 1.0
	match phase:
		"enter": face_goal = smoothstep(1.9, 2.9, timer)
		"burst", "swarm", "kaleido_tell", "kaleido", "image_form", "image", "image_break": face_goal = GHOST
		"reform": face_goal = lerpf(GHOST, 1.0, smoothstep(0.5, 1.3 * pace(), timer))
	face = move_toward(face, face_goal, delta * 2.5) if phase in ["burst", "swarm", "kaleido_tell", "kaleido", "image_form", "image", "image_break"] else face_goal
	move_drones(delta)

func start(attack: String) -> void:
	match attack:
		"gaze":
			gaze_count = 0
			begin("gaze_tell")
		"maw": begin("maw_tell")
		"wall": begin("wall_tell")
		"kaleido":
			pick_kaleido()
			begin("kaleido_tell")
		"ring": begin("ring_tell")
		"swarm":
			make_squads()
			events.append("burst")
			begin("burst")

## The orbiting ring's drones (local), sector 3 on. It slows while it charges its nova.
func ring_points() -> Array:
	var out := []
	var n: int = RING_COUNT[clampi(stage, 1, 5) - 1]
	var turn := clock * (0.12 if phase == "ring_tell" else 0.35)
	for i in range(n):
		var a := turn + i * TAU / n
		out.append(Vector2(0, -12) * k + Vector2(cos(a) * RING_RADIUS.x, sin(a) * RING_RADIUS.y) * k)
	return out

func enter(delta: float) -> void:
	var t := timer
	eye_glow = smoothstep(2.6, 2.9, t)
	command_light = smoothstep(2.9, 3.3, t)
	if t >= 2.6 and t - delta < 2.6: events.append("eyes")
	if t >= ENTER_TIME:
		events.append("ready")
		begin("idle", idle_time())

## When drone i sets off during the entrance: from the chin up.
func enter_delay(i: int) -> float:
	var d: Vector4 = D.DRONES[i]
	return clampf((230.0 - d.y) / 460.0, 0.0, 1.0) * 1.6 + fposmod(seed_phase[i], 0.3)

func pick_wall() -> void:
	wall.clear()
	var cheeks: Array = []
	for i in range(count()):
		# Shards from the back of her head and hair.
		if alive[i] and part(i) == 0 and D.DRONES[i].x > -60.0 and D.DRONES[i].y > -200.0: cheeks.append(i)
	cheeks.shuffle()
	for j in range(mini(WALL_COUNT, cheeks.size())): wall.append(cheeks[j])

## Wall slot j: a column from the top of the screen to the bottom, skipping the gap.
func wall_slot(j: int) -> Vector2:
	var span := bottom_y - top_y - WALL_GAP
	var y := top_y + 20.0 + (span - 20.0) * float(j) / maxf(1.0, wall.size() - 1)
	if y > gap_y - WALL_GAP * 0.5: y += WALL_GAP
	return Vector2(wall_x + sin(clock * 6.0 + j) * 4.0, y)

## --- kaleidoscope ----------------------------------------------------------------------------
func kalei_centre() -> Vector2:
	return KALEI_CENTRE * k

func kalei_speed() -> float:
	return (0.42 + 0.04 * stage) / pace()

func kalei_length() -> float:
	return 4.0 + 0.4 * stage

## How far the safe ring breathes in and out (sf177: the Mirror Overmind's ring swings wider, so a
## ship that stays put is caught by the arms; follow the ring).
func kalei_swing() -> float:
	return 50.0 + 12.0 * stage + (50.0 if stage >= 5 else 0.0)

## The safe ring's radius now: it breathes in and out while the arms turn.
func kalei_ring() -> float:
	var swing := kalei_swing()
	return clampf(kalei_r0 + swing * sin(kalei_time * (0.8 + 0.05 * stage)), 170.0, 600.0)

func kaleido_active() -> bool:
	return phase in ["kaleido_tell", "kaleido"]

## Arm a's angle (screen radians) `ahead` seconds from now: the first half of the arms turn one
## way, their mirror images (top and bottom swapped) the other.
func kalei_angle(a: int, ahead: float = 0.0) -> float:
	var pairs: int = kalei.size() / 2
	var j := a % maxi(1, pairs)
	var turn := kalei_turn + (kalei_speed() * ahead if phase == "kaleido" else 0.0)
	var base := turn + j * TAU / maxi(1, pairs) + 0.35
	return base if a < pairs else -base

## Drone slot s of an arm: its distance from the centre. The drones inside the safe ring and those
## outside it keep to their side and move with the ring as it breathes, so none ever crosses it
## (inner ones that would pass the centre bunch up there).
func kalei_radius(s: int, ring: float) -> float:
	if s < kalei_in: return maxf(KALEI_INNER * 0.6, ring - KALEI_GAP * 0.5 - (kalei_in - s - 0.5) * KALEI_STEP)
	return ring + KALEI_GAP * 0.5 + (s - kalei_in + 0.5) * KALEI_STEP

func pick_kaleido() -> void:
	kalei.clear()
	var free: Array = []
	for i in range(count()):
		# Every light but its eye.
		if alive[i] and int(D.DRONES[i].w) != 2: free.append(i)
	free.shuffle()
	var arms: int = KALEI_PAIRS[clampi(stage, 1, 5) - 1] * 2
	kalei_arm.resize(count())
	kalei_arm.fill(-1)
	kalei_slot.resize(count())
	var n := 0
	for a in range(arms):
		var ids: Array[int] = []
		for s in range(KALEI_PER):
			if n >= free.size(): break
			var i: int = free[n]
			n += 1
			ids.append(i)
			kalei_arm[i] = a
			kalei_slot[i] = s
		kalei.append(ids)
	kalei_turn = 0.0
	kalei_time = 0.0
	kalei_r0 = clampf((ship - kalei_centre()).length(), 200.0, 520.0)
	set_kalei_split()

## Enough drones inside the ring to reach the centre, the rest outside.
func set_kalei_split() -> void:
	kalei_in = clampi(ceili((kalei_r0 - KALEI_GAP * 0.5 - KALEI_INNER) / KALEI_STEP), 4, KALEI_PER - 8)

func kalei_point(i: int) -> Vector2:
	var a: int = kalei_arm[i]
	var r := kalei_radius(kalei_slot[i], kalei_ring()) * (1.0 if phase == "kaleido" else 1.0)
	return kalei_centre() + Vector2.from_angle(kalei_angle(a)) * r

## Would the arms touch `p` (local) `ahead` seconds from now? (For the autopilot; the real hits
## are the drones themselves.)
func kaleido_hits(p: Vector2, ahead: float, pad: float) -> bool:
	if not kaleido_active(): return false
	var d := p - kalei_centre()
	var r := d.length()
	var t := kalei_time + ahead
	var swing := kalei_swing()
	var ring := clampf(kalei_r0 + swing * sin(t * (0.8 + 0.05 * stage)), 170.0, 600.0)
	if absf(r - ring) < KALEI_GAP * 0.5 - pad: return false
	if r < kalei_radius(0, ring) - pad or r > kalei_radius(KALEI_PER - 1, ring) + pad: return false
	for a in range(kalei.size()):
		var dir := Vector2.from_angle(kalei_angle(a, ahead))
		if d.dot(dir) > 0.0 and absf(d.cross(dir)) < DRONE_RADIUS * k + pad: return true
	return false

## --- mirror image (super attack) ----------------------------------------------------------------
## Starts the copy of `ship_id`, whose guns are at `muzzles` (sprite px, facing right).
func start_image(ship_id: String, muzzles: Array, levels: Dictionary = {}, volley: Array = []) -> void:
	charge_locked = false
	echo_wait = -1.0
	dash_offset = 0.0
	shield_flash = 0.0
	image_ship = ship_id if Ships.SHIPS.has(ship_id) else "kestrel"
	image_muzzles = muzzles if not muzzles.is_empty() else [Vector2(44, 0)]
	copy = Loadout.new()
	copy.capture(levels, volley, -(image_muzzles[0] as Vector2).x * IMAGE_SCALE)
	var pts: Array = Ships.SHIPS[image_ship].p
	image_slot.resize(count())
	image_slot.fill(-1)
	var ids: Array = []
	for i in range(count()):
		if alive[i]: ids.append(i)
	image_total = 0
	for j in range(mini(pts.size(), ids.size())):
		image_slot[int(ids[j])] = j
		image_total += 1
	image_total = maxi(1, image_total)
	image_y = clampf(ship.y, top_y + 110.0, bottom_y - 110.0)
	image_vy = 0.0
	ship_trail.clear()
	image_left = 3.5 + 0.4 * stage
	muzzle_flash = 0.0
	events.append("image")
	begin("image_form")

func image_active() -> bool:
	return phase in ["image_form", "image", "image_break"]

func image_centre() -> Vector2:
	return Vector2(IMAGE_X + dash_offset, image_y)


func image_interval() -> float:
	return (0.58 - 0.032 * stage) * (copy.rate_mult() if copy != null else 1.0)

## How late it follows the ship's height (s).
func image_lag() -> float:
	return (0.45 - 0.02 * stage) / (copy.speed_mult() if copy != null else 1.0)

## Where it fires from (local): its guns, mirrored.
func image_muzzles_local() -> Array:
	var out := []
	for m in image_muzzles:
		var mv: Vector2 = m
		out.append(image_centre() + Vector2(-mv.x, mv.y) * IMAGE_SCALE)
	return out

func image_alive() -> int:
	var n := 0
	for i in range(count()):
		if alive[i] and image_slot.size() > i and image_slot[i] >= 0: n += 1
	return n

## It follows the ship's height as it was image_lag() seconds ago.
func track_ship(delta: float) -> void:
	ship_trail.append([clock, ship.y])
	while ship_trail.size() > 2 and float(ship_trail[1][0]) <= clock - image_lag(): ship_trail.pop_front()
	var want: float = clampf(float(ship_trail[0][1]), top_y + 90.0, bottom_y - 90.0)
	var a := (want - image_y) * 40.0 - image_vy * 2.0 * sqrt(40.0)
	image_vy += a * delta
	image_y += image_vy * delta

func image_point(i: int) -> Vector2:
	var j: int = image_slot[i]
	var p: Vector2 = Ships.SHIPS[image_ship].p[j] * IMAGE_SCALE
	if Ships.SHIPS[image_ship].k[j] == 2:
		# Its engine flame flickers.
		p += Vector2(sin(clock * 31.0 + i) * 6.0 + 4.0, sin(clock * 23.0 + i * 1.3) * 2.0)
	return image_centre() + p

func make_squads() -> void:
	squads.clear()
	squad_mark.clear()
	squad_state.clear()
	var ids: Array = []
	for i in range(count()):
		if alive[i]: ids.append(i)
	ids.shuffle()
	var per := mini(22 + 2 * stage, ids.size() / 4)
	squad_id.resize(count())
	squad_id.fill(-1)
	for s in range(4):
		var members: Array = ids.slice(s * per, (s + 1) * per)
		for i in members: squad_id[int(i)] = s
		squads.append(members)
		squad_mark.append(Vector2.ZERO)
		squad_state.append(-1.0)

## Where squad s gathers while it waits: in an orbit around the broken face.
func squad_anchor(s: int) -> Vector2:
	var a := clock * 0.9 + s * TAU / 4.0
	return Vector2(-40.0 + cos(a) * 220.0, sin(a) * 180.0)

## Squad s in turn: gathers, marks the ship (the mark locks 0.25 s before it goes), dashes
## straight through the mark and on past it, then returns to its orbit.
func swarm_step(delta: float) -> void:
	for s in range(squads.size()):
		var st: float = squad_state[s]
		if st < 0.0: continue
		st += delta
		var tell := 0.75 * pace()
		if st < tell - 0.25: squad_mark[s] = ship
		if st >= tell and st - delta < tell: events.append("dash")
		if st >= tell + 0.2 and s == active_squad and active_squad < squads.size() - 1:
			active_squad += 1
			squad_state[active_squad] = 0.0
		if st > tell + 1.1:
			st = -2.0
		squad_state[s] = st
	var done := true
	for st in squad_state:
		if st >= 0.0 or float(st) == -1.0: done = false
	if done and timer > 1.0:
		begin("reform")

## (sf177) Is drone i in a squad that is dashing now?
func dashing(i: int) -> bool:
	var s := squad_of(i)
	return s >= 0 and float(squad_state[s]) >= 0.75 * pace()

## Which squad drone i flies with (-1: none). Kept in an array: a list search per drone per
## frame was a big part of the old lag.
func squad_of(i: int) -> int:
	return squad_id[i] if i < squad_id.size() else -1

## Where each drone wants to be right now.
func target(i: int) -> Vector2:
	var hover := Vector2(sin(clock * 2.3 + seed_phase[i]), cos(clock * 1.9 + seed_phase[i] * 1.3)) * 1.6
	match phase:
		"enter":
			var t := timer - enter_delay(i)
			var h := home(i)
			if t < 0.0: return pos[i]
			# A spiral approach: circle in toward the face from the right.
			var u := clampf(t / 0.9, 0.0, 1.0)
			var swirl := Vector2(cos(u * 5.0 + seed_phase[i]), sin(u * 5.0 + seed_phase[i])) * 120.0 * (1.0 - u)
			return h + swirl + hover
		"wall", "wall_tell":
			var j := wall.find(i)
			if j >= 0: return wall_slot(j)
		"kaleido_tell", "kaleido":
			if kalei_arm.size() > i and kalei_arm[i] >= 0: return kalei_point(i)
			return home(i) + hover
		"image_form", "image":
			if image_slot.size() > i and image_slot[i] >= 0: return image_point(i)
			# Spare drones huddle round the command unit.
			return command_point() + Vector2(cos(seed_phase[i] * 4.0 + clock), sin(seed_phase[i] * 7.0 + clock)) * 60.0 * k
		"image_break":
			return pos[i] + vel[i] * 0.3
		"burst", "swarm":
			var s := squad_of(i)
			if s >= 0:
				var st: float = squad_state[s]
				var local := Vector2(cos(seed_phase[i] * 3.0), sin(seed_phase[i] * 5.0)) * 34.0
				var tell := 0.75 * pace()
				if st >= tell:
					# The dash: through the mark and on for a long way past it.
					var from := squad_anchor(s)
					var dir: Vector2 = (squad_mark[s] - from).normalized()
					var run := (st - tell) * 1400.0 / pace()
					return from + dir * run + local * 0.6
				return squad_anchor(s) + local + hover * 3.0
			return home(i) * 1.6 + hover
	return home(i) + hover

func move_drones(delta: float) -> void:
	var stiff := 90.0 if phase in ["swarm", "wall", "wall_tell", "kaleido_tell"] else (160.0 if phase in ["image", "image_form", "kaleido"] else 40.0)
	if phase == "image_break":
		# Blown apart: they coast, slowing.
		for i in range(count()):
			if not alive[i]: continue
			pos[i] += vel[i] * delta
			vel[i] *= maxf(0.0, 1.0 - 2.5 * delta)
		return
	var damp := 2.0 * sqrt(stiff)
	for i in range(count()):
		if not alive[i]: continue
		var goal := target(i)
		if phase == "enter" and timer < enter_delay(i): continue
		var a := (goal - pos[i]) * stiff - vel[i] * damp
		vel[i] += a * delta
		var s := squad_of(i) if phase == "swarm" else -1
		if s >= 0 and squad_state[s] >= 0.75 * pace():
			# Dashing drones go straight to their goal (they are faster than any spring).
			pos[i] = pos[i].lerp(goal, minf(1.0, delta * 14.0))
			vel[i] = Vector2.ZERO
		else:
			pos[i] += vel[i] * delta

## --- contact -------------------------------------------------------------------------------
## Its head (while assembled), its swinging jaw, and every drone flying free hurt on contact.
func body_hit(p: Vector2, pad: float) -> bool:
	if not active(): return false
	if face > 0.5:
		for h in HIDE:
			var c: Vector2 = h[0] * k
			var r: Vector2 = h[1] * k + Vector2.ONE * pad
			if ((p - c) / r).length() < 0.92: return true
		for h in JAW_HIDE:
			if p.distance_to(jaw_swing(h[0]) * k) < float(h[1]) * k + pad: return true
	var reach := DRONE_RADIUS * k + pad
	if phase in ["wall_tell", "wall"]:
		for i in wall:
			if alive[i] and pos[i].distance_to(p) < reach: return true
	elif phase == "kaleido":
		for arm in kalei:
			for i in arm:
				if alive[i] and pos[i].distance_to(p) < reach: return true
	elif phase == "image":
		# (A quick box test first: the copy is about 300 × 170 px.)
		var c := image_centre()
		if absf(p.x - c.x) > 160.0 + reach or absf(p.y - c.y) > 100.0 + reach: return false
		for i in range(count()):
			if alive[i] and image_slot[i] >= 0 and pos[i].distance_to(p) < reach: return true
	elif phase in ["burst", "swarm", "reform"]:
		for i in range(count()):
			if alive[i] and pos[i].distance_to(p) < reach: return true
	return false

func weak_hit(from: Vector2, to: Vector2) -> bool:
	if not exposed(): return false
	var c := weak_point()
	return Geometry2D.get_closest_point_to_segment(c, from, to).distance_to(c) < weak_radius()

## A player shot through a free-flying drone (swarm or wall) destroys it and is used up.
## Drones that shots can pop right now, worked out once per step (every player shot asks).
var _shootable := PackedInt32Array()
var _shootable_key := Vector2(-1.0, -1.0)

func shootable() -> PackedInt32Array:
	var key := Vector2(clock, float(["swarm", "burst", "wall", "kaleido", "image"].find(phase)))
	if key != _shootable_key:
		_shootable_key = key
		_shootable = PackedInt32Array()
		for i in range(count()):
			if not alive[i]: continue
			if phase == "wall" and not wall.has(i): continue
			if phase == "kaleido" and kalei_arm[i] < 0: continue
			if phase == "image" and image_slot[i] < 0: continue
			if phase in ["swarm", "burst"] and squad_of(i) < 0: continue
			# (sf177) The Mirror Overmind's squads cannot be shot down mid-dash: dodge them.
			if stage >= 5 and phase == "swarm" and dashing(i): continue
			_shootable.append(i)
	return _shootable

func shoot_drone(from: Vector2, to: Vector2) -> bool:
	if not phase in ["swarm", "burst", "wall", "kaleido", "image"]: return false
	var r := DRONE_RADIUS * k + 3.0
	var x0 := minf(from.x, to.x) - r
	var x1 := maxf(from.x, to.x) + r
	var y0 := minf(from.y, to.y) - r
	var y1 := maxf(from.y, to.y) + r
	if phase == "image":
		var centre := image_centre()
		for j in copy.orbiter_count():
			var drone := copy.orb(centre, j, clock)
			if Geometry2D.get_closest_point_to_segment(drone, from, to).distance_squared_to(drone) < 100.0: return true
		if copy.has("turret") and clock >= copy.intercept_at and to.distance_squared_to(centre) < 125.0 * 125.0:
			copy.intercept_at = clock + 1.5 / copy.lv("turret")
			shield_flash = 1.0
			return true
	for i in shootable():
		if not alive[i]: continue
		# (sf98) The quick box test first: most drones are nowhere near a given shot.
		var q: Vector2 = pos[i]
		if q.x < x0 or q.x > x1 or q.y < y0 or q.y > y1: continue
		if Geometry2D.get_closest_point_to_segment(q, from, to).distance_to(q) < r:
			if phase == "image" and copy.barriers > 0:
				copy.barriers -= 1
				if copy.barriers == 0: copy.recharge_at = clock + 2.8
				shield_flash = 1.0
				return true
			alive[i] = false
			events.append("popped")
			return true
	return false

## Marked dash points (for warnings and the autopilot).
func danger_points() -> Array:
	var out: Array = []
	if phase == "swarm":
		for s in range(squads.size()):
			var st: float = squad_state[s]
			if st >= 0.0 and st < 0.75 * pace() + 0.5: out.append(squad_mark[s])
	return out

func gap() -> float:
	return gap_y

func wall_active() -> bool:
	return phase in ["wall_tell", "wall"]

## How bright drone i is right now: every drone is a light (dead lights flicker in the damaged
## forms).
func drone_alpha(i: int) -> float:
	if phase in ["swarm", "burst", "wall", "wall_tell", "kaleido_tell", "kaleido", "image_form", "image", "image_break"]: return 1.0
	if form() >= 1 and dead_light(i):
		# A dead light: dark, now and then sputtering.
		return 0.1 + 0.6 * maxf(0.0, sin(clock * 9.0 + seed_phase[i] * 7.0) - 0.85) / 0.15
	return 1.0

## The damaged forms' dead lights: some of its cheek in sectors 3–4; more over its face when broken.
func dead_light(i: int) -> bool:
	var d: Vector4 = D.DRONES[i]
	if int(d.w) == 2: return false
	var h := int(absf(d.x) * 7.0 + absf(d.y) * 13.0) % 7
	if form() >= 2: return h < 3 and d.x < 60.0
	return h < 3 and d.x > -205.0 and d.x < -95.0 and d.y > -5.0 and d.y < 95.0

## --- drawing -------------------------------------------------------------------------------
## One soft round glow, shared by every light (drawn as textured rects, so they batch).
static var glow_tex: GradientTexture2D

static func glow() -> GradientTexture2D:
	if glow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = g
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 64
		glow_tex.height = 64
	return glow_tex

## A drone light: a wide soft halo and a bright core.
static func light(n: Node2D, p: Vector2, r: float, col: Color) -> void:
	var tex := glow()
	n.draw_texture_rect(tex, Rect2(p - Vector2(r, r) * 2.6, Vector2(r, r) * 5.2), false, Color(col.r, col.g, col.b, col.a * 0.42))
	n.draw_texture_rect(tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(minf(1.0, col.r * 0.5 + 0.55), minf(1.0, col.g * 0.5 + 0.55), minf(1.0, col.b * 0.5 + 0.55), col.a))

## Back to front: its golden crown, the command unit (it shows only through the open mouth), every
## drone light, the smile, the ring, then warnings.
static func draw(n: Node2D, rig: RefCounted, flash: float) -> void:
	var k: float = rig.k
	var stage: int = rig.stage
	var grow: float = Evolution.sprout(n.evolve_age) if stage >= 5 else 1.0
	var face: float = rig.face
	var bright: float = 1.5 if flash > 0.0 else 1.0
	var form: int = rig.form()
	if stage >= 5 and grow < 0.5: form = 1
	if stage >= 5:
		Evolution.aura(n, Vector2(0, -12) * k, 330.0 * k, Color(0.55, 0.9, 1.0), rig.clock, grow)
	# Its crown of golden lights (more every sector).
	for c in CROWN:
		if int(c[4]) > stage: continue
		var amt: float = (grow if int(c[4]) == 5 else 1.0) * face
		if amt <= 0.02: continue
		var base: Vector2 = Vector2(c[0], c[1]) * k * rig.breath()
		var sz: float = float(c[3])
		for j in range(3):
			var off: Vector2 = Vector2.from_angle(deg_to_rad(float(c[2])) + (j - 1) * 0.9) * 12.0 * sz * k * (1.5 if j == 1 else 1.0)
			light(n, base + off, (3.2 + 1.2 * sin(rig.clock * 3.0 + j + float(c[0]))) * k * sz, Color(GOLD, amt))
	var ja: float = rig.jaw_angle()
	# The command unit: a big golden gem set in its forehead. Shielded, it is dark glass under a
	# cage of eight drones; after an attack the cage opens into a ring and the gem blazes. It flares
	# before it fires.
	var cp: Vector2 = rig.command_point()
	var beat := 0.85 + 0.15 * sin(rig.clock * 5.0)
	var lit: float = rig.command_light
	var bare: float = clampf(rig.shield_open, 0.0, 1.0)
	var flare: float = rig.eye_glow if rig.phase in ["gaze_tell", "gaze"] else 0.0
	var blaze: float = maxf(bare, flare) * (1.0 - rig.stone)
	if lit > 0.01 or rig.phase != "enter":
		draw_gem(n, cp, 42.0 * k, lit, blaze, rig.clock, rig.stone)
		# The cage: over the gem while shielded, a ring round it when open.
		for j in range(8):
			var a: float = j * TAU / 8.0 + rig.clock * 0.8 * bare
			var closed: Vector2 = Vector2.from_angle(a) * Vector2(20.0, 30.0) * (0.55 if j % 2 == 0 else 0.95) * k
			var open: Vector2 = Vector2.from_angle(a) * Vector2(46.0, 58.0) * k
			# (sf77: brighter and bigger while they cage the dark gem in its super.)
			light(n, cp + closed.lerp(open, bare), (5.6 + 2.4 * rig.stone) * k, Color(0.75, 1.0, 1.0, 0.7 + 0.3 * lit))
	# The kaleidoscope's arms: a thin beam of light between neighbouring drones of an arm (not
	# across the safe ring, nor across a drone shot out).
	if rig.phase == "kaleido":
		var ring3: float = rig.kalei_ring()
		for a in range(rig.kalei.size()):
			var ids: Array = rig.kalei[a]
			var pairs3: int = maxi(1, rig.kalei.size() / 2)
			var hue := Color.from_hsv(fposmod(float(a % pairs3) / pairs3 + rig.clock * 0.05, 1.0), 0.85, 1.0)
			for j in range(ids.size() - 1):
				var i0: int = ids[j]
				var i1: int = ids[j + 1]
				if not rig.alive[i0] or not rig.alive[i1]: continue
				if rig.kalei_radius(j + 1, ring3) - rig.kalei_radius(j, ring3) > KALEI_STEP * 1.5: continue
				n.draw_line(rig.pos[i0], rig.pos[i1], Color(hue, 0.35), 2.0)
	# Every drone: a light in its colour (red while it flies free to attack).
	var eye_col: Color = rig.eye_color()
	var free_phase: bool = rig.phase in ["burst", "swarm", "wall_tell", "wall"]
	var broken: bool = form >= 2
	var kaleido: bool = rig.kaleido_active()
	var imaging: bool = rig.image_active()
	var pts_col: Array = Ships.SHIPS[rig.image_ship].c
	var pts_kind: Array = Ships.SHIPS[rig.image_ship].k
	for i in range(rig.count()):
		if not rig.alive[i]: continue
		var a: float = rig.drone_alpha(i)
		if a < 0.03: continue
		var d: Vector4 = D.DRONES[i]
		var kind := int(d.w)
		var p: Vector2 = rig.pos[i]
		if broken and rig.phase != "enter":
			p += Vector2(sin(rig.clock * 23.0 + i), cos(rig.clock * 19.0 + i * 1.7)) * 1.6 * k
		var col: Color = OUTLINE
		var r: float = 6.0
		var glow_k: float = 1.3
		match kind:
			1:
				col = FEATURE
				r = 5.2
				glow_k = 1.0
			2:
				col = eye_col
				r = 5.6 * (1.0 + 0.5 * rig.eye_glow)
				glow_k = 1.0
			3:
				col = FILL
				r = 3.6
				a *= 0.6 if face < 0.5 else 0.45
				glow_k = 1.0
		if broken and kind == 1: col = col.lerp(RED, 0.6)
		var flying: bool = free_phase and (rig.phase in ["burst", "swarm"] or rig.wall.has(i))
		if flying: col = col.lerp(RED, 0.7)
		if kaleido and rig.kalei_arm[i] >= 0:
			# Each arm its own colour, mirrored arms alike: a kaleidoscope. Dim while they gather.
			var arm: int = rig.kalei_arm[i]
			var pairs: int = maxi(1, rig.kalei.size() / 2)
			col = Color.from_hsv(fposmod(float(arm % pairs) / pairs + rig.clock * 0.05, 1.0), 0.85, 1.0)
			r = 6.0
			glow_k = 1.2
			if rig.phase == "kaleido_tell": a *= 0.55
		elif imaging and rig.image_slot[i] >= 0:
			# The copy of the ship: its own colours, brightened and flushed red; its engine burns.
			var j: int = rig.image_slot[i]
			var sc: Color = pts_col[j]
			col = Color(minf(1.0, sc.r * 0.6 + 0.45), minf(1.0, sc.g * 0.6 + 0.4), minf(1.0, sc.b * 0.6 + 0.45)).lerp(RED, 0.3)
			r = 5.0 if pts_kind[j] == 0 else 3.8
			glow_k = 1.2
			if pts_kind[j] == 2:
				col = Color(1.0, 0.55 + 0.3 * sin(rig.clock * 40.0 + i), 0.3)
			if rig.phase == "image_form": a *= 0.5 + 0.5 * clampf(rig.timer / 1.2, 0.0, 1.0)
		light(n, p, r * k, Color(col.r * bright * glow_k, col.g * bright * glow_k, col.b * bright * glow_k, a))
	# Seven existing drones carry a silver facet. Their real positions follow every formation.
	for i: int in FACE_SHARDS:
		if not rig.alive[i]: continue
		var d: Vector4 = D.DRONES[i + 1] - D.DRONES[i - 1]
		var angle := Vector2(d.x, d.y).angle()
		if rig.part(i) == 3: angle -= ja
		draw_shard(n, rig.pos[i], angle, k, 0.85)
	if rig.phase in ["image_form", "image"]: draw_loadout(n, rig)
	# The corner of the mouth turns up while it smiles (sectors 1–4, mouth shut).
	var shut: float = clampf(1.0 - ja / 0.12, 0.0, 1.0) * face
	if stage < 5 and shut > 0.02:
		var tail: Vector2 = D.SMILE[D.SMILE.size() - 1]
		var corner: Vector2 = D.SMILE[D.SMILE.size() - 2]
		for j in range(2):
			light(n, corner.lerp(tail, (j + 1) / 2.0) * k * rig.breath(), 5.2 * k, Color(FEATURE, shut))
	draw_ring(n, rig)
	# Warnings: the squads' marks, the wall's gap.
	for m in rig.danger_points():
		var mk: Vector2 = m
		var blink := 0.5 + 0.5 * sin(rig.clock * 20.0)
		n.draw_arc(mk, 30.0 + 6.0 * blink, 0, TAU, 24, Color(1.0, 0.3, 0.25, 0.85), 2.5)
		n.draw_line(mk + Vector2(-44, 0), mk + Vector2(-22, 0), Color(1, 0.3, 0.25, 0.8), 2)
		n.draw_line(mk + Vector2(22, 0), mk + Vector2(44, 0), Color(1, 0.3, 0.25, 0.8), 2)
	if rig.phase == "kaleido_tell":
		# The safe ring (the arms' gaps), and where each arm will lie.
		var kc: Vector2 = rig.kalei_centre()
		var ring: float = rig.kalei_ring()
		var pulse := 0.5 + 0.5 * sin(rig.clock * 14.0)
		n.draw_arc(kc, ring, 0, TAU, 96, Color(0.45, 1.0, 0.7, 0.18 + 0.1 * pulse), KALEI_GAP)
		n.draw_arc(kc, ring - KALEI_GAP * 0.5, 0, TAU, 96, Color(0.45, 1.0, 0.7, 0.6), 2.0)
		n.draw_arc(kc, ring + KALEI_GAP * 0.5, 0, TAU, 96, Color(0.45, 1.0, 0.7, 0.6), 2.0)
		for a in range(rig.kalei.size()):
			var dir := Vector2.from_angle(rig.kalei_angle(a))
			var near: float = rig.kalei_radius(0, ring)
			var far: float = rig.kalei_radius(KALEI_PER - 1, ring)
			for seg in range(int(near), int(far), 36):
				var r0 := float(seg)
				if absf(r0 - ring) < KALEI_GAP * 0.5: continue
				n.draw_line(kc + dir * r0, kc + dir * (r0 + 18.0), Color(1.0, 0.35, 0.3, 0.45), 2.0)
	if rig.phase == "kaleido":
		# The safe ring stays faintly marked while the arms turn.
		var kc2: Vector2 = rig.kalei_centre()
		var ring2: float = rig.kalei_ring()
		n.draw_arc(kc2, ring2 - KALEI_GAP * 0.5, 0, TAU, 96, Color(0.45, 1.0, 0.7, 0.25), 2.0)
		n.draw_arc(kc2, ring2 + KALEI_GAP * 0.5, 0, TAU, 96, Color(0.45, 1.0, 0.7, 0.25), 2.0)
	if rig.image_active() and rig.muzzle_flash > 0.0:
		for m in rig.image_muzzles_local():
			light(n, m, 9.0 * rig.muzzle_flash, Color(1.0, 0.5, 0.45, rig.muzzle_flash))
	if rig.phase == "wall_tell":
		var g: float = rig.gap_y
		var alpha := 0.18 + 0.12 * sin(rig.clock * 16.0)
		n.draw_rect(Rect2(rig.left_x, g - WALL_GAP * 0.5, rig.right_x - rig.left_x, WALL_GAP), Color(0.45, 1.0, 0.7, alpha))

## The forehead gem: a big tall faceted oval of golden-yellow crystal in a silver setting, dark glass when it is
## shielded, blazing (with light rays) when it is bare.
static func draw_shard(n: Node2D, p: Vector2, angle: float, size: float, alpha: float) -> void:
	n.draw_set_transform(p, angle, Vector2.ONE * size)
	n.draw_colored_polygon(shard_base, Color(0.32, 0.29, 0.53, alpha))
	n.draw_colored_polygon(shard_top, Color(0.81, 0.79, 1.0, alpha))
	n.draw_set_transform(Vector2.ZERO)

static func draw_loadout(n: Node2D, rig: RefCounted) -> void:
	var build: Loadout = rig.copy
	var centre: Vector2 = rig.image_centre()
	for i in build.orbiter_count():
		draw_shard(n, build.orb(centre, i, rig.clock), rig.clock * 2.6 + i, 0.84, 0.9)
	for i in build.wingmen():
		var at := build.wing(centre, i)
		draw_shard(n, at, 0.0, 1.2, 1.0)
		n.draw_line(at - Vector2(8,0), at + Vector2(6,-7), PINK, 2.0)
		n.draw_line(at - Vector2(8,0), at + Vector2(6,7), PINK, 2.0)
	if build.barriers > 0 or rig.shield_flash > 0.0:
		n.draw_arc(centre, 97.0, PI-0.75, PI+0.75, 18, Color(CYAN,0.35+0.6*rig.shield_flash), 2.5)
	if build.has("freeze") or build.has("cryocharge"):
		n.draw_arc(centre, 82.0 + 30.0 * build.lv("cryocharge"), PI-0.6, PI+0.6, 18, Color(CYAN,0.27), 2.0)
	if rig.charge_locked and rig.image_left > RELEASE:
		var charge := clampf(1.0 - (rig.image_left - RELEASE) / VOLLEY_CHARGE, 0.0, 1.0)
		var tint := Color("#c397f3").lerp(Color("#fff2dc"), charge)
		for offset in build.muzzle_offsets:
			light(n, centre + offset, lerpf(7.0, 17.0, charge), tint)
		# Sparks gather inward from the locked directions, then give way to the outgoing bolts.
		var spark_texture := glow()
		for lane in build.pattern:
			var gun := build.gun(centre, lane)
			var dir: Vector2 = lane[1].rotated(build.aim_turn)
			for i in 2:
				var travel := fposmod(charge * 1.65 + 0.5 * i + 0.27 * dir.y, 1.0)
				var at := gun + dir * lerpf(76.0, 15.0, travel)
				var twinkle := sin(PI * travel)
				var size := Vector2(9.0, 7.0) * (0.8 + 0.4 * charge)
				n.draw_texture_rect(spark_texture, Rect2(at - size * 0.5, size), false, Color(tint, twinkle))

static func draw_gem(n: Node2D, c: Vector2, size: float, lit: float, blaze: float, clock: float, grey: float = 0.0) -> void:
	var h := size
	var w := size * 0.68
	var glow := 0.25 + 0.75 * blaze
	if blaze > 0.05:
		for r in range(6):
			var a := clock * 0.4 + r * TAU / 6.0
			var ray := Vector2.from_angle(a) * size * (1.9 + 0.3 * sin(clock * 3.0 + r))
			n.draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a + 0.12) * size * 0.5, c + ray, c + Vector2.from_angle(a - 0.12) * size * 0.5]), Color(1.0, 0.9, 0.45, 0.2 * blaze * lit))
	light(n, c, size * (0.9 + 0.6 * blaze), Color(1.0, 0.82, 0.3, (0.25 + 0.6 * blaze) * lit * (1.0 - grey)))
	# The outline: a tall octagon (an oval cut stone).
	var ring := PackedVector2Array()
	for i in range(8):
		var a := -PI / 2.0 + i * TAU / 8.0
		ring.append(c + Vector2(cos(a) * w, sin(a) * h))
	n.draw_colored_polygon(ring, Color(0.55, 0.6, 0.72, lit))
	var inner := PackedVector2Array()
	for p in ring: inner.append(c + (p - c) * 0.84)
	# Facets: each triangle from the centre, lit from the upper left, brighter as it blazes.
	for i in range(8):
		var a0: Vector2 = inner[i]
		var a1: Vector2 = inner[(i + 1) % 8]
		var mid := (a0 + a1) * 0.5 - c
		var shade := 0.55 + 0.45 * maxf(0.0, mid.normalized().dot(Vector2(-0.6, -0.8)))
		var base := Color(0.5, 0.36, 0.06).lerp(Color(1.0, 0.86, 0.3), glow).lerp(Color(0.16, 0.16, 0.22), grey)
		n.draw_colored_polygon(PackedVector2Array([c, a0, a1]), Color(base.r * shade, base.g * shade, base.b * shade, lit))
	# A table facet in the middle and a glint.
	var table := PackedVector2Array()
	for p in inner: table.append(c + (p - c) * 0.45)
	n.draw_colored_polygon(table, Color(0.85, 0.62, 0.12, lit).lerp(Color(1.0, 0.97, 0.75, lit), glow * 0.8).lerp(Color(0.24, 0.24, 0.32, lit), grey))
	n.draw_polyline(inner + PackedVector2Array([inner[0]]), Color(0.85, 0.9, 1.0, 0.7 * lit), 1.5)
	n.draw_circle(c + Vector2(-w * 0.3, -h * 0.35), size * 0.1, Color(1, 1, 1, 0.8 * lit))

## The orbiting ring of drones (sector 3+): gold lights, red when it charges.
static func draw_ring(n: Node2D, rig: RefCounted) -> void:
	var pts: Array = rig.ring_points()
	if pts.is_empty() or rig.phase == "enter": return
	var charging: bool = rig.phase == "ring_tell"
	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		var beat: float = 0.6 + 0.4 * sin(rig.clock * (18.0 if charging else 3.0) + i)
		light(n, p, (5.0 if charging else 4.0) * rig.k, Color(RED if charging else GOLD, 0.6 + 0.4 * beat))

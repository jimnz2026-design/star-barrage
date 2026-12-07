extends Node2D
const Quality = preload("res://scripts/quality.gd")
## One captured finger controls movement; other fingers remain available for the fire buttons.
## Flight keeps running with no finger down (sf73, Jim: the automatic pause when idle is gone);
## the PAUSE button (top right) or the phone's back button pauses, and a touch anywhere resumes.
const CombatArt = preload("res://scripts/combat_art.gd")
## (sf106) The menu style: the end-of-run buttons, and the count badges and cooldown ring shared
## with the keyboard HUD.
const Ui = preload("res://scripts/ui_style.gd")
## (sf90) In the top bar's right end, which touch leaves free (the counts are on the buttons).
const PAUSE_CENTER := Vector2(1236, 39)
const PAUSE_RADIUS := 24.0
## (sf157, Jim: "Fix the arrangement of the armories") The big MISSILE button in the corner, and
## round it, evenly on one arc (ARC_RADIUS from its centre, ARC_STEP degrees apart from ARC_FROM,
## going up and round), a fixed slot each for the LASER, the SHIELD, the BLAST BOMB, the ICE BOMB
## and the DASH. A slot whose button is not aboard is left empty; the others never move.
const MISSILE_CENTER := Vector2(1164, 592)
const MISSILE_RADIUS := 58.0
const ARC_RADIUS := 166.0
const ARC_FROM := 172.0
const ARC_STEP := 30.0
## The slots' centres (MISSILE_CENTER + ARC_RADIUS at ARC_FROM + ARC_STEP * slot, rounded).
const LASER_CENTER := Vector2(1000, 615)
const LASER_RADIUS := 42.0
## (sf127) SHIELD: shown while an ARMORY shield is carried; tap to raise it.
const SHIELD_CENTER := Vector2(1010, 530)
const SHIELD_RADIUS := 36.0
const SHIELD := Color("8ee6ff")
## (sf109) BLAST BOMB: shown while a bomb is aboard.
const BOMB_CENTER := Vector2(1062, 461)
const BOMB_RADIUS := 36.0
const BOMB := Color("ff8a5c")
## (sf135) ICE BOMB: shown while one is aboard; tap to freeze everything but the ship.
const ICE_CENTER := Vector2(1141, 428)
const ICE_RADIUS := 36.0
## Wren (or DASH THRUSTERS) only: DASH, the arc's last slot, over the missile's right side.
const DASH_CENTER := Vector2(1226, 438)
const DASH_RADIUS := 36.0
const ICE := Color("d6f2ff")
const ORANGE := Color("ffb050")
const MINT := Color("8ee6d8")
## The end screen's AGAIN and HANGAR buttons (sf145: top right, smaller, while the next-region card
## is up: game.END_AGAIN / END_HANGAR).
const LAUNCH_AT := Vector2(145, 365)
const LAUNCH_SIZE := Vector2(280, 76)
const HANGAR_AT := Vector2(455, 365)
const HANGAR_SIZE := Vector2(280, 76)
var launch_aside := false
const AMBER := Color("ffdc7a")
## Touch sensitivity (%, TOUCH in the settings): how far a thumb must move from the pad's centre
## for full speed. 50% is the original thumb pad and the default again (sf73, Jim: "restore the
## movement to the very first default"): full speed at 75 px, a 10 px dead zone, and the knob
## shows the direction (it reaches 60 px out at full speed). 75%: 45 px; 100%: 24 px.
const THROW := {50: 75.0, 75: 45.0, 100: 24.0}
const DEAD := 10.0
var game: Node2D
var direction := Vector2.ZERO
var finger := -1
var center := Vector2(160, 548)
var active := false
var launch: Button
var hangar_button: Button
var world_button: Button
var autopilot_button: Button
var quality_button: Button
var touch_button: Button
var knob := Vector2.ZERO
var stats_button: Button
var tower_button: Button
var takeover_button: Button
var touches := {}
var missile_flash := 0.0
var laser_flash := 0.0
var clock := 0.0
var laser_pop := 0.0
var had_laser := 0
var last_state := ""
## (sf106) How far a phone's cutout or rounded corner reaches into the picture (left, top, right,
## bottom; ui_style.gd). Zero on nearly every phone (the 16:9 picture's side bars hold the cutout)
## and always on desktop; when it is not, the corner controls step in by it.
var inset := Vector4.ZERO
var base_center := Vector2(160, 548)

func pause_at() -> Vector2: return PAUSE_CENTER + Vector2(-inset.z, inset.y)
func missile_at() -> Vector2: return MISSILE_CENTER + Vector2(-inset.z, -inset.w)
func laser_at() -> Vector2: return LASER_CENTER + Vector2(-inset.z, -inset.w)
func dash_at() -> Vector2: return DASH_CENTER + Vector2(-inset.z, -inset.w)
func bomb_at() -> Vector2: return BOMB_CENTER + Vector2(-inset.z, -inset.w)
func hits_bomb(at: Vector2) -> bool:
	return game.bombs > 0 and at.distance_to(bomb_at()) <= BOMB_RADIUS + 10
func shield_at() -> Vector2: return SHIELD_CENTER + Vector2(-inset.z, -inset.w)
func hits_shield(at: Vector2) -> bool:
	return game.shields > 0 and at.distance_to(shield_at()) <= SHIELD_RADIUS + 10
func ice_at() -> Vector2: return ICE_CENTER + Vector2(-inset.z, -inset.w)
func hits_ice(at: Vector2) -> bool:
	return game.ices > 0 and at.distance_to(ice_at()) <= ICE_RADIUS + 10

func update_inset() -> void:
	inset = Ui.safe_insets(get_viewport())
	center = base_center + Vector2(inset.x, -inset.w)
	if game != null: game.hud_inset = inset
	queue_redraw()

func _ready() -> void:
	z_index = 30
	update_inset()
	get_viewport().size_changed.connect(update_inset)
	launch = button(LAUNCH_AT, LAUNCH_SIZE, "LAUNCH")
	# Launch on touch-down so the launching finger is already holding the flight.
	launch.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	launch.pressed.connect(func():
		if game.paused:
			resume()
		else:
			reset()
			# (After a run, LAUNCH flies the same mode again: the tower, or the campaign; after a
			# defeat in the tower it is the REMATCH of that floor, sf104.)
			if game.state == "title": game.start_game()
			else: game.play_again()
		game.queue_redraw())
	hangar_button = button(HANGAR_AT, HANGAR_SIZE, "HANGAR")
	# (sf141) After a run, HANGAR is the home screen.
	hangar_button.pressed.connect(game.go_home)
	# Choose where to fly: opens the star map (planets, then their regions).
	world_button = button(Vector2(765, 365), Vector2(330, 76), "STAR MAP")
	world_button.pressed.connect(func():
		game.open_map()
		last_state = ""
		sync())
	# Autopilot: let the game fly itself so a run can be watched.
	# Tap to cycle: OFF → THIS WORLD → ALL WORLDS (flies World 1, 2 and 3 in a row).
	autopilot_button = button(Vector2(765, 455), Vector2(330, 64), "AUTOPILOT: OFF")
	autopilot_button.add_theme_font_size_override("font_size", 20)
	autopilot_button.pressed.connect(func():
		game.cycle_autopilot()
		last_state = ""
		sync())
	# Graphics quality (LOW for phones that struggle) and the frame stats overlay.
	quality_button = button(Vector2(765, 531), Vector2(160, 52), "GFX: HIGH")
	quality_button.add_theme_font_size_override("font_size", 15)
	quality_button.pressed.connect(func():
		game.cycle_graphics()
		last_state = ""
		sync())
	touch_button = button(Vector2(935, 531), Vector2(160, 52), "TOUCH: 100%")
	touch_button.add_theme_font_size_override("font_size", 18)
	touch_button.pressed.connect(func():
		game.cycle_touch()
		last_state = ""
		sync())
	stats_button = button(Vector2(765, 595), Vector2(330, 52), "FRAME STATS: OFF")
	stats_button.add_theme_font_size_override("font_size", 18)
	stats_button.pressed.connect(func():
		game.toggle_frame_stats()
		last_state = ""
		sync())
	# The Boss Tower (sf71): endless bosses, each floor tougher.
	tower_button = button(Vector2(145, 600), Vector2(280, 52), "BOSS TOWER")
	tower_button.add_theme_font_size_override("font_size", 20)
	tower_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	tower_button.pressed.connect(func():
		reset()
		game.start_tower()
		game.queue_redraw())
	takeover_button = button(Vector2(520, 124), Vector2(240, 48), "TAKE CONTROL")
	takeover_button.add_theme_font_size_override("font_size", 18)
	takeover_button.pressed.connect(func():
		game.set_autopilot(false)
		reset()
		last_state = ""
		sync())
	sync()

func button(at: Vector2, dimensions: Vector2, caption: String) -> Button:
	var result := Button.new()
	result.position = at
	result.size = dimensions
	result.text = caption
	Ui.style_button(result, "primary" if caption == "LAUNCH" else "secondary", 24)
	add_child(result)
	return result

func reset() -> void:
	finger = -1
	direction = Vector2.ZERO
	knob = Vector2.ZERO
	queue_redraw()

## Forget every finger, e.g. when the app loses focus and touches may never be released.
func release_all() -> void:
	touches.clear()
	reset()

func resume() -> void:
	game.paused = false
	game.queue_redraw()

## The PAUSE button: the flight waits until a touch anywhere resumes it.
func pause() -> void:
	game.paused = true
	reset()
	game.queue_redraw()

func sync() -> void:
	var key := "%s/%s/%d/%s/%s/%s/%s/%s/%d/%s" % [game.state, game.paused, game.world, game.autopilot_on, game.autopilot_tour, game.autopilot_bosses, game.drafting, game.tower, game.profile.tower_best, game.daily] + str(game.convoy != null) + "/%s/%d/%s/%s" % [game.can_rematch(), game.tower_floor, game.boss_rush, game.next_shown()]
	if key == last_state: return
	last_state = key
	active = game.state == "playing" and not game.paused and not game.drafting
	if not active:
		finger = -1
		direction = Vector2.ZERO
		knob = Vector2.ZERO
	# While paused in flight, touching anywhere resumes; no button needed.
	launch.visible = game.state not in ["title", "hangar", "transition", "playing", "map", "boss_tips"]
	launch.text = "LAUNCH" if game.state == "title" else game.again_label()
	tower_button.visible = launch.visible
	tower_button.text = "BOSS TOWER" if game.profile.tower_best == 0 else "BOSS TOWER  /  BEST %d" % game.profile.tower_best
	if game.can_rematch(): tower_button.text = "NEW TOWER  /  BEST %d" % game.profile.tower_best
	hangar_button.visible = launch.visible
	world_button.visible = launch.visible
	autopilot_button.visible = launch.visible
	autopilot_button.text = "AUTOPILOT: %s" % game.autopilot_mode()
	quality_button.visible = launch.visible
	quality_button.text = "GFX: %s" % game.graphics_label()
	touch_button.visible = launch.visible
	touch_button.text = "TOUCH: %d%%" % game.profile.touch_sens
	stats_button.visible = launch.visible
	stats_button.text = "FRAME STATS: %s" % ("ON" if game.show_frame_stats else "OFF")
	# (sf141, sf143) Every end screen: AGAIN and HANGAR only (and the ad offer and the NEXT REGION
	# card, game.gd).
	if game.bare_end():
		for b in [tower_button, world_button, autopilot_button, quality_button, touch_button, stats_button]: b.visible = false
	# (sf145) With the next-region card up, FLY AGAIN and HANGAR step aside to the top right, smaller
	# (the card's FLY THERE is the main button).
	var aside: bool = game.next_shown()
	if aside != launch_aside:
		launch_aside = aside
		launch.position = game.END_AGAIN.position if aside else LAUNCH_AT
		launch.size = game.END_AGAIN.size if aside else LAUNCH_SIZE
		Ui.style_button(launch, "secondary" if aside else "primary", 21 if aside else 24)
		hangar_button.position = game.END_HANGAR.position if aside else HANGAR_AT
		hangar_button.size = game.END_HANGAR.size if aside else HANGAR_SIZE
		Ui.style_button(hangar_button, "secondary", 21 if aside else 24)
	takeover_button.visible = game.state == "playing" and game.autopilot_on
	world_button.text = "MAP: %s" % ["THE HIVE","DROWNED MOON","HOLLOW MOON","THE FOUNDRY","THE SILK DEEP","MIRROR REACH","MOLTEN CRAG","FROZEN WASTE","ABYSSAL TRENCH","EMBER SKY","IRON FRONT","WHITE STEPPE","THORN GARDEN","WRECK SHOALS","SINGING FEN","GLASSWORKS","RIME FOREST","GLASS SEA"][game.profile.world-1]
	world_button.add_theme_font_size_override("font_size", 21)
	queue_redraw()

func _process(delta: float) -> void:
	sync()
	clock += delta
	missile_flash = maxf(0.0, missile_flash-delta)
	laser_flash = maxf(0.0, laser_flash-delta)
	laser_pop = maxf(0.0, laser_pop-delta)
	# The laser button only exists while a charge is stored; it pops on every pickup.
	if game.laser > had_laser: laser_pop = 0.6
	had_laser = game.laser
	if active or (game.state == "playing" and game.paused):
		queue_redraw()

func hits_pause(at: Vector2) -> bool:
	return at.distance_to(pause_at()) <= PAUSE_RADIUS+12

func hits_missile(at: Vector2) -> bool:
	return game.missiles > 0 and at.distance_to(missile_at()) <= MISSILE_RADIUS+10

func has_dash() -> bool:
	return game.can_dash()

func hits_dash(at: Vector2) -> bool:
	return has_dash() and at.distance_to(dash_at()) <= DASH_RADIUS+10

## (sf165, Jim: "Create a buy armory button when there are no armories") With nothing from the
## ARMORY aboard (no missile, laser, shield, blast bomb or ice bomb), the missile's corner holds
## BUY ARMORY: a tap pauses the flight on the pause screen's ARMORY row.
func no_armory() -> bool:
	return game.missiles <= 0 and game.laser <= 0 and game.shields <= 0 and game.bombs <= 0 and game.ices <= 0

func hits_buy(at: Vector2) -> bool:
	return no_armory() and at.distance_to(missile_at()) <= MISSILE_RADIUS + 10

func hits_laser(at: Vector2) -> bool:
	return at.distance_to(laser_at()) <= LASER_RADIUS+10

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = true
		else:
			touches.erase(event.index)
	if game.state != "playing":
		return
	if event is InputEventScreenTouch and event.pressed and game.paused:
		# The pause screen's QUIT REGION button handles its own taps.
		if game.quit_button_hit(event.position): return
		# (sf162) Nor while its SETTINGS (or, sf166, the in-flight ARMORY) are open: a stray tap
		# there should not resume the flight.
		if game.pause_settings or game.armory_open: return
		resume()
		sync()
	if not active:
		return
	if event is InputEventScreenTouch:
		# (sf171) BUY SHIELD / FREE SHIELD (top right) answer any finger, so the pad's thumb flies on.
		if event.pressed and game.rescue_touch(event.position):
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_pause(event.position):
			pause()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and game.laser > 0 and hits_laser(event.position):
			if game.laser > 0: laser_flash = 0.18
			game.activate_laser()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_bomb(event.position):
			game.blast_bomb()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_shield(event.position):
			game.raise_shield()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_ice(event.position):
			game.ice_bomb()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_dash(event.position):
			game.dash()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_buy(event.position):
			# (sf165) BUY ARMORY; (sf166) it opens the in-flight ARMORY with its previews (the flight
			# paused under it; BACK resumes).
			reset()
			game.open_flight_armory()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and hits_missile(event.position):
			if game.fire_missile(): missile_flash = 0.18
			get_viewport().set_input_as_handled()
			return
		if event.index == finger and (not event.pressed or event.canceled):
			finger = -1
			direction = Vector2.ZERO
			knob = Vector2.ZERO
		elif event.pressed and finger == -1 and event.position.distance_to(center) <= 110:
			finger = event.index
			# (A thumb that lands on the pad moves at once: no dead zone on the first touch.)
			var throw: float = THROW.get(game.profile.touch_sens, 75.0)
			direction = ((event.position - center) / throw).limit_length()
			knob = direction * 60.0
	elif event is InputEventScreenDrag:
		# A finger that slides onto the pad (for example from LAUNCH) takes over movement.
		if finger == -1 and event.position.distance_to(center) <= 95:
			finger = event.index
		if event.index == finger:
			steer(event.position - center)
	queue_redraw()

## (sf119) How much the ship is over the pad: 0 when clear of it by PAD_CLEAR px, 1 inside its ring.
const PAD_RADIUS := 85.0
const PAD_CLEAR := 70.0
func pad_cover() -> float:
	var gap: float = game.player.distance_to(center) - PAD_RADIUS
	return clampf(1.0 - gap / PAD_CLEAR, 0.0, 1.0)

## The thumb's offset from the pad's centre sets the direction (full speed at THROW px).
func steer(offset: Vector2) -> void:
	var throw: float = THROW.get(game.profile.touch_sens, 75.0)
	direction = Vector2.ZERO if offset.length() < DEAD else offset.limit_length(throw) / throw
	knob = direction * 60.0

func draw_fire_button(at: Vector2, radius: float, tint: Color, enabled: bool, flash: float) -> void:
	var alpha := 1.0 if enabled else 0.4
	draw_circle(at, radius+6, Color(tint, 0.12*alpha))
	draw_circle(at, radius, Color(0.02, 0.07, 0.1, 0.72))
	draw_circle(at, radius-5, Color(tint, 0.1*alpha+flash*2.0))
	draw_arc(at, radius, 0, TAU, 48, Color(tint, 0.85*alpha), 3)
	draw_arc(at, radius-7, PI*1.1, PI*1.9, 24, Color(1, 1, 1, 0.18*alpha), 2)

func _draw() -> void:
	if game.state == "playing" and game.paused:
		# (Not over the in-flight ARMORY or SETTINGS pages: a tap there does not resume.)
		if game.armory_open or game.pause_settings: return
		# Show where to put a thumb back down.
		var beat := 0.5+0.5*sin(clock*4.0)
		draw_arc(center, 85+beat*8, 0, TAU, 48, Color(MINT, 0.35+0.4*beat), 3)
		return
	if not active:
		return
	# (sf119, Jim: "I cant see my ship because of the movement pad") The pad is see-through, and
	# it fades to a faint outline while the ship flies over or near it; a ring then marks the ship.
	var near := pad_cover()
	var fade := lerpf(1.0, 0.22, near)
	draw_circle(center, 85, Color(0.03, 0.12, 0.16, 0.3 * (1.0 - near)))
	draw_arc(center, 85, 0, TAU, 48, Color(0.55, 0.9, 0.85, 0.5 * fade), 2)
	if near > 0.0:
		draw_arc(center + knob, 30, 0, TAU, 32, Color(0.55, 0.9, 0.85, 0.6 * fade), 2)
		draw_arc(game.player, 44, 0, TAU, 40, Color(MINT, 0.7 * near), 2)
	else:
		draw_circle(center + knob, 30, Color(0.55, 0.9, 0.85, 0.45))
	# PAUSE: two bars in a small ring, top right.
	draw_circle(pause_at(), PAUSE_RADIUS, Color(0.02, 0.07, 0.1, 0.6))
	draw_arc(pause_at(), PAUSE_RADIUS, 0, TAU, 32, Color(MINT, 0.6), 2)
	for side in [-1, 1]:
		draw_rect(Rect2(pause_at() + Vector2(side * 6 - 3, -9), Vector2(6, 18)), Color(MINT, 0.85))
	# Missile: a rocket nosing up-right with a count badge. (sf110, Jim: "Remove missile icon
	# when it is empty") Shown only while a missile is aboard, like the laser's.
	if no_armory():
		draw_fire_button(missile_at(), MISSILE_RADIUS, Ui.GOLD, true, 0.0)
		Ui.icon(self, "armory", missile_at() + Vector2(0, -14), 15.0, Ui.GOLD)
		Ui.centered(self, missile_at().x, missile_at().y + 20, "BUY", 18, Ui.GOLD, true)
		Ui.centered(self, missile_at().x, missile_at().y + 38, "ARMORY", 12, Color(Ui.GOLD, 0.8), true)
	if game.missiles > 0:
		draw_fire_button(missile_at(), MISSILE_RADIUS, AMBER, true, missile_flash)
		game.hull_now().armory.missile.draw_icon(self, missile_at()+Vector2(-3, -6), Vector2(1, -0.8), clock)
		# (sf106) The count badge shared with the keyboard HUD (no tiny caption: the rocket says it).
		Ui.count_badge(self, missile_at()+Vector2(38, -38), game.missiles, AMBER, 18.0)
	if has_dash():
		var charged: bool = game.dash_cooldown <= 0.0
		var dash_color := MINT if game.convoy != null else ORANGE
		draw_fire_button(dash_at(), DASH_RADIUS, dash_color, charged, 0.18 if game.dash_time > 0.0 else 0.0)
		for k in range(3):
			var x := -14.0 + k * 11.0
			draw_polyline(PackedVector2Array([dash_at()+Vector2(x, -12), dash_at()+Vector2(x+9, -2), dash_at()+Vector2(x, 8)]), Color(dash_color, 0.45 + k * 0.25 if charged else 0.3), 3)
		# The cooldown ring shared with the keyboard HUD: it fills as the dash recharges.
		if not charged: Ui.cooldown_ring(self, dash_at(), DASH_RADIUS-5, 1.0 - game.dash_cooldown/game.DASH_COOLDOWN, dash_color, 4.0)
	if game.bombs > 0:
		draw_fire_button(bomb_at(), BOMB_RADIUS, BOMB, true, 0.0)
		Ui.icon(self, "bomb", bomb_at() + Vector2(-2, 2), 20.0, BOMB)
		Ui.count_badge(self, bomb_at() + Vector2(-30, -30), game.bombs, BOMB, 15.0)
	if game.shields > 0:
		# (Dim while one is already up: one at a time.)
		var up: bool = game.armor_shield > 0
		draw_fire_button(shield_at(), SHIELD_RADIUS, SHIELD, not up, 0.0)
		Ui.icon(self, "shield", shield_at() + Vector2(0, 1), 20.0, Color(SHIELD, 0.45 if up else 1.0))
		Ui.count_badge(self, shield_at() + Vector2(-30, -30), game.shields, SHIELD, 15.0)
	if game.ices > 0:
		# (Dim while a freeze is on: one at a time.)
		var cold: bool = game.ice_time > 0.0
		draw_fire_button(ice_at(), ICE_RADIUS, ICE, not cold, 0.0)
		Ui.icon(self, "ice", ice_at(), 20.0, Color(ICE, 0.45 if cold else 1.0))
		Ui.count_badge(self, ice_at() + Vector2(-30, -30), game.ices, ICE, 15.0)
	if game.laser <= 0:
		return
	# Laser: shown only while a charge is stored, with the laser module's beam symbol.
	var pop := sin(clamp(laser_pop/0.6, 0.0, 1.0)*PI)
	draw_arc(laser_at(), LASER_RADIUS+10+pop*18, 0, TAU, 48, Color(MINT, pop*0.8), 4)
	draw_fire_button(laser_at(), LASER_RADIUS, MINT, true, laser_flash)
	var col := Color(0.85, 1, 0.97)
	var emitter := laser_at()+Vector2(-18, -4)
	draw_line(emitter, laser_at()+Vector2(30, -4), Color(MINT, 0.4), 16)
	draw_line(emitter+Vector2(8, 0), laser_at()+Vector2(30, -4), col, 7)
	for k in range(4):
		var ray := Vector2.from_angle(PI*0.25+k*PI*0.5)*9
		draw_line(emitter-ray, emitter+ray, col, 3)
	for k in range(3):
		var angle := clock*2.0+k*TAU/3
		draw_rect(Rect2(emitter+Vector2.from_angle(angle)*16-Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, 0.8))
	# (sf188) In LASER WARS the laser never runs out: no count, but its cooldown as a ring that fills
	# (the button dims until it is ready).
	if game.duel and game.lw != null:
		var cool: float = float(game.lw.me.cool)
		if cool > 0.0 or game.lw.locked(game.lw.me):
			draw_circle(laser_at(), LASER_RADIUS, Color(0.02, 0.05, 0.08, 0.55))
			var u: float = 1.0 - cool / game.lw.COOLDOWN
			draw_arc(laser_at(), LASER_RADIUS + 6, -PI / 2.0, -PI / 2.0 + TAU * u, 48, Color(MINT, 0.9), 5)
		return
	# Stacked charges: the same count badge as the missiles'.
	Ui.count_badge(self, laser_at()+Vector2(-34, -34), game.laser, MINT, 16.0)

func caption(at: Vector2, text: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, at+Vector2(-50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100, 13, color)

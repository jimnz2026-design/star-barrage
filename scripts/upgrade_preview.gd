extends Node2D
## (sf90) The upgrade preview window in LOADOUT and ARMORY: a small live scene of the pilot's own
## ship using the selected part or supply on a practice snowman (practice_snowman.gd), so a player
## sees what a purchase looks like before buying it.
##
## It runs a second copy of the game in its own SubViewport: an in-memory pilot (nothing is saved,
## no supplies are used up), silent, with no waves and no monster fire. The copy fires on its own
## and ignores the keyboard (game.preview_sim); this script moves its ship. So the shots, hull
## plating, dash, halo, missiles and laser are the game's own, the pilot's upgrades included.
##   hull / utility / item: the ship on the left, the snowman on the right.
##   hull (sf109, Jim: "Combine preview of hull and weapon"): the hull's own bolts, then a volley of
##   its missiles and a laser, so a hull shows everything it changes (ship_art.gd ARSENAL).
##   (sf146, Jim: "Include blast bomb and other hull dependent animations on hull preview") It
##   opens with a blast bomb thrown into three monsters: the bomb in the hull's paint, its fireball
##   in the hull's flame; its loop is longer (HULL_LOOP). (sf147) Then its shield goes up and the
##   snowman's shots break it, in the hull's own shield look (shield_art.gd).
## LOW graphics: the window is drawn at 30 fps and, after IDLE_LOOPS loops with nothing changed,
## stops on its last frame until the selection changes or the window is tapped.
const Snowman = preload("res://scripts/practice_snowman.gd")
const Quality = preload("res://scripts/quality.gd")
const STEP := 1.0 / 60.0
## Steps in one loop of the scripted moments (5 s).
const LOOP := 300
const IDLE_LOOPS := 3
const SHIP_AT := Vector2(330, 380)
const TARGET_AT := Vector2(930, 380)
## The playfield a side view shows at least (the ship's flames to the snowman's claws).
const SIDE_VIEW := Rect2(250, 270, 780, 220)
const HULL_VIEW := Rect2(250, 200, 780, 290)
## (sf109) The hull preview's missile volley and laser, by step of its loop (sf146: after its blast
## bomb, HULL_BOMB, thrown into HULL_DECOYS; sf147: and its shield, raised at HULL_SHIELD and
## broken by the snowman's three shots (HULL_SHOTS, fired at the ship held still meanwhile); a loop
## of HULL_LOOP steps, 8 s).
const HULL_LOOP := 480
const HULL_BOMB := 40
const HULL_DECOYS := [Vector2(580, 340), Vector2(650, 390), Vector2(580, 430)]
const HULL_SHIELD := 150
const HULL_SHOTS := [100, 128, 156]
const HULL_STILL := [90, 250]
const HULL_MISSILES := [270, 286, 302]
const HULL_LASER := 390
## (sf109) The shield preview's three shots, and the bomb's moment, by step of the loop.
const SHIELD_SHOTS := [20, 110, 200]
const BOMB_AT := 150
## (sf135) Where the bomb preview's monsters sit (four round the bomb's landing spot, one beyond),
## and when the ice bomb goes off in its preview.
const BOMB_DECOYS := [Vector2(560, 330), Vector2(640, 380), Vector2(560, 430), Vector2(500, 380), Vector2(900, 300)]
const ICE_AT := 70

## Where the window sits on its screen.
var rect := Rect2(0, 0, 640, 180)
## The pilot it previews (levels, ship and equipment are copied; it is never changed).
var source: RefCounted
var mode := ""
var id := ""
var viewport: SubViewport
var sim: Node2D
var target: Node2D
var snowman: Node2D
var step := 0
var carry := 0.0
var loops := 0
var frozen := false
var frame_odd := false
## The view: game point at the window's top-left, and game → window scale.
var origin := Vector2.ZERO
var zoom := 1.0
var font := ThemeDB.fallback_font

## Shows a look ("hull", "companion"; sf107) or a supply ("item": "missile", "laser", "shield", "bomb").
func show_part(slot: String, part: String) -> void:
	if sim == null: build()
	sync_pilot()
	if slot == "companion":
		# (sf107) A companion: the ship flies with one Wingman, in this look.
		sim.profile.companion = part
		sim.profile.manta_owned = true
		sim.profile.companions_owned = [part]
	elif slot != "item":
		sim.profile.equipment[slot] = part
		if not sim.profile.gear_owned.has(part): sim.profile.gear_owned.append(part)
	mode = slot
	id = part
	restart()

func build() -> void:
	viewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	# (Loaded here, not preloaded: the game's own script preloads the screens that use this one.)
	sim = load("res://scenes/main.tscn").instantiate()
	sim.profile_path = ""
	sim.mobile_mode = false
	sim.preview_sim = true
	sim.skills_enabled = false
	sync_pilot()
	# The copy sets the graphics quality as it starts; it gets the pilot's, and the game's own
	# setting is put back regardless.
	var low: bool = Quality.low
	var scale_mode := get_tree().root.content_scale_mode
	viewport.add_child(sim)
	Quality.low = low
	get_tree().root.content_scale_mode = scale_mode
	# (Its frame stats and AUTO graphics belong to the real game; this window steps it.)
	sim.set_process(false)
	sim.set_physics_process(false)
	if sim.hud_layer != null: sim.hud_layer.visible = false
	sim.set_world(1)
	snowman = Snowman.new()
	sim.add_child(snowman)

func sync_pilot() -> void:
	if source == null: return
	var p = sim.profile
	p.ship = source.ship
	p.ship_levels = source.ship_levels.duplicate(true)
	p.equipment = source.equipment.duplicate()
	p.gear_owned = source.gear_owned.duplicate()
	p.companion = source.companion
	p.manta_owned = source.manta_owned
	p.companions_owned = source.companions_owned.duplicate()
	p.graphics = source.graphics
	p.auto_low = source.auto_low

func restart() -> void:
	sim.start_game()
	if mode == "companion": sim.build.levels["wingman"] = 1
	sim.elapsed = 20.0
	step = 0
	loops = 0
	carry = 0.0
	frozen = false
	target = null
	sim.player = SHIP_AT
	if not (mode == "utility" and id == "salvage"):
		target = sim.spawn("jelly", TARGET_AT)
		target.hp = 99999
		target.max_hp = 99999
		target.visible = false
		target.set_meta("bomb_proof", true)
	snowman.target = target
	snowman.visible = target != null
	layout()
	advance()
	queue_redraw()

## Fits the view to the window (a side view of ship and snowman, or the hull close-up), drawn at
## the screen's own resolution (up to 2×) so the pixel art stays crisp.
func layout() -> void:
	var k := clampf(get_viewport().get_final_transform().get_scale().x if is_inside_tree() else 1.0, 1.0, 2.0)
	# (sf146) A hull's view reaches higher, for its blast bomb's arc.
	var view := HULL_VIEW if mode == "hull" else SIDE_VIEW
	zoom = minf(rect.size.x / view.size.x, rect.size.y / view.size.y)
	var centre := view.get_center()
	origin = centre - rect.size / zoom * 0.5
	viewport.size = Vector2i((rect.size * k).round())
	viewport.canvas_transform = Transform2D(0.0, Vector2(zoom * k, zoom * k), 0.0, -origin * zoom * k)

## Steps in one loop of this preview's scripted moments.
func loop_len() -> int:
	return HULL_LOOP if mode == "hull" else LOOP

## One step (1/60 s) of the copy, with this preview's scripted moments.
func advance() -> void:
	step += 1
	var t := step * STEP
	sim.paused = false
	if sim.state != "playing":
		restart()
		return
	# No waves, no boss, nothing but the preview's own target, no monster fire, no damage shown.
	sim.elapsed = 20.0
	sim.wave_timer = 99.0
	sim.invincible = 0.0
	for e in sim.enemies.duplicate():
		if not is_instance_valid(e) or e == target: continue
		if e.get_meta("decoy", false):
			# (sf135) The bomb's monsters hold their places round its landing spot.
			if e.has_meta("pin"): e.position = e.get_meta("pin")
			continue
		if e.get_meta("prop", false):
			# (Salvage: the small monsters ahead sit in the line of fire.)
			e.position.y = sim.player.y
			continue
		sim.remove_enemy(e)
	# (sf109) The shield and the bomb need something to stop: their own monster shots are kept.
	if not (mode == "item" and id in ["shield", "bomb", "ice"]) and mode != "hull": sim.bullets = sim.bullets.filter(func(b): return b.friendly)
	if target != null and is_instance_valid(target):
		target.position = TARGET_AT + Vector2(0, sin(t * 1.3) * 30.0)
		target.hp = 99999
	var bob := SHIP_AT + Vector2(0, sin(t * 1.6) * 26.0)
	var beat := step % loop_len()
	match mode:
		"hull":
			if beat < HULL_STILL[0] or beat > HULL_STILL[1]: sim.player = sim.player.lerp(bob, 0.12 if beat < HULL_STILL[1] + 40 else 1.0)
			# (sf146) Three monsters, then a blast bomb thrown among them.
			if beat == 10:
				for k in range(HULL_DECOYS.size()):
					var m: Node2D = sim.spawn("scout", HULL_DECOYS[k])
					m.set_meta("pin", HULL_DECOYS[k])
					m.set_meta("decoy", true)
					m.hp = 9999
					m.max_hp = 9999
			if beat == HULL_BOMB:
				sim.bombs = 1
				sim.blast_bomb()
			# (sf147) Its shield, in its own colours and pattern: raised, struck three times, broken.
			if beat >= HULL_STILL[0] and beat <= HULL_STILL[1]:
				sim.player = sim.player.lerp(SHIP_AT, 0.12)
			if beat == HULL_SHIELD:
				sim.shields = 1
				sim.raise_shield()
			if beat in HULL_SHOTS and target != null: sim.fire(target.position + Vector2(-40, 0), (SHIP_AT - target.position).normalized() * 520.0, false)
			if beat in HULL_MISSILES:
				sim.missiles = maxi(sim.missiles, 1)
				sim.fire_missile()
			if beat == HULL_LASER:
				sim.laser = maxi(sim.laser, 1)
				sim.activate_laser()
		"utility":
			if id == "dash":
				if step % 54 == 10:
					sim.dash_cooldown = 0.0
					sim.dash_dir = Vector2(0, -1) if (step / 54) % 2 == 0 else Vector2(0, 1)
					sim.dash()
				# (Between dashes it eases back to its spot.)
				if sim.dash_time <= 0.0: sim.player = sim.player.lerp(bob, 0.06)
			else:
				sim.player = bob
			if id == "halo":
				if beat == 70: sim.damage_player()
				if beat == 150: sim.halo_timer = 0.0
			if id == "salvage" and step % 40 == 5:
				var m: Node2D = sim.spawn("scout", Vector2(760 + (step % 3) * 60, 300 + (step % 5) * 40))
				m.set_meta("prop", true)
				m.hp = 1
		"item":
			sim.player = bob
			if id == "missile" and beat in [20, 40, 60]:
				sim.missiles = 3
				sim.fire_missile()
			if id == "laser" and beat == 30:
				sim.laser = maxi(sim.laser, 1)
				sim.activate_laser()
			if id == "shield":
				# (sf109) Three shots from the snowman, each stopped by the shield (3 hits a loop);
				# the ship holds still so every one of them lands.
				sim.player = SHIP_AT
				if beat <= 1:
					sim.armor_shield = sim.SHIELD_HITS
					sim.shield_time = sim.SHIELD_TIME
				if beat in SHIELD_SHOTS and target != null: sim.fire(target.position + Vector2(-40, 0), (sim.player - target.position).normalized() * 520.0, false)
			if id == "bomb":
				# (sf135) Monsters and their shots: the bomb is thrown ahead and wipes out the four
				# where it lands; the one further off is untouched.
				if beat == 10:
					for k in range(5):
						var m: Node2D = sim.spawn("scout", BOMB_DECOYS[k])
						m.set_meta("pin", BOMB_DECOYS[k])
						m.set_meta("decoy", true)
						m.hp = 9999
						m.max_hp = 9999
				if beat > 10 and beat < BOMB_AT and beat % 12 == 0:
					for e in sim.enemies:
						if is_instance_valid(e) and e.get_meta("decoy", false): sim.fire(e.position, Vector2(-300, (beat % 5 - 2) * 40.0), false)
				if beat == BOMB_AT:
					sim.player = SHIP_AT
					sim.bombs = 1
					sim.blast_bomb()
			if id == "ice":
				# (sf135) Monsters fly in shooting; the ice bomb freezes them and their shots in place
				# while the ship's fire carries on and downs them.
				if beat == 10:
					for k in range(3):
						var m: Node2D = sim.spawn("scout", Vector2(1080 + k * 70, 320 + k * 60))
						m.set_meta("decoy", true)
						m.hp = 40
						m.max_hp = 40
				if beat > 10 and beat < ICE_AT and beat % 14 == 0:
					for e in sim.enemies:
						if is_instance_valid(e) and e.get_meta("decoy", false) and e.on_screen(): sim.fire(e.position, Vector2(-260, (beat % 5 - 2) * 30.0), false)
				if beat == ICE_AT:
					sim.ices = 1
					sim.ice_bomb()
		_:
			sim.player = bob
	sim.hull_hp = sim.max_hull_hp()
	sim._physics_process(STEP)
	if beat == 0:
		loops += 1
		# (sf146) Last loop's monsters go before the next one's.
		for e in sim.enemies.duplicate():
			if is_instance_valid(e) and e.get_meta("decoy", false) and mode == "hull": sim.remove_enemy(e)
		if Quality.low and loops >= IDLE_LOOPS: frozen = true

func _process(delta: float) -> void:
	if sim == null: return
	var shown := is_visible_in_tree()
	sim.process_mode = Node.PROCESS_MODE_INHERIT if shown and not frozen else Node.PROCESS_MODE_DISABLED
	if not shown or frozen:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	carry = minf(carry + delta, STEP * 4.0)
	while carry >= STEP and not frozen:
		carry -= STEP
		advance()
	if Quality.low:
		frame_odd = not frame_odd
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if frame_odd else SubViewport.UPDATE_DISABLED
	else:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	queue_redraw()

## LOW: a tap on a stopped window plays it again.
func _unhandled_input(event: InputEvent) -> void:
	if not frozen or not is_visible_in_tree(): return
	if not ((event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed): return
	if rect.has_point(make_input_local(event).position):
		frozen = false
		loops = 0
		queue_redraw()

func to_window(p: Vector2) -> Vector2:
	return rect.position + (p - origin) * zoom

func _draw() -> void:
	draw_rect(rect, Color("07131e"))
	if viewport != null: draw_texture_rect(viewport.get_texture(), rect, false)
	# (sf107: hulls are looks only, so the hull preview no longer marks a hitbox.)
	draw_rect(rect, Color("315866"), false, 2.0)
	draw_string(font, rect.position + Vector2(12, 24), "LIVE PREVIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("93b4c2"))
	if frozen:
		draw_string(font, rect.end - Vector2(150, 12), "TAP TO REPLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("8ee6d8"))

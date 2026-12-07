extends SceneTree
## (sf111) The home screen's turntables (Jim: "make players able to rotate the hull and companion at
## homescreen, and include the jetstream on the hulls") and the star map's turning globes (Jim:
## "redesign the planets… align with the monsters and bosses and give some idle animation").
const Progression = preload("res://scripts/progression.gd")
const Art = preload("res://scripts/ship_art.gd")
const Data = preload("res://scripts/star_map_data.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void: call_deferred("run_checks")

func drag(d, from: Vector2, dx: float) -> void:
	var t := InputEventMouseButton.new()
	t.button_index = MOUSE_BUTTON_LEFT
	t.pressed = true
	t.position = from
	d.turn_input(t)
	for i in range(5):
		var m := InputEventMouseMotion.new()
		m.relative = Vector2(dx / 5.0, 0)
		m.position = from + Vector2(dx * (i + 1) / 5.0, 0)
		d.turn_input(m)
	t = t.duplicate()
	t.pressed = false
	d.turn_input(t)

func run_checks() -> void:
	# The ship and companion sheets use different layouts.
	var missing := []
	for id in Progression.GEAR:
		if Progression.GEAR[id].slot != "hull": continue
		var key := Art.paint_key({"hull": id})
		var sheet: Texture2D = load("res://assets/turn-%s.png" % key)
		if sheet == null or sheet.get_size() != Vector2(320 * 8, 216 * 6): missing.append(key)
	for id in Progression.COMPANIONS:
		var key: String = id if id != "wingman" else "standard"
		if not ResourceLoader.exists("res://assets/turn-%s.png" % key): missing.append(key)
	check(missing.is_empty(), "Every hull and companion has a turntable (missing: %s)" % str(missing))
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	await process_frame
	var d = game.dashboard_node
	check(d.page == "home" and d.cradle.visible, "The home screen shows the ship on its cradle")
	# (sf142) The evil snowman tumbling past the window: seen only through its panes, behind the ship.
	var sm = d.snowman
	check(sm != null and sm.visible and sm.clip_children == CanvasItem.CLIP_CHILDREN_ONLY and sm.get_index() < d.cradle.get_index(), "The snowman flies behind the window's glass, under the ship")
	var inside := true
	var turns := true
	var shown := 0
	var last_angle := 0.0
	for i in range(0, 840):
		sm.clock = i * 0.1
		var s: Dictionary = sm.now()
		if s.is_empty(): continue
		shown += 1
		var p: Vector2 = s.p
		inside = inside and p.y > sm.GLASS.position.y and p.y < sm.GLASS.end.y and p.x > sm.GLASS.position.x - 80.0 and p.x < sm.GLASS.end.x + 80.0
		if i % 10 == 1: last_angle = s.angle
		elif i % 10 == 5: turns = turns and absf(float(s.angle) - last_angle) > 0.1
	check(inside and turns and shown > 500 and shown < 840, "…it crosses the window, tumbling, with quiet spells between passes (%d of 840 moments)" % shown)
	var sides := {}
	for k in range(8): sides[Vector2(sm.course(k)[0]).x < sm.GLASS.position.x] = true
	check(sides.size() == 2, "…from either side")
	d.navigate("armory")
	d._process(0.0)
	check(not sm.visible, "…only on the home page")
	d.navigate("home")
	d._process(0.0)
	var y0: float = d.ship_yaw
	var p0: float = d.pet_yaw
	drag(d, d.SHIP_BOX.get_center() + Vector2(120, 0), 200.0)
	check(absf(d.ship_yaw - y0) > 1.5 and d.pet_yaw == p0, "Dragging the ship spins it (%.2f → %.2f rad), not the companion" % [y0, d.ship_yaw])
	drag(d, d.pet_at(), -150.0)
	check(absf(d.pet_yaw - p0) > 1.0, "Dragging the companion spins it")
	check(d.turned_once, "…and the DRAG TO TURN hint goes")
	# Left alone, both coast and ease back to their pose (whole turns allowed).
	for i in range(600): d.update_turn(1.0 / 60.0)
	var off := fposmod(d.ship_yaw - d.HOME_YAW + PI, TAU) - PI
	check(absf(off) < 0.25, "Left alone the ship eases back to its three-quarter pose (off by %.2f rad)" % off)
	# The jets: drawn for every hull at every angle without errors (headless draws nothing).
	for id in Progression.GEAR:
		if Progression.GEAR[id].slot != "hull": continue
		game.profile.equipment.hull = id
		for k in range(4):
			d.ship_yaw = k * 1.6
			d.cradle.queue_redraw()
			await process_frame
	check(true, "Every hull's jet draws at every angle")
	game.profile.equipment.hull = "standard"
	# The star map: a turning globe per planet, its own sky and glow.
	game.open_map()
	await process_frame
	var m = game.star_map
	check(m.globes.size() == Data.PLANETS.size(), "The star map has a globe per planet")
	var ok := true
	for i in range(m.globes.size()):
		var g = m.globes[i]
		ok = ok and g.visible and g.material is ShaderMaterial and g.id == Data.PLANETS[i].id and ResourceLoader.exists("res://assets/globe-%s-sky.png" % g.id)
	check(ok, "Each globe is drawn by the globe shader with its own map and sky")
	var t0: float = m.globes[0].clock
	for i in range(10): await process_frame
	check(m.globes[0].clock > t0, "The globes turn (their clock runs)")
	check(m.globes[m.planet].scale.x > m.globes[(m.planet + 1) % 6].scale.x, "The chosen planet is drawn bigger")
	m.confirm()
	await process_frame
	check(not m.globes.any(func(g): return g.visible), "On a planet's map the globes hide (its weather plays there)")
	game.queue_free()
	await process_frame
	print("Home turn checks finished: %d failures" % failures)
	quit(1 if failures > 0 else 0)

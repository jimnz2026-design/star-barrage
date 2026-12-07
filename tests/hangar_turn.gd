extends SceneTree
const Turntable = preload("res://scripts/ship_turntable.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		push_error(label)
		failures += 1

func touch(id: int, at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = pressed
	return event

func drag(id: int, at: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = at
	return event

func run_checks() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	await process_frame
	game.open_hangar()
	var hangar = game.hangar
	var at: Vector2 = hangar.get_global_transform_with_canvas() * hangar.SHIP_BOX.get_center()
	check(hangar.hull_sheet != null, "Customize Ship loads the equipped hull's turntable")
	check(not hangar.turn_input(touch(1, Vector2(100,300), true)), "The parts grid keeps its drag input")
	var original := Turntable.view(hangar.hull_yaw)
	game._input(touch(3, at, true))
	game._input(drag(3, at + Vector2(100,0)))
	var after := Turntable.view(hangar.hull_yaw)
	check(original != after, "A real game's touch drag turns the ship")
	var synthetic := InputEventMouseMotion.new()
	synthetic.device = InputEvent.DEVICE_ID_EMULATION
	synthetic.position = at + Vector2(220,0)
	check(not hangar.turn_input(synthetic), "A phone's duplicate mouse event is ignored")
	game._input(touch(4, at, false))
	check(hangar.turn_pointer.owner == 3, "A second finger releasing keeps the first finger in control")
	game._input(touch(3, at, false))
	check(hangar.turn_pointer.owner == Turntable.IDLE, "Release holds the chosen view")
	hangar.select_part("wayfarer")
	check(hangar.hull_sheet.resource_path.ends_with("turn-wayfarer.png"), "Selecting another hull shows its own turntable")
	game._input(touch(0, at, true))
	game.close_hangar()
	game.open_hangar()
	check(hangar.turn_pointer.owner == Turntable.IDLE, "Reopening the hangar clears an unfinished drag")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)

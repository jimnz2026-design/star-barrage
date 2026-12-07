extends Control
## (sf184) The tower's floors in a clipped, scrolling view: drag (it coasts when let go), swipe or
## use the mouse wheel; a tap picks the floor under it (`picked`).
const TowerBoard = preload("res://scripts/tower_board.gd")
signal picked(f: int)
var best := 0
var sel := 1
var scroll := 0.0
var velocity := 0.0
var clock := 0.0
var dragging := false
var press_y := 0.0
var last_y := 0.0
var moved := 0.0
var last_ms := 0
const TAP := 12.0

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = TowerBoard.view_rect().position
	size = TowerBoard.view_rect().size

func set_scroll(v: float) -> void:
	scroll = clampf(v, 0.0, TowerBoard.max_scroll(best))
	queue_redraw()

## The floor under view-space y.
func floor_at(y: float) -> int:
	return TowerBoard.VISIBLE - int(floor((y - scroll) / TowerBoard.FLOOR_H))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			velocity = 0.0
			set_scroll(scroll + TowerBoard.FLOOR_H * 0.6)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			velocity = 0.0
			set_scroll(scroll - TowerBoard.FLOOR_H * 0.6)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				velocity = 0.0
				press_y = event.position.y
				last_y = press_y
				moved = 0.0
				last_ms = Time.get_ticks_msec()
			else:
				dragging = false
				if moved < TAP:
					var f := floor_at(event.position.y)
					if f >= 1 and f <= TowerBoard.top_floor(best): picked.emit(f)
					velocity = 0.0
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		var dy: float = event.position.y - last_y
		last_y = event.position.y
		moved = maxf(moved, absf(event.position.y - press_y))
		var now := Time.get_ticks_msec()
		var dt := maxf(1.0, float(now - last_ms)) / 1000.0
		last_ms = now
		velocity = lerpf(velocity, dy / dt, 0.4)
		set_scroll(scroll + dy)
		accept_event()

func _process(delta: float) -> void:
	clock += delta
	if not dragging and absf(velocity) > 5.0:
		set_scroll(scroll + velocity * delta)
		velocity *= pow(0.04, delta)
		if scroll <= 0.0 or scroll >= TowerBoard.max_scroll(best): velocity = 0.0
	queue_redraw()

func _draw() -> void:
	var top := TowerBoard.top_floor(best)
	for f in range(1, top + 1):
		var y := TowerBoard.floor_y(f, scroll)
		if y > size.y or y + TowerBoard.FLOOR_H < 0.0: continue
		TowerBoard.draw_floor(self, f, Rect2(0, y, size.x, TowerBoard.FLOOR_H), best, f == sel, clock)

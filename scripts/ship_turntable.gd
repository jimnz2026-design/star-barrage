extends RefCounted
## Track a single real pointer in canvas coordinates, even if another finger joins.
const IDLE := -2
const MOUSE := -1
const HULL_GRID := Vector2i(8, 6)
const PET_GRID := Vector2i(6, 4)
const VIEWS := HULL_GRID.x * HULL_GRID.y
const RADIANS_PER_PIXEL := 0.012
var owner := IDLE
var last_x := 0.0
var turn := 0.0
var speed := 0.0

static func view(yaw: float, count: int = VIEWS) -> int:
	return posmod(roundi(yaw * count / TAU), count)

static func draw_view(n: CanvasItem, sheet: Texture2D, yaw: float, center: Vector2, scale_: float, grid: Vector2i = HULL_GRID) -> void:
	var cell := sheet.get_size() / Vector2(grid)
	var frame := view(yaw, grid.x * grid.y)
	var region := Rect2(Vector2(frame % grid.x, floori(float(frame) / grid.x)) * cell, cell)
	n.draw_texture_rect_region(sheet, Rect2(center - cell * scale_ * 0.5, cell * scale_), region)

func reset() -> void:
	owner = IDLE
	turn = 0.0
	speed = 0.0

func read(event: InputEvent, inverse: Transform2D, hit_box: Rect2) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var button := event is InputEventScreenTouch or event is InputEventMouseButton
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return false
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return false
	var pointer: int = event.index if touch else MOUSE
	var at: Vector2 = inverse * event.position
	if button:
		if event.pressed and not event.canceled:
			if owner != IDLE or not hit_box.has_point(at): return false
			owner = pointer
			last_x = at.x
			speed = 0.0
		else:
			if pointer != owner: return false
			owner = IDLE
		turn = 0.0
		return true
	if pointer != owner: return false
	turn = (at.x - last_x) * RADIANS_PER_PIXEL
	last_x = at.x
	speed = clampf(inverse.basis_xform(event.velocity).x * RADIANS_PER_PIXEL, -5.0, 5.0)
	return true

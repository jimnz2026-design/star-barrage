extends Node2D
## (sf142, Jim: "On the homescreen, i want the evil snowman tumbling on the window") The practice
## snowman (practice_snowman.gd) drifting past the docking bay's window (assets/ui-bay.png),
## tumbling slowly, out in space: seen only through the glass, behind the window's bars and behind
## the ship. Each pass takes its own height, direction, size and spin; a quiet spell between passes.
## This node is the glass (its panes are the mask, clip_children); the snowman is its child.
const Snowman = preload("res://scripts/practice_snowman.gd")
## The six panes of the window in ui-bay.png (the bars between them, the frame round them).
const PANES := [
	[Vector2(77, 154), Vector2(107, 125), Vector2(274, 125), Vector2(274, 295), Vector2(77, 295)],
	[Vector2(285, 125), Vector2(485, 125), Vector2(485, 295), Vector2(285, 295)],
	[Vector2(495, 125), Vector2(663, 125), Vector2(693, 154), Vector2(693, 295), Vector2(495, 295)],
	[Vector2(77, 305), Vector2(274, 305), Vector2(274, 432), Vector2(77, 432)],
	[Vector2(285, 305), Vector2(485, 305), Vector2(485, 432), Vector2(285, 432)],
	[Vector2(495, 305), Vector2(693, 305), Vector2(693, 432), Vector2(495, 432)],
]
const GLASS := Rect2(77, 125, 616, 307)
## A pass: CROSS seconds across the glass, then REST seconds of empty sky.
const CROSS := 16.0
const REST := 5.0
var clock := 0.0
var body: Node2D

func _ready() -> void:
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	body = Node2D.new()
	body.name = "Snowman"
	add_child(body)
	body.draw.connect(draw_snowman)

func _draw() -> void:
	for pane in PANES: draw_colored_polygon(PackedVector2Array(pane), Color.WHITE)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	clock += delta
	body.queue_redraw()

## Pass k's course: [from, to, size, spin (rad/s), start angle].
static func course(k: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 7919 * k + 31
	var left := r.randf() < 0.5
	var y0 := r.randf_range(165.0, 260.0)
	var y1 := clampf(y0 + r.randf_range(-70.0, 90.0), 160.0, 330.0)
	var size := r.randf_range(0.5, 0.78)
	var spin := r.randf_range(0.5, 1.1) * (1.0 if left else -1.0)
	var a := Vector2(GLASS.position.x - 70.0, y0)
	var b := Vector2(GLASS.end.x + 70.0, y1)
	return [a if left else b, b if left else a, size, spin, r.randf() * TAU]

## Where it is now: {p, angle, size} (empty between passes).
func now() -> Dictionary:
	var k := int(clock / (CROSS + REST))
	var t := fmod(clock, CROSS + REST) / CROSS
	if t > 1.0: return {}
	var c := course(k)
	var p: Vector2 = Vector2(c[0]).lerp(c[1], t) + Vector2(0, -sin(t * PI) * 24.0)
	return {"p": p, "angle": float(c[4]) + float(c[3]) * t * CROSS, "size": float(c[2])}

func draw_snowman() -> void:
	var s := now()
	if s.is_empty(): return
	var p: Vector2 = s.p
	var k: float = s.size
	# A few flakes shed behind it.
	for i in range(6):
		var u := fposmod(clock * 0.5 + i / 6.0, 1.0)
		var back := Vector2(-signf(float(course(int(clock / (CROSS + REST)))[3])), 0.0)
		var q := p + back * (20.0 + 90.0 * u) * k + Vector2(sin(i * 2.3 + clock) * 14.0, cos(i * 1.7) * 18.0) * k
		body.draw_circle(q, (2.4 - 1.6 * u) * k * 1.4, Color(0.85, 0.93, 1.0, 0.55 * (1.0 - u)))
	Snowman.paint(body, Transform2D(s.angle, Vector2(k, k), 0.0, p), Vector2.ZERO, clock, 0.0)

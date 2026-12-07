extends RefCounted
## A single imported texture supplies the two bodies and their articulated parts.
const ATLAS := preload("res://assets/starwhales.svg")
const CELL := Vector2(128, 96)

static func part(n: Node2D, frame: int, pivot: Vector2, at: Vector2, angle: float, scale_: Vector2, tint: Color) -> void:
	n.draw_set_transform(at, angle, scale_)
	n.draw_texture_rect_region(ATLAS, Rect2(-pivot, CELL), Rect2(Vector2(frame * 256, 0), CELL * 2.0), tint)

static func draw(n: Node2D, at: Vector2, time: float, adult: bool = false, hurt: float = 0.0, size_: float = 1.0, nestled: bool = false, gaze: Vector2 = Vector2.ZERO) -> void:
	var beat := time * (2.3 if adult else 4.5) + (1.1 if adult else 0.0)
	var mirror_ := -1.0 if adult else 1.0
	var scale_ := Vector2(mirror_, 1.0) * size_
	var tilt := mirror_ * (0.036 * sin(beat) - 0.085 * hurt + 0.13 * gaze.y)
	var tint := Color.WHITE.lerp(Color("#ffb09c"), hurt)
	var hip := at + (Vector2(-37, 4) * scale_).rotated(tilt)
	part(n, 2, Vector2(84, 51), hip, tilt + mirror_ * sin(beat) * 0.26, scale_ * Vector2(0.68, 0.84), tint)
	part(n, 1 if adult else 0, Vector2(66, 48), at, tilt, scale_, tint)
	var shoulder := at + (Vector2(-4, 10) * scale_).rotated(tilt)
	part(n, 3, Vector2(70, 39), shoulder, tilt + mirror_ * (0.22 * cos(beat - 0.8) - 0.12), scale_ * 0.78, tint)
	var eye := at + ((Vector2(25, -2) + 3.0 * gaze) * scale_).rotated(tilt)
	var blink := smoothstep(0.0, 0.14, absf(fposmod(time + (1.6 if adult else 0.0), 3.9) - 2.8))
	if nestled: blink = minf(blink, 0.08)
	if hurt > 0.6: blink = 0.12
	if blink < 0.18:
		n.draw_set_transform(eye, tilt, scale_ * (0.76 if adult else 1.0))
		n.draw_arc(Vector2(0, 4), 8, -2.65, -0.49, 9, Color("#403452"), 2.1, true)
	else:
		part(n, 4, Vector2(64, 48), eye, tilt, scale_ * Vector2(1, lerpf(0.1, 1.0, blink)) * (0.76 if adult else 1.0), tint)
	n.draw_set_transform(Vector2.ZERO)

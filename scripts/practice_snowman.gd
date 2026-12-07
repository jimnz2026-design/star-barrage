extends Node2D
## (sf90) A little evil snowman: the practice target in the LOADOUT and ARMORY previews
## (upgrade_preview.gd). It stands in for a hidden monster that takes the hits: hits flash it white
## and make it wobble. It never fires back.
var target: Node2D
var clock := 0.0
var hit := 0.0
var last_hp := -1
func _process(delta: float) -> void:
	clock += delta
	if target == null or not is_instance_valid(target):
		visible = false
		return
	position = target.position + Vector2(0, 10)
	if last_hp >= 0 and target.hp < last_hp: hit = 0.12
	last_hp = target.hp
	hit = maxf(0.0, hit - delta)
	queue_redraw()
## (sf142) The snowman drawn by any CanvasItem: `base` places it (position, turn, size), `o` is its
## own little offset (a wobble), `flash` 0..1 its hit flash. Also tumbles past the home screen's
## window (window_snowman.gd).
static func ball(n: CanvasItem, c: Vector2, r: float, flash: float) -> void:
	var snow := Color(0.86, 0.93, 1.0).lerp(Color.WHITE, flash)
	n.draw_circle(c + Vector2(3, 4), r, Color(0.35, 0.5, 0.7))
	n.draw_circle(c, r, snow)
	n.draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.45, Color(1, 1, 1, 0.5))
	n.draw_arc(c, r, 0, TAU, 32, Color(0.25, 0.38, 0.55), 2.0)

static func paint(n: CanvasItem, base: Transform2D, o: Vector2, clock: float, f: float) -> void:
	n.draw_set_transform_matrix(base)
	# Stick arms, raised, with twig claws.
	for s in [-1.0, 1.0]:
		var sh := o + Vector2(s * 22.0, -8.0)
		var hand := sh + Vector2(s * 30.0, -26.0 + sin(clock * 5.0 + s) * 4.0)
		n.draw_line(sh, hand, Color(0.32, 0.2, 0.12), 4.0)
		for k in range(3):
			n.draw_line(hand, hand + Vector2.from_angle(-PI / 2 + s * (0.3 + k * 0.45)) * 9.0, Color(0.32, 0.2, 0.12), 2.5)
	ball(n, o + Vector2(0, 32), 30.0, f)
	ball(n, o + Vector2(0, -6), 22.0, f)
	ball(n, o + Vector2(0, -38), 17.0, f)
	# Coal buttons, and a ragged red scarf.
	for k in range(2): n.draw_circle(o + Vector2(-2, 22 + k * 16), 3.5, Color(0.08, 0.08, 0.1))
	n.draw_rect(Rect2(o + Vector2(-18, -26), Vector2(36, 7)), Color(0.75, 0.12, 0.14))
	n.draw_colored_polygon(PackedVector2Array([o + Vector2(8, -21), o + Vector2(20, -21), o + Vector2(16, -2), o + Vector2(10, -6)]), Color(0.62, 0.08, 0.1))
	# The face: angry brows, glowing red eyes, a jagged coal grin, a carrot nose (pointing at you).
	var h := o + Vector2(0, -38)
	for s in [-1.0, 1.0]:
		var eye := h + Vector2(s * 7.0 - 2.0, -4.0)
		n.draw_circle(eye, 6.0, Color(1.0, 0.2, 0.1, 0.35))
		n.draw_circle(eye, 3.2, Color(1.0, 0.25, 0.12))
		n.draw_circle(eye, 1.4, Color(1.0, 0.85, 0.6))
		n.draw_line(eye + Vector2(-s * 6.0, -8.0), eye + Vector2(s * 3.0, -4.0), Color(0.08, 0.08, 0.1), 3.0)
	n.draw_colored_polygon(PackedVector2Array([h + Vector2(-2, 1), h + Vector2(-24, 4), h + Vector2(-2, 6)]), Color(1.0, 0.5, 0.1))
	for k in range(5):
		n.draw_circle(h + Vector2(-9 + k * 4.5, 10 + (1 if k % 2 == 0 else -1) * 1.5), 1.8, Color(0.08, 0.08, 0.1))
	# A little top hat, tilted.
	n.draw_set_transform_matrix(base * Transform2D(-0.18, h + Vector2(2, -14)))
	n.draw_rect(Rect2(Vector2(-16, -2), Vector2(32, 5)), Color(0.1, 0.1, 0.13))
	n.draw_rect(Rect2(Vector2(-10, -20), Vector2(20, 19)), Color(0.12, 0.12, 0.16))
	n.draw_rect(Rect2(Vector2(-10, -7), Vector2(20, 4)), Color(0.75, 0.12, 0.14))
	n.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var f := hit / 0.12
	var shake := Vector2(sin(clock * 70.0), cos(clock * 53.0)) * 4.0 * f
	paint(self, Transform2D.IDENTITY, shake + Vector2(0, sin(clock * 2.2) * 2.0), clock, f)

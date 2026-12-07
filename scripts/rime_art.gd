extends RefCounted
## World 17 (The Rime Forest) creatures and projectiles (sf129): raymarched sprites (scratchpad
## w17/cre17.py) with their moving parts drawn live:
##   Snow finch (small): a round white finch with a frost-blue cap; it puffs up (frost gathers at
##                       its beak), then it spits a fast frost needle at the ship.
##   Pine wisp (medium): a floating ball of frosted pine needles round a cold blue core; its core
##                       glows and its needles bristle, then it sprays a fan of needles at the ship.
##   Rime tortoise (medium): a squat tortoise on the snow with a shell of ice crystals; its crystals
##                           glow, then it lobs a spinning chunk of ice in an arc onto the ship.
const FINCH = preload("res://assets/rime-finch.png")
const WISP = preload("res://assets/rime-wisp.png")
const TORTOISE = preload("res://assets/rime-tortoise.png")
## How long a finch puffs up, a wisp bristles, a tortoise's crystals glow before it fires (s).
const PUFF_TELL := 0.45
const BRISTLE_TELL := 0.6
const CRYSTAL_TELL := 0.6
const FROST := Color(0.7, 0.92, 1.0)
const CORE := Color(0.55, 0.85, 1.0)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func finch(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(FINCH.get_size())
	var puff: float = clampf(1.0 - n.windup / PUFF_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Its far wing beating behind it.
	var beat := sin(t * 30.0)
	var root := Vector2(4, -6)
	var tip := root + Vector2(10.0, -14.0 * beat - 2.0)
	n.draw_colored_polygon(PackedVector2Array([root + Vector2(-6, 0), tip, root + Vector2(8, 2)]), Color(0.45, 0.6, 0.85))
	var sc := 1.0 + 0.12 * puff
	n.draw_set_transform(Vector2.ZERO, sin(t * 6.0) * 0.05, Vector2(sc, sc))
	n.draw_texture(FINCH, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	# Its near wing flicks over its side.
	var r2 := Vector2(2, -2)
	n.draw_colored_polygon(PackedVector2Array([r2 + Vector2(-8, 0), r2 + Vector2(10.0, -10.0 * beat), r2 + Vector2(10, 4)]), Color(0.62, 0.76, 0.96, 0.9))
	if puff > 0.0:
		# Frost gathers at its beak: a needle is coming.
		var bk := Vector2(-26, -5) * sc
		n.draw_circle(bk, 3.0 + 7.0 * puff, Color(FROST, 0.4 * puff))
		n.draw_circle(bk, 2.0, Color(1, 1, 1, 0.9))

static func wisp(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(WISP.get_size())
	var bristle: float = clampf(1.0 - n.windup / BRISTLE_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var spin := t * 0.6
	n.draw_circle(Vector2.ZERO, 16.0 + 3.0 * sin(t * 3.0) + 10.0 * bristle, Color(CORE, 0.14 + 0.3 * bristle))
	var sc := 1.0 + 0.1 * bristle + 0.03 * sin(t * 2.0)
	n.draw_set_transform(Vector2.ZERO, spin, Vector2(sc, sc))
	n.draw_texture(WISP, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_circle(Vector2.ZERO, 5.0 + 3.0 * bristle, Color(0.85, 0.97, 1.0, 0.5 + 0.4 * bristle))
	if bristle > 0.0:
		# Its needles bristle with frost.
		for i in range(8):
			var d := Vector2.from_angle(spin + i * TAU / 8.0)
			n.draw_line(d * 18.0, d * (22.0 + 6.0 * bristle), Color(1, 1, 1, 0.8 * bristle), 1.5)

static func tortoise(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(TORTOISE.get_size())
	var glow: float = clampf(1.0 - n.windup / CRYSTAL_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var plod := Vector2(0, absf(sin(t * 5.0)) * -1.2)
	n.draw_texture(TORTOISE, -s * 0.5 + Vector2(0, -8) + plod, tint(n))
	if glow > 0.0:
		# Its crystals glow, brighter and brighter.
		for c in [Vector2(2, -30), Vector2(-10, -24), Vector2(12, -24)]:
			var p: Vector2 = c + plod
			n.draw_circle(p, 4.0 + 8.0 * glow, Color(FROST, 0.4 * glow))
			n.draw_circle(p, 2.5, Color(1, 1, 1, 0.8 * glow))

## A finch's frost needle: a thin white sliver with a cold glow.
static func needle(fx, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	fx.glow(p, 12.0, Color(FROST, 0.4))
	fx.line(p - d * 16.0, p + d * 6.0, 3.0, Color(0.85, 0.96, 1.0, 0.95))

## A wisp's pine needle: a short green-white dart.
static func pine(fx, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	fx.glow(p, 9.0, Color(0.6, 0.9, 0.8, 0.3))
	fx.line(p - d * 11.0, p - d * 2.0, 3.0, Color(0.4, 0.62, 0.5))
	fx.line(p - d * 3.0, p + d * 5.0, 3.0, Color(0.92, 0.98, 1.0))

## A tortoise's ice chunk: a spinning faceted block.
static func chunk(fx, p: Vector2, age: float) -> void:
	var pts := PackedVector2Array()
	var a := age * 8.0
	for i in range(5): pts.append(p + Vector2.from_angle(a + i * TAU / 5.0) * (9.0 if i % 2 == 0 else 7.0))
	fx.glow(p, 16.0, Color(FROST, 0.3))
	fx.poly(pts, Color(0.75, 0.92, 1.0))
	fx.disc(p + Vector2(-2, -2), 2.5, Color(1, 1, 1, 0.9))

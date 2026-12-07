extends RefCounted
## World 15 (The Singing Fen) creatures and projectiles (sf120): raymarched sprites (scratchpad
## w15/cre15.py) with their moving parts drawn live:
##   Glass dragonfly (small): a slim teal dragonfly on four glassy wings; its crystal tail tip glows
##                            (it curls its tail), then it flicks a crystal needle at the ship.
##   Chime bell (medium): a floating quartz bell; it swings and rings (rings of light spread from
##                        it), then a ring of notes flies out from its mouth.
##   Geode snail (medium): a snail with a geode shell on the bank; its amethyst glows, then it spits
##                         a crystal shard in an arc onto the ship.
## Plus the Cantor's falling hail.
const FLY = preload("res://assets/fen-dragonfly.png")
const BELL = preload("res://assets/fen-bell.png")
const SNAIL = preload("res://assets/fen-snail.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A glass dragonfly's wings drawn in one batch (fewer draw calls in swarms).
static var fm: RefCounted = null
## How long a dragonfly curls its tail, a bell swings, a snail's geode glows before it fires (s).
const FLICK_TELL := 0.45
const BELL_TELL := 0.6
const GLOW_TELL := 0.6
const PINK := Color(1.0, 0.55, 0.95)
const LILAC := Color(0.85, 0.7, 1.0)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func dragonfly(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(FLY.get_size())
	var curl: float = clampf(1.0 - n.windup / FLICK_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Four glassy wings beating over its thorax (far pair darker).
	var root := Vector2(-12, -2)
	if fm == null: fm = FlatMesh.new()
	for i in range(4):
		var far := i >= 2
		var beat := sin(t * 46.0 + (0.6 if i % 2 else 0.0)) * 0.5
		var a := -PI * 0.5 + (-0.55 if i % 2 == 0 else 0.45) + beat * (0.6 if far else 0.8)
		var l := 26.0 if i % 2 == 0 else 22.0
		var tip := root + Vector2.from_angle(a) * l
		var side := Vector2.from_angle(a).orthogonal() * 5.0
		var c := Color(0.75, 0.95, 1.0, 0.28 if far else 0.42)
		fm.draw_colored_polygon(PackedVector2Array([root, root.lerp(tip, 0.5) + side, tip, root.lerp(tip, 0.5) - side]), c)
		fm.draw_line(root, tip, Color(0.9, 1.0, 1.0, 0.5 if not far else 0.3), 1.0)
	fm.flush(n)
	n.draw_set_transform(Vector2.ZERO, sin(t * 4.0) * 0.04 - curl * 0.12, Vector2.ONE)
	n.draw_texture(FLY, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if curl > 0.0:
		# The crystal tail tip glows: a needle is coming.
		var tp := Vector2(29, -1 - 6 * curl)
		n.draw_circle(tp, 3.0 + 7.0 * curl, Color(PINK, 0.4 * curl))
		n.draw_circle(tp, 2.5, Color(1, 0.9, 1, 0.9))

static func bell(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(BELL.get_size())
	var swing: float = clampf(1.0 - n.windup / BELL_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var tilt := sin(t * 1.3) * 0.08 + sin(t * 18.0) * 0.22 * swing
	n.draw_set_transform(Vector2(0, -26), tilt, Vector2.ONE)
	# Its clapper swings under the mouth.
	n.draw_line(Vector2(0, 26), Vector2(sin(t * 18.0) * 6.0 * swing, 44), Color(0.9, 0.8, 0.5), 2.0)
	n.draw_circle(Vector2(sin(t * 18.0) * 6.0 * swing, 46), 4.0, Color(0.95, 0.8, 0.35))
	n.draw_texture(BELL, Vector2(-s.x * 0.5, -s.y * 0.5 + 26.0), tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if swing > 0.0:
		# It rings: rings of light spread from it.
		for i in range(2):
			var u := fposmod(t * 2.5 + i * 0.5, 1.0)
			n.draw_arc(Vector2(0, 6), 14.0 + 26.0 * u, 0, TAU, 24, Color(LILAC, 0.6 * swing * (1.0 - u)), 2.0)

static func snail(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(SNAIL.get_size())
	var glow: float = clampf(1.0 - n.windup / GLOW_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var creep := 1.0 + sin(t * 3.0) * 0.03
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(creep, 2.0 - creep))
	n.draw_texture(SNAIL, -s * 0.5 + Vector2(0, -4), tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if glow > 0.0:
		# Its amethyst glows, brighter and brighter.
		var g := Vector2(8, -6)
		n.draw_circle(g, 6.0 + 10.0 * glow, Color(0.75, 0.45, 1.0, 0.45 * glow))
		n.draw_circle(g, 4.0, Color(1.0, 0.9, 1.0, 0.8 * glow))

## A dragonfly's crystal needle: a thin bright sliver.
static func needle(fx, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	fx.line(p - d * 26.0, p, 4.0, Color(PINK, 0.3))
	fx.line(p - d * 12.0, p + d * 6.0, 3.0, Color(1.0, 0.9, 1.0, 0.95))
	fx.glow(p, 12.0, Color(PINK, 0.4))

## A chime bell's note: a glowing note head that wobbles as it flies.
static func note(fx, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	var w := d.orthogonal() * sin(age * 14.0) * 2.0
	fx.glow(p + w, 16.0, Color(LILAC, 0.45))
	fx.disc(p + w, 6.0, Color(0.95, 0.85, 1.0))
	fx.line(p + w + Vector2(5, 0), p + w + Vector2(5, -15), 2.0, Color(0.95, 0.85, 1.0))
	fx.disc(p + w + Vector2(-2, -2), 2.0, Color(1, 1, 1, 0.9))

## A crystal shard (the snail's lob, the Cantor's hail): a spinning amethyst splinter.
static func shard(fx, p: Vector2, v: Vector2, age: float, big: bool) -> void:
	var r := 14.0 if big else 8.0
	var a := age * 9.0
	var d := Vector2.from_angle(a)
	var side := d.orthogonal()
	fx.glow(p, r * 2.0, Color(0.75, 0.45, 1.0, 0.4))
	if big:
		var trail := v.normalized()
		fx.line(p - trail * 40.0, p, 6.0, Color(0.85, 0.65, 1.0, 0.3))
	fx.poly(PackedVector2Array([p + d * r, p + side * r * 0.45, p - d * r, p - side * r * 0.45]), Color(0.66, 0.4, 0.95))
	fx.poly(PackedVector2Array([p + d * r, p + side * r * 0.45, p]), Color(0.95, 0.85, 1.0))

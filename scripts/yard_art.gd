extends RefCounted
## World 16 (The Glassworks) creatures and projectiles (sf126): raymarched sprites (scratchpad
## w16/cre16.py) with their moving parts drawn live:
##   Spark drone (small): a round iron drone banded in copper; its coil prongs spark (it charges),
##                        then it fires a fast spark bolt at the ship.
##   Tesla buoy (medium): a floating coil tower; arcs crackle round its crown, then it lets go three
##                        balls of lightning that drift after the ship.
##   Magnet crawler (medium): a squat crawler on the deck with a horseshoe magnet on its back; its
##                            poles glow, then it lobs a spinning scrap nut in an arc onto the ship.
const DRONE = preload("res://assets/yard-drone.png")
const BUOY = preload("res://assets/yard-buoy.png")
const CRAWLER = preload("res://assets/yard-crawler.png")
## How long a drone charges, a buoy crackles, a crawler's magnet glows before it fires (s).
const CHARGE_TELL := 0.45
const ARC_TELL := 0.6
const MAGNET_TELL := 0.6
const SPARK := Color(0.55, 0.95, 1.0)
const N_COL := Color(1.0, 0.32, 0.26)
const S_COL := Color(0.3, 0.55, 1.0)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

## A jagged spark between two points (seeded by `seed` so it flickers frame to frame).
static func zap(n: Node2D, a: Vector2, b: Vector2, seed: float, c: Color, w: float = 2.0) -> void:
	var pts := PackedVector2Array([a])
	var d := b - a
	var side := d.orthogonal().normalized()
	for i in range(1, 5):
		var u := i / 5.0
		pts.append(a + d * u + side * sin(seed * 37.0 + i * 11.0) * d.length() * 0.18)
	pts.append(b)
	n.draw_polyline(pts, Color(c, 0.4), w + 3.0)
	n.draw_polyline(pts, Color(1, 1, 1, 0.95), w)

static func drone(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(DRONE.get_size())
	var charge: float = clampf(1.0 - n.windup / CHARGE_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Its thruster's glow under it.
	n.draw_circle(Vector2(4, 14), 6.0 + sin(t * 30.0) * 1.5, Color(1.0, 0.6, 0.3, 0.4))
	n.draw_set_transform(Vector2.ZERO, sin(t * 5.0) * 0.05, Vector2.ONE)
	n.draw_texture(DRONE, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if charge > 0.0:
		# Its coil prongs spark: a bolt is coming.
		var a := Vector2(-21, -6)
		var b := Vector2(-21, 6)
		zap(n, a, b, floor(t * 30.0), SPARK)
		n.draw_circle(Vector2(-24, 0), 4.0 + 9.0 * charge, Color(SPARK, 0.35 * charge))

static func buoy(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(BUOY.get_size())
	var crackle: float = clampf(1.0 - n.windup / ARC_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var bob := sin(t * 1.6) * 0.06
	n.draw_set_transform(Vector2.ZERO, bob, Vector2.ONE)
	n.draw_texture(BUOY, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	var crown := Vector2(0, -25).rotated(bob)
	# A faint idle shimmer; arcs crackle round its crown as it charges.
	n.draw_circle(crown, 8.0, Color(SPARK, 0.12 + 0.4 * crackle))
	if crackle > 0.0:
		for i in range(3):
			var a := floorf(t * 24.0) * 1.7 + i * 2.1
			zap(n, crown, crown + Vector2.from_angle(a) * (14.0 + 12.0 * crackle), floor(t * 24.0) + i, SPARK, 1.5)

static func crawler(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(CRAWLER.get_size())
	var glow: float = clampf(1.0 - n.windup / MAGNET_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var shuffle := Vector2(0, absf(sin(t * 8.0)) * -1.5)
	n.draw_texture(CRAWLER, -s * 0.5 + Vector2(0, -6) + shuffle, tint(n))
	if glow > 0.0:
		# Its magnet's poles glow, brighter and brighter.
		var top := Vector2(-3, -31) + shuffle
		var low := Vector2(-3, -11) + shuffle
		n.draw_circle(top, 5.0 + 8.0 * glow, Color(N_COL, 0.45 * glow))
		n.draw_circle(low, 5.0 + 8.0 * glow, Color(S_COL, 0.45 * glow))
		zap(n, top + Vector2(-6, 0), low + Vector2(-6, 0), floor(t * 20.0), Color(0.9, 0.7, 1.0), 1.5)

## A drone's spark bolt: a short jagged streak.
static func spark(fx, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	var side := d.orthogonal() * sin(age * 60.0) * 3.0
	fx.glow(p, 14.0, Color(SPARK, 0.45))
	fx.line(p - d * 22.0 + side, p - d * 10.0 - side, 3.0, Color(SPARK, 0.6))
	fx.line(p - d * 10.0 - side, p + d * 4.0, 3.0, Color(0.95, 1.0, 1.0, 0.95))

## A buoy's ball of lightning: a crackling orb.
static func ballspark(fx, p: Vector2, age: float) -> void:
	fx.glow(p, 22.0, Color(SPARK, 0.4))
	fx.disc(p, 7.0, Color(0.8, 0.97, 1.0))
	var a := floorf(age * 20.0) * 2.3
	for i in range(3):
		var d := Vector2.from_angle(a + i * 2.1)
		fx.line(p + d * 5.0, p + d * 13.0, 1.5, Color(1, 1, 1, 0.8))

## A crawler's scrap nut: a spinning hex nut.
static func nut(fx, p: Vector2, age: float) -> void:
	var pts := PackedVector2Array()
	var a := age * 10.0
	for i in range(6): pts.append(p + Vector2.from_angle(a + i * TAU / 6.0) * 9.0)
	fx.glow(p, 16.0, Color(1.0, 0.7, 0.4, 0.25))
	fx.poly(pts, Color(0.62, 0.62, 0.68))
	fx.disc(p, 3.5, Color(0.12, 0.12, 0.14))

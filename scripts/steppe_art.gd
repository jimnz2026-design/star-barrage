extends RefCounted
## World 12 (The White Steppe) creatures and projectiles: raymarched sprites (scratchpad
## w12/cre12.py) with their moving parts drawn live:
##   Snow owl (small): a round white owl; its wings beat as it glides in, then it swoops to the
##                     ship's height.
##   Hail cloud (medium): a knot of storm cloud with an icy underside that glows before it rains a
##                     burst of hail on whatever is below.
##   Tusk boar (medium): a woolly boar with ice tusks, running along the ground; it stops, tosses
##                     its head and flings three ice shards up at the ship.
## Plus Rimetusk's frost pellets and the hail.
const OWL = preload("res://assets/steppe-owl.png")
const CLOUD = preload("res://assets/steppe-hailcloud.png")
const BOAR = preload("res://assets/steppe-boar.png")
const PELLET = preload("res://assets/steppe-pellet.png")
const ICE := Color(0.72, 0.92, 1.0)
const GLOW := Color(0.55, 0.9, 1.0)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func owl(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(OWL.get_size())
	var beat := sin(t * 11.0)
	# The far wing behind, the near wing in front; both beat, the tips lagging.
	for w in [0, 1]:
		var up := beat * (1.0 if w == 0 else 0.85)
		var root := Vector2(2, -2 + w * 2)
		var tip := root + Vector2(18.0, -22.0 * up - 4.0)
		var mid := root + Vector2(10.0, -12.0 * up + 2.0)
		var col := Color(0.8, 0.83, 0.9) if w == 0 else Color(0.97, 0.98, 1.0)
		if w == 1:
			n.draw_set_transform(Vector2.ZERO)
			n.draw_texture(OWL, -s * 0.5, tint(n))
		# The wing as broad strokes (arm, then hand), dark-barred flight feathers at the edge.
		n.draw_line(root, mid, Color(0.35, 0.37, 0.45), 9.0)
		n.draw_line(mid, tip, Color(0.35, 0.37, 0.45), 6.0)
		n.draw_line(root, mid, col, 7.0)
		n.draw_line(mid, tip, col, 4.0)
		for f in [0.35, 0.7]:
			var q := mid.lerp(tip, f)
			n.draw_line(q, q + Vector2(4, 5), Color(0.45, 0.46, 0.55), 1.5)

static func hailcloud(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(CLOUD.get_size())
	var charge: float = clampf(1.0 - n.cooldown / 0.5, 0.0, 1.0) if n.cooldown < 0.5 else 0.0
	n.draw_circle(Vector2(0, 18), 26.0 + 6.0 * charge, Color(GLOW, 0.1 + 0.25 * charge))
	n.draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0 + 0.03 * sin(t * 3.0), 1.0 + 0.04 * cos(t * 2.4)))
	n.draw_texture(CLOUD, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if charge > 0.0:
		for i in range(4):
			var x := -18.0 + i * 12.0
			n.draw_circle(Vector2(x, 20 + 3.0 * (i % 2)), 2.0 + 2.5 * charge, Color(0.9, 0.98, 1.0, 0.8 * charge))

static func boar(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(BOAR.get_size())
	var toss: float = clampf(1.0 - n.windup / 0.6, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var running := 0.0 if n.windup > 0.0 else 1.0
	# Four short legs trotting (far pair darker, behind).
	for leg in [[-14.0, 0.0, 0.62], [14.0, PI, 0.62], [-8.0, PI, 1.0], [20.0, 0.0, 1.0]]:
		var ph: float = t * 12.0 + float(leg[1])
		var hip := Vector2(float(leg[0]), 8.0)
		var foot := hip + Vector2(sin(ph) * 7.0 * running, 16.0 - maxf(0.0, cos(ph)) * 5.0 * running)
		var c := float(leg[2])
		n.draw_line(hip, foot, Color(0.26 * c, 0.2 * c, 0.17 * c), 5.0)
		n.draw_line(foot + Vector2(-3, 0), foot + Vector2(3, 0), Color(0.1, 0.08, 0.08), 3.0)
	n.draw_set_transform(Vector2(0, -4.0 * toss), -0.35 * sin(toss * PI), Vector2.ONE)
	n.draw_texture(BOAR, -s * 0.5, tint(n))
	if toss > 0.0:
		# Its tusks glow before it flings the shards.
		n.draw_circle(Vector2(-34, 4), 4.0 + 6.0 * toss, Color(GLOW, 0.55 * toss))
	n.draw_set_transform(Vector2.ZERO)

## A frost pellet from Rimetusk's trunk: a shard of ice tumbling as it flies (a raymarched 3D crystal
## in 8 tumble frames, scratchpad w12/icepellet.py), with a faint cold trail.
static func frostbit(n, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	n.draw_line(p - d * 22.0, p - d * 6.0, Color(0.75, 0.92, 1.0, 0.22), 6.0)
	pellet(n, p, age, 1.0, float(int(p.x * 7.0 + p.y) % 8))

## A hailstone: the same crystal, smaller, tumbling faster.
static func hail(n, p: Vector2, age: float) -> void:
	pellet(n, p, age * 1.6, 0.72, float(int(p.x * 3.0) % 8))

static func pellet(n, p: Vector2, age: float, scale: float, phase: float) -> void:
	var f := int(age * 14.0 + phase) % 8
	var s := 40.0 * scale
	n.draw_texture_rect_region(PELLET, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(f * 40, 0, 40, 40))

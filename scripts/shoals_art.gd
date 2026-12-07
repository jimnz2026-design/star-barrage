extends RefCounted
## World 14 (The Wreck Shoals) creatures and projectiles (sf118): raymarched sprites (scratchpad
## w14/cre14.py) with their moving parts drawn live:
##   Pistol shrimp (small): a banded shrimp with one huge claw; it cocks the claw (glowing), then
##                          snaps a fast bubble at the ship.
##   Sea mine (medium): a rusty naval mine on a broken chain; its lamp blinks faster and faster,
##                      then it spits a ring of rivets (it does not blow itself up).
##   Cannon crab (medium): a sand crab with a little cannon strapped to its back, on the floor; its
##                         fuse sparks, then it lobs a cannonball in an arc onto the ship.
## Plus the Scuttle Dread's shells, cannonballs and chain shot.
const SHRIMP = preload("res://assets/shoals-shrimp.png")
const MINE = preload("res://assets/shoals-mine.png")
const CRAB = preload("res://assets/shoals-crab.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A cannon crab's legs and fuse drawn in batches (fewer draw calls in swarms).
static var fm: RefCounted = null
## How long a shrimp cocks its claw, a mine blinks, a crab's fuse burns before it fires (s).
const SNAP_TELL := 0.45
const MINE_TELL := 0.6
const FUSE_TELL := 0.6
const BUBBLE := Color(0.7, 0.98, 1.0)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color.WHITE

static func shrimp(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(SHRIMP.get_size())
	var cock: float = clampf(1.0 - n.windup / SNAP_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Its swimmerets paddle under it; its tail flicks.
	for i in range(4):
		var root := Vector2(-2.0 + i * 5.0, 6.0)
		n.draw_line(root, root + Vector2(-2.0 + sin(t * 18.0 + i) * 2.0, 5.0), Color(1.0, 0.7, 0.45, 0.8), 1.5)
	n.draw_set_transform(Vector2.ZERO, sin(t * 3.0) * 0.05, Vector2.ONE)
	n.draw_texture(SHRIMP, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)
	if cock > 0.0:
		# The claw cocks open and glows: a snap is coming.
		var c := Vector2(-22, 8)
		n.draw_circle(c, 4.0 + 8.0 * cock, Color(BUBBLE, 0.35 * cock))
		n.draw_line(c, c + Vector2(-6, -4 - 6 * cock), Color(1.0, 0.85, 0.7), 2.5)

static func mine(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(MINE.get_size())
	var arm: float = clampf(1.0 - n.windup / MINE_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	var tilt := sin(t * 1.2) * 0.12
	n.draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE)
	n.draw_texture(MINE, -s * 0.5, tint(n))
	# Its lamp: a slow red blink, faster and faster as it arms.
	var rate := 2.0 + 22.0 * arm
	var on := 0.5 + 0.5 * sin(t * rate)
	var lamp := Vector2(2, -10)
	n.draw_circle(lamp, 4.0 + 8.0 * arm * on, Color(1.0, 0.2, 0.15, (0.25 + 0.45 * arm) * on))
	n.draw_circle(lamp, 2.6, Color(1.0, 0.4 + 0.5 * on, 0.3, 1.0))
	n.draw_set_transform(Vector2.ZERO)

static func crab(n: Node2D) -> void:
	var t: float = n.age
	var s := Vector2(CRAB.get_size())
	var fuse: float = clampf(1.0 - n.windup / FUSE_TELL, 0.0, 1.0) if n.windup > 0.0 else 0.0
	# Six little legs scuttling under it.
	if fm == null: fm = FlatMesh.new()
	for i in range(3):
		for side in [-1.0, 1.0]:
			var hip := Vector2(-6.0 + i * 8.0, 14.0)
			var ph: float = t * 14.0 + i * 1.7 + (side + 1.0)
			var knee := hip + Vector2(side * 6.0 + sin(ph) * 2.0, 6.0)
			var foot := knee + Vector2(side * 4.0, 8.0 + cos(ph) * 1.5)
			var c := Color(0.75, 0.32, 0.16) if side > 0.0 else Color(0.5, 0.2, 0.1)
			fm.draw_polyline(PackedVector2Array([hip, knee, foot]), c, 2.5)
	fm.flush(n)
	n.draw_texture(CRAB, -s * 0.5 + Vector2(0, -4), tint(n))
	if fuse > 0.0:
		# The fuse at the breech sparks, then the muzzle glows.
		var f := Vector2(10, -6)
		for i in range(4):
			var d := Vector2.from_angle(t * 30.0 + i * 1.6)
			fm.draw_line(f, f + d * (3.0 + 4.0 * fuse), Color(1.0, 0.85, 0.3, 0.9), 1.5)
		fm.draw_circle(Vector2(-14, -20), 3.0 + 6.0 * fuse, Color(1.0, 0.55, 0.2, 0.5 * fuse))
		fm.flush(n)

## A Scuttle Dread shell from its deck gun: a pointed iron shell, fiery at the base.
static func shell(fx, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	var side := d.orthogonal()
	fx.glow(p - d * 10.0, 24.0, Color(1.0, 0.55, 0.2, 0.4))
	fx.line(p - d * 46.0, p - d * 8.0, 6.0, Color(0.85, 0.9, 0.92, 0.25))
	fx.poly(PackedVector2Array([p + d * 16.0, p + side * 8.0 - d * 6.0, p - side * 8.0 - d * 6.0]), Color(0.3, 0.32, 0.36))
	fx.disc(p - d * 5.0, 8.0, Color(0.26, 0.28, 0.31))
	fx.disc(p - d * 2.0 - side * 3.0, 3.0, Color(0.7, 0.72, 0.74))

## A cannonball: black iron with a grey shine and a smoke trail (big for the broadside, small for
## a cannon crab's lob).
static func cannonball(fx, p: Vector2, v: Vector2, r: float) -> void:
	var d := v.normalized()
	for i in range(3):
		fx.disc(p - d * (r + 8.0 + i * 12.0), r * (0.8 - i * 0.15), Color(0.82, 0.88, 0.9, 0.22 - i * 0.06))
	fx.glow(p, r * 2.0, Color(1.0, 0.55, 0.2, 0.3))
	fx.disc(p, r, Color(0.1, 0.1, 0.12))
	fx.disc(p + Vector2(-r * 0.3, -r * 0.35), r * 0.35, Color(0.55, 0.58, 0.6))

## (sf182) A GHOST SHIP's cannonball: a pale sea-green orb with a ghostly wisp trailing it.
static func ghostball(fx, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	for i in range(4):
		var w := sin(age * 12.0 + i * 1.3) * 5.0
		fx.disc(p - d * (16.0 + i * 13.0) + d.orthogonal() * w, 10.0 - i * 2.0, Color(0.55, 1.0, 0.85, 0.28 - i * 0.06))
	fx.glow(p, 30.0, Color(0.45, 1.0, 0.85, 0.35))
	fx.disc(p, 13.0, Color(0.2, 0.55, 0.5, 0.85))
	fx.disc(p, 9.0, Color(0.7, 1.0, 0.92, 0.8))
	fx.disc(p + Vector2(-4, -4), 3.5, Color(1, 1, 1, 0.9))

## Chain shot: two balls on a chain, spinning as they fly.
static func chainshot(fx, p: Vector2, age: float) -> void:
	var d := Vector2.from_angle(age * 7.0)
	var a := p + d * 30.0
	var b := p - d * 30.0
	fx.glow(p, 44.0, Color(1.0, 0.55, 0.2, 0.25))
	for i in range(7):
		var q := a.lerp(b, (i + 0.5) / 7.0)
		fx.disc(q, 3.0, Color(0.5, 0.52, 0.56))
	for c in [a, b]:
		fx.disc(c, 12.0, Color(0.1, 0.1, 0.12))
		fx.disc(c + Vector2(-4, -4), 4.0, Color(0.55, 0.58, 0.6))

## A pistol shrimp's snap: a fast, bright bubble with a shock ring.
static func snapbubble(fx, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	fx.line(p - d * 22.0, p, 5.0, Color(BUBBLE, 0.3))
	fx.glow(p, 18.0, Color(BUBBLE, 0.45))
	fx.arc(p, 7.0 + 2.0 * sin(age * 30.0), 0.0, TAU, 12, 2.0, Color(1, 1, 1, 0.9))
	fx.disc(p + Vector2(-2, -2), 2.0, Color(1, 1, 1, 0.9))

## A sea mine's rivet: a hot little bolt of iron.
static func rivet(fx, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	fx.line(p - d * 10.0, p, 3.0, Color(1.0, 0.45, 0.25, 0.45))
	fx.disc(p, 4.5, Color(0.5, 0.42, 0.36))
	fx.disc(p, 2.2, Color(1.0, 0.7, 0.45))

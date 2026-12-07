extends RefCounted
## World 4 (The Foundry) creatures and projectiles, drawn from painted parts and animated in code:
##   Rotor Drone  — small; a hovering eye on a spinning rotor that bobs along in a wave.
##   Buzzsaw      — medium; a tracked rover that rolls along the ground, spinning its blade,
##                  and leaps at the ship when it passes overhead.
##   Hover Turret — medium; its gun tracks the ship, paints it with a red laser sight, then fires.
## Plus the Harvester's cannon bolts, slam debris and launched drills, and the turret slugs.
const DRONE = preload("res://assets/foundry-drone.png")
const SAW = preload("res://assets/foundry-saw.png")
const TURRET = preload("res://assets/foundry-turret.png")
const GUN = preload("res://assets/foundry-turret-gun.png")
const DRILL = preload("res://assets/harvester-drill-1.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A saw's blade drawn in batches (fewer draw calls in swarms).
static var fm: RefCounted = null
const CYAN := Color(0.43, 0.93, 0.94)
const RED := Color(1.0, 0.3, 0.25)
const STEEL := Color("8c9a8e")
const DARK := Color("0a0e18")
## Drawing scale: the painted parts are drawn larger in flight (medium monsters most).
const SMALL := 1.25
const MEDIUM := 1.5
## Gun mount on the turret pod and the saw's blade hub (sprite pixels, before MEDIUM scaling).
const GUN_MOUNT := Vector2(-12, -2)
const GUN_LENGTH := 33.0
const BLADE_HUB := Vector2(-22, -2)
const BLADE_RADIUS := 19.0

## Where the turret's gun mount is in the world, relative to the turret.
static func gun_mount() -> Vector2:
	return GUN_MOUNT * MEDIUM

## A little brighter than painted so the dark armor reads against the dark ruins.
static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color(1.25, 1.3, 1.35)

static func drone(n: Node2D) -> void:
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * SMALL)
	var col := tint(n)
	# Rotor: two blurred blades spinning over the mast.
	var spin: float = n.age * 40.0
	for k in range(2):
		var w := absf(cos(spin + k * PI * 0.5)) * 22.0
		n.draw_line(Vector2(-w, -14), Vector2(w, -14), Color(0.75, 0.85, 0.85, 0.55), 2.0)
	n.draw_line(Vector2(-22, -14), Vector2(22, -14), Color(0.75, 0.85, 0.85, 0.12), 3.0)
	n.draw_texture(DRONE, -Vector2(DRONE.get_size()) * 0.5, col)
	# The eye blinks every few seconds.
	var blink: float = 0.25 if fposmod(n.age + n.base_y * 0.01, 3.1) < 0.12 else 1.0
	n.draw_circle(Vector2(-14, 2), 5.0, Color(CYAN, 0.25 * blink))
	n.draw_circle(Vector2(-15, 1), 1.8, Color(0.9, 1.0, 1.0, blink))
	n.draw_set_transform(Vector2.ZERO)

static func saw(n: Node2D) -> void:
	if fm == null: fm = FlatMesh.new()
	fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * MEDIUM)
	var col := tint(n)
	# Spinning blade behind its arm, throwing sparks while it grinds along the ground.
	var hub := BLADE_HUB
	var teeth := PackedVector2Array()
	var spin: float = -n.age * 16.0
	for k in range(24):
		var r := BLADE_RADIUS if k % 2 == 0 else BLADE_RADIUS - 5.0
		teeth.append(hub + Vector2.from_angle(spin + k * TAU / 24.0) * r)
	fm.draw_colored_polygon(teeth, Color("2a323c"))
	fm.draw_polyline(teeth + PackedVector2Array([teeth[0]]), STEEL, 1.5)
	fm.draw_circle(hub, BLADE_RADIUS - 9.0, Color("1a2130"))
	for k in range(3):
		var d := Vector2.from_angle(spin * 1.0 + k * TAU / 3.0)
		fm.draw_line(hub + d * 3.0, hub + d * (BLADE_RADIUS - 7.0), Color(STEEL, 0.6), 1.5)
	fm.flush(n)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * MEDIUM)
	n.draw_texture(SAW, -Vector2(SAW.get_size()) * 0.5, col)
	n.draw_set_transform(Vector2.ZERO)
	fm.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * MEDIUM)
	fm.draw_circle(hub, 3.5, Color("c6d0c4"))
	if n.gape < 0.5:
		for k in range(3):
			var life := fposmod(n.age * 5.0 + k * 0.33, 1.0)
			var p := hub + Vector2(6.0 + life * 26.0, BLADE_RADIUS - 2.0 - life * 16.0 + life * life * 22.0)
			fm.draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, 0.8, 0.4, 1.0 - life))
	fm.flush(n)

static func turret(n: Node2D) -> void:
	var k := MEDIUM
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	var col := tint(n)
	# Hover jet under the pod.
	var flame := 8.0 + 4.0 * sin(n.age * 37.0)
	n.draw_colored_polygon(PackedVector2Array([Vector2(-5, 20), Vector2(0, 20 + flame), Vector2(5, 20)]), Color(CYAN, 0.7))
	n.draw_texture(TURRET, -Vector2(TURRET.get_size()) * 0.5, col)
	# The gun tracks its target (eye_look holds the aim direction).
	var aim: Vector2 = n.eye_look if n.eye_look.length() > 0.1 else Vector2.LEFT
	n.draw_set_transform(GUN_MOUNT * k, aim.angle() - PI, Vector2.ONE * k)
	n.draw_texture(GUN, -Vector2(34, 7), col)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	# Laser sight while it aims, then a muzzle flash.
	var muzzle := GUN_MOUNT + aim * GUN_LENGTH
	var eye := Vector2(-8, -11)
	var aiming: bool = n.windup > 0.0
	n.draw_circle(eye, 5.0, Color(RED if aiming else CYAN, 0.3))
	n.draw_circle(eye, 2.0, Color(1.0, 0.8, 0.75) if aiming else Color(0.85, 1.0, 1.0))
	if aiming:
		var alpha := 0.35 + 0.35 * sin(n.age * 30.0)
		n.draw_line(muzzle, muzzle + aim * 1400.0, Color(RED, alpha * 0.4), 3.0)
		n.draw_line(muzzle, muzzle + aim * 1400.0, Color(1.0, 0.55, 0.5, alpha), 1.0)
	if n.lunge > 0.0:
		n.draw_circle(muzzle, 7.0 * n.lunge / 0.12, Color(1.0, 0.8, 0.5, 0.8))
	n.draw_set_transform(Vector2.ZERO)

## --- projectiles ----------------------------------------------------------------------------
static func bolt(n, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	n.draw_line(p - d * 18.0, p + d * 4.0, Color(CYAN, 0.3), 9.0)
	n.draw_line(p - d * 14.0, p + d * 3.0, Color(0.85, 1.0, 1.0), 3.5)

static func slug(n, p: Vector2, v: Vector2) -> void:
	var d := v.normalized()
	n.draw_line(p - d * 16.0, p, Color(RED, 0.35), 8.0)
	n.draw_circle(p, 4.5, Color(1.0, 0.7, 0.55))

static func debris(n, p: Vector2, v: Vector2, age: float, twist: float) -> void:
	var spin := age * 9.0 + twist
	var pts := PackedVector2Array()
	for k in range(5):
		pts.append(p + Vector2.from_angle(spin + k * TAU / 5.0) * (6.0 + 3.0 * sin(twist * 3.0 + k)))
	n.draw_colored_polygon(pts, Color("2b3036"))
	n.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("6d7470"), 1.5)

static func drill(n: Node2D, p: Vector2, v: Vector2, age: float) -> void:
	var d := v.normalized()
	# Smoke trail, then the drill with its tip leading.
	for k in range(4):
		n.draw_circle(p - d * (30.0 + k * 10.0), 3.0 + k * 1.5, Color(0.6, 0.65, 0.65, 0.18 - k * 0.04))
	n.draw_set_transform(p, d.angle() - PI * 0.5)
	var size := Vector2(DRILL.get_size())
	n.draw_texture(DRILL, Vector2(-size.x * 0.5, -size.y * 0.6))
	var y := fposmod(age * 400.0, size.y) - size.y * 0.6
	n.draw_line(Vector2(-size.x * 0.4, y), Vector2(size.x * 0.4, y + 3.0), Color(1.0, 0.5, 0.3, 0.8), 1.5)
	n.draw_set_transform(Vector2.ZERO)

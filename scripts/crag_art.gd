extends RefCounted
## World 7 (The Molten Crag) creatures and projectiles, painted with volume (sphere and cylinder
## shading, rock bump, specular and a warm under-light from the lava) and animated in code:
##   Cinder        — small; a tumbling ember rock trailing sparks.
##   Slag Floater  — medium; a rock crust over a molten belly that drips lava as it drifts.
##   Obsidian Totem — medium; a carved black stone whose runes ignite before it lobs fireballs.
## Plus lava drops, fireballs, the Golem's thrown rocks and their fragments.
const ROCK = preload("res://assets/golem-rock.png")
const CINDER = preload("res://assets/crag-cinder.png")
const SLAG = preload("res://assets/crag-slag.png")
const TOTEM = preload("res://assets/crag-totem.png")
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## (sf144) A cinder's sparks drawn in one batch (fewer draw calls in swarms).
static var fm: RefCounted = null
const MAGMA := Color(1.0, 0.55, 0.15)
const HOT := Color(1.0, 0.85, 0.45)

static func tint(n: Node2D) -> Color:
	return Color(1.7, 1.7, 1.7) if n.flash > 0 else Color(1.1, 1.05, 1.05)

static func cinder(n: Node2D) -> void:
	if fm == null: fm = FlatMesh.new()
	for i in range(5):
		var t := fposmod(n.age * 3.0 + i * 0.2, 1.0)
		fm.draw_circle(Vector2(10 + t * 40.0, sin(i * 2.3 + n.age * 5.0) * 6.0 * t), 3.0 * (1.0 - t) + 1.0, Color(MAGMA, 0.6 * (1.0 - t)))
	fm.draw_circle(Vector2.ZERO, 20.0, Color(MAGMA, 0.15))
	fm.flush(n)
	n.draw_set_transform(Vector2.ZERO, n.age * 4.0, Vector2.ONE * 0.95)
	n.draw_texture(CINDER, -Vector2(CINDER.get_size()) * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)

## The slag floater bobs; its molten belly bulges and drips.
static func slag(n: Node2D) -> void:
	var s := Vector2(SLAG.get_size())
	var squash := 1.0 + 0.05 * sin(n.age * 3.0)
	n.draw_circle(Vector2(0, 14), 30.0, Color(MAGMA, 0.15))
	var drip := fposmod(n.age * 1.3, 1.0)
	n.draw_circle(Vector2(7, 44 + drip * 16.0), 4.0 * (1.0 - drip * 0.5), Color(MAGMA, 0.9 - drip * 0.6))
	n.draw_set_transform(Vector2.ZERO, sin(n.age * 1.2) * 0.08, Vector2(1.2 / squash, 1.2 * squash))
	n.draw_texture(SLAG, -s * 0.5, tint(n))
	n.draw_set_transform(Vector2.ZERO)

## The totem's eyes and runes ignite before it lobs its fireballs.
static func totem(n: Node2D) -> void:
	var s := Vector2(TOTEM.get_size())
	var heat: float = clampf(1.0 - n.windup / 0.7, 0.0, 1.0) if n.windup > 0.0 else 0.15 + 0.1 * sin(n.age * 2.0)
	n.draw_set_transform(Vector2.ZERO, sin(n.age * 0.8) * 0.05, Vector2.ONE * 1.1)
	n.draw_texture(TOTEM, -s * 0.5, tint(n))
	for ex in [-9.0, 9.0]:
		n.draw_circle(Vector2(ex, -20), 3.0 + 2.0 * heat, Color(HOT, 0.4 + 0.6 * heat))
	for ry in [18.0, 30.0]:
		n.draw_line(Vector2(-12, ry), Vector2(12, ry), Color(MAGMA, 0.25 + 0.75 * heat), 2.0)
	n.draw_circle(Vector2(0, 2), 4.0 * heat, Color(HOT, heat))
	n.draw_set_transform(Vector2.ZERO)

static func lava(n, p: Vector2, age: float) -> void:
	n.draw_circle(p, 8.0, Color(MAGMA, 0.25))
	n.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(4.5, 1), p + Vector2(0, 5), p + Vector2(-4.5, 1)]), MAGMA)
	n.draw_circle(p + Vector2(-1, 0), 1.8, HOT)

static func fireball(n, p: Vector2, v: Vector2, age: float) -> void:
	var back := -v.normalized()
	for i in range(4):
		n.draw_circle(p + back * (6.0 + i * 6.0), 7.0 - i * 1.4, Color(MAGMA, 0.45 - i * 0.1))
	n.draw_circle(p, 10.0 + sin(age * 25.0), Color(MAGMA, 0.35))
	n.draw_circle(p, 6.0, HOT)
	n.draw_circle(p, 3.0, Color(1, 1, 0.9))

static func rock(n: Node2D, p: Vector2, age: float, scale: float) -> void:
	n.draw_circle(p, 26.0 * scale, Color(MAGMA, 0.15))
	n.draw_set_transform(p, age * 5.0, Vector2.ONE * scale)
	n.draw_texture(ROCK, -Vector2(ROCK.get_size()) * 0.5, Color.WHITE)
	n.draw_set_transform(Vector2.ZERO)

static func frag(n: Node2D, p: Vector2, age: float) -> void:
	n.draw_set_transform(p, age * 9.0, Vector2.ONE * 0.35)
	n.draw_texture(ROCK, -Vector2(ROCK.get_size()) * 0.5, Color(1.1, 0.9, 0.8))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_circle(p, 4.0, Color(MAGMA, 0.35))

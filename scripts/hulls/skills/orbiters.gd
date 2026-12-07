extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Orbiters: drones circling the ship; picked, they fly in from further out.
## (sf149) The hull's own drones (motif_art.gd drone): a little drone in its livery, a wasp, a crystal
## shard, a jelly, a soul wisp or a fireball, in its colours.

## Each drone's heading: along its orbit (orbit_angle grows).
static func heading(g, o: Vector2) -> Vector2:
	return -(o - g.player).normalized().orthogonal()

func layer() -> String:
	return "under"
func order() -> int:
	return 2

func draw_ship(g) -> void:
	for o in g.build.orbit_points(g.player):
		MotifArt.drone(g, o, heading(g, o), motif(), pal(), g.elapsed, hull)

func draw_cue(g, k: float, e: float, col: Color) -> void:
	for o in g.build.orbit_points(g.player):
		var from: Vector2 = g.player + (o - g.player) * 3.0
		var at: Vector2 = from.lerp(o, e)
		g.fx.line(from.lerp(o, e * 0.6), at, 3.0 * (1.0 - k), Color(col, 0.6 * (1.0 - k)))
		g.fx.line(from.lerp(o, e * 0.8), at, 1.5 * (1.0 - k), Color(pal().light, 0.8 * (1.0 - k)))
		MotifArt.drone(g.fx, at, (o - from).normalized(), motif(), pal(), g.elapsed, hull, 1.0 - k)

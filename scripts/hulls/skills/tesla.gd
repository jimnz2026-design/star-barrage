extends "res://scripts/hulls/skills/fusion.gd"
## (sf148; sf92) TESLA RING: a crackling ring of lightning through the drones (jitter from the
## clock, not the game's dice, so drawing never changes what the game rolls).
## (sf149) In the hull's bolt colours; its drones (orbiters.gd) are its nodes, each with a spark
## and a glow round it.
const Quality = preload("res://scripts/quality.gd")
func layer() -> String:
	return "under"

func draw_ship(g) -> void:
	var col: Color = hull.tint(pal().main, g.player, g.elapsed)
	var core: Color = hull.tint(pal().light, g.player, g.elapsed).lerp(Color.WHITE, 0.25)
	var r: float = g.build.orbit_radius()
	# (sf154) The crackling ring is traced by the ring shader (ring_batch.gd "lightning").
	if not Quality.low: g.rings.ring(g.player, r, "lightning", 7.0, Color(col, 0.16 + 0.06 * sin(g.elapsed * 9.0)), g.elapsed)
	g.rings.ring(g.player, r, "lightning", 2.0, Color(core, 0.85), g.elapsed)
	# The drones are its nodes: brighter, with a spark.
	for o in g.build.orbit_points(g.player):
		g.fx.disc(o, 15.0, Color(col, 0.25))
		g.fx.line(o + Vector2(-7, 0), o + Vector2(7, 0), 1.5, Color(core, 0.7))
		g.fx.line(o + Vector2(0, -7), o + Vector2(0, 7), 1.5, Color(core, 0.7))

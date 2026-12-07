extends "res://scripts/hulls/look.gd"
## (sf148) The ARMORY's laser: a beam from each firing position across the screen, in the hull's
## three laser colours (a seraph's turning through the rainbow), fading out (g.beam_flash).
func draw(g) -> void:
	if g.beam_flash <= 0: return
	var lc: Array = hull.laser_colours(g.elapsed)
	for origin in g.beams:
		var fade := minf(1, g.beam_flash / 0.12)
		g.draw_line(origin, Vector2(1280, origin.y), Color(lc[0], 0.18 * fade), 26)
		g.draw_line(origin, Vector2(1280, origin.y), Color(lc[1], fade), 10)
		g.draw_line(origin, Vector2(1280, origin.y), Color(lc[2], fade), 4)

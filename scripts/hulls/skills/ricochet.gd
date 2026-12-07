extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Ricochet: a bounced shot's trail bends where it turned.
## (sf149) In the hull's hit colour, a mote of its family where it turned.
func shot_flag() -> String:
	return "kink"

func draw_shot(g, b: Dictionary) -> void:
	var kd: Vector2 = (b.v as Vector2).normalized()
	var k: float = float(b.kink_life) / 0.14
	var col: Color = hull.tint(pal().hit, b.p, g.elapsed)
	g.fx.line(b.kink, b.p - kd * 14.0, 2.0, Color(col, 0.6 * k))
	MotifArt.speck(g.fx, b.kink, 2.5, motif(), Color(col, 0.7 * k))

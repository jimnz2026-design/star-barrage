extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Point Defence: the turret on the ship's back, its barrel on its last target.
## (sf149) Its mount in the hull's family's shape (motif_art.gd badge) and livery; the barrel and
## its light in the hull's bolt colours.
func layer() -> String:
	return "over"

func draw_ship(g) -> void:
	var p: Dictionary = pal()
	var tp: Vector2 = g.player + Vector2(-6, -12)
	var light: Color = hull.tint(p.light, tp, g.elapsed)
	var aim := Vector2.from_angle(g.build.turret_angle)
	g.fx.draw_line(tp, tp + aim * 13.0, Color(p.fin if motif() == "hex" else p.main).lerp(light, 0.35), 3.0)
	g.fx.draw_line(tp + aim * 10.0, tp + aim * 13.5, light, 3.0)
	MotifArt.badge(g.fx, tp, 5.5, motif(), p.body if motif() in ["hex", "ribs"] else Color(p.main).darkened(0.25), light)
	g.fx.disc(tp, 2.2, light)

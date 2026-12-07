extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Wingman: picked, the wingmen (the companion's look, game_draw draw_companions) streak in
## from behind.
## (sf149) Their streaks in the hull's engine flame.
func draw_cue(g, k: float, e: float, col: Color) -> void:
	for wp in g.build.wing_points(g.player):
		var from2: Vector2 = wp + Vector2(-260, 0)
		g.fx.line(from2.lerp(wp, e * 0.7), from2.lerp(wp, e), 4.0 * (1.0 - k), Color(col, 0.7 * (1.0 - k)))
		g.fx.line(from2.lerp(wp, e * 0.85), from2.lerp(wp, e), 2.0 * (1.0 - k), Color(pal().engine_hot, 0.9 * (1.0 - k)))

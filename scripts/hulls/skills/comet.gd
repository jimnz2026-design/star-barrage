extends "res://scripts/hulls/skills/fusion.gd"
## (sf148; sf92) COMET: its head while it dashes, and the burning trail it leaves.
## (sf149) In the hull's own fire, motes of its family shed along the trail. (sf150) Burning colours
## (hull.gd pal burn).
const T = preload("res://scripts/tuning.gd")
const Quality = preload("res://scripts/quality.gd")
func layer() -> String:
	return "world"

func draw_ship(g) -> void:
	var fire: Color = pal().burn
	var hot: Color = pal().burn_hot
	for i in range(g.comet_trail.size() - 1):
		var a: Dictionary = g.comet_trail[i]
		var b: Dictionary = g.comet_trail[i + 1]
		if a.p.distance_to(b.p) > 80.0: continue
		var k: float = clampf(float(b.life) / T.COMET_TRAIL, 0.0, 1.0)
		var flick := 0.85 + 0.15 * sin(g.elapsed * 30.0 + i)
		if not Quality.low: g.fx.line(a.p, b.p, 22.0 * k * flick, Color(fire.darkened(0.15), 0.22 * k))
		g.fx.line(a.p, b.p, 9.0 * k, Color(fire, 0.65 * k))
		g.fx.line(a.p, b.p, 3.0 * k, Color(hot, 0.8 * k))
		if i % 3 == 0 and not Quality.low: MotifArt.speck(g.fx, b.p + Vector2(0, -10.0 * (1.0 - k)), 2.5 * k + 0.5, motif(), Color(hot, 0.6 * k))
	if g.dash_time > 0.0 and g.build.fusion("comet"):
		g.fx.glow(g.player, 54.0, Color(fire, 0.55))
		var back: Vector2 = -g.dash_dir.normalized() if g.dash_dir.length() > 0.1 else Vector2.LEFT
		var side: Vector2 = back.orthogonal()
		g.fx.poly(PackedVector2Array([g.player + side * 26.0, g.player + back * 90.0, g.player - side * 26.0]), Color(fire, 0.55))
		g.fx.poly(PackedVector2Array([g.player + side * 12.0, g.player + back * 55.0, g.player - side * 12.0]), Color(hot, 0.8))

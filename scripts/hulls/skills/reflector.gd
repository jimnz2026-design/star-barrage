extends "res://scripts/hulls/skills/fusion.gd"
## (sf148; sf92) REFLECTOR: a monster's shot turned back, and the pulse when the shield breaks and
## turns every shot near it back (draw_ring).
## (sf149) A turned shot becomes the hull's: its bolt colours round a white core; the pulse in its
## family's shape and its hit colour.
const T = preload("res://scripts/tuning.gd")
func shot_flag() -> String:
	return "reflected"

func draw_shot(g, b: Dictionary) -> void:
	if not b.reflected: return
	var rd: Vector2 = (b.v as Vector2).normalized()
	var main: Color = hull.tint(pal().main, b.p, g.elapsed)
	g.fx.line(b.p - rd * 22.0, b.p, 6.0, Color(main, 0.35))
	g.fx.disc(b.p, 7.0, Color(main, 0.45))
	g.fx.disc(b.p, 3.5, Color(pal().light).lerp(Color.WHITE, 0.6))

func draw_ring(g, ring: Dictionary, k: float, grow: float) -> void:
	var rad2 := T.REFLECT_PULSE * grow
	var col: Color = hull.tint(pal().hit, ring.p, g.elapsed)
	g.rings.ring(ring.p, rad2, motif(), 4.0 * (1.0 - k) + 1.0, Color(col, 0.85 * (1.0 - k)), g.elapsed)
	g.rings.ring(ring.p, rad2 * 0.8, motif(), 2.0, Color(1, 1, 1, 0.5 * (1.0 - k)), g.elapsed)

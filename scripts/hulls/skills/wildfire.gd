extends "res://scripts/hulls/skills/fusion.gd"
## (sf148; sf92) WILDFIRE: a shot that has bounced burns white-hot, trailing flame; a burning death
## bursts in a ring of fire (draw_ring: k 0 → 1 of its life, grow eased).
## (sf149) In the hull's own fire, the ring in its family's shape. (sf150) Burning colours (hull.gd
## pal burn).
const T = preload("res://scripts/tuning.gd")
const Quality = preload("res://scripts/quality.gd")
func shot_flag() -> String:
	return "bounced"

func draw_shot(g, b: Dictionary) -> void:
	if not b.bounced: return
	var fire: Color = pal().burn
	var hot: Color = pal().burn_hot
	var fd: Vector2 = (b.v as Vector2).normalized()
	g.fx.line(b.p - fd * 30.0, b.p, 7.0, Color(fire, 0.45))
	g.fx.line(b.p - fd * 18.0, b.p, 3.0, Color(hot, 0.8))
	g.fx.disc(b.p, 6.0, Color(fire.lerp(hot, 0.4), 0.5))

func draw_ring(g, ring: Dictionary, k: float, grow: float) -> void:
	var fx = g.fx
	var fire: Color = pal().burn
	var hot: Color = pal().burn_hot
	var rad := T.WILDFIRE_RADIUS * grow
	fx.disc(ring.p, rad, Color(fire, 0.16 * (1.0 - k)))
	g.rings.ring(ring.p, rad, motif(), 9.0 * (1.0 - k) + 1.0, Color(fire.lerp(hot, 0.25), 0.75 * (1.0 - k)), g.elapsed)
	g.rings.ring(ring.p, rad * 0.92, "circle", 3.0, Color(hot, 0.8 * (1.0 - k)), g.elapsed)
	# Flame tongues licking outward.
	if not Quality.low:
		for i in range(8):
			var a: float = i * TAU / 8.0 + float(ring.p.x) * 0.01
			var base: Vector2 = ring.p + Vector2.from_angle(a) * rad * 0.85
			fx.line(base, base + Vector2.from_angle(a) * 22.0 * (1.0 - k), 6.0 * (1.0 - k), Color(fire.lerp(hot, 0.3), 0.7 * (1.0 - k)))

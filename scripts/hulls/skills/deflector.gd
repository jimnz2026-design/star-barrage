extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Deflector: a ring round the ship while it is ready; forming (picked or recharged) and
## breaking (it took a hit) are draw_fx moments (k 0 → 1). Its forming is its pick cue.
## (sf149) The ring in the hull's family's shape (motif_art.gd ring) and its bolts' colours.
const ShotFx = preload("res://scripts/shot_fx.gd")
const R := 44.0

func colour(g) -> Color:
	return hull.tint(pal().light.lerp(pal().main, 0.35), g.player, g.elapsed)

func layer() -> String:
	return "over"
func order() -> int:
	return 1

## (Only while it is ready, and not while it forms or breaks: draw_fx.)
func draw_ship(g) -> void:
	if not g.build.shield_ready or g.shield_animating(false): return
	var wob := 1.0 + 0.04 * sin(g.elapsed * 6.0)
	var col := colour(g)
	g.fx.disc(g.player, R * wob, Color(col, 0.07))
	g.rings.ring(g.player, R * wob, motif(), 2.5, Color(col, 0.6), g.elapsed)

func draw_fx(g, kind: String, k: float) -> void:
	if kind == "form": ShotFx.shield_form(g.fx, g.player, R, colour(g), k)
	else: ShotFx.shield_break(g.fx, g.player, R, colour(g), k)

func draw_cue(_g, _k: float, _e: float, _col: Color) -> void:
	pass  # (the shield forming is its cue)

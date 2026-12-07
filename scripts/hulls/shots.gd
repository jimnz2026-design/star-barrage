extends "res://scripts/hulls/look.gd"
## (sf148) A hull's bolts: their meshes (shot_fx.gd, by the hull's paint), the radiant streak behind
## a bought hull's bolts, the seraph's prism tint, the muzzle flash. The game draws ~140 bolts a
## frame, so the plain ones are drawn by its own fast path from these settings; a hull whose bolts
## need drawing of their own sets `custom` and overrides draw_bolt (called for every bolt).
const Art = preload("res://scripts/ship_art.gd")
const ShotFx = preload("res://scripts/shot_fx.gd")
const Quality = preload("res://scripts/quality.gd")

## Draw every bolt through draw_bolt (slower: only for a hull with bolts of its own).
var custom := false

## The mesh of plain bolt look `look` (0 plain, 1 overcharged, 2 critical, 3 needle).
func mesh(look: int, low: bool) -> ArrayMesh:
	return ShotFx.bolt_mesh(look, low, hull.paint)

## How long the radiant streak behind each bolt is (0: none).
func trail_length() -> float:
	return 0.0 if int(hull.arsenal.radiant) == 0 else 34.0 * float(hull.arsenal.shape[0])

## A bolt's colour tint: the seraph's bolts fan through the rainbow (not its criticals).
func tint(p: Vector2, clock: float, base: Color, crit: bool) -> Color:
	return base * Art.prism_tint(p, clock) if hull.prism() and not crit else base

## The radiant streak behind a bolt at p flying along v.
func draw_trail(fx, p: Vector2, v: Vector2, tint_col: Color, length: float) -> void:
	var sd := v.normalized()
	var trail_col: Color = (tint_col if hull.prism() else Color.WHITE) * (hull.arsenal.bolt[0] as Color)
	# (LOW: the thin bright streak only.)
	if not Quality.low: fx.line(p - sd * length, p - sd * 6.0, 6.0, Color(trail_col, 0.22))
	fx.line(p - sd * length * 0.7, p - sd * 6.0, 2.0, Color(trail_col.lightened(0.4), 0.5))

## One bolt (only with `custom`): pl is [look, length scale, width scale, tint] (game_draw.gd).
## (sf154) The plain bolt's mesh carries its radiant streak (shot_fx.gd bolt_mesh); draw_trail is
## for a hull whose own bolts want a streak drawn by hand.
func draw_bolt(g, b: Dictionary, pl: Array) -> void:
	var t := tint(b.p, g.elapsed, pl[3], int(pl[0]) == 2)
	g.add_plain_shot(b.p, b.v, pl[0], pl[1], pl[2], t)

## The flash at the muzzle as a volley leaves (k 1 → 0).
func draw_muzzle(fx, at: Vector2, k: float, dim: bool) -> void:
	ShotFx.muzzle(fx, at, k, dim, hull.paint)

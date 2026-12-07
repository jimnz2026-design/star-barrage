extends RefCounted
## (sf100) The baby void manta in flight: a small pixel sprite (assets/manta.png, built by
## tools/ship_art like the Kestrel's parts) in the Wingman's slot. 44×44 cells (sf101: ~33 px
## across, its eye 1.45× and its cyan edges and markings thickened to read at phone size): rows are the
## markings (0–3, from worlds cleared: visual progression, never bigger), columns 0–3 its resting
## wingbeat and 4–5 its attack face (a slit eye, a low brow, flared wings) while monsters are about.
## Its one tell: the eye brightens over the last EYE_LEAD seconds before each bolt (`glow`).
## No particles, no lights: one sprite and, when glowing, two small discs.
const SHEET := preload("res://assets/manta.png")
const CELL := 44.0
## The eye, from the sprite's centre (1× pixels).
const EYE := Vector2(5.2, -0.9)
const EYE_LEAD := 0.14

static func draw(n: CanvasItem, p: Vector2, age: float, markings: int, feral: bool, glow: float, tint: Color = Color.WHITE) -> void:
	# Swimming in place: a slow bob and drift.
	var at := p + Vector2(sin(age * 1.7) * 1.5, sin(age * 2.3) * 2.0)
	var col: int
	if feral: col = 4 + int(fposmod(age / 0.5, 1.0) * 2.0)
	else: col = int(fposmod(age / 1.2, 1.0) * 4.0)
	var row := clampi(markings, 0, 3)
	var origin := (at - Vector2(CELL, CELL) * 0.5).round()
	n.draw_texture_rect_region(SHEET, Rect2(origin, Vector2(CELL, CELL)), Rect2(Vector2(col * CELL, row * CELL), Vector2(CELL, CELL)), tint)
	if glow > 0.0:
		var e := origin + Vector2(CELL, CELL) * 0.5 + EYE
		n.draw_circle(e, 2.5 + 2.0 * glow, Color(0.5, 1.0, 1.0, 0.35 * glow * tint.a))
		n.draw_circle(e, 1.3, Color(0.9, 1.0, 1.0, glow * tint.a))

## The manta's bolt (looks only: it is a Wingman shot): a short cyan streak with a white core.
static func bolt(fx, p: Vector2, v: Vector2, dim: bool) -> void:
	var d := v.normalized()
	var a := 0.75 if dim else 1.0
	fx.line(p - d * 16.0, p, 5.0, Color(0.37, 0.91, 0.94, 0.35 * a))
	fx.line(p - d * 11.0, p + d * 2.0, 2.0, Color(0.85, 1.0, 1.0, a))

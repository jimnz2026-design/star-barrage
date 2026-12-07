extends RefCounted
## (sf90) The combat colours, one meaning each, used by the HUD, the boss bar, the results panel,
## the pause screen and the touch buttons. Each comes with a shape or an animation as well, so it
## never rests on colour alone:
##   DANGER / WARN  what can hurt you, and your hull running low (red pulses under a quarter)
##   MINT           pickups and recovery: hull when healthy, repairs, the laser charge
##   GOLD           currency only: shards, salvage, prices (a diamond glint)
##   WEAK           an exposed weak point: white corner brackets that close in and pulse
##   STEEL          can't be hurt right now (a padlock), and neutral states
##   TEXT / DIM     plain labels
const DANGER := Color("ff6a5e")
const WARN := Color("ffb050")
const MINT := Color("8ee6d8")
const GOLD := Color("f3d27a")
const WEAK := Color("f4fbff")
const STEEL := Color("9aabbb")
const TEXT := Color("e0edf4")
const DIM := Color("6d9aad")
const PANEL := Color(0.03, 0.07, 0.12, 0.94)
const EDGE := Color(0.25, 0.42, 0.52, 0.55)
## The boss's health: the enemy's colour, hot red-orange going to orange as it empties.
const BOSS_FULL := Color("ff7a5a")
const BOSS_LOW := Color("ffa04a")

## The exposed weak point's symbol: four corner brackets around `box`, closing in and pulsing.
static func brackets(n: CanvasItem, box: Rect2, clock: float, alpha: float = 1.0) -> void:
	if alpha <= 0.01: return
	var beat := 0.5 + 0.5 * sin(clock * 6.0)
	var pad := 6.0 + 4.0 * beat
	var r := box.grow(pad)
	var arm := clampf(minf(r.size.x, r.size.y) * 0.28, 7.0, 22.0)
	var corners := [[r.position, Vector2(1, 0), Vector2(0, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)],
		[r.end, Vector2(-1, 0), Vector2(0, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1)]]
	for c in corners:
		var p: Vector2 = c[0]
		var pts := PackedVector2Array([p + c[1] * arm, p, p + c[2] * arm])
		n.draw_polyline(pts, Color(0.02, 0.04, 0.08, 0.55 * alpha), 5.0)
		n.draw_polyline(pts, Color(WEAK, (0.75 + 0.25 * beat) * alpha), 2.5)

## A small padlock (can't be hurt), centred on `at`.
static func padlock(n: CanvasItem, at: Vector2, size: float, col: Color) -> void:
	n.draw_arc(at + Vector2(0, -size * 0.25), size * 0.32, PI, TAU, 10, col, maxf(1.5, size * 0.12))
	n.draw_rect(Rect2(at + Vector2(-size * 0.45, -size * 0.25), Vector2(size * 0.9, size * 0.7)), col)

## The shard glint (currency), centred on `at`.
static func shard(n: CanvasItem, at: Vector2, size: float) -> void:
	n.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size), at + Vector2(size * 0.6, 0), at + Vector2(0, size), at + Vector2(-size * 0.6, 0)]), Color("dbb578"))
	n.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size), at + Vector2(size * 0.6, 0), at + Vector2(0, -size * 0.1)]), GOLD)

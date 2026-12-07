extends "res://scripts/hulls/look.gd"
## (sf148) The ARMORY's ice bomb (sf135): frost creeping in from the edges, a cold tint, a ring of
## ice round every frozen monster shot, and the time left as a draining bar over the ship; it blinks
## out over its last second. (The same for every hull so far.)
const COL := Color(0.84, 0.95, 1.0)
func draw(g) -> void:
	if g.ice_time <= 0.0: return
	var k := minf(1.0, (g.ice_full - g.ice_time) / 0.25)
	if g.ice_time < 1.0: k *= 0.55 + 0.45 * absf(sin(g.ice_time * 14.0))
	g.draw_rect(Rect2(0, 79, 1280, 584), Color(0.55, 0.8, 1.0, 0.1 * k))
	var edge := Color(0.82, 0.94, 1.0, 0.42 * k)
	var clear := Color(0.82, 0.94, 1.0, 0.0)
	var w := 90.0
	g.draw_polygon(PackedVector2Array([Vector2(0, 79), Vector2(1280, 79), Vector2(1280 - w, 79 + w), Vector2(w, 79 + w)]), PackedColorArray([edge, edge, clear, clear]))
	g.draw_polygon(PackedVector2Array([Vector2(0, 663), Vector2(w, 663 - w), Vector2(1280 - w, 663 - w), Vector2(1280, 663)]), PackedColorArray([edge, clear, clear, edge]))
	g.draw_polygon(PackedVector2Array([Vector2(0, 79), Vector2(w, 79 + w), Vector2(w, 663 - w), Vector2(0, 663)]), PackedColorArray([edge, clear, clear, edge]))
	g.draw_polygon(PackedVector2Array([Vector2(1280, 79), Vector2(1280, 663), Vector2(1280 - w, 663 - w), Vector2(1280 - w, 79 + w)]), PackedColorArray([edge, edge, clear, clear]))
	var n := 0
	# (sf144) The frozen shots' rings in one batch (they were a draw call each).
	for b in g.bullets:
		if b.friendly or b.get("dead", false): continue
		n += 1
		if n > 160: break
		g.bfx.arc(b.p, 13.0, 0, TAU, 10, 2.0, Color(COL, 0.55 * k))
	g.bfx.flush(g)
	var bar := Rect2(g.player + Vector2(-30, -48), Vector2(60, 5))
	g.draw_rect(bar, Color(0.05, 0.1, 0.16, 0.7 * k))
	g.draw_rect(Rect2(bar.position, Vector2(bar.size.x * g.ice_time / g.ice_full, bar.size.y)), Color(COL, k))

extends RefCounted
## Vector icons for the in-run skills, drawn at any size (cards, HUD row), plus the XP gem.
const Skills = preload("res://scripts/skills.gd")

static func bolt(n, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	n.draw_line(a, b, Color(col, 0.25), w * 2.6)
	n.draw_line(a, b, col, w)

static func poly(n, pts: Array, col: Color) -> void:
	n.draw_colored_polygon(PackedVector2Array(pts), col)

## Icon for skill `id`, centred on `c`, `s` = half size.
static func icon(n, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.5, s * 0.12)
	var u := s / 10.0
	match id:
		"forked_arc":
			for side in [-1.0, 1.0]:
				n.draw_polyline(PackedVector2Array([c + Vector2(-9, 0)*u, c + Vector2(0, -2*side)*u, c + Vector2(1, 3*side)*u, c + Vector2(9, 7*side)*u]), col, w)
		"core_breaker":
			n.draw_arc(c, s*0.68, 0, TAU, 24, col, w)
			bolt(n, c+Vector2(-9, 6)*u, c+Vector2(8, -6)*u, col, w)
		"bulwark":
			n.draw_polyline(PackedVector2Array([c+Vector2(-8,-7)*u, c+Vector2(8,-7)*u, c+Vector2(7,3)*u, c+Vector2(0,9)*u, c+Vector2(-7,3)*u, c+Vector2(-8,-7)*u]), col, w)
			n.draw_line(c-Vector2(0,5)*u, c+Vector2(0,6)*u, col, w)
		"multishot":
			for k in range(3): bolt(n, c + Vector2(-7 + k * 3, -5 + k * 5) * u, c + Vector2(1 + k * 3, -5 + k * 5) * u, col, w)
		"spread":
			for ang in [-0.45, 0.0, 0.45]: bolt(n, c + Vector2(-7, 0) * u, c + (Vector2(-7, 0) + Vector2.from_angle(ang) * 15.0) * u, col, w)
		"rear":
			bolt(n, c + Vector2(-1, 0) * u, c + Vector2(8, 0) * u, col, w)
			bolt(n, c + Vector2(-2, 0) * u, c + Vector2(-9, 0) * u, col, w)
			poly(n, [c + Vector2(-9, -3) * u, c + Vector2(-9, 3) * u, c + Vector2(-12, 0) * u], col)
		"turret":
			# A turret: a dome with a barrel, and a shot being knocked down.
			n.draw_arc(c + Vector2(-2, 3) * u, 5.0 * u, PI, TAU, 12, col, w)
			n.draw_line(c + Vector2(-8, 3) * u, c + Vector2(4, 3) * u, col, w)
			bolt(n, c + Vector2(-2, 0) * u, c + Vector2(5, -7) * u, col, w)
			n.draw_circle(c + Vector2(8, -9) * u, 1.8 * u, Color.WHITE)
		"twin":
			bolt(n, c + Vector2(-8, -3) * u, c + Vector2(7, -3) * u, col, w)
			bolt(n, c + Vector2(-8, 3) * u, c + Vector2(7, 3) * u, col, w)
		"rapid":
			for k in range(3):
				var x := -6.0 + k * 5.0
				n.draw_polyline(PackedVector2Array([c + Vector2(x, -5) * u, c + Vector2(x + 4, 0) * u, c + Vector2(x, 5) * u]), col, w)
		"crit":
			for k in range(8):
				var d := Vector2.from_angle(k * TAU / 8.0)
				n.draw_line(c + d * 2.0 * u, c + d * (5.0 if k % 2 else 9.0) * u, col, w)
			n.draw_circle(c, 2.4 * u, Color.WHITE)
		"pierce":
			n.draw_arc(c + Vector2(1, 0) * u, 5.0 * u, 0, TAU, 20, Color(col, 0.6), w)
			bolt(n, c + Vector2(-10, 0) * u, c + Vector2(10, 0) * u, col, w)
		"ricochet":
			n.draw_polyline(PackedVector2Array([c + Vector2(-9, 5) * u, c + Vector2(-2, -6) * u, c + Vector2(4, 5) * u, c + Vector2(9, -4) * u]), col, w)
			n.draw_circle(c + Vector2(9, -4) * u, 2.0 * u, col)
		"orbiters":
			n.draw_arc(c, 7.5 * u, 0, TAU, 24, Color(col, 0.45), w * 0.6)
			n.draw_circle(c, 2.5 * u, col)
			n.draw_circle(c + Vector2(7.5, 0) * u, 2.2 * u, Color.WHITE)
			n.draw_circle(c + Vector2(-5.3, -5.3) * u, 2.2 * u, Color.WHITE)
		"wingman":
			for off in [Vector2(-3, -5), Vector2(3, 4)]:
				poly(n, [c + (off + Vector2(6, 0)) * u, c + (off + Vector2(-5, -3.5)) * u, c + (off + Vector2(-3, 0)) * u, c + (off + Vector2(-5, 3.5)) * u], col)
		"seekers":
			n.draw_polyline(PackedVector2Array([c + Vector2(-9, 6) * u, c + Vector2(-3, 5) * u, c + Vector2(2, 1) * u, c + Vector2(6, -5) * u]), Color(col, 0.5), w)
			poly(n, [c + Vector2(9, -8) * u, c + Vector2(3, -6) * u, c + Vector2(7, -2) * u], col)
		"burn":
			poly(n, [c + Vector2(0, -10) * u, c + Vector2(6, 0) * u, c + Vector2(4, 7) * u, c + Vector2(-4, 7) * u, c + Vector2(-6, 0) * u, c + Vector2(-2, -3) * u], col)
			poly(n, [c + Vector2(0, -3) * u, c + Vector2(3, 3) * u, c + Vector2(0, 7) * u, c + Vector2(-3, 3) * u], Color(1, 1, 0.8))
		"freeze":
			for k in range(3):
				var d := Vector2.from_angle(k * PI / 3.0) * 9.0 * u
				n.draw_line(c - d, c + d, col, w)
			n.draw_circle(c, 2.0 * u, Color.WHITE)
		"chain":
			n.draw_polyline(PackedVector2Array([c + Vector2(2, -10) * u, c + Vector2(-4, 0) * u, c + Vector2(2, 0) * u, c + Vector2(-3, 10) * u]), col, w * 1.3)
		"plating":
			var hexa := []
			for k in range(6): hexa.append(c + Vector2.from_angle(k * TAU / 6.0 + PI / 6.0) * 9.0 * u)
			poly(n, hexa, Color(col, 0.35))
			n.draw_line(c + Vector2(-4, 0) * u, c + Vector2(4, 0) * u, Color.WHITE, w)
			n.draw_line(c + Vector2(0, -4) * u, c + Vector2(0, 4) * u, Color.WHITE, w)
		"deflector":
			n.draw_arc(c, 9.0 * u, -PI * 0.5, PI * 0.5, 20, col, w * 1.2)
			n.draw_arc(c, 6.0 * u, -PI * 0.4, PI * 0.4, 16, Color(col, 0.5), w)
			poly(n, [c + Vector2(-8, -2) * u, c + Vector2(-2, 0) * u, c + Vector2(-8, 2) * u], col)
		"repair":
			n.draw_circle(c, 8.0 * u, Color(col, 0.25))
			n.draw_line(c + Vector2(-5, 0) * u, c + Vector2(5, 0) * u, col, w * 1.4)
			n.draw_line(c + Vector2(0, -5) * u, c + Vector2(0, 5) * u, col, w * 1.4)
		"thrusters":
			poly(n, [c + Vector2(8, 0) * u, c + Vector2(0, -5) * u, c + Vector2(0, 5) * u], col)
			for k in range(3): n.draw_line(c + Vector2(-2 - k * 3, -3 + k * 3) * u, c + Vector2(-7 - k * 3, -3 + k * 3) * u, Color(col, 0.6), w)
		"afterburner":
			for k in range(2): n.draw_polyline(PackedVector2Array([c + Vector2(-6 + k * 6, -6) * u, c + Vector2(k * 6, 0) * u, c + Vector2(-6 + k * 6, 6) * u]), col, w * 1.3)
		"magnet":
			n.draw_arc(c + Vector2(0, 1) * u, 6.0 * u, 0.0, PI, 16, col, w * 1.6)
			n.draw_line(c + Vector2(-6, 1) * u, c + Vector2(-6, -7) * u, col, w * 1.6)
			n.draw_line(c + Vector2(6, 1) * u, c + Vector2(6, -7) * u, col, w * 1.6)
			n.draw_line(c + Vector2(-6, -7) * u, c + Vector2(-6, -4) * u, Color(1, 0.4, 0.4), w * 1.6)
			n.draw_line(c + Vector2(6, -7) * u, c + Vector2(6, -4) * u, Color(0.5, 0.7, 1.0), w * 1.6)
		"rockets":
			poly(n, [c + Vector2(9, 0) * u, c + Vector2(4, -3) * u, c + Vector2(-6, -3) * u, c + Vector2(-6, 3) * u, c + Vector2(4, 3) * u], col)
			poly(n, [c + Vector2(-6, -3) * u, c + Vector2(-9, -6) * u, c + Vector2(-8, 0) * u, c + Vector2(-9, 6) * u, c + Vector2(-6, 3) * u], Color(col, 0.6))
		"capacitor":
			n.draw_rect(Rect2(c + Vector2(-8, -5) * u, Vector2(15, 10) * u), Color(col, 0.3))
			n.draw_rect(Rect2(c + Vector2(-8, -5) * u, Vector2(15, 10) * u), col, false, w)
			n.draw_rect(Rect2(c + Vector2(7, -2) * u, Vector2(2, 4) * u), col)
			n.draw_polyline(PackedVector2Array([c + Vector2(1, -4) * u, c + Vector2(-2, 0) * u, c + Vector2(2, 0) * u, c + Vector2(-1, 4) * u]), Color.WHITE, w)
		# (sf157) The ARMORY's other supplies: a shield crest with a plus, a round bomb with its lit
		# fuse, an ice crystal.
		"shieldcell":
			var crest := [c + Vector2(0, -9) * u, c + Vector2(8, -6) * u, c + Vector2(7, 2) * u, c + Vector2(0, 9) * u, c + Vector2(-7, 2) * u, c + Vector2(-8, -6) * u]
			poly(n, crest, Color(col, 0.3))
			crest.append(crest[0])
			n.draw_polyline(PackedVector2Array(crest), col, w)
			n.draw_line(c + Vector2(-3.5, -0.5) * u, c + Vector2(3.5, -0.5) * u, Color.WHITE, w * 1.2)
			n.draw_line(c + Vector2(0, -4) * u, c + Vector2(0, 3) * u, Color.WHITE, w * 1.2)
		"bombbay":
			n.draw_circle(c + Vector2(-1, 2) * u, 6.5 * u, col)
			n.draw_circle(c + Vector2(-3, 0) * u, 2.0 * u, Color(1, 1, 1, 0.55))
			n.draw_rect(Rect2(c + Vector2(1, -6) * u, Vector2(4, 3) * u), Color(col, 0.7))
			n.draw_polyline(PackedVector2Array([c + Vector2(4, -5) * u, c + Vector2(6, -8) * u, c + Vector2(8, -8) * u]), Color(col, 0.7), w)
			n.draw_circle(c + Vector2(8.5, -8.5) * u, 2.0 * u, Color(1, 0.85, 0.4))
		"cryocharge":
			var gem := [c + Vector2(0, -10) * u, c + Vector2(6, -4) * u, c + Vector2(6, 4) * u, c + Vector2(0, 10) * u, c + Vector2(-6, 4) * u, c + Vector2(-6, -4) * u]
			poly(n, gem, Color(col, 0.3))
			gem.append(gem[0])
			n.draw_polyline(PackedVector2Array(gem), col, w)
			n.draw_line(c + Vector2(0, -10) * u, c + Vector2(0, 10) * u, Color(1, 1, 1, 0.7), w * 0.8)
			n.draw_line(c + Vector2(-6, -4) * u, c + Vector2(0, 0) * u, Color(1, 1, 1, 0.5), w * 0.8)
			n.draw_line(c + Vector2(6, -4) * u, c + Vector2(0, 0) * u, Color(1, 1, 1, 0.5), w * 0.8)
		# (sf106) The four fusions, for the recipe on a card (A + B → fusion) and the HUD.
		"tesla":
			n.draw_arc(c, 8.0 * u, 0, TAU, 28, Color(col, 0.55), w)
			for k in range(3):
				var d := Vector2.from_angle(k * TAU / 3.0 - PI * 0.5)
				n.draw_circle(c + d * 8.0 * u, 2.0 * u, Color.WHITE)
			n.draw_polyline(PackedVector2Array([c + Vector2(1.5, -5) * u, c + Vector2(-2, 0.5) * u, c + Vector2(1.5, 0.5) * u, c + Vector2(-1.5, 6) * u]), col, w * 1.2)
		"wildfire":
			n.draw_polyline(PackedVector2Array([c + Vector2(-9, 6) * u, c + Vector2(-4, -2) * u, c + Vector2(0, 4) * u]), Color(col, 0.6), w)
			poly(n, [c + Vector2(4, -9) * u, c + Vector2(9, -1) * u, c + Vector2(7, 6) * u, c + Vector2(1, 6) * u, c + Vector2(-1, -1) * u, c + Vector2(2, -3) * u], col)
			poly(n, [c + Vector2(4, -2) * u, c + Vector2(6, 2) * u, c + Vector2(4, 6) * u, c + Vector2(2, 2) * u], Color(1, 1, 0.8))
		"reflector":
			n.draw_arc(c + Vector2(-2, 0) * u, 8.0 * u, -PI * 0.45, PI * 0.45, 18, col, w * 1.3)
			n.draw_polyline(PackedVector2Array([c + Vector2(-9, -6) * u, c + Vector2(4, 0) * u, c + Vector2(-9, 6) * u]), Color(col, 0.7), w)
			poly(n, [c + Vector2(-9, 6) * u, c + Vector2(-5, 7.5) * u, c + Vector2(-7, 3.5) * u], col)
		"comet":
			for k in range(3): n.draw_line(c + Vector2(-9 + k * 2, -5 + k * 4) * u, c + Vector2(-1, -3 + k * 3) * u, Color(col, 0.35 + 0.2 * k), w)
			n.draw_circle(c + Vector2(3, 0) * u, 5.0 * u, col)
			n.draw_circle(c + Vector2(4, -1) * u, 2.2 * u, Color(1, 1, 0.9))
		_:
			n.draw_circle(c, 6.0 * u, col)

## An XP gem: a small green crystal.
static func gem(n, p: Vector2, age: float, big: bool) -> void:
	var s := (6.0 if big else 4.2) * (1.0 + 0.12 * sin(age * 9.0))
	n.draw_circle(p, s * 1.9, Color(0.4, 1.0, 0.55, 0.16))
	n.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.4), p + Vector2(s, 0), p + Vector2(0, s * 1.4), p + Vector2(-s, 0)]), Color(0.3, 0.95, 0.5))
	n.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.4), p + Vector2(s, 0), p + Vector2(0, -s * 0.2)]), Color(0.8, 1.0, 0.85))

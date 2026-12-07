extends RefCounted
## (sf111) The star map's life (Jim: "align with the monsters and bosses and give some idle
## animation"):
##   draw()    what orbits each globe, its far half behind the globe and its near half in front:
##     khepri   a swarm of hive drones circling (the Warden's brood)
##     thalassa the Drowned Moon, a small sea moon with a puffer's spines, on its orbit
##     prismara a ring of turning mirror shards (the Mirror Swarm round the Orrery's world)
##     ferrum   a harvester station with a claw and blinking lights
##     pyrrha   a phoenix of flame circling it, and embers rising off it
##     boreas   aurora curtains over its pole, and snow drifting by
##   weather() each planet map's ambience over its regions: fireflies and silk motes, bubbles and
##     the Leviathan's shadow passing, crystal glints, steam and warning lights, embers, snowfall.
## Everything is worked out from the clock (no particles kept), a few lines and discs a frame.

## The point at angle `a` on an orbit round `c` (a × b, tipped by `tilt`); in front when sin(a) > 0.
static func orbit(c: Vector2, a: float, ra: float, rb: float, tilt: float) -> Vector2:
	return c + Vector2(cos(a) * ra, sin(a) * rb).rotated(tilt)

static func draw(n: CanvasItem, id: String, c: Vector2, r: float, t: float, front: bool) -> void:
	match id:
		"khepri":
			for i in range(16):
				var a := t * 0.55 + i * 0.21 + sin(i * 2.7) * 0.08
				if (sin(a) > 0.0) != front: continue
				var q := orbit(c, a, r * (1.45 + 0.05 * sin(i * 1.3)), r * 0.42, -0.35) + Vector2(0, sin(t * 6.0 + i) * 2.0)
				var flap := absf(sin(t * 30.0 + i * 1.7))
				var shade := 1.0 if front else 0.55
				n.draw_line(q + Vector2(-2.5, -1.5 * flap - 0.5), q + Vector2(2.5, -1.5 * flap - 0.5), Color(1.0, 0.9, 0.7, 0.5 * shade), 1.0)
				n.draw_circle(q, 1.9, Color(0.25 * shade, 0.15 * shade, 0.05 * shade))
				n.draw_circle(q + Vector2(1.2, 0), 0.9, Color(1.0, 0.75, 0.2, shade))
		"thalassa":
			var a2 := t * 0.3 + 1.0
			if (sin(a2) > 0.0) == front:
				var q2 := orbit(c, a2, r * 1.62, r * 0.42, 0.25)
				var mr := r * 0.2
				for k in range(10):
					var sp := Vector2.from_angle(k * TAU / 10.0 + t * 0.4)
					n.draw_line(q2 + sp * mr * 0.9, q2 + sp * mr * 1.35, Color(0.75, 0.9, 0.95, 0.9), 1.5)
				n.draw_circle(q2, mr, Color(0.2, 0.5, 0.62))
				n.draw_circle(q2 + Vector2(-mr * 0.25, -mr * 0.25), mr * 0.7, Color(0.38, 0.72, 0.8))
				n.draw_circle(q2 + Vector2(-mr * 0.4, -mr * 0.4), mr * 0.25, Color(0.85, 0.97, 1.0, 0.8))
				n.draw_circle(q2 + Vector2(mr * 0.2, -mr * 0.1), mr * 0.14, Color(0.05, 0.1, 0.12))
		"prismara":
			for i in range(30):
				var a3 := t * 0.25 + i * TAU / 30.0
				if (sin(a3) > 0.0) != front: continue
				var q3 := orbit(c, a3, r * 1.6, r * 0.3, -0.22)
				var turn := sin(t * 3.0 + i * 1.9)
				var glint := clampf(turn * 3.0 - 2.0, 0.0, 1.0)
				var w := 2.6 * absf(turn) + 0.6
				var col := Color.from_hsv(fposmod(i * 0.07 + t * 0.05, 1.0), 0.35, 1.0, 0.9 if front else 0.5)
				n.draw_colored_polygon(PackedVector2Array([q3 + Vector2(0, -4.5), q3 + Vector2(w, 0), q3 + Vector2(0, 4.5), q3 + Vector2(-w, 0)]), col)
				if glint > 0.0 and front:
					n.draw_line(q3 + Vector2(-7, 0), q3 + Vector2(7, 0), Color(1, 1, 1, glint), 1.2)
					n.draw_line(q3 + Vector2(0, -7), q3 + Vector2(0, 7), Color(1, 1, 1, glint), 1.2)
		"ferrum":
			var a4 := t * 0.42
			if (sin(a4) > 0.0) == front:
				var q4 := orbit(c, a4, r * 1.55, r * 0.5, 0.18)
				var dim := 1.0 if front else 0.6
				n.draw_rect(Rect2(q4 + Vector2(-16, -2), Vector2(9, 4)), Color(0.3 * dim, 0.45 * dim, 0.7 * dim))
				n.draw_rect(Rect2(q4 + Vector2(7, -2), Vector2(9, 4)), Color(0.3 * dim, 0.45 * dim, 0.7 * dim))
				n.draw_rect(Rect2(q4 + Vector2(-6, -5), Vector2(12, 10)), Color(0.55 * dim, 0.58 * dim, 0.62 * dim))
				n.draw_line(q4 + Vector2(0, 5), q4 + Vector2(-3, 11), Color(0.7 * dim, 0.7 * dim, 0.72 * dim), 1.5)
				n.draw_line(q4 + Vector2(-3, 11), q4 + Vector2(-6, 9), Color(0.95 * dim, 0.75 * dim, 0.1 * dim), 1.5)
				n.draw_line(q4 + Vector2(-3, 11), q4 + Vector2(0, 14), Color(0.95 * dim, 0.75 * dim, 0.1 * dim), 1.5)
				if fposmod(t, 1.2) < 0.25: n.draw_circle(q4 + Vector2(0, -5), 2.0, Color(1.0, 0.25, 0.2))
		"pyrrha":
			var a5 := t * 0.6
			if (sin(a5) > 0.0) == front:
				var q5 := orbit(c, a5, r * 1.42, r * 0.55, -0.3)
				var fwd := Vector2(-sin(a5) * r * 1.42, cos(a5) * r * 0.55).rotated(-0.3).normalized()
				var side := fwd.orthogonal()
				var flap := sin(t * 9.0)
				var k := 1.0 if front else 0.6
				var tail := q5 - fwd * 14.0
				n.draw_colored_polygon(PackedVector2Array([q5 - fwd * 4.0, tail + side * 4.0, tail - fwd * 6.0, tail - side * 4.0]), Color(1.0, 0.45, 0.1, 0.8 * k))
				for sgn in [-1.0, 1.0]:
					n.draw_colored_polygon(PackedVector2Array([q5, q5 - fwd * 6.0 + side * sgn * (11.0 + 3.0 * flap), q5 - fwd * 3.0 + side * sgn * 2.0]), Color(1.0, 0.7, 0.2, 0.9 * k))
				n.draw_circle(q5, 3.0, Color(1.0, 0.95, 0.6, k))
			if front:
				for i in range(12):
					var life := fposmod(t * 0.35 + i * 0.083, 1.0)
					var x := sin(i * 12.9) * r * 0.8
					var e := c + Vector2(x + sin(t * 2.0 + i) * 4.0, -r * 0.55 - life * r * 0.9)
					n.draw_circle(e, 1.6 * (1.0 - life) + 0.5, Color(1.0, 0.6 + 0.3 * (1.0 - life), 0.2, 0.9 * (1.0 - life)))
		"boreas":
			if front:
				for i in range(5):
					var pts := PackedVector2Array()
					var top := PackedVector2Array()
					for s in range(13):
						var u := s / 12.0
						var ang := lerpf(-2.5, -0.65, u)
						var base := c + Vector2.from_angle(ang) * r * (0.92 + 0.04 * i)
						var hgt := (8.0 + 6.0 * sin(t * 1.3 + u * 7.0 + i)) * (1.0 - absf(u - 0.5) * 1.4)
						pts.append(base)
						top.append(base + Vector2.from_angle(ang) * hgt)
					var a6 := 0.25 + 0.15 * sin(t * 0.9 + i * 1.7)
					var col := Color(0.45, 1.0, 0.65, a6) if i % 2 == 0 else Color(0.7, 0.5, 1.0, a6 * 0.8)
					for s in range(12):
						n.draw_colored_polygon(PackedVector2Array([pts[s], pts[s + 1], top[s + 1], top[s]]), col)
			for i in range(14):
				var u2 := fposmod(t * 0.08 + i * 0.071, 1.0)
				var q6 := c + Vector2(lerpf(-1.7, 1.7, u2) * r, sin(i * 4.1) * r * 0.9 + sin(t + i) * 4.0)
				var behind := q6.distance_to(c) < r
				if behind and not front: continue
				if not front: continue
				n.draw_circle(q6, 1.4, Color(1, 1, 1, 0.75))

## A planet map's weather, over its regions (1280×720 map; below the beacons and names).
static func weather(n: CanvasItem, id: String, t: float) -> void:
	match id:
		"khepri":
			for i in range(26):
				var q := Vector2(fposmod(i * 197.3 + t * (8.0 + i % 5 * 3.0), 1320.0) - 20.0, 90.0 + fposmod(i * 91.7, 540.0) + sin(t * 0.9 + i) * 18.0)
				var pulse := 0.5 + 0.5 * sin(t * 2.5 + i * 1.3)
				if i % 3 == 0:
					n.draw_circle(q, 1.6, Color(1.0, 0.98, 0.9, 0.45))                      # silk mote
				else:
					n.draw_circle(q, 6.0, Color(1.0, 0.75, 0.2, 0.12 * pulse))                # firefly
					n.draw_circle(q, 2.0, Color(1.0, 0.85, 0.35, 0.5 + 0.5 * pulse))
		"thalassa":
			for i in range(24):
				var life := fposmod(t * 0.12 + i * 0.137, 1.0)
				var q2 := Vector2(fposmod(i * 263.1, 1280.0) + sin(t * 1.5 + i) * 6.0, 660.0 - life * 600.0)
				n.draw_arc(q2, 2.0 + i % 3, 0, TAU, 10, Color(0.8, 0.95, 1.0, 0.45 * (1.0 - life)), 1.0)
			# The Leviathan's shadow slides under the water now and then.
			var u := fposmod(t / 26.0, 1.0)
			if u < 0.55:
				var head := Vector2(lerpf(-300.0, 1580.0, u / 0.55), 380.0)
				for k in range(16):
					var p := head + Vector2(-k * 24.0, sin(t * 1.2 + k * 0.5) * 30.0)
					var rr := 26.0 * (1.0 - k / 18.0) + 6.0
					n.draw_circle(p, rr, Color(0.0, 0.03, 0.08, 0.16))
		"prismara":
			for i in range(22):
				var q3 := Vector2(fposmod(i * 389.7, 1280.0), 90.0 + fposmod(i * 157.3, 540.0))
				var g := clampf(sin(t * 1.7 + i * 2.3) * 3.0 - 2.0, 0.0, 1.0)
				if g <= 0.0: continue
				var col := Color.from_hsv(fposmod(i * 0.13, 1.0), 0.3, 1.0, g)
				n.draw_line(q3 - Vector2(9, 0) * g, q3 + Vector2(9, 0) * g, col, 1.5)
				n.draw_line(q3 - Vector2(0, 9) * g, q3 + Vector2(0, 9) * g, col, 1.5)
				n.draw_circle(q3, 2.0 * g, Color(1, 1, 1, g))
		"ferrum":
			for v in range(8):
				var base := Vector2(fposmod(v * 331.0 + 90.0, 1240.0) + 20.0, 140.0 + fposmod(v * 233.0, 460.0))
				for k in range(5):
					var life2 := fposmod(t * 0.3 + k * 0.2 + v * 0.11, 1.0)
					n.draw_circle(base + Vector2(sin(t + k) * 6.0 + life2 * 20.0, -life2 * 70.0), 6.0 + life2 * 14.0, Color(0.75, 0.75, 0.78, 0.22 * (1.0 - life2)))
				if fposmod(t + v * 0.37, 1.4) < 0.3: n.draw_circle(base + Vector2(14, 8), 3.0, Color(1.0, 0.3, 0.2, 0.9))
		"pyrrha":
			for i in range(36):
				var life3 := fposmod(t * 0.18 + i * 0.0277, 1.0)
				var q4 := Vector2(fposmod(i * 211.9, 1280.0) + sin(t * 1.3 + i) * 14.0 * life3, 680.0 - life3 * 620.0)
				n.draw_circle(q4, 2.2 * (1.0 - life3) + 0.6, Color(1.0, 0.55 + 0.35 * (1.0 - life3), 0.15, 0.85 * (1.0 - life3)))
		"boreas":
			for i in range(5):
				var y := 96.0 + i * 9.0
				var pts := PackedVector2Array()
				for s in range(33):
					pts.append(Vector2(s * 40.0, y + sin(t * 0.7 + s * 0.35 + i) * 10.0))
				n.draw_polyline(pts, Color(0.45, 1.0, 0.7, 0.12 + 0.05 * sin(t + i)) if i % 2 == 0 else Color(0.7, 0.5, 1.0, 0.1), 14.0)
			for i in range(60):
				var fall := fposmod(t * (0.05 + (i % 4) * 0.012) + i * 0.0167, 1.0)
				var q5 := Vector2(fposmod(i * 157.7 + sin(t * 0.8 + i) * 20.0, 1280.0), 70.0 + fall * 650.0)
				n.draw_circle(q5, 1.6 + (i % 3) * 0.8, Color(1, 1, 1, 0.9))

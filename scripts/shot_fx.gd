extends RefCounted
## (sf85) The player's weapon effects: the plasma bolt, muzzle flashes, impacts, and the marks
## each skill leaves (burning embers, frost, chain arcs, missile trails, shields forming and
## breaking, dash afterimages, hull armour). Everything here is decoration: hit tests, damage and
## timing stay in game.gd. Effects are batched (FlatMesh) or instanced (the bolts' MultiMesh), and
## capped; LOW graphics thins the decorative parts but keeps every cue a player reads.

const Quality = preload("res://scripts/quality.gd")

## --- the plasma bolt -----------------------------------------------------------------------------
## Pointing along +x with its tip at the origin (where the shot is, and what hits): a rounded,
## slightly pointed head, a cyan body and a short tapered tail, a white-hot centre, and a faint glow
## hugging it (it never spreads wider than the bolt's own few pixels, so it reads as no bigger).
## Four looks: 0 plain, 1 overcharged (damage upgrades: fuller, brighter centre, a little wider,
## capped), 2 critical (gold-white), 3 the Needle gun's slim amber dart. LOW leaves out the glow.
const BOLT_LEN := 21.0
const BODY_RIM := Color(0.18, 0.86, 1.0, 0.95)
const BODY_MID := Color(0.62, 1.0, 1.0, 1.0)
const CRIT_RIM := Color(1.0, 0.72, 0.3, 0.95)
const CRIT_MID := Color(1.0, 0.93, 0.62, 1.0)
const NEEDLE_RIM := Color(1.0, 0.55, 0.22, 0.95)
const NEEDLE_MID := Color(1.0, 0.85, 0.6, 1.0)
static var meshes := {}
const Art = preload("res://scripts/ship_art.gd")

## (sf109) The arsenal looks of the hull being drawn (ship_art.gd ARSENAL): bolts, hits, missiles.
## The game sets it as it draws (the loadout preview's copy sets its own before drawing).
static var ars: Dictionary = Art.ARSENAL.standard

## A hull's bolt colours [rim, centre] (by its paint id; the stock cyan for anything unknown).
static func skin_colours(paint: String) -> Array:
	return Art.ARSENAL.get(paint, Art.ARSENAL.standard).bolt

## (sf154) A flat quad along x from x0 to x1, half-height hy, into a mesh's arrays.
static func quad_into(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, x0: float, x1: float, hy: float, col: Color) -> void:
	var i := pts.size()
	pts.append_array(PackedVector2Array([Vector2(x0, -hy), Vector2(x1, -hy), Vector2(x1, hy), Vector2(x0, hy)]))
	for k in range(4): cols.append(col)
	idx.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))

static func bolt_mesh(look: int, low: bool, paint: String = "standard") -> ArrayMesh:
	var key := "%d/%s/%s" % [look, low, paint]
	if meshes.has(key): return meshes[key]
	var look_of: Dictionary = Art.ARSENAL.get(paint, Art.ARSENAL.standard)
	var skin: Array = look_of.bolt
	var shape: Array = look_of.shape
	var radiant: int = int(look_of.radiant)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var half := (4.0 if look == 0 else 4.6) * float(shape[1])
	var core_rx := (4.2 if look == 0 else 6.0) * float(shape[0])
	var core_ry := (1.7 if look == 0 else 2.5) * float(shape[1])
	var length := BOLT_LEN * float(shape[0])
	var rim: Color = CRIT_RIM if look == 2 else skin[0]
	var mid: Color = CRIT_MID if look == 2 else skin[1]
	if look == 3:
		half = 2.4
		core_rx = 5.0
		core_ry = 1.0
		length = 26.0
		rim = NEEDLE_RIM
		mid = NEEDLE_MID
		radiant = 0
	if radiant > 0 and look != 3:
		# (sf154) The radiant streak behind each bolt, part of its mesh (it was two lines drawn by
		# script for every bolt, ~140 a frame): a wide faint one (not on LOW) and a thin bright one.
		var trail := 34.0 * float(shape[0])
		var streak: Color = skin[0]
		if not low: quad_into(pts, cols, idx, -trail, -6.0, 3.0, Color(streak, 0.22))
		quad_into(pts, cols, idx, -trail * 0.7, -6.0, 1.0, Color(Color(streak).lightened(0.4), 0.5))
	if not low and radiant > 0:
		# (sf109) A designed hull's bolts are radiant: a wide soft halo and, brightest, a corona
		# round the head. (sf117, Jim: "i was having some fps drops with the new hulls") Every
		# bolt on screen is blended over the screen once per layer, so the halo is tighter (it was
		# half + 8 wide and 16 px longer, mostly near-clear pixels), the corona smaller (2.8 → 2.1
		# × the half-width) and the halo stands in for the plain glow lozenge (one layer fewer):
		# about 45% fewer blended pixels per bolt, the same look at a glance.
		fan(pts, cols, idx, Vector2(-length * 0.4, 0), outline(half + 5.0, 4.0, length + 9.0), Color(rim, 0.38 + 0.08 * radiant), Color(rim, 0.0))
		if radiant >= 2:
			var ring := PackedVector2Array()
			for k in range(10):
				var t := TAU * k / 10.0
				ring.append(Vector2(-half * 0.9 + cos(t) * half * 2.1, sin(t) * half * 2.1))
			fan(pts, cols, idx, Vector2(-half * 0.9, 0), ring, Color(mid, 0.62), Color(rim, 0.0))
	elif not low:
		# The glow: a soft lozenge just round the bolt.
		fan(pts, cols, idx, Vector2(-8, 0), outline(half + 2.6, 2.5, length + 4.0), Color(rim, 0.22), Color(rim, 0.0))
	# The body: head and tapering tail.
	var body := outline(half, 0.0, length)
	var body_cols := PackedColorArray()
	for k in range(body.size()):
		# (The tail's last points fade out.)
		var tail: float = clampf((-body[k].x - length * 0.55) / (length * 0.45), 0.0, 1.0)
		body_cols.append(Color(rim, rim.a * (1.0 - tail * 0.85)))
	fan_cols(pts, cols, idx, Vector2(-6, 0), body, mid, body_cols)
	# The white-hot centre, nearer the head.
	var core := PackedVector2Array()
	for k in range(8):
		var a := TAU * k / 8.0
		core.append(Vector2(-5.0 + cos(a) * core_rx, sin(a) * core_ry))
	fan(pts, cols, idx, Vector2(-4.5, 0), core, Color.WHITE, Color(1.0, 1.0, 0.95 if look == 2 else 1.0, 0.85))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	meshes[key] = mesh
	return mesh

## The bolt's outline (clockwise from the tip): a rounded head that comes to a slight point, the
## widest part a little behind it, and a tail tapering to `tail` half-width at `length` back.
static func outline(half: float, tail: float, length: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var head := half * 1.5
	# Head: a half-ellipse, pinched a touch at the tip.
	for k in range(5):
		var a := lerpf(-PI * 0.5, PI * 0.5, k / 4.0)
		var x := cos(a) * head
		var y := sin(a) * half * (1.0 - 0.18 * pow(cos(a), 6.0))
		p.append(Vector2(x - head + 0.5, y))
	# Tail: the lower edge back to the tip of the tail, then the upper edge forward.
	var back := PackedVector2Array()
	for k in range(1, 4):
		var f := k / 3.0
		var w := lerpf(half, tail + 0.4, pow(f, 0.8))
		back.append(Vector2(-head + 0.5 - f * (length - head), w))
	for q in back: p.append(q)
	for k in range(back.size() - 1, -1, -1): p.append(Vector2(back[k].x, -back[k].y))
	# (Clockwise, starting at the top of the head.)
	return p

static func fan(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, centre: Vector2, ring: PackedVector2Array, inner: Color, outer: Color) -> void:
	var rc := PackedColorArray()
	for q in ring: rc.append(outer)
	fan_cols(pts, cols, idx, centre, ring, inner, rc)

static func fan_cols(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, centre: Vector2, ring: PackedVector2Array, inner: Color, ring_cols: PackedColorArray) -> void:
	var c := pts.size()
	pts.append(centre)
	cols.append(inner)
	for k in range(ring.size()):
		pts.append(ring[k])
		cols.append(ring_cols[k])
	var n := ring.size()
	for k in range(n):
		idx.append(c)
		idx.append(c + 1 + k)
		idx.append(c + 1 + (k + 1) % n)

## --- muzzle flashes and cannon vents ---------------------------------------------------------------
## A brief flash where a volley leaves the gun: a hot dot, a small cross of light and (HIGH) a soft
## puff. `k` runs 1 → 0 over its life; a secondary gun's (a clone's) is dimmer.
static func muzzle(fx, at: Vector2, k: float, dim: bool, paint: String = "standard") -> void:
	var a := (0.55 if dim else 1.0) * k
	var arsenal: Dictionary = Art.ARSENAL.get(paint, Art.ARSENAL.standard)
	var r := (3.0 + 3.5 * k) * (1.0 + 0.2 * int(arsenal.radiant))
	var skin: Array = arsenal.bolt
	var mid: Color = skin[1]
	if not Quality.low: fx.glow(at, 13.0 * (0.6 + 0.4 * k) * (1.0 + 0.3 * int(arsenal.radiant)), Color(skin[0], 0.32 * a))
	fx.line(at + Vector2(-r * 0.6, 0), at + Vector2(r * 2.2, 0), 2.2, Color(mid, 0.9 * a))
	fx.line(at + Vector2(0, -r), at + Vector2(0, r), 1.6, Color(mid, 0.7 * a))
	fx.disc(at, 2.2 + 1.6 * k, Color(1.0, 1.0, 1.0, a))

## Rapid Fire's cannon vents: two slits beside the gun that glow, flaring with every volley.
## `level` 1–3 brightens them; `pulse` is the last volley's flare (1 → 0).
static func vents(fx, p: Vector2, ship: String, level: int, pulse: float, flame: Color = Color(1.0, 0.62, 0.3), hot: Color = Color(1.0, 0.92, 0.8)) -> void:
	var d: Dictionary = HULLS.get(ship, HULLS.kestrel)
	var x: float = d.vent.x
	var base := 0.25 + 0.15 * level
	var a := clampf(base + 0.55 * pulse, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		var at: Vector2 = p + Vector2(x, d.vent.y * side)
		fx.line(at + Vector2(-4, 0), at + Vector2(4, 0), 2.0, Color(flame.lerp(hot, pulse), a))
		if pulse > 0.2 and not Quality.low: fx.glow(at, 7.0, Color(flame, 0.3 * pulse))

## --- impacts -----------------------------------------------------------------------------------------
## Each lasts IMPACT_LIFE. Kinds:
##   hit    — a cyan splash: a white flash, a ring and short spray back the way the shot came.
##            `power` (damage upgrades, crits) makes it fuller, never more than 1.4× the size.
##   block  — armour that stops the shot: grey-white sparks glancing off and a bright chip, no
##            splash (nothing was hurt).
##   pierce — Piercing Rounds: a short bright streak straight through the target.
##   bounce — Ricochet: a small gold four-point spark where it turned.
##   frost  — Cryo Rounds: an icy six-point burst.
const IMPACT_LIFE := 0.2
static func impact(fx, imp: Dictionary) -> void:
	var t: float = 1.0 - float(imp.life) / IMPACT_LIFE
	var k := 1.0 - t
	var p: Vector2 = imp.p
	var d: Vector2 = imp.dir
	var s: float = 1.0 + 0.4 * clampf(float(imp.get("power", 0.0)), 0.0, 1.0)
	var dim: float = 0.6 if imp.get("dim", false) else 1.0
	match String(imp.kind):
		"hit":
			var gold: bool = imp.get("crit", false)
			var col: Color = Color(1.0, 0.85, 0.45) if gold else ars.hit
			if t < 0.3: fx.disc(p, (4.5 + 3.0 * t) * s, Color(1, 1, 1, (1.0 - t / 0.3) * dim))
			# (A secondary shot's splash is just its flash and two sparks: a stacked build's many
			# small shots never pile up rings.)
			if imp.get("dim", false):
				for j in range(2):
					var a2 := (-d).angle() + (j - 0.5) * 0.9
					var q2 := p + Vector2.from_angle(a2) * (4.0 + 8.0 * t)
					fx.line(q2, q2 + Vector2.from_angle(a2) * 4.0 * k, 1.4, Color(col, 0.7 * k))
				return
			fx.arc(p, (5.0 + 9.0 * t) * s, 0.0, TAU, 8, 1.6, Color(col, 0.75 * k * dim))
			var rays := 3 if Quality.low else 4
			for j in range(rays):
				var a := (-d).angle() + (j - (rays - 1) * 0.5) * 0.55
				var q := p + Vector2.from_angle(a) * (4.0 + 10.0 * t) * s
				fx.line(q, q + Vector2.from_angle(a) * 5.0 * k * s, 1.6, Color(col, 0.9 * k * dim))
		"block":
			# Glancing sparks back off the armour, and a white chip where it struck.
			if t < 0.35: fx.disc(p, 3.0, Color(1, 1, 1, 1.0 - t / 0.35))
			for j in range(3):
				var a := (-d).angle() + (j - 1) * 0.8 + 0.3
				var q := p + Vector2.from_angle(a) * (3.0 + 14.0 * t)
				fx.line(q, q + Vector2.from_angle(a) * 6.0 * k, 1.5, Color(0.85, 0.88, 0.92, k))
			fx.arc(p, 6.0, (-d).angle() - 0.9, (-d).angle() + 0.9, 5, 1.6, Color(0.95, 0.95, 1.0, 0.8 * k))
		"pierce":
			var a0 := p - d * 16.0
			var b0 := p + d * (20.0 + 18.0 * t)
			fx.line(a0, b0, 3.0 * k + 0.8, Color(0.55, 0.95, 1.0, 0.5 * k))
			fx.line(a0 + d * 6.0, b0, 1.2, Color(1, 1, 1, 0.9 * k))
		"bounce":
			for j in range(4):
				var a := j * PI * 0.5 + 0.4
				fx.line(p, p + Vector2.from_angle(a) * (4.0 + 7.0 * t), 1.6, Color(1.0, 0.9, 0.55, k))
			fx.disc(p, 2.0, Color(1, 1, 0.9, k))
		"blast":
			# A missile's burst: an orange flash, a ring and a ring of short rays.
			# (sf109: in the hull's missile colours.)
			var mf: Color = ars.missile.flame
			var mh: Color = ars.missile.hot
			if t < 0.35: fx.disc(p, 9.0 + 5.0 * t, Color(mh, 1.0 - t / 0.35))
			fx.arc(p, 8.0 + 18.0 * t, 0.0, TAU, 14, 2.4, Color(mf, 0.85 * k))
			var spokes := 4 if Quality.low else 6
			for j in range(spokes):
				var a := j * TAU / spokes + 0.3
				var q := p + Vector2.from_angle(a) * (8.0 + 16.0 * t)
				fx.line(q, q + Vector2.from_angle(a) * 7.0 * k, 2.0, Color(mf.lerp(mh, 0.4), k))
		"frost":
			for j in range(6):
				var a := j * TAU / 6.0
				var q := p + Vector2.from_angle(a) * (3.0 + 9.0 * t)
				fx.line(p + Vector2.from_angle(a) * 2.0, q, 1.4, Color(0.8, 0.95, 1.0, 0.85 * k))
			fx.disc(p, 2.5 * k + 1.0, Color(0.9, 0.98, 1.0, k))

## --- skill marks on monsters --------------------------------------------------------------------------
## Incendiary: embers rising off a burning monster (one per stack, up to three; one on LOW).
static func embers(fx, at: Vector2, r: float, stacks: int, age: float, fire: Color = Color(1.0, 0.55, 0.15), hot: Color = Color(1.0, 0.92, 0.6)) -> void:
	var n := 1 if Quality.low else clampi(stacks, 1, 3)
	for k in range(n):
		var ph := fposmod(age * 1.4 + k * 0.37, 1.0)
		var q := at + Vector2(sin(age * 3.1 + k * 2.3) * r * 0.45, r * 0.3 - ph * (r + 18.0))
		var a := (1.0 - ph) * 0.95
		# (sf98) Specks: hexagons, not discs.
		fx.dot(q, 2.6 * (1.0 - ph * 0.5), Color(fire, a))
		fx.dot(q, 1.2, Color(hot, a))

## Cryo Rounds: frost on a chilled monster (crystal flecks clinging to it; fewer on LOW), fading
## out with the chill (`k` 1 → 0).
static func frost(fx, at: Vector2, r: float, k: float, seed: float) -> void:
	var n := 2 if Quality.low else 4
	for j in range(n):
		var a := seed + j * 1.9
		var q := at + Vector2(cos(a), sin(a)) * r * 0.55
		var s := 3.0 + 1.5 * sin(a * 3.0)
		var c := Color(0.85, 0.96, 1.0, 0.85 * k)
		fx.poly(PackedVector2Array([q + Vector2(0, -s * 1.4), q + Vector2(s * 0.7, 0), q + Vector2(0, s * 1.4), q + Vector2(-s * 0.7, 0)]), c)
		fx.line(q + Vector2(-s, -s * 0.5), q + Vector2(s, s * 0.5), 1.0, Color(1, 1, 1, 0.7 * k))

## --- chain lightning ---------------------------------------------------------------------------------
## A jagged bolt from one monster it struck to the next, with a small fork or two off it (fewer on
## LOW) and a spark at the far end. `fade` 1 → 0.
static func arc_bolt(fx, a: Vector2, b: Vector2, seed: float, clock: float, fade: float, glow: Color = Color(0.6, 0.75, 1.0), core: Color = Color(0.95, 0.97, 1.0), crowded: bool = false) -> void:
	var pts := PackedVector2Array([a])
	var n := (b - a).orthogonal().normalized()
	var segs := 6
	for k in range(1, segs):
		pts.append(a.lerp(b, float(k) / segs) + n * sin(k * 2.7 + seed + clock * 40.0) * 11.0)
	pts.append(b)
	fx.polyline(pts, 6.0, Color(glow, 0.35 * fade))
	fx.polyline(pts, 2.2, Color(core, fade))
	# The two continuous strokes connect every target. Omit their decorative
	# side branches only while many player lightning links overlap.
	var forks := 0 if crowded else (1 if Quality.low else 2)
	for f in range(forks):
		var at: Vector2 = pts[2 + f * 2]
		var dir := (b - a).normalized().rotated((0.8 if f == 0 else -0.9) + sin(seed + f) * 0.3)
		var mid := at + dir * 10.0 + n * sin(seed * 3.0 + f + clock * 30.0) * 4.0
		fx.polyline(PackedVector2Array([at, mid, at + dir * 20.0]), 1.2, Color(core.lerp(glow, 0.3), 0.8 * fade))
	fx.disc(b, 3.5 * fade + 1.0, Color(core, fade))

## --- missiles ------------------------------------------------------------------------------------------
## The trail behind a rocket: its last positions as a tapering warm ribbon.
static func trail(fx, points: PackedVector2Array, width: float) -> void:
	var n := points.size()
	if n < 2: return
	var half := PackedFloat32Array()
	var cols := PackedColorArray()
	for k in range(n):
		var f := float(k) / (n - 1)
		half.append(width * (0.25 + 0.75 * f))
		cols.append(Color((ars.missile.flame as Color).lerp(ars.missile.hot, f * 0.6), 0.5 * f))
	fx.ribbon(points, half, cols)

## The exhaust's bright core behind a rocket (`scale` 1 for missiles, smaller for the Seeker Pod's).
static func exhaust(fx, p: Vector2, v: Vector2, scale: float, age: float) -> void:
	var d := v.normalized()
	var at := p - d * (20.0 * scale)
	if not Quality.low: fx.glow(at, 14.0 * scale, Color(ars.missile.flame, 0.45))
	fx.disc(at, (3.2 + 0.8 * sin(age * 40.0)) * scale, Color(ars.missile.hot, 0.95))

## --- shields --------------------------------------------------------------------------------------------
## Forming (k 0 → 1): arcs of the ring sweep in from further out and close up, brightening.
static func shield_form(fx, c: Vector2, r: float, col: Color, k: float) -> void:
	var e := k * k * (3.0 - 2.0 * k)
	var radius := lerpf(r * 1.7, r, e)
	for j in range(6):
		var a0 := j * TAU / 6.0 + (1.0 - e) * 1.2
		fx.arc(c, radius, a0, a0 + lerpf(0.35, TAU / 6.0, e), 6, 2.5, Color(col, 0.25 + 0.7 * e))
	if k > 0.85: fx.arc(c, r, 0.0, TAU, 32, 4.0 * (1.0 - k) / 0.15 + 1.0, Color(1, 1, 1, (k - 0.85) / 0.15 * 0.8))

## Breaking (k 0 → 1): the ring cracks into shards that fly off and fade.
static func shield_break(fx, c: Vector2, r: float, col: Color, k: float) -> void:
	var a := 1.0 - k
	for j in range(8):
		var mid := j * TAU / 8.0 + 0.2
		var out := Vector2.from_angle(mid) * (r + 30.0 * k)
		var span := 0.32
		fx.arc(c + out - Vector2.from_angle(mid) * r, r, mid - span, mid + span, 3, 2.4, Color(col, 0.9 * a))
	# Cracks across the ring for the first moment.
	if k < 0.4:
		for j in range(4):
			var a0 := j * TAU / 4.0 + 0.5
			var q := c + Vector2.from_angle(a0) * r
			fx.polyline(PackedVector2Array([q, q + Vector2.from_angle(a0 + 2.6) * 9.0, q + Vector2.from_angle(a0 + 2.2) * 16.0]), 1.4, Color(1, 1, 1, 1.0 - k / 0.4))

## --- hull equipment ---------------------------------------------------------------------------------
## Where the ship's fuselage runs (1× pixels from its centre): x from back to front, its top and
## bottom edges, and where the cannon vents sit.
const HULLS := {
	"kestrel": {"x0": -36.0, "x1": 22.0, "top": -9.0, "bottom": 8.0, "vent": Vector2(24, 6), "nose": 30.0},
}
## (sf100) The hulls' plates, stripes and canards are drawn in the Kestrel's parts atlas now
## (ship_art.gd); hull_gear() is gone.

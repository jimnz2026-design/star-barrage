extends RefCounted
## (sf107, Jim: "add other companions, some are cute, some are scary") Four more looks for the
## Wingman skill's slot, raymarched offline (scratchpad cos/comp.py; sf110's six: cos/comp2.py):
##   Puffling   (cute)  a round puff of pink star-fluff, big shiny eyes, a star on an antenna;
##                      little wings flutter, and now and then it blinks.
##   Moon kit   (cute)  a tiny silver moon fox with a crescent on its brow and a glowing tail.
##   Watcher    (scary) a bloodshot eyeball trailing raw nerves; its iris follows the nearest
##                      monster, and it never blinks.
##   Skull wisp (scary) a grinning skull in green ghost-fire; its eye lights flare and its jaw
##                      drops just before each bolt.
## (sf110, Jim: "create additional batches of hulls and companions") Six more:
##   Bun-bot (cute) a round robot bunny with LED eyes on a little thruster; carrot bolts.
##   Twinkle (cute) a plump smiling star that rocks as it flies, sparkles circling; star bolts.
##   Jellybell (cute) a tiny pink jellyfish whose bell pulses, tentacles drifting; bubble rings.
##   The Maw (scary) floating jaws and fangs, three small eyes; its throat glows and its jaw
##                   drops before it spits a fang.
##   Widow (scary) a black spider drone, red hourglass, eight scuttling legs; venom drops.
##   Lantern reaper (scary) a faceless hooded thing with a swinging lantern; its eyes narrow
##                   before each wisp of light.
## assets/companions.png: 48×48 cells, a row each, frame 0 and frame 1 (a blink / the open jaw);
## assets/companions-big.png: the same at 160×160 for the loadout. They fly and fire exactly as the
## Wingman does: looks only. The live parts are a few lines and discs: no particles, no lights.
const SHEET := preload("res://assets/companions.png")
const MantaArt = preload("res://scripts/manta_art.gd")
const Art = preload("res://scripts/ship_art.gd")
const BIG := preload("res://assets/companions-big.png")
## (sf110) Rows 4-9: the second batch (scratchpad cos/comp2.py).
const ROWS := ["puffling", "mooncat", "watcher", "skullwisp", "bunbot", "twinkle", "jellybell", "maw", "widow", "lantern"]
const CELL := 48.0
const BIG_CELL := 160.0
## Each companion's bolt and glow colour.
const COLOURS := {"puffling": Color(1.0, 0.55, 0.8), "mooncat": Color(0.62, 0.92, 1.0), "watcher": Color(1.0, 0.3, 0.25), "skullwisp": Color(0.45, 1.0, 0.45),
	"bunbot": Color(1.0, 0.6, 0.2), "twinkle": Color(1.0, 0.88, 0.35), "jellybell": Color(1.0, 0.62, 0.9), "maw": Color(1.0, 0.45, 0.2), "widow": Color(1.0, 0.22, 0.2), "lantern": Color(0.6, 1.0, 0.92)}
## How long before a bolt the tells run (s): the wisp's jaw and eye lights, the others' glow.
const TELL_LEAD := 0.14

static func has(id: String) -> bool:
	return ROWS.has(id)

## Draws companion `id` centred on `p`. `tell` 0..1 runs up to each bolt; `look` is where the
## Watcher's iris turns (a direction). `k` scales it; `big` draws the menu picture.
static func draw(n: CanvasItem, id: String, p: Vector2, age: float, tell: float = 0.0, look: Vector2 = Vector2.RIGHT, k: float = 1.0, big: bool = false, tint: Color = Color.WHITE) -> void:
	var r := ROWS.find(id)
	if r < 0: return
	var bob := Vector2(sin(age * 1.9) * 1.2, sin(age * 2.6) * 1.8) * k
	var c := p + bob
	var col: Color = COLOURS[id]
	var frame := 0
	match id:
		"puffling", "mooncat", "bunbot", "twinkle", "jellybell":
			if fposmod(age + r * 0.7, 3.3) < 0.13: frame = 1
		"skullwisp", "maw", "widow", "lantern":
			if tell > 0.35: frame = 1
	# Behind the sprite.
	match id:
		"puffling":
			var flap := sin(age * 16.0) * 0.5
			for side in [-1.0, 1.0]:
				var root := c + Vector2(side * 11.0, -1.0) * k
				var wing := PackedVector2Array()
				for i in range(10):
					var a := TAU * i / 10.0
					var v := Vector2(cos(a) * 6.0, sin(a) * 3.2).rotated(side * (-0.5 - flap))
					wing.append(root + (v + Vector2(side * 5.0, -3.0)) * k)
				n.draw_colored_polygon(wing, Color(1.0, 0.92, 0.98, 0.65 * tint.a))
		"mooncat":
			var tip := c + Vector2(-16.5, -4.0) * k
			n.draw_circle(tip, (7.0 + 1.2 * sin(age * 2.2)) * k, Color(0.62, 0.95, 1.0, (0.16 + 0.25 * tell) * tint.a))
		"watcher":
			# Raw nerves trailing from its root, swaying. (sf117) As two batched sets of segments,
			# not six antialiased polylines: each of those was its own draw call.
			var segs := PackedVector2Array()
			for i in range(3):
				var base := c + Vector2(-14.0, -3.0 + i * 3.5) * k
				var last := base
				for s in range(1, 7):
					var t := s / 6.0
					var q := base + Vector2(-t * 15.0, sin(age * 3.0 + i * 1.7 + t * 4.0) * 3.0 * t + (i - 1) * t * 5.0) * k
					segs.append(last)
					segs.append(q)
					last = q
			n.draw_multiline(segs, Color(0.45, 0.06, 0.1, tint.a), maxf(1.0, 2.0 * k))
			n.draw_multiline(segs, Color(0.85, 0.3, 0.32, 0.6 * tint.a), maxf(1.0, 0.9 * k))
		"skullwisp":
			# Ghost-fire licking up and back off the cranium.
			for i in range(4):
				var ph := age * 5.0 + i * 1.9
				var base := c + Vector2(-6.0 + i * 3.5, -10.0) * k
				var h := (9.0 + 4.0 * sin(ph) + i % 2 * 3.0) * k
				var lean := Vector2(-6.0 - 2.0 * sin(ph * 0.7), 0) * k
				n.draw_colored_polygon(PackedVector2Array([base + Vector2(-4, 2) * k, base + lean + Vector2(0, -h), base + Vector2(4, 2) * k]), Color(0.3, 1.0, 0.45, (0.3 + 0.15 * tell) * tint.a))
				n.draw_colored_polygon(PackedVector2Array([base + Vector2(-2, 2) * k, base + lean * 0.7 + Vector2(0, -h * 0.65), base + Vector2(2, 2) * k]), Color(0.75, 1.0, 0.75, 0.45 * tint.a))
		"bunbot":
			# A little thruster under its feet.
			var jet := c + Vector2(1.0, 16.0) * k
			var fl := (6.0 + 2.0 * sin(age * 30.0)) * k
			n.draw_colored_polygon(PackedVector2Array([jet + Vector2(-3, 0) * k, jet + Vector2(0, fl / k) * k, jet + Vector2(3, 0) * k]), Color(0.5, 1.0, 0.9, 0.8 * tint.a))
			n.draw_colored_polygon(PackedVector2Array([jet + Vector2(-1.5, 0) * k, jet + Vector2(0, fl / k * 0.55) * k, jet + Vector2(1.5, 0) * k]), Color(1, 1, 1, 0.9 * tint.a))
		"twinkle":
			n.draw_circle(c, 15.0 * k, Color(1.0, 0.9, 0.4, (0.1 + 0.2 * tell) * tint.a))
		"jellybell":
			# Tentacles drifting back and down from the bell's rim (sf117: one batched draw).
			var segs := PackedVector2Array()
			for i in range(5):
				var base := c + Vector2(-8.0 + i * 4.0, 5.0) * k
				var last := base
				for st in range(1, 7):
					var t := st / 6.0
					var q := base + Vector2(-t * 9.0 + sin(age * 2.6 + i * 1.3 + t * 3.0) * 2.5 * t, t * 13.0) * k
					segs.append(last)
					segs.append(q)
					last = q
			n.draw_multiline(segs, Color(1.0, 0.7, 0.92, 0.75 * tint.a), maxf(1.0, 1.6 * k))
		"widow":
			# Eight thin legs, scuttling in the air (the far ones darker). (sf117) One batched
			# draw per side, not eight antialiased polylines.
			for side in [0, 1]:
				var segs := PackedVector2Array()
				for i in range(4):
					var root := c + Vector2(2.0 - i * 2.5, 2.0) * k
					var ph: float = age * 9.0 + i * 1.6 + side * 0.8
					var knee := root + Vector2(4.0 - i * 4.0 + sin(ph) * 1.5, -6.0 + side * 2.0) * k
					var foot := root + Vector2(7.0 - i * 6.5 + sin(ph) * 3.0, 9.0 + cos(ph) * 1.5) * k
					segs.append_array(PackedVector2Array([root, knee, knee, foot]))
				n.draw_multiline(segs, Color(0.05, 0.05, 0.07, tint.a) if side == 0 else Color(0.18, 0.18, 0.22, tint.a), maxf(1.0, 1.5 * k))
	# The sprite.
	var tex: Texture2D = BIG if big else SHEET
	var cell := BIG_CELL if big else CELL
	var size := Vector2(CELL, CELL) * k
	var at := c - size * 0.5
	if not big and is_equal_approx(k, 1.0): at = at.round()
	if id == "twinkle":
		# (sf110) The star rocks gently as it flies.
		n.draw_set_transform(c, sin(age * 1.7) * 0.18, Vector2.ONE)
		n.draw_texture_rect_region(tex, Rect2(-size * 0.5, size), Rect2(Vector2(frame * cell, r * cell), Vector2(cell, cell)), tint)
		n.draw_set_transform(Vector2.ZERO)
	elif id == "jellybell":
		# (sf110) The bell pulses as it swims.
		var pulse := sin(age * 4.0) * 0.06
		var sz := size * Vector2(1.0 + pulse, 1.0 - pulse)
		n.draw_texture_rect_region(tex, Rect2(c - sz * 0.5, sz), Rect2(Vector2(frame * cell, r * cell), Vector2(cell, cell)), tint)
	else:
		n.draw_texture_rect_region(tex, Rect2(at, size), Rect2(Vector2(frame * cell, r * cell), Vector2(cell, cell)), tint)
	# In front of it.
	match id:
		"watcher":
			var d := look.normalized() if look.length() > 0.01 else Vector2.RIGHT
			var eye := c + Vector2(2.0, 0.0) * k
			var iris := eye + Vector2(4.0 + d.x * 3.0, d.y * 4.5) * k
			n.draw_circle(iris, 5.4 * k, Color(0.55, 0.08, 0.06, tint.a))
			n.draw_circle(iris, 4.4 * k, Color(0.95, 0.62, 0.12, tint.a))
			n.draw_circle(iris, 3.0 * k, Color(0.85, 0.25, 0.08, tint.a))
			var slit := PackedVector2Array()
			for i in range(10):
				var a := TAU * i / 10.0
				slit.append(iris + Vector2(cos(a) * (1.0 + 0.6 * tell), sin(a) * 3.6) * k)
			n.draw_colored_polygon(slit, Color(0.04, 0.0, 0.02, tint.a))
			n.draw_circle(iris + Vector2(-1.4, -1.6) * k, 1.0 * k, Color(1, 1, 1, 0.8 * tint.a))
		"twinkle":
			# Three sparkles circling it.
			for i in range(3):
				var a := age * 1.6 + i * TAU / 3.0
				var q := c + Vector2(cos(a) * 18.0, sin(a) * 9.0) * k
				var sp := (1.6 + 1.2 * sin(age * 6.0 + i)) * k
				n.draw_line(q - Vector2(sp, 0), q + Vector2(sp, 0), Color(1, 1, 0.85, 0.9 * tint.a), maxf(1.0, 0.8 * k))
				n.draw_line(q - Vector2(0, sp), q + Vector2(0, sp), Color(1, 1, 0.85, 0.9 * tint.a), maxf(1.0, 0.8 * k))
		"maw":
			# Its throat glows before it spits.
			n.draw_circle(c + Vector2(-3.0, 1.0 + 3.5 * tell * 0.5) * k, (4.0 + 3.0 * tell) * k, Color(1.0, 0.5, 0.15, (0.25 + 0.45 * tell) * tint.a))
		"lantern":
			# Its lantern swings from its hand on a short chain, glowing.
			var hand := c + Vector2(12.5, 3.5) * k
			var lamp := hand + Vector2(sin(age * 2.2) * 3.0, 7.0) * k
			n.draw_line(hand, lamp, Color(0.5, 0.5, 0.55, tint.a), maxf(1.0, 0.8 * k))
			n.draw_circle(lamp + Vector2(0, 3.0) * k, (8.0 + 1.5 * sin(age * 7.0) + 4.0 * tell) * k, Color(0.5, 1.0, 0.9, 0.18 * tint.a))
			n.draw_rect(Rect2(lamp + Vector2(-2.5, 0.5) * k, Vector2(5.0, 6.0) * k), Color(0.15, 0.17, 0.2, tint.a))
			n.draw_rect(Rect2(lamp + Vector2(-1.6, 1.4) * k, Vector2(3.2, 4.2) * k), Color(0.7, 1.0, 0.95, (0.8 + 0.2 * tell) * tint.a))
		"skullwisp":
			for e in [Vector2(4.0, -0.5), Vector2(10.6, -0.5)]:
				var ep: Vector2 = c + e * k
				n.draw_circle(ep, (2.6 + 2.0 * tell) * k, Color(0.3, 1.0, 0.4, (0.35 + 0.4 * tell) * tint.a))
				n.draw_circle(ep, 1.2 * k, Color(0.85, 1.0, 0.85, tint.a))

## Any companion for the menus, `k` times its flight size: these four, the manta, or the Wingman
## (a small copy of the Kestrel in `gear`).
static func draw_any(n: CanvasItem, id: String, c: Vector2, k: float, age: float, gear: Dictionary, markings: int = 0) -> void:
	if has(id):
		draw(n, id, c, age, 0.0, Vector2.RIGHT, k, k > 1.5)
	elif id == "manta":
		n.draw_set_transform(c, 0.0, Vector2(k, k))
		MantaArt.draw(n, Vector2.ZERO, age, markings, false, 0.0)
		n.draw_set_transform(Vector2.ZERO)
	else:
		n.draw_set_transform(c, 0.0, Vector2(k, k) * 0.55)
		Art.player_ship(n, Vector2.ZERO, 26.0, {}, Color(0.75, 1.0, 1.0), age, "kestrel", false, gear)
		n.draw_set_transform(Vector2.ZERO)

## A companion's bolt (looks only: it is a Wingman shot): a short streak in its colour.
static func bolt(fx, p: Vector2, v: Vector2, id: String, dim: bool) -> void:
	var d := v.normalized()
	var a := 0.75 if dim else 1.0
	var col: Color = COLOURS.get(id, Color(0.6, 1.0, 1.0))
	match id:
		"puffling":
			# A little heart.
			fx.disc(p + Vector2(-2.2, -1.6), 2.6, Color(col, a))
			fx.disc(p + Vector2(2.2, -1.6), 2.6, Color(col, a))
			fx.poly(PackedVector2Array([p + Vector2(-4.6, -0.6), p + Vector2(4.6, -0.6), p + Vector2(0, 4.8)]), Color(col, a))
			fx.line(p - d * 12.0, p - d * 4.0, 2.0, Color(col, 0.35 * a))
		"mooncat":
			# A tiny four-point star.
			fx.line(p - d * 14.0, p, 3.0, Color(col, 0.3 * a))
			fx.line(p + Vector2(-5, 0), p + Vector2(5, 0), 2.0, Color(1, 1, 1, a))
			fx.line(p + Vector2(0, -5), p + Vector2(0, 5), 2.0, Color(1, 1, 1, a))
			fx.disc(p, 2.5, Color(col, a))
		"watcher":
			fx.line(p - d * 18.0, p, 4.0, Color(col, 0.4 * a))
			fx.line(p - d * 12.0, p + d * 2.0, 1.8, Color(1.0, 0.85, 0.75, a))
		"bunbot":
			# A carrot, green leaves trailing.
			fx.poly(PackedVector2Array([p + d * 6.0, p - d * 4.0 + d.orthogonal() * 2.6, p - d * 4.0 - d.orthogonal() * 2.6]), Color(col, a))
			fx.line(p - d * 4.0, p - d * 8.0 + d.orthogonal() * 2.0, 1.4, Color(0.4, 0.9, 0.3, a))
			fx.line(p - d * 4.0, p - d * 8.0 - d.orthogonal() * 2.0, 1.4, Color(0.4, 0.9, 0.3, a))
		"twinkle":
			# A little five-point star.
			var star := PackedVector2Array()
			for i in range(10):
				var ang := -PI * 0.5 + i * PI / 5.0
				star.append(p + Vector2.from_angle(ang) * (4.6 if i % 2 == 0 else 2.0))
			fx.line(p - d * 12.0, p, 2.5, Color(col, 0.35 * a))
			fx.poly(star, Color(col, a))
		"jellybell":
			# A bubble ring.
			fx.arc(p, 4.0, 0.0, TAU, 10, 1.6, Color(col, a))
			fx.disc(p + Vector2(-1.4, -1.4), 1.0, Color(1, 1, 1, a))
		"maw":
			# A spat fang.
			fx.line(p - d * 14.0, p - d * 3.0, 3.0, Color(col, 0.4 * a))
			fx.poly(PackedVector2Array([p + d * 5.0, p - d * 3.0 + d.orthogonal() * 2.2, p - d * 3.0 - d.orthogonal() * 2.2]), Color(1.0, 0.97, 0.88, a))
		"widow":
			# A drop of venom.
			fx.line(p - d * 14.0, p, 2.6, Color(0.4, 0.05, 0.05, 0.5 * a))
			fx.disc(p, 3.0, Color(col, a))
			fx.disc(p + Vector2(-0.8, -0.8), 1.0, Color(1, 0.8, 0.8, a))
		"lantern":
			# A wisp of the lantern's light.
			fx.line(p - d * 16.0, p, 4.0, Color(col, 0.3 * a))
			fx.disc(p, 3.6, Color(col, 0.6 * a))
			fx.disc(p, 1.8, Color(1, 1, 1, a))
		_:
			fx.disc(p, 6.0, Color(col, 0.3 * a))
			fx.line(p - d * 14.0, p, 4.0, Color(col, 0.45 * a))
			fx.disc(p, 2.6, Color(0.88, 1.0, 0.88, a))

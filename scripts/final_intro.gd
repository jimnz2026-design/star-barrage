extends RefCounted
## (sf102) Sector 5's final-boss entrance, made a moment of its own (Jim: "make boss entrance on
## sector 5 more dramatic and a little longer"); since sf103 every Boss Tower floor's boss too
## ("include it in boss tower"), its card reading BOSS TOWER · FLOOR n. Looks and pacing only: the boss, its health,
## attacks, hitboxes and first super are untouched, and its attacks still start from its arrival.
##
##   0 s        BUILD-UP: letterbox bars slide in, the world dims (the ship stays lit), the scenery
##              slows, and the boss's final-form colour pulses at the right edge like a heartbeat;
##              a low rumble.
##   LEAD s     The boss comes in and makes its own entrance, lit against the dimmed world, its
##              name card rising in the lower bar and its health bar filling in the top bar.
##              (Its entrance plays as always for RUSH_AFTER s, then RUSH× until it is in place.)
##   arrival    A shockwave rings out from it, the world lights up again, the bars slide away and
##              the fight is on. The name card lingers for CARD_AFTER s, then fades.
## Every final boss is fighting about 3–4.5 s after the sector starts (sf99: 1.5–2.7 s).
## No screen shake or full-screen flash: a dim layer, two bars, a ring, a soft glow and text.
const LEAD := 1.4
const RUSH_AFTER := 1.6
const RUSH := 1.8
## Bars: how tall, how fast they slide; the dim's depth; how long the card stays after arrival.
const BAR := 46.0
const BAR_IN := 0.45
const BAR_OUT := 0.5
const DIM := 0.55
const CARD_AFTER := 1.3
const RING_LIFE := 0.7
## The scenery's speed during the build-up (it settles as the boss draws near).
const SCROLL := 0.3
## The playfield between the HUD's bars.
const TOP := 79.0
const BOTTOM := 663.0
const Entity = preload("res://scripts/entity.gd")
const SPECIES := ["warden", "bloat", "orrery", "harvester", "chrysalis", "mirror", "golem", "snowman", "leviathan", "phoenix", "colossus", "mammoth", "mantis", "crab", "cantor", "kilnray", "strix", "djinn"]

## How far in the entrance is (seconds since the sector began), and seconds since the boss arrived
## (-1 until then), from the game.
static func colour(game) -> Color:
	var i: int = clampi(game.world - 1, 0, Entity.FINAL_COLORS.size() - 1)
	if game.world == 5: return Color(0.62, 1.0, 0.55)
	return Entity.FINAL_COLORS[i]

## 0..1: the bars and the dim (in over BAR_IN, out over BAR_OUT after arrival).
static func amount(t: float, arrived: float) -> float:
	var a := clampf(t / BAR_IN, 0.0, 1.0)
	if arrived >= 0.0: a *= 1.0 - clampf(arrived / BAR_OUT, 0.0, 1.0)
	return ease(a, -1.6)

static func active(t: float, arrived: float) -> bool:
	return t >= 0.0 and (arrived < 0.0 or arrived < CARD_AFTER + 0.6 or arrived < RING_LIFE)

## The scenery's speed factor.
static func scroll(t: float, arrived: float) -> float:
	return lerpf(1.0, SCROLL, amount(t, arrived))

## The boss's health bar while it comes in: filling from empty to full.
static func bar_fill(t: float, arrived: float) -> float:
	if arrived >= 0.0: return 1.0
	return clampf((t - LEAD) / 2.2, 0.0, 1.0)

## The dim over the world (drawn under the monsters, the boss and the ship, so they stay lit), and
## a soft glow in the boss's colour behind it as it comes in: a spotlight.
static func draw_dim(n: CanvasItem, game, t: float, arrived: float, low: bool) -> void:
	var a := amount(t, arrived)
	if a <= 0.01: return
	n.draw_rect(Rect2(0, TOP, 1280, BOTTOM - TOP), Color(0.0, 0.01, 0.03, a * DIM))
	if low or not is_instance_valid(game.boss): return
	var c: Vector2 = game.boss.eye_position() if game.boss.has_method("eye_position") else game.boss.position
	var col := colour(game)
	for k in range(4):
		n.draw_circle(c, 120.0 + k * 70.0, Color(col, 0.05 * a))

## Over the monsters, under the HUD: the bars, the heartbeat glow, the shockwave and the name card.
static func draw_overlay(n: CanvasItem, game, t: float, arrived: float, font: Font, low: bool) -> void:
	var a := amount(t, arrived)
	var col := colour(game)
	# The heartbeat at the right edge before the boss shows: two beats a second, fading as it enters.
	if arrived < 0.0:
		var beat: float = pow(maxf(0.0, sin(t * TAU * 1.1)), 6.0)
		var near := 1.0 - clampf((t - LEAD) / 1.2, 0.0, 1.0)
		var g := (0.25 + 0.55 * beat) * near * a
		if g > 0.01:
			for k in range(6):
				var w := 26.0 + k * 22.0
				n.draw_rect(Rect2(1280 - w, TOP, w, BOTTOM - TOP), Color(col, g * (0.16 - k * 0.022)))
	# Letterbox bars, each with a thin line in the boss's colour on its inner edge.
	if a > 0.01:
		var h := BAR * a
		n.draw_rect(Rect2(0, TOP, 1280, h), Color(0.0, 0.0, 0.0, 0.92))
		n.draw_rect(Rect2(0, BOTTOM - h, 1280, h), Color(0.0, 0.0, 0.0, 0.92))
		n.draw_rect(Rect2(0, TOP + h - 1, 1280, 1), Color(col, 0.55 * a))
		n.draw_rect(Rect2(0, BOTTOM - h, 1280, 1), Color(col, 0.55 * a))
	# The shockwave at arrival: two rings and a soft glow from the boss's heart.
	if arrived >= 0.0 and arrived < RING_LIFE and is_instance_valid(game.boss):
		var k := arrived / RING_LIFE
		var c: Vector2 = game.boss.eye_position() if game.boss.has_method("eye_position") else game.boss.position
		if not low:
			n.draw_circle(c, 60.0 + 140.0 * k, Color(col, 0.22 * (1.0 - k)))
		n.draw_arc(c, 40.0 + 520.0 * ease(k, 0.6), 0.0, TAU, 64, Color(1, 1, 1, 0.8 * (1.0 - k)), 4.0 * (1.0 - k) + 1.0)
		n.draw_arc(c, 30.0 + 380.0 * ease(k, 0.5), 0.0, TAU, 56, Color(col, 0.9 * (1.0 - k)), 6.0 * (1.0 - k) + 1.0)
	# The name card in the lower bar: the boss's name, letter-spaced, rising in as it enters.
	var card := 0.0
	if t > LEAD - 0.2:
		card = clampf((t - LEAD + 0.2) / 0.5, 0.0, 1.0)
		if arrived >= 0.0: card *= 1.0 - clampf((arrived - CARD_AFTER) / 0.6, 0.0, 1.0)
	if card > 0.01:
		var name: String = game.boss_name()
		var spaced := " ".join(name.split(""))
		var size := 30
		var w: float = font.get_string_size(spaced, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var rise := (1.0 - ease(card, -2.0)) * 14.0
		var y := BOTTOM - 74.0 + rise
		# (Above a first-flight hint, when one is showing in the same place.)
		if game.coach != null and game.coach.visible and game.coach.current != "": y -= 62.0
		var kicker: String = ("BOSS TOWER   ·   FLOOR %d" % game.tower_floor) if game.tower else "SECTOR 5   ·   FINAL BOSS"
		var kw: float = font.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		n.draw_string(font, Vector2(640 - kw * 0.5, y - 34), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, 0.9 * card))
		n.draw_string(font, Vector2(640 - w * 0.5 + 2, y + 2), spaced, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.7 * card))
		n.draw_string(font, Vector2(640 - w * 0.5, y), spaced, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1.0, 0.97, 0.92, card))
		var lw := w * 0.5 * ease(card, -2.0)
		n.draw_rect(Rect2(640 - lw, y + 12, lw * 2.0, 2), Color(col, 0.85 * card))

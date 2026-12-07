extends "res://scripts/hulls/look.gd"
## (sf148; sf147) The ARMORY shield: an oval round the ship in the hull's colours, with its pattern
## (`style`, one of shield_art.gd KINDS: the hull's motif unless its setup() sets another): it rises, holds, flares and
## cracks when struck, flickers in its last 2 s, and shatters (shield_art.gd draws them).
const ShieldArt = preload("res://scripts/shield_art.gd")
const Quality = preload("res://scripts/quality.gd")
var style := ""

## [main, light, hit] colours.
func colours() -> Array:
	return ShieldArt.colours(hull.arsenal)

## Its sparks when raised or struck.
func spark_colour() -> Color:
	return colours()[1]

## The shield round the ship, its time-left arc, and its shards when it has broken.
func draw(g) -> void:
	if g.shield_break >= 0.0: ShieldArt.draw_break(g.fx, g.shield_break_at, g.shield_break, hull.arsenal, style)
	if g.armor_shield <= 0: return
	var s := {"at": g.player, "hits": maxi(g.shield_full, g.armor_shield) - g.armor_shield, "age": g.shield_age, "left": g.shield_time, "clock": g.elapsed, "impacts": g.shield_impacts, "low": Quality.low}
	ShieldArt.draw(g, g.fx, s, hull.arsenal, style)
	# (sf127) Its time left: an arc round the bottom that shrinks (and blinks in its last 2 s).
	var left := clampf(g.shield_time / g.SHIELD_TIME, 0.0, 1.0)
	var blink := 1.0 if g.shield_time > 2.0 or int(g.elapsed * 8.0) % 2 == 0 else 0.3
	ShieldArt.draw_time(g, g.player, left, Color(spark_colour(), 0.75 * blink))

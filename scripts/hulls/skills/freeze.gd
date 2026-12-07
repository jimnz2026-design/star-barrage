extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Cryo Rounds: the cold ring round the ship (monster shots inside slow down) and frost on
## the monsters it chills.
## (sf149) The cold ring takes the hull's family's shape and a touch of its light, with its motes
## drifting round it; the frost on the monsters stays ice (it says "slowed").
const ShotFx = preload("res://scripts/shot_fx.gd")
const T = preload("res://scripts/tuning.gd")
const Quality = preload("res://scripts/quality.gd")
const ICE := Color(0.6, 0.9, 1.0)
func layer() -> String:
	return "under"
func order() -> int:
	return 1
func mark() -> String:
	return "chill"

## (sf150) Under a ready Deflector it fades back and drops its motes (fewer rings round the ship).
func draw_ship(g) -> void:
	var col: Color = ICE.lerp(hull.tint(pal().light, g.player, g.elapsed), 0.3)
	var quiet: bool = g.build.has("deflector") and g.build.shield_ready
	var fade := (0.1 + 0.04 * sin(g.elapsed * 3.0)) * (0.45 if quiet else 1.0)
	g.rings.ring(g.player, g.CRYO_AURA, motif(), 1.5 if quiet else 2.0, Color(col, fade), g.elapsed)
	if Quality.low or quiet: return
	for i in range(4):
		var a: float = g.elapsed * 0.5 + i * TAU / 4.0
		MotifArt.speck(g.fx, g.player + Vector2.from_angle(a) * g.CRYO_AURA, 2.4, motif(), Color(col, 0.35))

func draw_on(g, e: Node2D) -> void:
	if e.kind == "boss": return  # (a boss is never chilled to look at)
	ShotFx.frost(g.fx, e.position, e.radius, clampf(e.chill / T.CHILL_TIME * 2.0, 0.0, 1.0), float(e.get_instance_id() % 97))

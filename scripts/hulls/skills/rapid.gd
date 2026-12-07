extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Rapid Fire: the ship's vents flare with each volley (shot_fx.gd).
## (sf149) In the hull's engine flame.
const ShotFx = preload("res://scripts/shot_fx.gd")
func layer() -> String:
	return "hull"

func draw_ship(g) -> void:
	ShotFx.vents(g.fx, g.player, g.profile.ship, int(g.build.levels.get("rapid", 0)), g.vent_pulse, pal().engine, pal().engine_hot)

extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Seekers: small homing missiles, the hull's own missiles made small (armory missile look).
func shot_flag() -> String:
	return "seeker"

func draw_shot(g, b: Dictionary) -> void:
	if not b.seeker: return
	hull.armory.missile.draw(g.fx, b, g.elapsed, true)

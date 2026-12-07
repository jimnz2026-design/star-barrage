extends "res://scripts/hulls/skills/skill.gd"
## (sf148; sf92) A fusion's look: by default its forming cue (the two skills' colours spiral in, a
## flash, a ring in the fusion's colour). Each fusion with more (TESLA, WILDFIRE, REFLECTOR, COMET)
## has its own script.
## (sf149) Its ring in the hull's family's shape, the fusion's colour leaning to the hull's light.
const Skills = preload("res://scripts/skills.gd")
const FUSION_COL := Color("e8c8ff")

## Are both its skills held?
func active(build) -> bool:
	return build.fusion(id)

## The fusion forming (t seconds of `cue` long).
func draw_forming(g, t: float, cue: float) -> void:
	if not Skills.FUSIONS.has(id): return
	var parts: Array = Skills.FUSIONS[id].parts
	var fx = g.fx
	if t < 0.55:
		var k := t / 0.55
		for j in range(2):
			var col: Color = Skills.KIND_COLORS[Skills.SKILLS[parts[j]].kind]
			for m in range(3):
				var a: float = j * PI + m * 0.35 + k * TAU * 1.2
				var rad := lerpf(130.0, 18.0, k * k) + m * 6.0
				fx.disc(g.player + Vector2.from_angle(a) * rad, 6.0 - m * 1.5, Color(col, 0.9 * (1.0 - m * 0.25)))
	else:
		var k2 := (t - 0.55) / (cue - 0.55)
		var grow := 1.0 - pow(1.0 - k2, 3.0)
		if k2 < 0.25: fx.glow(g.player, 70.0, Color(1, 1, 1, 0.8 * (1.0 - k2 * 4.0)))
		var col: Color = FUSION_COL.lerp(hull.tint(pal().light, g.player, g.elapsed), 0.4)
		g.rings.ring(g.player, 30.0 + 110.0 * grow, motif(), 6.0 * (1.0 - k2) + 1.0, Color(col, 0.9 * (1.0 - k2)), g.elapsed)
		g.rings.ring(g.player, 22.0 + 80.0 * grow, "circle", 2.0, Color(1, 1, 1, 0.7 * (1.0 - k2)), g.elapsed)

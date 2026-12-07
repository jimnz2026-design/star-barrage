extends "res://scripts/hulls/skills/skill.gd"
## (sf148) Incendiary: embers on the monsters it sets burning.
## (sf149) In the hull's own fire. (sf150) Always a hot colour (hull.gd pal burn): a hull with a cold
## fire burns orange with a touch of its own.
const ShotFx = preload("res://scripts/shot_fx.gd")
func mark() -> String:
	return "burn"

func draw_on(g, e: Node2D) -> void:
	var at: Vector2 = e.eye_position() if e.kind == "boss" else e.position
	ShotFx.embers(g.fx, at, 24.0 if e.kind == "boss" else e.radius, e.burn_stacks, e.age + float(e.get_instance_id() % 7), pal().burn, pal().burn_hot)

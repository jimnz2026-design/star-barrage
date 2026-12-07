extends "res://scripts/hulls/look.gd"
## (sf148) The ARMORY's homing missiles (and the Rocket Rack's): a rocket in the hull's missile
## paint (ship_art.gd ARSENAL missile), its exhaust and its smoke trail (shot_fx.gd).
const ShotFx = preload("res://scripts/shot_fx.gd")
const CombatArt = preload("res://scripts/combat_art.gd")

## A missile in flight (b: the shot; small: a seeker's).
func draw(fx, b: Dictionary, clock: float, small: bool = false) -> void:
	if b.has("trail"): ShotFx.trail(fx, b.trail, 3.0 if small else 4.5)
	ShotFx.exhaust(fx, b.p, b.v, 0.7 if small else 1.0, clock)
	CombatArt.rocket(fx, b.p, b.v, clock, 0.7 if small else 1.0, hull.missile_paint())

## The missile on its touch button.
func draw_icon(n, at: Vector2, dir: Vector2, clock: float) -> void:
	CombatArt.rocket(n, at, dir, clock, 1.0, hull.missile_paint())

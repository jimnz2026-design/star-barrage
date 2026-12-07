extends "res://scripts/hulls/look.gd"
## (sf148) A skill's look on a hull (hull.gd skill(id)). Each hook draws one kind of thing; a skill
## overrides the ones it has (hulls/skills/<id>.gd) and a hull can swap in its own (its setup()):
##   draw_ship(g)        — every frame while it is held, in its layer() (drones, turret, auras).
##   draw_cue(g, k, e, col) — the moment it is picked (k 0 → 1, e eased; col its kind's colour):
##                         by default a ring in that colour.
##   draw_shot(g, b)     — over each of the player's shots carrying its shot_flag().
##   draw_on(g, e)       — on each monster whose mark() field is above 0 (embers, frost).
##   draw_arc(g, arc)    — a lightning arc it threw (by default in the hull's bolt colours).
##   draw_ring(g, ring, k, grow) — a ring it set off (WILDFIRE's fire, REFLECTOR's pulse).
##   draw_fx(g, kind, k) — its shield forming or breaking (the Deflector).
## (sf149) Every look takes its hull's colours (pal(): hull.gd pal) and its family's shapes
## (motif(): drones, rings, motes in motif_art.gd), so a new hull's skills look its own from its
## rows and its motif alone.
## (sf151) WHEN AND WHERE: the game never names a skill to draw it. It asks the hull for the looks of
## what the build holds (hull.gd looks(), shot_looks(); active() says whether the build holds it)
## and draws each in its layer; arcs, rings and shield moments carry the id of the skill that made
## them ("by"), and a pick or fusion cue its own id. So a NEW SKILL's look is only its script here,
## listed in hull.gd SKILL_LOOKS, with these answers:
##   layer()     — where draw_ship goes: "world" (behind the ship: trails), "hull" (on the ship:
##                 vents), "under" (round it, under the companions: drones, auras), "over" (over
##                 them: turret, shield ring), or "" (none: the default).
##   order()     — its place within the layer (lower first).
##   shot_flag() — the shot field it draws over ("" none).
##   mark()      — the monster field it draws on ("" none). Marks are drawn whoever set them (a
##                 COMET trail sets monsters burning without Incendiary), so every hull keeps the
##                 looks of all the marks.
const MotifArt = preload("res://scripts/hulls/skills/motif_art.gd")
var id := ""

## The hull's colours (hull.gd pal) and family (hull.gd motif).
func pal() -> Dictionary:
	return hull.pal
func motif() -> String:
	return hull.motif

const BoltFx = preload("res://scripts/shot_fx.gd")

func layer() -> String:
	return ""
func order() -> int:
	return 0
func shot_flag() -> String:
	return ""
func mark() -> String:
	return ""
## Does the build hold it? (A fusion: both its skills, fusion.gd.)
func active(build) -> bool:
	return build.has(id)

func draw_ship(_g) -> void:
	pass

## A lightning arc (from a to b, life left; seed for its jags) in the hull's bolt colours (a prism
## hull's turn through the rainbow).
func draw_arc(g, arc: Dictionary) -> void:
	var glow: Color = hull.tint(pal().main, arc.a, g.elapsed)
	var core: Color = hull.tint(pal().light, arc.a, g.elapsed).lerp(Color.WHITE, 0.5)
	var crowded: bool = g.arcs.size() >= 6 and not is_instance_valid(g.boss)
	BoltFx.arc_bolt(g.fx, arc.a, arc.b, float(arc.seed), g.elapsed, clampf(float(arc.life) / 0.2, 0.0, 1.0), glow, core, crowded)

func draw_ring(_g, _ring: Dictionary, _k: float, _grow: float) -> void:
	pass

func draw_fx(_g, _kind: String, _k: float) -> void:
	pass

## Picked: a ring in the skill's kind's colour (what it is) in the hull's family's shape, and a
## second inside it in the hull's own light. (sf150) Thinner, the inner one only for the first half.
func draw_cue(g, k: float, e: float, col: Color) -> void:
	g.rings.ring(g.player, 30.0 + 45.0 * e, motif(), 2.0 * (1.0 - k) + 0.5, Color(col, 0.8 * (1.0 - k)), g.elapsed)
	if k < 0.5: g.rings.ring(g.player, 22.0 + 30.0 * e, motif(), 1.0, Color(hull.tint(pal().light, g.player, g.elapsed), 0.5 * (1.0 - k * 2.0)), g.elapsed)

func draw_shot(_g, _b: Dictionary) -> void:
	pass

func draw_on(_g, _e: Node2D) -> void:
	pass

extends Node2D
## ONBOARDING (sf98): a pilot's first flights explain themselves, one short hint at a time, each
## shown once ever (profile.hints_seen). It watches the game rather than being called from it, so
## the hints come at the moment each thing first happens:
##   gems    the first XP gems: they fill the bar that earns a skill
##   draft   the first skill cards (drawn by the card screen itself: see take())
##   surge   the first surge: down its elites to break it
##   core    the first boss: where to shoot
##   marks   then: red marks are where its attacks land
##   super   the first super attack: it cannot be hurt, just dodge
##   repair  the first time the hull is below half: a nudge to bring the ARMORY shield
## Jim's rule is no warning captions in combat beyond the super attack's; these are a first-flight
## guide, not warnings: quiet, at the bottom, gone after once. Nothing shows on the autopilot.
## (sf153, Jim's wording) No first-flight instructions any more (the "fly" hint is gone); the rest
## shortened; "repair" now points at the ARMORY's shield.

const Pal = preload("res://scripts/palette.gd")
const TEXTS := {
	"gems": "Green gems are XP: fill the bar to choose a skill.",
	"surge": "SURGE: Shoot down the elite monster.",
	"core": "Shoot the core to damage.",
	"marks": "Avoid red area.",
	"super": "Super Attack! The boss is invulnerable.",
	"repair": "Hull HP low. Buy shield to protect your ship.",
}
## How long each hint stays (s).
const SHOW := 5.5
const PANEL := Rect2(290, 590, 700, 52)

var game: Node2D
var font := ThemeDB.fallback_font
## The hint showing ("" for none), its age, and the ones waiting.
var current := ""
var age := 0.0
var queue: Array = []

func _ready() -> void:
	z_index = 36

func profile():
	return game.profile

func seen(id: String) -> bool:
	return profile().hints_seen.has(id)

## Marks a hint shown (and saves); true if it had not been shown before. The card screen asks
## this for "draft".
func take(id: String) -> bool:
	if not enabled() or seen(id): return false
	profile().hints_seen.append(id)
	profile().save_profile()
	return true

func enabled() -> bool:
	return game != null and not game.autopilot_on

## Queues a hint (once ever, and not twice in the queue).
func hint(id: String) -> void:
	if seen(id) or queue.has(id) or current == id: return
	queue.append(id)

func text_of(id: String) -> String:
	return TEXTS.get(id, "")

func _process(delta: float) -> void:
	if not enabled() or game.state != "playing" or game.paused or game.drafting:
		visible = current != "" and game != null and game.state == "playing" and not game.drafting
		return
	visible = true
	watch()
	if current == "" and not queue.is_empty():
		var id: String = queue.pop_front()
		if take(id):
			current = id
			age = 0.0
	if current != "":
		age += delta
		var done := age >= SHOW
		if current == "super": done = age >= SHOW and not (is_instance_valid(game.boss) and game.boss.super_warn > 0.0)
		if done:
			current = ""
	queue_redraw()

## What has just happened for the first time.
func watch() -> void:
	if not game.gems.is_empty(): hint("gems")
	if game.surge_active(): hint("surge")
	var b = game.boss
	if is_instance_valid(b):
		if b.super_warn > 0.0 or b.super_active:
			# (Straight away: it comes before anything waiting.)
			if not seen("super") and current != "super":
				queue.erase("super")
				queue.push_front("super")
				if current != "": current = ""
		elif b.boss_arrived():
			hint("core")
			if seen("core"): hint("marks")
	if game.hull_fraction() < 0.5: hint("repair")

func _draw() -> void:
	if current == "": return
	var a := clampf(age / 0.25, 0.0, 1.0)
	if current != "super": a = minf(a, clampf((SHOW - age) / 0.4, 0.0, 1.0))
	var r := PANEL
	draw_rect(r, Color(0.02, 0.06, 0.09, 0.82 * a))
	draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color(Pal.MINT, a))
	draw_rect(r, Color(Pal.MINT, 0.45 * a), false, 1.5)
	var t := text_of(current)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2(r.position.x + 5.0 + (r.size.x - 5.0 - w) * 0.5, r.position.y + 33), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.97, 1.0, a))

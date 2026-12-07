extends RefCounted
## (sf132, Jim: "Create a achievements page where they are listed and the price you can get") The
## ACHIEVEMENTS page on the title dashboard: every goal (unlocks.gd) with the look it wins (its
## picture and name), how far along the pilot is, and whether it is already theirs. Two tabs, HULLS
## and COMPANIONS (the dashboard adds them and BACK); this only draws.
const Unlocks = preload("res://scripts/unlocks.gd")
const Progression = preload("res://scripts/progression.gd")
const Portraits = preload("res://scripts/ship_portrait.gd")
const CompanionArt = preload("res://scripts/companion_art.gd")
const Ui = preload("res://scripts/ui_style.gd")
## The grid: three columns of tiles under the title, five rows at most (13 hulls; 11 companions).
const AREA := Rect2(100, 196, 1080, 440)
const COLS := 3
const ROWS := 5
const GAP := Vector2(24, 10)
const PIC := Vector2(88, 64)

## The goals in a tab, in GOALS order (roughly easiest first): "hull" or "companion".
static func ids(tab: String) -> Array:
	var out: Array = []
	for id in Unlocks.GOALS:
		if (tab == "hull") == Progression.GEAR.has(id): out.append(id)
	return out

## [unlocked, total] for a tab ("" for both).
static func tally(p, tab: String = "") -> Array:
	var list: Array = Unlocks.GOALS.keys() if tab == "" else ids(tab)
	var have := 0
	for id in list:
		if Unlocks.owned(p, id): have += 1
	return [have, list.size()]

static func tile_size() -> Vector2:
	return Vector2((AREA.size.x - GAP.x * (COLS - 1)) / COLS, (AREA.size.y - GAP.y * (ROWS - 1)) / ROWS)

## Tile i's box: filled down each column, then across (so a short last column, never a lone tile).
static func tile_rect(i: int, count: int) -> Rect2:
	var rows := int(ceil(float(count) / COLS))
	var t := tile_size()
	var col := i / rows
	var row := i % rows
	return Rect2(AREA.position + Vector2(col * (t.x + GAP.x), row * (t.y + GAP.y)), t)

static func draw(n: CanvasItem, p, tab: String, age: float) -> void:
	var all := tally(p)
	Ui.right(n, AREA.end.x, 166, "%d of %d unlocked" % [all[0], all[1]], 20, Ui.GOLD, true)
	var list := ids(tab)
	var next := Unlocks.next_goal(p)
	for i in range(list.size()):
		draw_tile(n, p, list[i], tile_rect(i, list.size()), age, list[i] == next)
	Ui.text(n, Vector2(AREA.position.x, AREA.end.y + 34), "Every look is earned by playing, or all of them at once by supporting the game (SUPPORT in SHIP).", 16, Ui.SUB)

static func draw_tile(n: CanvasItem, p, id: String, r: Rect2, age: float, next: bool) -> void:
	var have := Unlocks.owned(p, id)
	var border: Color = Color(Ui.MINT, 0.7) if have else (Color(Ui.GOLD, 0.75) if next else Ui.LINE)
	Ui.panel(n, r, Ui.CARD_HI if have else Ui.CARD, border, 10, 2 if next and not have else 1)
	# The prize: its picture...
	var box := Rect2(r.position + Vector2(8, (r.size.y - PIC.y) * 0.5), PIC)
	draw_look(n, p, id, box, age)
	# ...its name, the goal, and how far along.
	var x := box.end.x + 14.0
	var right := r.end.x - 14.0
	var name := Unlocks.name_of(p, id)
	Ui.text(n, Vector2(x, r.position.y + 27), name, 18, Ui.TEXT, true)
	if next and not have: Ui.text(n, Vector2(x + Ui.width(name, 18, true) + 10.0, r.position.y + 27), "NEXT", 13, Ui.GOLD, true)
	if have: Ui.icon(n, "check", Vector2(right - 8, r.position.y + 20), 9.0, Ui.MINT)
	else: Ui.icon(n, "lock", Vector2(right - 8, r.position.y + 20), 8.0, Ui.GOLD if next else Ui.FAINT)
	var goal := Unlocks.text(id)
	var size := 15
	while size > 12 and Ui.width(goal, size) > right - x: size -= 1
	Ui.text(n, Vector2(x, r.position.y + 50), goal, size, Ui.SUB)
	var y := r.position.y + 64.0
	if have:
		Ui.text(n, Vector2(x, y + 7), "UNLOCKED", 14, Ui.MINT, true)
		return
	var pr := Unlocks.progress(p, id)
	var need := maxi(1, int(pr[1]))
	var got := clampi(int(pr[0]), 0, need)
	var count := "%d/%d" % [got, need]
	var cw := Ui.width(count, 14, true)
	var track := Rect2(x, y, right - x - cw - 12.0, 6)
	Ui.panel(n, track, Color(Ui.LINE, 0.9), Color(0, 0, 0, 0), 3)
	if got > 0: Ui.panel(n, Rect2(track.position, Vector2(track.size.x * got / need, track.size.y)), Ui.GOLD if next else Ui.MINT, Color(0, 0, 0, 0), 3)
	Ui.right(n, right, y + 7, count, 14, Ui.GOLD if next else Ui.SUB, true)

## A hull's render (part_pic, drawn once it has arrived), or the companion itself.
static func draw_look(n: CanvasItem, p, id: String, box: Rect2, age: float) -> void:
	Ui.panel(n, box, Color(0.02, 0.05, 0.08, 0.9), Color(Ui.OUTLINE, 0.4), 8)
	if Progression.GEAR.has(id):
		var svc := Portraits.service(n)
		var k := clampf(n.get_viewport().get_final_transform().get_scale().x, 1.0, 2.0)
		var pic: Dictionary = svc.part_pic(p.equipment, id, Vector2i((box.size * k).round())) if svc != null else {}
		if pic.has("tex"):
			n.draw_texture_rect(pic.tex, box, false)
		elif not Portraits.can_render():
			var g: Dictionary = p.equipment.duplicate()
			g[Progression.GEAR[id].slot] = id
			Portraits.stand_in(n, box, g)
		return
	# (The manta flies small; its picture is drawn a little larger.)
	CompanionArt.draw_any(n, id, box.get_center(), box.size.y / 48.0 * (1.5 if id == "manta" else 1.0), age, p.equipment, p.manta_markings())

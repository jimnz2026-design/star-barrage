extends RefCounted
## (sf181, Jim: "Boss Tower should have a gui of real tower where it is displayed what boss is already
## defeated and give the player an option to continue or fight the boss that was already defeated")
## The BOSS TOWER page on the title dashboard: the tower itself, floor on floor (each floor's boss in
## its window: lit with a gold star once defeated, the next one glowing, the ones above it dark),
## and the floor picked in a card on the right. (sf184, Jim: "make boss tower scrollable instead") The
## floors are a strip in their own clipped view (tower_view.gd): drag or swipe it (it coasts), or
## use the mouse wheel; a tap picks a floor. A slim bar beside it shows where you are. The dashboard
## adds BACK, FIGHT AGAIN and CONTINUE.
const Ui = preload("res://scripts/ui_style.gd")
const RushBoard = preload("res://scripts/rush_board.gd")
const Evolution = preload("res://scripts/evolution.gd")
const Sectors = preload("res://scripts/game_sectors.gd")
## The tower: VISIBLE floors of FLOOR_H, its top floor's top at TOP.
const TOWER_X := 112.0
const TOWER_W := 450.0
const TOP := 222.0
const FLOOR_H := 92.0
const VISIBLE := 5
## The card for the floor picked; the scroll bar beside the tower; how many locked floors show above
## the next one.
const BAR_X := 584.0
const ABOVE := 2
const CARD := Rect2(668, 196, 512, 400)
const STONE := Color(0.13, 0.17, 0.22)
const STONE_HI := Color(0.18, 0.23, 0.29)
const MORTAR := Color(0.07, 0.09, 0.12)
const NEXT_COL := Color("8ee6d8")

## The tower's view (where the floors scroll).
static func view_rect() -> Rect2:
	return Rect2(TOWER_X, TOP, TOWER_W, VISIBLE * FLOOR_H)

## The highest floor in the strip (the next floor and ABOVE locked ones over it).
static func top_floor(best: int) -> int:
	return maxi(VISIBLE, best + 1 + ABOVE)

## How far the strip scrolls (px; 0 shows floors 1 to VISIBLE).
static func max_scroll(best: int) -> float:
	return (top_floor(best) - VISIBLE) * FLOOR_H

## Floor f's top in the view's own space at `scroll`.
static func floor_y(f: int, scroll: float) -> float:
	return (VISIBLE - f) * FLOOR_H + scroll

## The scroll that shows floor `sel` with one floor above it (clamped).
static func scroll_for(sel: int, best: int) -> float:
	return clampf((sel + 1 - VISIBLE) * FLOOR_H, 0.0, max_scroll(best))

static func draw(n: CanvasItem, best: int, sel: int, scroll: float, clock: float) -> void:
	Ui.text(n, Vector2(400, 166), "Floors you clear stay cleared  ·  best floor %d" % best if best > 0 else "Climb as high as you can: every floor you clear stays cleared", 18, Ui.SUB)
	# The battlements over the tower (the floors scroll in their own view under them), the ground
	# under it once floor 1 is in view, and the scroll bar beside it.
	var crown_y := TOP - 26.0
	n.draw_rect(Rect2(TOWER_X - 10, crown_y + 12, TOWER_W + 20, 14), STONE_HI)
	for i in range(9):
		n.draw_rect(Rect2(TOWER_X - 10 + i * (TOWER_W + 20 - 30) / 8.0, crown_y - 6, 30, 20), STONE_HI)
	var low := TOP + VISIBLE * FLOOR_H
	n.draw_rect(Rect2(TOWER_X - 40, low, TOWER_W + 80, 12), Color(0.1, 0.13, 0.12, clampf(1.0 - scroll / FLOOR_H, 0.0, 1.0)))
	var span := max_scroll(best)
	var track := Rect2(BAR_X, TOP, 10, VISIBLE * FLOOR_H)
	Ui.panel(n, track, Color(0.03, 0.07, 0.1, 0.8), Ui.LINE, 5)
	if span > 0.0:
		var frac := float(VISIBLE) / float(top_floor(best))
		var h := maxf(40.0, track.size.y * frac)
		var y := track.end.y - h - (track.size.y - h) * (scroll / span)
		Ui.panel(n, Rect2(track.position.x, y, track.size.x, h), Color(Ui.MINT, 0.75), Color(0, 0, 0, 0), 5)
		Ui.centered(n, BAR_X + 5, TOP - 10, "▲", 13, Ui.FAINT)
	draw_card(n, sel, best, clock)

static func draw_floor(n: CanvasItem, f: int, r: Rect2, best: int, chosen: bool, clock: float) -> void:
	var cleared := f <= best
	var is_next := f == best + 1
	n.draw_rect(r, STONE if not cleared else STONE_HI)
	# Bricks.
	for row in range(4):
		var y := r.position.y + row * r.size.y / 4.0
		n.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), MORTAR, 2.0)
		var off := 0.0 if row % 2 == 0 else 28.0
		var x := r.position.x + off
		while x < r.end.x:
			n.draw_line(Vector2(x, y), Vector2(x, y + r.size.y / 4.0), MORTAR, 2.0)
			x += 56.0
	n.draw_rect(r, MORTAR, false, 3.0)
	# Its number on a plaque.
	var plaque := Rect2(r.position + Vector2(12, 16), Vector2(74, r.size.y - 32))
	Ui.panel(n, plaque, Color(0.04, 0.07, 0.1, 0.95), Ui.GOLD if cleared else (NEXT_COL if is_next else Ui.LINE), 8, 2 if cleared or is_next else 1)
	Ui.centered(n, plaque.get_center().x, plaque.position.y + 20, "FLOOR", 11, Ui.FAINT, true)
	Ui.centered(n, plaque.get_center().x, plaque.position.y + 50, str(f), 26 if f < 100 else 20, Ui.GOLD if cleared else (NEXT_COL if is_next else Ui.SUB), true)
	# The window: the boss's statue (dark until it is the next floor).
	var win := Rect2(r.position + Vector2(100, 10), Vector2(132, r.size.y - 20))
	var glow := 0.55 + 0.45 * sin(clock * 3.0)
	n.draw_rect(win, Color(0.02, 0.03, 0.05) if not (cleared or is_next) else Color(0.05, 0.1, 0.13))
	if is_next: n.draw_rect(win.grow(3.0), Color(NEXT_COL, 0.35 + 0.4 * glow), false, 3.0)
	var w := Sectors.tower_boss(f)
	if cleared or is_next:
		var statue: Texture2D = RushBoard.STATUES[w - 1]
		var box := win.grow(-6.0)
		var k := minf(box.size.x / statue.get_width(), box.size.y / statue.get_height())
		var sz := statue.get_size() * k
		n.draw_texture_rect(statue, Rect2(box.get_center() - sz * 0.5, sz), false, Color.WHITE if cleared else Color(0.85, 0.95, 1.0))
	else:
		Ui.centered(n, win.get_center().x, win.get_center().y + 12, "?", 34, Color(0.4, 0.5, 0.58, 0.6), true)
	n.draw_rect(win, MORTAR, false, 3.0)
	# What it is.
	var tx := win.end.x + 18.0
	if cleared:
		Ui.star(n, Vector2(tx + 12, r.position.y + 32), 11.0, Ui.GOLD)
		Ui.text(n, Vector2(tx + 32, r.position.y + 39), "DEFEATED", 16, Ui.GOLD, true)
		Ui.text(n, Vector2(tx, r.position.y + 68), Evolution.FINAL_NAMES[w - 1], 15, Ui.TEXT, true)
	elif is_next:
		Ui.text(n, Vector2(tx, r.position.y + 39), "NEXT", 16, NEXT_COL, true)
		Ui.text(n, Vector2(tx, r.position.y + 68), Evolution.FINAL_NAMES[w - 1], 15, Ui.TEXT, true)
	else:
		Ui.icon(n, "lock", Vector2(tx + 10, r.position.y + 34), 9.0, Ui.FAINT)
		Ui.text(n, Vector2(tx + 28, r.position.y + 40), "LOCKED", 16, Ui.FAINT, true)
	if chosen: n.draw_rect(r.grow(-2.0), Ui.GOLD, false, 3.0)

## The floor picked: its boss, how strong it is, what it pays, and what to do (the buttons under it
## are the dashboard's: FIGHT AGAIN for a cleared floor, CONTINUE always).
static func draw_card(n: CanvasItem, f: int, best: int, clock: float) -> void:
	var c := CARD
	Ui.panel(n, c, Ui.CARD, Ui.LINE)
	var cleared := f <= best
	var is_next := f == best + 1
	var w := Sectors.tower_boss(f)
	var box := Rect2(c.position + Vector2(20, 20), Vector2(160, 160))
	n.draw_rect(box, Color(0.03, 0.06, 0.09))
	if cleared or is_next:
		var statue: Texture2D = RushBoard.STATUES[w - 1]
		var k := minf(box.size.x / statue.get_width(), box.size.y / statue.get_height())
		var sz := statue.get_size() * k
		n.draw_texture_rect(statue, Rect2(box.get_center() - sz * 0.5, sz), false)
	else:
		Ui.centered(n, box.get_center().x, box.get_center().y + 18, "?", 60, Color(0.4, 0.5, 0.58, 0.6), true)
	var tx := box.end.x + 22.0
	Ui.text(n, Vector2(tx, c.position.y + 52), "FLOOR %d" % f, 16, Ui.FAINT, true)
	if cleared or is_next:
		var name: String = Evolution.FINAL_NAMES[w - 1]
		Ui.text(n, Vector2(tx, c.position.y + 88), name, 26 if name.length() < 15 else 21, Ui.TEXT, true)
		Ui.text(n, Vector2(tx, c.position.y + 116), RushBoard.WORLD_NAMES[w - 1], 15, Ui.SUB)
	else:
		Ui.text(n, Vector2(tx, c.position.y + 88), "UNKNOWN", 26, Ui.SUB, true)
		Ui.text(n, Vector2(tx, c.position.y + 116), "Clear floor %d to see who waits here" % (f - 1), 15, Ui.SUB)
	var state := "DEFEATED" if cleared else ("NEXT" if is_next else "LOCKED")
	Ui.badge(n, Vector2(tx, c.position.y + 140), state, Ui.GOLD if cleared else (Ui.MINT if is_next else Ui.FAINT), 15, "star" if cleared else ("play" if is_next else "lock"), cleared or is_next)
	# Its strength and its pay.
	var hp := Sectors.tower_mult_at(f, Sectors.TOWER_HP_START, Sectors.TOWER_HP_STEP)
	var dmg := Sectors.tower_mult_at(f, Sectors.TOWER_DMG_START, Sectors.TOWER_DMG_STEP)
	var y := c.position.y + 206
	var picks := Sectors.TOWER_START_PICKS + mini(maxi(0, f - 1), 10)
	Ui.text(n, Vector2(c.position.x + 24, y), "BOSS STRENGTH", 14, Ui.FAINT, true)
	Ui.text(n, Vector2(c.position.x + 24, y + 28), "Health ×%.2f   ·   Hits ×%.2f" % [hp, dmg], 18, Ui.TEXT)
	Ui.text(n, Vector2(c.position.x + 24, y + 64), "REWARD", 14, Ui.FAINT, true)
	var pay: int = 6 * f
	if cleared:
		Ui.text(n, Vector2(c.position.x + 24, y + 92), "Half shards on a re-fight   ·   %d skill picks" % picks, 18, Ui.GOLD)
	else:
		Ui.text(n, Vector2(c.position.x + 24, y + 92), "+%d shards   ·   %d skill picks to start" % [pay, picks], 18, Ui.GOLD)


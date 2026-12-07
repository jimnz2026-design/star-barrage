extends Node2D
## The level-up screen: the flight pauses and three skill cards are offered. Keyboard: 1/2/3, or
## LEFT/RIGHT then ENTER. Touch/mouse: tap a card.
signal picked(id: String)
const Skills = preload("res://scripts/skills.gd")
const SkillArt = preload("res://scripts/skill_art.gd")
const Ui = preload("res://scripts/ui_style.gd")
const CARD := Vector2(290, 360)
const XS := [150.0, 495.0, 840.0]
const Y := 200.0
## (sf92) A fusion's colour (the same as the game's).
const FUSION_COL := Color("e8c8ff")
var font := ThemeDB.fallback_font
var choices: Array = []
var build: RefCounted
var boss_pick := false
## Title for the pick earned by clearing a sector (a boss, or surviving a barrage).
var boss_title := "BOSS DOWN"
var focus := 0
var clock := 0.0
var cards: Array[Button] = []
var mobile_mode := false
## (sf98) The pilot's first card screen: a line on how skills work.
var first_time := false
## (sf98) Touch: the first tap selects a card (its details show below), a second tap takes it.
var armed := -1
## The selected card's full text: it grows to fit (up to the screen's foot), never clipped.
const DETAIL := Rect2(150, 572, 980, 66)
const DETAIL_MAX := 140.0
## (sf106) When the focus last moved: the new card pops briefly instead of pulsing for ever.
var focus_at := 0.0

func _ready() -> void:
	z_index = 40
	for i in range(3):
		var b := Button.new()
		b.position = Vector2(XS[i], Y)
		b.size = CARD
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var clear := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(s, clear)
		b.pressed.connect(choose.bind(i))
		b.mouse_entered.connect(func(): set_focus(i))
		add_child(b)
		cards.append(b)
	visible = false
	set_process(false)

func open(offer: Array, from_build: RefCounted, boss: bool) -> void:
	choices = offer
	build = from_build
	boss_pick = boss
	focus = 0
	armed = -1
	clock = 0.0
	focus_at = -1.0
	for i in range(3):
		cards[i].visible = i < choices.size()
		cards[i].position = Vector2(card_x(i), Y)
	visible = true
	set_process(true)
	queue_redraw()

## (sf140) A card's left edge: fewer than three cards sit centred (the daily's pick of two).
func card_x(i: int) -> float:
	return XS[i] + (3 - clampi(choices.size(), 1, 3)) * (XS[1] - XS[0]) * 0.5

func close() -> void:
	visible = false
	set_process(false)

func choose(i: int) -> void:
	if not visible or i < 0 or i >= choices.size() or clock < 0.25: return
	if mobile_mode and armed != i:
		# (sf98) First tap: select it and show what it does; tap again to take it.
		armed = i
		set_focus(i)
		queue_redraw()
		return
	var id: String = choices[i]
	close()
	picked.emit(id)

func key(event: InputEvent) -> bool:
	if not visible: return false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_3:
		choose(event.physical_keycode - KEY_1)
	elif event.is_action_pressed("left"): set_focus(wrapi(focus - 1, 0, choices.size()))
	elif event.is_action_pressed("right"): set_focus(wrapi(focus + 1, 0, choices.size()))
	elif event.is_action_pressed("start"): choose(focus)
	else: return false
	queue_redraw()
	return true

func set_focus(i: int) -> void:
	if i != focus: focus_at = clock
	focus = i
	queue_redraw()

func _process(delta: float) -> void:
	clock += delta
	# (sf106) Redraw while the cards come in, a focus pops or the armed card's hint shows; then still.
	if clock < 0.6 or clock - focus_at < 0.35: queue_redraw()

func _draw() -> void:
	if choices.is_empty(): return
	var appear := smoothstep(0.0, 0.25, clock)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.01, 0.03, 0.05, 0.72 * appear))
	var title := boss_title + "  ·  CHOOSE A SKILL" if boss_pick else "LEVEL %d  ·  CHOOSE A SKILL" % build.level
	Ui.centered(self, 640, 146, title, 30, Color("ffdb91"), true)
	if first_time:
		Ui.centered(self, 640, 176, "Skills last for this run. Pick the same one again later to level it up.", 17, Color("8ee6d8"))
	else:
		Ui.centered(self, 640, 176, "Tap a card to see it, tap again to take it" if mobile_mode else "1 / 2 / 3   or   LEFT / RIGHT and ENTER", 16, Ui.SUB)
	for i in range(choices.size()):
		draw_card(i)
	draw_detail()

## (sf98) A card: NEW or UPGRADE, a big icon, the name, its one concrete benefit, its level, what
## it is best at, and a fusion it would complete. The full text is in the detail panel below.
## (sf106) A fusion shows its recipe: this skill's icon + its partner's → the fusion's icon.
func draw_card(i: int) -> void:
	var id: String = choices[i]
	var info: Dictionary = Skills.SKILLS[id]
	var col: Color = Skills.KIND_COLORS[info.kind]
	var rise := (1.0 - smoothstep(0.05 * i, 0.25 + 0.05 * i, clock)) * 40.0
	var hot := i == focus
	var lift := -10.0 if (hot and (armed == i or not mobile_mode)) else 0.0
	var r := Rect2(Vector2(card_x(i), Y + rise + lift), CARD)
	var have: int = build.lv(id)
	var maxl: int = info.max
	var forms: String = build.completes(id)
	var fusion := not forms.is_empty()
	if hot: Ui.panel(self, r.grow(6), Color(col, 0.16), Color(0, 0, 0, 0), 16)
	Ui.panel(self, r, Color(0.04, 0.09, 0.13, 0.97), Color(FUSION_COL if fusion else col, 0.95 if hot else 0.5), 12, 3 if hot else 2)
	draw_rect(Rect2(r.position + Vector2(12, 0), Vector2(CARD.x - 24, 5)), Color(col, 0.9))
	# NEW, or an upgrade (from level to level).
	var badge := "ARMORY" if id in Skills.SUPPLIES else ("NEW" if have == 0 else "UPGRADE")
	Ui.badge(self, r.position + Vector2(12, 16), badge, Color("8ee6d8") if have == 0 else Color("ffdb91"), 15)
	var lvl := "LV %d / %d" % [have + 1, maxl] if maxl > 1 else "ONE LEVEL"
	if maxl > 0: Ui.right(self, r.end.x - 14, r.position.y + 36, lvl, 16, Color(col, 0.9), true)
	# The icon, big; it pops when the card is chosen.
	var ic := r.position + Vector2(CARD.x * 0.5, 112)
	var pulse := 1.0 + (0.08 * (1.0 - smoothstep(0.0, 0.3, clock - focus_at)) if hot else 0.0)
	draw_circle(ic, 64 * pulse, Color(col, 0.13))
	draw_arc(ic, 64 * pulse, 0, TAU, 48, Color(col, 0.65), 2.0, true)
	SkillArt.icon(self, id, ic, 44, col)
	Ui.centered(self, r.position.x + CARD.x * 0.5, r.position.y + 212, info.name, 21, Color.WHITE, true)
	# Its one concrete benefit, as big as fits (never under 17 px).
	var brief: String = build.brief(id) if build.has_method("brief") else ""
	var size := 26
	while size > 17 and Ui.width(brief, size, true) > CARD.x - 24: size -= 1
	Ui.centered(self, r.position.x + CARD.x * 0.5, r.position.y + 250, brief, size, col, true)
	# Level pips: taken (full), this pick (bright), still to come (faint).
	for k in range(maxl):
		var px: float = r.position.x + CARD.x * 0.5 + (k - (maxl - 1) * 0.5) * 24.0
		var a := 1.0 if k < have else (0.85 if k == have else 0.16)
		draw_rect(Rect2(px - 8, r.position.y + 266, 16, 8), Color(col, a))
		if k == have: draw_rect(Rect2(px - 9, r.position.y + 265, 18, 10), Color.WHITE, false, 1.0)
	var role: String = Skills.ROLE.get(id, "")
	if fusion:
		# (sf92) This card completes a fusion: a ribbon over the card, and (sf106) its recipe.
		var f: Dictionary = Skills.FUSIONS[forms]
		var band := Rect2(r.position + Vector2(16, -16), Vector2(CARD.x - 32, 30))
		Ui.panel(self, band, Color(0.12, 0.07, 0.2, 0.98), Color(FUSION_COL, 0.9), 8, 2)
		var label := "SPECIALTY" if forms in Skills.HIVE_PAIRS else "FUSION"
		Ui.centered(self, band.position.x + band.size.x * 0.5, band.position.y + 21, label + "  ·  " + String(f.name), 16, FUSION_COL, true)
		recipe(Vector2(r.position.x + CARD.x * 0.5, r.position.y + 312), forms, id, 1.0)
	elif role != "":
		Ui.centered(self, r.position.x + CARD.x * 0.5, r.position.y + 310, role, 16, Color("a9c2cd"))
	if mobile_mode and armed == i:
		Ui.centered(self, r.position.x + CARD.x * 0.5, r.position.y + CARD.y - 12, "TAP AGAIN TO TAKE", 15, col, true)
	elif not mobile_mode:
		var kc := Rect2(r.position + Vector2(12, CARD.y - 34), Vector2(24, 24))
		Ui.panel(self, kc, Color("12222e"), Color(col, 0.6), 5)
		Ui.centered(self, kc.get_center().x, kc.end.y - 6, "%d" % (i + 1), 16, Color(col, 0.9), true)

## A fusion's recipe, centred on `c`: its two skills' icons, "+", an arrow, the fusion's icon.
## `have` (the card's own skill) is the one this pick adds; the partner is already owned.
func recipe(c: Vector2, forms: String, _have: String, k: float) -> void:
	var f: Dictionary = Skills.FUSIONS[forms]
	var parts: Array = f.parts
	var r := 15.0 * k
	var xs := [-74.0, -26.0, 42.0]
	for j in range(2):
		var pid: String = parts[j]
		var pc := c + Vector2(xs[j] * k, 0)
		var pcol: Color = Skills.KIND_COLORS[Skills.SKILLS[pid].kind]
		draw_circle(pc, r, Color(pcol, 0.16))
		draw_arc(pc, r, 0, TAU, 24, Color(pcol, 0.8), 1.5, true)
		SkillArt.icon(self, pid, pc, r * 0.62, pcol)
	Ui.icon(self, "plus", c + Vector2(-50, 0) * k, 5.0 * k, Ui.SUB)
	Ui.icon(self, "arrow", c + Vector2(8, 0) * k, 7.0 * k, FUSION_COL)
	var fc := c + Vector2(xs[2] * k + 8.0 * k, 0)
	draw_circle(fc, r * 1.25, Color(FUSION_COL, 0.2))
	draw_arc(fc, r * 1.25, 0, TAU, 28, FUSION_COL, 2.0, true)
	SkillArt.icon(self, forms, fc, r * 0.8, FUSION_COL)

## How the detail panel lays out a card's text: the largest size (18 → 15 px) at which it all fits
## in DETAIL_MAX; h is the text's height (the panel adds 26).
func detail_layout(id: String) -> Dictionary:
	var body: String = build.describe(id)
	var forms: String = build.completes(id)
	var text_w := DETAIL.size.x - 44.0
	var fusion_w := text_w - 150.0
	var fusion_text := ""
	if not forms.is_empty(): fusion_text = String(Skills.FUSIONS[forms].name) + ": " + String(Skills.FUSIONS[forms].text)
	if forms in Skills.HIVE_PAIRS: fusion_text += " Your only specialty this run."
	var fsize := 18
	var h := 0.0
	while true:
		h = Ui.font().get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, text_w, fsize).y
		if fusion_text != "": h += 12.0 + maxf(30.0, Ui.font().get_multiline_string_size(fusion_text, HORIZONTAL_ALIGNMENT_LEFT, fusion_w, fsize).y)
		if h + 26.0 <= DETAIL_MAX or fsize <= 15: break
		fsize -= 1
	return {"body": body, "forms": forms, "fusion": fusion_text, "w": text_w, "fw": fusion_w, "size": fsize, "h": h}

## (sf98) The selected card's full text (and its fusion's) in a panel under the cards. (sf106) It
## grows to fit the text, so nothing is clipped; a fusion gets its own line, with its recipe.
func draw_detail() -> void:
	if mobile_mode and armed < 0: return
	var i := clampi(armed if mobile_mode else focus, 0, choices.size() - 1)
	var id: String = choices[i]
	var col: Color = Skills.KIND_COLORS[Skills.SKILLS[id].kind]
	var lay := detail_layout(id)
	var body: String = lay.body
	var forms: String = lay.forms
	var fusion_text: String = lay.fusion
	var text_w: float = lay.w
	var fusion_w: float = lay.fw
	var fsize: int = lay.size
	var h: float = lay.h
	var d := Rect2(DETAIL.position, Vector2(DETAIL.size.x, maxf(DETAIL.size.y, h + 26.0)))
	d.position.y += (1.0 - smoothstep(0.1, 0.35, clock)) * 30.0
	Ui.panel(self, d, Color(0.03, 0.07, 0.1, 0.96), Color(col, 0.35), 10)
	draw_rect(Rect2(d.position + Vector2(0, 8), Vector2(5, d.size.y - 16)), col)
	var asc := Ui.font().get_ascent(fsize)
	draw_multiline_string(Ui.font(), d.position + Vector2(22, 13 + asc), body, HORIZONTAL_ALIGNMENT_LEFT, text_w, fsize, -1, Color("dceaf0"))
	if fusion_text != "":
		var y := d.position.y + 13 + Ui.font().get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, text_w, fsize).y + 12.0
		recipe(Vector2(d.position.x + 30 + 66, y + 14), forms, id, 0.8)
		draw_multiline_string(Ui.font(), Vector2(d.position.x + 22 + 150, y + asc), fusion_text, HORIZONTAL_ALIGNMENT_LEFT, fusion_w, fsize, -1, FUSION_COL)

func text(at: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func centered(at: Vector2, value: String, size: int, color: Color) -> void:
	var w := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	text(at - Vector2(w * 0.5, 0), value, size, color)

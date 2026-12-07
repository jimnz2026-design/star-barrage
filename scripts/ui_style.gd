extends RefCounted
## (sf106) The menu style shared by the home screen, results, loadout, close-up, skill cards and
## HUD: one palette, one button language, one set of icons, badges and rings.
##
##   Solid mint      the primary action on a screen (LAUNCH, RESUME, CONTINUE, EQUIP)
##   Dark + outline  secondary actions (NEW EXPEDITION, SAVE & EXIT, BACK, the navigation)
##   Gold            currency only (shards, prices)       Violet  fusions
##   Red             danger                                Mint    owned / equipped / healthy
## Colour always comes with an icon or a word. Corners: 12 px on buttons and cards, 8 px on
## badges. Type: 30+ titles, 20–24 values, 16–18 labels; nothing under 15 px on a menu.
const Pal = preload("res://scripts/palette.gd")

const BG := Color("07131e")
const CARD := Color(0.045, 0.1, 0.145, 0.94)
const CARD_HI := Color(0.07, 0.16, 0.21, 0.97)
const LINE := Color("274551")
const OUTLINE := Color("3f6f7e")
const MINT := Color("8ee6d8")
const MINT_INK := Color("071820")
const TEXT := Color("e0edf4")
## Secondary text: lighter than the old 6e9ca9 so 15–16 px labels stay readable on a phone.
const SUB := Color("93b4c2")
const FAINT := Color("5f8191")
const GOLD := Color("f3d27a")
const VIOLET := Color("e8c8ff")
const DANGER := Color("ff6a5e")
const RADIUS := 12

static var _bold: FontVariation = null
static var _box := StyleBoxFlat.new()

## The game's font, heavier: titles, values and primary buttons.
static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.55
	return _bold

static func font() -> Font:
	return ThemeDB.fallback_font

## --- buttons -------------------------------------------------------------------------------------
## kind: "primary" (solid mint), "secondary" (dark, outlined), "selected" (a chosen tab or row),
## "quiet" (dark, faint outline: list rows), "ghost" (no fill: drawn-over tiles).
static func style_button(b: Button, kind: String = "secondary", font_size: int = 20) -> void:
	b.add_theme_font_size_override("font_size", font_size)
	if kind == "primary": b.add_theme_font_override("font", bold())
	var ink := MINT_INK if kind == "primary" else TEXT
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_disabled_color", Color(MINT_INK, 0.55) if kind == "primary" else Color(SUB, 0.45))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, button_box(kind, state))

static func button_box(kind: String, state: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(RADIUS)
	s.anti_aliasing = true
	match kind:
		"primary":
			s.bg_color = MINT
			s.border_color = Color("c8fff6")
			if state == "hover": s.bg_color = MINT.lightened(0.1)
			elif state == "pressed": s.bg_color = MINT.darkened(0.12)
			elif state == "disabled": s.bg_color = Color(MINT, 0.32)
			s.set_border_width_all(2 if state == "focus" else 0)
		"selected":
			s.bg_color = Color("15404a") if state != "pressed" else Color("1b4f5a")
			s.border_color = MINT
			s.set_border_width_all(2)
		"quiet":
			s.bg_color = Color("0d2230") if state not in ["hover", "pressed"] else Color("143240")
			s.border_color = Color(OUTLINE, 0.55) if state != "focus" else MINT
			s.set_border_width_all(1)
		"ghost":
			s.bg_color = Color(0, 0, 0, 0) if state not in ["hover", "pressed"] else Color(1, 1, 1, 0.04)
			s.border_color = Color(0, 0, 0, 0) if state != "focus" else MINT
			s.set_border_width_all(0 if state != "focus" else 2)
		_:
			# Secondary: a dark fill and a clear 2 px outline, so it reads as a button, not a label.
			s.bg_color = Color("0b1d29") if state not in ["hover", "pressed"] else Color("123040")
			s.border_color = Color(MINT, 0.7) if state in ["hover", "focus"] else OUTLINE
			if state == "disabled":
				s.bg_color = Color("0b1a24")
				s.border_color = Color(OUTLINE, 0.4)
			s.set_border_width_all(2)
	return s

## Room on a button's left for an icon drawn over it (UiButton), text then starts after it.
static func pad_left(b: Button, px: float) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s: StyleBox = b.get_theme_stylebox(state)
		if s != null: s.content_margin_left = px

## --- shapes --------------------------------------------------------------------------------------
static func panel(n: CanvasItem, r: Rect2, fill: Color = CARD, border: Color = Color(0, 0, 0, 0), radius: int = RADIUS, width: int = 1) -> void:
	_box.bg_color = fill
	_box.border_color = border
	_box.set_border_width_all(width if border.a > 0.0 else 0)
	_box.set_corner_radius_all(radius)
	_box.anti_aliasing = true
	n.draw_style_box(_box, r)

static func text(n: CanvasItem, at: Vector2, s: String, size: int, col: Color, heavy: bool = false) -> void:
	n.draw_string(bold() if heavy else font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func width(s: String, size: int, heavy: bool = false) -> float:
	return (bold() if heavy else font()).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func centered(n: CanvasItem, x: float, y: float, s: String, size: int, col: Color, heavy: bool = false) -> void:
	text(n, Vector2(x - width(s, size, heavy) * 0.5, y), s, size, col, heavy)

static func right(n: CanvasItem, x: float, y: float, s: String, size: int, col: Color, heavy: bool = false) -> void:
	text(n, Vector2(x - width(s, size, heavy), y), s, size, col, heavy)

## A small rounded badge (EQUIPPED, NEW, +290 …) with an optional icon; returns its width.
## filled: a tinted fill; otherwise an outline only.
static func badge(n: CanvasItem, at: Vector2, s: String, col: Color, size: int = 15, glyph: String = "", filled: bool = true) -> float:
	var iw := 0.0 if glyph == "" else size * 1.15
	var w := width(s, size, true) + 20.0 + iw
	var h := size + 13.0
	var r := Rect2(at, Vector2(w, h))
	panel(n, r, Color(col, 0.16) if filled else Color(0.02, 0.06, 0.09, 0.7), Color(col, 0.85), 8, 1)
	if glyph != "": icon(n, glyph, at + Vector2(10.0 + iw * 0.4, h * 0.5), size * 0.42, col)
	text(n, at + Vector2(10.0 + iw, h * 0.5 + size * 0.36), s, size, col, true)
	return w

## A round count badge (missiles, laser charges): the same on the HUD and the touch buttons.
static func count_badge(n: CanvasItem, at: Vector2, value: int, col: Color, radius: float = 16.0) -> void:
	var empty := value <= 0
	n.draw_circle(at, radius, Color("07111f"))
	n.draw_arc(at, radius, 0, TAU, 28, Color(col, 0.4 if empty else 1.0), 2.0, true)
	var s := str(value)
	var size := int(radius * 1.25)
	centered(n, at.x, at.y + size * 0.36, s, size, Color(col, 0.45 if empty else 1.0), true)

## A cooldown ring: the arc fills clockwise from the top as it recharges (frac 0 → 1).
static func cooldown_ring(n: CanvasItem, at: Vector2, radius: float, frac: float, col: Color, w: float = 4.0) -> void:
	n.draw_arc(at, radius, 0, TAU, 40, Color(col, 0.18), w, true)
	if frac > 0.0: n.draw_arc(at, radius, -PI * 0.5, -PI * 0.5 + TAU * clampf(frac, 0.0, 1.0), 40, col, w, true)

## The five sectors of an expedition: cleared (mint, ticked), next (ringed), still to come.
static func sector_strip(n: CanvasItem, left: Vector2, span: float, cleared: int, next_sector: int, total: int = 5, radius: float = 14.0) -> void:
	var step := span / float(total - 1)
	for i in range(total - 1):
		var a := left + Vector2(i * step + radius, 0)
		var b := left + Vector2((i + 1) * step - radius, 0)
		# Mint from each cleared sector on to the next.
		n.draw_line(a, b, MINT if i + 1 <= cleared else Color(OUTLINE, 0.8), 3.0, true)
	for i in range(total):
		var c := left + Vector2(i * step, 0)
		var no := i + 1
		if no <= cleared:
			n.draw_circle(c, radius, MINT)
			icon(n, "check", c, radius * 0.55, MINT_INK)
		elif no == next_sector:
			n.draw_circle(c, radius, Color("0d2a33"))
			n.draw_arc(c, radius, 0, TAU, 32, MINT, 3.0, true)
			centered(n, c.x, c.y + 6, str(no), 16, MINT, true)
		else:
			n.draw_circle(c, radius, Color("0b1d29"))
			n.draw_arc(c, radius, 0, TAU, 32, Color(OUTLINE, 0.9), 2.0, true)
			centered(n, c.x, c.y + 6, str(no), 16, SUB, true)

## --- icons: drawn at any size, centred on `c`, `s` = half size ----------------------------------
static func icon(n: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.6, s * 0.18)
	var u := s / 10.0
	match id:
		"play":
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -9) * u, c + Vector2(9, 0) * u, c + Vector2(-6, 9) * u]), col)
		"resume":
			n.draw_rect(Rect2(c + Vector2(-10, -8) * u, Vector2(3.5, 16) * u), col)
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -9) * u, c + Vector2(10, 0) * u, c + Vector2(-3, 9) * u]), col)
		"plus":
			n.draw_line(c + Vector2(-8, 0) * u, c + Vector2(8, 0) * u, col, w * 1.2)
			n.draw_line(c + Vector2(0, -8) * u, c + Vector2(0, 8) * u, col, w * 1.2)
		"check":
			n.draw_polyline(PackedVector2Array([c + Vector2(-8, 0) * u, c + Vector2(-2.5, 6) * u, c + Vector2(8, -6) * u]), col, w * 1.4, true)
		"arrow":
			n.draw_line(c + Vector2(-9, 0) * u, c + Vector2(7, 0) * u, col, w * 1.2, true)
			n.draw_polyline(PackedVector2Array([c + Vector2(1, -7) * u, c + Vector2(8, 0) * u, c + Vector2(1, 7) * u]), col, w * 1.2, true)
		"back":
			n.draw_polyline(PackedVector2Array([c + Vector2(4, -8) * u, c + Vector2(-4, 0) * u, c + Vector2(4, 8) * u]), col, w * 1.3, true)
		"settings":
			n.draw_arc(c, 6.5 * u, 0, TAU, 24, col, w * 1.3, true)
			for k in range(8):
				var d := Vector2.from_angle(k * TAU / 8.0)
				n.draw_line(c + d * 7.0 * u, c + d * 10.0 * u, col, w * 1.6)
			n.draw_circle(c, 2.4 * u, col)
		"loadout":
			# A spanner over a hull plate.
			n.draw_line(c + Vector2(-7, 7) * u, c + Vector2(4, -4) * u, col, w * 1.5, true)
			n.draw_arc(c + Vector2(6, -6) * u, 4.0 * u, PI * 0.9, PI * 2.6, 14, col, w * 1.3, true)
			n.draw_circle(c + Vector2(-7.5, 7.5) * u, 2.2 * u, col)
		"map":
			# A planet and its ring.
			n.draw_circle(c, 5.5 * u, Color(col, 0.35))
			n.draw_arc(c, 5.5 * u, 0, TAU, 24, col, w, true)
			n.draw_set_transform(c, -0.35, Vector2(1.0, 0.36))
			n.draw_arc(Vector2.ZERO, 10.0 * u, 0, TAU, 32, col, w / 0.7, true)
			n.draw_set_transform(Vector2.ZERO)
		"armory":
			# Two rockets in a rack.
			for k in [-1, 1]:
				var o := c + Vector2(0, k * 4.5) * u
				n.draw_colored_polygon(PackedVector2Array([o + Vector2(10, 0) * u, o + Vector2(5, -2.5) * u, o + Vector2(-7, -2.5) * u, o + Vector2(-7, 2.5) * u, o + Vector2(5, 2.5) * u]), col)
				n.draw_colored_polygon(PackedVector2Array([o + Vector2(-7, -2.5) * u, o + Vector2(-10, -4.5) * u, o + Vector2(-10, 4.5) * u, o + Vector2(-7, 2.5) * u]), Color(col, 0.6))
		"tower":
			for k in range(3):
				var wk := (9.0 - k * 2.5) * u
				n.draw_rect(Rect2(c + Vector2(-wk, (4 - k * 6.0) * u), Vector2(wk * 2.0, 5.0 * u)), Color(col, 0.45 + k * 0.25))
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12) * u, c + Vector2(3, -8) * u, c + Vector2(-3, -8) * u]), col)
		"daily":
			# A calendar page with a star.
			n.draw_rect(Rect2(c + Vector2(-9, -7) * u, Vector2(18, 16) * u), col, false, w)
			n.draw_rect(Rect2(c + Vector2(-9, -7) * u, Vector2(18, 4) * u), col)
			star(n, c + Vector2(0, 3) * u, 4.5 * u, col)
		"shard":
			Pal.shard(n, c, s)
		"missile":
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0) * u, c + Vector2(4, -3) * u, c + Vector2(-6, -3) * u, c + Vector2(-6, 3) * u, c + Vector2(4, 3) * u]), col)
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -3) * u, c + Vector2(-10, -7) * u, c + Vector2(-8, 0) * u, c + Vector2(-10, 7) * u, c + Vector2(-6, 3) * u]), Color(col, 0.65))
		"laser":
			n.draw_line(c + Vector2(-9, 0) * u, c + Vector2(10, 0) * u, Color(col, 0.35), 6.0 * u)
			n.draw_line(c + Vector2(-6, 0) * u, c + Vector2(10, 0) * u, col, 2.5 * u)
			for k in range(4):
				var ray := Vector2.from_angle(PI * 0.25 + k * PI * 0.5) * 4.5 * u
				n.draw_line(c + Vector2(-8, 0) * u - ray, c + Vector2(-8, 0) * u + ray, col, w)
		"dash":
			for k in range(3):
				var x := -8.0 + k * 6.0
				n.draw_polyline(PackedVector2Array([c + Vector2(x, -6) * u, c + Vector2(x + 5, 0) * u, c + Vector2(x, 6) * u]), Color(col, 0.45 + k * 0.27), w * 1.2, true)
		"bomb":
			# (sf109) The blast bomb: a round charge with a lit fuse and a star burst.
			n.draw_circle(c + Vector2(-1, 2) * u, 7.0 * u, col)
			n.draw_circle(c + Vector2(-3.5, -0.5) * u, 2.2 * u, Color(1, 1, 1, 0.45 * col.a))
			n.draw_line(c + Vector2(3, -3) * u, c + Vector2(6, -7) * u, col, w * 1.2, true)
			for k in range(4):
				var ray := Vector2.from_angle(k * PI * 0.5 + PI * 0.25) * 3.0 * u
				n.draw_line(c + Vector2(7.5, -8.5) * u - ray, c + Vector2(7.5, -8.5) * u + ray, col, w)
		"shield":
			# (sf109) The ARMORY's shield: a bubble round a small ship.
			n.draw_arc(c, 8.5 * u, 0, TAU, 28, col, w * 1.2, true)
			n.draw_circle(c, 8.0 * u, Color(col, 0.18))
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(5, 0) * u, c + Vector2(-4, -3.5) * u, c + Vector2(-2, 0) * u, c + Vector2(-4, 3.5) * u]), col)
		"pause":
			for k in [-1, 1]: n.draw_rect(Rect2(c + Vector2(k * 4.0 - 2.0, -7) * u, Vector2(4, 14) * u), col)
		"hull":
			# A shield crest (the hull's health).
			var pts := PackedVector2Array([c + Vector2(0, -9) * u, c + Vector2(8, -6) * u, c + Vector2(7, 3) * u, c + Vector2(0, 10) * u, c + Vector2(-7, 3) * u, c + Vector2(-8, -6) * u])
			n.draw_colored_polygon(pts, Color(col, 0.3))
			pts.append(pts[0])
			n.draw_polyline(pts, col, w, true)
		"weapon":
			n.draw_rect(Rect2(c + Vector2(-9, -4) * u, Vector2(11, 8) * u), col)
			n.draw_rect(Rect2(c + Vector2(2, -2) * u, Vector2(8, 4) * u), Color(col, 0.8))
			n.draw_circle(c + Vector2(10, 0) * u, 1.8 * u, Color.WHITE)
		"utility":
			n.draw_line(c + Vector2(0, 8) * u, c + Vector2(0, -2) * u, col, w * 1.2)
			n.draw_arc(c + Vector2(0, -2) * u, 5.0 * u, PI * 1.15, PI * 1.85, 12, col, w, true)
			n.draw_arc(c + Vector2(0, -2) * u, 8.5 * u, PI * 1.2, PI * 1.8, 12, Color(col, 0.6), w, true)
			n.draw_circle(c + Vector2(0, -2) * u, 1.8 * u, col)
		"cube":
			# 3D VIEW: an isometric cube.
			var t := c + Vector2(0, -9) * u
			var l := c + Vector2(-8, -4.5) * u
			var r := c + Vector2(8, -4.5) * u
			var m := c
			var bl := c + Vector2(-8, 4.5) * u
			var br := c + Vector2(8, 4.5) * u
			var b := c + Vector2(0, 9) * u
			n.draw_polyline(PackedVector2Array([t, r, br, b, bl, l, t]), col, w, true)
			n.draw_polyline(PackedVector2Array([l, m, r]), col, w, true)
			n.draw_line(m, b, col, w, true)
		"companion":
			for off in [Vector2(-3, -4), Vector2(4, 4)]:
				n.draw_colored_polygon(PackedVector2Array([c + (off + Vector2(6, 0)) * u, c + (off + Vector2(-5, -3.5)) * u, c + (off + Vector2(-3, 0)) * u, c + (off + Vector2(-5, 3.5)) * u]), col)
		"lock":
			Pal.padlock(n, c, s * 1.4, col)
		"fire":
			# TEST FIRE: a muzzle burst.
			for k in range(6):
				var d := Vector2.from_angle(k * TAU / 6.0)
				n.draw_line(c + d * 3.0 * u, c + d * 9.0 * u, col, w, true)
			n.draw_circle(c, 2.5 * u, col)
		"star":
			star(n, c, 9.0 * u, col)
		"rush":
			# (sf116) A stopwatch: the BOSS RUSH.
			n.draw_arc(c + Vector2(0, 1.5) * u, 8.0 * u, 0, TAU, 20, col, w)
			n.draw_line(c + Vector2(0, -6.5) * u, c + Vector2(0, -9.5) * u, col, w * 1.3)
			n.draw_line(c + Vector2(-2.5, -10) * u, c + Vector2(2.5, -10) * u, col, w * 1.3)
			n.draw_line(c + Vector2(0, 1.5) * u, c + Vector2(3.5, -2.5) * u, col, w * 1.2)
		"ice":
			# (sf135) The ice bomb: a six-armed snowflake.
			for k in range(3):
				var d := Vector2.from_angle(k * PI / 3.0 + PI / 2.0) * 9.0 * u
				n.draw_line(c - d, c + d, col, w, true)
				for sgn in [-1.0, 1.0]:
					var tip: Vector2 = c + d * 0.6 * sgn
					var side := d.normalized().rotated(PI / 2.0) * 2.6 * u
					n.draw_line(tip, tip + d.normalized() * 2.6 * u * sgn + side, col, w * 0.8, true)
					n.draw_line(tip, tip + d.normalized() * 2.6 * u * sgn - side, col, w * 0.8, true)
		"heart":
			# (sf134) DONATE.
			n.draw_circle(c + Vector2(-4, -3) * u, 4.6 * u, col)
			n.draw_circle(c + Vector2(4, -3) * u, 4.6 * u, col)
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(-8.4, -1.6) * u, c + Vector2(8.4, -1.6) * u, c + Vector2(0, 8.5) * u]), col)
		"trophy":
			# (sf132) A cup: ACHIEVEMENTS.
			n.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -9) * u, c + Vector2(7, -9) * u, c + Vector2(6, -3) * u, c + Vector2(2, 2) * u, c + Vector2(-2, 2) * u, c + Vector2(-6, -3) * u]), col)
			n.draw_arc(c + Vector2(-7, -5) * u, 3.2 * u, PI * 0.5, PI * 1.5, 8, col, w)
			n.draw_arc(c + Vector2(7, -5) * u, 3.2 * u, -PI * 0.5, PI * 0.5, 8, col, w)
			n.draw_rect(Rect2(c + Vector2(-1.2, 2) * u, Vector2(2.4, 4) * u), col)
			n.draw_rect(Rect2(c + Vector2(-5, 6) * u, Vector2(10, 3) * u), col)
		_:
			n.draw_circle(c, 5.0 * u, col)

static func star(n: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in range(10):
		pts.append(c + Vector2.from_angle(-PI * 0.5 + k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
	n.draw_colored_polygon(pts, col)

## --- safe area -----------------------------------------------------------------------------------
## How far a phone's cutouts and rounded corners reach into the 1280×720 picture, in its pixels
## (left, top, right, bottom). The picture keeps its 16:9 shape, so on most phones the bars at its
## sides already hold the cutout and this is all zero; desktop is always zero.
static func safe_insets(vp: Viewport) -> Vector4:
	if not OS.has_feature("mobile") or vp == null: return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0.0 or win.y <= 0.0: return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var k := minf(win.x / 1280.0, win.y / 720.0)
	var origin := (win - Vector2(1280, 720) * k) * 0.5
	var pic := Rect2(origin, Vector2(1280, 720) * k)
	return Vector4(maxf(0.0, safe.position.x - pic.position.x) / k, maxf(0.0, safe.position.y - pic.position.y) / k,
		maxf(0.0, pic.end.x - safe.end.x) / k, maxf(0.0, pic.end.y - safe.end.y) / k)

extends Button
## (sf106) A menu button with an icon (ui_style.gd) at its left, and optionally a second, smaller
## line under its label (e.g. a part's state, the daily run's status). Its look comes from
## Ui.style_button; it draws only when Godot redraws it (hover, press, text change).
const Ui = preload("res://scripts/ui_style.gd")
var glyph := ""
var glyph_col := Color("e0edf4")
var glyph_size := 11.0
## The icon just left of a centred label (otherwise it sits in the left margin).
var centre_glyph := false
## A second line (drawn by this button, under its text, left-aligned with it).
var sub := ""
var sub_col := Color("93b4c2")
## A thumbnail drawn at the left instead of an icon (Texture2D), its box, and a fallback drawer.
var thumb: Texture2D = null
var thumb_box := Rect2()
var thumb_draw: Callable

func _draw() -> void:
	var h := size.y
	if thumb != null:
		draw_texture_rect(thumb, _fit(thumb, thumb_box), false)
	elif thumb_draw.is_valid():
		thumb_draw.call(self, thumb_box)
	if glyph != "":
		var left := get_theme_stylebox("normal").content_margin_left
		var cx := maxf(glyph_size + 14.0, left * 0.5) if left > 0.0 else glyph_size + 14.0
		if centre_glyph:
			var tw := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
			cx = left + (size.x - left - tw) * 0.5 - 12.0 - glyph_size
		Ui.icon(self, glyph, Vector2(cx, h * 0.5), glyph_size, Color(glyph_col, 0.5 if disabled else 1.0))
	if sub != "":
		var left2 := get_theme_stylebox("normal").content_margin_left
		Ui.text(self, Vector2(left2, h * 0.5 + 22.0), sub, 16, Color(sub_col, 0.6 if disabled else 1.0))

## The texture's size fitted (kept in proportion) and centred in `box`.
static func _fit(t: Texture2D, box: Rect2) -> Rect2:
	var s := Vector2(t.get_size())
	var k := minf(box.size.x / s.x, box.size.y / s.y)
	var d := s * k
	return Rect2(box.position + (box.size - d) * 0.5, d)

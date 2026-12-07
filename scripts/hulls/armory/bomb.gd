extends "res://scripts/hulls/look.gd"
## (sf148; sf135, sf135b) The ARMORY's blast bomb: where the next would land (a faint ring while one
## is aboard); each bomb in the air — a round iron bomb in the hull's missile paint (band and cap),
## tumbling over its arc, its fuse burning down, a shadow sliding along the ground under it and its
## landing ring tightening; the smoke puffs; then the blast: a white flash and a shockwave, the
## fireball (draw_fireball, on the game's blast_layer, coloured by the hull's missile flame through
## its shader) and a scorch fading under the smoke. Its debris sparks burn in flame().
const BALL = preload("res://assets/bomb-ball.png")
const BLAST = preload("res://assets/bomb-blast.png")
const IRON := Color(0.17, 0.18, 0.22)
const FRAMES := 16

## The hull's fire (the bomb's debris, its lob's flash).
func flame() -> Color:
	return Color(hull.missile_paint().flame)

func draw(g) -> void:
	var paint: Dictionary = hull.missile_paint()
	# (sf144) Its rings, puffs, shadow and flashes go into one batch (bfx) each side of the
	# bomb's sprite: a bomb in the air was ~50 draw calls, one per circle and ring.
	var b = g.bfx
	if g.bombs > 0 and g.state == "playing" and g.hull_hp > 0 and g.bomb_throws.is_empty():
		var aim: Vector2 = g.bomb_target()
		b.draw_arc(aim, g.bomb_radius(), 0, TAU, 48, Color(g.BOMB_COL, 0.13), 1.5)
		b.draw_arc(aim, 9.0, 0, TAU, 12, Color(g.BOMB_COL, 0.3), 1.5)
	# Scorches first (under everything of the blast).
	for bl in g.bomb_blasts:
		var age: float = bl.age
		var sk := clampf(age / 0.15, 0.0, 1.0) * (1.0 - clampf((age - g.BLAST_TIME) / g.BLAST_SCORCH, 0.0, 1.0))
		b.draw_set_transform(bl.p + Vector2(0, g.bomb_radius() * 0.35), 0.0, Vector2(1.0, 0.38))
		b.draw_circle(Vector2.ZERO, g.bomb_radius() * 0.8, Color(0.08, 0.05, 0.04, 0.35 * sk))
		b.draw_circle(Vector2.ZERO, g.bomb_radius() * 0.5, Color(0.05, 0.03, 0.02, 0.35 * sk))
		b.draw_set_transform(Vector2.ZERO)
	for pf in g.bomb_puffs:
		# Soft: a faint wide disc and a denser smaller one.
		var k: float = float(pf.age) / float(pf.life)
		var a := (1.0 - k) * minf(1.0, k * 6.0)
		var r := float(pf.r) * (0.6 + 1.1 * k)
		b.draw_circle(pf.p, r, Color(pf.col, 0.16 * a))
		b.draw_circle(pf.p, r * 0.62, Color(pf.col, 0.18 * a))
	for th in g.bomb_throws:
		var k: float = clampf(float(th.t) / g.BOMB_FLIGHT, 0.0, 1.0)
		var to: Vector2 = th.to
		var ground := (th.from as Vector2).lerp(to, k)
		var height := 4.0 * k * (1.0 - k)
		# Its landing ring tightens as it comes down.
		b.draw_arc(to, g.bomb_radius() * (1.0 - 0.12 * k), 0, TAU, 48, Color(g.BOMB_COL, 0.2 + 0.5 * k), 2.0 + 2.0 * k)
		b.draw_circle(to, g.bomb_radius(), Color(g.BOMB_COL, 0.04 + 0.1 * k))
		b.draw_arc(to, 14.0 + 10.0 * (1.0 - k), 0, TAU, 16, Color(g.BOMB_COL, 0.4 + 0.5 * k), 2.0)
		# Its shadow on the ground under it.
		b.draw_set_transform(ground + Vector2(0, 26), 0.0, Vector2(1.0, 0.35))
		b.draw_circle(Vector2.ZERO, 16.0 * (1.0 - 0.35 * height), Color(0, 0, 0, 0.3 * (1.0 - 0.5 * height)))
		b.draw_set_transform(Vector2.ZERO)
		# The bomb: shell (iron with a touch of the hull's paint), band, cap; it tumbles.
		var at: Vector2 = g.bomb_at(th)
		var sc: float = g.bomb_scale(th)
		var spin: float = th.spin
		var fuse0: Vector2 = at + g.FUSE_BASE.rotated(spin) * sc
		var tip: Vector2 = at + g.fuse_tip(th)
		var mid: Vector2 = (fuse0 + tip) * 0.5 + Vector2(4, 2).rotated(spin) * sc
		b.draw_polyline(PackedVector2Array([fuse0, mid, tip]), Color(0.78, 0.66, 0.45), 2.6 * sc + 0.6)
		b.flush(g)
		g.draw_set_transform(at, spin, Vector2(sc, sc))
		var box := Rect2(Vector2(-30, -36), Vector2(64, 64))
		g.draw_texture_rect_region(BALL, box, Rect2(0, 0, 64, 64), IRON.lerp(Color(paint.body), 0.4).lerp(Color.WHITE, 0.25))
		g.draw_texture_rect_region(BALL, box, Rect2(64, 0, 64, 64), Color(paint.band).lerp(Color.WHITE, 0.2))
		g.draw_texture_rect_region(BALL, box, Rect2(128, 0, 64, 64), Color(paint.nose).lerp(Color(0.85, 0.7, 0.35), 0.35))
		g.draw_set_transform(Vector2.ZERO)
		var flick := 0.75 + 0.25 * sin(g.elapsed * 47.0 + float(th.t) * 13.0)
		b.draw_circle(tip, 7.0 * flick * sc + 2.0, Color(paint.flame, 0.45))
		b.draw_circle(tip, 3.2 * flick * sc + 1.0, Color(paint.hot))
	# The blasts' flash and shockwave (the fireball itself is on blast_layer, over the monsters).
	for bl in g.bomb_blasts:
		var age: float = bl.age
		if age > g.BLAST_TIME: continue
		var p: Vector2 = bl.p
		var fl := 1.0 - clampf(age / 0.14, 0.0, 1.0)
		if fl > 0.0: b.draw_circle(p, g.bomb_radius() * (0.5 + 0.6 * (1.0 - fl)), Color(Color(paint.hot), 0.85 * fl))
		var wave := clampf(age / 0.45, 0.0, 1.0)
		if wave < 1.0:
			var wr: float = g.bomb_radius() * (0.35 + 1.05 * (1.0 - pow(1.0 - wave, 2.0)))
			b.draw_arc(p, wr, 0, TAU, 64, Color(1, 1, 1, 0.55 * (1.0 - wave)), 10.0 * (1.0 - wave) + 1.5)
			b.draw_arc(p, wr * 0.93, 0, TAU, 64, Color(Color(paint.flame), 0.5 * (1.0 - wave)), 5.0 * (1.0 - wave) + 1.0)
	b.flush(g)

## (sf135b) The fireball's shader: the sheet's red channel is heat, green the smoke's shading; it
## maps them onto the hull's missile flame (hot core, flame, its dark edge, smoke tinted by it).
const BLAST_SHADER := """
shader_type canvas_item;
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.7, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform vec4 deep : source_color = vec4(0.5, 0.15, 0.05, 1.0);
uniform vec4 smoke : source_color = vec4(0.2, 0.18, 0.18, 1.0);
void fragment() {
	vec4 s = texture(TEXTURE, UV);
	float h = s.r;
	float sh = s.g * 1.6;
	vec3 c = smoke.rgb * sh;
	if (h > 0.66) c = mix(mid.rgb, hot.rgb, (h - 0.66) / 0.34);
	else if (h > 0.3) c = mix(deep.rgb, mid.rgb, (h - 0.3) / 0.36);
	else if (h > 0.12) c = mix(smoke.rgb * sh, deep.rgb, (h - 0.12) / 0.18);
	COLOR = vec4(c, s.a * COLOR.a);
}
"""
static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BLAST_SHADER
	m.shader = sh
	return m

## The fireball's colours from the hull's missiles (set when the hull changes).
func paint_material(m: ShaderMaterial) -> void:
	var paint: Dictionary = hull.missile_paint()
	var key := str(paint.flame) + str(paint.hot)
	if m.get_meta("paint", "") == key: return
	m.set_meta("paint", key)
	var fl := Color(paint.flame)
	m.set_shader_parameter("hot", Color(paint.hot))
	m.set_shader_parameter("mid", fl)
	m.set_shader_parameter("deep", Color(fl.r * 0.55, fl.g * 0.35, fl.b * 0.35).lerp(fl * 0.5, 0.4))
	m.set_shader_parameter("smoke", Color(0.2, 0.18, 0.18).lerp(fl, 0.1))

## The fireballs, on n (the game's blast_layer, its material the shader above): frames of the sheet.
func draw_fireball(n: CanvasItem, g) -> void:
	if g.bomb_blasts.is_empty(): return
	paint_material(n.material as ShaderMaterial)
	var cell := BLAST.get_width() / 4.0
	for bl in g.bomb_blasts:
		var age: float = bl.age
		if age >= g.BLAST_TIME: continue
		var f := mini(FRAMES - 1, int(age / g.BLAST_TIME * FRAMES))
		var size: float = g.bomb_radius() * 2.4
		var src := Rect2((f % 4) * cell, (f / 4) * cell, cell, cell)
		n.draw_texture_rect_region(BLAST, Rect2(bl.p - Vector2(size, size) * 0.5, Vector2(size, size)), src)

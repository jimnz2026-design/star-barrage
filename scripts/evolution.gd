extends RefCounted
const FlatMesh = preload("res://scripts/flat_mesh.gd")
## Bosses evolve sector by sector. Painted growths (spikes, horns, crystal clusters) sprout on
## their bodies, glows shift colour, and in sector 5 each boss reaches its final form: the last
## growths burst out with a flash just after its entrance, an aura surrounds it and it gains a
## signature attack. Growth lists are arrays of [x, y, angle_deg, size, from_stage, piece, flip]
## in the part's own coordinates; piece is "spike", "horn" or "cluster".
const SPIKE := {
	"chitin": preload("res://assets/evo-spike-chitin.png"),
	"bone": preload("res://assets/evo-spike-bone.png"),
	"gold": preload("res://assets/evo-spike-gold.png"),
	"steel": preload("res://assets/evo-spike-steel.png"),
	"obsidian": preload("res://assets/evo-spike-obsidian.png"),
}
const HORN := {
	"chitin": preload("res://assets/evo-horn-chitin.png"),
	"bone": preload("res://assets/evo-horn-bone.png"),
	"gold": preload("res://assets/evo-horn-gold.png"),
	"steel": preload("res://assets/evo-horn-steel.png"),
	"obsidian": preload("res://assets/evo-horn-obsidian.png"),
}
const CLUSTER := {
	"magma": preload("res://assets/evo-cluster-magma.png"),
	"prism": preload("res://assets/evo-cluster-prism.png"),
}
## How long the final-form growths take to burst out once the sector-5 boss has arrived.
const SPROUT_TIME := 1.2
## Final-form names shown in sector 5.
const FINAL_NAMES := ["ELDER WARDEN", "ABYSSAL BLOATMAW", "GRAND ORRERY", "HARVESTER TITAN", "VEILWING", "MIRROR OVERMIND", "MAGMA TITAN", "ABSOLUTE ZERO", "DEEP SOVEREIGN", "SOLAR PHOENIX", "OMEGA COLOSSUS", "ANCIENT RIMETUSK", "THORN EMPRESS", "KEELSAW PRIME", "HIGH CANTOR", "SOVEREIGN KILNRAY", "ELDER STRIX", "INFERNO DJINN"]

## 0 in sector 1 rising to 1 in sector 5.
static func level(stage: int) -> float:
	return clampf((stage - 1) / 4.0, 0.0, 1.0)

## Growth of the final-form pieces: 0 until the boss has arrived, then up to 1 over SPROUT_TIME.
static func sprout(evolve_age: float) -> float:
	return smoothstep(0.0, SPROUT_TIME, evolve_age) if evolve_age >= 0.0 else 0.0

static func texture(piece: String, family: String) -> Texture2D:
	if piece == "horn": return HORN[family]
	if piece == "cluster": return CLUSTER[family]
	return SPIKE[family]

## One growth with its base at `at`, pointing along `angle` (radians) in the frame `xf`.
static func piece(n: CanvasItem, xf: Transform2D, tex: Texture2D, at: Vector2, angle: float, size: float, tint: Color, flip: bool = false) -> void:
	if size <= 0.01: return
	var sz := tex.get_size()
	var m := xf * Transform2D(angle + PI / 2.0, Vector2(-size if flip else size, size), 0.0, at)
	if batching:
		# (sf77) Pieces in a row go out as one textured triangle list per texture, instead of a
		# transform, a texture and a reset each: the same quads, same order.
		if b_tex != tex or b_node != n:
			flush_pieces()
			b_tex = tex
			b_node = n
		var i := b_pts.size()
		var x0 := -sz.x / 2.0
		var y0 := -sz.y + 3.0
		b_pts.append(m * Vector2(x0, y0))
		b_pts.append(m * Vector2(x0 + sz.x, y0))
		b_pts.append(m * Vector2(x0 + sz.x, 3.0))
		b_pts.append(m * Vector2(x0, 3.0))
		b_uvs.append_array(QUAD_UV)
		for _k in range(4): b_cols.append(tint)
		b_idx.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))
		return
	n.draw_set_transform_matrix(m)
	n.draw_texture(tex, Vector2(-sz.x / 2.0, -sz.y + 3.0), tint)
	n.draw_set_transform_matrix(Transform2D.IDENTITY)

const QUAD_UV := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
static var batching := false
static var b_tex: Texture2D = null
static var b_node: CanvasItem = null
static var b_pts := PackedVector2Array()
static var b_uvs := PackedVector2Array()
static var b_cols := PackedColorArray()
static var b_idx := PackedInt32Array()

static func begin_pieces() -> bool:
	if batching: return false
	batching = true
	return true

static func end_pieces(own: bool) -> void:
	if not own: return
	flush_pieces()
	batching = false

static func flush_pieces() -> void:
	if not b_idx.is_empty() and is_instance_valid(b_node):
		# (The quads are already placed: draw them untransformed, and leave the node's transform
		# reset, as piece() always did. sf79: a transform the caller had set, such as the
		# Harvester's pincer, moved its claw spikes.)
		b_node.draw_set_transform_matrix(Transform2D.IDENTITY)
		RenderingServer.canvas_item_add_triangle_array(b_node.get_canvas_item(), b_idx, b_pts, b_cols, b_uvs, PackedInt32Array(), PackedFloat32Array(), b_tex.get_rid())
	b_pts.clear()
	b_uvs.clear()
	b_cols.clear()
	b_idx.clear()
	b_tex = null
	b_node = null

## Draws every growth of `list` unlocked by `stage`. Pieces of the stage reached sprout with
## `grow` (the final-form burst); earlier ones are fully grown. `family` picks the material;
## a cluster piece always uses `crystal`.
## `regrow` scales the spikes alone (they can be shot off and grow back).
static func draw_growths(n: CanvasItem, xf: Transform2D, list: Array, stage: int, family: String, tint: Color, grow: float = 1.0, crystal: String = "magma", scale: float = 1.0, regrow: float = 1.0) -> void:
	var own := begin_pieces()
	draw_growth_list(n, xf, list, stage, family, tint, grow, crystal, scale, regrow)
	end_pieces(own)

static func draw_growth_list(n: CanvasItem, xf: Transform2D, list: Array, stage: int, family: String, tint: Color, grow: float, crystal: String, scale: float, regrow: float) -> void:
	for g in list:
		var from: int = g[4]
		if stage < from: continue
		var kind: String = g[5]
		var amount: float = (grow if from == 5 else 1.0) * (regrow if kind == "spike" else 1.0)
		var tex: Texture2D = texture(kind, crystal if kind == "cluster" else family)
		piece(n, xf, tex, Vector2(g[0], g[1]), deg_to_rad(g[2]), float(g[3]) * scale * amount, tint, g.size() > 6 and bool(g[6]))

## Base points and outward directions of the growths unlocked by `stage` (used by attacks that
## launch from them).
static func tips(list: Array, stage: int, xf: Transform2D, reach: float, piece_kind: String = "spike") -> Array:
	var out := []
	for g in list:
		if stage < int(g[4]) or g[5] != piece_kind: continue
		var base: Vector2 = xf * Vector2(g[0], g[1])
		var dir: Vector2 = (xf.basis_xform(Vector2.from_angle(deg_to_rad(g[2])))).normalized()
		out.append([base + dir * reach * float(g[3]), dir])
	return out

## The final-form aura: slow breathing glow rings and embers drifting up around the boss.
## The aura's soft glow, baked once into a radial gradient (drawing four huge see-through circles
## every frame was the biggest cost of a sector-5 boss fight).
static var aura_glow: GradientTexture2D
static var aura_mesh = null

static func aura_texture() -> GradientTexture2D:
	if aura_glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 0.72, 0.84, 0.94, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.67), Color(1, 1, 1, 0.39), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)])
		aura_glow = GradientTexture2D.new()
		aura_glow.gradient = g
		aura_glow.fill = GradientTexture2D.FILL_RADIAL
		aura_glow.fill_from = Vector2(0.5, 0.5)
		aura_glow.fill_to = Vector2(1.0, 0.5)
		aura_glow.width = 128
		aura_glow.height = 128
	return aura_glow

static func aura(n: CanvasItem, center: Vector2, radius: float, col: Color, clock: float, amount: float) -> void:
	if amount <= 0.01: return
	var breathe := 0.5 + 0.5 * sin(clock * 2.2)
	var r := radius * (1.12 + 0.05 * breathe)
	n.draw_texture_rect(aura_texture(), Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, 0.104 * amount))
	# (The 36 ember dots go out in one batch, sf77: they were 36 separate circles a frame.)
	if aura_mesh == null: aura_mesh = FlatMesh.new()
	for i in range(18):
		var seed := float(i) * 1.618
		var life := fposmod(clock * (0.35 + 0.05 * (i % 5)) + seed, 1.0)
		var a := seed * 2.39996
		var p := center + Vector2(cos(a) * radius * (0.55 + 0.35 * fposmod(seed, 1.0)), sin(a) * radius * 0.6) + Vector2(sin(clock + seed) * 8.0, -life * radius * 0.7)
		var fade := sin(life * PI)
		aura_mesh.dot(p, 2.0 + 2.5 * fade, Color(col, 0.55 * fade * amount))
		aura_mesh.dot(p, 1.2, Color(1, 1, 1, 0.5 * fade * amount))
	aura_mesh.flush(n)

## The flash as the final form bursts out: a white bloom and an expanding ring.
static func burst(n: CanvasItem, center: Vector2, radius: float, col: Color, evolve_age: float) -> void:
	if evolve_age < 0.0 or evolve_age > SPROUT_TIME + 0.6: return
	var t := evolve_age / (SPROUT_TIME + 0.6)
	var ring := radius * (0.4 + 1.6 * t)
	n.draw_arc(center, ring, 0.0, TAU, 48, Color(col, 0.8 * (1.0 - t)), 6.0 * (1.0 - t) + 1.0)
	n.draw_arc(center, ring * 0.8, 0.0, TAU, 48, Color(1, 1, 1, 0.5 * (1.0 - t)), 2.0)
	var bloom := 1.0 - smoothstep(0.0, 0.5, absf(evolve_age - SPROUT_TIME * 0.8))
	n.draw_circle(center, radius * 0.9, Color(1, 1, 1, 0.22 * bloom))

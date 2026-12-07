extends RefCounted
## (sf154, perf: Jim's phone dropped to 41 FPS in a swarm with TESLA RING and WILDFIRE) Every ring
## a frame draws in a hull's family's shape (motif_art.gd ring: WILDFIRE's bursts, REFLECTOR's
## pulse, the Deflector, the cold round the ship, pick and fusion cues) is one MultiMesh instance,
## its ring traced by SHADER, all sent in one command (game.gd ring_layer). Built from triangles in
## the shared batch, a ring cost 30–300 µs of script a frame (about 1 µs a vertex), and a swarm's
## burning deaths could set off a dozen at once; now it is a few native calls each.
## Per ring: the instance transform (centre, scale `reach`), its colour, and custom data
## [radius / reach, half width / reach, motif id + half the empty-centre radius, clock].
const MOTIFS := {"hex": 0, "ripple": 1, "comb": 2, "facets": 3, "ribs": 4, "flame": 5, "circle": 6, "lightning": 7}
## (The clock wraps at 200π: every speed the rings turn or ripple at repeats within it.)
const CLOCK_WRAP := 628.3185307
const SHADER := """
shader_type canvas_item;
varying flat vec4 ring;

void vertex() {
	ring = INSTANCE_CUSTOM;
	// Both rims carry a unit direction. UV.x selects the inner rim. Skip shading
	// the empty middle entirely, particularly when several Wildfire rings overlap.
	float radius = mix(1.009, fract(ring.z) * 2.0, UV.x);
	VERTEX *= radius;
	UV = VERTEX * 0.5 + 0.5;
}

// 1 on a line of half width hw at distance `off` from it (anti-aliased over aa).
float band(float off, float hw, float aa) {
	return 1.0 - smoothstep(hw - aa, hw + aa, abs(off));
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	return length(p - a - ab * h);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float r = ring.x;
	float px = fwidth(d);
	float hw = max(ring.y, px * 0.5);
	float aa = px * 0.75;
	int m = int(ring.z + 0.5);
	float t = ring.w;
	float alpha = 0.0;
	if (m == 0) {
		// Built by people: six panels with gaps between them, turning slowly.
		float s = mod(a - t * 0.4, TAU / 6.0);
		float g = aa / max(d, 1e-3);
		float mask = smoothstep(0.07 - g, 0.07 + g, s) * smoothstep(0.07 - g, 0.07 + g, TAU / 6.0 - s);
		alpha = band(d - r, hw, aa) * mask;
	} else if (m == 1) {
		// A ring that ripples, a fainter one rippling the other way inside it.
		alpha = band(d - r * (1.0 + 0.03 * sin(a * 10.0 + t * 5.0)), hw, aa);
		alpha = max(alpha, 0.45 * band(d - r * (0.88 + 0.025 * sin(a * 10.0 - t * 4.0)), max(hw * 0.6, px * 0.5), aa));
	} else if (m == 2) {
		// A hexagon, a cell at each corner.
		float rot = t * 0.3;
		float s = mod(a - rot, PI / 3.0) - PI / 6.0;
		float edge = r * cos(PI / 6.0) / cos(s);
		alpha = band((d - edge) * cos(s), hw, aa);
		float k = floor((a - rot) / (PI / 3.0) + 0.5);
		float ca = rot + k * PI / 3.0;
		// The cell: a small hexagon, a corner pointing along x (motif_art.gd gon).
		vec2 q = abs(p - r * vec2(cos(ca), sin(ca)));
		float cr = 3.2 * hw + px * 1.5;
		float hexd = max(q.y, q.x * 0.866025 + q.y * 0.5) - cr * 0.866025;
		alpha = max(alpha, 1.0 - smoothstep(-aa, aa, hexd));
	} else if (m == 3) {
		// A crystal crown: twelve facets, every other one set in.
		float step_a = TAU / 12.0;
		float rot = t * 0.25;
		float i = floor((a - rot) / step_a);
		float best = 1e3;
		for (int j = -1; j <= 1; j++) {
			float n0 = i + float(j);
			float r0 = mod(n0, 2.0) < 0.5 ? r : r * 0.9;
			float r1 = mod(n0 + 1.0, 2.0) < 0.5 ? r : r * 0.9;
			vec2 v0 = r0 * vec2(cos(rot + n0 * step_a), sin(rot + n0 * step_a));
			vec2 v1 = r1 * vec2(cos(rot + (n0 + 1.0) * step_a), sin(rot + (n0 + 1.0) * step_a));
			best = min(best, seg_dist(p, v0, v1));
		}
		alpha = band(best, hw, aa);
	} else if (m == 4) {
		// A ring with ribs curving in from it.
		alpha = band(d - r, hw, aa);
		float step_a = TAU / 12.0;
		float rot = t * 0.2;
		float k = floor((a - rot) / step_a + 0.5);
		float best = 1e3;
		for (int j = -1; j <= 1; j++) {
			float ang = rot + (k + float(j)) * step_a;
			vec2 o = vec2(cos(ang), sin(ang));
			vec2 o2 = vec2(cos(ang + 0.12), sin(ang + 0.12));
			best = min(best, seg_dist(p, o * r, o2 * r * 0.84));
		}
		alpha = max(alpha, band(best, max(hw * 0.8, px * 0.5), aa));
	} else if (m == 5) {
		// A ring of fire licking outward.
		float lick = pow(abs(sin(a * 7.0 + t * 6.0)), 4.0) * (0.75 + 0.25 * sin(a * 3.0 - t * 11.0));
		alpha = band(d - r * (1.0 + 0.11 * lick), hw, aa);
	} else if (m == 7) {
		// Lightning (TESLA RING): 44 straight jags, each corner jumped in or out by up to 5.5% of
		// the radius, re-rolled 24 times a second.
		float step_a = TAU / 44.0;
		float i = floor(mod(a, TAU) / step_a);
		float roll = mod(floor(t * 24.0), 1000.0) * 78.233;
		float best = 1e3;
		for (int j = -1; j <= 1; j++) {
			float n0 = mod(i + float(j) + 44.0, 44.0);
			float n1 = mod(n0 + 1.0, 44.0);
			float r0 = r * (1.0 + 0.0549 * sin(n0 * 12.9898 + roll));
			float r1 = r * (1.0 + 0.0549 * sin(n1 * 12.9898 + roll));
			vec2 v0 = r0 * vec2(cos(n0 * step_a), sin(n0 * step_a));
			vec2 v1 = r1 * vec2(cos((n0 + 1.0) * step_a), sin((n0 + 1.0) * step_a));
			best = min(best, seg_dist(p, v0, v1));
		}
		alpha = band(best, hw, aa);
	} else {
		alpha = band(d - r, hw, aa);
	}
	COLOR.a *= alpha;
}
"""

static var _rim: ArrayMesh = null
static var _material: ShaderMaterial = null
var buf := PackedFloat32Array()
var n := 0
var mm: MultiMesh = null

## 24 sides. The shader's outer radius circumscribes the unit circle.
static func rim_mesh() -> ArrayMesh:
	if _rim == null:
		const SIDES := 24
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for i in SIDES:
			var direction := Vector2.from_angle(TAU * i / SIDES)
			points.append(direction)
			points.append(direction)
			uvs.append(Vector2.ZERO)
			uvs.append(Vector2.RIGHT)
			var a := 2 * i
			var b := 2 * ((i + 1) % SIDES)
			indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = points
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX] = indices
		_rim = ArrayMesh.new()
		_rim.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _rim

## The material for the layer the rings are drawn on.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = Shader.new()
		_material.shader.code = SHADER
	return _material

## A ring of radius r round `at`, line width w, in `motif` (hull.gd motif, or "circle").
func ring(at: Vector2, r: float, motif: String, w: float, col: Color, clock: float) -> void:
	if r <= 0.0 or col.a <= 0.0: return
	# The quad reaches past the ring's widest point: flame licks +11%, comb cells, the width.
	var reach := r * 1.13 + w * 3.5 + 3.0
	var o := n * 16
	if buf.size() < o + 16: buf.resize(maxi(o + 16, buf.size() * 2))
	buf[o] = reach
	buf[o + 1] = 0.0
	buf[o + 2] = 0.0
	buf[o + 3] = at.x
	buf[o + 4] = 0.0
	buf[o + 5] = reach
	buf[o + 6] = 0.0
	buf[o + 7] = at.y
	buf[o + 8] = col.r
	buf[o + 9] = col.g
	buf[o + 10] = col.b
	buf[o + 11] = col.a
	buf[o + 12] = r / reach
	buf[o + 13] = w * 0.5 / reach
	# Even the shortest ribs and widest comb nodes fit outside this radius.
	# Thick, small rings collapse the hole so their centres can still be drawn.
	var hole := maxf(0.0, 0.8 * r - 3.5 * w - 8.0) / reach
	buf[o + 14] = float(MOTIFS.get(motif, 6)) + 0.5 * hole
	buf[o + 15] = fposmod(clock, CLOCK_WRAP)
	n += 1

## Sends this frame's rings to canvas item `item` (its material: material()), replacing the last
## frame's; none: the item is left empty.
func send(item: RID) -> void:
	RenderingServer.canvas_item_clear(item)
	if n == 0: return
	if mm == null:
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = rim_mesh()
	var cap := mm.instance_count
	if cap < n:
		cap = maxi(16, cap)
		while cap < n: cap *= 2
		mm.instance_count = cap
	if buf.size() != cap * 16: buf.resize(cap * 16)
	mm.buffer = buf
	mm.visible_instance_count = n
	RenderingServer.canvas_item_add_multimesh(item, mm.get_rid())
	n = 0

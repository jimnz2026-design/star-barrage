extends Node2D
## (sf111, Jim: "redesign the planets… make it more appropriate and align with the monsters and bosses
## and give some idle animation") One planet on the star map, drawn as a turning globe: its map
## (assets/globe-<id>.png, made by scratchpad map/globes.py) is wrapped round a sphere in a shader,
## lit from the upper left, with its night side glowing where the map glows (lava, furnaces,
## bioluminescence, hive resin), its own sky turning at another speed (silk, storms, smog, ash,
## blizzards) and an atmosphere halo. Thalassa also has the Leviathan swimming under its sea.
const SHADER := """
shader_type canvas_item;
uniform sampler2D surf : source_color, repeat_enable, filter_linear;
uniform sampler2D sky : source_color, repeat_enable, filter_linear;
uniform sampler2D deep : source_color, repeat_enable, filter_linear;
uniform float use_deep = 0.0;
uniform float spin = 0.02;
uniform float sky_spin = 0.03;
uniform float deep_spin = -0.012;
uniform float t = 0.0;
uniform vec4 atmo : source_color = vec4(0.5, 0.8, 1.0, 0.6);
uniform float tilt = 0.3;
uniform float day_glow = 0.2;
uniform float bright = 1.0;
const float HALO = 1.3;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * HALO;
	float r = length(p);
	vec3 L = normalize(vec3(-0.55, -0.45, 0.7));
	float lit_side = clamp(dot(normalize(vec3(p, 0.001)), L) * 0.6 + 0.55, 0.15, 1.0);
	vec4 halo = vec4(atmo.rgb, atmo.a * pow(smoothstep(HALO, 1.0, r), 2.0) * lit_side);
	if (r > 1.0) {
		COLOR = halo;
	} else {
		vec3 n = vec3(p.x, p.y, sqrt(max(0.0, 1.0 - r * r)));
		float ct = cos(tilt), st = sin(tilt);
		vec3 m = vec3(n.x * ct - n.y * st, n.x * st + n.y * ct, n.z);
		float lon = atan(m.x, m.z) / (2.0 * PI);
		float v = asin(clamp(m.y, -1.0, 1.0)) / PI + 0.5;
		vec4 s = texture(surf, vec2(fract(lon + t * spin), v));
		float ndl = dot(n, L);
		float day = clamp(ndl, 0.0, 1.0);
		vec3 col = s.rgb * (0.07 + 1.05 * day);
		if (use_deep > 0.5) {
			vec4 d = texture(deep, vec2(fract(lon + t * deep_spin), v));
			col = mix(col, d.rgb, d.a * (0.35 + 0.65 * day));
		}
		float night = 1.0 - smoothstep(-0.1, 0.35, ndl);
		float glow = clamp((s.a - 0.031) / 0.969, 0.0, 1.0);
		col += s.rgb * glow * (night * 1.15 + day_glow);
		vec4 c = texture(sky, vec2(fract(lon + t * sky_spin), v));
		col = mix(col, c.rgb * (0.12 + 0.95 * day), c.a);
		col += atmo.rgb * pow(1.0 - n.z, 2.5) * atmo.a * (0.35 + day);
		vec4 body = vec4(col * bright, 1.0);
		COLOR = mix(halo, body, smoothstep(1.0, 0.982, r));
	}
}
"""
## Per planet: turn speeds (turns a second), axial tilt, how much it glows by day, and its air.
const LOOKS := {
	"khepri": {"spin": 0.018, "sky_spin": 0.026, "tilt": 0.35, "day_glow": 0.18, "atmo": Color(1.0, 0.72, 0.3, 0.55)},
	"thalassa": {"spin": 0.014, "sky_spin": 0.024, "tilt": -0.3, "day_glow": 0.1, "atmo": Color(0.45, 0.8, 1.0, 0.7), "deep_spin": 0.006},
	"prismara": {"spin": 0.016, "sky_spin": -0.01, "tilt": 0.2, "day_glow": 0.3, "atmo": Color(0.8, 0.55, 1.0, 0.65)},
	"ferrum": {"spin": 0.012, "sky_spin": 0.02, "tilt": 0.15, "day_glow": 0.15, "atmo": Color(0.95, 0.6, 0.3, 0.35)},
	"pyrrha": {"spin": 0.015, "sky_spin": 0.028, "tilt": -0.25, "day_glow": 0.45, "atmo": Color(1.0, 0.45, 0.15, 0.7)},
	"boreas": {"spin": 0.013, "sky_spin": 0.03, "tilt": 0.4, "day_glow": 0.0, "atmo": Color(0.7, 0.9, 1.0, 0.6)},
}
const HALO := 1.3
static var shader: Shader = null
var id := ""
var radius := 72.0
var clock := 0.0
var surf: Texture2D
var mat: ShaderMaterial

func setup(planet_id: String, r: float) -> void:
	id = planet_id
	radius = r
	if shader == null:
		shader = Shader.new()
		shader.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = shader
	surf = load("res://assets/globe-%s.png" % id)
	mat.set_shader_parameter("surf", surf)
	mat.set_shader_parameter("sky", load("res://assets/globe-%s-sky.png" % id))
	var look: Dictionary = LOOKS.get(id, LOOKS.khepri)
	if ResourceLoader.exists("res://assets/globe-%s-deep.png" % id):
		mat.set_shader_parameter("deep", load("res://assets/globe-%s-deep.png" % id))
		mat.set_shader_parameter("use_deep", 1.0)
		mat.set_shader_parameter("deep_spin", float(look.get("deep_spin", 0.0)))
	for k in ["spin", "sky_spin", "tilt", "day_glow"]: mat.set_shader_parameter(k, float(look[k]))
	mat.set_shader_parameter("atmo", look.atmo)
	material = mat

func set_time(t: float, bright: float = 1.0) -> void:
	clock = t
	mat.set_shader_parameter("t", t)
	mat.set_shader_parameter("bright", bright)
	queue_redraw()

func _draw() -> void:
	var s := radius * HALO
	draw_texture_rect(surf, Rect2(-s, -s, s * 2.0, s * 2.0), false)

shader_type canvas_item;
render_mode unshaded;

uniform sampler2D shell : source_color, filter_linear, repeat_disable;
uniform float age;
uniform float strength;
uniform float blue;

void fragment() {
	// Pixel coordinates relative to the shell in this small, egg-sized sprite.
	vec2 p = (UV - 0.5) * vec2(220.0, 280.0) - vec2(0.0, 39.0);
	vec2 egg = (p - vec2(0.0, 3.0)) / vec2(52.0, 72.0);
	egg.x /= clamp(1.0 + 0.20 * egg.y, 0.72, 1.23);
	float inner = length(egg) - 1.0;
	float outer = length((p + vec2(0.0, 37.0)) / vec2(86.0, 126.0)) - 1.0;
	float reach = inner / max(0.1, inner - outer);
	float around = atan(egg.x, -egg.y + 0.0001);
	float lift = p.y * 0.007 + age * 0.62;
	float sway = sin(around * 5.0 + age * 3.0) + 0.40 * sin(around * 9.0 - age * 4.5);
	float distance_u = clamp(0.035 + max(0.0, reach) * (0.95 + 0.18 * sway), 0.004, 0.997);
	vec4 fire = texture(TEXTURE, vec2(distance_u, fract(around * 0.637 + lift + 0.055 * sway * reach)));
	float rim = smoothstep(-0.27, 0.06, reach) * (1.0 - smoothstep(0.75, 1.0, reach));
	float flame = fire.a * rim;

	// Let fire move across the raised copper feather plates while the shell outline stays readable.
	vec4 plate = texture(shell, clamp(p / vec2(112.0, 150.0) + 0.5, vec2(0.0), vec2(1.0)));
	float current = texture(TEXTURE, vec2(0.3, fract(lift + egg.x * 0.42 + 0.08 * sway))).r;
	float ember = plate.a * smoothstep(0.32, 0.85, plate.r) * (0.16 + 0.62 * current)
		* (1.0 - smoothstep(-0.24, 0.04, inner));
	float alpha = flame + ember * (1.0 - flame);
	vec3 copper = mix(vec3(1.0, 0.37, 0.045), fire.rgb, flame / max(alpha, 0.001));
	float hot = dot(copper, vec3(0.48, 0.44, 0.08));
	vec3 solar = mix(vec3(0.12, 0.40, 1.0), vec3(0.81, 0.96, 1.0), smoothstep(0.32, 0.96, hot));
	COLOR = vec4(mix(copper, solar, blue), strength * alpha);
}

shader_type canvas_item;
render_mode unshaded;

uniform float travel;
uniform float solar;
varying float live_width;
varying float lip;

void vertex() {
	live_width = COLOR.r;
	lip = COLOR.g;
}

vec3 fire_color(vec3 amber) {
	float heat = dot(amber, vec3(0.46, 0.43, 0.11));
	vec3 blue = mix(vec3(0.20, 0.12, 0.44), vec3(0.25, 0.62, 1.0), smoothstep(0.12, 0.68, heat));
	blue = mix(blue, vec3(0.92, 0.98, 1.0), smoothstep(0.63, 0.98, heat));
	return mix(amber, blue, solar);
}

void fragment() {
	// U is distance behind the front, so the loose flame can billow independently of
	// the denser part that deals damage. Both halves end at the marked flight lane.
	float u = UV.x;
	float y = UV.y;
	float t = travel;
	float billow = sin(19.0*y - 3.5*t) + 0.45*sin(37.0*y + 5.3*t);
	float shear = smoothstep(0.0, 0.70, u);
	float loose_u = max(0.001, 0.031 + u * (0.93 + 0.16*billow) - 0.055*shear*sin(9.0*t - 26.0*y));
	float loose_v = y + 0.073*t + shear*(0.052*sin(15.0*y - 5.0*t - 3.5*u) + 0.03*billow);
	vec4 loose = texture(TEXTURE, vec2(clamp(loose_u, 0.0, 0.998), fract(loose_v)));

	float relative = u / max(live_width, 0.04);
	float core_u = clamp(0.037 + relative*(0.29 + 0.025*billow), 0.003, 0.99);
	float core_v = fract(y*1.31 - 0.107*t + 0.27 + 0.025*sin(18.0*y - 4.5*t + 4.0*relative));
	vec4 core = texture(TEXTURE, vec2(core_u, core_v));
	float edge = smoothstep(-0.027, 0.012, u);
	float dense = core.a * edge * (1.0 - smoothstep(0.68, 1.05, relative));
	float wisps = loose.a * edge * mix(0.38, 0.97, lip) * (1.0 - smoothstep(0.72, 1.02, u));
	// Keep the wake translucent wherever it extends beyond the physical flame.
	wisps *= 1.0 - 0.61 * smoothstep(0.85, 1.4, relative);
	float alpha = dense + (1.0-dense)*wisps;
	vec3 pigment = (core.rgb*dense + loose.rgb*wisps*(1.0-dense)) / max(alpha, 0.001);
	float halo = 0.19 * (1.0-smoothstep(0.0, 0.07, abs(u))) * (1.0-alpha);
	vec3 light = mix(vec3(1.0,0.57,0.15), vec3(0.48,0.73,1.0), solar);
	COLOR = vec4((fire_color(pigment)*alpha + light*halo) / max(alpha+halo,0.001), alpha+halo);
}

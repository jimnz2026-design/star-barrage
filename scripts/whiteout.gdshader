shader_type canvas_item;
render_mode unshaded;

uniform float amount;
uniform float pressure;
uniform float t;
// Front half-width, rear half-width, and length from the active shelter.
uniform vec3 wake_size = vec3(1.0);
uniform vec2 slab;
uniform vec2 drift = vec2(-1.0, 0.0);
uniform bool low;
varying vec2 local;
void vertex() { local = VERTEX; }

float hash(float x) { return fract(sin(x * 12.9898) * 43758.5453); }

void fragment() {
	vec2 p = local + vec2(0.0, 79.0);
	vec2 d = p - slab;
	float along = dot(d, drift);
	float across = dot(d, vec2(-drift.y, drift.x));
	float half_width = mix(wake_size.x, wake_size.y, clamp(along / wake_size.z, 0.0, 1.0));
	float wake_edge = max(max(-along, along - wake_size.z), abs(across) - half_width);
	float exposed = smoothstep(-2.0, 12.0, wake_edge);
	float curl = sin(along * 0.012 - 6.0*t + sin(across * 0.033)) * sin(across * 0.013 + t);
	float band = sin(across * 0.025 + 1.7*curl + 2.3*t);
	float plume = 0.5 + 0.5 * sin(across * 0.057 + 1.3 * band + along * 0.005 - 4.8*t);
	plume = mix(plume, 0.5 + 0.5*sin(across*0.21 + 2.5*curl - 3.0*t), 0.24);
	float strand = floor(across * 0.21);
	float streak = smoothstep(0.74, 0.96, fract(along * 0.005 - t * 3.4 + hash(strand)))
		* (1.0 - smoothstep(0.03,0.28,abs(fract(across * 0.21)-0.5)));
	float grain = low ? 0.0 : 0.12 * streak;
	vec3 cloud = mix(vec3(0.35,0.59,0.78), vec3(0.91,0.98,1.0), 0.35 + 0.56*plume + grain);
	vec3 col = mix(vec3(0.085,0.22,0.34), cloud, pressure * exposed);
	float a = amount * (0.25 + pressure * exposed * (0.45 + 0.17 * plume + grain));
	COLOR = vec4(col, a);
}

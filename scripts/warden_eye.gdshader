shader_type canvas_item;
render_mode unshaded;
uniform float openness : hint_range(0.0,1.0) = 1.0;
uniform bool red_eye = false;
uniform float hit_flash = 0.0;
uniform float pain = 0.0;
uniform vec2 look = vec2(0.0);
uniform float age = 0.0;
uniform float throb = 0.0;
// Sector evolution 0..1: the crevices glow violet; the Elder Warden's iris turns violet.
uniform float evolve = 0.0;
uniform bool final_eye = false;

const vec2 EYE_CENTER = vec2(0.515,0.52833);
const vec2 EYE_RADIUS = vec2(0.065,0.05667);

void fragment() {
	vec2 eye = (UV - EYE_CENTER) / EYE_RADIUS;
	float dist = length(eye);
	float inside = 1.0 - smoothstep(0.94,1.02,dist);
	// Slow peristaltic ripple through the flesh; the eye socket stays still.
	float flesh = smoothstep(1.1,1.8,dist);
	vec2 ripple = vec2(sin(UV.y*38.0-age*2.1+throb*3.0), cos(UV.x*29.0+age*1.6))*0.0022*flesh;
	vec4 base = texture(TEXTURE, UV+ripple);
	// The iris follows the ship inside the socket without moving the gameplay hitbox.
	float iris_zone = 1.0 - smoothstep(0.45,0.92,dist);
	vec2 shift = look*EYE_RADIUS*0.32*iris_zone;
	vec2 recoil = vec2(sin(age*47.0),cos(age*39.0))*pain*0.0012;
	base = mix(base, texture(TEXTURE, UV-shift+recoil), inside);
	float light = dot(base.rgb, vec3(0.299,0.587,0.114));
	// Dark crevices throb with a faint wet, blood-dark pulse.
	float crevice = smoothstep(0.035,0.08,light)*(1.0-smoothstep(0.11,0.2,light))*base.a*(1.0-inside);
	base.rgb += mix(vec3(0.09,0.01,0.035), vec3(0.36,0.05,0.46), evolve)*crevice*(0.3+0.7*throb)*(1.0+0.9*evolve);
	base.rgb = mix(base.rgb, base.rgb*vec3(0.9,0.84,1.08), evolve*0.7*(1.0-inside));
	// Pain makes the rim of the eye bloodshot.
	float angle = atan(eye.y, eye.x);
	float veins = smoothstep(0.75,1.0,sin(angle*11.0+dist*9.0)*0.5+0.5)*smoothstep(0.55,0.9,dist)*inside;
	base.rgb = mix(base.rgb, vec3(0.62,0.1,0.14), veins*pain*0.75);
	// Short, soft hit flash on the iris only.
	base.rgb = mix(base.rgb, vec3(0.8,0.97,0.92), inside*iris_zone*hit_flash*0.14);
	if (final_eye && !red_eye) {
		float cyan = clamp((base.g + base.b) * 0.5 - base.r,0.0,1.0);
		vec3 violet = vec3(max(base.g,base.b)*0.85,base.r*0.5+base.g*0.25,max(base.g,base.b));
		base.rgb = mix(base.rgb,violet,inside*smoothstep(0.025,0.12,cyan));
	}
	if (red_eye) {
		float cyan = clamp((base.g + base.b) * 0.5 - base.r,0.0,1.0);
		vec3 crimson = vec3(max(base.g,base.b),base.r*0.6,base.r*0.8);
		base.rgb = mix(base.rgb,crimson,inside*smoothstep(0.025,0.12,cyan));
	}
	if (openness < 0.999) {
		// Curved upper and lower lids meet along an almond-shaped seam.
		float edge = openness*sqrt(max(0.0,1.0-eye.x*eye.x));
		float over = abs(eye.y)-edge;
		float lid = smoothstep(-0.03,0.03,over)*inside;
		float upper = step(eye.y,0.0);
		float fold = clamp(over/max(0.05,1.0-edge),0.0,1.0);
		vec3 skin = mix(vec3(0.03,0.075,0.09), vec3(0.13,0.26,0.28), fold*(0.55+0.45*upper));
		// Dark lash margin plus a wet highlight riding the upper lid.
		skin = mix(skin, vec3(0.005,0.015,0.02), 1.0-smoothstep(0.0,0.09,over));
		skin = mix(skin, vec3(0.55,0.85,0.8), upper*smoothstep(0.1,0.14,over)*(1.0-smoothstep(0.14,0.19,over))*0.6);
		base.rgb = mix(base.rgb,skin,lid);
	}
	base.rgb *= 1.0 + hit_flash*0.06;
	COLOR = base;
}

shader_type canvas_item;
uniform float swim;
uniform float sealed;
uniform float impact;
uniform float maturity;
uniform float saw_charge;
void vertex() {
	float tail = smoothstep(0.50, 0.96, UV.x);
	VERTEX.y += sin(swim * 3.4 - UV.x * 7.5) * tail * 38.0;
	VERTEX.x += cos(swim * 3.4 - UV.x * 6.5) * tail * 12.0;
	float fin = smoothstep(0.50, 0.60, UV.x) * (1.0-smoothstep(0.70,0.80,UV.x)) * smoothstep(0.68,0.94,UV.y);
	VERTEX.y += sin(swim * 2.8) * fin * 19.0;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float gill = smoothstep(.40,.45,UV.x)*(1.0-smoothstep(.50,.53,UV.x))*smoothstep(.5,.62,UV.y);
	float amber = smoothstep(.12,.48,c.r-c.b)*gill;
	c.rgb *= mix(vec3(1.0),vec3(.77,.89,1.08),maturity);
	// Older fish develop pale transverse bands on the flanks and the trailing fin.
	float band = smoothstep(.73,.97,cos(UV.x*87.+UV.y*3.8+sin(UV.y*8.)));
	float flank = smoothstep(.56,.68,UV.x)*(1.-smoothstep(.58,.72,UV.y));
	c.rgb = mix(c.rgb,vec3(.53,.72,.69),maturity*band*flank*.43);
	float saddle = smoothstep(.61,.69,UV.x)*(1.-smoothstep(.75,.83,UV.x))*smoothstep(.35,.49,UV.y)*(1.-smoothstep(.51,.60,UV.y));
	c.rgb *= 1.-maturity*saddle*.26;
	c.rgb += amber*(0.11+0.08*sin(swim*3.1)+impact*.75)*vec3(1.,.63,.21);
	c.rgb = mix(c.rgb,vec3(.12,.23,.26),amber*sealed);
	float tooth = (1.-smoothstep(.30,.38,UV.x))*smoothstep(.14,.55,max(c.r,c.g));
	c.rgb = mix(c.rgb,vec3(1.,.83,.52),tooth*saw_charge*.88);
	COLOR = c;
}

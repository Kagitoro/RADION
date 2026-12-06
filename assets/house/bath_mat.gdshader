shader_type spatial;
varying vec2 cloth;
void vertex() {
	cloth = VERTEX.xy;
}
void fragment() {
	vec2 p = abs(cloth);
	float border = max(p.x - 0.46, p.y - 0.226);
	vec3 yarn = mix(vec3(0.37, 0.275, 0.165), vec3(0.28, 0.207, 0.12), smoothstep(0.016, 0.022, border));
	float band = 1.0 - smoothstep(0.004, 0.007, abs(abs(p.x - 0.385) - 0.022));
	yarn = mix(yarn, vec3(0.56, 0.40, 0.26), band);
	vec2 phase = cloth * vec2(1270.0, 860.0);
	vec2 weave = sin(phase) * (1.0 - smoothstep(vec2(0.4), vec2(2.8), fwidth(phase)));
	ALBEDO = yarn * (1.0 + 0.22 * (weave.x + weave.y));
	ROUGHNESS = 0.98;
}

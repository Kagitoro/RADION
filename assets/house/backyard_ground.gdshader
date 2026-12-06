shader_type spatial;
render_mode specular_disabled;

uniform vec2 plot_corner;
uniform vec4 lawn : source_color = vec4(0.35, 0.42, 0.24, 1.0);
uniform vec4 dry_grass : source_color = vec4(0.56, 0.52, 0.31, 1.0);
uniform vec4 earth : source_color = vec4(0.44, 0.36, 0.26, 1.0);
varying vec2 p;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float track(vec2 point, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(point - a - ab * clamp(dot(point - a, ab) / dot(ab, ab), 0.0, 1.0));
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - plot_corner;
}

void fragment() {
	vec2 cell = p * 0.72;
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(cell));
	vec2 i = floor(cell);
	float patch = mix(mix(grain(i), grain(i + vec2(1,0)), f.x),
		mix(grain(i + vec2(0,1)), grain(i + vec2(1,1)), f.x), f.y);
	float fleck = grain(floor(p * 19.0));
	float path = min(track(p, vec2(-80,1.35), vec2(0,1.35)),
		track(p, vec2(0,1.35), vec2(9.7,5.0)));
	path = min(path, track(p, vec2(8,4.4), vec2(14.2,3.2)));
	float wear = 1.0 - smoothstep(0.32, 0.96, path + patch * 0.32 + fleck * 0.09);
	vec3 grass = mix(lawn.rgb, dry_grass.rgb, patch * 0.65);
	ALBEDO = mix(grass, earth.rgb, wear) * (0.86 + 0.22 * fleck);
	ROUGHNESS = 1.0;
}

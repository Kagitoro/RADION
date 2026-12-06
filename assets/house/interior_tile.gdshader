shader_type spatial;

uniform vec4 tile_color : source_color = vec4(0.55, 0.61, 0.58, 1.0);
uniform vec2 tile_size = vec2(0.30, 0.15);
uniform bool floor_finish = false;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 axis = abs(normalize(world_normal));
	vec2 surface = axis.y > 0.5 ? world_position.xz
		: vec2(axis.x > axis.z ? world_position.z : world_position.x, world_position.y);
	vec2 grid = surface / tile_size;
	vec2 cell = floor(grid);
	vec2 edge = min(fract(grid), 1.0 - fract(grid)) * tile_size;
	float joint = smoothstep(0.001, 0.003, min(edge.x, edge.y));
	float variation = fract(sin(dot(cell, vec2(53.21, 19.87))) * 13918.225);
	ALBEDO = mix(tile_color.rgb * 0.45, tile_color.rgb * mix(0.87, 1.06, variation), joint);
	ROUGHNESS = mix(0.92, 0.62, joint);
	if (floor_finish && world_normal.y < -0.5) {
		ALBEDO = vec3(0.75, 0.72, 0.67);
		ROUGHNESS = 0.92;
	}
}

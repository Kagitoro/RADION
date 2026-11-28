shader_type sky;

uniform float daylight : hint_range(0.0, 1.0) = 0.0;

float star_random(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 sky_color = mix(vec3(0.008, 0.013, 0.025), vec3(0.002, 0.004, 0.012), sqrt(height));
	vec2 grid = SKY_COORDS * vec2(420.0, 210.0);
	vec2 cell = floor(grid);
	vec2 center = vec2(star_random(cell + 17.0), star_random(cell + 43.0)) * 0.6 + 0.2;
	float distance_to_star = length(fract(grid) - center);
	float stars = (1.0 - smoothstep(0.04, 0.16, distance_to_star)) * step(0.985, star_random(cell));
	vec3 night_color = sky_color + vec3(0.33, 0.40, 0.54) * stars * smoothstep(0.03, 0.3, height);
	vec3 day_color = mix(vec3(0.60, 0.75, 0.86), vec3(0.15, 0.38, 0.68), sqrt(height));
	COLOR = mix(night_color, day_color, daylight);
}

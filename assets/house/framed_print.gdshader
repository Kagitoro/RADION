shader_type spatial;
render_mode cull_disabled;

uniform int print_style = 0;

void fragment() {
	vec2 p = UV;
	vec3 ink = vec3(0.06, 0.11, 0.13);
	vec3 paper = vec3(0.75, 0.64, 0.46);
	vec3 amber = vec3(0.69, 0.25, 0.10);
	vec3 teal = vec3(0.10, 0.28, 0.29);
	vec3 color = paper;
	if (print_style == 0) {
		float sun = length((p - vec2(0.65, 0.34)) * vec2(1.0, 1.28));
		if (sun < 0.17) { color = amber; }
		if (p.y > 0.66 - abs(sin(p.x * 6.8 + 0.4)) * 0.26) { color = teal; }
		if (p.y > 0.80 - abs(sin(p.x * 4.9 + 1.3)) * 0.18) { color = ink; }
	} else if (print_style == 1) {
		float radius = length((p - vec2(0.5, 0.43)) * vec2(1.0, 1.28));
		if (radius < 0.37) { color = ink * (0.88 + 0.22 * sin(radius * 290.0)); }
		if (radius < 0.122) { color = amber; }
		if (radius < 0.014) { color = paper; }
		if (p.y > 0.80 && p.y < 0.825 && p.x > 0.15 && p.x < 0.85) { color = teal; }
		if (p.y > 0.86 && p.y < 0.873 && p.x > 0.15 && p.x < 0.62) { color = teal; }
	} else {
		vec2 cell = floor(p * vec2(5.0, 4.0));
		vec2 local = fract(p * vec2(5.0, 4.0));
		float pattern = mod(cell.x + cell.y, 3.0);
		vec3 accent = pattern < 1.0 ? amber : (pattern < 2.0 ? teal : ink);
		if (length(local - vec2(0.5)) < 0.40 || local.x + local.y > 1.33) { color = accent; }
	}
	if (min(min(p.x, 1.0-p.x), min(p.y, 1.0-p.y)) < 0.077) { color = vec3(0.87, 0.81, 0.70); }
	ALBEDO = color;
	ROUGHNESS = 0.92;
}

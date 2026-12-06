shader_type spatial;
// Fine limewash mottling in world metres keeps the finish consistent across walls.
varying vec3 point;
varying vec3 normal_world;
float hash_cell(vec2 c) {
	vec3 q = fract(vec3(c.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise_value(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec4 h = vec4(hash_cell(cell),hash_cell(cell+vec2(1,0)),hash_cell(cell+vec2(0,1)),hash_cell(cell+vec2(1,1)));
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
void vertex() {
	point = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	normal_world = MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment() {
	vec2 p = abs(normal_world.x)>abs(normal_world.z) ? point.zy : point.xy;
	float grain = .58*noise_value(p*3.0)+.29*noise_value(p*10.0)+.13*noise_value(p*38.0);
	ALBEDO = mix(vec3(.39,.356,.293),vec3(.56,.529,.453),grain);
	ROUGHNESS = .91;
}

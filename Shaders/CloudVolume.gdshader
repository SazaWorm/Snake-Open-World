shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
varying vec3 world_pos;
varying float height_local;
float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}
float noise3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),
		mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),
		mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() {
	world_pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	height_local = VERTEX.y;
	VERTEX *= 1.0 + 0.09*sin(world_pos.x*0.7+world_pos.z*0.8)
		+ 0.04*cos(world_pos.z*1.5-world_pos.y*0.9);
}
void fragment() {
	float edge = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n = noise3(world_pos*0.12)*0.7 + noise3(world_pos*0.31)*0.3;
	ALPHA = smoothstep(0.02, 0.62, edge*(0.6+n*0.55))*0.76;
	ALBEDO = mix(vec3(0.57,0.67,0.76), vec3(1.0,0.97,0.88),
		clamp(0.53+height_local*0.38+n*0.17,0.0,1.0));
}

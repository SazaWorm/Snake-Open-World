shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D base_color : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float moss_amount = 0.2;
varying vec3 world_pos;
varying vec3 world_normal;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	world_pos = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	float weather = noise2(world_pos.xz*0.8 + world_pos.y*0.21);
	float moss = smoothstep(0.43, 0.78, weather) * smoothstep(0.35, 0.88, world_normal.y) * moss_amount;
	vec3 base = texture(base_color, UV).rgb * tint.rgb * COLOR.rgb;
	base *= mix(vec3(0.83,0.86,0.81), vec3(1.12,1.06,0.96), weather);
	ALBEDO = mix(base, vec3(0.19,0.25,0.085), moss);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = 0.86 + 0.1*weather;
}

shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D ground_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ground_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_position;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i), hash21(i+vec2(1,0)), f.x),
		mix(hash21(i+vec2(0,1)), hash21(i+vec2(1,1)), f.x), f.y);
}
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world_position.xz;
	float n = noise2(p*0.23);
	float grain = noise2(p*2.7);
	vec2 warp = vec2(noise2(p*0.035), noise2(p*0.035+19.0));
	vec2 uv = p*0.17 + warp*0.55;
	vec3 grass = texture(ground_color, uv).rgb;
	float dirt = clamp(COLOR.r + (n-0.5)*0.22, 0.0, 1.0);
	float rock = clamp(COLOR.g, 0.0, 1.0);
	float dry = COLOR.b;
	vec3 soil = mix(vec3(0.15,0.095,0.048), vec3(0.32,0.22,0.12), n*0.65+grain*0.35);
	vec3 stone = mix(vec3(0.13,0.15,0.14), vec3(0.38,0.36,0.30), n*0.65+grain*0.35);
	float strata = noise2(vec2(world_position.y*0.72 + n*2.5, p.x*0.24 + p.y*0.18));
	float fracture = smoothstep(0.03, 0.15, abs(sin(p.x*1.3 + p.y*0.7 + n*5.0)));
	stone *= mix(0.88, 1.12, strata) * mix(0.90, 1.0, fracture);
	stone = mix(stone, vec3(0.43,0.39,0.31), smoothstep(18.0, 40.0, world_position.y)*0.22);
	grass *= mix(vec3(0.74,0.80,0.67), vec3(1.10,0.99,0.72), dry);
	ALBEDO = mix(mix(grass, soil, dirt), stone, rock);
	NORMAL_MAP = texture(ground_normal, uv).rgb;
	NORMAL_MAP_DEPTH = mix(0.24, 0.55, rock);
	ROUGHNESS = 0.96;
}

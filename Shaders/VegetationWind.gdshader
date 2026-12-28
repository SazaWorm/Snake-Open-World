shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_color : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.12;
uniform float root_height = 1.0;
uniform vec3 snake_position = vec3(1000.0);
varying float variation;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float weight = smoothstep(0.05, root_height, VERTEX.y);
	float wind = sin(TIME*1.35 + world.x*0.47 + world.z*0.31)
		+ 0.4*sin(TIME*2.1 + world.z*0.8);
	float proximity = 1.0-smoothstep(0.3, 1.4, distance(world.xz, snake_position.xz));
	VERTEX.x += weight * (sway*wind + proximity*0.10);
	VERTEX.z += weight * sway*0.35*sin(TIME*1.1 + world.x*0.6);
	variation = 0.92 + 0.08*sin(world.x*0.8 + world.z*0.5);
}
void fragment() {
	vec4 leaf = texture(leaf_color, UV);
	ALBEDO = leaf.rgb * tint.rgb * COLOR.rgb * variation;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.83;
}

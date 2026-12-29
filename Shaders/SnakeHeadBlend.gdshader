shader_type spatial;

uniform sampler2D head_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D head_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D head_rough : filter_linear_mipmap_anisotropic;
uniform sampler2D body_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D body_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D body_rough : filter_linear_mipmap_anisotropic;
uniform float head_depth = 0.2;
uniform float body_depth = 0.3;
uniform float head_metallic = 0.0;
uniform float body_metallic = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
varying float local_z;

void vertex() {
	local_z = VERTEX.z;
}

void fragment() {
	float blend = 1.0 - smoothstep(0.015, 0.30, -local_z);
	vec2 body_uv = vec2(UV.x, 1.0 - local_z / 1.2);
	ALBEDO = mix(texture(head_color, UV).rgb, texture(body_color, body_uv).rgb, blend) * tint.rgb;
	vec3 bn = texture(body_normal, body_uv).rgb;
	bn.g = 1.0 - bn.g;
	NORMAL_MAP = mix(texture(head_normal, UV).rgb, bn, blend);
	NORMAL_MAP_DEPTH = mix(head_depth, body_depth, blend);
	ROUGHNESS = mix(texture(head_rough, UV).g, texture(body_rough, body_uv).g, blend);
	METALLIC = mix(head_metallic, body_metallic, blend);
}

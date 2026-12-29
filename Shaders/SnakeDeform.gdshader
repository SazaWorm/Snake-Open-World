shader_type spatial;
render_mode cull_back;

uniform sampler2D frames : filter_nearest, repeat_disable;
uniform sampler2D previous_frames : filter_nearest, repeat_disable;
uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_roughness : filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float normal_depth = 0.3;
uniform float skin_metallic = 0.0;
uniform vec2 cross_section_scale = vec2(1.0);
uniform float body_length = 0.0;
uniform float last_start = 0.0;
uniform float last_scale = 1.0;
uniform float total_length = 5.4;
uniform float breath = 0.0;
uniform int frame_count = 2;
uniform int previous_count = 2;
uniform float physics_alpha = 1.0;
uniform vec3 neck_origin;
uniform vec3 neck_right = vec3(1.0, 0.0, 0.0);
uniform vec3 neck_up = vec3(0.0, 1.0, 0.0);
uniform vec3 neck_forward = vec3(0.0, 0.0, 1.0);

vec3 frame_value(int index, int row) {
	int width = textureSize(frames, 0).x;
	return texelFetch(frames, ivec2(index % width, (index / width) * 3 + row), 0).xyz;
}

vec3 previous_value(int index, int row) {
	int width = textureSize(previous_frames, 0).x;
	return texelFetch(previous_frames, ivec2(index % width, (index / width) * 3 + row), 0).xyz;
}

void vertex() {
	float d = VERTEX.z;
	if (UV2.x > 0.5) {
		d += body_length;
	} else if (d > last_start) {
		d = last_start + (d - last_start) * last_scale;
	}
	float f = clamp(d / 0.07, 0.0, float(frame_count - 1));
	int a = min(int(f), frame_count - 2);
	float t = f - float(a);
	vec3 p = mix(frame_value(a, 0), frame_value(a + 1, 0), t);
	vec3 r = normalize(mix(frame_value(a, 1), frame_value(a + 1, 1), t));
	vec3 u = normalize(mix(frame_value(a, 2), frame_value(a + 1, 2), t));
	float pf = clamp(d / 0.07, 0.0, float(previous_count - 1));
	int pa = min(int(pf), previous_count - 2);
	float pt = pf - float(pa);
	vec3 pp = mix(previous_value(pa, 0), previous_value(pa + 1, 0), pt);
	vec3 pr = mix(previous_value(pa, 1), previous_value(pa + 1, 1), pt);
	vec3 pu = mix(previous_value(pa, 2), previous_value(pa + 1, 2), pt);
	p = mix(pp, p, physics_alpha);
	r = normalize(mix(pr, r, physics_alpha));
	u = normalize(mix(pu, u, physics_alpha));
	// Match the animated head's opening, then follow the recorded trail.
	float neck = 1.0 - smoothstep(0.0, 0.55, d);
	p = mix(p, neck_origin + neck_forward * (d - 0.045), neck);
	r = normalize(mix(r, neck_right, neck));
	u = normalize(mix(u, neck_up, neck));
	vec3 forward = normalize(cross(r, u));
	u = normalize(cross(forward, r));
	mat3 basis = mat3(r, u, forward);
	float envelope = sin(PI * clamp(d / total_length, 0.0, 1.0));
	float expansion = 1.0 + 0.012 * breath * envelope * envelope;
	expansion *= mix(0.97, 1.0, smoothstep(0.0, 0.15, d));
	VERTEX = p + r * VERTEX.x * expansion * cross_section_scale.x + u * VERTEX.y * expansion * cross_section_scale.y;
	NORMAL = normalize(basis * NORMAL);
	TANGENT = normalize(basis * TANGENT);
	BINORMAL = normalize(basis * BINORMAL);
	UV.y = 1.0 - d / 1.2;
}

void fragment() {
	ALBEDO = texture(skin_color, UV).rgb * tint.rgb;
	NORMAL_MAP = texture(skin_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = texture(skin_roughness, UV).g;
	METALLIC = skin_metallic;
}

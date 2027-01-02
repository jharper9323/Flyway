shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 shallow_color : source_color = vec4(0.25, 0.45, 0.45, 1.0);
uniform vec4 deep_color : source_color = vec4(0.08, 0.2, 0.25, 1.0);
uniform vec4 foam_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);

uniform float edge_fade_distance = 1.5;
uniform float foam_width = 0.6;
uniform float fresnel_power = 3.0;
uniform float wave_speed = 0.4;
uniform float wave_scale = 0.12;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_linear;

void fragment() {
	float scene_depth_raw = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth_raw, 1.0);
	view.xyz /= view.w;
	float scene_depth = -view.z;

	vec4 frag_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, FRAGCOORD.z, 1.0);
	frag_view.xyz /= frag_view.w;
	float frag_depth = -frag_view.z;

	float water_depth = max(scene_depth - frag_depth, 0.0);

	float edge = smoothstep(0.0, edge_fade_distance, water_depth);
	float foam = 1.0 - smoothstep(0.0, foam_width, water_depth);

	vec2 uv = UV * 6.0 + vec2(TIME * wave_speed, TIME * wave_speed * 0.7);
	float ripple = sin(uv.x + uv.y) * 0.5 + 0.5;
	foam *= ripple;

	vec3 base = mix(shallow_color.rgb, deep_color.rgb, edge);

	vec3 view_dir = normalize(VIEW);
	vec3 normal = normalize(NORMAL);
	float fresnel = pow(1.0 - max(dot(view_dir, normal), 0.0), fresnel_power);

	vec3 color = base + foam * foam_color.rgb + fresnel * 0.25;
	ALBEDO = color;
	ALPHA = shallow_color.a * edge;
}
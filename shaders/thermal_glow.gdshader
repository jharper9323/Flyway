shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.95, 1.0, 0.22);
uniform float intensity : hint_range(0.0, 5.0) = 1.5;

varying float v_falloff;

void vertex() {
	v_falloff = clamp(VERTEX.y, 0.0, 1.0);
}

void fragment() {
	float fade = v_falloff;
	ALBEDO = color.rgb * intensity * fade;
	ALPHA = color.a * intensity * fade;
}
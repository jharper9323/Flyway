shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// Soft vertical wind streaks: thin, faint ribbons of moving air that fade out at
// every edge of the panel, so a wind current blends into the sky and landscape
// instead of reading as a flat glass slab.

uniform vec4 streak_color : source_color = vec4(0.78, 0.9, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 0.3) = 0.05;
uniform float streak_density : hint_range(4.0, 48.0) = 14.0;
uniform float streak_speed : hint_range(0.0, 4.0) = 0.35;
uniform float edge_softness : hint_range(0.05, 0.9) = 0.75;

void fragment() {
	float side_fade = smoothstep(0.0, edge_softness, UV.x) * smoothstep(0.0, edge_softness, 1.0 - UV.x);
	float end_fade = smoothstep(0.0, 0.22, UV.y) * smoothstep(0.0, 0.34, 1.0 - UV.y);
	float streak = 0.5 + 0.5 * sin((UV.x * streak_density + UV.y * 1.5) * TAU - TIME * streak_speed * TAU);
	streak = pow(streak, 4.0);
	float fade = side_fade * end_fade * (0.25 + 0.75 * streak);
	ALBEDO = streak_color.rgb;
	ALPHA = opacity * fade;
}

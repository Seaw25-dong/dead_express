shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_front, unshaded;

// Subtle Inverted-Hull Dark Charcoal Silhouette Outline for 3D Infected Units (V0.7.1, GL Compatibility).
// Gives anatomical zombies a gritty This War of Mine ink-contour silhouette without bloom or neon.

uniform vec4 hull_color : source_color = vec4(0.025, 0.028, 0.034, 1.0);
uniform float hull_width : hint_range(0.002, 0.030) = 0.011;

void vertex() {
	VERTEX += NORMAL * hull_width;
}

void fragment() {
	ALBEDO = hull_color.rgb;
}

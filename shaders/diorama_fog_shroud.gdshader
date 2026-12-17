shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Seamless Interior-Clipped 2.5D Room Fog-of-War Shroud Shader for Diorama & Cutaway Interiors (V0.8.6).
// Fits tightly to structural wall & concrete slab centerlines without bright seam gaps between unrevealed rooms.

uniform vec4 fog_color : source_color = vec4(0.012, 0.015, 0.021, 0.97);
uniform float edge_feather : hint_range(0.002, 0.25) = 0.008;

void fragment() {
	float fx = smoothstep(0.0, edge_feather, UV.x) * smoothstep(0.0, edge_feather, 1.0 - UV.x);
	float fy = smoothstep(0.0, edge_feather, UV.y) * smoothstep(0.0, edge_feather, 1.0 - UV.y);
	float mask = clamp(fx * fy, 0.0, 1.0);
	ALBEDO = fog_color.rgb;
	ALPHA = fog_color.a * mix(0.985, 1.0, mask);
}

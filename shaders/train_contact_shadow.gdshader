shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Soft feathered under-train ambient occlusion contact shadow strip (DEAD EXPRESS V0.5.3.2).
// Grounds all 8 railway units physically onto the rails and crushed-stone ballast in 1 single draw call.

uniform float core_opacity : hint_range(0.0, 0.95) = 0.78;
uniform vec3 shadow_color : source_color = vec3(0.02, 0.022, 0.026);
uniform float unit_count = 8.0;

void fragment() {
	// Soft smoothstep lateral feather (UV.y = 0.5 is directly under train centerline)
	float dist_z = abs(UV.y - 0.5) * 2.0;
	float z_falloff = 1.0 - smoothstep(0.18, 1.0, dist_z);
	z_falloff = z_falloff * z_falloff;

	// Soft feather at the very left/right ends of the 8-unit train
	float x_ends = smoothstep(0.0, 0.028, UV.x) * smoothstep(1.0, 0.972, UV.x);

	// Subtle per-carriage ambient density (slightly softer under narrow inter-carriage gangway gaps)
	float car_phase = fract(UV.x * unit_count);
	float gap_relief = 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.06, car_phase) * smoothstep(1.0, 0.94, car_phase));

	float a = core_opacity * z_falloff * x_ends * gap_relief;
	ALBEDO = shadow_color;
	ALPHA = a;
}

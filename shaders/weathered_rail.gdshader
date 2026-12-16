shader_type spatial;
render_mode cull_back;

// Weathered 3D steel rail shader for DEAD EXPRESS V0.5.3.2 (GL Compatibility).
// - Rail sides & web: dark rusted iron-brown (#3a2e28) with subtle longitudinal oxidation variation.
// - Top running surface (NORMAL.y > 0.72, at RAIL_TOP_Y): thin, subtle dull-metallic polished wheel-contact sheen.

uniform float world_travel_x = 0.0;
uniform vec3 rust_side_color : source_color = vec3(0.227, 0.180, 0.157); // #3a2e28
uniform vec3 rail_head_color : source_color = vec3(0.41, 0.395, 0.38);  // subtle worn dull steel top
uniform float wetness : hint_range(0.0, 1.0) = 0.35;

varying float v_track_x;
varying float v_up_mask;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_track_x = wp.x + world_travel_x;
	v_up_mask = smoothstep(0.68, 0.88, NORMAL.y);
}

void fragment() {
	// Subtle world-locked longitudinal rust & oil mottling (zero swimming when train moves)
	float m1 = sin(v_track_x * 1.73) * 0.5 + 0.5;
	float m2 = sin(v_track_x * 4.91 + 1.3) * 0.5 + 0.5;
	float grime = mix(0.84, 1.12, m1 * 0.65 + m2 * 0.35);

	// Keep only the narrow central running crown on top slightly metallic; edges stay rusty brown
	float crown = v_up_mask * (1.0 - smoothstep(0.24, 0.46, abs(UV.y - 0.5)));

	vec3 side_col = rust_side_color * grime;
	vec3 head_col = rail_head_color * mix(0.88, 1.06, m2);

	ALBEDO = mix(side_col, head_col, crown);
	METALLIC = mix(0.14, 0.52, crown);
	ROUGHNESS = mix(mix(0.88, 0.76, wetness), mix(0.44, 0.34, wetness), crown);
	SPECULAR = mix(0.12, 0.34, crown);
}

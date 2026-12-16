shader_type spatial;
render_mode cull_back;

// Weathered railway sleeper (tie) shader for DEAD EXPRESS V0.5.3.2 (GL Compatibility).
// Gives EVERY individual sleeper along the infinite railway unique dark timber / stained concrete (#2b2623)
// color, wood-grain/concrete mottling, and roughness variation (eliminates uniform black dashes!).

uniform sampler2D grain_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float world_travel_x = 0.0;
uniform vec3 base_tie_color : source_color = vec3(0.169, 0.149, 0.137); // #2b2623
uniform float wetness : hint_range(0.0, 1.0) = 0.35;

varying vec3 v_world_pos;
varying float v_track_x;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_track_x = v_world_pos.x + world_travel_x;
}

void fragment() {
	// Unique per-sleeper ID along the entire infinite track (0.96m pitch)
	float tie_id = floor(v_track_x / 0.96);
	float h1 = hash11(tie_id + 17.3);
	float h2 = hash11(tie_id * 1.91 + 53.7);
	float h3 = hash11(tie_id * 3.17 + 91.1);

	vec3 grain = texture(grain_tex, vec2(UV.x * 0.55 + h1, UV.y * 0.45 + h2)).rgb;
	float grain_luma = dot(grain, vec3(0.299, 0.587, 0.114));

	// Mix between dark creosote timber and weathered stained concrete tones per tie
	vec3 timber_tint = vec3(1.12, 0.96, 0.84);
	vec3 concrete_tint = vec3(0.96, 0.98, 1.02);
	vec3 tie_hue = mix(timber_tint, concrete_tint, h2);
	float tie_luma = mix(0.76, 1.32, h1) * mix(0.78, 1.18, grain_luma);

	// Subtle oil/soot darkening toward rail centerline
	float center_oil = mix(0.78, 1.02, smoothstep(0.0, 1.15, abs(v_world_pos.z)));

	ALBEDO = clamp(base_tie_color * tie_hue * tie_luma * center_oil, vec3(0.04), vec3(0.45));
	METALLIC = 0.0;
	ROUGHNESS = clamp(mix(0.84, 0.97, h3) - wetness * 0.10, 0.72, 0.98);
	SPECULAR = 0.06;
}

shader_type spatial;
render_mode cull_back;

// Weathered ground embankment & dark gravel ballast shader for DEAD EXPRESS V0.5.3.2 (GL Compatibility).
// Features:
// - World-locked (wp.x + world_travel_x) multi-scale noise/grunge breakup eliminating obvious horizontal tiling.
// - Smooth downward darkening gradient toward bottom of screen (rich muddy grounding, zero flat pure black).
// - Seamless dark-gravel transition at the upper track shoulder eliminating hard horizontal seams.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint_color : source_color = vec4(0.76, 0.78, 0.76, 1.0);
uniform vec3 uv_scale = vec3(1.5, 1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform float world_travel_x = 0.0;
uniform float roughness_val : hint_range(0.5, 1.0) = 0.92;
uniform float bottom_darken_strength : hint_range(0.0, 0.75) = 0.46;
uniform float grunge_strength : hint_range(0.0, 0.45) = 0.24;
uniform float top_shoulder_darken : hint_range(0.0, 0.55) = 0.26;
uniform float is_ballast_bed : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying float v_track_x;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_track_x = v_world_pos.x + world_travel_x;
}

void fragment() {
	vec2 base_uv = UV * uv_scale.xy + uv_offset;
	vec3 tex_a = texture(albedo_tex, base_uv).rgb;

	// World-locked dual-frequency macro noise breaks up horizontal texture repetition cleanly!
	float n_macro = vnoise(vec2(v_track_x * 0.13, v_world_pos.z * 0.24 + v_world_pos.y * 0.28));
	float n_med = vnoise(vec2(v_track_x * 0.42 + 13.7, v_world_pos.z * 0.65 - v_world_pos.y * 0.52));
	float grunge = n_macro * 0.62 + n_med * 0.38;

	// Secondary offset texture tap blended via macro noise destroys repeating puddle/stone cadence
	vec2 alt_uv = base_uv * vec2(0.73, 0.89) + vec2(0.41, 0.17);
	vec3 tex_b = texture(albedo_tex, alt_uv).rgb;
	vec3 col = mix(tex_a, tex_b, smoothstep(0.32, 0.74, n_macro) * 0.42);

	// Apply biome tint + organic grunge luminance & subtle warm-mud/cold-gravel hue shift
	float luma_mod = 1.0 + (grunge - 0.5) * 2.0 * grunge_strength;
	vec3 hue_shift = mix(vec3(0.95, 0.96, 0.99), vec3(1.06, 1.01, 0.94), n_med);
	col *= tint_color.rgb * luma_mod * hue_shift;

	if (is_ballast_bed > 0.5) {
		// Raised dark crushed-stone ballast bed: darker oiled/soot center between rails, natural slope shadow at outer shoulder
		float center_soot = 1.0 - 0.22 * (1.0 - smoothstep(0.0, 1.25, abs(v_world_pos.z)));
		float outer_blend = mix(1.0, 0.80, smoothstep(1.35, 2.75, abs(v_world_pos.z) + (n_med - 0.5) * 0.45));
		col *= center_soot * outer_blend;
	} else {
		// Seamless organic transition at upper track shoulder (eliminates sharp straight horizontal seam!)
		float seam_noise = (n_med - 0.5) * 0.30;
		float shoulder_t = 1.0 - smoothstep(-0.35 + seam_noise, 0.12 + seam_noise, v_world_pos.y);
		float rim_dark = 1.0 - top_shoulder_darken * (1.0 - shoulder_t);
		// Gentle darkening gradient toward bottom edge of screen (rich grounding without crushing to #000)
		float depth_t = smoothstep(-0.15, -3.10, v_world_pos.y);
		float bot_grad = 1.0 - bottom_darken_strength * depth_t;
		col *= rim_dark * bot_grad;
	}

	ALBEDO = clamp(col, vec3(0.025), vec3(1.0));
	METALLIC = 0.0;
	ROUGHNESS = clamp(roughness_val + (n_med - 0.5) * 0.12, 0.68, 0.98);
	SPECULAR = 0.0;
}

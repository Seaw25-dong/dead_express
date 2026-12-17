shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// V0.8.0 Tripo-Style Horror Infected PBR-Grunge, Wet Blood/Dirt Roughness & Alpha-Scissored Ragged Cloth Shader.
// Designed for locked 60 FPS on Galaxy Z Fold 6 (GL Compatibility):
// - Desaturated decaying necrotic skin & dirt/blood-stained winter rags
// - Wet/grimy low-roughness blood/ichor patches contrasting against matte tattered wool
// - Alpha-masked ragged edge tearing on coat hem/cuff fragments (when ragged_alpha_clip > 0.5)
// - Subtle cold rim separation so zombies read menacingly in volumetric darkness & flashlight beams.

uniform vec4 base_color : source_color = vec4(0.32, 0.34, 0.29, 1.0);
uniform vec4 stain_color : source_color = vec4(0.13, 0.06, 0.05, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.11, 0.10, 0.09, 1.0);
uniform vec4 rim_tint : source_color = vec4(0.44, 0.48, 0.50, 1.0);
uniform float grunge_scale : hint_range(1.0, 28.0) = 10.5;
uniform float stain_amount : hint_range(0.0, 0.95) = 0.48;
uniform float wet_grime_amount : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_base : hint_range(0.45, 1.0) = 0.90;
uniform float rim_strength : hint_range(0.0, 0.6) = 0.18;
uniform float ragged_alpha_clip : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;
varying vec2 v_uv;

float hash31(vec3 p) {
	p = fract(p * vec3(127.1, 311.7, 74.7));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void vertex() {
	v_local_pos = VERTEX;
	v_uv = UV;
}

void fragment() {
	float n_hi = noise3(v_local_pos * grunge_scale);
	float n_lo = noise3(v_local_pos * (grunge_scale * 0.40) + vec3(4.3, 1.9, 7.1));
	float n_tear = noise3(vec3(v_uv.x * 11.0, v_uv.y * 6.0, v_local_pos.x * 8.0));

	if (ragged_alpha_clip > 0.5) {
		// Alpha-scissored jagged torn winter coat hem & frayed fabric shreds!
		float hem_fade = 1.0 - smoothstep(0.42, 0.98, v_uv.y);
		float shred = hem_fade + (n_tear - 0.38) * 0.85;
		if (shred < 0.28) {
			discard;
		}
	}

	float mottle = n_lo * 0.62 + n_hi * 0.38;
	vec3 col = base_color.rgb * (0.76 + mottle * 0.38);

	// Mud/soot darkening toward lower hems & extremities
	float dirt_mask = smoothstep(0.38, 0.76, n_hi);
	col = mix(col, dirt_color.rgb, dirt_mask * 0.34);

	// Coagulated dark blood / necrotic staining + wet specular grime sheen
	float blood_mask = smoothstep(0.48, 0.78, n_lo * 0.75 + n_hi * 0.25) * stain_amount;
	col = mix(col, stain_color.rgb, blood_mask);

	float wet_patch = smoothstep(0.56, 0.82, n_lo) * wet_grime_amount;

	ALBEDO = col;
	ROUGHNESS = clamp(mix(roughness_base + (n_hi - 0.5) * 0.08, 0.42, wet_patch), 0.38, 0.99);
	METALLIC = mix(0.03, 0.08, wet_patch);
	SPECULAR = mix(0.14, 0.42, wet_patch);

	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = smoothstep(0.52, 0.90, 1.0 - ndotv);
	EMISSION = rim_tint.rgb * (rim * rim_strength) + col * 0.035;
}

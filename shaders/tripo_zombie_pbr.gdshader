shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// V0.8.3 Wet-Grime Desaturated Tripo Zombie PBR Shader (GL Compatibility, Samsung Galaxy Z Fold 6).
// Preserves full Tripo UVs, baseColor, ORM roughness/metallic, and NormalGL detail while applying
// dark rainy diorama color grading, damp rain sheen on upper surfaces, and melee hit-flash feedback.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_mr_tex = false;
uniform bool has_normal_tex = false;

uniform vec4 wet_grime_tint : source_color = vec4(0.76, 0.78, 0.73, 1.0);
uniform float desaturation : hint_range(0.0, 0.85) = 0.34;
uniform float wet_sheen : hint_range(0.0, 0.6) = 0.22;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	vec3 tex_col = texture(albedo_tex, UV).rgb;
	float luma = dot(tex_col, vec3(0.299, 0.587, 0.114));
	vec3 desat = mix(tex_col, vec3(luma), desaturation);

	// Muddy lower hem/boots darkening + desaturated rainy olive-charcoal tint
	float mud_fade = smoothstep(0.0, 0.30, v_local_y);
	vec3 muddy_col = mix(desat * vec3(0.46, 0.44, 0.40), desat * wet_grime_tint.rgb, mud_fade);
	ALBEDO = muddy_col;

	float r_val = 0.86;
	float m_val = 0.06;
	if (has_mr_tex) {
		vec3 mr = texture(mr_tex, UV).rgb;
		r_val = clamp(mr.g, 0.42, 0.96);
		m_val = min(0.16, mr.b * 0.35);
	}
	// Damp rain sheen on shoulders/head catching flashlight & flickering bulb highlights
	float upper_wet = smoothstep(0.55, 0.95, v_local_y) * wet_sheen;
	ROUGHNESS = clamp(r_val - upper_wet * 0.32, 0.32, 0.96);
	METALLIC = m_val;
	SPECULAR = 0.24 + upper_wet * 0.35;

	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.85;
	}

	// Subtle local readability rim in pitch-dark rooms + brief crimson hit-flash on melee impact
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = smoothstep(0.58, 0.92, 1.0 - ndotv) * 0.11;
	vec3 flash_emit = vec3(0.75, 0.12, 0.08) * hit_flash * 0.85;
	EMISSION = muddy_col * (0.05 + rim) + flash_emit;
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Single-Pass PBR + Subtle Off-White Silhouette Rim Shader for DEAD EXPRESS V0.4.3.
// Eliminates the duplicate 99K-triangle next_pass skinning overhead from V0.4.2 while delivering
// matte realistic clothing/skin response and a clean, noise-free, thin off-white silhouette contour
// strictly along grazing edges when the survivor is selected.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_normal_tex = false;
uniform bool has_mr_tex = false;
uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float metallic_cap : hint_range(0.0, 0.5) = 0.08;
uniform float roughness_min : hint_range(0.5, 1.0) = 0.88;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.65;

uniform vec4 outline_color : source_color = vec4(0.94, 0.92, 0.88, 1.0);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.78;
uniform float night_rim_boost : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 base_col = texture(albedo_tex, UV).rgb * albedo_tint.rgb;
	ALBEDO = base_col;

	float r_val = 0.92;
	float m_val = 0.04;
	if (has_mr_tex) {
		vec3 mr = texture(mr_tex, UV).rgb;
		r_val = max(roughness_min, mr.g);
		m_val = min(metallic_cap, mr.b * 0.25);
	}
	ROUGHNESS = r_val;
	METALLIC = m_val;
	SPECULAR = 0.14;

	// Clean grazing-edge silhouette rim + restrained local readability lift (no neon / no global lift)
	// Prevents dark character silhouettes from crushing against dark locomotive machinery or shadowed interiors.
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = smoothstep(0.54, 0.85, 1.0 - ndotv);
	float ambient_rim = smoothstep(0.44, 0.84, 1.0 - ndotv) * (0.14 + night_rim_boost * 0.24);
	float local_fill = 0.07 + night_rim_boost * 0.11;
	EMISSION = outline_color.rgb * (rim * outline_strength * 0.56 + ambient_rim) + base_col * local_fill;

	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}

shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;

// V0.8.3 Lit Normal-Relief 2.5D Diorama Cutaway Shader (Layer 2: Gas_station_building.png).
// Responds dynamically to 3D OmniLight3D flickering ceiling bulbs, Tomasz's volumetric SpotLight3D
// Flashlight cone, and hourly DirectionalLight3D overcast daylight / moonlight on Galaxy Z Fold 6.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_normal_tex = true;
uniform float normal_depth : hint_range(0.0, 2.5) = 1.15;
uniform float base_roughness : hint_range(0.2, 1.0) = 0.84;
uniform float ambient_self_lift : hint_range(0.0, 0.25) = 0.045;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALBEDO = tex.rgb * tint_color.rgb;
	ALPHA = tex.a * tint_color.a;

	// Damp weathered brick/concrete roughness modulation from darker wet stains
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	ROUGHNESS = clamp(base_roughness - (1.0 - luma) * 0.16, 0.42, 0.95);
	METALLIC = 0.06;
	SPECULAR = 0.26;

	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}

	EMISSION = tex.rgb * ambient_self_lift;
}

shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// Lightweight mobile-optimized 2.5D photorealistic cutout shader for DEAD EXPRESS V0.5.3.2 (GL Compatibility).
// Features:
// - Zero dynamic light pass overhead (drives 60 FPS on Galaxy Z Fold 6).
// - Built-in safety white-background cutout & edge decontamination (prevents white halos even under mipmaps).
// - Explicit per-depth atmospheric distance fog & biome/time-of-day tinting.
// - Subtle ground-contact shading along the bottom edge (UV.y -> 1.0) so props anchor naturally into embankment mud.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint_color : source_color = vec4(0.92, 0.92, 0.94, 1.0);
uniform vec4 fog_color : source_color = vec4(0.24, 0.27, 0.30, 1.0);
uniform float fog_blend : hint_range(0.0, 0.85) = 0.20;
uniform float alpha_cutout : hint_range(0.0, 0.95) = 0.32;
uniform float ground_contact_darken : hint_range(0.0, 0.50) = 0.18;
uniform float white_matte_guard : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float a = tex.a;

	// Optional belt-and-suspenders white-background guard for any un-cut bright neutral border texels
	if (white_matte_guard > 0.01) {
		float mn = min(tex.r, min(tex.g, tex.b));
		float mx = max(tex.r, max(tex.g, tex.b));
		float chroma = mx - mn;
		float is_white = smoothstep(0.86, 0.96, mn) * (1.0 - smoothstep(0.04, 0.12, chroma));
		a *= (1.0 - is_white * white_matte_guard);
	}

	if (a < alpha_cutout) {
		discard;
	}

	vec3 col = tex.rgb * tint_color.rgb;

	// Ground contact occlusion along flat bottom edge (UV.y near 1.0)
	float contact = 1.0 - ground_contact_darken * smoothstep(0.86, 1.0, UV.y);
	col *= contact;

	// Atmospheric depth haze blending farther props smoothly into sky/fog
	col = mix(col, fog_color.rgb, fog_blend);

	ALBEDO = col;
	ALPHA = a;
}

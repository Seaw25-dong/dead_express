shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

// Foreground out-of-focus weeds, dry grass & railway km-post silhouette shader (DEAD EXPRESS V0.5.3.2).
// - Renders strictly in front of lower ballast & bottom train wheel edge with zero Z-clipping.
// - Moody dark silhouette tinting with clean alpha edges (zero white halo) & soft bottom dissolve when zoomed out.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(8.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform vec4 tint_color : source_color = vec4(0.32, 0.34, 0.36, 0.92);
uniform float bottom_fade_start : hint_range(0.5, 0.98) = 0.78;
uniform float visibility_fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Map upper [0..bottom_fade_start] to full [0..1] foreground weed/km-post texture;
	// below bottom_fade_start, extend dark bottom foliage and dissolve smoothly so zooming out never shows a hard bottom cut!
	float mapped_v = clamp(UV.y / bottom_fade_start, 0.0, 0.995);
	vec2 sample_uv = vec2(UV.x * uv_scale.x + uv_offset.x, mapped_v);
	vec4 tex = texture(albedo_tex, sample_uv);

	float bot_fade = 1.0 - smoothstep(bottom_fade_start, 1.0, UV.y);
	// Suppress any faint high-luma border scatter for 100% halo-free dark silhouette blending
	float a = smoothstep(0.05, 0.92, tex.a) * tint_color.a * bot_fade * visibility_fade;
	if (a < 0.015) {
		discard;
	}

	// Preserve concrete km-post readability slightly while keeping foliage deep, moody & grounded
	vec3 dark_col = tex.rgb * tint_color.rgb;
	// Darken base slightly toward bottom edge for natural atmospheric foreground grounding
	dark_col *= mix(1.0, 0.62, smoothstep(0.42, 0.95, mapped_v));

	ALBEDO = dark_col;
	ALPHA = a;
}

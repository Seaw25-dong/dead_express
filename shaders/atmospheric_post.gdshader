shader_type canvas_item;

// Subtle This War of Mine-inspired atmospheric color grade, desaturation, vignette, and film grain.
// Designed for Godot 4 GL Compatibility on Android ARM64.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float desaturation : hint_range(0.0, 1.0) = 0.34;
uniform float contrast : hint_range(0.8, 1.4) = 1.08;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.38;
uniform float grain_strength : hint_range(0.0, 0.12) = 0.028;
uniform vec3 shadow_tint : source_color = vec3(0.84, 0.90, 0.98);
uniform vec3 highlight_tint : source_color = vec3(1.04, 0.96, 0.86);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 src = texture(screen_texture, SCREEN_UV);
	vec3 col = src.rgb;

	// Desaturate while preserving warm amber light pools
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float warmth = clamp((col.r - col.b) * 1.4, 0.0, 1.0);
	float eff_desat = desaturation * (1.0 - warmth * 0.35);
	col = mix(col, vec3(luma), eff_desat);

	// Split-tone grade: cold steel shadows, muted warm highlights
	float tone_mask = smoothstep(0.10, 0.72, luma);
	col *= mix(shadow_tint, highlight_tint, tone_mask);

	// Subtle filmic contrast around mid-dark pivot
	col = clamp((col - vec3(0.45)) * contrast + vec3(0.45), vec3(0.0), vec3(1.0));

	// Soft vignette framing the cutaway carriage
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = dot(centered, centered);
	float vig = clamp(1.0 - dist * vignette_strength * 2.4, 0.25, 1.0);
	col *= vig;

	// Subtle animated monochrome film grain
	if (grain_strength > 0.0005) {
		float t = floor(TIME * 24.0);
		float n = hash12(floor(FRAGCOORD.xy) + vec2(t * 17.3, t * 31.7)) - 0.5;
		col += vec3(n * grain_strength);
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}

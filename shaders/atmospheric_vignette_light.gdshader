shader_type canvas_item;

// Zero-screen-copy mobile atmospheric vignette & subtle monochrome film grain overlay (DEAD EXPRESS V0.5.3.2).
// Runs on Balanced preset WITHOUT hint_screen_texture framebuffer copy (<0.2ms on Galaxy Z Fold 6 -> locked 60 FPS),
// paired with native WorldEnvironment ACES + adjustment color grading for unified This War of Mine tone.

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.34;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.018;
uniform vec4 tint_wash : source_color = vec4(0.08, 0.10, 0.13, 0.06);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = dot(centered, centered);
	float vig = clamp(dist * vignette_strength * 2.55, 0.0, 0.62);

	float n = 0.0;
	if (grain_strength > 0.0005) {
		float t = floor(TIME * 20.0);
		n = (hash12(floor(FRAGCOORD.xy * 0.5) + vec2(t * 17.3, t * 31.7)) - 0.5) * grain_strength;
	}

	// Blend subtle moody dark-slate wash + edge vignette + micro-grain cleanly via alpha
	vec3 out_col = mix(tint_wash.rgb, vec3(0.025, 0.028, 0.032), clamp(vig * 1.4, 0.0, 1.0));
	out_col = clamp(out_col + vec3(n), vec3(0.0), vec3(1.0));
	float out_alpha = clamp(tint_wash.a + vig + abs(n) * 0.45, 0.0, 0.68);
	COLOR = vec4(out_col, out_alpha);
}

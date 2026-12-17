shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// V0.8.0 Dark Cinematic "This War of Mine" Triplanar Grunge & Puddle-Reflective Architecture Shader.
// Optimized for locked 60 FPS on Galaxy Z Fold 6 (GL Compatibility):
// - surface_mode 0: Water-damaged Concrete / Peeling Plaster Wall with exposed brick/rebar patches, cracks & green-black mold
// - surface_mode 1: Dirty Tile / Stained Linoleum Floor with rubble grime & specular wet puddle reflections
// - surface_mode 2: Cutaway Structural Concrete Slab with spalling aggregate, soot & rust bleed
// - surface_mode 3: Rusted Iron / Steel Beams, Stair Stringers, Railings & Dripping Pipes

uniform vec4 base_color : source_color = vec4(0.28, 0.27, 0.25, 1.0);
uniform vec4 grime_color : source_color = vec4(0.08, 0.08, 0.075, 1.0);
uniform vec4 accent_color : source_color = vec4(0.38, 0.21, 0.14, 1.0);
uniform int surface_mode = 0;
uniform float detail_scale : hint_range(0.4, 8.0) = 1.85;
uniform float grime_strength : hint_range(0.0, 0.95) = 0.52;
uniform float roughness_base : hint_range(0.35, 1.0) = 0.90;
uniform float metallic_base : hint_range(0.0, 0.75) = 0.04;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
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
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p_uv = v_world_pos.xy;
	if (abs(v_world_nrm.y) > 0.65) {
		p_uv = v_world_pos.xz;
	} else if (abs(v_world_nrm.x) > 0.65) {
		p_uv = v_world_pos.zy;
	}

	float n_macro = vnoise(p_uv * (0.52 * detail_scale));
	float n_med = vnoise(p_uv * (1.90 * detail_scale) + vec2(5.7, 2.3));
	float n_fine = vnoise(p_uv * (6.20 * detail_scale) + vec2(11.3, 8.9));
	float mottle = n_macro * 0.50 + n_med * 0.34 + n_fine * 0.16;

	vec3 col = base_color.rgb * (0.76 + mottle * 0.36);
	float rough = roughness_base;
	float metal = metallic_base;
	float spec = 0.16;

	if (surface_mode == 0) {
		// Peeling plaster + exposed brick/mortar patches + vertical water streaks + dark lower-wall mold
		float drip_n = vnoise(vec2(v_world_pos.x * 3.8, v_world_pos.y * 0.48));
		float floor_mod = fract(max(0.0, v_world_pos.y - 0.24) / 2.80);
		float top_leak = smoothstep(0.62, 0.99, floor_mod) * smoothstep(0.36, 0.76, drip_n);
		float bot_mold = (1.0 - smoothstep(0.0, 0.24, floor_mod)) * (0.50 + 0.50 * n_med);

		// Exposed staggered brick & mortar pattern inside chipped plaster zones
		float chip_zone = smoothstep(0.58, 0.74, n_macro * 0.72 + n_fine * 0.28);
		float brick_row = floor(v_world_pos.y * 11.0);
		vec2 brick_uv = fract(vec2(v_world_pos.x * 4.5 + mod(brick_row, 2.0) * 0.5, v_world_pos.y * 11.0));
		float mortar = (1.0 - smoothstep(0.04, 0.10, brick_uv.x)) + (1.0 - smoothstep(0.07, 0.15, brick_uv.y));
		vec3 brick_col = mix(accent_color.rgb * (0.75 + 0.35 * n_fine), grime_color.rgb * 1.25, clamp(mortar, 0.0, 1.0));
		col = mix(col, brick_col, chip_zone * 0.78);

		// Jagged plaster cracks
		float crack_field = abs(vnoise(p_uv * 3.1 + vec2(n_med * 0.9)) - 0.5);
		float crack_line = 1.0 - smoothstep(0.007, 0.028, crack_field);

		vec3 mold_tint = mix(grime_color.rgb, vec3(0.07, 0.09, 0.07), 0.45);
		col = mix(col, mold_tint, clamp((top_leak * 0.70 + bot_mold * 0.85 + crack_line * 0.60) * grime_strength * 1.45, 0.0, 0.84));
		// Subtle damp leak sheen
		rough = clamp(mix(roughness_base, 0.52, top_leak * 0.45), 0.50, 0.99);
	} else if (surface_mode == 1) {
		// Dirty tile / stained linoleum + glossy dark wet puddle reflections!
		vec2 grid = abs(fract(vec2(v_world_pos.x * 2.4, v_world_pos.z * 2.8)) - 0.5);
		float grout = smoothstep(0.44, 0.49, max(grid.x, grid.y));
		float scuff = smoothstep(0.38, 0.78, n_med);
		col = mix(col, grime_color.rgb, clamp(grout * 0.55 + scuff * grime_strength, 0.0, 0.78));

		// Scattered wet floor puddles catching flashlight & flickering amber ceiling light
		float puddle = smoothstep(0.64, 0.78, n_macro * 0.75 + n_med * 0.25);
		col = mix(col, col * vec3(0.68, 0.72, 0.76), puddle * 0.65);
		rough = mix(clamp(roughness_base - scuff * 0.06, 0.68, 0.97), 0.15, puddle);
		spec = mix(0.18, 0.64, puddle);
	} else if (surface_mode == 2) {
		// Dark Cutaway Concrete Slab & Rebar Rust Bleed
		float form_seam = 1.0 - smoothstep(0.0, 0.04, abs(fract(v_world_pos.x * 0.45) - 0.5));
		float spall = smoothstep(0.46, 0.82, n_med * 0.6 + n_fine * 0.4);
		col = mix(col, accent_color.rgb * 0.65, smoothstep(0.66, 0.86, n_macro) * 0.35);
		col = mix(col, grime_color.rgb, clamp(spall * grime_strength + form_seam * 0.30, 0.0, 0.82));
		rough = 0.95;
	} else {
		// Rusted Iron / Steel Beams, Stair Stringers, Safety Railings & Pipes
		float rust_mask = smoothstep(0.40, 0.75, n_macro * 0.58 + n_fine * 0.42);
		col = mix(col, accent_color.rgb, rust_mask * 0.76);
		col = mix(col, grime_color.rgb, (1.0 - rust_mask) * grime_strength * 0.52);
		rough = mix(0.54, 0.92, rust_mask);
		metal = mix(0.38, 0.06, rust_mask);
		spec = 0.30;
	}

	ALBEDO = clamp(col, vec3(0.022), vec3(0.92));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
}

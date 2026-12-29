shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Pelicula visual de enriquecimento (+0..+10) compativel com Godot 4.8 GL Compatibility (OpenGL 3.3).
// Preserva a geometria estrutural da arma; encantamento elemental e aplicado separadamente.

uniform vec4 base_color : source_color = vec4(0.62, 0.65, 0.70, 1.0);
uniform float base_roughness : hint_range(0.0, 1.0) = 0.48;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.80;
uniform int refine_level : hint_range(0, 10) = 0;
uniform vec4 sheen_color : source_color = vec4(0.95, 0.90, 0.65, 1.0);
uniform float cosmetic_scale : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float lvl = float(refine_level);
	float sheen_band = 0.0;
	float sparkle = 0.0;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float pulse = 0.5 + 0.5 * sin(TIME * (2.5 + lvl * 0.4));

	// +0..+2: material natural e acabamento progressivamente melhor
	float polish = clamp(lvl / 10.0, 0.0, 0.55);
	ALBEDO = base_color.rgb * (0.92 + clamp(lvl, 0.0, 2.0) * 0.04);
	ROUGHNESS = clamp(base_roughness - polish * 0.65, 0.08, 1.0);
	METALLIC = clamp(base_metallic + lvl * 0.02, 0.0, 1.0);

	// +3..+4: pelicula polida e reflexos deslizantes
	if (refine_level >= 3) {
		float slide = fract(UV.y * 1.4 - TIME * (0.45 + lvl * 0.06));
		sheen_band = smoothstep(0.42, 0.5, slide) * (1.0 - smoothstep(0.5, 0.58, slide));
	}

	// +5..+6: cintilacao e luminosidade interna
	if (refine_level >= 5) {
		sparkle = pow(max(0.0, sin(UV.x * 42.0 + TIME * 4.0) * cos(UV.y * 54.0 - TIME * 3.1)), 6.0);
	}

	vec3 glow = vec3(0.0);
	if (refine_level >= 3 && refine_level <= 4) {
		glow += sheen_color.rgb * sheen_band * 0.45;
	} else if (refine_level >= 5 && refine_level <= 6) {
		glow += sheen_color.rgb * (sheen_band * 0.65 + sparkle * 0.9 + fresnel * 0.35);
	} else if (refine_level >= 7 && refine_level <= 8) {
		// +7..+8: pelicula energetica, brilho continuo e contorno
		glow += sheen_color.rgb * (0.30 + sheen_band * 0.9 + sparkle * 1.1 + fresnel * 1.35);
	} else if (refine_level == 9) {
		// +9: reflexos intensos, pulsacao e manifestacao energetica
		glow += sheen_color.rgb * (0.45 + pulse * 0.55 + sheen_band * 1.2 + fresnel * 1.85);
	} else if (refine_level >= 10) {
		// +10: pelicula sobrenatural, ondas e aura
		float wave = 0.5 + 0.5 * sin(UV.y * 16.0 - TIME * 5.2);
		glow += mix(sheen_color.rgb, vec3(0.25, 0.95, 1.0), wave * 0.6) * (0.75 + pulse * 0.65 + fresnel * 2.4 + wave * 0.6);
	}

	EMISSION = glow * cosmetic_scale;
}

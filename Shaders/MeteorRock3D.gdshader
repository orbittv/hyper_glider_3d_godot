shader_type spatial;

uniform vec3 base_rock_color : source_color = vec3(0.36, 0.30, 0.27);
uniform vec3 ridge_color : source_color = vec3(0.62, 0.56, 0.52);
uniform vec3 rim_color : source_color = vec3(0.22, 0.78, 1.0);
uniform vec3 crack_color : source_color = vec3(0.18, 1.0, 0.52);
uniform float crack_intensity : hint_range(0.0, 3.0) = 0.0;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.15;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.82;

varying vec3 v_local_pos;
varying float v_radial_h;
varying vec4 v_vert_col;

#include "res://Shaders/Noise3DLib.gdshaderinc"

void vertex() {
	v_local_pos = VERTEX;
	v_radial_h = length(VERTEX);
	v_vert_col = COLOR;
}

void fragment() {
	// Запечённый vertex AO (COLOR.r), маска кристаллических шипов (COLOR.g) и глубина кратеров/трещин (COLOR.b)
	float ao = clamp(v_vert_col.r, 0.34, 1.0);
	float crystal_mask = smoothstep(0.45, 0.55, v_vert_col.g);
	float crevice = clamp(v_vert_col.b, 0.0, 1.0);

	// Рельефная окраска: дно кратеров темнее и пыльнее, острые хребты и кромки светлее
	float radial_h = v_radial_h;
	float detail_n = noise3(v_local_pos * 4.5);
	float ridge_t = smoothstep(0.82, 1.18, radial_h + (detail_n - 0.5) * 0.16);
	vec3 rock_col = mix(base_rock_color * 0.48, ridge_color, ridge_t) * ao;

	// Гранёные кристаллические шпили (для кристаллоносных астероидов)
	float tip_glow = smoothstep(0.92, 1.44, radial_h);
	vec3 crystal_col = mix(base_rock_color * 0.85, ridge_color * 1.28, tip_glow) * (0.72 + 0.28 * ao);

	ALBEDO = mix(rock_col, crystal_col, crystal_mask);
	METALLIC = mix(metallic_val, 0.88, crystal_mask);
	ROUGHNESS = mix(clamp(roughness_val + (1.0 - ao) * 0.16, 0.08, 1.0), 0.14, crystal_mask);

	// Контровой Fresnel-контур, чтобы силуэт 3D-метеорита объёмно читался на фоне тёмного космоса
	float fresnel = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), mix(3.1, 2.2, crystal_mask));
	vec3 emis = rim_color * fresnel * mix(0.48, 1.35, crystal_mask);

	// Внутреннее свечение граней и вершин кристаллических шпилей
	if (crystal_mask > 0.01) {
		float crys_pulse = 0.84 + 0.16 * sin(TIME * 4.8 + radial_h * 5.0);
		emis += crack_color * (0.28 + tip_glow * 0.95) * crystal_mask * crys_pulse;
	}

	// Пульсирующие плазменные/магматические трещины внутри породы (усиленные в кратерах и бороздах)
	if (crack_intensity > 0.01 && crystal_mask < 0.95) {
		float vein_a = abs(noise3(v_local_pos * 3.4) - 0.5) * 2.0;
		float vein_b = abs(noise3(v_local_pos * 6.8 + vec3(2.1)) - 0.5) * 2.0;
		float crack_mask = smoothstep(0.25, 0.02, vein_a * 0.7 + vein_b * 0.3);
		float deep_glow = clamp(crevice * 0.82 + smoothstep(1.00, 0.78, radial_h) * 0.45, 0.0, 1.15);
		float pulse = 0.78 + 0.22 * sin(TIME * 7.5 + radial_h * 6.0);
		emis += crack_color * (crack_mask * 1.85 + deep_glow) * crack_intensity * pulse * (1.0 - crystal_mask);
	}

	EMISSION = emis;
}

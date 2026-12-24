shader_type spatial;

// PBR-материал космической брони с процедурной sci-fi расшивкой бронеплит (0 текстур в памяти!)
// и неоновым контровым Fresnel-контуром (Rim Light).
uniform vec3 armor_color : source_color = vec3(0.14, 0.21, 0.35);
uniform vec3 rim_color : source_color = vec3(0.22, 0.95, 1.0);
uniform float rim_strength : hint_range(0.0, 3.0) = 0.65;
uniform float rim_power : hint_range(1.2, 6.0) = 2.9;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.80;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.26;
uniform float base_emission : hint_range(0.0, 1.5) = 0.04;
uniform float panel_scale : hint_range(0.5, 6.0) = 1.95;
uniform float seam_glow : hint_range(0.0, 1.5) = 0.06;
instance uniform float rage_seam_boost : hint_range(0.0, 1.5) = 0.0;

varying vec3 v_local_pos;

float panel_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	// Стреловидная координатная сетка обшивки (симметричная относительно продольной оси корабля X=0)
	float ax = abs(v_local_pos.x);
	vec2 hull_uv = vec2(
		ax * panel_scale * 1.15,
		(v_local_pos.z + ax * 0.42 + abs(v_local_pos.y) * 0.35) * panel_scale * 0.85
	);
	vec2 cell_id = floor(hull_uv);
	vec2 cell_f = abs(fract(hull_uv) - 0.5);

	// Технологические швы между бронеплитами + микро-фаска блика вдоль стыка
	float edge_d = max(cell_f.x, cell_f.y);
	float seam_groove = smoothstep(0.455, 0.492, edge_d);
	float seam_bevel = smoothstep(0.415, 0.455, edge_d) * (1.0 - seam_groove);

	// Вторичная диагональная ревизионная расшивка на каждой 3-й секции брони
	float plate_rnd = panel_hash(cell_id);
	float sub_seam = 0.0;
	if (plate_rnd > 0.62) {
		float diag_d = abs(cell_f.x - cell_f.y);
		sub_seam = smoothstep(0.032, 0.008, diag_d) * 0.65;
	}
	float total_seam = clamp(seam_groove + sub_seam, 0.0, 1.0);

	// Лёгкая вариация оттенка и шероховатости соседних титановых листов
	float plate_tint = mix(0.88, 1.12, plate_rnd);
	vec3 plated_albedo = armor_color * plate_tint;
	plated_albedo = mix(plated_albedo + rim_color * (seam_bevel * 0.07), armor_color * 0.42, total_seam);

	ALBEDO = plated_albedo;
	METALLIC = clamp(metallic_val + (plate_rnd - 0.5) * 0.10 - total_seam * 0.22, 0.05, 0.98);
	ROUGHNESS = clamp(roughness_val + (0.5 - plate_rnd) * 0.08 + total_seam * 0.24 - seam_bevel * 0.06, 0.06, 0.95);

	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	// Тонкое энергетическое свечение в технологических каналах брони (усиливается у Босса в Фазе Ярости)
	float rage_pulse = 0.72 + 0.28 * sin(TIME * 9.0);
	float energy_channel = seam_groove * (step(0.74, plate_rnd) * seam_glow + rage_seam_boost * rage_pulse);
	EMISSION = plated_albedo * base_emission + rim_color * (fresnel * rim_strength + energy_channel);
}

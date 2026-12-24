shader_type spatial;
render_mode unshaded, fog_disabled;

// 0 = газовый гигант, 1 = вулканическая лава, 2 = океаническая экзопланета,
// 3 = ледяная Европа с разломами, 4 = пустынная/лунная каменистая планета
uniform int planet_type = 0;
uniform vec3 band_color_a : source_color = vec3(0.76, 0.62, 0.42);
uniform vec3 band_color_b : source_color = vec3(0.48, 0.30, 0.18);
uniform vec3 accent_color : source_color = vec3(0.96, 0.86, 0.68);
uniform vec3 atmo_color : source_color = vec3(0.32, 0.86, 1.0);
uniform float seed_offset = 0.0;
uniform float emissive_strength : hint_range(0.0, 2.5) = 0.0;
uniform vec3 sun_dir = vec3(-0.55, 0.48, 0.68);

varying vec3 v_local_pos;
varying vec3 v_world_normal;

#include "res://Shaders/Noise3DLib.gdshaderinc"

float fbm2(vec3 p) {
	return noise3(p) * 0.64 + noise3(p * 2.15 + vec3(3.1, 1.7, 4.9)) * 0.36;
}

void vertex() {
	v_local_pos = normalize(VERTEX);
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = v_local_pos;
	vec3 sp = p + vec3(seed_offset * 1.37, seed_offset * 0.71, seed_offset * 2.13);
	vec3 l_dir = normalize(sun_dir);
	float ndotl = smoothstep(-0.20, 0.78, dot(v_world_normal, l_dir));

	vec3 surface_col = band_color_a;
	vec3 self_glow = vec3(0.0);

	if (planet_type == 1) {
		// Вулканический мир: тёмная базальтовая кора + пылающие реки лавы, светящиеся даже на ночной стороне!
		float crust = fbm2(sp * 3.4);
		float vein_a = abs(noise3(sp * 4.2 + vec3(0.0, TIME * 0.015, 0.0)) - 0.5) * 2.0;
		float vein_b = abs(noise3(sp * 8.4 + vec3(2.3, 0.0, 1.1)) - 0.5) * 2.0;
		float lava_mask = smoothstep(0.22, 0.03, vein_a * 0.72 + vein_b * 0.28);
		float caldera = smoothstep(0.76, 0.90, crust) * 0.85;
		float heat = clamp(lava_mask + caldera, 0.0, 1.0);
		surface_col = mix(band_color_a, band_color_b, smoothstep(0.25, 0.78, crust));
		surface_col = mix(surface_col, accent_color, heat * 0.65);
		self_glow = accent_color * heat * (0.95 + emissive_strength * 0.65);
	} else if (planet_type == 2) {
		// Океаническая экзопланета: глубокие океаны, континенты, полярные ледяные шапки и плывущие облака
		float elev = fbm2(sp * 2.65);
		float land_mask = smoothstep(0.51, 0.57, elev);
		float highland = smoothstep(0.64, 0.84, elev);
		vec3 ocean = mix(band_color_a * 0.72, band_color_a * 1.18, smoothstep(0.25, 0.52, elev));
		vec3 land = mix(band_color_b, band_color_b * 0.65 + vec3(0.26, 0.22, 0.14), highland);
		surface_col = mix(ocean, land, land_mask);
		// Полярные шапки
		float polar = smoothstep(0.72, 0.86, abs(p.y) + (elev - 0.5) * 0.14);
		surface_col = mix(surface_col, accent_color, polar * 0.90);
		// Мягкий слой движущихся облаков
		float clouds = smoothstep(0.56, 0.80, fbm2(sp * 3.8 + vec3(TIME * 0.025, 0.0, 0.0)));
		surface_col = mix(surface_col, accent_color, clouds * 0.62);
	} else if (planet_type == 3) {
		// Ледяной мир (Европа): светлый морозный панцирь и глубокие бирюзовые тектонические трещины
		float ice_base = fbm2(sp * 3.1);
		float rift_a = abs(noise3(sp * 4.8) - 0.5) * 2.0;
		float rift_b = abs(noise3(sp * 9.2 + vec3(1.5, 2.8, 0.4)) - 0.5) * 2.0;
		float rift_mask = smoothstep(0.18, 0.02, min(rift_a, rift_b * 1.15));
		surface_col = mix(band_color_a, accent_color, smoothstep(0.32, 0.82, ice_base));
		surface_col = mix(surface_col, band_color_b, rift_mask * 0.88);
	} else if (planet_type == 4) {
		// Каменистый пустынный / марсианский или лунный мир с морями и кратерными пятнами
		float terrain = fbm2(sp * 2.9);
		float detail = noise3(sp * 8.6);
		float crater_ring = smoothstep(0.68, 0.80, detail) - smoothstep(0.80, 0.90, detail) * 0.65;
		surface_col = mix(band_color_b, band_color_a, smoothstep(0.30, 0.72, terrain));
		surface_col = mix(surface_col, accent_color, clamp(crater_ring * 0.55 + smoothstep(0.76, 0.94, terrain) * 0.45, 0.0, 1.0));
	} else {
		// Газовый гигант: многослойные широтные пояса атмосферы и турбулентный Большой Вихрь
		float storm = fbm2(sp * 3.6 + vec3(TIME * 0.025, 0.0, 0.0));
		float bands = 0.5 + 0.5 * sin(p.y * 13.5 + storm * 3.4);
		float fine_bands = 0.5 + 0.5 * cos(p.y * 27.0 - storm * 2.2);
		surface_col = mix(band_color_a, band_color_b, bands * 0.78 + fine_bands * 0.22);
		float eye = exp(-dot(p - normalize(vec3(0.42, -0.22, 0.86)), p - normalize(vec3(0.42, -0.22, 0.86))) * 22.0);
		surface_col = mix(surface_col, accent_color, clamp(smoothstep(0.62, 0.92, storm) * 0.42 + eye * 0.72, 0.0, 1.0));
	}

	// Мягкий терминатор освещения (серп планеты на фоне тёмного космоса) + ночное свечение лавы
	vec3 lit_col = surface_col * (0.045 + ndotl * 0.93) + self_glow * (0.55 + (1.0 - ndotl) * 0.65);

	// Атмосферное Fresnel-сияние по освещённому лимбу планеты
	float fresnel = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 3.1);
	float limb_light = smoothstep(-0.35, 0.55, dot(v_world_normal, l_dir));
	lit_col += atmo_color * fresnel * (0.18 + limb_light * 0.92);

	ALBEDO = lit_col;
}

shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled;

uniform float tunnel_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float scroll_speed : hint_range(0.5, 10.0) = 2.2;
uniform vec4 primary_color : source_color = vec4(0.08, 0.58, 0.86, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.42, 0.14, 0.76, 1.0);
uniform float rainbow_mode : hint_range(0.0, 1.0) = 0.65;
uniform float tunnel_half_length = 105.0;
uniform int wall_style = 0;

varying float v_depth_t;
varying vec2 v_radial_dir;

#include "res://Shaders/Noise3DLib.gdshaderinc"

// Расстояние до рёбер процедурной гексагональной сотовой сетки (0 на ребре, 1 в центре соты)
float hex_edge_dist(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 h_c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - h_c.xy * s, p - (h_c.zw + 0.5) * s);
	vec2 nearest = (dot(h.xy, h.xy) < dot(h.zw, h.zw)) ? h.xy : h.zw;
	nearest = abs(nearest);
	float d = max(dot(nearest, s * 0.5), nearest.x);
	return clamp((0.5 - d) * 2.0, 0.0, 1.0);
}

void vertex() {
	// В локальном CylinderMesh Y идёт от +half_len (у камеры) до -half_len (дальний конец туннеля).
	float depth_t = clamp((tunnel_half_length - VERTEX.y) / (tunnel_half_length * 2.0), 0.0, 1.0);
	v_depth_t = depth_t;
	v_radial_dir = normalize(VERTEX.xz + vec2(0.00001));
	float v_ang = atan(v_radial_dir.y, v_radial_dir.x);

	// Плавная гравитационная воронка: в глубине туннель органично сужается и дышит гравитационными волнами
	float funnel = smoothstep(0.38, 1.0, depth_t);
	float radial_scale = mix(1.0, 0.56, funnel * funnel);
	float grav_wave = sin(depth_t * 15.0 - TIME * 3.4 + v_ang * 3.0) * 0.048 * funnel;
	VERTEX.xz *= (radial_scale + grav_wave);
}

void fragment() {
	float grav_twist = pow(v_depth_t, 2.05) * 3.2;
	float raw_angle = atan(v_radial_dir.y, v_radial_dir.x);
	float angle = raw_angle + grav_twist;
	float z_coord = v_depth_t * 18.0 - TIME * scroll_speed * 2.35;

	// Бархатное затухание у камеры (0..0.16) и полное бесшовное растворение в глубине перед сингулярностью (0.60..0.97)
	float near_fade = smoothstep(0.0, 0.16, v_depth_t);
	float far_fade = smoothstep(0.97, 0.60, v_depth_t);
	float edge_fade = near_fade * far_fade;

	vec3 base_col = mix(primary_color.rgb, secondary_color.rgb, 0.5 + 0.5 * sin(z_coord * 0.24 + angle));
	vec3 aurora_col = vec3(0.20, 0.38, 0.66) + vec3(0.20, 0.30, 0.36) * cos(z_coord * 0.28 + angle - TIME * 1.3 + vec3(0.0, 1.8, 3.6));
	vec3 wall_col = mix(base_col, aurora_col, rainbow_mode * 0.52);

	float pattern_mask = 0.0;
	vec3 accent_add = vec3(0.0);

	if (wall_style == 0) {
		// Стиль I: Квантовый Энерго-Шлюз — чёткая гексагональная обшивка стен + 6 продольных рельсов ускорителя
		vec2 hex_uv = vec2((angle / TAU) * 18.0, z_coord * 0.92);
		float h_dist = hex_edge_dist(hex_uv);
		float hex_seam = smoothstep(0.24, 0.03, h_dist);
		float hex_fill = smoothstep(0.25, 0.85, h_dist) * (0.14 + 0.14 * sin(z_coord * 0.8 + angle * 3.0));
		float rails = pow(max(0.0, cos(raw_angle * 6.0)), 10.0);
		float rail_pulse = 0.55 + 0.45 * sin(z_coord * 1.65 - TIME * 6.2);
		pattern_mask = hex_fill + hex_seam * 0.68 + rails * (0.45 + 0.45 * rail_pulse);
		accent_add = mix(primary_color.rgb, vec3(0.45, 0.96, 1.0), 0.55) * (hex_seam * 0.45 + rails * rail_pulse * 0.72);
	} else if (wall_style == 1) {
		// Стиль II: Плазменная Кротовая Нора — волокнистые спиральные рукава туманности и бегущие дуги молний
		vec3 n_pos = vec3(cos(angle * 2.0) * 1.8, sin(angle * 2.0) * 1.8, z_coord * 0.36);
		float fbm = noise3(n_pos) * 0.62 + noise3(n_pos * 2.3 + vec3(1.7)) * 0.38;
		float spiral_arm = smoothstep(0.32, 0.82, 0.5 + 0.5 * sin(angle * 3.0 + z_coord * 0.75 + fbm * 2.6));
		float arc_warp = sin(z_coord * 1.9 - TIME * 5.2) * 0.55 + (fbm - 0.5) * 1.2;
		float lightning = smoothstep(0.16, 0.015, abs(sin(angle * 4.0 + z_coord * 0.62 + arc_warp)));
		pattern_mask = spiral_arm * 0.58 + lightning * 0.85;
		accent_add = mix(primary_color.rgb, vec3(0.35, 1.0, 0.78), 0.6) * (lightning * 0.82);
	} else if (wall_style == 2) {
		// Стиль III: Призматический Разлом — гранёные кристаллические шевроны и преломляющиеся неоновые грани
		float u_c = (angle / TAU) * 12.0;
		float v_c = z_coord * 0.68 + abs(fract(u_c) - 0.5) * 1.15;
		vec2 cell = abs(fract(vec2(u_c, v_c)) - 0.5);
		float facet_edge = smoothstep(0.42, 0.495, max(cell.x, cell.y));
		float diag_rib = smoothstep(0.09, 0.01, abs(cell.x - cell.y));
		float prism_shift = 0.5 + 0.5 * sin(floor(u_c) * 1.7 + floor(v_c) * 0.9 - TIME * 2.2);
		pattern_mask = 0.16 + prism_shift * 0.24 + facet_edge * 0.66 + diag_rib * 0.48;
		vec3 prism_col = mix(primary_color.rgb, secondary_color.rgb, prism_shift);
		accent_add = (prism_col * 0.55 + vec3(0.85, 0.48, 1.0) * 0.35) * (facet_edge + diag_rib * 0.7);
	} else {
		// Стиль IV: Кольцо Сверхновой — контрастные магнитные дуги-рёбра, тёмные пылевые прожилки и золотая плазма
		float mag_ribs = pow(0.5 + 0.5 * sin(z_coord * 2.35), 5.0);
		float conduits = pow(max(0.0, cos(raw_angle * 8.0)), 8.0);
		float dust_n = noise3(vec3(v_radial_dir * 2.8, z_coord * 0.42));
		float dust_carve = smoothstep(0.28, 0.68, dust_n);
		float plasma_vein = smoothstep(0.12, 0.015, abs(dust_n - 0.48));
		pattern_mask = (mag_ribs * 0.65 + conduits * 0.58 + plasma_vein * 0.72) * mix(0.55, 1.0, dust_carve) + 0.12;
		accent_add = mix(primary_color.rgb, vec3(1.0, 0.82, 0.32), 0.62) * (mag_ribs * 0.50 + plasma_vein * 0.75 + conduits * 0.45);
	}

	float depth_shade = mix(1.0, 0.68, smoothstep(0.45, 0.92, v_depth_t));
	vec3 out_col = (wall_col * 0.78 + accent_add) * depth_shade;
	float alpha = clamp(pattern_mask * edge_fade * tunnel_intensity * 0.56, 0.0, 0.48);

	ALBEDO = out_col;
	ALPHA = alpha;
}

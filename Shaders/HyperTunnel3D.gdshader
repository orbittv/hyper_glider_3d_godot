shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled;

uniform float tunnel_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float scroll_speed : hint_range(0.5, 10.0) = 2.0;
uniform vec4 primary_color : source_color = vec4(0.08, 0.58, 0.86, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.42, 0.14, 0.76, 1.0);
uniform float rainbow_mode : hint_range(0.0, 1.0) = 0.65;
uniform float tunnel_half_length = 105.0;
uniform int wall_style = 0;

varying float v_depth_t;
varying vec2 v_radial_dir;

#include "res://Shaders/Noise3DLib.gdshaderinc"

// Мягкое расстояние до рёбер гексагональной сотовой сетки (0 на ребре, 1 в центре соты)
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

	// Плавная гравитационная воронка: в глубине туннель органично сужается и мягко дышит гравитационными волнами
	float funnel = smoothstep(0.38, 1.0, depth_t);
	float radial_scale = mix(1.0, 0.56, funnel * funnel);
	float grav_wave = sin(depth_t * 14.0 - TIME * 2.6 + v_ang * 3.0) * 0.044 * funnel;
	VERTEX.xz *= (radial_scale + grav_wave);
}

void fragment() {
	// Глубокое бархатное затухание у объектива камеры (0..0.28 — убирает мелькание по краям экрана!)
	// и бесшовное растворение в глубине перед воронкой сингулярности (0.60..0.97)
	float near_fade = smoothstep(0.0, 0.28, v_depth_t);
	float far_fade = smoothstep(0.97, 0.60, v_depth_t);
	float edge_fade = near_fade * far_fade;
	if (edge_fade * tunnel_intensity <= 0.003) {
		discard;
	}

	float grav_twist = pow(v_depth_t, 2.05) * 3.1;
	float raw_angle = atan(v_radial_dir.y, v_radial_dir.x);
	float angle = raw_angle + grav_twist;
	// Спокойная плавная прокрутка без высокочастотного мелькания на периферии зрения
	float z_coord = v_depth_t * 13.0 - TIME * scroll_speed * 1.38;

	// Мягкая базовая вуаль туманности
	float ribbon_a = 0.5 + 0.5 * sin(angle * 3.0 + z_coord * 0.62 - TIME * 1.1);
	float ribbon_b = 0.5 + 0.5 * cos(angle * 4.0 - z_coord * 0.48 + TIME * 0.9);
	float nebula_veil = smoothstep(0.24, 0.90, ribbon_a) * 0.30 + smoothstep(0.30, 0.92, ribbon_b) * 0.24;

	vec3 base_col = mix(primary_color.rgb, secondary_color.rgb, 0.5 + 0.5 * sin(z_coord * 0.22 + angle));
	vec3 aurora_col = vec3(0.18, 0.34, 0.58) + vec3(0.16, 0.26, 0.32) * cos(z_coord * 0.25 + angle - TIME * 1.0 + vec3(0.0, 1.8, 3.6));
	vec3 wall_col = mix(base_col, aurora_col, rainbow_mode * 0.50);

	float pattern_mask = nebula_veil;
	vec3 accent_add = vec3(0.0);

	if (wall_style == 0) {
		// Стиль I: Квантовый Энерго-Шлюз — деликатная полупрозрачная сотовая сетка и мягкие продольные линии
		vec2 hex_uv = vec2((angle / TAU) * 14.0, z_coord * 0.72);
		float h_dist = hex_edge_dist(hex_uv);
		float hex_seam = smoothstep(0.32, 0.04, h_dist);
		float rails = pow(max(0.0, cos(raw_angle * 6.0)), 8.0);
		float rail_wave = 0.70 + 0.30 * sin(z_coord * 0.95 - TIME * 2.4);
		pattern_mask += hex_seam * 0.32 + rails * 0.30 * rail_wave;
		accent_add = mix(primary_color.rgb, vec3(0.38, 0.90, 1.0), 0.45) * (hex_seam * 0.18 + rails * rail_wave * 0.24);
	} else if (wall_style == 1) {
		// Стиль II: Плазменная Кротовая Нора — мягкие спиральные рукава туманности и тонкие энергетические нити
		vec3 n_pos = vec3(cos(angle * 2.0) * 1.7, sin(angle * 2.0) * 1.7, z_coord * 0.32);
		float fbm = noise3(n_pos) * 0.65 + noise3(n_pos * 2.1 + vec3(1.7)) * 0.35;
		float spiral_arm = smoothstep(0.28, 0.86, 0.5 + 0.5 * sin(angle * 3.0 + z_coord * 0.65 + fbm * 2.2));
		float arc_warp = sin(z_coord * 1.15 - TIME * 2.2) * 0.45 + (fbm - 0.5) * 1.0;
		float filament = smoothstep(0.24, 0.03, abs(sin(angle * 4.0 + z_coord * 0.52 + arc_warp)));
		pattern_mask = pattern_mask * 0.65 + spiral_arm * 0.36 + filament * 0.34;
		accent_add = mix(primary_color.rgb, vec3(0.30, 0.94, 0.74), 0.45) * (filament * 0.24);
	} else if (wall_style == 2) {
		// Стиль III: Призматический Разлом — приглушённые кристаллические шевроны с плавным переливом граней
		float u_c = (angle / TAU) * 10.0;
		float v_c = z_coord * 0.54 + abs(fract(u_c) - 0.5) * 1.05;
		vec2 cell = abs(fract(vec2(u_c, v_c)) - 0.5);
		float facet_edge = smoothstep(0.36, 0.49, max(cell.x, cell.y));
		float diag_rib = smoothstep(0.14, 0.02, abs(cell.x - cell.y));
		float prism_shift = 0.5 + 0.5 * sin(floor(u_c) * 1.5 + floor(v_c) * 0.8 - TIME * 1.4);
		pattern_mask = pattern_mask * 0.70 + prism_shift * 0.14 + facet_edge * 0.28 + diag_rib * 0.22;
		vec3 prism_col = mix(primary_color.rgb, secondary_color.rgb, prism_shift);
		accent_add = (prism_col * 0.32 + vec3(0.75, 0.42, 0.96) * 0.16) * (facet_edge + diag_rib * 0.6);
	} else {
		// Стиль IV: Кольцо Сверхновой — плавные магнитные дуги и тёплые золотистые прожилки в космической пыли
		float mag_ribs = pow(0.5 + 0.5 * sin(z_coord * 1.45), 3.5);
		float conduits = pow(max(0.0, cos(raw_angle * 8.0)), 7.0);
		float dust_n = noise3(vec3(v_radial_dir * 2.5, z_coord * 0.36));
		float dust_carve = smoothstep(0.26, 0.72, dust_n);
		float plasma_vein = smoothstep(0.18, 0.025, abs(dust_n - 0.48));
		pattern_mask = pattern_mask * 0.60 + (mag_ribs * 0.28 + conduits * 0.26 + plasma_vein * 0.32) * mix(0.60, 1.0, dust_carve);
		accent_add = mix(primary_color.rgb, vec3(1.0, 0.78, 0.30), 0.50) * (mag_ribs * 0.20 + plasma_vein * 0.26 + conduits * 0.18);
	}

	float depth_shade = mix(1.0, 0.68, smoothstep(0.45, 0.92, v_depth_t));
	vec3 out_col = (wall_col * 0.72 + accent_add) * depth_shade;
	// Спокойная полупрозрачность стен (до 0.22): фактура сектора читается в глубине, но не слепит и не перекрывает космос
	float alpha = clamp(pattern_mask * edge_fade * tunnel_intensity * 0.34, 0.0, 0.22);

	ALBEDO = out_col;
	ALPHA = alpha;
}

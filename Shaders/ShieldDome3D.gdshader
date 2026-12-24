shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never;

// Кристально чистый энергетический 3D Грави-Щит с гексагональной сотовой решёткой строго по краевому Fresnel-контуру:
// центр купола остаётся полностью прозрачным (0% мутной пелены поверх корпуса глайдера!).
uniform vec4 shield_color : source_color = vec4(0.20, 0.92, 1.0, 0.45);
uniform float intensity : hint_range(0.0, 1.5) = 0.35;

varying vec3 v_local_pos;

float hex_edge_grid(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hC = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hC.xy * s, p - (hC.zw + 0.5) * s);
	vec2 g = (dot(h.xy, h.xy) < dot(h.zw, h.zw)) ? h.xy : h.zw;
	g = abs(g);
	float hex_d = max(dot(g, s * 0.5), g.x);
	return smoothstep(0.39, 0.49, hex_d);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Острый внешний контур без заливки центра (исключает эффект «мыльного пузыря»)
	float rim_tight = pow(1.0 - ndv, 4.35);
	float rim_wide = pow(1.0 - ndv, 2.75);

	// Трёхпроекционная гексагональная решётка энергетических сот без полярных швов
	float hex_xz = hex_edge_grid(v_local_pos.xz * 3.15);
	float hex_xy = hex_edge_grid(v_local_pos.xy * 3.15);
	float hex_lattice = max(hex_xz, hex_xy * 0.75);

	// Бегущий от носа к корме (+Z) энергетический импульс обтекания
	float flow_wave = 0.65 + 0.35 * sin(v_local_pos.z * 5.6 - TIME * 9.2);
	float burst_boost = clamp((intensity - 0.50) * 1.35, 0.0, 1.0);

	float mask = rim_tight * 1.38 + rim_wide * hex_lattice * (0.48 + burst_boost * 0.55) * flow_wave;
	ALBEDO = mix(shield_color.rgb, vec3(0.95, 1.0, 1.0), rim_tight * 0.45 + hex_lattice * 0.22) * 1.25;
	ALPHA = clamp(mask * shield_color.a * intensity, 0.0, 0.78);
}

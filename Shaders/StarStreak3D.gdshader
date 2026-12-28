shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, skip_vertex_transform, fog_disabled;

uniform float scroll_z = 0.0;
uniform float streak_len = 1.2;

varying float v_world_z;

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	// Бесконечная циклическая прокрутка 420 звёзд в диапазоне [-185.0 .. +16.0] целиком на GPU (0 вызовов с CPU!)
	float wrapped_z = -185.0 + mod(inst_pos.z + scroll_z + 185.0, 201.0);
	// Звёзды, уже ушедшие за плоскость угасания перед камерой (z > 6.8), схлопываются в 0 пикселей без нагрузки на фрагментный шейдер!
	if (wrapped_z - s * streak_len * 0.6 > 6.8) {
		v_world_z = 16.0;
		VERTEX = vec3(0.0);
	} else {
		vec3 local_stretched = vec3(VERTEX.x * s, VERTEX.y * s, VERTEX.z * s * streak_len);
		vec3 world_pos = vec3(inst_pos.x, inst_pos.y, wrapped_z) + local_stretched;
		v_world_z = world_pos.z;
		VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	float r = sqrt(r2);

	// Полное затухание к границам квада (r >= 1.0 -> 0.0), никаких квадратных краёв!
	float soft_core = exp(-r2 * 10.5) * smoothstep(1.0, 0.25, r);
	float soft_halo = pow(max(0.0, 1.0 - r), 2.5) * 0.46;

	// Плавное проявление звёзд из тёмной бездны космоса и мягкое угасание за 3 м до объектива камеры (z_cam ~ 9.6)
	float far_fade = smoothstep(-185.0, -95.0, v_world_z);
	float near_fade = 1.0 - smoothstep(-6.0, 6.5, v_world_z);

	float intensity = (soft_core * 1.55 + soft_halo) * far_fade * near_fade;
	ALBEDO = mix(COLOR.rgb, vec3(1.0), soft_core * 0.72) * 1.35;
	ALPHA = clamp(intensity * COLOR.a, 0.0, 1.0);
}

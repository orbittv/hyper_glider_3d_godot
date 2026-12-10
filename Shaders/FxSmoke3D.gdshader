shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

// Лёгкий объёмный шейдер космического дыма/пыли при взрывах кораблей и астероидов:
// мягкое затухание краёв по Fresnel + тёплое тлеющее ядро (heat_glow), остывающее в тёмный дым.
instance uniform vec4 smoke_color = vec4(0.14, 0.13, 0.16, 0.72);
instance uniform vec4 core_ember_color = vec4(1.0, 0.42, 0.10, 0.0);

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Мягкие полупрозрачные края облака без резких границ полигональной сферы
	float soft_edge = pow(ndotv, 1.35);
	float ember_core = pow(ndotv, 2.8) * core_ember_color.a;
	vec3 col = mix(smoke_color.rgb, core_ember_color.rgb, clamp(ember_core, 0.0, 0.92));
	ALBEDO = col;
	ALPHA = clamp(smoke_color.a * soft_edge, 0.0, 0.95);
}

shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// Объёмная плазменная сфера в 1 меш вместо 2 (горячее белое ядро + мягкая корона без резких краёв).
// Использует instance uniform, чтобы все снаряды игрока, врагов и энергетические сферы разделяли 1 PSO!
instance uniform vec4 plasma_color : source_color = vec4(0.16, 0.90, 1.0, 0.95);
instance uniform float core_sharpness = 5.0;

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float core = pow(ndv, max(1.2, core_sharpness));
	float corona = pow(ndv, 2.05);
	float pulse = 0.93 + 0.07 * sin(TIME * 20.0);

	vec3 col = mix(plasma_color.rgb, vec3(1.0), clamp(core * 1.15, 0.0, 1.0));
	ALBEDO = col * (1.36 * pulse);
	ALPHA = clamp((corona * 0.86 + core * 0.44) * plasma_color.a, 0.0, 1.0);
}

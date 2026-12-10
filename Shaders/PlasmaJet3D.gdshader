shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 core_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform vec4 flame_color : source_color = vec4(0.12, 0.86, 1.0, 1.0);
uniform vec4 tail_color : source_color = vec4(0.55, 0.18, 0.98, 1.0);
uniform float thrust_power : hint_range(0.4, 2.5) = 1.0;

void fragment() {
	// В CylinderMesh боковая поверхность использует UV.y в диапазоне [0.0 .. 0.5] от сопла к хвосту факела
	float along = clamp(UV.y * 2.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);

	// Мягкий газовый профиль по бокам струи + яркий сверхзвуковой стержень по оси сопла
	float radial_soft = pow(ndv, 1.70);
	float hot_spine = pow(ndv, 4.6) * (1.0 - along * 0.65);
	float flicker = 0.90 + 0.10 * sin(TIME * 46.0 + along * 15.0);
	float length_fade = pow(1.0 - along, 1.30);

	vec3 plume_col = mix(flame_color.rgb, tail_color.rgb, smoothstep(0.32, 0.95, along));
	vec3 col = mix(plume_col, core_color.rgb, clamp(hot_spine + (1.0 - smoothstep(0.0, 0.28, along)) * 0.65, 0.0, 1.0));

	ALBEDO = col * (1.38 * thrust_power * flicker);
	ALPHA = clamp(length_fade * radial_soft * thrust_power * 0.94, 0.0, 0.95);
}

shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// Объёмный плазменный/лазерный луч в 1 цилиндр вместо 2:
// белоснежная ось прожига в центре, мягкий неоновый ореол к боковым граням и бегущая волна энергии.
uniform vec4 beam_color : source_color = vec4(0.20, 0.96, 1.0, 0.90);
uniform float core_power = 4.6;
uniform float pulse_speed = 20.0;

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float along = clamp(UV.y * 2.0, 0.0, 1.0);
	float wave = 0.86 + 0.14 * sin(along * 26.0 - TIME * pulse_speed);

	float core = pow(ndv, core_power);
	float aura = pow(ndv, 1.65);
	float end_soft = smoothstep(0.0, 0.035, along) * smoothstep(1.0, 0.965, along);

	vec3 col = mix(beam_color.rgb, vec3(1.0), clamp(core * 1.12, 0.0, 1.0));
	ALBEDO = col * (1.42 * wave);
	ALPHA = clamp((aura * 0.80 + core * 0.48) * beam_color.a * end_soft, 0.0, 1.0);
}

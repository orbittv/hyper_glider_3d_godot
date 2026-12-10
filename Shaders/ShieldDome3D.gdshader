shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 shield_color : source_color = vec4(0.20, 0.92, 1.0, 0.45);
uniform float intensity : hint_range(0.0, 1.5) = 0.35;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	// Чистый краевой Fresnel-барьер + 3D-волны в локальных координатах без полярной UV-стяжки за соплами!
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.3);
	float scan_wave = 0.72 + 0.28 * sin(v_local_pos.z * 5.2 + TIME * 8.5);
	float hex_hint = smoothstep(0.72, 0.98, abs(sin(v_local_pos.x * 7.5) * cos(v_local_pos.z * 7.5)));

	// Центр купола остаётся прозрачным, чтобы 3D-корпус глайдера и его неон внутри читались идеально чётко
	float mask = (fresnel * 1.30 + hex_hint * fresnel * 0.32) * scan_wave;
	ALBEDO = mix(shield_color.rgb, vec3(1.0), fresnel * 0.32) * 1.22;
	ALPHA = clamp(mask * shield_color.a * intensity, 0.0, 0.74);
}

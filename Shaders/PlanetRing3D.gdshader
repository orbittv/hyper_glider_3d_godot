shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;

// Атмосферная система колец Газового Гиганта на 2 треугольниках (QuadMesh вместо 512 треугольников TorusMesh):
// мягкие концентрические пояса, щель Кассини и полутень от самой планеты на дальней дуге.
uniform vec4 ring_color_inner : source_color = vec4(0.32, 0.90, 1.0, 0.42);
uniform vec4 ring_color_outer : source_color = vec4(0.68, 0.36, 1.0, 0.28);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// Внутренний радиус 0.56 (снаружи сферы планеты r=9.5 при QuadMesh 36x36 -> 9.5/18 = 0.528), внешний 0.98
	float inner_edge = smoothstep(0.57, 0.65, r);
	float outer_edge = 1.0 - smoothstep(0.88, 0.99, r);
	float ring_window = inner_edge * outer_edge;

	// Тонкие концентрические полосы пыли и льда + тёмная щель по типу щели Кассини (r ~ 0.79)
	float band_t = clamp((r - 0.57) / 0.42, 0.0, 1.0);
	float fine_bands = 0.72 + 0.28 * sin(band_t * 42.0) * cos(band_t * 17.0 + 0.8);
	float cassini_gap = 1.0 - 0.68 * exp(-pow((band_t - 0.54) * 18.0, 2.0));

	// Мягкая тень от сферы планеты на задней половине кольца (p.y < 0 в локальной плоскости наклонённого квада)
	float shadow = 1.0 - 0.58 * smoothstep(0.0, -0.35, p.y) * (1.0 - smoothstep(0.20, 0.52, abs(p.x)));

	vec4 base_c = mix(ring_color_inner, ring_color_outer, smoothstep(0.15, 0.90, band_t));
	float alpha = ring_window * fine_bands * cassini_gap * shadow * base_c.a;
	ALBEDO = base_c.rgb * (0.95 + 0.30 * fine_bands);
	ALPHA = clamp(alpha, 0.0, 0.85);
}

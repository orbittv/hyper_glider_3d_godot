shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// Единый общий материал для всех 84 узлов FxManager3D (взрывы, искры, кольца, молнии, трассеры).
// Цвет, прозрачность и мягкость профиля передаются через per-instance параметры без дублирования материалов!
instance uniform vec4 fx_color : source_color = vec4(0.28, 0.96, 1.0, 0.75);
instance uniform float fresnel_softness = 0.0;

void fragment() {
	float ndv = abs(dot(NORMAL, VIEW));
	float soft_t = clamp(fresnel_softness, 0.0, 1.0);
	float radial = mix(1.0, pow(ndv, 1.9), soft_t);
	float hot_core = pow(ndv, 5.5) * soft_t * 0.70;
	ALBEDO = mix(fx_color.rgb, vec3(1.0), hot_core) * 1.28;
	ALPHA = clamp(fx_color.a * radial, 0.0, 1.0);
}

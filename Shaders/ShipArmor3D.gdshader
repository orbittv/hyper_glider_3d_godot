shader_type spatial;

// Лёгкий PBR-материал космической брони с неоновым контровым Fresnel-контуром (Rim Light):
// чётко отделяет крылья и грани глайдера, врагов и 3D-Боссов от тёмного фона космоса без потери FPS.
uniform vec3 armor_color : source_color = vec3(0.14, 0.21, 0.35);
uniform vec3 rim_color : source_color = vec3(0.22, 0.95, 1.0);
uniform float rim_strength : hint_range(0.0, 3.0) = 0.65;
uniform float rim_power : hint_range(1.2, 6.0) = 2.9;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.80;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.26;
uniform float base_emission : hint_range(0.0, 1.5) = 0.04;

void fragment() {
	ALBEDO = armor_color;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;

	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), rim_power);
	EMISSION = armor_color * base_emission + rim_color * (fresnel * rim_strength);
}

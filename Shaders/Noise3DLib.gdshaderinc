// Общая библиотека процедурного 3D-шума для космических шейдеров (SpaceSky, Planet3D, MeteorRock3D, TunnelSingularity3D)
// Использует highp и малые множители хэша, исключая FP16-разрывы на границах ячеек во Vulkan Forward Mobile (Adreno/Mali/RTX).

highp float hash31(highp vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

highp vec3 hash33(highp vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

float noise3(highp vec3 p) {
	highp vec3 i = floor(p);
	highp vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	highp float n000 = hash31(i);
	highp float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	highp float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	highp float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	highp float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	highp float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	highp float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	highp float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return float(mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	));
}

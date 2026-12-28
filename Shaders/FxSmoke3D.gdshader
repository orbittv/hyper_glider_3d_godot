shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

// Объёмный турбулентный 3D-дым космических взрывов (с остывающим раскалённым ядром и мягкой шумовой эрозией краёв).
instance uniform vec4 smoke_color : source_color = vec4(0.14, 0.13, 0.16, 0.72);
instance uniform vec4 core_ember_color : source_color = vec4(1.0, 0.42, 0.10, 0.0);

varying vec3 v_local_pos;

#include "res://Shaders/Noise3DLib.gdshaderinc"

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	if (smoke_color.a <= 0.008) {
		discard;
	}
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n_billow = noise3(v_local_pos * 2.85 + vec3(0.0, TIME * 0.48, -TIME * 0.35));
	// Лёгкая тригонометрическая микро-гармоника вместо второго тяжёлого 3D-шума (в 2 раза быстрее на близких к камере клубах дыма!)
	float n_detail = 0.5 + 0.5 * sin(v_local_pos.x * 11.0 - TIME * 2.2 + cos(v_local_pos.y * 9.5 + v_local_pos.z * 10.5) * 1.6);
	float turb = n_billow * 0.72 + n_detail * 0.28;

	// Мягкая эрозия краёв по мере растворения облака (убирает эффект гладкого мыльного шара!)
	float dissolve = mix(0.55, 0.05, clamp(smoke_color.a * 1.25, 0.0, 1.0));
	float soft_edge = smoothstep(dissolve, 0.92, pow(ndotv, 1.15) * (0.58 + turb * 0.68));
	float ember_core = pow(ndotv, 2.2) * smoothstep(0.28, 0.86, turb) * core_ember_color.a;

	vec3 col = mix(smoke_color.rgb * (0.76 + turb * 0.46), core_ember_color.rgb * 1.25, clamp(ember_core, 0.0, 0.95));
	ALBEDO = col;
	ALPHA = clamp(smoke_color.a * soft_edge, 0.0, 0.92);
}

shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// BODYFRAME REALISM SHADER · feixe de luz através de fumaça e poeira (módulo 8).
// Um cone aditivo, sem sombra. A luz é mais forte no centro do cone (onde há mais poeira no caminho) e some nas bordas
// e perto da fonte e do chão. Uma textura de ruído, que anda com o tempo, dá a poeira que passa dentro do feixe.

#include "res://addons/bodyframe_realism/shaders/modulos/ruido.gdshaderinc"

uniform vec4 cor : source_color = vec4(1.0, 0.94, 0.82, 1.0);
// força do feixe, de 0 a 1 (o controlador já multiplica pela intensidade do efeito)
uniform float intensidade : hint_range(0.0, 1.0) = 0.12;
// quanto a poeira dentro do feixe modula o brilho: 0 é um feixe liso, 1 é poeira bem marcada
uniform float tremulacao : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	// o centro do cone olha para a câmera de frente (normal paralela à vista); a borda é de lado e some
	float borda = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float corpo = pow(borda, 1.6);
	// UV.y vai de 0 a 1 ao longo do cone: some na fonte e ao chegar no chão
	float fim = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float poeira = bf_fbm(vec3(UV.x * 8.0, UV.y * 5.0 - TIME * 0.2, TIME * 0.05));
	float grao = mix(1.0, 0.55 + 0.9 * poeira, tremulacao);
	ALBEDO = cor.rgb;
	ALPHA = intensidade * corpo * fim * grao;
}

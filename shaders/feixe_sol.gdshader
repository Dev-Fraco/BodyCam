shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

// Feixe de sol que entra por uma abertura. O volume vai do vão (UV.y = 0) ao piso (UV.y = 1). O renderizador mobile
// não tem névoa volumétrica, então o feixe é um volume aditivo: mais forte perto do vão, mais forte onde a face se vira
// para a câmera e com poeira ondulando dentro dele.

uniform vec4 cor : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float intensidade : hint_range(0.0, 1.0) = 0.16;
uniform float queda : hint_range(0.5, 4.0) = 1.6;

float rand(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = rand(i);
	float b = rand(i + vec2(1.0, 0.0));
	float c = rand(i + vec2(0.0, 1.0));
	float d = rand(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float borda = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float perto_do_vao = pow(1.0 - UV.y, queda);
	float poeira = 0.6 + 0.4 * ruido(vec2(UV.x * 8.0, UV.y * 18.0));
	float forca = intensidade * perto_do_vao * (0.3 + 0.7 * pow(borda, 1.5)) * poeira;
	ALBEDO = cor.rgb;
	ALPHA = forca;
}

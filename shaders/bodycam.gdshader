shader_type canvas_item;

// Filtro da câmera corporal: lente olho de peixe (GoPro), granulado do sensor, vinheta, aberração cromática leve,
// dessaturação e visão noturna. Tudo num passe só, para caber no celular.
uniform float fisheye : hint_range(0.0, 1.0) = 0.35;
uniform float grao : hint_range(0.0, 0.3) = 0.07;
uniform float vinheta : hint_range(0.0, 1.0) = 0.75;
uniform float aberracao : hint_range(0.0, 0.02) = 0.0055;
uniform float halo : hint_range(0.0, 0.2) = 0.05;
uniform float dessaturacao : hint_range(0.0, 1.0) = 0.45;
uniform float noturna : hint_range(0.0, 1.0) = 0.0;
uniform float tempo = 0.0;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;

float ruido(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	// a lente curva a imagem: cada pixel da tela busca um ponto mais afastado do centro, então as bordas são
	// comprimidas e os cantos saem da moldura (preto, como numa lente olho de peixe)
	float r2 = dot(c, c);
	vec2 curvo = c * (1.0 + fisheye * 1.8 * r2);
	vec2 uv_lente = curvo + vec2(0.5);
	float dentro = step(0.0, uv_lente.x) * step(0.0, uv_lente.y) * step(uv_lente.x, 1.0) * step(uv_lente.y, 1.0);
	// a aberração cromática cresce para a borda: no centro a cor é limpa; nas bordas o vermelho e o azul se separam
	float borda = smoothstep(0.05, 0.45, r2);
	vec2 desloc = curvo * aberracao * (0.1 + 3.0 * borda);
	vec3 cor;
	cor.r = texture(tela, uv_lente + desloc).r;
	cor.g = texture(tela, uv_lente).g;
	cor.b = texture(tela, uv_lente - desloc).b;
	cor *= dentro;
	float lum = dot(cor, vec3(0.299, 0.587, 0.114));
	cor = mix(cor, vec3(lum), dessaturacao);
	cor = mix(cor, vec3(0.1, 1.0, 0.25) * lum * 1.6, noturna);
	float dist = length(c) * 1.42;
	cor *= mix(1.0, smoothstep(1.0, 0.25, dist), vinheta);
	// falha de cor na borda da lente: um halo magenta fraco, só onde a lente curva mais
	cor += borda * halo * vec3(1.0, 0.35, 1.0);
	float g = ruido(uv * vec2(1280.0, 720.0) + vec2(fract(tempo) * 97.0, tempo));
	cor += (g - 0.5) * grao;
	COLOR = vec4(clamp(cor, 0.0, 1.0), 1.0);
}

shader_type canvas_item;

// Filtro da câmera corporal: lente olho de peixe (GoPro), granulado do sensor, vinheta, aberração cromática leve,
// dessaturação, visão noturna, desfoque de movimento e bordas escuras nos quatro lados. Tudo num passe só, para caber no celular.
uniform float fisheye : hint_range(0.0, 1.0) = 0.35;
uniform float grao : hint_range(0.0, 0.3) = 0.07;
uniform float vinheta : hint_range(0.0, 1.0) = 0.75;
// as quatro bordas escurecem por igual, numa faixa de 0,16 da altura da tela (a mesma em cima, embaixo e nos lados):
// 0 não escurece, 1 apaga a borda
uniform float bordas : hint_range(0.0, 1.0) = 0.5;
uniform float aberracao : hint_range(0.0, 0.02) = 0.0055;
uniform float halo : hint_range(0.0, 0.2) = 0.05;
uniform float dessaturacao : hint_range(0.0, 1.0) = 0.45;
uniform float noturna : hint_range(0.0, 1.0) = 0.0;
uniform float tempo = 0.0;
// desfoque de movimento, medido na câmera (DesfoqueMovimento): o arrasto da imagem na tela, o quanto ela se abre a
// partir do centro (andar para a frente), o quanto gira em volta do centro (rolar) e a proporção largura / altura
uniform vec2 arrasto = vec2(0.0, 0.0);
uniform float zoom_arrasto = 0.0;
uniform float giro_arrasto = 0.0;
// o desfoque cresce para as laterais, como numa lente grande-angular, em que a imagem anda mais depressa nas bordas.
// No centro ele fica como está; nas laterais ele é este tanto a mais (1,0 = o dobro)
uniform float desfoque_laterais : hint_range(0.0, 3.0) = 1.0;
uniform float aspecto = 1.7777;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;

// o arrasto de um pixel nunca passa disso (em UV): uma virada muito brusca borra, mas não apaga a tela
const float ARRASTO_MAX = 0.06;
const int AMOSTRAS = 8;

float ruido(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// o reforço lateral: 0 até o raio de 0,3 (em alturas de tela, medido em pixels, então o círculo sai redondo) e 1 a
// partir de 0,75. Dentro do círculo o desfoque é o de antes
float reforco_em(vec2 c) {
	return smoothstep(0.3, 0.75, length(vec2(c.x * aspecto, c.y)));
}

// quanto este pixel anda na tela durante a exposição. c é a posição do pixel a partir do centro, em UV
vec2 movimento_em(vec2 c) {
	vec2 m = arrasto + c * zoom_arrasto + giro_arrasto * vec2(-c.y / aspecto, c.x * aspecto);
	float f = 1.0 + desfoque_laterais * reforco_em(c);
	m *= f;
	// o teto do arrasto cresce junto com o reforço, na mesma proporção
	float maximo = ARRASTO_MAX * f;
	float n = length(m);
	return n > maximo ? m * (maximo / n) : m;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	// a lente curva a imagem: cada pixel da tela busca um ponto mais afastado do centro, então as bordas são
	// comprimidas. A conta é dividida pelo que ela faz no canto (r2 = 0,5), para que o canto caia na borda da cena:
	// assim toda a tela tem imagem e não sobra faixa preta nas laterais
	float r2 = dot(c, c);
	float no_canto = 1.0 + fisheye * 1.8 * 0.5;
	vec2 curvo = c * (1.0 + fisheye * 1.8 * r2) / no_canto;
	vec2 uv_lente = curvo + vec2(0.5);
	// a aberração cromática cresce para a borda: no centro a cor é limpa; nas bordas o vermelho e o azul se separam
	float borda = smoothstep(0.05, 0.45, r2);
	vec2 desloc = curvo * aberracao * (0.1 + 3.0 * borda);
	vec2 m = movimento_em(c);
	vec3 cor;
	if (length(m) < 0.0004) {
		cor.r = textureLod(tela, uv_lente + desloc, 0.0).r;
		cor.g = textureLod(tela, uv_lente, 0.0).g;
		cor.b = textureLod(tela, uv_lente - desloc, 0.0).b;
	} else {
		// o desfoque: amostras ao longo do arrasto, centradas no pixel, em cada canal (com a aberração cromática)
		// nas laterais, cada pixel desloca as amostras um pouco ao acaso: as cópias da imagem viram grão, não faixas.
		// No centro o deslocamento é zero
		float jitter = (ruido(uv * vec2(1280.0, 720.0) + 7.0) - 0.5) * reforco_em(c);
		cor = vec3(0.0);
		for (int i = 0; i < AMOSTRAS; i++) {
			vec2 o = m * ((float(i) + 0.5 + jitter) / float(AMOSTRAS) - 0.5);
			cor.r += textureLod(tela, uv_lente + desloc + o, 0.0).r;
			cor.g += textureLod(tela, uv_lente + o, 0.0).g;
			cor.b += textureLod(tela, uv_lente - desloc + o, 0.0).b;
		}
		cor /= float(AMOSTRAS);
	}
	float lum = dot(cor, vec3(0.299, 0.587, 0.114));
	cor = mix(cor, vec3(lum), dessaturacao);
	cor = mix(cor, vec3(0.1, 1.0, 0.25) * lum * 1.6, noturna);
	float dist = length(c) * 1.42;
	cor *= mix(1.0, smoothstep(1.0, 0.25, dist), vinheta);
	// as quatro bordas: a distância à borda mais próxima, em alturas de tela (o x vem multiplicado pelo aspecto), e o escuro
	// vai de cheio na borda até nada a 0,16 para dentro
	float da_borda = min(min(uv.x * aspecto, (1.0 - uv.x) * aspecto), min(uv.y, 1.0 - uv.y));
	cor *= mix(1.0 - bordas, 1.0, smoothstep(0.0, 0.16, da_borda));
	// falha de cor na borda da lente: um halo magenta fraco, só onde a lente curva mais
	cor += borda * halo * vec3(1.0, 0.35, 1.0);
	float g = ruido(uv * vec2(1280.0, 720.0) + vec2(fract(tempo) * 97.0, tempo));
	cor += (g - 0.5) * grao;
	COLOR = vec4(clamp(cor, 0.0, 1.0), 1.0);
}

shader_type canvas_item;

// Filtro da câmera corporal: lente olho de peixe (GoPro), granulado do sensor, vinheta, aberração cromática leve,
// dessaturação, visão noturna, desfoque de movimento e bordas escuras nos quatro lados e os cantos pretos da moldura de GoPro. Tudo num passe só, para caber no celular.
uniform float fisheye : hint_range(0.0, 1.0) = 0.35;
uniform float grao : hint_range(0.0, 0.3) = 0.07;
uniform float vinheta : hint_range(0.0, 1.0) = 0.75;
// o escuro das quatro bordas (0 não escurece, 1 apaga a borda), numa faixa com `faixa_bordas` de largura, em alturas de
// tela. Quem manda são o BordasDinamicas (scripts/bordas_dinamicas.gd): parado é leve, correndo é mais forte, e o pouso
// dá um tranco. O padrão é o parado
uniform float bordas : hint_range(0.0, 1.0) = 0.3;
uniform float faixa_bordas : hint_range(0.0, 0.4) = 0.16;
// a oscilação da faixa, ao correr: x vale para a esquerda e a direita, y para cima e embaixo. Em cada par, um lado alarga
// e o oposto encolhe, em fração da largura
uniform vec2 oscilacao_bordas = vec2(0.0, 0.0);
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
// a tela lógica em px: a moldura de cantos mede 720 px de altura, em qualquer proporção (ver MOLDURA_RAIO)
uniform vec2 tamanho_logico = vec2(1280.0, 720.0);
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;

// o arrasto de um pixel nunca passa disso (em UV): uma virada muito brusca borra, mas não apaga a tela
const float ARRASTO_MAX = 0.06;
const int AMOSTRAS = 8;

// a moldura escura de GoPro: cantos pretos com arco redondo, medidos em alturas de 720 px. O arco tem raio MOLDURA_RAIO e o
// centro a MOLDURA_RAIO - MOLDURA_RECUO das bordas (a margem deixa as bordas retas claras); a borda macia tem MOLDURA_SUAVE
// de meia largura. O espelho em CPU, para o teste, é CameraDesenho.mascara_moldura
const float MOLDURA_RAIO = 0.265;
const float MOLDURA_RECUO = 0.02;
const float MOLDURA_SUAVE = 0.012;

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
	// a lente curva a imagem, como uma GoPro: cada pixel busca um ponto da cena um pouco mais perto ou mais longe do centro.
	// O raio é medido em pixels (p = c * (aspecto, 1)), para o círculo sair redondo; r2 vai de 0 no centro a 1 no canto.
	// A escala é 1 - beta no centro e 1 no canto, e cresce com o quadrado do raio: o centro quase não curva e as bordas
	// curvam mais. O canto cai no canto da cena, então não sobra faixa preta
	vec2 p = c * vec2(aspecto, 1.0);
	float r2 = dot(p, p) / (0.25 * (aspecto * aspecto + 1.0));
	float beta = fisheye * 0.4;
	vec2 curvo = c * ((1.0 - beta) + beta * r2);
	vec2 uv_lente = curvo + vec2(0.5);
	// a aberração cromática e a falha de cor seguem a curvatura (r2 ao quadrado): no centro a cor é limpa; nos lados e nos
	// cantos o vermelho e o azul se separam, e em cima e embaixo quase não aparecem
	float borda = r2 * r2;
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
	// as quatro bordas: cada lado tem a sua faixa, medida em alturas de tela (o x vem multiplicado pelo aspecto). A faixa
	// tem faixa_bordas de largura, e a oscilação alarga um lado e encolhe o oposto. O escuro é o produto das duas faixas:
	// nos lados só um eixo escurece, e nos cantos os dois, então o canto fica mais escuro. No centro as duas valem 1
	bool esquerda = uv.x < 0.5;
	bool em_cima = uv.y < 0.5;
	float dist_x = (esquerda ? uv.x : 1.0 - uv.x) * aspecto;
	float dist_y = em_cima ? uv.y : 1.0 - uv.y;
	vec2 osc = clamp(oscilacao_bordas, vec2(-0.5), vec2(0.5));
	float larg_x = max(faixa_bordas * (esquerda ? 1.0 + osc.x : 1.0 - osc.x), 0.001);
	float larg_y = max(faixa_bordas * (em_cima ? 1.0 + osc.y : 1.0 - osc.y), 0.001);
	cor *= mix(1.0 - bordas, 1.0, smoothstep(0.0, larg_x, dist_x) * smoothstep(0.0, larg_y, dist_y));
	// falha de cor na borda da lente: um halo magenta fraco, só onde a lente curva mais
	cor += borda * halo * vec3(1.0, 0.35, 1.0);
	float g = ruido(uv * vec2(1280.0, 720.0) + vec2(fract(tempo) * 97.0, tempo));
	cor += (g - 0.5) * grao;
	// os cantos pretos: a distância de cada pixel às bordas (espelhada para os quatro cantos), em alturas de 720 px. Dentro
	// do quadrado do canto, o preto cresce para fora do arco; nas bordas retas ele é zero, e o corte do quadrado não deixa linha
	vec2 perto = min(uv, 1.0 - uv) * tamanho_logico / 720.0;
	float centro = MOLDURA_RAIO - MOLDURA_RECUO;
	float no_quadrado = step(perto.x, centro) * step(perto.y, centro);
	float fora_do_arco = smoothstep(MOLDURA_RAIO - MOLDURA_SUAVE, MOLDURA_RAIO + MOLDURA_SUAVE, length(perto - vec2(centro)));
	cor *= 1.0 - no_quadrado * fora_do_arco;
	COLOR = vec4(clamp(cor, 0.0, 1.0), 1.0);
}

// Feixe da lanterna: um funil de luz que sai da lente. O núcleo é branco-quente e a borda tem uma franja amarela, como num
// farol de verdade. É aditivo e sem sombra, e o brilho cai até a ponta. UV.y é a distância ao longo do feixe (0 na lente, 1
// na ponta). No centro do funil a normal aponta para a câmera; na borda ela é perpendicular ao olhar.
shader_type spatial;
// Só a face de frente do funil: a de trás, somada, faria um disco brilhante no fim do feixe.
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;

uniform vec4 cor_nucleo : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 cor_franja : source_color = vec4(1.0, 0.78, 0.28, 1.0);
uniform float intensidade : hint_range(0.0, 1.0) = 0.07;
uniform float queda : hint_range(0.5, 4.0) = 2.2;

varying float distancia;

void vertex() {
	distancia = UV.y;
}

void fragment() {
	// 1 no centro do funil, 0 na borda
	float de_frente = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float nucleo = smoothstep(0.3, 1.0, de_frente);
	// a franja amarela fica na faixa da borda, onde o feixe se apaga
	float franja = exp(-pow((de_frente - 0.25) / 0.12, 2.0));
	float fundo = pow(1.0 - distancia, queda);
	ALBEDO = mix(cor_nucleo.rgb, cor_franja.rgb, clamp(franja, 0.0, 1.0));
	ALPHA = intensidade * (0.45 * nucleo + 0.9 * franja) * fundo;
}

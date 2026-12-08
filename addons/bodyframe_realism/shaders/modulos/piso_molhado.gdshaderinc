// BODYFRAME REALISM SHADER · módulo 3, piso molhado.
// Umidade no piso plano e poças nas partes baixas (o ruído marca onde a água fica). Nas poças a rugosidade cai, então a
// superfície reflete o céu e o ambiente pelo próprio PBR da cena, sem SSR (o Mobile não tem). O resto do piso molhado
// só escurece um pouco e brilha mais.

uniform float bf_umidade : hint_range(0.0, 1.0) = 0.0;
uniform float bf_poca_escala : hint_range(0.05, 2.0) = 0.35;
uniform float bf_poca_cobertura : hint_range(0.0, 1.0) = 0.5;
uniform float bf_poca_escurece : hint_range(0.0, 1.0) = 0.3;
uniform float bf_poca_rugosidade : hint_range(0.0, 0.3) = 0.03;
uniform float bf_umido_rugosidade : hint_range(0.0, 1.0) = 0.35;

void bf_piso_molhado(vec3 pw, vec3 n, inout vec3 cor, inout float rug) {
	if (bf_umidade <= 0.0) {
		return;
	}
	// só conta o que está quase na horizontal: parede não junta poça
	float plano = smoothstep(0.7, 0.95, n.y);
	// quanto maior a cobertura, mais baixo o limite e maior a área de poça
	float limite = mix(0.85, 0.35, bf_poca_cobertura);
	float mancha = bf_fbm(vec3(pw.x, 0.0, pw.z) * bf_poca_escala);
	float poca = smoothstep(limite, limite + 0.06, mancha) * plano * bf_umidade;
	float molhado = plano * bf_umidade;
	cor *= 1.0 - bf_poca_escurece * poca - 0.08 * molhado;
	rug = mix(rug * mix(1.0, bf_umido_rugosidade, molhado), bf_poca_rugosidade, poca);
}

// BODYFRAME REALISM SHADER · módulo 4, dano de superfície: fissuras, arranhões e marcas de bala.
// As marcas de bala são pontos no mundo, até 8 para a cena inteira, que o código registra no tiro (EfeitoDano.registrar).
// Cada marca só mexe na superfície perto do seu ponto, então o custo não cresce com o número de superfícies.

uniform float bf_fissuras : hint_range(0.0, 1.0) = 0.0;
uniform float bf_fissuras_escala : hint_range(0.1, 4.0) = 1.2;
uniform float bf_arranhoes : hint_range(0.0, 1.0) = 0.0;
uniform float bf_marcas : hint_range(0.0, 1.0) = 1.0;
uniform int bf_impactos_n : hint_range(0, 8) = 0;
// xyz: posição no mundo do impacto; w: raio do furo, em metros
uniform vec4 bf_impactos[8];

void bf_dano(vec3 pw, inout vec3 cor, inout float rug) {
	if (bf_fissuras > 0.0) {
		// as fissuras só aparecem em placas (a máscara) e são as curvas de nível do ruído, bem finas
		float placa = smoothstep(0.6, 0.8, bf_ruido(pw * bf_fissuras_escala * 0.5));
		// linha macia (e não um traço): a largura e o escuro são pequenos, para não parecer desenho
		float linha = 1.0 - smoothstep(0.0, 0.03, abs(bf_fbm(pw * bf_fissuras_escala * 3.0) - 0.5));
		float fenda = linha * placa * bf_fissuras;
		cor *= 1.0 - 0.4 * fenda;
		rug = mix(rug, 1.0, 0.4 * fenda);
	}
	if (bf_arranhoes > 0.0) {
		// risco: ruído bem esticado, que vira linha fina; mostra a camada de baixo, mais clara
		float risco = smoothstep(0.8, 0.95, bf_ruido(pw * vec3(70.0, 3.0, 70.0))) * bf_arranhoes;
		cor = mix(cor, cor * 1.4 + 0.02, risco * 0.5);
		rug = mix(rug, 0.5, risco * 0.4);
	}
	for (int i = 0; i < 8; i++) {
		if (i >= bf_impactos_n) {
			break;
		}
		vec4 im = bf_impactos[i];
		float r = max(im.w, 0.001);
		// a borda do furo não é círculo perfeito: o ruído tira um pouco da forma
		float d = distance(pw, im.xyz) + (bf_ruido(pw * 120.0) - 0.5) * r * 0.3;
		float furo = 1.0 - smoothstep(r * 0.5, r, d);
		float anel = smoothstep(r * 0.8, r, d) * (1.0 - smoothstep(r, r * 1.3, d));
		cor *= 1.0 - bf_marcas * 0.75 * furo;
		cor += bf_marcas * anel * 0.06;
		rug = mix(rug, 0.6, bf_marcas * furo);
	}
}

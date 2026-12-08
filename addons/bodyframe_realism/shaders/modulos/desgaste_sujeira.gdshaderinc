// BODYFRAME REALISM SHADER · módulo 6, desgaste e sujeira.
// Desgaste: em pontos do ruído a pintura sai e a superfície mostra a camada de baixo, mais clara e um pouco menos
// rugosa. Sujeira: a poeira assenta na base das peças e nas superfícies voltadas para cima, e não aparece no alto
// das paredes.

uniform float bf_desgaste : hint_range(0.0, 1.0) = 0.0;
uniform float bf_desgaste_escala : hint_range(0.1, 6.0) = 1.5;
uniform vec4 bf_cor_desgaste : source_color = vec4(0.55, 0.52, 0.47, 1.0);
uniform float bf_sujeira : hint_range(0.0, 1.0) = 0.0;
uniform float bf_sujeira_altura : hint_range(0.1, 2.5) = 0.9;
uniform vec4 bf_cor_sujeira : source_color = vec4(0.23, 0.2, 0.16, 1.0);

void bf_desgaste_sujeira(vec3 pw, vec3 n, inout vec3 cor, inout float rug) {
	if (bf_desgaste > 0.0) {
		float ponto = smoothstep(0.62, 0.78, bf_fbm(pw * bf_desgaste_escala * 4.0));
		float gasto = ponto * bf_desgaste;
		cor = mix(cor, bf_cor_desgaste.rgb, gasto * 0.6);
		rug = mix(rug, rug * 0.6, gasto);
	}
	if (bf_sujeira > 0.0) {
		float baixo = 1.0 - smoothstep(0.0, bf_sujeira_altura, pw.y - bf_piso_y);
		float topo = smoothstep(0.6, 0.95, n.y);
		float grao = 0.75 + 0.25 * bf_fbm(pw * 14.0);
		float suja = clamp(max(baixo * 0.9, topo * 0.5) * grao * bf_sujeira, 0.0, 1.0);
		cor = mix(cor, bf_cor_sujeira.rgb, suja * 0.7);
		rug = mix(rug, 0.95, suja * 0.5);
	}
}

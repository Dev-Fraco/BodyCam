// BODYFRAME REALISM SHADER · módulo 2, sombra de contato (oclusão ambiente, AO).
// Escurece a luz ambiente onde a superfície encontra o chão e nos pontos de cavidade (frestas e cantos), que o ruído
// imita. Não é SSAO, porque o renderizador Mobile não tem SSAO: é uma conta por pixel, barata e sem passe extra.
// A luz direta não é afetada, só a ambiente, como manda a oclusão ambiente física.

uniform float bf_oc_forca : hint_range(0.0, 1.0) = 0.45;
uniform float bf_oc_altura : hint_range(0.05, 2.0) = 0.7;
uniform float bf_oc_cavidade : hint_range(0.0, 1.0) = 0.3;
// oclusão pré-calculada do modelo (canal R), quando o material original já tem uma
uniform bool bf_usa_oc_textura = false;
uniform sampler2D bf_oc_textura : hint_default_white, filter_linear, repeat_enable;

float bf_oclusao(vec3 pw, vec3 n, vec2 uv) {
	// perto do chão a sombra é forte e some em torno de bf_oc_altura metros
	float contato = 1.0 - clamp((pw.y - bf_piso_y) / bf_oc_altura, 0.0, 1.0);
	contato *= contato;
	// uma superfície plana voltada para cima não está encostada no chão: só recebe um pouco, pelas cavidades
	contato *= 1.0 - 0.7 * smoothstep(0.6, 0.95, n.y);
	// paredes pegam mais contato com o chão do que uma superfície plana voltada para cima
	float vertical = 1.0 - abs(n.y);
	// cavidades: manchas escuras onde o ruído passa do limite
	float cavidade = bf_oc_cavidade * smoothstep(0.55, 0.8, bf_fbm(pw * 6.0));
	float sombra = clamp(contato * (0.5 + 0.5 * vertical) + cavidade * (1.0 - contato), 0.0, 1.0);
	float ao = 1.0 - bf_oc_forca * sombra;
	if (bf_usa_oc_textura) {
		ao *= texture(bf_oc_textura, uv).r;
	}
	return ao;
}

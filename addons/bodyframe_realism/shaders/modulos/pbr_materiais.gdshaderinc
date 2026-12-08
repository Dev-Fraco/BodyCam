// BODYFRAME REALISM SHADER · módulo 1, materiais PBR (concreto, metal, madeira, piso e parede).
// A cor e a rugosidade partem do material original do modelo: se ele tiver textura de cor, ela é usada. Por cima vêm a
// variação de tom, as manchas de rugosidade e um relevo procedural em escala de mundo. Os valores de cada tipo de
// superfície são escolhidos por EfeitoMateriaisPbr (efeitos/materiais_pbr.gd).

uniform sampler2D bf_textura_cor : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D bf_textura_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool bf_usa_normal = false;
uniform vec4 bf_cor_base : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 bf_cor_tipo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float bf_forca_tipo : hint_range(0.0, 1.0) = 0.4;
uniform float bf_variacao_cor : hint_range(0.0, 0.5) = 0.1;
uniform float bf_rugosidade : hint_range(0.0, 1.0) = 0.8;
uniform float bf_variacao_rugosidade : hint_range(0.0, 1.0) = 0.2;
uniform float bf_metalico : hint_range(0.0, 1.0) = 0.0;
uniform float bf_forca_relevo : hint_range(0.0, 1.0) = 0.5;
uniform float bf_escala : hint_range(0.05, 4.0) = 0.8;
uniform float bf_veio : hint_range(0.0, 1.0) = 0.0;
// altura do piso em metros (y do mundo): referência para a sombra de contato, a umidade e a sujeira
uniform float bf_piso_y = 0.0;

// cor e rugosidade base, antes dos outros módulos mexerem nelas
void bf_pbr_base(vec3 pw, vec2 uv, inout vec3 cor, inout float rug) {
	vec3 textura = texture(bf_textura_cor, uv).rgb;
	float manchas = bf_fbm(pw * bf_escala * 2.7);
	// veio de madeira: o ruído fica esticado na vertical, como fibra
	float veio = bf_ruido(vec3(pw.x * bf_escala * 0.5, pw.y * bf_escala * 10.0, pw.z * bf_escala * 0.5));
	float padrao = mix(manchas, veio, bf_veio);
	vec3 tipo = bf_cor_tipo.rgb * (0.85 + 0.3 * padrao);
	cor = mix(textura * bf_cor_base.rgb, tipo * textura, bf_forca_tipo);
	cor *= 1.0 + bf_variacao_cor * (2.0 * padrao - 1.0);
	float ruido_rug = bf_fbm(pw * bf_escala * 5.3) * 2.0 - 1.0;
	rug = clamp(bf_rugosidade + bf_variacao_rugosidade * ruido_rug, 0.04, 1.0);
}

// relevo: o gradiente do ruído, em espaço de mundo, vira uma normal perturbada. Não usa tangentes nem textura.
// Quatro amostras de ruído (uma no ponto e três deslocadas um pouco em cada eixo) dão o gradiente.
vec3 bf_pbr_relevo(vec3 pw, vec3 n) {
	const float e = 0.01;
	float k = bf_escala * 6.0;
	float h = bf_fbm(pw * k);
	vec3 g = vec3(bf_fbm((pw + vec3(e, 0.0, 0.0)) * k) - h,
			bf_fbm((pw + vec3(0.0, e, 0.0)) * k) - h,
			bf_fbm((pw + vec3(0.0, 0.0, e)) * k) - h) / (e * k);
	g -= n * dot(g, n);
	return normalize(n - g * bf_forca_relevo * 0.25);
}

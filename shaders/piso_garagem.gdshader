// Piso da garagem: o concreto do modelo (a cor do material wet_road do GLB), com um verniz brilhante por cima.
// O verniz é a segunda camada de reflexo (CLEARCOAT): reflete o teto e as luzes pelas sondas de reflexo do mapa.
// A luz das lâmpadas não vem dos focos (o piso tem camada própria): vem do mapa de luz tex_luz_piso, somado por cima da
// cor. As manchas, os grãos e o microrrelevo são texturas de ruído geradas em tempo de execução
// (Iluminacao.textura_piso), tileáveis e com mipmaps. Onde o verniz está gasto, o reflexo fica mais fosco.
shader_type spatial;

uniform vec4 cor_concreto = vec4(0.22, 0.22, 0.215, 1.0);
uniform sampler2D tex_variacao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_agregado : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// repetições por metro: o detalhe repete a cada 4 m e as manchas a cada 17 m
uniform float escala_detalhe = 0.25;
uniform float escala_manchas = 0.06;
uniform float forca_manchas : hint_range(0.0, 1.0) = 0.5;
uniform float forca_graos : hint_range(0.0, 1.0) = 0.4;
uniform float forca_normal : hint_range(0.0, 2.0) = 0.6;

// o concreto por baixo do verniz: quão lisa é a superfície e quanto ela reflete (o especular vai de 0 a 1; no máximo, o piso
// reflete o teto e as luzes pelas sondas; o padrão do Godot é 0,5). Com 0,05 o reflexo é nítido, como piso molhado (wet_road).
uniform float rugosidade_concreto : hint_range(0.0, 1.0) = 0.05;
uniform float especular : hint_range(0.0, 1.0) = 1.0;

// o verniz: quanto aparece e quão lisa é a superfície (quanto menor, mais nítido o reflexo)
uniform float verniz : hint_range(0.0, 1.0) = 0.6;
uniform float rugosidade_verniz : hint_range(0.0, 0.5) = 0.07;

// onde o verniz está gasto (nas manchas): menos brilho e reflexo mais borrado
uniform float desgaste : hint_range(0.0, 1.0) = 0.6;

// a luz das lâmpadas: o mapa de luz cobre a área do piso (area_luz = x0, z0, largura, profundidade, em metros)
uniform sampler2D tex_luz_piso : filter_linear, repeat_disable;
uniform vec4 area_luz = vec4(-24.0, -28.0, 48.0, 58.0);
uniform vec3 cor_luz = vec3(1.0, 0.93, 0.82);
uniform float forca_luz : hint_range(0.0, 4.0) = 1.0;

varying vec3 posicao;

void vertex() {
	// o piso não tem rotação. A malha do GLB tem as normais viradas para baixo (a face de cima sai com -Y), e por isso o
	// reflexo caía para dentro do piso e as sondas não apareciam. Aqui a normal é fixa para cima, e a tangente (+X) e a
	// binormal (-Z) seguem o mapa de normais.
	posicao = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 uv_detalhe = posicao.xz * escala_detalhe;
	float manchas = texture(tex_variacao, posicao.xz * escala_manchas).r;
	float graos = texture(tex_agregado, uv_detalhe).r;
	float gasto = smoothstep(0.5, 0.75, manchas) * desgaste;

	vec3 cor = cor_concreto.rgb * mix(1.0 - 0.3 * forca_manchas, 1.0 + 0.3 * forca_manchas, manchas);
	cor *= 1.0 - 0.35 * forca_graos * smoothstep(0.6, 0.9, graos);
	ALBEDO = cor;
	ROUGHNESS = rugosidade_concreto;
	SPECULAR = especular;

	NORMAL_MAP = texture(tex_normal, uv_detalhe).rgb;
	NORMAL_MAP_DEPTH = forca_normal;

	CLEARCOAT = verniz * (1.0 - 0.4 * gasto);
	CLEARCOAT_ROUGHNESS = clamp(rugosidade_verniz + 0.25 * gasto, 0.01, 1.0);

	// a luz das lâmpadas que cai no piso: a soma do mapa de luz, tingida pela cor do concreto
	float luz = texture(tex_luz_piso, (posicao.xz - area_luz.xy) / area_luz.zw).r;
	EMISSION = cor * cor_luz * (luz * forca_luz);
}

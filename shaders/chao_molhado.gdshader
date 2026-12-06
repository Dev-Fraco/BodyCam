// Piso da garagem: reboco cinza (grey_plaster_03, 4K) com umidade e poças. As texturas estão em
// assets/texturas/piso_garagem/ (ver LICENCA.md lá): cor, normal, rugosidade (R) com oclusão (G) e altura em 8 bits.
// Por cima, a água: a umidade forma manchas de uns metros, e as poças se juntam onde o reboco é mais fundo, com a borda
// recortada por um ruído, para o desenho de um tile só não se repetir à vista.
// As coordenadas vêm do mundo (posicao), então o piso não precisa de UV. O piso é plano e sem rotação: a tangente é o eixo
// X do mundo e a binormal é -Z, que é o que o mapa de normal (convenção OpenGL) pede para uma UV que cresce em X e em Z.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rug_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_altura : filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido_mancha : filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido_umidade : filter_linear_mipmap, repeat_enable;

// tinta sobre a cor da textura (branco = sem tinta)
uniform vec3 tom : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cor_agua : source_color = vec3(0.1, 0.102, 0.106);
// metros por repetição: escala_textura 0,5 = 2 m por tile; o ruído das poças tem 5 m por tile
uniform float escala_textura = 0.5;
uniform float escala_poca = 0.2;
uniform float escala_umidade = 0.05;
uniform float limiar_poca : hint_range(0.0, 1.0) = 0.67;
uniform float rugosidade_molhada : hint_range(0.0, 1.0) = 0.05;
uniform float forca_relevo : hint_range(0.0, 2.0) = 1.0;

varying vec3 posicao;

void vertex() {
	posicao = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 uv = posicao.xz * escala_textura;
	vec3 cor = texture(tex_cor, uv).rgb * tom;
	vec2 rug_ao = texture(tex_rug_ao, uv).rg;
	// o fundo do reboco (altura baixa) junta a água; o ruído recorta a borda da poça
	float fundo = 1.0 - texture(tex_altura, uv).r;
	float nivel = 0.6 * fundo + 0.4 * texture(ruido_mancha, posicao.xz * escala_poca).r;
	float poca = smoothstep(limiar_poca, limiar_poca + 0.05, nivel);
	// em volta da poça fica um anel mais escuro, a marca que a água deixa ao secar
	float anel = smoothstep(limiar_poca - 0.06, limiar_poca, nivel) * (1.0 - poca);
	// umidade: manchas de uns metros, mais escuras e um pouco mais lisas
	float umidade = smoothstep(0.45, 0.8, texture(ruido_umidade, posicao.xz * escala_umidade).r);
	float molhado = clamp(umidade * 0.35 + poca, 0.0, 1.0);

	ALBEDO = mix(cor * (1.0 - 0.12 * umidade) * (1.0 - 0.2 * anel), cor_agua, poca);
	ROUGHNESS = mix(rug_ao.r * (1.0 - 0.4 * umidade), rugosidade_molhada, poca);
	SPECULAR = mix(0.5, 0.7, molhado);
	AO = rug_ao.g;
	AO_LIGHT_AFFECT = 0.5;
	NORMAL_MAP = texture(tex_normal, uv).rgb;
	// dentro da poça a água alisa o relevo do reboco
	NORMAL_MAP_DEPTH = forca_relevo * (1.0 - poca);
}

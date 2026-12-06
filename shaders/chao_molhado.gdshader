// Piso de concreto industrial molhado. O concreto é fosco; as poças e as manchas de água são mais lisas, então o reflexo
// das lâmpadas aparece suave, sem parecer espelho, e a cor fica mais escura onde há água. As coordenadas vêm do mundo
// (posicao), então o piso não precisa de UV. O piso é plano e sem rotação no GLB: a tangente é o eixo X do mundo.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 cor_concreto : source_color = vec3(0.22, 0.22, 0.215);
uniform vec3 cor_agua : source_color = vec3(0.1, 0.102, 0.106);
uniform float rugosidade_seca : hint_range(0.0, 1.0) = 0.75;
uniform float rugosidade_molhada : hint_range(0.0, 1.0) = 0.2;
uniform float escala_grao = 1.2;
uniform float escala_manchas = 0.05;
uniform float escala_pocas = 0.2;
uniform float limiar_poca : hint_range(0.0, 1.0) = 0.77;
uniform float forca_relevo : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D ruido_cor : filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido_pocas : filter_linear_mipmap, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 posicao;

void vertex() {
	posicao = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 uv = posicao.xz;
	// grão do concreto: pontos de poucos centímetros
	float grao = texture(ruido_cor, uv * escala_grao).r;
	// umidade em áreas grandes (uns metros): o piso não é molhado de forma uniforme
	float umidade = smoothstep(0.45, 0.8, texture(ruido_cor, uv * escala_manchas + vec2(0.31, 0.77)).r);
	// poças: manchas de uns 30 a 50 cm, com a borda irregular; em volta fica um anel mais escuro (a marca da água)
	float bruto = texture(ruido_pocas, uv * escala_pocas).r;
	float poca = smoothstep(limiar_poca, limiar_poca + 0.1, bruto);
	float anel = smoothstep(limiar_poca - 0.12, limiar_poca, bruto) * (1.0 - poca);
	float molhado = clamp(umidade * 0.25 + poca, 0.0, 1.0);
	vec3 base = cor_concreto * (0.85 + 0.3 * grao);
	ALBEDO = mix(base, cor_agua, molhado) * (1.0 - 0.25 * anel);
	ROUGHNESS = clamp(mix(rugosidade_seca, rugosidade_molhada, molhado) + (grao - 0.5) * 0.12, 0.05, 1.0);
	SPECULAR = mix(0.4, 0.6, molhado);
	NORMAL_MAP = texture(relevo, uv * escala_grao).rgb;
	// dentro da poça a água alisa o relevo do concreto
	NORMAL_MAP_DEPTH = forca_relevo * (1.0 - poca);
}

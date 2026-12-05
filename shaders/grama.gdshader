shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Lâminas de grama de um campo (MultiMesh): cada lâmina balança com o vento. UV.y é a altura da lâmina (0 na raiz, 1 na ponta).
uniform vec4 cor_raiz : source_color = vec4(0.05, 0.11, 0.035, 1.0);
uniform vec4 cor_ponta : source_color = vec4(0.36, 0.42, 0.16, 1.0);
uniform float vento : hint_range(0.0, 0.4) = 0.10;
uniform float rajada : hint_range(0.0, 3.0) = 1.0;

void vertex() {
	// fase pela posição no mundo: lâminas vizinhas não balançam em sincronia
	vec3 origem = MODEL_MATRIX[3].xyz;
	float fase = origem.x * 0.7 + origem.z * 0.9;
	float altura = UV.y;
	float onda = sin(TIME * 2.1 * rajada + fase) * 0.6 + sin(TIME * 3.7 * rajada + fase * 1.7) * 0.4;
	VERTEX.x += onda * vento * altura * altura;
	VERTEX.z += cos(TIME * 1.7 * rajada + fase * 1.3) * vento * 0.5 * altura * altura;
}

void fragment() {
	ALBEDO = mix(cor_raiz, cor_ponta, UV.y).rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	// a lâmina é um plano vertical, então a normal real ficaria de lado e a folhagem sairia escura.
	// Usa-se a normal "para cima" (no espaço da câmera): o campo é iluminado como um tapete de grama.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;

// BODYFRAME REALISM SHADER · poeira e partículas do ambiente (módulo 7).
// Cada partícula é um quadrado que olha para a câmera (billboard), com um grão macio no centro. A cor é a da poeira
// assentada ao sol; a opacidade é baixa, porque poeira no ar é quase transparente.

uniform vec4 cor : source_color = vec4(0.86, 0.8, 0.7, 1.0);
uniform float opacidade : hint_range(0.0, 1.0) = 0.16;
// quanto da borda do grão é macia (1 = o grão inteiro vai até a borda)
uniform float suavidade : hint_range(0.05, 1.0) = 0.6;

void vertex() {
	// billboard: mantém a escala do nó, mas gira o quadrado para a câmera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float grao = 1.0 - smoothstep(suavidade * 0.5, 1.0, d);
	ALBEDO = cor.rgb * COLOR.rgb;
	ALPHA = grao * opacidade * COLOR.a;
}

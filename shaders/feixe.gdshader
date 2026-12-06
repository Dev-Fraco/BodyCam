// Feixe de luz visível: um cone que vai da lâmpada até o piso. É aditivo e sem sombra. A intensidade é maior perto da
// lâmpada, cai com a altura e some pelas bordas, então o feixe não tem contorno duro. UV.y é a altura: 0 na lâmpada, 1 no piso.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 cor : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform float intensidade : hint_range(0.0, 1.0) = 0.03;
uniform float queda : hint_range(0.5, 4.0) = 2.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;

varying float altura;

void vertex() {
	altura = UV.y;
}

void fragment() {
	// a borda some aos poucos: a faixa de transição é larga, então o contorno do feixe não aparece como linha
	float borda = smoothstep(0.0, 0.8, abs(dot(normalize(NORMAL), normalize(VIEW))));
	float fundo = pow(1.0 - altura, queda);
	float fio = 0.8 + 0.2 * texture(ruido, vec2(UV.x * 2.0, altura * 1.5)).r;
	ALBEDO = cor.rgb;
	ALPHA = cor.a * intensidade * borda * fundo * fio;
}

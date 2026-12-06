// Fumaça fina e semitransparente: cada partícula é um sprite macio que vira para a câmera. Ela clareia onde cruza um feixe
// de lâmpada (o feixe é calculado aqui, pela posição de cada lâmpada, com a mesma geometria de Iluminacao) e some perto
// da câmera, para não tapar a visão do jogador.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D puff : filter_linear, repeat_disable;
uniform vec3 cor_fumaca : source_color = vec3(0.62, 0.63, 0.66);
uniform float densidade : hint_range(0.0, 0.5) = 0.2;
uniform vec4 lampadas[20];
uniform int quantas = 20;
uniform float altura_feixe = 4.27;
uniform float meia_x = 1.55;
uniform float meia_z = 0.12;
uniform float abertura_x = 0.404;
uniform float abertura_z = 0.577;

varying vec3 centro;

void vertex() {
	centro = MODEL_MATRIX[3].xyz;
	// sprite que sempre vira para a câmera, mantendo o tamanho da partícula
	mat4 mundo = mat4(
		normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]) * length(MODEL_MATRIX[2]),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * mundo;
}

void fragment() {
	float feixe = 0.0;
	for (int i = 0; i < 20; i++) {
		if (i >= quantas) {
			break;
		}
		vec3 l = lampadas[i].xyz;
		float h = l.y - centro.y;
		if (h > 0.0 && h < altura_feixe) {
			float a = meia_x + h * abertura_x;
			float b = meia_z + h * abertura_z;
			float q = length(vec2((centro.x - l.x) / a, (centro.z - l.z) / b));
			feixe += (1.0 - smoothstep(0.3, 1.0, q)) * (1.0 - h / altura_feixe);
		}
	}
	feixe = min(feixe, 1.5);
	float casca = texture(puff, UV).a;
	float perto = smoothstep(1.5, 6.0, distance(centro, CAMERA_POSITION_WORLD));
	ALBEDO = cor_fumaca * (0.55 + 1.1 * feixe);
	ALPHA = casca * densidade * COLOR.a * perto * (0.5 + feixe);
}

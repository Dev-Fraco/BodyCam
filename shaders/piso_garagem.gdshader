// Piso da garagem: reboco cinza (grey_plaster_03, 4K). As texturas estão em assets/texturas/piso_garagem/ (ver LICENCA.md
// lá): cor, normal, e rugosidade (R) com oclusão (G). A altura em 8 bits não é usada: o piso é liso, sem poças nem umidade.
// As coordenadas vêm do mundo (posicao), então o piso não precisa de UV. O piso é plano e sem rotação: a tangente é o eixo
// X do mundo e a binormal é -Z, que é o que o mapa de normal (convenção OpenGL) pede para uma UV que cresce em X e em Z.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rug_ao : filter_linear_mipmap_anisotropic, repeat_enable;

// metros por repetição: escala_textura 0,5 = 2 m por tile
uniform float escala_textura = 0.5;
uniform float forca_relevo : hint_range(0.0, 2.0) = 1.0;

varying vec3 posicao;

void vertex() {
	posicao = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 uv = posicao.xz * escala_textura;
	ALBEDO = texture(tex_cor, uv).rgb;
	vec2 rug_ao = texture(tex_rug_ao, uv).rg;
	ROUGHNESS = rug_ao.r;
	AO = rug_ao.g;
	AO_LIGHT_AFFECT = 0.5;
	NORMAL_MAP = texture(tex_normal, uv).rgb;
	NORMAL_MAP_DEPTH = forca_relevo;
}

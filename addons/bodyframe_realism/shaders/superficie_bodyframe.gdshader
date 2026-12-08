shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// BODYFRAME REALISM SHADER · material de superfície.
// Um material só, com os módulos incluídos. Cada módulo é um arquivo em shaders/modulos/ com os seus uniforms (prefixo
// bf_). Módulo desligado fica com a força em zero: os ramos olham um uniform, que é igual em todos os pixels, então o
// custo some. O controlador (bodyframe_realism.gd) escreve os uniforms; não é preciso mexer aqui para ajustar.

#include "res://addons/bodyframe_realism/shaders/modulos/ruido.gdshaderinc"
#include "res://addons/bodyframe_realism/shaders/modulos/pbr_materiais.gdshaderinc"
#include "res://addons/bodyframe_realism/shaders/modulos/contato_sombra.gdshaderinc"
#include "res://addons/bodyframe_realism/shaders/modulos/piso_molhado.gdshaderinc"
#include "res://addons/bodyframe_realism/shaders/modulos/desgaste_sujeira.gdshaderinc"
#include "res://addons/bodyframe_realism/shaders/modulos/dano_superficie.gdshaderinc"
#include "res://addons/bodyframe_realism/shaders/modulos/aro_luz.gdshaderinc"

void fragment() {
	// posição e normal no mundo, para que o ruído não dependa da UV nem do objeto
	vec3 pw = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);

	vec3 cor;
	float rug;
	bf_pbr_base(pw, UV, cor, rug);
	bf_piso_molhado(pw, nw, cor, rug);
	bf_desgaste_sujeira(pw, nw, cor, rug);
	bf_dano(pw, cor, rug);

	if (bf_usa_normal) {
		NORMAL_MAP = texture(bf_textura_normal, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	} else if (bf_forca_relevo > 0.0) {
		NORMAL = mat3(VIEW_MATRIX) * bf_pbr_relevo(pw, nw);
	}

	AO = bf_oclusao(pw, nw, UV);
	ALBEDO = cor;
	ROUGHNESS = rug;
	METALLIC = bf_metalico;
	SPECULAR = 0.5;
}

void light() {
	if (bf_aro_forca > 0.0) {
		DIFFUSE_LIGHT += bf_aro(NORMAL, VIEW, LIGHT, LIGHT_COLOR) * ATTENUATION;
	}
}

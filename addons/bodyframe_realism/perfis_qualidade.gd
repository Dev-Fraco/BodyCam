class_name PerfisQualidade
extends RefCounted
## Perfis de qualidade por nível de aparelho. Os números são uma escolha inicial para celulares Android, pensada para
## manter o quadro estável: baixa é para aparelho de entrada (até 4 núcleos), média para o intermediário (até 6) e alta
## para o topo de linha. Em PC o automático vai para alta.
## Ajuste à vontade: cada perfil é um dicionário, e o controlador lê as chaves daqui.

const BAIXA := 0
const MEDIA := 1
const ALTA := 2

## escala_3d: fração da resolução renderizada (o resto é reamostrado para a tela)
## msaa: antisserrilhado do viewport (Viewport.MSAA_*)
## atlas_direcional, atlas_pontual: tamanho dos mapas de sombra, em pixels
## particulas: quantos grãos de poeira existem; 0 desliga
## impactos: quantas marcas de bala podem aparecer (0 a 8)
## feixes, relevo, aro, desgaste, piso_molhado, contato, dano: liga ou desliga o efeito neste nível
const PERFIS := {
	BAIXA: {
		"escala_3d": 0.75, "msaa": Viewport.MSAA_DISABLED, "atlas_direcional": 2048, "atlas_pontual": 2048,
		"particulas": 30, "impactos": 2, "feixes": false, "relevo": false, "aro": false, "desgaste": false,
		"piso_molhado": true, "contato": true, "dano": true,
	},
	MEDIA: {
		"escala_3d": 0.9, "msaa": Viewport.MSAA_2X, "atlas_direcional": 4096, "atlas_pontual": 4096,
		"particulas": 80, "impactos": 4, "feixes": true, "relevo": true, "aro": true, "desgaste": true,
		"piso_molhado": true, "contato": true, "dano": true,
	},
	ALTA: {
		"escala_3d": 1.0, "msaa": Viewport.MSAA_2X, "atlas_direcional": 4096, "atlas_pontual": 4096,
		"particulas": 160, "impactos": 8, "feixes": true, "relevo": true, "aro": true, "desgaste": true,
		"piso_molhado": true, "contato": true, "dano": true,
	},
}


## Nível automático: no Android pelos núcleos do processador; fora dele, alta.
static func nivel_automatico() -> int:
	if not OS.has_feature("android"):
		return ALTA
	var nucleos := OS.get_processor_count()
	if nucleos <= 4:
		return BAIXA
	if nucleos <= 6:
		return MEDIA
	return ALTA


## Cópia do perfil do nível pedido (fora da faixa, cai no médio).
static func perfil(nivel: int) -> Dictionary:
	var escolhido: Dictionary = PERFIS.get(nivel, PERFIS[MEDIA])
	return escolhido.duplicate()


## Escreve no viewport e no servidor de render o que o perfil pede (escala, MSAA e atlas de sombra).
static func aplicar_render(viewport: Viewport, p: Dictionary) -> void:
	if viewport == null:
		return
	viewport.scaling_3d_scale = p["escala_3d"]
	viewport.msaa_3d = p["msaa"]
	viewport.positional_shadow_atlas_size = p["atlas_pontual"]
	RenderingServer.directional_shadow_atlas_set_size(p["atlas_direcional"], false)

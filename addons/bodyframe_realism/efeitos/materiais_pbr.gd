class_name EfeitoMateriaisPbr
extends EfeitoRealismo
## Efeito 1, materiais PBR: concreto, metal, madeira, piso e parede. Cada tipo é uma predefinição (`predefinicoes`) de
## cor, rugosidade, metal, relevo, escala e veio. Dá para editar um tipo inteiro, por exemplo:
##   efeito.predefinicoes["metal"]["rugosidade"] = 0.2
## O tipo de cada superfície vem do meta "bodyframe_tipo" do nó, ou do nome dele (ver BodyframeRealism).

const TIPOS := ["concreto", "metal", "madeira", "piso", "parede"]

const PREDEFINICOES := {
	"concreto": {
		"cor": Color(0.55, 0.54, 0.52), "forca_tipo": 0.5, "variacao_cor": 0.10,
		"rugosidade": 0.9, "variacao_rugosidade": 0.1, "metalico": 0.0,
		"relevo": 0.6, "escala": 0.7, "veio": 0.0,
	},
	"metal": {
		"cor": Color(0.62, 0.63, 0.64), "forca_tipo": 0.4, "variacao_cor": 0.06,
		"rugosidade": 0.35, "variacao_rugosidade": 0.2, "metalico": 1.0,
		"relevo": 0.15, "escala": 1.5, "veio": 0.0,
	},
	"madeira": {
		"cor": Color(0.36, 0.24, 0.14), "forca_tipo": 0.6, "variacao_cor": 0.15,
		"rugosidade": 0.7, "variacao_rugosidade": 0.2, "metalico": 0.0,
		"relevo": 0.5, "escala": 1.2, "veio": 0.8,
	},
	"piso": {
		"cor": Color(0.38, 0.34, 0.27), "forca_tipo": 0.45, "variacao_cor": 0.14,
		"rugosidade": 0.85, "variacao_rugosidade": 0.2, "metalico": 0.0,
		"relevo": 0.7, "escala": 0.9, "veio": 0.0,
	},
	"parede": {
		"cor": Color(0.45, 0.42, 0.36), "forca_tipo": 0.35, "variacao_cor": 0.12,
		"rugosidade": 0.8, "variacao_rugosidade": 0.15, "metalico": 0.0,
		"relevo": 0.5, "escala": 0.8, "veio": 0.0,
	},
}

## Cópia editável das predefinições (a constante não muda).
var predefinicoes: Dictionary = PREDEFINICOES.duplicate(true)
## O relevo procedural pode ser desligado sem mexer na força (a qualidade baixa desliga). Ver PerfisQualidade.
var relevo_permitido := true


func _init() -> void:
	nome = "materiais_pbr"


## Parâmetros de um tipo de superfície. `base["tipo"]` escolhe a predefinição; sem tipo, vale "parede".
func parametros_shader(base: Dictionary = {}) -> Dictionary:
	var tipo: String = base.get("tipo", "parede")
	var p: Dictionary = predefinicoes.get(tipo, predefinicoes["parede"])
	return {
		"bf_textura_cor": base.get("textura_cor", null),
		"bf_textura_normal": base.get("textura_normal", null),
		"bf_usa_normal": base.get("usa_normal", false),
		"bf_cor_base": base.get("cor", Color.WHITE),
		"bf_cor_tipo": p["cor"],
		"bf_forca_tipo": _forca(p["forca_tipo"]),
		"bf_variacao_cor": p["variacao_cor"],
		"bf_rugosidade": p["rugosidade"],
		"bf_variacao_rugosidade": p["variacao_rugosidade"],
		"bf_metalico": p["metalico"],
		"bf_forca_relevo": _forca(p["relevo"]) if relevo_permitido else 0.0,
		"bf_escala": p["escala"],
		"bf_veio": p["veio"],
		"bf_piso_y": base.get("piso_y", 0.0),
	}

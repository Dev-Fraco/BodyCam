class_name EfeitoSombraContato
extends EfeitoRealismo
## Efeito 2, sombra de contato (oclusão ambiente). Escurece a luz ambiente junto ao chão e nas cavidades. Se o material
## original já tem oclusão pré-calculada (ao_texture), ela é multiplicada por cima.

## Força da sombra: 0 não escurece, 1 escurece o máximo.
var forca := 0.45
## Altura, em metros, em que a sombra junto ao chão some.
var altura := 0.7
## Peso das manchas de cavidade, que imitam frestas e cantos.
var cavidade := 0.3


func _init() -> void:
	nome = "contato_sombra"


func limites() -> Dictionary:
	return {"forca": [0.0, 1.0], "altura": [0.05, 2.0], "cavidade": [0.0, 1.0]}


func parametros_shader(base: Dictionary = {}) -> Dictionary:
	return {
		"bf_oc_forca": _forca(forca),
		"bf_oc_altura": altura,
		"bf_oc_cavidade": cavidade,
		"bf_usa_oc_textura": base.get("usa_ao", false),
		"bf_oc_textura": base.get("textura_ao", null),
	}

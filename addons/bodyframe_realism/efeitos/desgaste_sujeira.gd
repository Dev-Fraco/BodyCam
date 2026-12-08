class_name EfeitoDesgasteSujeira
extends EfeitoRealismo
## Efeito 6, desgaste e sujeira. O desgaste mostra a camada de baixo em pontos altos (pintura que sai). A sujeira assenta
## na base das peças e nas superfícies voltadas para cima.

## Quanto da pintura saiu: 0 nada, 1 muito.
var desgaste := 0.0
## Escala das manchas de desgaste, em metros.
var desgaste_escala := 1.5
## Cor da camada de baixo, que aparece onde a pintura saiu.
var cor_desgaste := Color(0.55, 0.52, 0.47)
## Quanta poeira assentou: 0 nada, 1 bem suja.
var sujeira := 0.0
## Altura, em metros, até onde a sujeira sobe pela base da peça.
var sujeira_altura := 0.9
## Cor da sujeira (terra seca).
var cor_sujeira := Color(0.23, 0.2, 0.16)


func _init() -> void:
	nome = "desgaste_sujeira"


func limites() -> Dictionary:
	return {
		"desgaste": [0.0, 1.0], "desgaste_escala": [0.1, 6.0],
		"sujeira": [0.0, 1.0], "sujeira_altura": [0.1, 2.5],
	}


func parametros_shader(_base: Dictionary = {}) -> Dictionary:
	return {
		"bf_desgaste": _forca(desgaste),
		"bf_desgaste_escala": desgaste_escala,
		"bf_cor_desgaste": cor_desgaste,
		"bf_sujeira": _forca(sujeira),
		"bf_sujeira_altura": sujeira_altura,
		"bf_cor_sujeira": cor_sujeira,
	}

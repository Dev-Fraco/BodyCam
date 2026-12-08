class_name EfeitoAroLuz
extends EfeitoRealismo
## Efeito 5, luz de contorno (rim light). Acende a borda de objetos iluminados por trás, como num contraluz de cinema.
## Fica zerado quando não há luz de trás, então não muda a cena de frente.

## Força do aro: 0 não aparece.
var forca := 0.35
## Estreiteza do aro: valor maior deixa só a borda mais de perfil.
var potencia := 3.5
## Cor do aro (o padrão é um branco quente, de luz do sol).
var cor := Color(1.0, 0.95, 0.85)


func _init() -> void:
	nome = "aro_luz"


func limites() -> Dictionary:
	return {"forca": [0.0, 2.0], "potencia": [1.0, 8.0]}


func parametros_shader(_base: Dictionary = {}) -> Dictionary:
	return {
		"bf_aro_forca": _forca(forca),
		"bf_aro_potencia": potencia,
		"bf_aro_cor": cor,
	}

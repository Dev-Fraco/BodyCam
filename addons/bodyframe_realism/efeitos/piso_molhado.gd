class_name EfeitoPisoMolhado
extends EfeitoRealismo
## Efeito 3, piso molhado: umidade no piso e poças nas partes baixas. Nas poças a superfície fica espelhada pela
## rugosidade baixa, e reflete o que o ambiente tem (céu, sala, probe de reflexo).

## Quanto do piso está molhado, de 0 (seco) a 1 (encharcado).
var umidade := 0.0
## Escala das poças: valor menor faz poças maiores.
var poca_escala := 0.35
## Quanto do piso vira poça: 0 quase nenhuma, 1 quase todo o piso plano.
var poca_cobertura := 0.5
## Quanto a poça escurece a cor (a água é escura por cima).
var poca_escurece := 0.3
## Rugosidade dentro da poça: baixa, para ela refletir.
var poca_rugosidade := 0.03
## Quanto a rugosidade do piso molhado cai (1 não muda nada).
var umido_rugosidade := 0.35


func _init() -> void:
	nome = "piso_molhado"


func limites() -> Dictionary:
	return {
		"umidade": [0.0, 1.0], "poca_escala": [0.05, 2.0], "poca_cobertura": [0.0, 1.0],
		"poca_escurece": [0.0, 1.0], "poca_rugosidade": [0.0, 0.3], "umido_rugosidade": [0.0, 1.0],
	}


func parametros_shader(_base: Dictionary = {}) -> Dictionary:
	return {
		"bf_umidade": _forca(umidade),
		"bf_poca_escala": poca_escala,
		"bf_poca_cobertura": poca_cobertura,
		"bf_poca_escurece": poca_escurece,
		"bf_poca_rugosidade": poca_rugosidade,
		"bf_umido_rugosidade": umido_rugosidade,
	}

class_name EfeitoDano
extends EfeitoRealismo
## Efeito 4, dano de superfície: fissuras, arranhões e marcas de bala. As marcas são registradas com `registrar` (no tiro)
## e valem para a cena inteira: até `impactos_max` ao mesmo tempo. Quando chega uma nova, a mais antiga sai.

const MAXIMO_IMPACTOS := 8

## Força das fissuras (placas de rachadura): 0 não aparece.
var fissuras := 0.0
## Tamanho das placas de fissura, em metros.
var fissuras_escala := 1.2
## Força dos arranhões (riscos finos): 0 não aparece.
var arranhoes := 0.0
## Força das marcas de bala: 0 não aparece.
var marcas := 1.0
## Quantas marcas podem aparecer ao mesmo tempo (de 0 a 8). A qualidade reduz este número em aparelhos fracos.
var impactos_max := 8

var _impactos: Array[Vector4] = []


func _init() -> void:
	nome = "dano"


func limites() -> Dictionary:
	return {
		"fissuras": [0.0, 1.0], "fissuras_escala": [0.1, 4.0], "arranhoes": [0.0, 1.0],
		"marcas": [0.0, 1.0], "impactos_max": [0.0, float(MAXIMO_IMPACTOS)],
	}


## Registra uma marca de bala: ponto no mundo e raio do furo, em metros. Devolve falso se as marcas estão desligadas.
func registrar(posicao: Vector3, raio: float = 0.08) -> bool:
	if not em_uso() or impactos_max <= 0:
		return false
	_impactos.append(Vector4(posicao.x, posicao.y, posicao.z, clampf(raio, 0.01, 0.5)))
	while _impactos.size() > int(impactos_max):
		_impactos.pop_front()
	return true


## Apaga todas as marcas (por exemplo, ao começar outra partida).
func limpar() -> void:
	_impactos.clear()


## Quantas marcas estão valendo agora: as mais novas, até `impactos_max`, e zero se o efeito está fora de uso.
func quantidade_impactos() -> int:
	if not em_uso():
		return 0
	return mini(_impactos.size(), int(impactos_max))


func parametros_shader(_base: Dictionary = {}) -> Dictionary:
	var p := {
		"bf_fissuras": _forca(fissuras),
		"bf_fissuras_escala": fissuras_escala,
		"bf_arranhoes": _forca(arranhoes),
		"bf_marcas": _forca(marcas),
	}
	p.merge(parametros_impactos())
	return p


## Só as marcas, para o controlador atualizar sem reescrever o material inteiro a cada tiro.
func parametros_impactos() -> Dictionary:
	var n := quantidade_impactos()
	var arranjo := PackedVector4Array()
	arranjo.resize(MAXIMO_IMPACTOS)
	for i in n:
		arranjo[i] = _impactos[_impactos.size() - n + i]
	return {"bf_impactos_n": n, "bf_impactos": arranjo}

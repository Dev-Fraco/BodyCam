class_name Coice
extends RefCounted
## O coice da arma: o que ela faz a cada tiro, em volta da posição de tiro. O tiro único (o primeiro de um aperto do
## gatilho) faz o cano subir 3° e a coronha recuar 2 cm. A rajada (cada tiro que vem depois de outro, no mesmo aperto)
## faz o cano subir 1,5°, afundar 0,5° abaixo da posição de tiro e voltar, em milissegundos. Todo tiro também gira a arma
## 1° para um lado, e o lado troca a cada tiro.
##
## Os ângulos são absolutos (a posição de tiro é zero) e cada tiro começa de onde a arma está naquele momento. Por isso a
## rajada não acumula: cada tiro sobe 1,5° e a arma volta à posição de tiro.
## O coice é visual: ele sobe o cano na tela, e o laser vai junto (ver Jogador._atualizar_laser), mas a bala já saiu no eixo
## real da mira (ver Jogador._atualizar_mira_real).
## O "pulso" (0 a 1) diz quanto do tiro está no pico: a animação de atirar da arma toca nesse ritmo.

## Subida do cano (rad), no tiro único e na rajada; mergulho abaixo da posição de tiro (rad); giro (rad) e inclinação
## (rad) para o lado a cada tiro; coronha para trás (m), só no tiro único.
const SUBIDA_TIRO_UNICO := PI / 60.0
const RECUO_COLHO_TIRO_UNICO := 0.02
const SUBIDA_RAJADA := PI / 120.0
const MERGULHO_RAJADA := -PI / 360.0
const GIRO_LADO := PI / 180.0
const INCLINA_LADO := PI / 240.0
## Tempos (s). O tiro único sobe em 0,04 s e volta em 0,12 s. A rajada sobe em 0,03 s, afunda em 0,045 s e volta em
## 0,06 s: um tiro inteiro leva 0,135 s.
const SUBIDA_T_UNICO := 0.04
const VOLTA_T_UNICO := 0.12
const SUBIDA_T_RAJADA := 0.03
const AFUNDA_T_RAJADA := 0.045
const VOLTA_T_RAJADA := 0.06

## A pose do coice agora: x = cano para cima (rad), y = giro para o lado (rad), z = inclinação para o lado (rad).
var angulo := Vector3.ZERO
## Quanto a coronha foi para trás agora (m).
var recuo := 0.0
## Quanto do tiro está no pico agora (0 na posição de tiro, 1 no ponto mais alto da subida).
var pulso := 0.0

var _de_angulo := Vector3.ZERO
var _de_recuo := 0.0
## Os quadros-chave do tiro em curso: [tempo (s) desde o tiro, pose no quadro, recuo no quadro].
var _quadros: Array = []
var _t := 0.0
var _lado := 1.0
## A subida que conta como pico no tiro em curso (rad): a do tiro único ou a da rajada.
var _pico := SUBIDA_TIRO_UNICO


## Um tiro: o coice começa de onde a arma está agora. rajada = true quando o tiro vem depois de outro, no mesmo aperto.
func tiro(rajada: bool) -> void:
	var lado := _lado
	_lado = -_lado
	_de_angulo = angulo
	_de_recuo = recuo
	_t = 0.0
	var giro := lado * GIRO_LADO
	var inclina := lado * INCLINA_LADO
	if rajada:
		_pico = SUBIDA_RAJADA
		var fim_afunda := SUBIDA_T_RAJADA + AFUNDA_T_RAJADA
		_quadros = [
			[SUBIDA_T_RAJADA, Vector3(SUBIDA_RAJADA, giro, inclina), 0.0],
			[fim_afunda, Vector3(MERGULHO_RAJADA, 0.0, 0.0), 0.0],
			[fim_afunda + VOLTA_T_RAJADA, Vector3.ZERO, 0.0],
		]
	else:
		_pico = SUBIDA_TIRO_UNICO
		_quadros = [
			[SUBIDA_T_UNICO, Vector3(SUBIDA_TIRO_UNICO, giro, inclina), RECUO_COLHO_TIRO_UNICO],
			[SUBIDA_T_UNICO + VOLTA_T_UNICO, Vector3.ZERO, 0.0],
		]


## Passa o tempo (s): a arma vai da pose em que o tiro começou até o próximo quadro. Sem tiro, fica na posição de tiro.
func avancar(delta: float) -> void:
	_t = minf(_t + delta, 1.0)
	var ang := _de_angulo
	var rec := _de_recuo
	var inicio := 0.0
	for quadro in _quadros:
		var fim: float = quadro[0]
		if _t < fim:
			var u := smoothstep(0.0, 1.0, (_t - inicio) / (fim - inicio))
			angulo = ang.lerp(quadro[1], u)
			recuo = lerpf(rec, quadro[2], u)
			_atualizar_pulso()
			return
		ang = quadro[1]
		rec = quadro[2]
		inicio = fim
	angulo = ang
	recuo = rec
	_atualizar_pulso()


## Zera o coice: a arma volta à posição de tiro (ao reviver).
func repor() -> void:
	angulo = Vector3.ZERO
	recuo = 0.0
	pulso = 0.0
	_de_angulo = Vector3.ZERO
	_de_recuo = 0.0
	_quadros = []
	_t = 0.0


func _atualizar_pulso() -> void:
	pulso = clampf(angulo.x / _pico, 0.0, 1.0)

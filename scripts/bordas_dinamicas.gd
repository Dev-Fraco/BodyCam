class_name BordasDinamicas
extends RefCounted
## As bordas escuras da câmera corporal, que reagem ao corpo do jogador como uma lente de verdade: parado, elas ficam
## levemente escuras; andando, um pouco mais; correndo, mais escuras e mais largas, com uma oscilação que segue a passada;
## ao parar de correr, somem devagar; e ao pousar de um pulo ou de uma queda, dão um tranco que decai.
## Não sabe de cena nem de shader: a cada quadro recebe o estado do jogador e diz quanto escurecer. O filtro
## (shaders/bodycam.gdshader) escurece só a faixa das bordas, então o centro da tela fica como está.

## O escuro na borda (0 a 1) em cada estado. Parado é leve; correndo é o mais forte, sem apagar a borda.
const ESCURO_PARADO := 0.30
const ESCURO_ANDANDO := 0.42
const ESCURO_CORRENDO := 0.60
## A largura da faixa escura, em alturas de tela (o shader tinha 0,16). Correndo, a faixa alarga um pouco.
const FAIXA_PARADO := 0.16
const FAIXA_CORRENDO := 0.20
## Quanto a faixa oscila ao correr, em fração da largura: um lado alarga e o oposto encolhe, no ritmo da passada.
const OSCILACAO_CORRENDO := 0.10
## O tranco do pouso: quanto o escuro sobe no pico, e quão depressa ele some (1/s).
const TRANCO_POUSO := 0.10
const DECAIMENTO_TRANCO := 4.0
## A queda (m/s) que começa a dar tranco e a que dá o tranco inteiro. Um degrau pequeno não tranca.
const QUEDA_MINIMA := 2.0
const QUEDA_TRANCO_CHEIA := 9.0
## Quão depressa cada valor segue o alvo (1/s). O escuro sobe depressa e desce devagar, para sumir aos poucos.
const SUBIDA := 5.0
const DESCIDA := 1.0
## A oscilação entra e sai depressa (1/s), para acompanhar a passada sem ficar para trás.
const TAXA_OSCILACAO := 8.0
## Velocidades (m/s) em que o efeito passa de parado a andando, e de andando a correndo: as do próprio jogador.
const VEL_PARADO := 0.3
const VEL_ANDANDO := Jogador.VELOCIDADE_ANDAR
const VEL_CORRENDO := Jogador.VELOCIDADE_CORRER

## O que o filtro lê a cada quadro. escuro: quanto a borda escurece (0 a 1), já com o tranco. faixa: a largura da faixa,
## em alturas de tela. oscilacao: quanto cada par de lados alarga e encolhe (x: esquerda e direita; y: cima e embaixo),
## em fração da largura. Zero parado e no ar.
var escuro := ESCURO_PARADO
var faixa := FAIXA_PARADO
var oscilacao := Vector2.ZERO

var _escuro := ESCURO_PARADO
var _faixa := FAIXA_PARADO
## 0 a 1: quanto o jogador corre no chão (comanda a oscilação).
var _correndo := 0.0
## 0 a 1: o tranco do último pouso, que decai.
var _tranco := 0.0
var _no_ar := false
## A maior velocidade de queda (m/s, negativa) desde que o jogador saiu do chão.
var _queda := 0.0


## Um quadro. dt é o tempo do quadro (s). Do jogador vêm: no_chao, a velocidade no chão (m/s), a vertical (m/s, para cima
## é positiva) e a fase da passada (um passo por unidade, a mesma que move a câmera).
func atualizar(dt: float, no_chao: bool, velocidade: float, vel_y: float, ciclo: float) -> void:
	if dt <= 0.0:
		return
	var andando := smoothstep(VEL_PARADO, VEL_ANDANDO, velocidade)
	var correndo := smoothstep(VEL_ANDANDO, VEL_CORRENDO, velocidade)
	var escuro_alvo := lerpf(lerpf(ESCURO_PARADO, ESCURO_ANDANDO, andando), ESCURO_CORRENDO, correndo)
	var faixa_alvo := lerpf(FAIXA_PARADO, FAIXA_CORRENDO, correndo)
	_escuro = _aproximar(_escuro, escuro_alvo, SUBIDA if escuro_alvo > _escuro else DESCIDA, dt)
	_faixa = _aproximar(_faixa, faixa_alvo, SUBIDA if faixa_alvo > _faixa else DESCIDA, dt)
	# a passada só existe no chão: no ar a oscilação some, e volta ao pousar
	_correndo = _aproximar(_correndo, correndo if no_chao else 0.0, TAXA_OSCILACAO, dt)
	if not no_chao:
		_no_ar = true
		_queda = minf(_queda, vel_y)
	elif _no_ar:
		# acabou de pousar: a queda que o jogador fez no ar dá o tranco (um degrau pequeno não dá)
		_tranco = maxf(_tranco, clampf((-_queda - QUEDA_MINIMA) / (QUEDA_TRANCO_CHEIA - QUEDA_MINIMA), 0.0, 1.0))
		_no_ar = false
		_queda = 0.0
	_tranco *= exp(-DECAIMENTO_TRANCO * dt)
	escuro = clampf(_escuro + TRANCO_POUSO * _tranco, 0.0, 1.0)
	faixa = _faixa
	var fase := ciclo * PI
	oscilacao = Vector2(cos(fase), absf(sin(fase)) * 2.0 - 1.0) * (OSCILACAO_CORRENDO * _correndo)


## Aproxima o valor do alvo, com a taxa dada (1/s), sem depender do tamanho do quadro.
static func _aproximar(atual: float, alvo: float, taxa: float, dt: float) -> float:
	return lerpf(atual, alvo, 1.0 - exp(-taxa * dt))

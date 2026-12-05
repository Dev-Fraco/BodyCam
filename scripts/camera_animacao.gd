class_name CameraAnimacao
extends RefCounted
## O que muda com o tempo na câmera corporal: o REC pisca, o nome da câmera digita e de vez em quando treme, o ID
## embaralha os últimos dígitos de vez em quando, o relógio é o do aparelho (com o fuso) e a bateria desce devagar e
## pisca quando está baixa. Tudo aqui é função do tempo, sem estado, para o teste conferir cada instante.

const NOME_CAMERA := "CAMERA CORPORAL"
const ID_CAMERA := "X81273640"
const BATERIA_INICIAL := 92
## Segundos de uso para a bateria perder 1 ponto.
const SEGUNDOS_POR_PONTO := 45.0
const BATERIA_BAIXA := 15
const CICLO_REC := 1.2
## Dentro do ciclo do REC, o ponto fica aceso por este tempo (s); o resto do ciclo ele fica apagado.
const REC_ACESO := 0.8
## Tempo (s) por letra quando o nome da câmera digita.
const DIGITACAO := 0.05
const CICLO_NOME := 9.0
const TREMOR_NOME_INICIO := 6.0
const TREMOR_NOME_FIM := 6.12
const CICLO_ID := 8.0
const ID_EMBARALHA_INICIO := 3.0
const ID_EMBARALHA_FIM := 3.4
## Tempo (s) entre uma troca de dígitos e a próxima, enquanto o ID embaralha.
const ID_PASSO := 0.08


## O ponto do REC está aceso neste instante?
static func rec_aceso(t: float) -> bool:
	return fmod(t, CICLO_REC) < REC_ACESO


## Quantas letras do nome já apareceram neste instante: o nome digita no começo e fica inteiro depois.
static func letras_em(total: int, t: float) -> int:
	return clampi(int(t / DIGITACAO), 0, total)


## Opacidade do nome: 1 normalmente; por um instante a cada ciclo ele treme (fica mais apagado).
static func opacidade_nome(t: float) -> float:
	var fase := fmod(t, CICLO_NOME)
	return 0.35 if fase >= TREMOR_NOME_INICIO and fase < TREMOR_NOME_FIM else 1.0


## O ID da câmera. Num instante de cada ciclo, os últimos quatro dígitos embaralham e depois voltam ao normal.
static func id_em(t: float) -> String:
	var ciclo := int(floor(t / CICLO_ID))
	var fase := t - float(ciclo) * CICLO_ID
	if fase < ID_EMBARALHA_INICIO or fase >= ID_EMBARALHA_FIM:
		return ID_CAMERA
	var passo := int((fase - ID_EMBARALHA_INICIO) / ID_PASSO)
	var digitos := (ciclo * 7919 + passo * 104729) % 10000
	return ID_CAMERA.substr(0, ID_CAMERA.length() - 4) + "%04d" % digitos


## A linha do relógio, como no mockup: data, hora do aparelho e fuso (2026-12-05   14:23:17   -03).
static func linha_data_hora(d: Dictionary, fuso_minutos: int) -> String:
	return "%04d-%02d-%02d   %02d:%02d:%02d   %s" % [int(d["year"]), int(d["month"]), int(d["day"]),
		int(d["hour"]), int(d["minute"]), int(d["second"]), formato_fuso(fuso_minutos)]


## O fuso em horas, com minutos quando não é hora cheia: -180 minutos vira "-03", 330 vira "+05:30".
static func formato_fuso(minutos: int) -> String:
	var m := absi(minutos)
	var texto := "%s%02d" % ["-" if minutos < 0 else "+", m / 60]
	if m % 60 != 0:
		texto += ":%02d" % (m % 60)
	return texto


## A carga da bateria, em %: começa em 92 e desce 1 ponto a cada SEGUNDOS_POR_PONTO, sem passar de 1.
static func bateria_em(segundos: float) -> int:
	return clampi(BATERIA_INICIAL - int(maxf(segundos, 0.0) / SEGUNDOS_POR_PONTO), 1, BATERIA_INICIAL)


## Quantas barras da bateria acendem, de 0 a 4: cada barra é um quarto da carga.
static func barras_da_bateria(nivel: int) -> int:
	return clampi(ceili(float(nivel) / 25.0), 0, 4)


## A bateria aparece neste instante? Com a carga baixa ela pisca: meio segundo acesa, meio segundo apagada.
static func bateria_visivel(nivel: int, t: float) -> bool:
	return nivel > BATERIA_BAIXA or fmod(t, 1.0) < 0.5

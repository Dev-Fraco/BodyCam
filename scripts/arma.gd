class_name Arma
extends RefCounted
## Uma arma e o estado dela: munição, recarga, cadência, precisão e a sequência de tiros (tiro único ou rajada). Os
## números são de jogo (ajustáveis no CATALOGO). Quem atira decide o resto (raio, dano, som, coice): aqui só fica o que
## é da arma.

## Duas armas: a pistola (semiautomática, 9 mm, a arma inicial) e o SCAR-H (fuzil automático). O SCAR-H leva os números que
## eram do AK-47 (dano, cadência, pente, preço e balística de 7,62 × 39), para o balanço não mudar com a troca de modelo.
## "velocidade" é a velocidade de boca da bala (m/s), "calibre" o diâmetro (m) e "massa" a da bala (kg): com eles a
## bala tem a trajetória real (queda e arrasto). A 9 mm sai a uns 350 m/s; o 7,62 × 39, a uns 715 m/s.
## Preço: por enquanto todas as armas são grátis (0). Os preços de antes eram 200 (pistola) e 2700 (SCAR-H).
const CATALOGO := {
	&"pistola": {"nome": "Pistola", "dano": 34.0, "cadencia": 0.16, "pente": 17, "reserva": 51, "recarga": 2.2, "precisao": 0.010, "auto": false, "preco": 0,
		"velocidade": 350.0, "calibre": 0.009, "massa": 0.008},
	&"scar": {"nome": "SCAR-H", "dano": 33.0, "cadencia": 0.092, "pente": 30, "reserva": 90, "recarga": 2.6, "precisao": 0.008, "auto": true, "preco": 0,
		"velocidade": 715.0, "calibre": 0.00762, "massa": 0.008},
	## O soco é corpo a corpo: sem munição nem bala. "alcance" é a distância (m) do centro de quem soca até o do alvo.
	&"soco": {"nome": "Soco", "dano": 35.0, "cadencia": 0.45, "pente": 0, "reserva": 0, "recarga": 0.0, "precisao": 0.0,
		"auto": false, "preco": 0, "velocidade": 0.0, "calibre": 0.0, "massa": 0.0, "corpo_a_corpo": true, "alcance": 1.3},
}

var id: StringName
var nome: String
var dano: float
var auto: bool
var preco: int
var velocidade: float
var calibre: float
var massa: float
var corpo_a_corpo := false
var alcance := 0.0
var pente: int
var reserva: int
var municao: int
var _cadencia: float
var _precisao: float
var _recarga: float
var _proximo_tiro := 0.0
var _tiros_seguidos := 0
var _recarga_ate := -1.0
## Munição infinita (o jogador tem; ver Combatente._municao_infinita): a bala não sai do pente e a recarga nem começa,
## porque o pente nunca fica abaixo do cheio. O bot segue com a munição contada.
var infinita := false


func _init(arma_id: StringName = &"pistola") -> void:
	id = arma_id if CATALOGO.has(arma_id) else &"pistola"
	var d: Dictionary = CATALOGO[id]
	nome = String(d["nome"])
	dano = float(d["dano"])
	auto = bool(d["auto"])
	preco = int(d["preco"])
	velocidade = float(d["velocidade"])
	calibre = float(d["calibre"])
	massa = float(d["massa"])
	corpo_a_corpo = bool(d.get("corpo_a_corpo", false))
	alcance = float(d.get("alcance", 0.0))
	pente = int(d["pente"])
	reserva = int(d["reserva"])
	municao = pente
	_cadencia = float(d["cadencia"])
	_precisao = float(d["precisao"])
	_recarga = float(d["recarga"])


## O intervalo entre dois tiros (s): a cadência. O golpe do soco usa o mesmo tempo, para acabar junto com o próximo soco.
func cadencia() -> float:
	return _cadencia


func pode_atirar(agora: float) -> bool:
	return (infinita or municao > 0 or corpo_a_corpo) and not recarregando() and agora >= _proximo_tiro


## Gasta uma bala. Quem atira consulta antes em_rajada() para saber qual coice a arma dá (ver Coice).
func registrar_tiro(agora: float) -> void:
	_tiros_seguidos += 1
	if not corpo_a_corpo and not infinita:
		municao -= 1
	_proximo_tiro = agora + _cadencia


## O próximo tiro é de rajada? O primeiro tiro de um aperto do gatilho é tiro único; o que vem depois de outro, no mesmo
## aperto, é rajada. Soltar o gatilho (parar) faz o próximo tiro ser único de novo.
func em_rajada() -> bool:
	return _tiros_seguidos > 0


## Soltou o gatilho: a sequência de tiros acaba, e o próximo tiro é único.
func parar() -> void:
	_tiros_seguidos = 0


## Abertura do tiro (rad). Anda, correr, agachar e mirar mudam a precisão; disparar sem parar piora.
func dispersao(movimento: float, agachado: bool, mirando: bool) -> float:
	var base: float = _precisao * (1.0 + 2.0 * clampf(movimento, 0.0, 1.0))
	if agachado:
		base *= 0.6
	if mirando:
		base *= 0.7
	return base + 0.0015 * float(mini(_tiros_seguidos, 20))


func recarregando() -> bool:
	return _recarga_ate >= 0.0


## Quanto da recarga já passou, de 0 a 1 (a animação da arma lê este valor). Fora da recarga, é 0.
func progresso_recarga(agora: float) -> float:
	if not recarregando():
		return 0.0
	return clampf(1.0 - (_recarga_ate - agora) / _recarga, 0.0, 1.0)


func iniciar_recarga(agora: float) -> bool:
	if infinita or recarregando() or municao >= pente or reserva <= 0:
		return false
	_recarga_ate = agora + _recarga
	return true


## Termina a recarga quando o tempo passa. Devolve true só na hora em que a recarga termina.
func concluir_recarga(agora: float) -> bool:
	if not recarregando() or agora < _recarga_ate:
		return false
	var pega: int = mini(pente - municao, reserva)
	municao += pega
	reserva -= pega
	_recarga_ate = -1.0
	_tiros_seguidos = 0
	return true

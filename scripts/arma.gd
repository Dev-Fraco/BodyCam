class_name Arma
extends RefCounted
## Uma arma e o estado dela: munição, recarga, cadência e recuo. Os números são de jogo (ajustáveis no CATALOGO).
## Quem atira decide o resto (raio, dano, som): aqui só fica o que é da arma.

const CATALOGO := {
	&"pistola": {"nome": "Pistola", "dano": 34.0, "cadencia": 0.16, "pente": 13, "reserva": 39, "recarga": 2.2, "precisao": 0.010, "recuo": 0.035, "auto": false, "preco": 200},
	&"smg": {"nome": "Submetralhadora", "dano": 26.0, "cadencia": 0.075, "pente": 30, "reserva": 90, "recarga": 2.3, "precisao": 0.018, "recuo": 0.030, "auto": true, "preco": 1250},
	&"rifle": {"nome": "Rifle de assalto", "dano": 33.0, "cadencia": 0.092, "pente": 30, "reserva": 90, "recarga": 2.6, "precisao": 0.008, "recuo": 0.055, "auto": true, "preco": 2700},
}

var id: StringName
var nome: String
var dano: float
var auto: bool
var preco: int
var pente: int
var reserva: int
var municao: int
var _cadencia: float
var _precisao: float
var _recuo: float
var _recarga: float
var _proximo_tiro := 0.0
var _tiros_seguidos := 0
var _recarga_ate := -1.0


func _init(arma_id: StringName = &"pistola") -> void:
	id = arma_id if CATALOGO.has(arma_id) else &"pistola"
	var d: Dictionary = CATALOGO[id]
	nome = String(d["nome"])
	dano = float(d["dano"])
	auto = bool(d["auto"])
	preco = int(d["preco"])
	pente = int(d["pente"])
	reserva = int(d["reserva"])
	municao = pente
	_cadencia = float(d["cadencia"])
	_precisao = float(d["precisao"])
	_recuo = float(d["recuo"])
	_recarga = float(d["recarga"])


func pode_atirar(agora: float) -> bool:
	return municao > 0 and not recarregando() and agora >= _proximo_tiro


## Gasta uma bala e devolve o recuo do tiro: x = quanto a mira sobe (rad), y = quanto ela desvia para o lado (rad).
func registrar_tiro(agora: float) -> Vector2:
	var sequencia: int = mini(_tiros_seguidos, 12)
	var subida: float = _recuo * (1.0 + 0.06 * float(sequencia))
	var lado: float = _recuo * 0.7 * sin(float(_tiros_seguidos) * 1.3)
	_tiros_seguidos += 1
	municao -= 1
	_proximo_tiro = agora + _cadencia
	return Vector2(subida, lado)


## Soltou o gatilho: a rajada acaba e o recuo volta ao início.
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


func iniciar_recarga(agora: float) -> bool:
	if recarregando() or municao >= pente or reserva <= 0:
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

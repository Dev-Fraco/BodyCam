class_name Sons
extends RefCounted
## Sons do jogo: tiros, recargas e passos vêm de gravações reais (CC0) em OGG, em assets/sons/. Este arquivo só escolhe
## o arquivo certo para cada ação; quem toca o som é o jogador (jogador.gd), que varia o tom a cada uso.
## tiro() é o tiro gerado em código do protótipo; fica porque o teste de som depende dele.

const TAXA := 44100
const PASTA := "res://assets/sons/"
## Passos por piso. Concreto tem seis (três de cada pé); grama, um de cada pé; cascalho, um só (o tom varia).
const PASSOS := {
	"concreto": ["passos/concreto_l1.ogg", "passos/concreto_r1.ogg", "passos/concreto_l2.ogg",
		"passos/concreto_r2.ogg", "passos/concreto_l3.ogg", "passos/concreto_r3.ogg"],
	"grama": ["passos/grama_l1.ogg", "passos/grama_r1.ogg"],
	"cascalho": ["passos/cascalho.ogg"],
}
## Quantos sons diferentes um passo pode ter. O jogador sorteia entre 0 e este valor menos um; um piso com menos
## arquivos repete os seus.
const PASSO_VARIANTES := 6

static var _cache := {}


## Tiro original do protótipo, gerado em código (o teste de som depende dele).
static func tiro(potencia: float = 1.0, duracao: float = 0.6) -> AudioStreamWAV:
	var n: int = int(TAXA * duracao)
	var dados := PackedByteArray()
	dados.resize(n * 2)
	var rng := _rng(7)
	var passa_baixa := 0.0
	for i in n:
		var t: float = float(i) / float(TAXA)
		var ruido: float = rng.randf_range(-1.0, 1.0)
		passa_baixa = passa_baixa + 0.25 * (ruido - passa_baixa)
		var estalo: float = ruido * exp(-t * 900.0)
		var corpo: float = (sin(TAU * 95.0 * t) * 0.9 + sin(TAU * 48.0 * t) * 0.6) * exp(-t * 16.0)
		var fenda: float = passa_baixa * exp(-t * 60.0) * 1.4
		var cauda: float = passa_baixa * exp(-t * 5.5) * 0.25
		var v: float = (estalo * 0.7 + corpo * 0.55 + fenda + cauda) * potencia
		dados.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = TAXA
	w.stereo = false
	w.data = dados
	return w


## Pistola 9 mm (a Glock): gravação de perto de uma Walther PPQ 9 mm, a arma 9 mm que há em CC0.
static func tiro_9mm() -> AudioStream:
	return _carregar("tiros/tiro_9mm_perto.ogg")


## Fuzil AK-47 (7,62 × 39): gravação de perto.
static func tiro_ak47() -> AudioStream:
	return _carregar("tiros/tiro_ak47_perto.ogg")


## Carregador de pistola: entra e encaixa.
static func recarga_pistola() -> AudioStream:
	return _carregar("recargas/carregador_pistola.ogg")


## Carregador de fuzil (AK-47).
static func recarga_fuzil() -> AudioStream:
	return _carregar("recargas/carregador_fuzil.ogg")


## Ferrolho do fuzil: um cock de espingarda, usado como substituto do ciclo do AK.
static func ferrolho() -> AudioStream:
	return _carregar("recargas/ferrolho.ogg")


## Passo no piso dado. A variante escolhe o arquivo (pé esquerdo ou direito); pisos com menos arquivos repetem.
static func passo(superficie: String, variante: int) -> AudioStream:
	var lista: Array = PASSOS.get(superficie, PASSOS["concreto"])
	return _carregar(String(lista[variante % lista.size()]))


## Carrega os sons antes de o jogo precisar: o primeiro tiro e o primeiro passo não travam o quadro.
static func preparar() -> void:
	tiro_9mm()
	tiro_ak47()
	recarga_pistola()
	recarga_fuzil()
	ferrolho()
	for v in PASSO_VARIANTES:
		passo("concreto", v)
		passo("grama", v)
		passo("cascalho", v)


static func _carregar(arquivo: String) -> AudioStream:
	if not _cache.has(arquivo):
		_cache[arquivo] = load(PASTA + arquivo)
	return _cache[arquivo]


static func _rng(semente: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	return r

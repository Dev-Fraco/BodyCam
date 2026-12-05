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

## Camadas de cada disparo, por arma. Cada camada tem uma lista de gravações (takes): o Acustica sorteia uma a cada tiro,
## evitando repetir a última. "explosao" é a gravação inteira; "crack", "corpo" e "cauda" são geradas por
## tools/gerar_camadas_tiros.py a partir das mesmas gravações. "ganho_db" é o nível da camada em relação à gravação.
## "potencia" é o peso da arma na saturação do microfone e na prioridade das vozes; "alcance" é a distância máxima
## em que o tiro ainda é tocado (acima disso o som é cortado).
const CAMADAS_TIRO := {
	&"pistola": {
		"potencia": 0.8,
		"alcance": 160.0,
		"camadas": {
			"explosao": {"arquivos": ["tiros/tiro_9mm.ogg", "tiros/tiro_9mm_perto.ogg"], "ganho_db": 20.0},
			"crack": {"arquivos": ["tiros/camadas/glock_a_crack.ogg", "tiros/camadas/glock_b_crack.ogg"], "ganho_db": 21.0},
			"corpo": {"arquivos": ["tiros/camadas/glock_a_corpo.ogg", "tiros/camadas/glock_b_corpo.ogg"], "ganho_db": 22.0},
			"cauda": {"arquivos": ["tiros/camadas/glock_a_cauda.ogg", "tiros/camadas/glock_b_cauda.ogg"], "ganho_db": 15.0},
		},
	},
	&"scar": {
		"potencia": 1.0,
		"alcance": 220.0,
		"camadas": {
			"explosao": {"arquivos": ["tiros/tiro_ak47.ogg", "tiros/tiro_ak47_perto.ogg"], "ganho_db": 14.0},
			"crack": {"arquivos": ["tiros/camadas/ak47_a_crack.ogg", "tiros/camadas/ak47_b_crack.ogg"], "ganho_db": 15.0},
			"corpo": {"arquivos": ["tiros/camadas/ak47_a_corpo.ogg", "tiros/camadas/ak47_b_corpo.ogg"], "ganho_db": 16.0},
			"cauda": {"arquivos": ["tiros/camadas/ak47_a_cauda.ogg", "tiros/camadas/ak47_b_cauda.ogg"], "ganho_db": 9.0},
		},
	},
}
## Ordem em que as camadas são tocadas (todas no mesmo instante: o estalo já vem alinhado nas gravações).
const ORDEM_CAMADAS := ["explosao", "crack", "corpo", "cauda"]
## Cápsula do cartucho que cai no chão depois de um tiro de pistola. "atraso" é o tempo entre o tiro e a queda;
## "lado_m" é a distância da arma, para o lado direito; "ganho_db" é o nível em relação ao tiro. As variantes são
## quatro trechos de uma mesma gravação de cápsulas (tiros/capsulas/), todos no mesmo RMS.
const CAPSULA := {
	"arma": &"pistola",
	"atraso": 0.33,
	"lado_m": 1.0,
	"ganho_db": 6.0,
	"arquivos": ["tiros/capsulas/capsula_1.ogg", "tiros/capsulas/capsula_2.ogg",
		"tiros/capsulas/capsula_3.ogg", "tiros/capsulas/capsula_4.ogg"],
}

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


## Pistola 9 mm: gravação de perto enviada pelo usuário (licença não verificada, ver README.md).
static func tiro_9mm() -> AudioStream:
	return _carregar("tiros/tiro_9mm_perto.ogg")


## Fuzil AK-47 (7,62 × 39): gravação de perto. O SCAR-H usa essa mesma gravação, até haver uma dele.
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


## Tabela de camadas de uma arma (a pistola se a arma não estiver na tabela, para nunca faltar som).
static func camadas_do_tiro(arma: StringName) -> Dictionary:
	return CAMADAS_TIRO.get(arma, CAMADAS_TIRO[&"pistola"])


## Uma gravação de uma camada de tiro. "variante" é o índice do take.
static func arquivo_camada(arma: StringName, camada: String, variante: int) -> AudioStream:
	var c: Dictionary = camadas_do_tiro(arma)["camadas"][camada]
	var lista: Array = c["arquivos"]
	return _carregar(String(lista[variante % lista.size()]))


## Uma variante da cápsula. O Acustica sorteia o índice a cada queda.
static func arquivo_capsula(variante: int) -> AudioStream:
	var lista: Array = CAPSULA["arquivos"]
	return _carregar(String(lista[variante % lista.size()]))


## Carrega os sons antes de o jogo precisar: o primeiro tiro e o primeiro passo não travam o quadro.
static func preparar() -> void:
	tiro_9mm()
	tiro_ak47()
	for arma in CAMADAS_TIRO:
		for camada in ORDEM_CAMADAS:
			var n: int = CAMADAS_TIRO[arma]["camadas"][camada]["arquivos"].size()
			for v in n:
				arquivo_camada(arma, camada, v)
	for v in (CAPSULA["arquivos"] as Array).size():
		arquivo_capsula(v)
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

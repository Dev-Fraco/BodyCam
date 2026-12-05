class_name Sons
extends RefCounted
## Sons feitos em código, sem gravações: tiros (9 mm num ambiente fechado e fuzil com cauda longa), recarga
## (carregador e ferrolho) e passos (concreto e cascalho). Cada som é ruído, transientes e reverberação simples.
## Quando houver gravações de verdade, troque o stream em cada uso; o resto do jogo não muda.

const TAXA := 44100
const PASSO_VARIANTES := 3
## Atrasos da reverberação (s): combs em tempos primos, para a cauda não ter eco regular.
const ATRASOS_REVERB := [0.0297, 0.0371, 0.0411, 0.0437, 0.0531]

static var _cache := {}


## Tiro original do protótipo (o teste de som depende dele).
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


## Pistola 9 mm dentro de um galpão: estalo seco, pouco corpo e reflexões curtas das paredes.
static func tiro_9mm() -> AudioStreamWAV:
	if _cache.has("tiro_9mm"):
		return _cache["tiro_9mm"]
	var rng := _rng(11)
	var b := _buffer(0.9)
	for i in b.size():
		var t := float(i) / TAXA
		var estalo := rng.randf_range(-1.0, 1.0) * exp(-t * 2200.0)
		var corpo := (sin(TAU * 160.0 * t) * 0.7 + sin(TAU * 330.0 * t) * 0.35) * exp(-t * 38.0)
		var seco := rng.randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.35
		b[i] = estalo * 0.9 + corpo * 0.6 + seco
	b = _passa_alta(b, 0.08)
	b = _reverb(b, 0.7, 0.45)
	var w := _para_wav(b, 0.9)
	_cache["tiro_9mm"] = w
	return w


## Fuzil: crack supersônico, um boom grave e uma cauda longa que se perde no ambiente.
static func tiro_rifle() -> AudioStreamWAV:
	if _cache.has("tiro_rifle"):
		return _cache["tiro_rifle"]
	var rng := _rng(23)
	var b := _buffer(1.8)
	for i in b.size():
		var t := float(i) / TAXA
		var estalo := rng.randf_range(-1.0, 1.0) * exp(-t * 1500.0) * 0.8
		var crack := sin(TAU * 1100.0 * t) * exp(-t * 320.0) * 0.4
		var boom := (sin(TAU * 72.0 * t) * 0.9 + sin(TAU * 138.0 * t) * 0.45) * exp(-t * 9.0) * 0.8
		var grave := rng.randf_range(-1.0, 1.0) * exp(-t * 14.0) * 0.35
		b[i] = estalo + crack + boom + grave
	b = _reverb(b, 0.87, 0.55)
	var w := _para_wav(b, 0.95)
	_cache["tiro_rifle"] = w
	return w


## Carregador de pistola/submetralhadora: entra com um clique, arrasta um pouco e trava com outro clique.
static func recarga_carregador() -> AudioStreamWAV:
	if _cache.has("recarga_carregador"):
		return _cache["recarga_carregador"]
	var rng := _rng(31)
	var b := _buffer(0.8)
	for i in b.size():
		var t := float(i) / TAXA
		var v := _clique(t, 0.0, 0.8, 2600.0, rng)
		v += _clique(t, 0.42, 1.0, 1700.0, rng)
		v += _arranhao(t, 0.06, 0.30, rng) * 0.22
		v += _clique(t, 0.62, 0.35, 900.0, rng)
		b[i] = v
	var w := _para_wav(b, 0.7)
	_cache["recarga_carregador"] = w
	return w


## Ciclo do ferrolho do fuzil: puxa para trás, bate no fim do curso, volta, trava na câmara e fecha.
static func recarga_ferrolho() -> AudioStreamWAV:
	if _cache.has("recarga_ferrolho"):
		return _cache["recarga_ferrolho"]
	var rng := _rng(41)
	var b := _buffer(1.0)
	for i in b.size():
		var t := float(i) / TAXA
		var v := _arranhao(t, 0.0, 0.22, rng) * 0.35
		v += _clique(t, 0.22, 1.0, 1800.0, rng)
		v += _arranhao(t, 0.42, 0.62, rng) * 0.3
		v += _clique(t, 0.63, 0.9, 1400.0, rng)
		v += _clique(t, 0.80, 0.4, 2200.0, rng)
		b[i] = v
	var w := _para_wav(b, 0.75)
	_cache["recarga_ferrolho"] = w
	return w


## Passo com bota: "concreto" é um impacto grave e seco com arrasto da sola; "cascalho" é uma sequência de estalos de pedrinha.
## Cada superfície tem variantes para o passo não soar igual toda vez.
static func passo(superficie: String, variante: int) -> AudioStreamWAV:
	var chave := "passo_%s_%d" % [superficie, variante]
	if _cache.has(chave):
		return _cache[chave]
	var rng := _rng(100 + variante * 13 + (7 if superficie == "cascalho" else 0))
	var w: AudioStreamWAV
	if superficie == "cascalho":
		w = _passo_cascalho(rng, variante)
	else:
		w = _passo_concreto(rng, variante)
	_cache[chave] = w
	return w


## Gera antes de o jogo precisar: o primeiro tiro e o primeiro passo não travam o quadro.
static func preparar() -> void:
	tiro_9mm()
	tiro_rifle()
	recarga_carregador()
	recarga_ferrolho()
	for v in PASSO_VARIANTES:
		passo("concreto", v)
		passo("cascalho", v)


static func _passo_concreto(rng: RandomNumberGenerator, variante: int) -> AudioStreamWAV:
	var b := _buffer(0.30)
	var tom := 78.0 + 9.0 * float(variante)
	for i in b.size():
		var t := float(i) / TAXA
		var calcanhar := (sin(TAU * tom * t) * 0.9 + rng.randf_range(-1.0, 1.0) * 0.2) * exp(-t * 38.0)
		var sola := rng.randf_range(-1.0, 1.0) * _janela(t, 0.05, 0.13) * 0.18
		b[i] = calcanhar + sola
	return _para_wav(b, 0.8)


static func _passo_cascalho(rng: RandomNumberGenerator, variante: int) -> AudioStreamWAV:
	var b := _buffer(0.5)
	for i in b.size():
		var t := float(i) / TAXA
		b[i] = sin(TAU * (64.0 + 6.0 * float(variante)) * t) * exp(-t * 24.0) * 0.6
	# pedrinhas: cada uma é um estalo curto, espalhado nos primeiros 0,38 s
	for k in 16 + variante * 3:
		var inicio: int = int(rng.randf_range(0.01, 0.38) * TAXA)
		var amp: float = rng.randf_range(0.12, 0.35)
		for j in int(0.012 * TAXA):
			var idx := inicio + j
			if idx < b.size():
				b[idx] += rng.randf_range(-1.0, 1.0) * exp(-float(j) / TAXA * 500.0) * amp
	return _para_wav(b, 0.8)


## Clique metálico que começa em t0: ruído muito curto com um tom agudo que morre rápido.
static func _clique(t: float, t0: float, forca: float, tom: float, rng: RandomNumberGenerator) -> float:
	var x := t - t0
	if x < 0.0 or x > 0.05:
		return 0.0
	return (rng.randf_range(-1.0, 1.0) * exp(-x * 1400.0) + sin(TAU * tom * x) * exp(-x * 220.0) * 0.6) * forca


## Arranhão mecânico entre a e b (s): ruído suavizado com um envelope em sino.
static func _arranhao(t: float, a: float, b: float, rng: RandomNumberGenerator) -> float:
	if t < a or t > b:
		return 0.0
	var ruido := (rng.randf_range(-1.0, 1.0) + rng.randf_range(-1.0, 1.0)) * 0.5
	return ruido * _janela(t, a, b)


## Envelope em sino entre a e b, zero fora deles.
static func _janela(t: float, a: float, b: float) -> float:
	if t < a or t > b:
		return 0.0
	return sin(PI * (t - a) / (b - a))


## Reverberação simples: cinco filtros de eco realimentados, em tempos primos. Mistura a cauda com o som seco.
static func _reverb(b: PackedFloat32Array, realimentacao: float, mistura: float) -> PackedFloat32Array:
	var cauda := _buffer(float(b.size()) / TAXA)
	for atraso_s in ATRASOS_REVERB:
		var atraso: int = int(float(atraso_s) * TAXA)
		var eco := PackedFloat32Array()
		eco.resize(b.size())
		for i in b.size():
			var anterior: float = eco[i - atraso] if i >= atraso else 0.0
			eco[i] = b[i] + realimentacao * anterior
		for i in b.size():
			cauda[i] += eco[i] / float(ATRASOS_REVERB.size())
	var saida := PackedFloat32Array()
	saida.resize(b.size())
	for i in b.size():
		saida[i] = b[i] * (1.0 - mistura) + cauda[i] * mistura
	return saida


## Passa-alta de um polo: tira o grave excessivo de um ruído.
static func _passa_alta(b: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var saida := PackedFloat32Array()
	saida.resize(b.size())
	var y := 0.0
	for i in b.size():
		y += k * (b[i] - y)
		saida[i] = b[i] - y
	return saida


static func _buffer(duracao: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(TAXA * duracao))
	b.fill(0.0)
	return b


static func _rng(semente: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	return r


## Converte para 16 bits mono, com o pico em `pico` (0 a 1).
static func _para_wav(b: PackedFloat32Array, pico: float) -> AudioStreamWAV:
	var m := 0.0
	for v in b:
		m = maxf(m, absf(v))
	var escala := pico / maxf(m, 0.000001)
	var dados := PackedByteArray()
	dados.resize(b.size() * 2)
	for i in b.size():
		dados.encode_s16(i * 2, int(clampf(b[i] * escala, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = TAXA
	w.stereo = false
	w.data = dados
	return w

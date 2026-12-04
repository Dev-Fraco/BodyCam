class_name Sons
extends RefCounted
## Sons feitos em código enquanto não há gravações reais. Um tiro sintetizado: estalo (transiente), corpo grave e cauda.
## Quando houver gravações de tiro de verdade, troque o stream por elas; o resto do jogo não muda.

const TAXA := 44100


static func tiro(potencia: float = 1.0, duracao: float = 0.6) -> AudioStreamWAV:
	var n: int = int(TAXA * duracao)
	var dados := PackedByteArray()
	dados.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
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

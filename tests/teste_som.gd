extends SceneTree
## Teste (headless) do som de tiro sintetizado: formato, volume de pico e cauda que morre.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	var s: AudioStreamWAV = Sons.tiro()
	_check("tiro sintetizado é de 16 bits", s.format == AudioStreamWAV.FORMAT_16_BITS)
	var dados: PackedByteArray = s.data
	_check("tem amostras", dados.size() > 20000, str(dados.size()))
	var pico := 0
	for i in range(0, dados.size(), 2):
		pico = maxi(pico, absi(dados.decode_s16(i)))
	_check("estampido com pico alto", pico > 15000, str(pico))
	var fim := 0
	var inicio_cauda: int = dados.size() - 4410 * 2
	for i in range(inicio_cauda, dados.size(), 2):
		fim = maxi(fim, absi(dados.decode_s16(i)))
	_check("o som morre no último décimo de segundo", fim < pico * 0.1, "fim=%d pico=%d" % [fim, pico])

	print("")
	if _falhas == 0:
		print("TESTES DE SOM PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

extends SceneTree
## Teste (headless) do eco dos tiros. O eco é a cauda de reverberação de cada lugar (perfis do Acustica), sem cópias do
## tiro. Três partes:
##  1. lugares: o perfil de cada lugar (aberto, floresta, casa, galpao, corredor) sai da geometria;
##  2. cópias: o mesmo tiro, à mesma distância e na mesma direção, sem reverb (reverb_escala 0), tem que sair igual em
##     todo lugar. Qualquer energia que sobre na diferença para o campo aberto é o tiro repetido por um eco. Não pode sobrar;
##  3. cauda: com reverb, o galpão tem a cauda mais forte e mais longa que a casa e o campo, e reverb_escala 0,5 tira a
##     cauda pela metade.
## Tudo é medido no mix do Master (o que de fato toca), com o tiro alinhado pelo começo do som.

const ORIGEM := Vector3(-1.0, 1.5, 0.0)   # a arma
const OUVINTE := Vector3(1.0, 1.65, 0.0)  # 2 m da arma, no mesmo eixo: o mesmo tiro em todo lugar
const DIRECAO := Vector3(1.0, 0.0, 0.0)
const SEMENTE := 4242                     # o sorteio de variante, a afinação e o ganho saem iguais a cada gravação
const LIMIAR_AMOSTRA := 0.01              # amplitude (−40 dB de pico) que marca o começo do som

var _falhas := 0
var _cap: AudioEffectCapture
var _acustica: Acustica
var _ouvinte: Camera3D
var _mundo: Node3D
var _sr := 44100.0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _quadro(n: int) -> void:
	for i in n:
		await process_frame


func _espaco() -> PhysicsDirectSpaceState3D:
	return root.get_world_3d().direct_space_state


## Um cenário novo: o anterior sai, com as paredes e os arbustos. O chão fica (a face de cima em y = 0).
func _novo_cenario() -> void:
	if _mundo != null:
		_mundo.free()
	_mundo = Node3D.new()
	root.add_child(_mundo)
	_acustica.definir_vegetacao(PackedVector3Array())
	_caixa(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0))


## Uma caixa sólida, na cena do cenário atual.
func _caixa(centro: Vector3, tamanho: Vector3) -> void:
	var corpo := StaticBody3D.new()
	corpo.position = centro
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	corpo.add_child(colisor)
	_mundo.add_child(corpo)


func _caixas_casa() -> void:
	# sala de 4 × 4 m, paredes de 2,6 m e teto em y = 2,6 (as faces internas ficam em x e z = ±2)
	_caixa(Vector3(2.15, 1.3, 0.0), Vector3(0.3, 2.6, 4.6))
	_caixa(Vector3(-2.15, 1.3, 0.0), Vector3(0.3, 2.6, 4.6))
	_caixa(Vector3(0.0, 1.3, 2.15), Vector3(4.6, 2.6, 0.3))
	_caixa(Vector3(0.0, 1.3, -2.15), Vector3(4.6, 2.6, 0.3))
	_caixa(Vector3(0.0, 2.75, 0.0), Vector3(4.6, 0.3, 4.6))


func _caixas_galpao() -> void:
	# 30 × 30 m, paredes de 8 m e teto em y = 8 (as faces internas ficam em x e z = ±15)
	_caixa(Vector3(15.15, 4.0, 0.0), Vector3(0.3, 8.0, 30.6))
	_caixa(Vector3(-15.15, 4.0, 0.0), Vector3(0.3, 8.0, 30.6))
	_caixa(Vector3(0.0, 4.0, 15.15), Vector3(30.6, 8.0, 0.3))
	_caixa(Vector3(0.0, 4.0, -15.15), Vector3(30.6, 8.0, 0.3))
	_caixa(Vector3(0.0, 8.15, 0.0), Vector3(30.6, 0.3, 30.6))


func _caixas_corredor() -> void:
	# corredor de 3 m de largura (faces internas em z = ±1,5), 40 m de comprimento, sem teto e com as pontas abertas
	_caixa(Vector3(0.0, 1.5, 1.65), Vector3(40.0, 3.0, 0.3))
	_caixa(Vector3(0.0, 1.5, -1.65), Vector3(40.0, 3.0, 0.3))


## 14 arbustos entre 2 e 6 m da origem do tiro: o suficiente para o lugar contar como floresta.
func _arbustos_perto() -> PackedVector3Array:
	var saida := PackedVector3Array()
	for i in 14:
		saida.append(Vector3(2.0 + float(i % 4) * 1.2, 0.0, 2.0 + float(i / 4) * 1.2))
	return saida


func _perfil(pos: Vector3, arvores: PackedVector3Array) -> String:
	return String(Eco.analisar_ambiente(_espaco(), pos, arvores)["perfil"])


## Parte 1: o perfil de cada lugar sai da geometria (nenhum mapa diz "isto é uma casa").
func _testa_lugares() -> void:
	var vazio := PackedVector3Array()
	_novo_cenario()
	await _fisica(2)
	var campo := _perfil(Vector3(0.0, 1.5, 0.0), vazio)
	_check("lugar: campo aberto (só o chão) é \"aberto\"", campo == "aberto", campo)
	_novo_cenario()
	_caixas_casa()
	await _fisica(2)
	var casa := _perfil(Vector3(0.0, 1.5, 0.0), vazio)
	_check("lugar: sala pequena com teto é \"casa\"", casa == "casa", casa)
	_novo_cenario()
	_caixas_galpao()
	await _fisica(2)
	var galpao := _perfil(Vector3(0.0, 1.5, 0.0), vazio)
	_check("lugar: galpão grande com teto alto é \"galpao\"", galpao == "galpao", galpao)
	_novo_cenario()
	_caixas_corredor()
	await _fisica(2)
	var corredor := _perfil(Vector3(0.0, 1.5, 0.0), vazio)
	_check("lugar: corredor (paredes dos dois lados, comprido, sem teto) é \"corredor\"", corredor == "corredor", corredor)
	_novo_cenario()
	await _fisica(2)
	var floresta := _perfil(Vector3(0.0, 1.5, 0.0), _arbustos_perto())
	_check("lugar: 14 arbustos a menos de 8 m são \"floresta\"", floresta == "floresta", floresta)
	var poucos := PackedVector3Array(_arbustos_perto().slice(0, 3))
	var pouca_mata := _perfil(Vector3(0.0, 1.5, 0.0), poucos)
	_check("lugar: 3 arbustos não fazem floresta", pouca_mata == "aberto", pouca_mata)


## Lê o que o Master mixou desde a última leitura.
func _ler() -> PackedVector2Array:
	var n := _cap.get_frames_available()
	if n <= 0:
		return PackedVector2Array()
	return _cap.get_buffer(n)


## Toca o tiro no Master e grava até o som acabar, com pelo menos 1,5 s (a cauda de 1 s precisa caber).
func _gravar(ev: Dictionary) -> PackedVector2Array:
	_cap.clear_buffer()
	_acustica.tocar_disparo(ev)
	var acc := PackedVector2Array()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and (_acustica.vozes_ativas() > 0 or Time.get_ticks_msec() - t0 < 1500):
		await process_frame
		acc.append_array(_ler())
	acc.append_array(_ler())
	return acc


## Espera o mix ficar quieto (abaixo de −70 dB por 0,3 s): o rabo do tiro anterior não entra na gravação seguinte.
func _silencio() -> void:
	var quietos := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 10000 and quietos < 0.3 * _sr:
		await process_frame
		var som := _ler()
		if som.size() > 0 and _db(_potencia(som, 0, som.size())) > -70.0:
			quietos = 0.0
		else:
			quietos += float(som.size())


## Grava o mesmo tiro (origem, direção, sorteio, afinação e saturação iguais) com a escala de reverb dada.
func _gravado(escala: float) -> PackedVector2Array:
	await _silencio()
	_acustica.ajustar("reverb_escala", escala)
	_acustica._saturacao = 0.0
	_acustica._rng.seed = SEMENTE
	_acustica._ultima_variante.clear()
	var acc := await _gravar(Acustica.novo_evento(1, ORIGEM, DIRECAO, &"scar", false))
	_acustica.ajustar("reverb_escala", 1.0)
	return acc


## Potência média (os dois canais somados) de a até b, em quadros.
func _potencia(acc: PackedVector2Array, a: int, b: int) -> float:
	var soma := 0.0
	var n := 0
	for i in range(maxi(a, 0), mini(b, acc.size())):
		soma += acc[i].x * acc[i].x + acc[i].y * acc[i].y
		n += 1
	return soma / maxf(1.0, float(n))


func _db(potencia: float) -> float:
	return 10.0 * log(maxf(potencia, 1e-18)) / log(10.0)


## Começo do som: o primeiro quadro acima de LIMIAR_AMOSTRA (−1 se não há som).
func _primeiro_som(acc: PackedVector2Array) -> int:
	for j in acc.size():
		if absf(acc[j].x) > LIMIAR_AMOSTRA or absf(acc[j].y) > LIMIAR_AMOSTRA:
			return j
	return -1


## Quadro do pico do tiro: a janela de 10 ms de maior energia nos primeiros 80 ms depois do começo.
func _pico(acc: PackedVector2Array, inicio: int) -> int:
	var janela := int(0.01 * _sr)
	var melhor := inicio
	var melhor_db := -INF
	for k in range(0, int(0.08 * _sr), janela):
		var nivel := _db(_potencia(acc, inicio + k, inicio + k + janela))
		if nivel > melhor_db:
			melhor_db = nivel
			melhor = inicio + k
	return melhor


## Cópias: o que sobra de "a" depois de tirar "b" (o tiro seco do campo), alinhados pelo começo do som, em dB em relação
## ao próprio "b". Sem cópia, as duas gravações são o mesmo tiro e a sobra é zero.
func _sobra_db(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var ia := _primeiro_som(a)
	var ib := _primeiro_som(b)
	if ia < 0 or ib < 0:
		return 999.0
	var n := mini(mini(a.size() - ia, b.size() - ib), int(1.2 * _sr))
	var sobra := 0.0
	var ref := 0.0
	for k in n:
		var x: Vector2 = a[ia + k] - b[ib + k]
		sobra += x.x * x.x + x.y * x.y
		ref += b[ib + k].x * b[ib + k].x + b[ib + k].y * b[ib + k].y
	return _db(sobra) - _db(ref)


## Cauda: a energia do reverb entre de_ms e ate_ms depois do pico do tiro, em dB (com reverb menos sem reverb).
func _cauda_db(com: PackedVector2Array, sem: PackedVector2Array, de_ms: float, ate_ms: float) -> float:
	var pc := _pico(com, _primeiro_som(com))
	var ps := _pico(sem, _primeiro_som(sem))
	var a := int(de_ms * 0.001 * _sr)
	var b := int(ate_ms * 0.001 * _sr)
	var cauda := _potencia(com, pc + a, pc + b) - _potencia(sem, ps + a, ps + b)
	return _db(maxf(cauda, 0.0))


## Um lugar medido: o tiro seco (sem reverb), o tiro com a cauda do lugar e, se pedido, com meia cauda.
func _mede(com_meio: bool) -> Dictionary:
	_ouvinte.global_position = OUVINTE
	await _fisica(2)
	var seco := await _gravado(0.0)
	var com := await _gravado(1.0)
	var perfil := String(_acustica._ultimo["perfil"])
	var meia := PackedVector2Array()
	if com_meio:
		meia = await _gravado(0.5)
	return {"perfil": perfil, "seco": seco, "com": com, "meia": meia}


## Parte 2: o que o Master mistura em cada lugar, com o mesmo tiro.
func _testa_medicoes() -> void:
	var lugares := {}
	_novo_cenario()
	lugares["campo"] = await _mede(false)
	_novo_cenario()
	_caixas_casa()
	lugares["casa"] = await _mede(false)
	_novo_cenario()
	_caixas_galpao()
	lugares["galpão"] = await _mede(true)
	_novo_cenario()
	_caixas_corredor()
	lugares["corredor"] = await _mede(false)
	_novo_cenario()
	_acustica.definir_vegetacao(_arbustos_perto())
	lugares["floresta"] = await _mede(false)
	var campo: Dictionary = lugares["campo"]

	var com_som := true
	for nome in lugares:
		if _primeiro_som(lugares[nome]["seco"]) < 0 or _primeiro_som(lugares[nome]["com"]) < 0:
			com_som = false
	_check("medido: todo tiro toca som no Master", com_som)

	var esperados := {"campo": "aberto", "casa": "casa", "galpão": "galpao", "corredor": "corredor", "floresta": "floresta"}
	var perfis_ok := true
	var achados := PackedStringArray()
	for nome in esperados:
		var perfil := String(lugares[nome]["perfil"])
		perfis_ok = perfis_ok and perfil == esperados[nome]
		achados.append("%s %s" % [nome, perfil])
	_check("medido: cada tiro usa o perfil do seu lugar", perfis_ok, ", ".join(achados))

	for nome in ["casa", "galpão", "corredor", "floresta"]:
		var sobra := _sobra_db(lugares[nome]["seco"], campo["seco"])
		_check("cópias: %s não repete o tiro (sem reverb, o que sobra fica abaixo de -40 dB)" % nome,
			sobra < -40.0, "sobra %.1f dB" % sobra)

	var galpao: Dictionary = lugares["galpão"]
	var casa: Dictionary = lugares["casa"]
	var cauda_galpao := _cauda_db(galpao["com"], galpao["seco"], 100.0, 300.0)
	var cauda_casa := _cauda_db(casa["com"], casa["seco"], 100.0, 300.0)
	var cauda_campo := _cauda_db(campo["com"], campo["seco"], 100.0, 300.0)
	var longa_galpao := _cauda_db(galpao["com"], galpao["seco"], 600.0, 1000.0)
	var longa_casa := _cauda_db(casa["com"], casa["seco"], 600.0, 1000.0)
	var meia := _cauda_db(galpao["meia"], galpao["seco"], 100.0, 300.0)
	_check("eco: a cauda do galpão é mais forte que a da casa (≥ 3 dB, de 100 a 300 ms)",
		cauda_galpao - cauda_casa >= 3.0, "galpão %.1f dB, casa %.1f dB" % [cauda_galpao, cauda_casa])
	_check("eco: a cauda do galpão é mais forte que a do campo (≥ 6 dB, de 100 a 300 ms)",
		cauda_galpao - cauda_campo >= 6.0, "galpão %.1f dB, campo %.1f dB" % [cauda_galpao, cauda_campo])
	_check("eco: a cauda do galpão dura mais que a da casa (≥ 3 dB, de 600 a 1000 ms)",
		longa_galpao - longa_casa >= 3.0, "galpão %.1f dB, casa %.1f dB" % [longa_galpao, longa_casa])
	_check("eco: com reverb_escala 0,5 a cauda do galpão cai pelo menos 3 dB",
		cauda_galpao - meia >= 3.0, "%.1f dB para %.1f dB" % [cauda_galpao, meia])


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	AudioServer.add_bus_effect(0, AudioEffectCapture.new())
	_cap = AudioServer.get_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	_cap.buffer_length = 0.5
	_sr = AudioServer.get_mix_rate()
	_acustica = Acustica.new()
	root.add_child(_acustica)
	# o ouvinte é uma câmera ativa, como no jogo: sem ela o áudio 3D não chega ao Master (medido aqui)
	_ouvinte = Camera3D.new()
	root.add_child(_ouvinte)
	_ouvinte.make_current()
	_acustica.definir_ouvinte(_ouvinte)
	await _quadro(3)
	print("taxa de amostragem da mistura: %.0f Hz" % _sr)
	await _testa_lugares()
	await _testa_medicoes()
	print("")
	if _falhas == 0:
		print("TESTES DO ECO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

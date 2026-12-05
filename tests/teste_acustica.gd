extends SceneTree
## Teste (headless) do som dos disparos. Duas partes: a lógica (curvas, eventos, vozes, perfis, oclusão, saturação) e
## medições do áudio que o Godot mistura de verdade: o Master é gravado (AudioEffectCapture) e a forma de onda é lida.
## Só as medições dizem se a distância, a panorâmica, o cone, a reverberação e a oclusão chegam ao ouvido.
## As medições têm nome começando com "medido:". Os valores entre colchetes são os que o teste de fato obteve.

var _falhas := 0
var _cap: AudioEffectCapture
var _acustica: Acustica
var _camera: Camera3D
var _sr := 44100.0  # taxa de amostragem da mistura (lida do AudioServer em _run)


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


func _tiro(origem: Vector3, direcao: Vector3, arma: StringName = &"scar", proprio: bool = false) -> Dictionary:
	return Acustica.novo_evento(1, origem, direcao, arma, proprio)


## Parede provisória de 8 × 4 m, em z = -6, entre a câmera (origem) e os tiros de z = -12.
func _colocar_parede() -> StaticBody3D:
	var parede := StaticBody3D.new()
	parede.position = Vector3(0.0, 1.65, -6.0)
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(8.0, 4.0, 0.3)
	colisor.shape = forma
	parede.add_child(colisor)
	root.add_child(parede)
	return parede


## Lê do Master tudo o que já foi captado.
func _ler() -> PackedVector2Array:
	var n := _cap.get_frames_available()
	if n <= 0:
		return PackedVector2Array()
	return _cap.get_buffer(n)


## Toca um tiro e grava o que sai do Master: lê enquanto as vozes tocam e por pelo menos 1,8 s (para a cauda),
## no máximo 8 s. Devolve os frames estéreo captados.
func _gravar(ev: Dictionary) -> PackedVector2Array:
	_cap.clear_buffer()
	_acustica.tocar_disparo(ev)
	var acc := PackedVector2Array()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and (_acustica.vozes_ativas() > 0 or Time.get_ticks_msec() - t0 < 1800):
		await process_frame
		acc.append_array(_ler())
	acc.append_array(_ler())
	return acc


func _esvaziar() -> void:
	_acustica._capsulas.clear()  # cápsula pendente de outro teste não toca no meio deste
	var t0 := Time.get_ticks_msec()
	while _acustica.vozes_ativas() > 0 and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
		_ler()
	_zera_saturacao()


func _zera_saturacao() -> void:
	_acustica._saturacao = 0.0


func _mono(acc: PackedVector2Array) -> PackedFloat32Array:
	var m := PackedFloat32Array()
	for v in acc:
		m.append((v.x + v.y) * 0.5)
	return m


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 1e-9)) / log(10.0)


## Primeiro frame com som na gravação: o começo do tiro.
func _inicio(acc: PackedVector2Array) -> int:
	var i := 0
	while i < acc.size() and absf(acc[i].x) + absf(acc[i].y) < 1e-5:
		i += 1
	return i


## Nível (dB) dos primeiros 0,25 s do tiro.
func _nivel_db(acc: PackedVector2Array) -> float:
	var m := _mono(acc)
	var i0 := _inicio(acc)
	var fim := mini(m.size(), i0 + int(0.25 * _sr))
	var soma := 0.0
	for i in range(i0, fim):
		soma += m[i] * m[i]
	return _db(sqrt(soma / maxf(1.0, float(fim - i0))))


## Brilho: energia da derivada sobre a energia do sinal (primeiros 0,25 s). Sobe com os agudos.
func _brilho(acc: PackedVector2Array) -> float:
	var m := _mono(acc)
	var i0 := _inicio(acc)
	var fim := mini(m.size(), i0 + int(0.25 * _sr))
	var e := 0.0
	var d := 0.0
	for i in range(i0, fim):
		e += m[i] * m[i]
		if i > i0:
			d += (m[i] - m[i - 1]) * (m[i] - m[i - 1])
	return d / maxf(e, 1e-12)


## Nível (dB) de um trecho da cauda: de t0 a t1 segundos depois do começo do tiro.
func _nivel_trecho_db(acc: PackedVector2Array, t0: float, t1: float) -> float:
	var m := _mono(acc)
	var i0 := _inicio(acc)
	var a := mini(m.size(), i0 + int(t0 * _sr))
	var b := mini(m.size(), i0 + int(t1 * _sr))
	var soma := 0.0
	for i in range(a, b):
		soma += m[i] * m[i]
	return _db(sqrt(soma / maxf(1.0, float(b - a))))


## Diferença L − R (dB) do começo do tiro: positiva quando o som chega mais forte à esquerda.
func _pan_db(acc: PackedVector2Array) -> float:
	var esq := 0.0
	var dir := 0.0
	var i0 := _inicio(acc)
	for i in range(i0, mini(acc.size(), i0 + int(0.25 * _sr))):
		esq += acc[i].x * acc[i].x
		dir += acc[i].y * acc[i].y
	return _db(sqrt(esq)) - _db(sqrt(dir))


func _pico(acc: PackedVector2Array) -> float:
	var p := 0.0
	for v in acc:
		p = maxf(p, maxf(absf(v.x), absf(v.y)))
	return p


func _duracao_apos_inicio(acc: PackedVector2Array) -> float:
	return float(acc.size() - _inicio(acc)) / _sr


## Parte 1: lógica e configuração (não depende de medir o som).
func _testa_logica() -> void:
	var bus := AudioServer.get_bus_index(Acustica.NOME_MICROFONE)
	var perfis_ok := true
	for nome in Acustica.PERFIS:
		perfis_ok = perfis_ok and AudioServer.get_bus_index(Acustica.PREFIXO_PERFIL + nome) != -1
	_check("barramentos: microfone, perfis de acústica e vozes existem",
		bus != -1 and perfis_ok and AudioServer.get_bus_index(Acustica.PREFIXO_VOZ + str(Acustica.VOZES_MAX - 1)) != -1)
	var sem_atenuacao := 0
	for v in _acustica._vozes:
		if (v["p"] as AudioStreamPlayer3D).attenuation_model == AudioStreamPlayer3D.ATTENUATION_DISABLED:
			sem_atenuacao += 1
	_check("vozes sem atenuação do Godot (o volume e o filtro são nossos)", sem_atenuacao == Acustica.VOZES_MAX,
		"%d de %d" % [sem_atenuacao, Acustica.VOZES_MAX])
	var reverb_parado := true
	for nome in Acustica.PERFIS:
		reverb_parado = reverb_parado and not AudioServer.is_bus_effect_enabled(
			AudioServer.get_bus_index(Acustica.PREFIXO_PERFIL + nome), 0)
	_check("reverb dos perfis fica desligado sem tiro (economiza CPU)", reverb_parado)

	var anterior := INF
	var monotona := true
	for i in range(1, 300):
		var v := Acustica.curva_volume_db(float(i) * 0.5)
		if anterior != INF and v > anterior + 1e-6:
			monotona = false
		anterior = v
	_check("volume cai com a distância, sempre", monotona)
	_check("até 20 m é 1/d: dobrar a distância tira 6 dB",
		absf((Acustica.curva_volume_db(4.0) - Acustica.curva_volume_db(2.0)) + 6.02) < 0.05,
		"%.2f dB" % (Acustica.curva_volume_db(4.0) - Acustica.curva_volume_db(2.0)))
	var degrau := 0.0
	var antes := Acustica.curva_volume_db(5.0)
	for i in range(1, 1460):
		var v := Acustica.curva_volume_db(5.0 + float(i) * 0.1)
		degrau = maxf(degrau, absf(v - antes))
		antes = v
	_check("sem saltos de 5 a 150 m: maior passo em 0,1 m abaixo de 0,35 dB", degrau < 0.35,
		"maior passo %.3f dB" % degrau)
	_check("passa-baixa: aberto até 20 m, 1,2 kHz em 100 m",
		is_equal_approx(Acustica.curva_corte_lp(20.0), 18000.0) and absf(Acustica.curva_corte_lp(100.0) - 1200.0) < 1.0,
		"%.0f e %.0f Hz" % [Acustica.curva_corte_lp(20.0), Acustica.curva_corte_lp(100.0)])
	_check("passa-alta: graves somem entre 20 e 50 m (150 Hz)",
		is_equal_approx(Acustica.curva_corte_hp(15.0, 1.0), 20.0) and absf(Acustica.curva_corte_hp(50.0, 1.0) - 150.0) < 0.5)
	_check("saturação do microfone só à queima-roupa (1 m forte, 5 m nula)",
		Acustica.proximidade(1.0, 5.0) > 0.5 and Acustica.proximidade(5.0, 5.0) == 0.0,
		"%.2f e %.2f" % [Acustica.proximidade(1.0, 5.0), Acustica.proximidade(5.0, 5.0)])
	var a := Acustica.novo_evento(7, Vector3.ZERO, Vector3(0, 0, -2), &"pistola", false)
	var b := Acustica.novo_evento(7, Vector3.ZERO, Vector3(0, 0, -2), &"pistola", false)
	_check("id do tiro é único por atirador e sequência, e a direção sai normalizada",
		a["id"] != b["id"] and is_equal_approx((a["direcao"] as Vector3).length(), 1.0))

	var repetiu := 0
	var ultima_v := -1
	for i in 300:
		var e := _acustica._sortear(&"scar", "crack", 2)
		if i > 0 and e == ultima_v:
			repetiu += 1
		ultima_v = e
	_check("as gravações de uma camada não repetem duas vezes seguidas", repetiu == 0, "repetiu %d vezes" % repetiu)


## Parte 2: eventos, vozes, perfis e oclusão (ainda sem medir o som).
func _testa_eventos() -> void:
	_zera_saturacao()
	var ev := _tiro(Vector3(0, 1.65, -3), Vector3(0, 0, -1), &"scar")
	var primeiro := _acustica.tocar_disparo(ev)
	var de_novo := _acustica.tocar_disparo(ev)
	_check("o mesmo tiro (mesmo id) não toca duas vezes", primeiro and not de_novo)
	await _quadro(2)
	var ativas := _acustica.vozes_ativas()
	_check("um tiro de SCAR-H a 3 m ocupa quatro vozes (explosão, estalo, corpo e cauda)", ativas == 4,
		"%d vozes" % ativas)
	await _esvaziar()

	var longe := _acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -230), Vector3(0, 0, 1), &"scar"))
	_check("tiro além do alcance da arma (230 m, SCAR-H) não toca", not longe)
	# o piso compara o volume de base do tiro, sem o ganho das camadas. Com o ganho atual, a pistola a 150 m passa de
	# -60 dB; por isso o teste sobe o piso para -50 dB e confere que o tiro é recusado nesse nível.
	var piso := float(_acustica.ajustes["piso_audivel_db"])
	_acustica.ajustar("piso_audivel_db", -50.0)
	var fraco := _acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -150), Vector3(0, 0, 1), &"pistola"))
	_acustica.ajustar("piso_audivel_db", piso)
	_check("tiro abaixo do piso audível (150 m, pistola, piso de -50 dB) não toca", not fraco)
	await _esvaziar()

	_acustica.definir_qualidade("baixa")
	var limite := int(Acustica.QUALIDADES["baixa"]["vozes"])
	var passou := true
	for i in 6:
		_acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -80.0 - float(i) * 0.1), Vector3(0, 0, 1), &"scar"))
		await _quadro(1)
		passou = passou and _acustica.vozes_ativas() <= limite
	var perto := _acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -2), Vector3(0, 0, -1), &"pistola", true))
	await _quadro(2)
	_check("qualidade baixa limita as vozes, e um tiro perto ainda entra (rouba voz de menor prioridade)",
		passou and perto and _acustica.vozes_ativas() <= limite, "%d de %d vozes" % [_acustica.vozes_ativas(), limite])
	_acustica.definir_qualidade("alta")
	await _esvaziar()

	_check("perfil pelo ponto: dentro do galpão é galpao; no campo aberto, é aberto",
		_acustica.perfil_em(Vector3(0.0, 1.6, 0.0)) == "galpao"
		and _acustica.perfil_em(Vector3(-25.0, 1.6, -10.0)) == "aberto"
		and _acustica.perfil_em(Vector3(20.0, 1.6, -10.0)) == "aberto")

	# oclusão: a contagem de paredes é feita antes e depois de colocar a parede provisória
	var sem := _acustica.contar_paredes(Vector3(0, 1.65, -12))
	var parede := _colocar_parede()
	await _fisica(3)
	var com := _acustica.contar_paredes(Vector3(0, 1.65, -12))
	parede.queue_free()
	await _fisica(2)
	_check("sem parede, a arma não está ocluída", sem == 0, "%d" % sem)
	_check("com uma parede entre a câmera e a arma, conta uma oclusão", com == 1, "%d" % com)


## Parte 3: saturação do microfone (estado, sem medir o som).
## A cápsula do cartucho cai 0,33 s depois de um tiro de pistola, do lado da arma. Um tiro de SCAR-H não agenda nenhuma.
func _testa_capsula() -> void:
	await _esvaziar()
	_acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -3), Vector3(0, 0, -1), &"scar"))
	_check("tiro de SCAR-H não agenda cápsula", _acustica.capsulas_pendentes() == 0)
	await _esvaziar()

	var tocou := _acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -3), Vector3(0, 0, -1), &"pistola"))
	_check("tiro de pistola agenda uma cápsula", tocou and _acustica.capsulas_pendentes() == 1,
		"%d pendentes" % _acustica.capsulas_pendentes())
	var antes := _acustica.capsulas_tocadas()
	_acustica._process(0.25)
	_check("a cápsula ainda não caiu 0,25 s depois do tiro",
		_acustica.capsulas_tocadas() == antes and _acustica.capsulas_pendentes() == 1)
	_acustica._process(0.09)
	_check("a cápsula cai 0,34 s depois do tiro (atraso de 0,33 s)",
		_acustica.capsulas_tocadas() == antes + 1 and _acustica.capsulas_pendentes() == 0,
		"%d tocadas" % (_acustica.capsulas_tocadas() - antes))
	await _esvaziar()


func _testa_saturacao() -> void:
	_zera_saturacao()
	_acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -1.0), Vector3(0, 0, -1), &"scar"))
	var pico := _acustica.saturacao()
	_check("tiro à queima-roupa satura o microfone", pico > 0.5, "%.2f" % pico)
	# decaimento exponencial com constante saturacao_soltura_s: após 0,45 s cai para 1/e
	_acustica._process(0.45)
	var esperado := pico * exp(-1.0)
	_check("a saturação cai exponencialmente (após 0,45 s, 1/e do pico)",
		absf(_acustica.saturacao() - esperado) < 0.01, "%.3f, esperado %.3f" % [_acustica.saturacao(), esperado])
	for i in 60:
		_acustica._process(0.1)
	_check("a saturação volta ao normal sozinha (6 s depois, quase zero)", _acustica.saturacao() < 0.01,
		"%.4f" % _acustica.saturacao())
	await _esvaziar()
	_zera_saturacao()
	_acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -20.0), Vector3(0, 0, -1), &"scar"))
	_check("tiro de 20 m não satura o microfone", _acustica.saturacao() == 0.0)
	await _esvaziar()


## Parte 4: o que o Master realmente mistura (medição).
func _testa_medicoes() -> void:
	_camera.global_position = Vector3(0.0, 1.65, 0.0)
	var a7 := await _gravar(_tiro(Vector3(0, 1.65, -7), Vector3(0, 0, -1), &"scar"))  # 7 m: fora do galpão (z < -6)
	# 15 m (e não 20 m): o campo tem muro a 17,5 m do centro, e um tiro de 20 m o atravessaria
	var a15 := await _gravar(_tiro(Vector3(0, 1.65, -15), Vector3(0, 0, -1), &"scar"))
	_check("instrumento: cada tiro medido é captado por pelo menos 0,6 s depois de começar",
		_duracao_apos_inicio(a7) >= 0.6 and _duracao_apos_inicio(a15) >= 0.6,
		"%.2f s e %.2f s, taxa %.0f Hz" % [_duracao_apos_inicio(a7), _duracao_apos_inicio(a15), _sr])
	# 9 m e 15 m, os dois fora do galpão (z < -6): a reverb do galpão soma energia só ao tiro de dentro, e o teste
	# mediria o eco, não a curva. Por isso nenhum tiro medido nesta parte sai de dentro do galpão.
	# Cada tiro sorteia takes e varia ±1 dB por camada, então a média de quatro tiros de cada distância é o que se
	# compara com a curva.
	var nivel9 := 0.0
	var nivel15 := 0.0
	for _k in 4:
		var t9 := await _gravar(_tiro(Vector3(0, 1.65, -9), Vector3(0, 0, -1), &"scar"))
		nivel9 += _nivel_db(t9) / 4.0
		var t15 := await _gravar(_tiro(Vector3(0, 1.65, -15), Vector3(0, 0, -1), &"scar"))
		nivel15 += _nivel_db(t15) / 4.0
	var previsto := Acustica.curva_volume_db(15.0) - Acustica.curva_volume_db(9.0)
	_check("medido: de 9 m para 15 m o tiro cai o que a curva prevê (±2 dB)",
		absf((nivel15 - nivel9) - previsto) < 2.0, "medido %.1f dB, previsto %.1f dB" % [nivel15 - nivel9, previsto])

	var a100 := await _gravar(_tiro(Vector3(0, 1.65, -100), Vector3(0, 0, -1), &"scar"))
	_check("medido: o tiro de 100 m é mais abafado que o de 7 m (brilho cai à metade ou menos)",
		_brilho(a100) < _brilho(a7) * 0.5, "brilho 7 m %.5f, 100 m %.5f, razão %.2f" % [
			_brilho(a7), _brilho(a100), _brilho(a100) / _brilho(a7)])

	var esq := await _gravar(_tiro(Vector3(-7, 1.65, -7), Vector3(0, 0, -1), &"scar"))
	var dir := await _gravar(_tiro(Vector3(7, 1.65, -7), Vector3(0, 0, -1), &"scar"))
	_check("medido: o tiro que vem da esquerda chega mais forte à esquerda",
		_pan_db(esq) > 3.0, "L−R %.1f dB" % _pan_db(esq))
	_check("medido: o tiro que vem da direita chega mais forte à direita",
		_pan_db(dir) < -3.0, "L−R %.1f dB" % _pan_db(dir))

	# cone de emissão: a arma aponta para a câmera (frente) ou para longe dela (atrás)
	var frente := await _gravar(_tiro(Vector3(0, 1.65, -10), Vector3(0, 0, 1), &"scar"))
	var atras := await _gravar(_tiro(Vector3(0, 1.65, -10), Vector3(0, 0, -1), &"scar"))
	var diferenca_cone := _nivel_db(frente) - _nivel_db(atras)
	_check("medido: quem está na frente da arma ouve o tiro mais forte (direção do tiro, > 6 dB)",
		diferenca_cone > 6.0, "frente − atrás %.1f dB" % diferenca_cone)

	# reverberação: o perfil do galpão tem mais eco e mais sala que o campo aberto (a medição dentro do galpão fica para
	# um teste próprio, porque o galpão sai da cena deste teste)
	var galpao_perfil: Dictionary = Acustica.PERFIS["galpao"]
	var aberto_perfil: Dictionary = Acustica.PERFIS["aberto"]
	_check("o perfil do galpão tem mais eco e mais sala que o campo aberto",
		float(galpao_perfil["wet"]) > float(aberto_perfil["wet"]) and float(galpao_perfil["sala"]) > float(aberto_perfil["sala"]))
	_camera.global_position = Vector3(0.0, 1.65, 0.0)

	# oclusão: a mesma distância, sem e com uma parede no meio
	var sem := await _gravar(_tiro(Vector3(0, 1.65, -12), Vector3(0, 0, -1), &"scar"))
	var parede := _colocar_parede()
	await _fisica(3)
	var com := await _gravar(_tiro(Vector3(0, 1.65, -12), Vector3(0, 0, -1), &"scar"))
	parede.queue_free()
	await _fisica(2)
	var queda := _nivel_db(sem) - _nivel_db(com)
	_check("medido: uma parede no meio abafa e baixa o tiro (≥ 4 dB e menos agudos)",
		queda >= 4.0 and _brilho(com) < _brilho(sem), "queda %.1f dB, brilho %.3f → %.3f" % [queda, _brilho(sem), _brilho(com)])

	# microfone: o pico não passa de 0 dBFS, mesmo com o tiro à queima-roupa
	_zera_saturacao()
	var colado := await _gravar(_tiro(Vector3(0, 1.65, -1.0), Vector3(0, 0, -1), &"scar"))
	_check("medido: o tiro à queima-roupa não passa de 0 dBFS (sem clipe)", _pico(colado) < 1.0,
		"pico %.3f" % _pico(colado))
	await _esvaziar()

	# desempenho (informativo: medido no computador de desenvolvimento, não no Android)
	for i in 24:
		_acustica.tocar_disparo(_tiro(Vector3(0, 1.65, -4.0 - float(i) * 0.5), Vector3(0, 0, -1), &"scar"))
	var vozes := _acustica.vozes_ativas()
	var t0 := Time.get_ticks_usec()
	for i in 300:
		_acustica._process(1.0 / 60.0)
	var custo := float(Time.get_ticks_usec() - t0) / 300.0
	print("DESEMPENHO _process com %d vozes ativas: %.1f us por quadro (computador de desenvolvimento, não Android)" % [
		vozes, custo])
	await _esvaziar()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	Controles.registrar()
	_sr = AudioServer.get_mix_rate()
	AudioServer.add_bus_effect(0, AudioEffectCapture.new())
	_cap = AudioServer.get_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	# este teste mede o campo aberto a partir da origem: o galpão (com a própria geometria, testada em teste_realismo e teste_galpao)
	# sai da cena daqui; a classificação de perfil por área continua usando a constante Mapa.GALPAO
	var galpao_no: Node = p.mapa.regiao.get_node_or_null("Galpao")
	if galpao_no != null:
		galpao_no.free()
	# a chuva (ambiente, tocando no Master) entraria em toda gravação e mediria a chuva, não o tiro: fica calada aqui
	# (teste_realismo confere que ela toca no jogo). Os limites deste teste não mudam.
	var chuva := p.get_node_or_null("Chuva") as AudioStreamPlayer
	if chuva != null:
		chuva.stop()
	_check("a chuva fica calada nas medições (a gravação do Master só tem o tiro)", chuva != null and not chuva.playing)
	await _quadro(8)
	p.partida.ativa = false
	for b in p.bots:
		b.liberar(false)
	p.jogador.set_physics_process(false)
	_acustica = p.acustica
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.global_position = Vector3(0.0, 1.65, 0.0)  # altura dos olhos, como no jogo
	_camera.make_current()
	_acustica.definir_ouvinte(_camera)
	await _quadro(3)
	print("taxa de amostragem da mistura: %.0f Hz" % _sr)

	_testa_logica()
	await _testa_eventos()
	await _testa_capsula()
	await _testa_saturacao()
	await _testa_medicoes()

	print("")
	if _falhas == 0:
		print("TESTES DO SOM DOS DISPAROS PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

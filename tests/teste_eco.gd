extends SceneTree
## Teste (headless) do eco 3D dos tiros. Quatro partes:
##  1. geometria (Eco): o eco de uma parede sai do ponto e com o atraso certos; um obstáculo tira o eco; o chão não ecoa;
##  2. lugares: o perfil de cada lugar (aberto, floresta, casa, galpao, corredor) sai da geometria;
##  3. tiros (Acustica): o que entra na fila em cada lugar (nada no campo; eco curto na casa e no corredor, longo no galpão);
##  4. medições: o Master grava só o eco (o tiro direto passa pelos perfis de reverb, que ficam mudos nesta parte). O eco
##     chega no atraso do caminho e fica 10 dB mais forte quando a superfície está à frente da arma do que quando está atrás.
## As medições têm nome começando com "medido:". Os valores entre colchetes são os que o teste de fato obteve.

var _falhas := 0
var _cap: AudioEffectCapture
var _acustica: Acustica
var _ouvinte: Node3D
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


## Um cenário novo: o anterior sai, com as paredes, o teto e os arbustos dele. O chão fica (a face de cima em y = 0).
func _novo_cenario() -> void:
	if _mundo != null:
		_mundo.free()
	_mundo = Node3D.new()
	root.add_child(_mundo)
	_acustica.definir_vegetacao(PackedVector3Array())
	_acustica._ecos.clear()
	_caixa(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0))


## Uma caixa sólida. absorcao, se dado, vira o metadado que o Eco lê (sem ele, a superfície absorve 0,1).
func _caixa(centro: Vector3, tamanho: Vector3, absorcao: float = -1.0) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = centro
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	corpo.add_child(colisor)
	if absorcao >= 0.0:
		corpo.set_meta("absorcao", absorcao)
	_mundo.add_child(corpo)
	return corpo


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


func _arbustos_perto() -> PackedVector3Array:
	var saida := PackedVector3Array()
	for i in 14:
		saida.append(Vector3(2.0 + float(i % 4) * 1.2, 0.0, 2.0 + float(i / 4) * 1.2))
	return saida


func _perfil(pos: Vector3, arvores: PackedVector3Array = PackedVector3Array()) -> String:
	return String(Eco.analisar_ambiente(_espaco(), pos, arvores)["perfil"])


## Um tiro de verdade: a fila de ecos é esvaziada antes, e o número de ecos agendados é o que volta.
func _tiro(origem: Vector3, direcao: Vector3, arma: StringName = &"scar") -> int:
	_acustica._ecos.clear()
	_acustica.tocar_disparo(Acustica.novo_evento(1, origem, direcao, arma, false))
	return _acustica.echos_pendentes()


## Atraso (s) de cada eco na fila: é o caminho extra dividido pela velocidade do som.
func _atrasos() -> Array:
	var saida: Array = []
	for e in _acustica._ecos:
		saida.append(float(e["falta"]))
	return saida


func _maximo(valores: Array) -> float:
	var m := -INF
	for v in valores:
		m = maxf(m, float(v))
	return m


func _minimo(valores: Array) -> float:
	var m := INF
	for v in valores:
		m = minf(m, float(v))
	return m


## Parte 1: a geometria do eco.
func _testa_geometria() -> void:
	_novo_cenario()
	_caixa(Vector3(10.5, 5.0, 0.0), Vector3(1.0, 10.0, 40.0))  # parede: a face de x = 10 é a que o tiro vê
	var origem := Vector3(0.0, 1.5, 0.0)
	var ouvinte := Vector3(0.0, 1.5, -5.0)
	await _fisica(2)
	var dirs := Eco.direcoes_esfera(48)
	var ecos: Array = Eco.reflexoes(_espaco(), origem, ouvinte, Vector3.RIGHT, dirs, 90.0)
	var esperado := Vector3(10.0, 1.5, -2.5)  # a imagem da origem em x = 20 cruza a parede aqui
	var achado: Dictionary = {}
	for e in ecos:
		if (e["ponto"] as Vector3).distance_to(esperado) < 0.05:
			achado = e
	_check("parede: o eco sai do ponto de reflexão esperado (5 cm)", not achado.is_empty(),
		"%d candidatos" % ecos.size())
	if not achado.is_empty():
		var previsto := Vector2(20.0, 5.0).length() - 5.0  # |O-P| + |P-L| − |O-L| (tudo em y = 1,5)
		var extra: float = achado["extra"]
		_check("parede: o caminho extra é o geométrico (±1 cm)", absf(extra - previsto) < 0.01,
			"%.3f m, previsto %.3f m" % [extra, previsto])
		var cos_previsto := 10.0 / sqrt(100.0 + 6.25)
		var cos_obtido: float = achado["cos"]
		_check("parede à frente da arma: o cosseno da direção bate com a geometria (±0,01)",
			absf(cos_obtido - cos_previsto) < 0.01, "%.3f, previsto %.3f" % [cos_obtido, cos_previsto])
	# um obstáculo entre o ponto e o ouvinte tira esse eco (o próprio obstáculo gera outros, em outros pontos)
	_caixa(Vector3(5.0, 1.5, -3.75), Vector3(0.6, 3.0, 0.6))
	await _fisica(2)
	ecos = Eco.reflexoes(_espaco(), origem, ouvinte, Vector3.RIGHT, dirs, 90.0)
	var sobrou := false
	for e in ecos:
		if (e["ponto"] as Vector3).distance_to(esperado) < 0.05:
			sobrou = true
	_check("obstáculo no caminho: o eco da parede some", not sobrou)
	var no_chao := 0
	for e in ecos:
		if (e["ponto"] as Vector3).y < 0.1:
			no_chao += 1
	_check("chão: nenhum eco sai do chão (chega junto do som direto)", no_chao == 0, "%d" % no_chao)
	# direção e material: as contas do ganho (sem a distância, que entra na curva do volume)
	var reto := _acustica._ganho_eco_db(1.0, 0.1, 0.0)
	var atras := _acustica._ganho_eco_db(-1.0, 0.1, 0.0)
	_check("direção: eco de superfície atrás da arma sai 10 dB mais fraco",
		absf((reto - atras) - 10.0) < 0.01, "%.2f dB" % (reto - atras))
	var absorve := _acustica._ganho_eco_db(1.0, 0.7, 0.0)
	var reflete := _acustica._ganho_eco_db(1.0, 0.02, 0.0)
	var previsto_material := 10.0 * log(0.3) / log(10.0) - 10.0 * log(0.98) / log(10.0)
	_check("material: superfície que absorve 70% devolve o eco 5,1 dB mais fraco que uma de 2%",
		absf((absorve - reflete) - previsto_material) < 0.01, "%.2f dB" % (absorve - reflete))


## Parte 2: o perfil de cada lugar sai da geometria (nenhum mapa diz "isto é uma casa").
func _testa_lugares() -> void:
	_novo_cenario()
	await _fisica(2)
	var campo := _perfil(Vector3(0.0, 1.5, 0.0))
	_check("lugar: campo aberto (só o chão) é \"aberto\"", campo == "aberto", campo)
	_novo_cenario()
	_caixas_casa()
	await _fisica(2)
	var casa := _perfil(Vector3(0.0, 1.5, 0.0))
	_check("lugar: sala pequena com teto é \"casa\"", casa == "casa", casa)
	_novo_cenario()
	_caixas_galpao()
	await _fisica(2)
	var galpao := _perfil(Vector3(0.0, 1.5, 0.0))
	_check("lugar: galpão grande com teto alto é \"galpao\"", galpao == "galpao", galpao)
	_novo_cenario()
	_caixas_corredor()
	await _fisica(2)
	var corredor := _perfil(Vector3(0.0, 1.5, 0.0))
	_check("lugar: corredor (paredes dos dois lados, comprido, sem teto) é \"corredor\"", corredor == "corredor", corredor)
	_novo_cenario()
	await _fisica(2)
	var floresta := _perfil(Vector3(0.0, 1.5, 0.0), _arbustos_perto())
	_check("lugar: 14 arbustos a menos de 8 m são \"floresta\"", floresta == "floresta", floresta)
	var poucos := PackedVector3Array(_arbustos_perto().slice(0, 3))
	var pouca_mata := _perfil(Vector3(0.0, 1.5, 0.0), poucos)
	_check("lugar: 3 arbustos não fazem floresta", pouca_mata == "aberto", pouca_mata)


## Parte 3: o que entra na fila de cada lugar, a partir de um tiro de verdade (Acustica.tocar_disparo).
func _testa_tiros() -> void:
	_acustica.definir_qualidade("alta")
	_acustica.definir_eco(true)
	_novo_cenario()
	_ouvinte.global_position = Vector3(0.0, 1.65, 0.0)
	await _fisica(2)
	var campo := _tiro(Vector3(0.0, 1.5, -10.0), Vector3(0.0, 0.0, 1.0))
	_check("campo aberto: nenhum eco discreto (o som se espalha e some)", campo == 0, "%d" % campo)

	_novo_cenario()
	_caixas_casa()
	_ouvinte.global_position = Vector3(1.0, 1.65, 0.0)
	await _fisica(2)
	var casa := _tiro(Vector3(-0.8, 1.5, 0.0), Vector3(1.0, 0.0, 0.0))
	var maior_casa := _maximo(_atrasos())
	_check("casa: ecos curtos (todos abaixo de 30 ms)", casa >= 2 and maior_casa < 0.03,
		"%d ecos, o mais longo %.1f ms" % [casa, maior_casa * 1000.0])

	_novo_cenario()
	_caixas_galpao()
	_ouvinte.global_position = Vector3(2.0, 1.65, 0.0)
	await _fisica(2)
	var galpao := _tiro(Vector3(0.0, 1.5, 0.0), Vector3(1.0, 0.0, 0.0))
	var menor_galpao := _minimo(_atrasos())
	_check("galpão: ecos mais longos (pelo menos quatro, nenhum antes de 25 ms)",
		galpao >= 4 and menor_galpao >= 0.025, "%d ecos, o primeiro em %.1f ms" % [galpao, menor_galpao * 1000.0])
	_acustica.definir_qualidade("baixa")
	var baixa := _tiro(Vector3(0.0, 1.5, 0.0), Vector3(1.0, 0.0, 0.0))
	_check("qualidade baixa: no máximo dois ecos por tiro", baixa <= 2, "%d" % baixa)
	_acustica.definir_qualidade("alta")

	_novo_cenario()
	_caixas_corredor()
	_ouvinte.global_position = Vector3(2.0, 1.5, 0.0)
	await _fisica(2)
	var corredor := _tiro(Vector3(0.0, 1.5, 0.0), Vector3(1.0, 0.0, 0.0))
	var maior_corredor := _maximo(_atrasos())
	_check("corredor: reflexões rápidas e fortes (pelo menos duas, todas abaixo de 15 ms)",
		corredor >= 2 and maior_corredor < 0.015, "%d ecos, o mais longo %.1f ms" % [corredor, maior_corredor * 1000.0])
	_acustica.definir_eco(false)
	var desligado := _tiro(Vector3(0.0, 1.5, 0.0), Vector3(1.0, 0.0, 0.0))
	_check("eco desligado: nenhum eco entra na fila", desligado == 0, "%d" % desligado)
	_acustica.definir_eco(true)

	_novo_cenario()
	var arbustos := _arbustos_perto()
	_acustica.definir_vegetacao(arbustos)
	_ouvinte.global_position = Vector3(5.0, 1.65, 0.0)
	await _fisica(2)
	var floresta := _tiro(Vector3(0.0, 1.5, 0.0), Vector3(1.0, 0.0, 0.0))
	var de_arbusto := 0
	for e in _acustica._ecos:
		if arbustos.has(e["origem"] as Vector3):
			de_arbusto += 1
	_check("floresta: o eco vem dos arbustos de verdade (espalhado)", floresta >= 1 and de_arbusto == floresta,
		"%d ecos, %d de arbustos" % [floresta, de_arbusto])


## Uma gravação do Master: lê enquanto as vozes tocam e por pelo menos 1,5 s (para o eco mais longo do teste).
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


func _ler() -> PackedVector2Array:
	var n := _cap.get_frames_available()
	if n <= 0:
		return PackedVector2Array()
	return _cap.get_buffer(n)


## Primeiro frame da gravação com som acima de −80 dB: o começo do eco, contado a partir do tiro.
func _primeiro_som(acc: PackedVector2Array) -> int:
	for j in acc.size():
		if absf(acc[j].x) + absf(acc[j].y) > 1e-4:
			return j
	return -1


## Nível (dB) de um trecho da diferença, de a a b (índices de frame).
func _rms_db(acc: PackedVector2Array, a: int, b: int) -> float:
	var soma := 0.0
	var n := 0
	for i in range(maxi(a, 0), mini(b, acc.size())):
		soma += acc[i].x * acc[i].x + acc[i].y * acc[i].y
		n += 2
	return 10.0 * log(maxf(soma / maxf(1.0, float(n)), 1e-18)) / log(10.0)


## Espera o silêncio: o que sobra de um tiro anterior (vozes ainda tocando) entraria na gravação seguinte.
func _silencio() -> void:
	_acustica._ecos.clear()
	var t0 := Time.get_ticks_msec()
	while _acustica.vozes_ativas() > 0 and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	await _quadro(4)


## Grava um tiro com o eco ligado. O silêncio antes e a semente do sorteio são os mesmos de sempre, para o tiro sair igual.
func _eco_gravado(origem: Vector3, direcao: Vector3) -> PackedVector2Array:
	await _silencio()
	_acustica._saturacao = 0.0
	_acustica._rng.seed = 4242
	_acustica._ultima_variante.clear()
	_acustica.definir_eco(true)
	return await _gravar(Acustica.novo_evento(1, origem, direcao, &"scar", false))


## Muda o mudo dos perfis de reverb: o tiro direto passa por eles, o eco não.
func _mudo_perfis(mudo: bool) -> void:
	for nome in Acustica.PERFIS:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(Acustica.PREFIXO_PERFIL + nome), mudo)


## Parte 4: o que o Master realmente mistura (medição).
func _testa_medicoes() -> void:
	_novo_cenario()
	_caixa(Vector3(0.0, 10.0, -40.15), Vector3(40.0, 20.0, 0.3))  # parede a 30 m atrás da arma (face em z = -40)
	_ouvinte.global_position = Vector3(0.0, 1.65, 0.0)
	await _fisica(3)
	# só o eco entra na gravação: o tiro direto passa pelos perfis de reverb, que ficam mudos nesta parte
	_mudo_perfis(true)
	var origem := Vector3(0.0, 1.5, -10.0)
	# tiro para o ouvinte: a parede fica atrás da arma (eco mais fraco). Tiro para a parede: ela fica à frente.
	var atras := await _eco_gravado(origem, Vector3(0.0, 0.0, 1.0))
	var frente := await _eco_gravado(origem, Vector3(0.0, 0.0, -1.0))
	_mudo_perfis(false)
	var ponto_parede := Vector3(0.0, 1.5, -40.0)
	var extra_previsto := origem.distance_to(ponto_parede) + ponto_parede.distance_to(_ouvinte.global_position) \
		- origem.distance_to(_ouvinte.global_position)
	var atraso_previsto := extra_previsto / Eco.VELOCIDADE_SOM
	var quando_atras := _primeiro_som(atras)
	var quando_frente := _primeiro_som(frente)
	var t_atras := float(quando_atras) / _sr
	print("medido: eco da parede atrás da arma começa em %.1f ms (previsto %.1f ms)" % [t_atras * 1000.0, atraso_previsto * 1000.0])
	# a chegada é o primeiro som acima de −80 dB. A mistura entrega o som em blocos (cerca de 14 ms até o primeiro som, para
	# o tiro direto e para o eco) e a explosão leva uns 10 ms para subir: por isso a tolerância é de 25 ms.
	_check("medido: o eco chega ao ouvido no atraso do caminho (±25 ms: latência da mistura e subida do som)",
		quando_atras >= 0 and absf(t_atras - atraso_previsto) < 0.025,
		"medido %.1f ms, previsto %.1f ms" % [t_atras * 1000.0, atraso_previsto * 1000.0])
	var janela := int(0.25 * _sr)
	var db_atras := _rms_db(atras, quando_atras, quando_atras + janela)
	var db_frente := _rms_db(frente, quando_frente, quando_frente + janela)
	_check("medido: o eco existe (acima de −80 dB nos 0,25 s depois do início)", db_atras > -80.0 and db_frente > -80.0,
		"atrás %.1f dB, frente %.1f dB" % [db_atras, db_frente])
	var diferenca := db_frente - db_atras
	_check("medido: o eco da parede à frente da arma sai 10 dB mais forte que o de trás (±1,5 dB)",
		absf(diferenca - 10.0) < 1.5, "medido %.1f dB" % diferenca)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	AudioServer.add_bus_effect(0, AudioEffectCapture.new())
	_cap = AudioServer.get_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	_sr = AudioServer.get_mix_rate()
	_acustica = Acustica.new()
	root.add_child(_acustica)
	# o ouvinte é uma câmera ativa, como no jogo: sem ela o áudio 3D não chega ao Master (medido aqui)
	_ouvinte = Camera3D.new()
	root.add_child(_ouvinte)
	_ouvinte.global_position = Vector3(0.0, 1.65, 0.0)
	_ouvinte.make_current()
	_acustica.definir_ouvinte(_ouvinte)
	await _quadro(3)
	print("taxa de amostragem da mistura: %.0f Hz" % _sr)
	await _testa_geometria()
	await _testa_lugares()
	await _testa_tiros()
	await _testa_medicoes()
	print("")
	if _falhas == 0:
		print("TESTES DO ECO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

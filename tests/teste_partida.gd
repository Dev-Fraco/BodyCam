extends SceneTree
## Teste (headless) da cena principal: partida por rodadas, economia, compra, bots que atiram e navegação.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	p.com_bots = true  # esta suíte testa a partida de time contra time, com os bots
	root.add_child(p)
	await _quadros(3)

	_check("cena tem o jogador e nove bots", p.bots.size() == 9 and p.partida.combatentes.size() == 10,
		str(p.bots.size()))
	_check("começa na compra, rodada 1, placar zero", p.partida.fase == p.partida.Fase.COMPRA
		and p.partida.rodada == 1 and p.partida.placar == [0, 0])

	# navegação: há caminho do nascimento azul ao laranja, pela garagem (espera o mapa de navegação sincronizar)
	await _quadros(10)
	var mapa_nav: RID = p.mapa.regiao.get_navigation_map()
	var caminho: PackedVector3Array = NavigationServer3D.map_get_path(mapa_nav,
		p.mapa.nascimento_azul[0], p.mapa.nascimento_laranja[0], true)
	_check("há caminho entre os dois nascimentos, pela garagem", caminho.size() >= 2, str(caminho.size()))

	# compra: as armas são grátis por enquanto (preço 0), então o SCAR-H compra mesmo sem dinheiro; o colete ainda custa
	var jogador = p.jogador
	jogador.dinheiro = 0
	_check("compra do SCAR-H de graça, mesmo sem dinheiro", p.partida.comprar(jogador, &"scar"))
	_check("SCAR-H trocou a arma e não cobrou nada", jogador.arma.id == &"scar" and jogador.dinheiro == 0)
	var colete_antes: float = jogador.colete
	_check("sem dinheiro, o colete não é comprado", not p.partida.comprar(jogador, &"colete") and jogador.colete == colete_antes)
	jogador.dinheiro = 1000
	_check("compra de colete põe 100 de colete", p.partida.comprar(jogador, &"colete") and jogador.colete == 100.0)
	_check("não compra a pistola (já é a arma padrão)", not p.partida.comprar(jogador, &"pistola"))
	_check("o soco não se compra: todo combatente já tem", not p.partida.comprar(jogador, &"soco"))

	# o jogador não se mexe na compra (congelado)
	var inicio: Vector3 = jogador.global_position
	Input.action_press(&"andar_frente")
	await _quadros(30)
	Input.action_release(&"andar_frente")
	_check("na compra o jogador fica parado", jogador.global_position.distance_to(inicio) < 0.05,
		"%.3f m" % jogador.global_position.distance_to(inicio))

	# rodada ao vivo: pula a compra
	p.partida.tempo = 0.0
	await _quadros(2)
	_check("depois da compra começa a rodada ao vivo", p.partida.fase == p.partida.Fase.AO_VIVO)

	# mata todos do laranja: o azul vence a rodada
	var dinheiro_antes: int = jogador.dinheiro
	for b in p.bots:
		if b.time == 1:
			b.tomar_dano(999.0, false, jogador, "Pistola")
	await _quadros(2)
	_check("sem o laranja, a rodada acaba com vitória do azul",
		p.partida.fase == p.partida.Fase.FIM_DA_RODADA and p.partida.placar[0] == 1 and p.partida.vencedor_da_rodada == 0)
	_check("jogador ganhou 300 por cada abate e o prêmio de vitória",
		jogador.dinheiro == dinheiro_antes + 5 * 300 + 3250, str(jogador.dinheiro))

	# fim da rodada: vai para a próxima, com todos vivos de novo
	p.partida.tempo = 0.0
	await _quadros(2)
	_check("depois do fim da rodada começa a rodada 2", p.partida.rodada == 2 and p.partida.fase == p.partida.Fase.COMPRA)
	_check("na rodada 2 todos estão vivos", p.bots.all(func(b): return b.vivo) and jogador.vivo)

	# bot atira: põe o jogador na frente de um bot laranja, sem outros por perto, e espera
	p.partida.tempo = 0.0
	await _quadros(2)
	var solitario = null
	for b in p.bots:
		if b.time == 1:
			if solitario == null:
				solitario = b
			else:
				b.tomar_dano(999.0, false, jogador, "Pistola")
	for b in p.bots:
		if b.time == 0:
			b.tomar_dano(999.0, false, null, "Pistola")
	# dentro da garagem, no corredor do nascimento laranja (z = -21), a 10 m do jogador: a linha entre os dois fica livre
	var laranja: Vector3 = p.mapa.nascimento_laranja[0]
	solitario.global_position = laranja
	jogador.global_position = Vector3(laranja.x - 10.0, laranja.y, laranja.z)
	solitario.rotation.y = PI * 0.5  # de frente para o jogador, que está a oeste
	jogador.rotation.y = -PI * 0.5  # de frente para o bot, que está a leste
	var vida_antes: float = jogador.vida
	await _quadros(240)
	_check("bot laranja enxerga e atira no jogador", jogador.vida < vida_antes, "vida %.1f -> %.1f" % [vida_antes, jogador.vida])

	print("")
	if _falhas == 0:
		print("TESTES DA PARTIDA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

extends SceneTree
## Teste (headless) do modo livre: a cena sem bots. Não há time contra time: a rodada começa ao vivo, o relógio não conta,
## a compra fica aberta o tempo todo, e a rodada acaba quando o jogador morre (a seguinte começa com ele vivo de novo).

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
	root.add_child(p)
	await _quadros(3)
	var partida = p.partida
	var jogador = p.jogador

	_check("sem bots (o padrão): a cena não tem bots e o jogador é o único combatente",
		not p.com_bots and p.bots.is_empty() and partida.combatentes.size() == 1 and not partida.tem_adversarios(),
		"%d bots, %d combatentes" % [p.bots.size(), partida.combatentes.size()])
	_check("começa ao vivo, sem a espera da compra, na rodada 1, com o jogador vivo",
		partida.fase == partida.Fase.AO_VIVO and partida.rodada == 1 and jogador.vivo)
	_check("a compra fica aberta ao vivo, porque não há adversários", partida.compra_aberta())

	jogador.dinheiro = 3000
	_check("compra o SCAR-H ao vivo", partida.comprar(jogador, &"scar") and jogador.arma.id == &"scar")

	# o relógio não conta: a rodada não acaba pelo tempo, e o HUD mostra traços no lugar do tempo
	await _quadros(120)
	_check("o relógio não conta e a rodada continua ao vivo", partida.fase == partida.Fase.AO_VIVO and partida.tempo < 0.0,
		"tempo %.2f, fase %d" % [partida.tempo, int(partida.fase)])
	_check("o HUD mostra --:-- sem relógio e m:ss com ele",
		BodycamVisual._formatar(partida.tempo) == "--:--" and BodycamVisual._formatar(115.0) == "1:55")

	# o jogador morre: a rodada acaba sem vencedor, e o placar não muda
	jogador.tomar_dano(999.0, false, null, "Pistola")
	await _quadros(2)
	_check("quando o jogador morre, a rodada acaba sem vencedor e o placar não muda",
		partida.fase == partida.Fase.FIM_DA_RODADA and partida.vencedor_da_rodada == -1 and partida.placar == [0, 0],
		"fase %d, vencedor %d" % [int(partida.fase), partida.vencedor_da_rodada])
	_check("morto, o jogador não compra", not partida.comprar(jogador, &"colete"))

	# a rodada seguinte começa logo, ao vivo, com o jogador vivo de novo
	partida.tempo = 0.0
	await _quadros(2)
	_check("a rodada seguinte é a 2, ao vivo, com o jogador vivo de novo",
		partida.rodada == 2 and partida.fase == partida.Fase.AO_VIVO and jogador.vivo)

	print("")
	if _falhas == 0:
		print("TESTES DO MODO LIVRE PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

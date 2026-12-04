extends SceneTree
## Teste (headless) da câmera corporal: o HUD mostra o que a partida manda, o REC existe, o feed de mortes e o menu.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var bc := BodycamVisual.new()
	root.add_child(bc)
	await process_frame
	bc.atualizar({
		"vida": 73.0, "colete": 40.0, "arma": "Rifle de assalto", "municao": 22, "reserva": 90,
		"recarregando": false, "dinheiro": 1800, "rodada": 3, "fase": 1, "tempo": 75.2,
		"placar": [2, 1], "vivo": true, "abertura": 0.01,
	})
	_check("vida aparece no HUD", bc._vida.text == "VIDA  73", bc._vida.text)
	_check("colete aparece no HUD", bc._colete.text == "COLETE  40", bc._colete.text)
	_check("munição aparece com arma e pente", bc._municao.text.contains("22 / 90") and bc._municao.text.contains("Rifle"),
		bc._municao.text)
	_check("rodada e tempo aparecem (1:16 arredondado para cima)", bc._rodada.text.contains("RODADA 3") and bc._rodada.text.contains("1:16"),
		bc._rodada.text)
	_check("placar aparece", bc._placar.text.contains("2") and bc._placar.text.contains("1"), bc._placar.text)
	_check("vivo: sem aviso de eliminado", bc._status.text == "")

	bc.atualizar({
		"vida": 0.0, "colete": 0.0, "arma": "Pistola", "municao": 13, "reserva": 39,
		"recarregando": true, "dinheiro": 200, "rodada": 4, "fase": 0, "tempo": 9.0,
		"placar": [0, 0], "vivo": false, "abertura": 0.02,
	})
	_check("morto mostra ELIMINADO", bc._status.text.contains("ELIMINADO"))
	_check("recarregando aparece na munição", bc._municao.text.contains("RECARREGANDO"))

	bc.registrar_morte("Azul 2", "Você", "Rifle de assalto", true)
	bc.registrar_morte("Laranja 1", "Azul 3", "Pistola", false)
	_check("feed registra a morte com a arma e a marca de cabeça",
		bc._feed.text.contains("Você") and bc._feed.text.contains("cabeça") and bc._feed.text.contains("Azul 2"), bc._feed.text)
	for i in 10:
		bc.registrar_morte("X%d" % i, "Y", "Pistola", false)
	_check("feed guarda só as últimas cinco mortes", bc._feed_linhas.size() == 5)

	bc.mostrar_menu(true, "COMPRA\n1   Submetralhadora   $1250")
	_check("menu aparece com as opções", bc._menu.visible and bc._menu.text.contains("Submetralhadora"))
	bc.mostrar_menu(false)
	_check("menu fecha", not bc._menu.visible)

	bc.marca_acerto(true)
	_check("marca de acerto na cabeça fica ativa", bc._acerto_t > 0.0 and bc._acerto_cabeca)

	print("")
	if _falhas == 0:
		print("TESTES DA CÂMERA CORPORAL PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

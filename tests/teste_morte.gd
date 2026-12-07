extends SceneTree
## Teste (headless) da reação do bot a um tiro: a queda que cada tiro escolhe (cabeça, arma automática, costas ou barriga), o
## tiro que não mata (cai, fica caído, se levanta de volta ao repouso e segue vivo), os tiros que chegam durante a reação, o
## tiro que mata (fica deitado no último quadro e não se mexe) e o reviver.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


## O chão, com a face de cima em y = 0. A origem de um combatente são os pés, então ele fica de pé nesse chão.
func _chao(mundo: Node3D) -> void:
	var chao := StaticBody3D.new()
	chao.collision_layer = Balistica.CAMADA_MUNDO
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(80.0, 1.0, 80.0)
	colisor.shape = forma
	colisor.position = Vector3(0.0, -0.5, 0.0)
	chao.add_child(colisor)
	mundo.add_child(chao)


## Um bot no ponto, virado para `giro` (em radianos). De treino, ele fica parado e não procura quem atirou, então o teste
## vê só a reação ao tiro. Sem treino, ele é um bot comum: parado até ser atingido.
func _bot(mundo: Node3D, posicao: Vector3, giro: float, treino: bool) -> Bot:
	var bot := Bot.new()
	bot.configurar("Alvo", 1)
	mundo.add_child(bot)
	if treino:
		bot.colocar_de_treino(posicao, giro)
	else:
		bot.global_position = posicao
		bot.rotation.y = giro
	return bot


func _atirador(mundo: Node3D, posicao: Vector3) -> Combatente:
	var atirador := Combatente.new()
	atirador.configurar("Atirador", 0)
	mundo.add_child(atirador)
	atirador.global_position = posicao
	return atirador


## As poses de todos os ossos do militar, para comparar a pose de pé com a pose durante e depois da queda.
func _poses(esqueleto: Skeleton3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for i in esqueleto.get_bone_count():
		poses.append(esqueleto.get_bone_pose(i))
	return poses


func _mesmas_poses(a: Array[Transform3D], b: Array[Transform3D]) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true


## O clipe que um tiro escolhe: o bot volta a viver no mesmo lugar, o tiro acerta e o clipe é lido na hora.
func _clipe_do_tiro(bot: Bot, dano: float, na_cabeca: bool, atacante: Combatente, arma: String) -> String:
	bot.reviver(bot.global_position, bot.rotation.y)
	bot.tomar_dano(dano, na_cabeca, atacante, arma)
	return bot._clip


func _run() -> void:
	await process_frame
	var mundo := Node3D.new()
	root.add_child(mundo)
	_chao(mundo)

	# 1) a queda que cada tiro escolhe, e o clipe que sai quando o tiro chega
	var sel := _bot(mundo, Vector3.ZERO, 0.0, false)
	var frente := _atirador(mundo, Vector3(0.0, 0.0, -6.0))
	var costas := _atirador(mundo, Vector3(0.0, 0.0, 6.0))
	_check("cabeça: o agachado, com qualquer arma e de qualquer lado",
		sel._escolher_queda(frente, "Pistola", true) == "agachado" and sel._escolher_queda(costas, "SCAR-H", true) == "agachado")
	_check("arma automática: a rajada no corpo, de frente ou pelas costas",
		sel._escolher_queda(frente, "SCAR-H", false) == "rajada_corpo" and sel._escolher_queda(costas, "SCAR-H", false) == "rajada_corpo")
	_check("pelas costas, com arma que não é automática: a queda para a frente",
		sel._escolher_queda(costas, "Pistola", false) == "pelas_costas")
	_check("de frente, com arma que não é automática: a queda do tiro na barriga",
		sel._escolher_queda(frente, "Pistola", false) == "tiro_barriga")
	_check("sem atirador conhecido: a barriga, ou a rajada se a arma for automática",
		sel._escolher_queda(null, "Soco", false) == "tiro_barriga" and sel._escolher_queda(null, "SCAR-H", false) == "rajada_corpo")
	sel.rotation.y = PI
	_check("a frente é para onde o bot está virado: virado para trás, quem estava atrás passa a estar na frente",
		sel._escolher_queda(costas, "Pistola", false) == "tiro_barriga" and sel._escolher_queda(frente, "Pistola", false) == "pelas_costas")
	sel.rotation.y = 0.0
	_check("arma automática é a que o catálogo diz, pelo nome que aparece na morte",
		Bot._arma_automatica("SCAR-H") and not Bot._arma_automatica("Pistola") and not Bot._arma_automatica("Soco")
		and not Bot._arma_automatica("Arma inventada"))
	_check("tiro na cabeça que não mata: o agachado",
		_clipe_do_tiro(sel, 10.0, true, frente, "Pistola") == "agachado")
	_check("tiro de fuzil automático que não mata: a rajada no corpo",
		_clipe_do_tiro(sel, 10.0, false, frente, "SCAR-H") == "rajada_corpo")
	_check("tiro pelas costas que não mata: a queda para a frente",
		_clipe_do_tiro(sel, 10.0, false, costas, "Pistola") == "pelas_costas")
	_check("tiro de frente que não mata: a queda do tiro na barriga",
		_clipe_do_tiro(sel, 10.0, false, frente, "Pistola") == "tiro_barriga")
	_check("o tiro que não mata deixa o bot vivo, com a vida que o tiro tirou",
		sel.vivo and is_equal_approx(sel.vida, 90.0), "vida %.0f" % sel.vida)
	_check("tiro na cabeça que mata: morre no agachado, sem vida e sem colisão",
		_clipe_do_tiro(sel, 200.0, true, frente, "SCAR-H") == "agachado" and not sel.vivo
		and sel.estado == Bot.Estado.MORTO and sel._colisor.disabled)

	# 2) um tiro que não mata: cai no clipe escolhido, fica caído, se levanta de volta ao repouso e segue vivo. Os tiros que
	# chegam durante a reação tiram vida, reiniciam a espera deitado ou fazem cair de novo do ponto em que o bot está, mas não
	# trocam a queda que já começou
	var alvo := _bot(mundo, Vector3(20.0, 0.0, 0.0), 0.0, true)
	var de_frente := _atirador(mundo, Vector3(20.0, 0.0, -6.0))
	await _fisica(60)
	var poses_repouso := _poses(alvo._esqueleto)
	var pos_tiro := alvo.global_position
	alvo.tomar_dano(10.0, false, de_frente, "Pistola")
	_check("o tiro que não mata começa a queda com o clipe escolhido, sem colisão",
		alvo._fase == Bot.Fase.CAINDO and alvo._clip == "tiro_barriga" and alvo._colisor.disabled,
		"fase %d, clipe %s" % [alvo._fase, alvo._clip])
	alvo.tomar_dano(10.0, true, de_frente, "SCAR-H")
	_check("um segundo tiro durante a queda só tira vida: a queda não troca nem reinicia",
		alvo._fase == Bot.Fase.CAINDO and alvo._clip == "tiro_barriga" and is_equal_approx(alvo.vida, 50.0),
		"vida %.0f" % alvo.vida)
	var quadros := 0
	while alvo._fase == Bot.Fase.CAINDO and quadros < 900:
		await physics_frame
		quadros += 1
	var duracao := float(quadros) / float(Engine.physics_ticks_per_second)
	_check("a queda dura o tempo do clipe, e o bot termina caído",
		alvo._fase == Bot.Fase.CAIDO and absf(duracao - alvo._duracao_clip) < 0.05,
		"%.2f s, clipe de %.2f s" % [duracao, alvo._duracao_clip])
	_check("caído, o militar está numa pose diferente da de pé (a animação mexe o esqueleto)",
		not _mesmas_poses(_poses(alvo._esqueleto), poses_repouso))
	_check("durante a queda o bot não anda nem cai: fica onde levou o tiro",
		alvo.global_position.distance_to(pos_tiro) < 0.001,
		"deslocou %.4f m" % alvo.global_position.distance_to(pos_tiro))

	await _fisica(20)
	alvo.tomar_dano(5.0, false, de_frente, "Pistola")
	_check("um tiro deitado reinicia a espera antes de levantar",
		alvo._fase == Bot.Fase.CAIDO and alvo._tempo_caido == 0.0)
	await _fisica(20)
	_check("ainda deitado, 1/3 s depois do último tiro, o bot não se levantou",
		alvo._fase == Bot.Fase.CAIDO)
	quadros = 0
	while alvo._fase == Bot.Fase.CAIDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("depois de deitado, o bot começa a se levantar", alvo._fase == Bot.Fase.LEVANTANDO)

	await _fisica(10)
	var levantando := alvo._fase == Bot.Fase.LEVANTANDO
	var posicao_ao_levantar := alvo._posicao
	alvo.tomar_dano(5.0, false, de_frente, "Pistola")
	_check("um tiro ao se levantar faz o bot cair de novo, do ponto em que está",
		levantando and alvo._fase == Bot.Fase.CAINDO and is_equal_approx(alvo._posicao, posicao_ao_levantar)
		and alvo._clip == "tiro_barriga",
		"levantando antes do tiro: %s" % str(levantando))
	quadros = 0
	while alvo._fase != Bot.Fase.NADA and quadros < 1800:
		await physics_frame
		quadros += 1
	_check("depois da nova queda, o bot volta de pé: pose do repouso, colisão de volta e sem animação",
		alvo._fase == Bot.Fase.NADA and not alvo._colisor.disabled and not alvo._anim.is_playing()
		and _mesmas_poses(_poses(alvo._esqueleto), poses_repouso))
	_check("o bot segue vivo, com a vida que os tiros deixaram",
		alvo.vivo and is_equal_approx(alvo.vida, 40.0), "vida %.0f" % alvo.vida)

	# 3) um tiro que mata: cai até o último quadro do clipe e fica deitado, sem se levantar e sem se mexer
	var morto := _bot(mundo, Vector3(-20.0, 0.0, 0.0), 0.0, false)
	var de_costas := _atirador(mundo, Vector3(-20.0, 0.0, 6.0))
	await _fisica(60)
	var poses_morto := _poses(morto._esqueleto)
	var pos_morte := morto.global_position
	morto.tomar_dano(200.0, false, de_costas, "Pistola")
	_check("tiro que mata: o clipe é o das costas, e o bot já está morto e sem colisão",
		morto._clip == "pelas_costas" and not morto.vivo and morto.estado == Bot.Estado.MORTO
		and morto._colisor.disabled and morto._fase == Bot.Fase.CAINDO)
	quadros = 0
	while morto._fase == Bot.Fase.CAINDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("a queda que mata termina no último quadro do clipe, deitada",
		morto._fase == Bot.Fase.MORTO and is_equal_approx(morto._posicao, morto._duracao_clip))
	_check("deitada, a pose é outra: o militar não ficou de pé",
		not _mesmas_poses(_poses(morto._esqueleto), poses_morto))
	await _fisica(240)
	_check("o morto continua caído, sem se levantar nem se mexer",
		morto._fase == Bot.Fase.MORTO and not morto.vivo and morto.global_position.distance_to(pos_morte) < 0.001)
	morto.tomar_dano(10.0, false, de_frente, "Pistola")
	_check("morto não toma mais tiro: a queda não muda",
		morto._fase == Bot.Fase.MORTO and is_equal_approx(morto.vida, 0.0))

	# 4) o reviver tira o bot do chão: vivo, de pé, com colisão, vida cheia e a pose do repouso
	morto.reviver(Vector3(-20.0, 0.0, 0.0), 0.0)
	_check("reviver tira o bot do chão: de pé, vivo, com colisão, vida cheia e pose do repouso",
		morto.vivo and morto._fase == Bot.Fase.NADA and not morto._colisor.disabled and not morto._anim.is_playing()
		and _mesmas_poses(_poses(morto._esqueleto), poses_morto) and is_equal_approx(morto.vida, 100.0))
	await _fisica(30)
	_check("depois de reviver, o bot segue de pé, parado e vivo",
		morto.vivo and morto._fase == Bot.Fase.NADA and morto.estado == Bot.Estado.PARADO)

	print("")
	if _falhas == 0:
		print("TESTES DA REAÇÃO A TIRO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

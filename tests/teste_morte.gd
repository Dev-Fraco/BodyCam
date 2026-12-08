extends SceneTree
## Teste (headless) da reação do bot a um tiro. Um tiro que não mata toca o dano da parte atingida (cabeça ou peito) ou, pelas
## costas, só o começo da queda para a frente (até a janela, com o militar ainda no chão); depois para nessa pose, volta ao
## repouso e segue vivo, com a colisão ligada. Um tiro que mata toca o clipe da morte até o fim e o bot fica deitado. Também
## cobre a escolha da animação (cabeça, arma automática, costas ou barriga), os tiros que chegam durante a reação, a morte no
## meio da reação e o reviver.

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


## A parte mais baixa da pele do militar, no mundo: é ela que toca o chão. Lê um vértice em cada 16 de cada malha, com a pose
## do esqueleto (o skin), como o militar aparece na tela.
func _pele_mais_baixa(corpo: Node3D) -> float:
	var baixo := INF
	for no in corpo.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		if malha.mesh == null or malha.skin == null:
			continue
		var esqueleto := malha.get_node_or_null(malha.skeleton) as Skeleton3D
		if esqueleto == null:
			continue
		esqueleto.force_update_all_bone_transforms()
		for s in malha.mesh.get_surface_count():
			var dados := malha.mesh.surface_get_arrays(s)
			var vertices: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
			var ossos: PackedInt32Array = dados[Mesh.ARRAY_BONES]
			var pesos: PackedFloat32Array = dados[Mesh.ARRAY_WEIGHTS]
			var poses: Array[Transform3D] = []
			for i in malha.skin.get_bind_count():
				poses.append(esqueleto.get_bone_global_pose(esqueleto.find_bone(malha.skin.get_bind_name(i))) * malha.skin.get_bind_pose(i))
			for i in range(0, vertices.size(), 16):
				var p := Vector3.ZERO
				for k in 4:
					var w := pesos[i * 4 + k]
					if w > 0.0:
						p += w * (poses[ossos[i * 4 + k]] * vertices[i])
				baixo = minf(baixo, (esqueleto.global_transform * p).y)
	return baixo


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

	# 1) a animação que cada tiro escolhe, e a janela (o começo do clipe) que um tiro que não mata toca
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
	_check("tiro na cabeça que não mata: o dano da cabeça",
		_clipe_do_tiro(sel, 10.0, true, frente, "Pistola") == "dano_cabeca")
	_check("tiro de fuzil automático que não mata: o dano do peito, como qualquer tiro de frente",
		_clipe_do_tiro(sel, 10.0, false, frente, "SCAR-H") == "dano_peito")
	_check("tiro pelas costas que não mata: o começo da queda para a frente",
		_clipe_do_tiro(sel, 10.0, false, costas, "Pistola") == "pelas_costas")
	_check("tiro de frente que não mata: o dano do peito",
		_clipe_do_tiro(sel, 10.0, false, frente, "Pistola") == "dano_peito")
	_check("o tiro que não mata deixa o bot vivo, com a vida que o tiro tirou",
		sel.vivo and is_equal_approx(sel.vida, 90.0), "vida %.0f" % sel.vida)
	var janelas := true
	var info := ""
	for caso in [[true, "Pistola", frente, "dano_cabeca"], [false, "SCAR-H", frente, "dano_peito"],
			[false, "Pistola", costas, "pelas_costas"], [false, "Pistola", frente, "dano_peito"]]:
		var clipe := _clipe_do_tiro(sel, 10.0, caso[0], caso[2], caso[1])
		var fim_esperado := minf(float(Bot.JANELA_REACAO.get(clipe, sel._duracao_clip)), sel._duracao_clip)
		janelas = janelas and clipe == caso[3] and is_equal_approx(sel._fim_reacao, fim_esperado)
		info += "%s %.2f de %.2f s; " % [clipe, sel._fim_reacao, sel._duracao_clip]
	_check("num tiro que não mata, o dano toca o clipe inteiro e a queda pelas costas só a sua janela", janelas, info)
	_check("tiro na cabeça que mata: morre no agachado, sem vida e sem colisão",
		_clipe_do_tiro(sel, 200.0, true, frente, "SCAR-H") == "agachado" and not sel.vivo
		and sel.estado == Bot.Estado.MORTO and sel._colisor.disabled)

	# 1b) na reação a cada tiro que não mata, o militar continua no chão: a parte mais baixa da pele não sai do piso nem entra nele
	var pose := _bot(mundo, Vector3(-30.0, 0.0, 0.0), 0.0, false)
	var frente_pose := _atirador(mundo, Vector3(-30.0, 0.0, -6.0))
	var costas_pose := _atirador(mundo, Vector3(-30.0, 0.0, 6.0))
	var em_pe := _pele_mais_baixa(pose.corpo)
	var maior_desvio := 0.0
	var pior := ""
	for caso in [[true, "Pistola", frente_pose], [false, "SCAR-H", frente_pose],
			[false, "Pistola", costas_pose], [false, "Pistola", frente_pose]]:
		var clipe := _clipe_do_tiro(pose, 10.0, caso[0], caso[2], caso[1])
		pose._anim.seek(pose._fim_reacao, true)
		var desvio := absf(_pele_mais_baixa(pose.corpo) - em_pe)
		if desvio > maior_desvio:
			maior_desvio = desvio
			pior = "%s, %.3f m" % [clipe, desvio]
	_check("na reação a cada tiro que não mata, o militar não sai do chão nem afunda (até 4 cm)", maior_desvio <= 0.04,
		"maior desvio: " + pior)
	pose.reviver(pose.global_position, 0.0)

	# 2) um tiro de frente que não mata: toca o dano do peito inteiro, para na última pose, volta ao repouso e segue vivo, sem
	# nunca cair. Os tiros que chegam durante a reação tiram vida e não trocam a animação nem reiniciam o clipe do ponto em que
	# o bot está
	var alvo := _bot(mundo, Vector3(20.0, 0.0, 0.0), 0.0, true)
	var de_frente := _atirador(mundo, Vector3(20.0, 0.0, -6.0))
	await _fisica(60)
	var poses_repouso := _poses(alvo._esqueleto)
	var pos_tiro := alvo.global_position
	alvo.tomar_dano(10.0, false, de_frente, "Pistola")
	_check("o tiro que não mata começa a reação com o clipe escolhido, com a colisão ligada e o bot vivo",
		alvo._fase == Bot.Fase.REAGINDO and alvo._clip == "dano_peito" and not alvo._colisor.disabled and alvo.vivo,
		"fase %d, clipe %s" % [alvo._fase, alvo._clip])
	await _fisica(3)
	var posicao_antes := alvo._posicao
	alvo.tomar_dano(10.0, true, de_frente, "SCAR-H")
	_check("um segundo tiro durante a reação tira vida, mas não troca o clipe nem reinicia o tempo",
		alvo._fase == Bot.Fase.REAGINDO and alvo._clip == "dano_peito" and is_equal_approx(alvo._posicao, posicao_antes)
		and is_equal_approx(alvo.vida, 50.0), "vida %.0f" % alvo.vida)
	var quadros := 0
	while alvo._fase == Bot.Fase.REAGINDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("a reação do tiro no peito toca o clipe inteiro e para na última pose, sem cair",
		alvo._fase == Bot.Fase.SEGURANDO and is_equal_approx(alvo._posicao, alvo._duracao_clip)
		and is_equal_approx(alvo._fim_reacao, alvo._duracao_clip),
		"fase %d, tempo no clipe %.2f s de %.2f s" % [alvo._fase, alvo._posicao, alvo._duracao_clip])
	_check("durante a reação o bot não anda: fica onde levou o tiro", alvo.global_position.distance_to(pos_tiro) < 0.001,
		"deslocou %.4f m" % alvo.global_position.distance_to(pos_tiro))
	_check("na pose do tiro o militar está diferente da de pé (a animação mexe o esqueleto)",
		not _mesmas_poses(_poses(alvo._esqueleto), poses_repouso))
	quadros = 0
	while alvo._fase == Bot.Fase.SEGURANDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("depois de segurar a pose uns 0,15 s, o bot começa a voltar ao repouso, sem cair",
		alvo._fase == Bot.Fase.VOLTANDO and absf(float(quadros) / float(Engine.physics_ticks_per_second) - Bot.TEMPO_SEGURANDO) < 0.05,
		"%d quadros" % quadros)
	await _fisica(3)
	var posicao_volta := alvo._posicao
	alvo.tomar_dano(5.0, false, de_frente, "Pistola")
	_check("um tiro durante a volta ao repouso faz o clipe tocar de novo do ponto em que está, sem salto",
		alvo._fase == Bot.Fase.REAGINDO and is_equal_approx(alvo._posicao, posicao_volta) and alvo._clip == "dano_peito",
		"antes %.3f, depois %.3f" % [posicao_volta, alvo._posicao])
	quadros = 0
	while alvo._fase != Bot.Fase.NADA and quadros < 1800:
		await physics_frame
		quadros += 1
	_check("depois da volta, o bot está de pé de novo: pose do repouso, colisão ligada, sem animação e vivo",
		alvo._fase == Bot.Fase.NADA and not alvo._colisor.disabled and not alvo._anim.is_playing()
		and _mesmas_poses(_poses(alvo._esqueleto), poses_repouso) and alvo.vivo)
	_check("o bot nunca saiu do lugar, e a vida é a que os tiros deixaram (100 − 10 − 40 − 5)",
		alvo.global_position.distance_to(pos_tiro) < 0.001 and is_equal_approx(alvo.vida, 45.0),
		"vida %.0f" % alvo.vida)

	# 2b) um tiro pelas costas que não mata: a queda para a frente toca só a janela, para nessa pose e volta ao repouso, sem cair
	var costas_viva := _bot(mundo, Vector3(40.0, 0.0, 0.0), 0.0, true)
	var atirador_costas := _atirador(mundo, Vector3(40.0, 0.0, 6.0))
	await _fisica(60)
	costas_viva.tomar_dano(10.0, false, atirador_costas, "Pistola")
	quadros = 0
	while costas_viva._fase == Bot.Fase.REAGINDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("tiro pelas costas que não mata: a queda toca só a janela e para ali, sem cair",
		costas_viva._fase == Bot.Fase.SEGURANDO and costas_viva._clip == "pelas_costas"
		and is_equal_approx(costas_viva._posicao, Bot.JANELA_REACAO["pelas_costas"])
		and costas_viva._fim_reacao < costas_viva._duracao_clip and costas_viva.vivo,
		"fase %d, tempo no clipe %.2f s" % [costas_viva._fase, costas_viva._posicao])
	quadros = 0
	while costas_viva._fase != Bot.Fase.NADA and quadros < 1800:
		await physics_frame
		quadros += 1
	_check("depois da janela, a queda volta ao repouso e o bot segue de pé e vivo",
		costas_viva._fase == Bot.Fase.NADA and costas_viva.vivo and not costas_viva._anim.is_playing())

	# 3) o tiro que mata: a queda toca o clipe até o fim e o bot fica deitado, sem se levantar e sem se mexer
	var morto := _bot(mundo, Vector3(-20.0, 0.0, 0.0), 0.0, false)
	var de_costas := _atirador(mundo, Vector3(-20.0, 0.0, 6.0))
	await _fisica(60)
	var poses_em_pe := _poses(morto._esqueleto)
	var pos_morte := morto.global_position
	morto.tomar_dano(200.0, false, de_costas, "Pistola")
	_check("tiro que mata: o clipe é o das costas, o bot já está morto e sem colisão, e a queda começa",
		morto._clip == "pelas_costas" and not morto.vivo and morto.estado == Bot.Estado.MORTO
		and morto._colisor.disabled and morto._fase == Bot.Fase.REAGINDO and morto._fim_reacao == morto._duracao_clip)
	quadros = 0
	while morto._fase == Bot.Fase.REAGINDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("a queda que mata termina no último quadro do clipe, deitada",
		morto._fase == Bot.Fase.MORTO and is_equal_approx(morto._posicao, morto._duracao_clip))
	_check("deitada, a pose é outra: o militar não ficou de pé", not _mesmas_poses(_poses(morto._esqueleto), poses_em_pe))
	await _fisica(240)
	_check("o morto continua caído, sem se levantar nem se mexer",
		morto._fase == Bot.Fase.MORTO and not morto.vivo and morto.global_position.distance_to(pos_morte) < 0.001)
	morto.tomar_dano(10.0, false, de_frente, "Pistola")
	_check("morto não toma mais tiro: a queda não muda", morto._fase == Bot.Fase.MORTO and is_equal_approx(morto.vida, 0.0))

	# 3b) um tiro que mata no meio da reação: a queda segue o mesmo clipe, do ponto em que está, até o fim
	var meio := _bot(mundo, Vector3(0.0, 0.0, 20.0), 0.0, false)
	var atirador_meio := _atirador(mundo, Vector3(0.0, 0.0, 26.0))
	await _fisica(60)
	meio.tomar_dano(10.0, false, atirador_meio, "Pistola")
	await _fisica(6)
	var clipe_meio := meio._clip
	meio.tomar_dano(200.0, false, atirador_meio, "Pistola")
	_check("morte no meio da reação: o mesmo clipe segue do ponto em que está, e a colisão desliga",
		meio._fase == Bot.Fase.REAGINDO and meio._letal and meio._clip == clipe_meio and clipe_meio == "pelas_costas"
		and meio._fim_reacao == meio._duracao_clip and meio._colisor.disabled and not meio.vivo)
	quadros = 0
	while meio._fase == Bot.Fase.REAGINDO and quadros < 900:
		await physics_frame
		quadros += 1
	_check("essa queda termina no fim do clipe, deitada",
		meio._fase == Bot.Fase.MORTO and is_equal_approx(meio._posicao, meio._duracao_clip))

	# 3c) um tiro que mata enquanto o bot volta ao repouso: a queda recomeça do ponto em que ele está, sem salto
	var volta := _bot(mundo, Vector3(0.0, 0.0, -20.0), 0.0, false)
	var atirador_volta := _atirador(mundo, Vector3(0.0, 0.0, -26.0))
	await _fisica(60)
	volta.tomar_dano(10.0, false, atirador_volta, "Pistola")
	quadros = 0
	while volta._fase != Bot.Fase.VOLTANDO and quadros < 900:
		await physics_frame
		quadros += 1
	await _fisica(6)
	var posicao_morte_volta := volta._posicao
	volta.tomar_dano(200.0, false, atirador_volta, "Pistola")
	_check("morte voltando ao repouso: a queda segue do ponto em que o bot está, sem salto",
		volta._fase == Bot.Fase.REAGINDO and volta._letal and is_equal_approx(volta._posicao, posicao_morte_volta)
		and volta._clip == "tiro_barriga", "antes %.3f, depois %.3f" % [posicao_morte_volta, volta._posicao])
	quadros = 0
	while volta._fase == Bot.Fase.REAGINDO and quadros < 1800:
		await physics_frame
		quadros += 1
	_check("e essa queda termina no fim do clipe, deitada",
		volta._fase == Bot.Fase.MORTO and is_equal_approx(volta._posicao, volta._duracao_clip))

	# 4) o reviver tira o bot do chão: vivo, de pé, com colisão, vida cheia e a pose do repouso
	morto.reviver(Vector3(-20.0, 0.0, 0.0), 0.0)
	_check("reviver tira o bot do chão: de pé, vivo, com colisão, vida cheia e pose do repouso",
		morto.vivo and morto._fase == Bot.Fase.NADA and not morto._letal and not morto._colisor.disabled
		and not morto._anim.is_playing() and _mesmas_poses(_poses(morto._esqueleto), poses_em_pe)
		and is_equal_approx(morto.vida, 100.0))
	await _fisica(30)
	_check("depois de reviver, o bot segue de pé, parado e vivo",
		morto.vivo and morto._fase == Bot.Fase.NADA and morto.estado == Bot.Estado.PARADO)

	print("")
	if _falhas == 0:
		print("TESTES DA REAÇÃO A TIRO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

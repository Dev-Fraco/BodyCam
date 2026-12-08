extends SceneTree
## Teste (headless) do corpo do bot fora da reação a tiro: anda com o clipe de andar, no ritmo da velocidade; mira em pé
## quando vê o inimigo; fica no repouso quando está parado; e troca de clipe só quando o movimento muda. Depois, a reação a
## tiro com os clipes de dano (cabeça e peito), a queda pelas costas e a morte no meio do dano; o corpo volta a andar quando a
## reação acaba.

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


func _atirador(mundo: Node3D, posicao: Vector3) -> Combatente:
	var atirador := Combatente.new()
	atirador.configurar("Atirador", 0)
	mundo.add_child(atirador)
	atirador.global_position = posicao
	return atirador


## As poses de todos os ossos do militar, para comparar o repouso com o corpo depois de cada clipe.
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


## Espera o bot terminar a reação que começou (ou o limite de quadros).
func _esperar_reacao(bot: Bot) -> void:
	var quadros := 0
	while bot._fase != Bot.Fase.NADA and quadros < 1800:
		await physics_frame
		quadros += 1


func _run() -> void:
	await process_frame
	var mundo := Node3D.new()
	root.add_child(mundo)
	_chao(mundo)

	var bot := Bot.new()
	bot.configurar("Alvo", 1)
	mundo.add_child(bot)
	bot.global_position = Vector3.ZERO
	# o inimigo fica à frente do bot (que olha para -Z); o bot não atira (reacao alta) para o teste não mexer no inimigo
	var frente := _atirador(mundo, Vector3(0.0, 0.0, -6.0))
	var costas := _atirador(mundo, Vector3(0.0, 0.0, 6.0))
	bot.reacao = 1000.0
	await _fisica(30)
	var repouso := _poses(bot._esqueleto)

	# 1) as bibliotecas e os clipes
	_check("o bot tem os clipes de corpo (andar, mirar, dano) e o da queda pelas costas",
		bot._anim.has_animation("corpo/andar") and bot._anim.has_animation("corpo/mirar_parado")
		and bot._anim.has_animation("corpo/dano_peito") and bot._anim.has_animation("corpo/dano_cabeca")
		and bot._anim.has_animation("morte/pelas_costas"))
	_check("andar e mirar em pé repetem em loop; o dano toca uma vez",
		bot._anim.get_animation("corpo/andar").loop_mode == Animation.LOOP_LINEAR
		and bot._anim.get_animation("corpo/mirar_parado").loop_mode == Animation.LOOP_LINEAR
		and bot._anim.get_animation("corpo/dano_peito").loop_mode == Animation.LOOP_NONE)

	# 2) parado: nenhum clipe de corpo toca e o militar fica na pose de pé
	_check("parado, nenhum clipe de corpo toca e a pose é a de pé",
		bot._clipe_corpo == "" and not bot._anim.is_playing() and _mesmas_poses(_poses(bot._esqueleto), repouso))

	# 3) andando: o clipe de andar, com a reprodução no ritmo da velocidade; trocar a velocidade não reinicia o clipe
	bot.velocity = Vector3(3.2, 0.0, 0.0)
	bot._animar_corpo(false)
	_check("andando a 3,2 m/s, toca o clipe de andar com a reprodução pela velocidade",
		bot._clipe_corpo == "corpo/andar" and bot._anim.current_animation == "corpo/andar"
		and is_equal_approx(bot._anim.speed_scale, 3.2 * Bot.REPRODUCAO_ANDAR),
		"reprodução %.3f" % bot._anim.speed_scale)
	bot._anim.seek(0.5, true)
	bot.velocity = Vector3(1.6, 0.0, 0.0)
	bot._animar_corpo(false)
	_check("mudando a velocidade, o clipe segue do mesmo ponto e só muda a reprodução",
		bot._anim.current_animation == "corpo/andar" and is_equal_approx(bot._anim.current_animation_position, 0.5)
		and is_equal_approx(bot._anim.speed_scale, 1.6 * Bot.REPRODUCAO_ANDAR),
		"reprodução %.3f" % bot._anim.speed_scale)

	# 4) parado de novo: o clipe para e a pose volta ao repouso
	bot.velocity = Vector3.ZERO
	bot._animar_corpo(false)
	await _fisica(2)
	_check("parado de novo, o clipe para e a pose volta ao repouso",
		bot._clipe_corpo == "" and not bot._anim.is_playing() and _mesmas_poses(_poses(bot._esqueleto), repouso))

	# 5) mirando: com o inimigo à vista e o bot atacando, toca o clipe de mirar em pé, em loop
	bot.estado = Bot.Estado.ATAQUE
	await _fisica(3)
	_check("com o inimigo à vista, o bot mira: toca o clipe de mirar em pé, na velocidade normal",
		bot._clipe_corpo == "corpo/mirar_parado" and bot._anim.current_animation == "corpo/mirar_parado"
		and is_equal_approx(bot._anim.speed_scale, 1.0) and bot.alvo == frente)
	bot.estado = Bot.Estado.PARADO
	bot.alvo = null
	await _fisica(2)
	_check("sem o que mirar, o bot para de mirar e volta ao repouso",
		bot._clipe_corpo == "" and not bot._anim.is_playing())

	# 6) a reação à cabeça: o dano da cabeça, do corpo, até o fim; depois o bot está de pé de novo
	bot.tomar_dano(10.0, true, frente, "Pistola")
	_check("tiro na cabeça que não mata: toca o dano da cabeça, com o bot vivo",
		bot._clip == "dano_cabeca" and bot._anim.assigned_animation == "corpo/dano_cabeca" and bot.vivo)
	await _esperar_reacao(bot)
	_check("depois do dano da cabeça, o bot está de pé, na pose do repouso e vivo",
		bot._fase == Bot.Fase.NADA and bot.vivo and not bot._anim.is_playing()
		and _mesmas_poses(_poses(bot._esqueleto), repouso))

	# 7) a reação ao peito: o dano do peito toca o clipe inteiro
	bot.tomar_dano(10.0, false, frente, "Pistola")
	_check("tiro de frente que não mata: toca o dano do peito, o clipe inteiro",
		bot._clip == "dano_peito" and bot._anim.assigned_animation == "corpo/dano_peito"
		and is_equal_approx(bot._fim_reacao, bot._duracao_clip))
	await _esperar_reacao(bot)

	# 8) a reação pelas costas: a queda para a frente, da biblioteca da morte
	bot.tomar_dano(10.0, false, costas, "Pistola")
	_check("tiro pelas costas que não mata: a queda para a frente, da biblioteca da morte",
		bot._clip == "pelas_costas" and bot._anim.assigned_animation == "morte/pelas_costas")
	await _esperar_reacao(bot)
	_check("depois da queda pelas costas, o bot volta a estar de pé e vivo", bot._fase == Bot.Fase.NADA and bot.vivo)

	# 9) o corpo volta a andar quando a reação acaba
	bot.velocity = Vector3(3.2, 0.0, 0.0)
	bot._animar_corpo(false)
	_check("depois da reação, o corpo volta a andar", bot._anim.current_animation == "corpo/andar")
	bot.velocity = Vector3.ZERO
	bot._animar_corpo(false)

	# 10) um tiro que mata no meio do dano: a queda troca para o clipe da morte, do ponto em que o bot está
	bot.tomar_dano(10.0, false, frente, "Pistola")
	await _fisica(6)
	var no_meio := bot._posicao
	bot.tomar_dano(200.0, false, costas, "Pistola")
	_check("tiro que mata no meio do dano: a queda é a da morte, do ponto em que o bot está, e a colisão desliga",
		bot._clip == "pelas_costas" and bot._anim.assigned_animation == "morte/pelas_costas" and bot._letal
		and not bot.vivo and bot._colisor.disabled and is_equal_approx(bot._anim.current_animation_position, no_meio),
		"no clipe %.3f s" % no_meio)
	await _esperar_reacao(bot)
	_check("essa queda termina deitada, no fim do clipe da morte",
		bot._fase == Bot.Fase.MORTO and is_equal_approx(bot._posicao, bot._duracao_clip))

	print("")
	if _falhas == 0:
		print("TESTES DO CORPO DO BOT PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

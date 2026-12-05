extends SceneTree
## Teste (headless) da mira: a mira livre (a arma se mexe antes da câmera), a mira no peito com laser tático, a cruz
## deslocada no HUD, o filtro da lente (aberração e vinheta) e o ambiente com contraste alto.

var _falhas := 0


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


func _acha(no: Node, tipo) -> Node:
	for filho in no.get_children():
		if is_instance_of(filho, tipo):
			return filho
	return null


func _testa_mira_livre(j: Jogador) -> void:
	var s := Jogador.SENSIBILIDADE
	var zona: Vector2 = Jogador.ZONA_MIRA_LIVRE
	j.mira_livre = Vector2.ZERO
	j.rotation.y = 0.0
	j.olhos.rotation.x = 0.0

	# dentro da zona, o giro só mexe na mira: a câmera fica parada
	j.girar(-13.0, 0.0)
	_check("um giro pequeno só mexe na mira livre, a câmera fica parada",
		is_zero_approx(j.rotation.y) and is_equal_approx(j.mira_livre.x, 13.0 * s), "%f" % j.mira_livre.x)

	# passou da zona, o excesso gira a câmera e a mira fica na borda
	j.girar(-400.0, 0.0)
	_check("um giro grande enche a zona e o excesso gira a câmera",
		is_equal_approx(j.mira_livre.x, zona.x) and absf(j.rotation.y) > 0.3,
		"mira %f, câmera %f" % [j.mira_livre.x, j.rotation.y])

	# o que se mexe na mira mais o que se mexe na câmera é sempre o giro pedido
	var erro := 0.0
	var sequencia := [[7.0, 3.0], [-120.0, 45.0], [400.0, -90.0], [-2.0, 1.0], [55.0, 0.0]]
	for par in sequencia:
		var rot0: float = j.rotation.y
		var mira0: float = j.mira_livre.x
		j.girar(par[0], par[1])
		var girou: float = (j.rotation.y - rot0) + (j.mira_livre.x - mira0)
		erro = maxf(erro, absf(girou - (-float(par[0]) * s)))
	_check("mira livre mais câmera soma exatamente o giro pedido", erro < 0.000001, "erro " + str(erro))

	j.girar(-30.0, -40.0)
	_check("a mira livre nunca passa da zona",
		absf(j.mira_livre.x) <= zona.x + 0.000001 and absf(j.mira_livre.y) <= zona.y + 0.000001,
		str(j.mira_livre))

	j.girar(0.0, -5000.0)
	_check("olhar para cima continua limitado pelo ângulo máximo",
		j.olhos.rotation.x <= Jogador.LIMITE_OLHAR + 0.0001 and j.olhos.rotation.x > 1.0,
		"%f" % j.olhos.rotation.x)

	# sem entrada, a mira volta ao centro
	j.mira_livre = Vector2(0.06, -0.04)
	j._atualizar_visual(0.1)
	_check("a mira livre volta um pouco ao centro a cada quadro",
		j.mira_livre.is_equal_approx(Vector2(0.03, -0.02)), str(j.mira_livre))
	for i in 120:
		j._atualizar_visual(1.0 / 60.0)
	_check("depois de dois segundos parada, a mira livre está no centro", j.mira_livre.length() < 0.0005, str(j.mira_livre))

	# a direção do tiro é a da cruz: desviada pelo ângulo da mira livre, para o lado certo
	j.mira_livre = Vector2(0.1, 0.0)
	await _quadro(2)
	var direcao := j.direcao_de_mira()
	var frente := -j.camera.global_transform.basis.z
	_check("a direção do tiro se desvia pelo ângulo da mira livre",
		absf(direcao.angle_to(frente) - 0.1) < 0.002, "%f" % direcao.angle_to(frente))
	var local := j.camera.global_transform.basis.inverse() * direcao
	_check("mirar para a esquerda aponta o tiro para a esquerda", local.x < 0.0, str(local))

	var tela := j.mira_na_tela()
	var esperado_x := -tan(0.1) / tan(deg_to_rad(j.camera.fov) * 0.5)
	_check("a cruz vai para a esquerda da tela junto com a mira livre",
		tela.x < 0.0 and absf(tela.x - esperado_x) < 0.0001, "%f contra %f" % [tela.x, esperado_x])
	j.mira_livre = Vector2(0.0, 0.05)
	_check("a cruz sobe na tela quando a mira livre sobe", j.mira_na_tela().y < 0.0, str(j.mira_na_tela()))
	j.mira_livre = Vector2.ZERO


func _testa_laser(j: Jogador) -> void:
	var parede := StaticBody3D.new()
	parede.collision_layer = Balistica.CAMADA_MUNDO
	parede.position = Vector3(0.0, 1.5, -6.0)
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(4.0, 4.0, 0.4)
	colisor.shape = forma
	parede.add_child(colisor)
	root.add_child(parede)
	await _fisica(2)

	j.global_position = Vector3.ZERO
	j.mira_livre = Vector2.ZERO
	j.rotation.y = 0.0
	j.olhos.rotation.x = 0.0
	j.mirando = true
	j.vivo = true
	await _fisica(3)
	j._atualizar_laser()
	_check("com a mira no peito, o laser aparece", j._laser.visible)
	var ponto := j._laser.global_position
	# face da parede a 5,8 m; a marca fica apoiada nela, com metade do raio para fora
	_check("o laser marca a face da parede, de frente para a câmera",
		absf(ponto.x) < 0.02 and absf(ponto.z - (-5.8 + 0.005 * j._laser.scale.x)) < 0.005, str(ponto))
	_check("o laser cresce com a distância, para ficar do mesmo tamanho na tela",
		j._laser.scale.x > 4.0 and j._laser.scale.x < 6.0, str(j._laser.scale))

	j.mira_livre = Vector2(0.1, 0.0)
	await _fisica(2)
	j._atualizar_laser()
	var x_mira := j._laser.global_position.x
	_check("com a mira livre para a esquerda, o laser cai à esquerda da parede",
		x_mira < -0.3 and x_mira > -0.9, "%f" % x_mira)
	j.mira_livre = Vector2.ZERO

	j.mirando = false
	j._atualizar_laser()
	_check("sem mirar, o laser some", not j._laser.visible)
	j.mirando = true
	j.vivo = false
	j._atualizar_laser()
	_check("morto, o laser some", not j._laser.visible)
	j.vivo = true
	j.mirando = false

	parede.queue_free()
	await _fisica(2)


func _testa_hud() -> void:
	var bc := BodycamVisual.new()
	root.add_child(bc)
	await _quadro(2)
	var dados := {
		"vida": 100.0, "colete": 0.0, "arma": "Glock", "municao": 17, "reserva": 51,
		"recarregando": false, "dinheiro": 200, "rodada": 1, "fase": 1, "tempo": 60.0,
		"placar": [0, 0], "vivo": true, "abertura": 0.0, "mira_tela": Vector2(-0.3, 0.1),
	}
	bc.atualizar(dados)
	_check("a cruz do HUD recebe o deslocamento da mira livre",
		bc._mira.deslocamento.is_equal_approx(Vector2(-0.3, 0.1)), str(bc._mira.deslocamento))
	dados.erase("mira_tela")
	bc.atualizar(dados)
	_check("sem deslocamento, a cruz fica no centro", bc._mira.deslocamento == Vector2.ZERO)
	bc.queue_free()
	await _quadro(1)


func _testa_lente() -> void:
	var fonte := FileAccess.get_file_as_string("res://shaders/bodycam.gdshader")
	_check("a aberração cromática vem com o padrão novo",
		fonte.contains("uniform float aberracao : hint_range(0.0, 0.02) = 0.0055;"))
	_check("a vinheta vem mais forte (0,75)", fonte.contains("uniform float vinheta : hint_range(0.0, 1.0) = 0.75;"))
	_check("o halo da borda existe e vem fraco", fonte.contains("uniform float halo : hint_range(0.0, 0.2) = 0.05;"))
	_check("a aberração cresce para a borda da lente",
		fonte.contains("float borda = smoothstep(0.05, 0.45, r2);") and fonte.contains("0.1 + 3.0 * borda"))


func _testa_cena() -> void:
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _fisica(8)
	p.jogador.set_physics_process(false)
	for b in p.bots:
		b.liberar(false)

	var amb: WorldEnvironment = _acha(p, WorldEnvironment)
	var sol: DirectionalLight3D = _acha(p, DirectionalLight3D)
	var env := amb.environment
	_check("o tonemap é ACES (contraste alto, luz que estoura na janela)",
		env.tonemap_mode == Environment.TONE_MAPPER_ACES, str(env.tonemap_mode))
	_check("a luz do céu é fraca, então o interior fica escuro",
		env.ambient_light_energy <= 0.5, str(env.ambient_light_energy))
	_check("o contraste sobe e a exposição baixa, para o céu não estourar",
		env.adjustment_enabled and env.adjustment_contrast >= 1.1 and env.tonemap_exposure <= 0.9,
		"contraste %.2f, exposição %.2f" % [env.adjustment_contrast, env.tonemap_exposure])
	_check("o sol é forte e projeta sombras", sol.light_energy >= 2.0 and sol.shadow_enabled,
		"energia %.2f" % sol.light_energy)

	p.jogador.mira_livre = Vector2(0.05, 0.0)
	await _quadro(2)
	_check("a cena manda a cruz deslocada para o HUD",
		p.bodycam._mira.deslocamento.is_equal_approx(p.jogador.mira_na_tela()),
		"%s contra %s" % [str(p.bodycam._mira.deslocamento), str(p.jogador.mira_na_tela())])
	p.jogador.mira_livre = Vector2.ZERO

	_check("a mira no peito fica deslocada para o lado, não colada no olho",
		Jogador.POSICAO_MIRA.x > 0.05 and Jogador.POSICAO_MIRA.y < -0.1, str(Jogador.POSICAO_MIRA))
	_check("o zoom da mira é leve (FOV 62, não a luneta de 48)", Jogador.FOV_MIRA > 55.0 and Jogador.FOV_MIRA < 70.0,
		"%.1f" % Jogador.FOV_MIRA)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# as ações (agachar, mirar...) são registradas pelo jogo; sem elas o jogador isolado reclama a cada quadro
	Controles.registrar()
	var j := Jogador.new()
	j.configurar("Teste", 0)
	root.add_child(j)
	j.set_physics_process(false)
	await _fisica(3)

	await _testa_mira_livre(j)
	await _testa_laser(j)
	j.queue_free()
	await _fisica(2)

	await _testa_hud()
	_testa_lente()
	await _testa_cena()

	print("")
	if _falhas == 0:
		print("TESTES DA MIRA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

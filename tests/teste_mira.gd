extends SceneTree
## Teste (headless) da mira: o giro da câmera (direto, sem zona e sem volta ao centro), a mira no peito com laser
## tático, o filtro da lente (aberração e vinheta) e o ambiente com contraste alto.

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


## O giro é direto: o olhar vira o tanto que o movimento pediu, e fica onde parou.
func _testa_giro(j: Jogador) -> void:
	var s := Jogador.SENSIBILIDADE
	j.rotation.y = 0.0
	j.olhos.rotation.x = 0.0

	j.girar(-13.0, 0.0)
	await _quadro(2)
	_check("um giro vira a câmera na hora, pelo tamanho do movimento",
		is_equal_approx(j.rotation.y, 13.0 * s), "%f" % j.rotation.y)

	# a cruz e a bala vão para onde a câmera aponta, sem desvio
	var direcao := j.direcao_de_mira()
	var frente := (-j.camera.global_transform.basis.z).normalized()
	_check("o tiro vai para onde a câmera aponta, sem desvio", direcao.is_equal_approx(frente),
		str(direcao) + " contra " + str(frente))

	# sem entrada, o olhar não volta ao centro
	for i in 120:
		j._atualizar_visual(1.0 / 60.0)
	_check("depois de dois segundos parada, o olhar continua onde parou",
		is_equal_approx(j.rotation.y, 13.0 * s), "%f" % j.rotation.y)

	# uma sequência de giros soma exatamente o giro pedido
	var erro := 0.0
	var sequencia := [[7.0, 3.0], [-120.0, 45.0], [400.0, -90.0], [-2.0, 1.0], [55.0, 0.0]]
	for par in sequencia:
		var rot0: float = j.rotation.y
		j.girar(par[0], par[1])
		erro = maxf(erro, absf((j.rotation.y - rot0) - (-float(par[0]) * s)))
	_check("uma sequência de giros soma exatamente o giro pedido", erro < 0.000001, "erro " + str(erro))

	j.girar(0.0, -5000.0)
	_check("olhar para cima continua limitado pelo ângulo máximo",
		j.olhos.rotation.x <= Jogador.LIMITE_OLHAR + 0.0001 and j.olhos.rotation.x > 1.0,
		"%f" % j.olhos.rotation.x)
	j.rotation.y = 0.0
	j.olhos.rotation.x = 0.0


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

	# girado para a esquerda, o olhar e o laser vão para a esquerda da parede
	j.rotation.y = 0.1
	await _fisica(2)
	j._atualizar_laser()
	var x_mira := j._laser.global_position.x
	_check("com o olhar virado para a esquerda, o laser cai à esquerda da parede",
		x_mira < -0.3 and x_mira > -0.9, "%f" % x_mira)
	j.rotation.y = 0.0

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

	await _testa_giro(j)
	await _testa_laser(j)
	j.queue_free()
	await _fisica(2)

	_testa_lente()
	await _testa_cena()

	print("")
	if _falhas == 0:
		print("TESTES DA MIRA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

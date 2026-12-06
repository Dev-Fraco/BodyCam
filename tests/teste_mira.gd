extends SceneTree
## Teste (headless) da mira: o giro da câmera (direto, sem zona e sem volta ao centro), o laser como mira (sai do cano e
## cai no centro da tela, com feixe), o coice da arma (a câmera não se mexe), o filtro da lente e o ambiente.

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

	# o laser e a bala vão para onde o olhar aponta (a mira real, o centro da tela), sem desvio
	var direcao := j.direcao_de_mira()
	var frente := (-j.olhos.global_transform.basis.z).normalized()
	_check("o tiro vai para onde o olhar aponta, sem desvio", direcao.is_equal_approx(frente),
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
	j._atualizar_visual(1.0 / 60.0)
	j._atualizar_laser()
	_check("o laser aparece com a arma na mão", j._laser.visible and j._feixe.visible)
	var ponto := j._laser.global_position
	# o olhar cai no centro da tela: a marca fica no meio da face da parede (a 5,8 m), na altura dos olhos; a marca
	# fica apoiada na face, com metade do raio para fora
	var centro := Vector3(0.0, 1.65, -5.8)
	_check("o laser cai no centro da tela (meio da face da parede, na altura dos olhos)",
		absf(ponto.x) < 0.01 and absf(ponto.y - 1.65) < 0.01 and absf(ponto.z - (-5.8 + 0.005 * j._laser.scale.x)) < 0.005,
		str(ponto))
	_check("o laser cresce com a distância, para ficar do mesmo tamanho na tela",
		j._laser.scale.x > 4.0 and j._laser.scale.x < 6.0, str(j._laser.scale))
	var boca := j.ponta_da_arma()
	var ao_centro := j.direcao_da_arma().angle_to((centro - boca).normalized())
	_check("o eixo do cano aponta para o centro da tela", ao_centro < 0.001, "%f rad" % ao_centro)
	_check("o feixe vai da boca do cano até a marca",
		j._feixe.global_position.distance_to((boca + centro) * 0.5) < 0.05, str(j._feixe.global_position))
	var eixo_feixe: Vector3 = j._feixe.global_transform.basis.y
	_check("o feixe aponta da boca para o centro da tela, com o comprimento da distância",
		eixo_feixe.normalized().angle_to((centro - boca).normalized()) < 0.01
		and absf(eixo_feixe.length() - boca.distance_to(centro)) < 0.05, str(eixo_feixe))

	# girado para a esquerda, o olhar e o laser vão para a esquerda da parede
	j.rotation.y = 0.1
	await _fisica(2)
	j._atualizar_visual(1.0 / 60.0)
	j._atualizar_laser()
	var x_mira := j._laser.global_position.x
	_check("com o olhar virado para a esquerda, o laser cai à esquerda da parede",
		x_mira < -0.3 and x_mira > -0.9, "%f" % x_mira)
	j.rotation.y = 0.0

	# sem mirar, o laser continua ligado: ele é a mira da arma (não há cruz na tela)
	j.mirando = false
	j._atualizar_visual(1.0 / 60.0)
	j._atualizar_laser()
	_check("sem mirar, o laser continua ligado (é a mira)", j._laser.visible and j._feixe.visible)
	j.vivo = false
	j._atualizar_laser()
	_check("morto, o laser e o feixe somem", not j._laser.visible and not j._feixe.visible)
	j.vivo = true
	j.mirando = false

	parede.queue_free()
	await _fisica(2)


## O coice é visual: o cano sobe na tela a cada tiro, a câmera não se mexe, a bala segue o eixo real, e a arma volta a
## apontar para o centro da tela.
func _testa_coice(j: Jogador) -> void:
	j.global_position = Vector3.ZERO
	j.rotation.y = 0.0
	j.olhos.rotation.x = 0.0
	j.mirando = false
	j.vivo = true
	j._tempo = 10.0
	# a pose se acomoda antes: a mira real vem da transição do teste anterior (ADS) e leva uns 0,2 s para parar
	for i in 60:
		j._atualizar_visual(1.0 / 60.0)
	var olhar_antes: float = j.olhos.rotation.x
	var giro_antes: float = j.rotation.y
	var visual_antes := (j._arma_visual.global_transform.basis * Vector3.FORWARD).normalized()
	var eixo_antes := j.direcao_da_arma()
	j.disparar()
	_check("o tiro não mexe na câmera",
		is_equal_approx(j.olhos.rotation.x, olhar_antes) and is_equal_approx(j.rotation.y, giro_antes))
	j._atualizar_visual(0.04)
	var visual_depois := (j._arma_visual.global_transform.basis * Vector3.FORWARD).normalized()
	var subiu := visual_antes.angle_to(visual_depois)
	# o tiro único sobe uns 3° (0,052 rad) e nunca passa de 5°: um coice natural, não uma cambalhota
	_check("o tiro faz o cano subir na tela, uns 3° e não mais de 5° (o coice é visual)",
		subiu > 0.04 and subiu < PI / 36.0, "%f rad" % subiu)
	_check("o coice não desvia o eixo real da bala", j.direcao_da_arma().angle_to(eixo_antes) < 1e-6,
		"%f rad" % j.direcao_da_arma().angle_to(eixo_antes))
	j._atualizar_visual(0.5)
	var ao_centro := (j._arma_visual.global_transform.basis * Vector3.FORWARD).normalized().angle_to(
		-j.camera.global_transform.basis.z)
	_check("depois do coice a arma visual volta a apontar para o centro da tela", ao_centro < 0.005, "%f rad" % ao_centro)


func _testa_lente() -> void:
	var fonte := FileAccess.get_file_as_string("res://shaders/bodycam.gdshader")
	_check("a aberração cromática vem com o padrão novo",
		fonte.contains("uniform float aberracao : hint_range(0.0, 0.02) = 0.0055;"))
	_check("a vinheta vem mais forte (0,75)", fonte.contains("uniform float vinheta : hint_range(0.0, 1.0) = 0.75;"))
	_check("as quatro bordas escurecem: 0,3 parado (o GDScript manda), numa faixa de 0,16 da altura",
		fonte.contains("uniform float bordas : hint_range(0.0, 1.0) = 0.3;")
		and fonte.contains("uniform float faixa_bordas : hint_range(0.0, 0.4) = 0.16;")
		and fonte.contains("smoothstep(0.0, larg_x, dist_x) * smoothstep(0.0, larg_y, dist_y)"))
	_check("o halo da borda existe e vem fraco", fonte.contains("uniform float halo : hint_range(0.0, 0.2) = 0.05;"))
	_check("a aberração cresce para a borda da lente (a curvatura ao quadrado)",
		fonte.contains("float borda = r2 * r2;") and fonte.contains("0.1 + 3.0 * borda"))


func _testa_cena() -> void:
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _fisica(8)
	p.jogador.set_physics_process(false)
	for b in p.bots:
		b.liberar(false)

	var amb: WorldEnvironment = _acha(p, WorldEnvironment)
	var env := amb.environment
	_check("o tonemap é ACES (contraste alto, luz que estoura na janela)",
		env.tonemap_mode == Environment.TONE_MAPPER_ACES, str(env.tonemap_mode))
	_check("a luz do ambiente mostra o piso fora dos focos (entre 0,6 e 1,2)",
		env.ambient_light_energy >= 0.6 and env.ambient_light_energy <= 1.2, str(env.ambient_light_energy))
	_check("o contraste sobe e a exposição não passa de 1, para as luzes não estourarem",
		env.adjustment_enabled and env.adjustment_contrast >= 1.1 and env.tonemap_exposure <= 1.0,
		"contraste %.2f, exposição %.2f" % [env.adjustment_contrast, env.tonemap_exposure])
	# a garagem é fechada: nada de sol, e a luz vem dos 112 focos da grade de lâmpadas (sem sombra, sem luz omni)
	var sois: int = p.find_children("*", "DirectionalLight3D", true, false).size()
	# só as luzes do mapa: o clarão do cano é do jogador, e fica fora da conta
	var focos: int = p.mapa.find_children("*", "SpotLight3D", true, false).size()
	var omnis: int = p.mapa.find_children("*", "OmniLight3D", true, false).size()
	_check("a garagem não tem sol, tem os 112 focos da grade de lâmpadas e nenhuma luz omni",
		sois == 0 and focos == 112 and omnis == 0, "sol %d, focos %d, omni %d" % [sois, focos, omnis])

	_check("a mira no peito fica deslocada para o lado, não colada no olho",
		Jogador.POSICAO_MIRA.x > 0.05 and Jogador.POSICAO_MIRA.y < -0.1, str(Jogador.POSICAO_MIRA))
	_check("o zoom da mira é leve (FOV 77, não a luneta de 48)", Jogador.FOV_MIRA > 70.0 and Jogador.FOV_MIRA < 85.0,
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
	await _testa_coice(j)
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

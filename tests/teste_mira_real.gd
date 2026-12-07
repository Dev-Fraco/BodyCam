extends SceneTree
## Teste (headless) da mira real: a bala sai do eixo real da arma (o olhar e a posição real do braço), e o laser sai do
## mesmo cano e leva o coice por cima. O que é só visual (o balanço da passada, o tremor e a respiração da câmera, a pose
## da recarga da pistola) não entra na bala nem no laser, e o coice fica de fora da bala. O jogador é de verdade: pousa
## num piso. Depois a física dele fica desligada, para ele não sair do lugar, e a pose visual avança à mão, com a
## velocidade que o teste escolhe. Cada par de tiros comparado usa a mesma semente, então a dispersão também é a mesma: se
## a bala muda, é porque o visual entrou na conta.

var _falhas := 0
## Os corpos do mundo de teste (piso e parede): são liberados antes de fechar, para o motor não reclamar de recursos em uso.
var _corpos: Array = []


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


## Um piso (o chão do jogador) e uma parede a 20 m (onde o laser cai).
func _mundo() -> void:
	_caixa(Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0))
	_caixa(Vector3(0.0, 1.5, -20.0), Vector3(12.0, 4.0, 0.4))


func _caixa(centro: Vector3, tamanho: Vector3) -> void:
	var corpo := StaticBody3D.new()
	corpo.collision_layer = Balistica.CAMADA_MUNDO
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	corpo.add_child(forma)
	corpo.position = centro
	_corpos.append(corpo)
	root.add_child(corpo)


## Um jogador de verdade, pousado no piso. A física dele roda até pousar, e depois fica desligada.
func _novo_jogador(nome: String) -> Jogador:
	var j := Jogador.new()
	j.configurar(nome, 0)
	root.add_child(j)
	j.global_position = Vector3(0.0, 0.3, 0.0)
	await _fisica(30)
	j.set_physics_process(false)
	_check(nome + ": pousa no piso", j.is_on_floor())
	return j


## A pose visual avança o tempo pedido, como se ele andasse (ou corresse) nessa velocidade. Ele não sai do lugar: a
## velocidade serve só à pose, e no fim volta a zero.
func _andar(j: Jogador, velocidade: float, segundos: float) -> void:
	j.velocity = Vector3(velocidade, 0.0, 0.0)
	for i in int(round(segundos * 60.0)):
		j._atualizar_visual(1.0 / 60.0)
	j.velocity = Vector3.ZERO


## Para onde o modelo da arma aponta na tela (com o balanço e o coice): é a parte que tem de se mexer.
func _direcao_visual(j: Jogador) -> Vector3:
	return (j._arma_visual.global_transform.basis * Vector3.FORWARD).normalized()


## Um tiro com a semente dada. Devolve a bala que ele lançou (a última da lista de voos). Se o tiro não saiu, devolve uma
## bala vazia, e o teste falha.
func _tiro(j: Jogador, semente: int, avanco: float = 1.0) -> Projetil:
	var g := Projeteis.da_cena(j)
	var antes := g.total_lancados
	j._tempo += avanco
	seed(semente)
	j.disparar()
	if g.total_lancados == antes:
		_check("o tiro lança uma bala", false)
		return Projetil.new(Vector3.ZERO, Vector3.FORWARD, 0.0)
	return g._voos.back()


## O balanço da passada não muda a bala: a boca real, o eixo e a bala de um tiro são os mesmos, parado ou correndo.
func _testa_balanco(arma_id: StringName) -> void:
	var nome := String(arma_id)
	var j := await _novo_jogador("Balanco " + nome)
	j.arma = Arma.new(arma_id)
	j._atualizar_modelo()
	j.arma.parar()
	_andar(j, 0.0, 0.6)
	var boca_0 := j.ponta_da_arma()
	var eixo_0 := j.direcao_da_arma()
	var visual_0 := j._luz_cano.global_position
	var parada := _tiro(j, 1234)

	_andar(j, 5.8, 0.35)
	var visual_1 := j._luz_cano.global_position
	j.arma.parar()
	var andando := _tiro(j, 1234)
	_check(nome + ": correndo, o balanço mexe a arma na tela", visual_1.distance_to(visual_0) > 0.001,
		"%.4f m" % visual_1.distance_to(visual_0))
	_check(nome + ": correndo, a boca real não sai do lugar", j.ponta_da_arma().distance_to(boca_0) < 1e-6)
	_check(nome + ": correndo, o eixo real não muda", j.direcao_da_arma().angle_to(eixo_0) < 1e-6)
	_check(nome + ": o balanço não muda a origem da bala", andando.origem.distance_to(parada.origem) < 1e-9,
		"%.9f m" % andando.origem.distance_to(parada.origem))
	_check(nome + ": o balanço não muda a velocidade da bala (direção e tamanho)",
		andando.velocidade.distance_to(parada.velocidade) < 1e-9,
		"%.9f m/s" % andando.velocidade.distance_to(parada.velocidade))
	j.queue_free()
	await _fisica(2)


## O laser é a mira: segue o coice (a marca sobe com o cano), mas não o balanço, o tremor nem a pose da recarga da pistola.
func _testa_laser() -> void:
	var j := await _novo_jogador("Laser")
	j.arma.parar()
	_andar(j, 0.0, 0.6)
	j._atualizar_laser()
	var marca := j._laser.global_position
	var feixe := j._feixe.global_transform
	var visual_0 := _direcao_visual(j)
	_check("o laser aparece na parede, com a arma parada", j._laser.visible and j._feixe.visible)

	_andar(j, 5.8, 0.35)
	j._atualizar_laser()
	_check("correndo, a arma balança e o laser fica onde estava",
		j._laser.global_position.distance_to(marca) < 1e-6 and j._feixe.global_transform.is_equal_approx(feixe))

	j.arma.parar()
	_tiro(j, 5)
	_andar(j, 0.0, 0.03)
	var subiu := visual_0.angle_to(_direcao_visual(j))
	j._atualizar_laser()
	_check("no meio do coice, o cano sobe na tela (uns 3°)", subiu > 0.02, "%.3f rad" % subiu)
	var sobe := j._laser.global_position.y - marca.y
	_check("no meio do coice, o laser sobe com o cano", j._laser.visible and sobe > 0.05, "%.3f m" % sobe)
	_check("no meio do coice, o feixe sai do cano girado e não fica onde estava",
		not j._feixe.global_transform.is_equal_approx(feixe))
	# o coice acaba em 0,16 s: depois dele, o laser volta a ficar onde estava (as checagens abaixo partem dessa marca)
	_andar(j, 0.0, 0.25)
	j._atualizar_laser()
	_check("depois do coice, o laser volta à marca da arma parada",
		j._laser.global_position.distance_to(marca) < 1e-6 and j._feixe.global_transform.is_equal_approx(feixe))

	j._tremor = 1.0
	_andar(j, 0.0, 0.1)
	j._atualizar_laser()
	_check("com o tremor da câmera, o laser fica onde estava",
		j._laser.global_position.distance_to(marca) < 1e-6 and j._feixe.global_transform.is_equal_approx(feixe))

	# a pistola troca o pente na recarga, com a animação do próprio modelo: isso é visual, e tem de ficar fora do laser.
	# A recarga é a de munição contada (a munição infinita do jogador não recarrega): o pente está com um tiro a menos
	j.arma.infinita = false
	j.arma.municao = j.arma.pente - 1
	j.arma.iniciar_recarga(j._tempo)
	j._tempo += 1.1
	_andar(j, 0.0, 0.02)
	var pose := j._animacao_arma.current_animation_position
	j._atualizar_laser()
	_check("na recarga da pistola, o clipe do modelo sai da pose de repouso",
		absf(pose - float(Jogador.MODELOS_ARMA[&"pistola"]["segurar"])) > 0.5, "%.2f s" % pose)
	_check("na recarga da pistola, o laser fica onde estava",
		j._laser.global_position.distance_to(marca) < 1e-6 and j._feixe.global_transform.is_equal_approx(feixe))
	j.queue_free()
	await _fisica(2)


## O coice é visual: o cano sobe na tela, e a bala que sai no meio do coice tem a mesma origem e o mesmo eixo.
func _testa_coice() -> void:
	var j := await _novo_jogador("Coice")
	j.arma.parar()
	_andar(j, 0.0, 0.6)
	var eixo_0 := j.direcao_da_arma()
	var visual_0 := _direcao_visual(j)
	var primeira := _tiro(j, 99)
	_andar(j, 0.0, 0.03)
	var subiu := visual_0.angle_to(_direcao_visual(j))
	_check("o tiro faz o cano subir na tela (o coice é visual, uns 3°)", subiu > 0.02, "%.3f rad" % subiu)
	j.arma.parar()
	var no_coice := _tiro(j, 99)
	_check("um tiro no meio do coice sai da mesma boca", no_coice.origem.distance_to(primeira.origem) < 1e-9,
		"%.9f m" % no_coice.origem.distance_to(primeira.origem))
	_check("um tiro no meio do coice segue o mesmo eixo", no_coice.velocidade.distance_to(primeira.velocidade) < 1e-9,
		"%.9f m/s" % no_coice.velocidade.distance_to(primeira.velocidade))
	_check("depois do coice, o eixo real continua o mesmo", j.direcao_da_arma().angle_to(eixo_0) < 1e-6)
	j.queue_free()
	await _fisica(2)


## A rajada do SCAR-H: as balas saem todas da mesma boca e no mesmo eixo real, mesmo com o cano visual subindo a cada tiro.
func _testa_rajada() -> void:
	var j := await _novo_jogador("Rajada")
	j.arma = Arma.new(&"scar")
	j._atualizar_modelo()
	# sem a dispersão de base: o desvio que sobrar é o da própria rajada (que cresce com os tiros seguidos)
	j.arma._precisao = 0.0
	j.arma.parar()
	_andar(j, 0.0, 0.6)
	var boca_0 := j.ponta_da_arma()
	var eixo_0 := j.direcao_da_arma()
	var pior_desvio := 0.0
	var pior_origem := 0.0
	var pior_visual := 0.0
	for i in 5:
		var bala := _tiro(j, 7, 0.092)
		pior_desvio = maxf(pior_desvio, bala.velocidade.normalized().angle_to(eixo_0))
		pior_origem = maxf(pior_origem, bala.origem.distance_to(boca_0))
		_andar(j, 0.0, 0.03)
		pior_visual = maxf(pior_visual, _direcao_visual(j).angle_to(eixo_0))
		_andar(j, 0.0, 0.062)
	_check("na rajada do SCAR-H, nenhuma bala sai fora do eixo real", pior_desvio < 0.02, "%.4f rad" % pior_desvio)
	_check("na rajada do SCAR-H, todas as balas saem da mesma boca real", pior_origem < 1e-6, "%.9f m" % pior_origem)
	_check("na rajada do SCAR-H, o cano visual sobe na tela (o coice continua visual)", pior_visual > 0.01,
		"%.3f rad" % pior_visual)
	j.queue_free()
	await _fisica(2)


## O tremor e a respiração da câmera não mexem na mira real: o olhar e o eixo da arma ficam, e a câmera treme.
func _testa_tremor() -> void:
	var j := await _novo_jogador("Tremor")
	j.arma.parar()
	# o olhar vai para o lado e para baixo, para a mira não estar no zero
	j.girar(-40.0, 60.0)
	_andar(j, 0.0, 0.3)
	var olhar_0 := j.direcao_de_mira()
	var eixo_0 := j.direcao_da_arma()
	var camera_0 := j.camera.rotation
	j._tremor = 1.0
	_andar(j, 0.0, 0.1)
	_check("o tremor mexe a câmera", (j.camera.rotation - camera_0).length() > 0.002,
		"%.4f" % (j.camera.rotation - camera_0).length())
	_check("o tremor não muda o olhar da mira real", j.direcao_de_mira().angle_to(olhar_0) < 1e-9)
	_check("a mira real é o olhar dos olhos, não a câmera tremida",
		j.direcao_de_mira().angle_to(-j.olhos.global_transform.basis.z) < 1e-9)
	_check("o tremor não muda o eixo real da arma", j.direcao_da_arma().angle_to(eixo_0) < 1e-6)
	j.queue_free()
	await _fisica(2)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	# as ações (agachar, mirar...) são registradas pelo jogo; sem elas o jogador reclama a cada quadro
	Controles.registrar()
	_mundo()
	await _fisica(3)
	await _testa_balanco(&"pistola")
	await _testa_balanco(&"scar")
	await _testa_laser()
	await _testa_coice()
	await _testa_rajada()
	await _testa_tremor()
	for corpo in _corpos:
		corpo.queue_free()
	await _fisica(2)

	print("")
	if _falhas == 0:
		print("TESTES DA MIRA REAL PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

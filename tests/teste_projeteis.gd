extends SceneTree
## Teste (headless) das balas: velocidades reais, a bala viaja no tempo (não acerta na hora), cai com a gravidade, cai
## onde o laser marca, some o rastro ao bater, cada tiro tem o seu clarão, e a janela de vidro quebra e deixa a bala passar.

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


func _parede(pai: Node, centro: Vector3, tamanho: Vector3) -> StaticBody3D:
	var p := StaticBody3D.new()
	p.position = centro
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	p.add_child(colisor)
	pai.add_child(p)
	return p


## Quantos rastros (faixas de bala) ainda estão no ar: são os MeshInstance3D do gerenciador.
func _rastros(g: Node) -> int:
	var n := 0
	for c in g.get_children():
		if c is MeshInstance3D:
			n += 1
	return n


func _run() -> void:
	await process_frame
	Controles.registrar()
	_testa_velocidades()
	await _testa_voo_no_tempo()
	await _testa_queda()
	await _testa_mira_e_clarao()
	await _testa_janela_de_vidro()

	print("")
	if _falhas == 0:
		print("TESTES DOS PROJETEIS PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


func _testa_velocidades() -> void:
	var glock := Arma.new(&"pistola")
	var ak := Arma.new(&"scar")
	_check("a 9 mm sai a 350 m/s", is_equal_approx(glock.velocidade, 350.0), str(glock.velocidade))
	_check("o 7,62 × 39 sai a 715 m/s", is_equal_approx(ak.velocidade, 715.0), str(ak.velocidade))


## Uma bala de 9 mm contra uma parede a 40 m: ela anda a cada quadro, leva uns 0,12 s para chegar e o rastro some
## quando ela bate na face da parede.
func _testa_voo_no_tempo() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	var atirador := Combatente.new()
	atirador.configurar("A", 0)
	mundo.add_child(atirador)
	_parede(mundo, Vector3(0.0, 1.2, -40.0), Vector3(6.0, 4.0, 0.4))
	await _quadros(3)

	var g := Projeteis.da_cena(atirador)
	var impactos: Array = []
	g.impacto.connect(func(ponto, normal, alvo): impactos.append(ponto))
	var cano := Vector3(0.0, 1.2, 0.0)
	var bala := Projeteis.lancar(atirador, cano, Vector3(0.0, 0.0, -1.0), Arma.new(&"pistola"))
	_check("o rastro da bala aparece na hora do tiro", _rastros(g) == 1, str(_rastros(g)))
	_check("a bala começa na boca do cano", bala.posicao.is_equal_approx(cano))

	await physics_frame
	var andou := bala.posicao.distance_to(cano)
	_check("no primeiro quadro a bala já andou (não acerta na hora)", andou > 2.0 and andou < 8.0, "%.2f m" % andou)

	var quadros := 1
	while impactos.is_empty() and quadros < 60:
		await physics_frame
		quadros += 1
	_check("a bala acerta a parede a 40 m", impactos.size() == 1, "quadros %d" % quadros)
	if impactos.size() == 1:
		var ponto: Vector3 = impactos[0]
		_check("a bala para na face da parede (z perto de -39,8)", absf(ponto.z - (-39.8)) < 0.05, str(ponto))
	_check("a bala leva uns 0,12 s para chegar a 40 m", bala.tempo_voo > 0.10 and bala.tempo_voo < 0.16,
		"%.3f s" % bala.tempo_voo)
	_check("ao bater, o rastro some", _rastros(g) == 0, str(_rastros(g)))
	mundo.queue_free()
	await _quadros(2)


## Balística direta (sem esperar quadros): a bala cai com a gravidade. Num alvo a 100 m, a 9 mm cai meio metro; o 7,62
## cai bem menos, porque é mais rápida e tem a mesma massa.
func _testa_queda() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	var atirador := Combatente.new()
	mundo.add_child(atirador)
	_parede(mundo, Vector3(0.0, 5.0, -100.0), Vector3(40.0, 10.0, 1.0))
	await _quadros(3)
	var glock_r := Balistica.atirar(atirador, Vector3(0.0, 1.5, 0.0), Vector3(0.0, 0.0, -1.0), 350.0, 0.009, 0.008)
	var ak_r := Balistica.atirar(atirador, Vector3(0.0, 1.5, 0.0), Vector3(0.0, 0.0, -1.0), 715.0, 0.00762, 0.008)
	var queda_g := 1.5 - (glock_r["ponto"] as Vector3).y
	var queda_a := 1.5 - (ak_r["ponto"] as Vector3).y
	_check("a 9 mm cai uns 0,5 m em 100 m", queda_g > 0.3 and queda_g < 0.9, "%.2f m" % queda_g)
	_check("o 7,62 cai bem menos que a 9 mm", queda_a > 0.05 and queda_a < queda_g * 0.5,
		"%.2f m contra %.2f m" % [queda_a, queda_g])
	_check("a 9 mm leva uns 0,3 s para chegar a 100 m", float(glock_r["tempo"]) > 0.28 and float(glock_r["tempo"]) < 0.4,
		"%.3f s" % float(glock_r["tempo"]))
	mundo.queue_free()
	await _quadros(2)


## O tiro do jogador: a bala sai do cano, no eixo da arma, e cai onde o laser marca (a 12 m a diferença é de milímetros);
## cada tiro produz um clarão na boca do cano, que apaga em 0,06 s.
func _testa_mira_e_clarao() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	var j := Jogador.new()
	j.configurar("Teste", 0)
	mundo.add_child(j)
	j.set_physics_process(false)
	_parede(mundo, Vector3(0.0, 1.65, -12.0), Vector3(8.0, 4.0, 0.4))
	await _quadros(3)
	# sem a dispersão do tiro, a bala segue exatamente o eixo da arma: o teste mede a trajetória e não o acaso
	j.arma._precisao = 0.0
	var g := Projeteis.da_cena(j)
	var impactos: Array = []
	g.impacto.connect(func(ponto, normal, alvo): impactos.append(ponto))

	# a arma aponta para a mira como no jogo: a pose é atualizada a cada quadro de física
	j._atualizar_visual(1.0 / 60.0)
	var mira_ponto := Balistica.ponto_de_mira(j, j.olhos.global_position, j.direcao_de_mira())
	var lancados_antes := g.total_lancados
	j.disparar()
	_check("cada tiro lança uma bala", g.total_lancados == lancados_antes + 1)
	_check("o clarão acende no tiro", j._clarao.visible and j._luz_cano.light_energy > 0.0)
	var quadros := 0
	while impactos.is_empty() and quadros < 60:
		await physics_frame
		quadros += 1
	_check("o tiro do jogador acerta a parede", impactos.size() == 1)
	if impactos.size() == 1:
		var d: float = (impactos[0] as Vector3).distance_to(mira_ponto)
		_check("a bala cai onde o laser marca (menos de 3 cm a 12 m)", d < 0.03, "%.4f m" % d)

	j._atualizar_visual(Jogador.TEMPO_CLARAO + 0.01)
	_check("o clarão apaga depois de 0,06 s", not j._clarao.visible and j._luz_cano.light_energy == 0.0)

	# dois tiros a mais (a cadência da pistola pede um intervalo entre eles): mais duas balas e dois clarões
	j._tempo += 1.0
	j.disparar()
	j._tempo += 1.0
	j.disparar()
	_check("três tiros, três balas lançadas", g.total_lancados == lancados_antes + 3, str(g.total_lancados))
	j._atualizar_visual(0.01)
	_check("o último tiro também acende o clarão", j._clarao.visible)
	mundo.queue_free()
	await _quadros(2)


## Uma janela de Vidro no caminho da bala: o primeiro tiro a quebra (a colisão do vidro some), a bala segue e acerta a parede
## de trás; o tiro seguinte passa pela janela já quebrada e também acerta a parede.
func _testa_janela_de_vidro() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	var atirador := Combatente.new()
	atirador.configurar("A", 0)
	mundo.add_child(atirador)
	var janela := Vidro.new()
	janela.position = Vector3(0.0, 1.2, -10.0)
	mundo.add_child(janela)
	var tamanho := Vector3(2.0, 2.0, 0.02)
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	janela.add_child(colisor)
	var malha := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	malha.mesh = caixa
	janela.add_child(malha)
	janela.configurar(colisor, malha)
	_parede(mundo, Vector3(0.0, 1.2, -20.0), Vector3(6.0, 4.0, 0.4))
	await _quadros(3)

	var g := Projeteis.da_cena(atirador)
	var impactos: Array = []
	g.impacto.connect(func(ponto, normal, alvo): impactos.append(ponto))
	var cano := Vector3(0.0, 1.2, 0.0)
	Projeteis.lancar(atirador, cano, Vector3(0.0, 0.0, -1.0), Arma.new(&"pistola"))
	var quadros := 0
	while impactos.is_empty() and quadros < 120:
		await physics_frame
		quadros += 1
	_check("o primeiro tiro quebra a janela de vidro", janela.quebrado)
	_check("a colisão do vidro quebrado some", colisor.disabled)
	_check("a bala segue depois do vidro e acerta a parede de trás (z perto de -19,8)",
		impactos.size() == 1 and absf((impactos[0] as Vector3).z - (-19.8)) < 0.05, str(impactos))

	await _quadros(2)
	impactos.clear()
	Projeteis.lancar(atirador, cano, Vector3(0.0, 0.0, -1.0), Arma.new(&"pistola"))
	quadros = 0
	while impactos.is_empty() and quadros < 120:
		await physics_frame
		quadros += 1
	_check("depois de quebrada, a janela deixa o tiro seguinte passar até a parede",
		impactos.size() == 1 and absf((impactos[0] as Vector3).z - (-19.8)) < 0.05, str(impactos))
	mundo.queue_free()
	await _quadros(2)

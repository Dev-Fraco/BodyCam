extends SceneTree
## Teste (headless) das bordas escuras da câmera corporal (BordasDinamicas): o escuro e a faixa de cada estado (parado,
## andando e correndo), a subida rápida e a descida suave, o tranco do pouso (que decai), a oscilação que segue a passada
## (só no chão e correndo), o shader que recebe tudo isso, e a ligação com o jogador da cena (a câmera corporal lê a
## velocidade dele a cada quadro).

const DT := 1.0 / 60.0

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	_testa_estados()
	_testa_subida_e_descida()
	_testa_pouso()
	_testa_shader()
	await process_frame
	await _testa_cena()
	print("")
	if _falhas == 0:
		print("TESTES DAS BORDAS DINÂMICAS PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## Deixa o efeito assentar: segundos num estado (parado, andando ou correndo), no chão ou no ar, com a passada na fase dada.
func _assentar(b: BordasDinamicas, segundos: float, no_chao: bool, velocidade: float, ciclo: float = 0.0) -> void:
	for i in int(segundos / DT):
		b.atualizar(DT, no_chao, velocidade, 0.0, ciclo)


## Uma queda: o jogador passa os quadros no ar com as velocidades verticais dadas, e pousa no quadro seguinte.
func _cair(b: BordasDinamicas, velocidades: Array) -> void:
	for v in velocidades:
		b.atualizar(DT, false, 0.0, v, 0.0)
	b.atualizar(DT, true, 0.0, 0.0, 0.0)


## Parado, andando e correndo: o escuro e a faixa de cada estado, e a oscilação só ao correr, no chão.
func _testa_estados() -> void:
	var parado := BordasDinamicas.new()
	_assentar(parado, 5.0, true, 0.0)
	_check("parado: as bordas ficam levemente escuras (0,30)", absf(parado.escuro - 0.3) < 0.005, "%.3f" % parado.escuro)
	_check("parado: a faixa é a de antes (0,16 da altura)", absf(parado.faixa - 0.16) < 0.005, "%.3f" % parado.faixa)
	_check("parado: nenhuma oscilação", parado.oscilacao.length() < 0.001, str(parado.oscilacao))

	var andando := BordasDinamicas.new()
	_assentar(andando, 5.0, true, 3.4)
	_check("andando: um pouco mais escuras (0,42)", absf(andando.escuro - 0.42) < 0.005, "%.3f" % andando.escuro)
	_check("andando: sem oscilação (só ao correr)", andando.oscilacao.length() < 0.001, str(andando.oscilacao))

	var correndo := BordasDinamicas.new()
	_assentar(correndo, 5.0, true, 5.8)
	_check("correndo: mais escuras e intensas (0,60)", absf(correndo.escuro - 0.6) < 0.005, "%.3f" % correndo.escuro)
	_check("correndo: a faixa alarga (0,20 da altura)", absf(correndo.faixa - 0.2) < 0.005, "%.3f" % correndo.faixa)
	_check("parado < andando < correndo", parado.escuro < andando.escuro and andando.escuro < correndo.escuro)
	# a oscilação segue a passada: no começo do passo a esquerda alarga 10% e o topo encolhe 10%; no meio do passo, o topo alarga
	correndo.atualizar(DT, true, 5.8, 0.0, 0.0)
	_check("correndo, começo do passo: a esquerda alarga 10% e o topo encolhe 10%",
		absf(correndo.oscilacao.x - 0.1) < 0.001 and absf(correndo.oscilacao.y + 0.1) < 0.001, str(correndo.oscilacao))
	correndo.atualizar(DT, true, 5.8, 0.0, 0.5)
	_check("correndo, meio do passo: a esquerda volta ao normal e o topo alarga 10%",
		absf(correndo.oscilacao.x) < 0.001 and absf(correndo.oscilacao.y - 0.1) < 0.001, str(correndo.oscilacao))
	# no ar a passada para: a oscilação some, e o escuro continua o da corrida
	_assentar(correndo, 2.0, false, 5.8, 0.25)
	_check("no ar, correndo: a oscilação some", correndo.oscilacao.length() < 0.001, str(correndo.oscilacao))
	_check("no ar, correndo: as bordas seguem escuras como na corrida (0,60)", absf(correndo.escuro - 0.6) < 0.005,
		"%.3f" % correndo.escuro)


## Subida rápida e descida suave: ao correr, o escuro chega quase ao máximo em menos de 0,6 s; ao parar, leva bem mais
## que isso para voltar, e não cai de uma vez.
func _testa_subida_e_descida() -> void:
	var b := BordasDinamicas.new()
	_assentar(b, 5.0, true, 0.0)
	var subida := 0
	while b.escuro < 0.57 and subida < 600:
		b.atualizar(DT, true, 5.8, 0.0, 0.0)
		subida += 1
	_check("ao começar a correr, o escuro sobe depressa (90% do caminho em menos de 0,6 s)", subida * DT < 0.6,
		"%.2f s" % (subida * DT))
	var descida := 0
	var dois_decimos := 0.0
	while b.escuro > 0.33 and descida < 2000:
		b.atualizar(DT, true, 0.0, 0.0, 0.0)
		descida += 1
		if descida == 12:
			dois_decimos = b.escuro
	_check("ao parar, o escuro desce devagar: leva pelo menos o dobro do tempo da subida", descida > 2 * subida,
		"subiu em %d quadros, desceu em %d" % [subida, descida])
	_check("0,2 s depois de parar, o escuro quase não caiu (sem corte seco)", dois_decimos > 0.52, "%.3f" % dois_decimos)
	_assentar(b, 4.0, true, 0.0)
	_check("4 s depois de parar, o escuro está de volta ao parado", absf(b.escuro - 0.3) < 0.01, "%.3f" % b.escuro)


## O pouso: uma queda forte dá um tranco no escuro, que some em pouco mais de um segundo; um degrau pequeno quase não
## tranca, e o pulo de volta ao chão dá um tranco pequeno.
func _testa_pouso() -> void:
	var forte := BordasDinamicas.new()
	_assentar(forte, 5.0, true, 0.0)
	_cair(forte, [-4.0, -9.0, -9.0])
	_check("uma queda forte (9 m/s) dá um tranco no escuro", forte.escuro > 0.3 + 0.08, "%.3f" % forte.escuro)
	_check("o tranco não passa de 0,10 acima do parado", forte.escuro < 0.4 + 0.005, "%.3f" % forte.escuro)
	_assentar(forte, 1.0, true, 0.0)
	_check("1 s depois do pouso, o escuro voltou ao parado", absf(forte.escuro - 0.3) < 0.005, "%.3f" % forte.escuro)

	var degrau := BordasDinamicas.new()
	_assentar(degrau, 5.0, true, 0.0)
	_cair(degrau, [-2.5, -2.5])
	_check("um degrau pequeno (2,5 m/s) quase não tranca (até 0,01 acima)", degrau.escuro < 0.3 + 0.01, "%.3f" % degrau.escuro)

	var pulo := BordasDinamicas.new()
	_assentar(pulo, 5.0, true, 0.0)
	_cair(pulo, [4.8, 0.0, -4.8])
	_check("o pulo de volta ao chão dá um tranco pequeno (entre 0,03 e 0,05 acima do parado)",
		pulo.escuro > 0.3 + 0.03 and pulo.escuro < 0.3 + 0.05, "%.3f" % pulo.escuro)


## O shader recebe o escuro, a faixa e a oscilação, e escurece pelo produto das faixas dos dois eixos: os cantos ficam mais
## escuros que os lados, e o centro (onde as duas faixas valem 1) não muda.
func _testa_shader() -> void:
	var fonte := FileAccess.get_file_as_string("res://shaders/bodycam.gdshader")
	_check("o shader tem o escuro, a faixa e a oscilação das bordas (o GDScript manda os três)",
		fonte.contains("uniform float bordas : hint_range(0.0, 1.0) = 0.3;")
		and fonte.contains("uniform float faixa_bordas : hint_range(0.0, 0.4) = 0.16;")
		and fonte.contains("uniform vec2 oscilacao_bordas = vec2(0.0, 0.0);"))
	_check("o escuro é o produto das faixas dos dois eixos (os cantos escurecem mais, o centro não)",
		fonte.contains("smoothstep(0.0, larg_x, dist_x) * smoothstep(0.0, larg_y, dist_y)"))


## A câmera corporal da cena lê o jogador a cada quadro: correndo, o filtro recebe o escuro e a faixa de correr; parado,
## as bordas voltam devagar.
func _testa_cena() -> void:
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await process_frame
	p.jogador.set_physics_process(false)
	var bc: BodycamVisual = p.bodycam
	_check("a câmera corporal da cena segue o jogador", bc._jogador == p.jogador)
	p.jogador.velocity = Vector3(0.0, 0.0, -5.8)
	for i in 240:
		bc._process(DT)
	var correndo: float = bc._filtro_mat.get_shader_parameter("bordas")
	_check("correndo (5,8 m/s), o filtro recebe o escuro de correr (0,60)", absf(correndo - 0.6) < 0.01, "%.3f" % correndo)
	var faixa_correndo: float = bc._filtro_mat.get_shader_parameter("faixa_bordas")
	_check("correndo, o filtro recebe a faixa larga (0,20)", absf(faixa_correndo - 0.2) < 0.01, "%.3f" % faixa_correndo)
	p.jogador.velocity = Vector3.ZERO
	for i in 240:
		bc._process(DT)
	var parado: float = bc._filtro_mat.get_shader_parameter("bordas")
	_check("parado de novo, as bordas voltam devagar: 4 s depois, quase no parado (0,30)", absf(parado - 0.3) < 0.01,
		"%.3f" % parado)
	p.queue_free()

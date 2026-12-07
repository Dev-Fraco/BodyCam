extends SceneTree
## Teste (headless) dos controles de toque: manda toques de verdade pelo Input e vê o que acontece no jogador.
## Um dedo no joystick anda, e quanto mais ele é empurrado mais o boneco corre; arrastar na metade direita gira o olhar;
## os botões atiram, recarregam, pulam, agacham, miram (um toque liga a mira e o próximo desliga) e compram pelo menu.
## Com o toque desligado, nada chega ao jogo.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


## Fator entre a janela (em pixels, onde chega o toque) e a área lógica do jogo (onde ficam os botões).
## No celular é o próprio esticamento da tela; no headless a janela é pequena e o fator é grande.
func _escala() -> Vector2:
	return Vector2(root.size) / root.get_visible_rect().size


## Os toques chegam em coordenadas da janela, como no celular: o teste fala em coordenadas lógicas e converte.
func _toca(indice: int, pos: Vector2, pressionado: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = indice
	ev.position = pos * _escala()
	ev.pressed = pressionado
	Input.parse_input_event(ev)


func _arrasta(indice: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = indice
	ev.position = pos * _escala()
	ev.relative = rel * _escala()
	Input.parse_input_event(ev)


## Aperta e solta um botão (ou um item do menu) com um dedo.
## Um toque de botão: os eventos de entrada são entregues no quadro de processamento, por isso a espera é por esse quadro
## (no quadro de física, com a cena pesada, dois quadros de física podem passar antes da entrega).
func _toca_botao(toque, indice: int, acao: StringName) -> void:
	var pos: Vector2 = toque.posicao_do_botao(acao)
	_toca(indice, pos, true)
	for i in 3:
		await process_frame
	_toca(indice, pos, false)
	for i in 3:
		await process_frame


## Um toque num ponto qualquer da tela (o cinturão de armas, por exemplo): aperta, espera uns quadros e solta.
func _toca_ponto(indice: int, pos: Vector2) -> void:
	_toca(indice, pos, true)
	for i in 3:
		await process_frame
	_toca(indice, pos, false)
	for i in 3:
		await process_frame


## Um piso liso, com a face de cima em y = 0: a cena não tem mapa, e o jogador precisa ter onde pisar (o pulo e o andar
## dependem do chão).
func _piso_de_teste() -> void:
	var piso := StaticBody3D.new()
	piso.position = Vector3(0.0, -0.5, 0.0)
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(200.0, 1.0, 200.0)
	colisor.shape = forma
	piso.add_child(colisor)
	root.add_child(piso)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check("no desktop o toque fica desligado", not ControlesToque.dispositivo_de_toque())
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	_piso_de_teste()
	root.add_child(p)
	# o mapa do jogo tem peças no caminho do boneco: o teste mede o andar num chão livre
	p.mapa.queue_free()
	await _quadros(3)
	var toque = p.toque
	toque.ativo = true  # o teste roda no desktop: liga o toque à mão
	await _quadros(2)
	var jogador = p.jogador
	jogador.dinheiro = 3000

	var tela: Vector2 = root.get_visible_rect().size
	var todos_cabem := true
	for acao in [&"comprar", &"atirar", &"mirar", &"recarregar", &"agachar", &"pular"]:
		var c: Vector2 = toque.posicao_do_botao(acao)
		if c.x < 0.0 or c.y < 0.0 or c.x > tela.x or c.y > tela.y:
			todos_cabem = false
	_check("os botões cabem na tela", todos_cabem, "tela %s" % tela)

	# compra pelo toque, ainda na fase de compra
	await _toca_botao(toque, 0, &"comprar")
	_check("botão COMPRA abre o menu", p.bodycam.menu_aberto())
	await _toca_botao(toque, 1, &"compra_1")
	_check("toque no item 1 compra o SCAR-H (grátis)", jogador.arma.id == &"scar" and jogador.dinheiro == 3000,
		"%s, $%d" % [jogador.arma.id, jogador.dinheiro])
	await _toca_botao(toque, 0, &"comprar")
	_check("botão COMPRA fecha o menu", not p.bodycam.menu_aberto())

	# rodada ao vivo; os bots ficam parados para o teste mexer só no jogador
	p.partida.tempo = 0.0
	await _quadros(2)
	_check("depois da compra começa a rodada ao vivo", p.partida.fase == p.partida.Fase.AO_VIVO)
	for b in p.bots:
		b.liberar(false)

	# joystick: um dedo para a frente anda para a frente
	var inicio: Vector3 = jogador.global_position
	var jc: Vector2 = toque.centro_do_joystick()
	_toca(2, jc + Vector2(0.0, -70.0), true)
	await _quadros(30)
	_toca(2, jc + Vector2(0.0, -70.0), false)
	var andado: Vector3 = jogador.global_position - inicio
	andado.y = 0.0
	var frente: Vector3 = -jogador.global_transform.basis.z
	frente.y = 0.0
	_check("joystick para cima anda para a frente", andado.dot(frente.normalized()) > 0.5,
		"%.2f m" % andado.dot(frente.normalized()))
	await _quadros(15)
	var velocidade := Vector2(jogador.velocity.x, jogador.velocity.z).length()
	_check("soltar o joystick para o jogador", velocidade < 0.2, "%.2f m/s" % velocidade)

	# arrastar na metade direita gira o olhar pelo tamanho do arrasto
	var yaw0: float = jogador.rotation.y
	var ponto := Vector2(1000.0, 200.0)
	_toca(3, ponto, true)
	await _quadros(1)
	_arrasta(3, ponto + Vector2(60.0, 0.0), Vector2(60.0, 0.0))
	await _quadros(1)
	_toca(3, ponto + Vector2(60.0, 0.0), false)
	await _quadros(2)
	var giro: float = jogador.rotation.y - yaw0
	var esperado: float = -60.0 * ControlesToque.SENSIBILIDADE_TOQUE * Jogador.SENSIBILIDADE
	_check("arrastar na direita gira o olhar pelo tamanho do arrasto", absf(giro - esperado) < 0.01,
		"giro %.3f, esperado %.3f" % [giro, esperado])

	# ATIRAR segurado dispara a SMG (automática)
	# com munição infinita o pente não cai: quem conta os tiros é o sinal de tiro do jogador
	var disparos := [0]
	jogador.disparou.connect(func(_evento): disparos[0] += 1)
	var pos_atirar: Vector2 = toque.posicao_do_botao(&"atirar")
	_toca(4, pos_atirar, true)
	await _quadros(20)
	_toca(4, pos_atirar, false)
	await _quadros(2)
	_check("botão ATIRAR dispara", disparos[0] > 0, "%d tiros" % disparos[0])

	# mirar segurando ATIRAR: o mesmo dedo que segura o tiro arrasta e gira o olhar, e a arma continua disparando
	var yaw_tiro: float = jogador.rotation.y
	var disparos_antes: int = disparos[0]
	_toca(12, pos_atirar, true)
	await _quadros(2)
	_arrasta(12, pos_atirar, Vector2(90.0, -40.0))
	await _quadros(1)
	_arrasta(12, pos_atirar + Vector2(90.0, -40.0), Vector2(90.0, -40.0))
	await _quadros(3)
	_toca(12, pos_atirar + Vector2(180.0, -80.0), false)
	await _quadros(2)
	var girou: float = jogador.rotation.y - yaw_tiro
	_check("segurando ATIRAR, arrastar com o mesmo dedo gira o olhar", absf(girou) > 0.1, "giro %.3f rad" % girou)
	_check("arrastando segurando ATIRAR, a arma continua disparando", disparos[0] > disparos_antes,
		"%d -> %d" % [disparos_antes, disparos[0]])

	# RECARREGAR com munição infinita não faz nada: o pente nunca cai, então já está cheio e a recarga nem começa
	_check("o jogador tem munição infinita", jogador.arma.infinita)
	await _toca_botao(toque, 5, &"recarregar")
	_check("com munição infinita, RECARREGAR não recarrega (o pente está cheio)",
		not jogador.arma.recarregando() and jogador.arma.municao == jogador.arma.pente,
		"%d de %d" % [jogador.arma.municao, jogador.arma.pente])

	# PULAR tira o jogador do chão
	var y0: float = jogador.global_position.y
	_toca(6, toque.posicao_do_botao(&"pular"), true)
	await _quadros(2)
	_toca(6, toque.posicao_do_botao(&"pular"), false)
	var alto := 0.0
	for i in 12:
		await physics_frame
		alto = maxf(alto, jogador.global_position.y - y0)
	_check("botão PULAR pula", alto > 0.2, "%.2f m" % alto)
	# espera pousar: no ar o controle de direção é mais fraco, e o teste de corrida precisa do chão
	for i in 120:
		if jogador.is_on_floor() and jogador.global_position.y < 0.05:
			break
		await physics_frame

	# AGACHAR segura o agachamento e solta levanta
	var pos_agachar: Vector2 = toque.posicao_do_botao(&"agachar")
	_toca(7, pos_agachar, true)
	await _quadros(3)
	_check("botão AGACHAR agacha", jogador.agachado)
	_toca(7, pos_agachar, false)
	await _quadros(3)
	_check("soltar AGACHAR levanta", not jogador.agachado)

	# analógico: quanto mais o dedo empurra, mais rápido o boneco anda (de andar até correr); não há botão de correr
	var raio_j: float = toque.raio_do("joystick")
	_toca(9, jc + Vector2(0.0, -raio_j * 0.37), true)
	await _quadros(30)
	var velocidade_pouco := Vector2(jogador.velocity.x, jogador.velocity.z).length()
	_toca(9, jc + Vector2(0.0, -raio_j * 0.37), false)
	await _quadros(20)
	_toca(9, jc + Vector2(0.0, -raio_j), true)
	await _quadros(30)
	var velocidade_tudo := Vector2(jogador.velocity.x, jogador.velocity.z).length()
	_toca(9, jc + Vector2(0.0, -raio_j), false)
	await _quadros(4)
	_check("empurrando o analógico pouco, o boneco já anda", velocidade_pouco > 3.8, "%.2f m/s" % velocidade_pouco)
	_check("empurrando o analógico até o fim, o boneco corre", velocidade_tudo > 5.5, "%.2f m/s" % velocidade_tudo)
	_check("quanto mais empurra, mais rápido", velocidade_tudo > velocidade_pouco + 1.0,
		"%.2f e %.2f m/s" % [velocidade_pouco, velocidade_tudo])
	_check("o botão CORRER saiu do HUD", not LayoutHud.BOTOES.has("correr") and not LayoutHud.PADRAO.has("correr"))

	# MIRAR é um interruptor: um toque liga a mira, tirar o dedo não desliga, e o próximo toque desliga
	await _toca_botao(toque, 10, &"mirar")
	await _quadros(3)
	_check("tocar MIRAR liga a mira", jogador.mirando)
	await _quadros(5)
	_check("tirar o dedo do MIRAR mantém a mira ligada", jogador.mirando)
	await _toca_botao(toque, 10, &"mirar")
	await _quadros(3)
	_check("tocar MIRAR de novo desliga a mira", not jogador.mirando)
	# renascer não deixa a mira ligada: quem morre e volta não nasce mirando
	await _toca_botao(toque, 10, &"mirar")
	await _quadros(3)
	jogador.reviver(jogador.global_position, jogador.rotation.y)
	await _quadros(3)
	_check("renascer tira a mira", not jogador.mirando)

	# o cinturão de armas: tocar na arma pega essa arma, e voltar a uma arma que já se tinha mantém o pente que ela tinha
	var faixa := LayoutHud.retangulo("arsenal", tela, LayoutHud.TAM_CINTO)
	var meio := faixa.position.y + faixa.size.y * 0.5
	var onde := {
		&"pistola": Vector2(faixa.position.x + faixa.size.x * 0.15, meio),
		&"scar": Vector2(faixa.position.x + faixa.size.x * 0.5, meio),
		&"soco": Vector2(faixa.position.x + faixa.size.x * 0.85, meio),
	}
	await _toca_ponto(13, onde[&"scar"])
	_check("tocar no SCAR do cinturão pega o SCAR", jogador.arma.id == &"scar", str(jogador.arma.id))
	jogador.arma.municao = 7
	await _toca_ponto(13, onde[&"pistola"])
	_check("tocar na pistola do cinturão pega a pistola", jogador.arma.id == &"pistola", str(jogador.arma.id))
	await _toca_ponto(13, onde[&"scar"])
	_check("voltar ao SCAR mantém o pente que ele tinha", jogador.arma.id == &"scar" and jogador.arma.municao == 7,
		str(jogador.arma.municao))
	await _toca_ponto(13, onde[&"soco"])
	_check("tocar no soco do cinturão pega o soco", jogador.arma.id == &"soco", str(jogador.arma.id))

	# com o soco na mão, ATIRAR soca quem está logo na frente, uma vez por aperto, e não gasta munição
	jogador.rotation.y = 0.0
	# no modo livre não há bots: um combatente parado faz de alvo
	var alvo := Combatente.new()
	alvo.configurar("Alvo", 1)
	p.add_child(alvo)
	_check("quem não é o jogador segue com munição contada", not alvo.arma.infinita)
	alvo.global_position = jogador.global_position + Vector3(0.0, 0.0, -1.0)
	var vida_alvo: float = alvo.vida
	await _quadros(2)
	_toca(14, pos_atirar, true)
	await _quadros(3)
	_toca(14, pos_atirar, false)
	await _quadros(4)
	_check("ATIRAR com o soco na mão soca quem está na frente", alvo.vida < vida_alvo,
		"%.0f -> %.0f" % [vida_alvo, alvo.vida])
	_check("o soco não gasta munição", jogador.arma.id == &"soco" and jogador.arma.municao == 0)
	# os braços do soco alternam: o primeiro golpe é o esquerdo; o próximo, depois da cadência, é o direito; e a guarda volta
	var ap: AnimationPlayer = jogador._animacao_arma
	_check("o primeiro soco é com o braço esquerdo", ap.current_animation == "soco_esquerdo", ap.current_animation)
	await _quadros(35)
	_check("passada a cadência, os braços voltam à guarda", ap.current_animation == "guarda", ap.current_animation)
	_toca(14, pos_atirar, true)
	await _quadros(3)
	_toca(14, pos_atirar, false)
	await _quadros(4)
	_check("o segundo soco é com o braço direito", ap.current_animation == "soco_direito", ap.current_animation)
	await _quadros(60)
	_check("sem soco, a guarda roda na velocidade normal", ap.current_animation == "guarda" and is_equal_approx(ap.speed_scale, 1.0),
		"%s, x%.2f" % [ap.current_animation, ap.speed_scale])
	# andando com o soco na mão, os braços vão para o andar; o joystick vai para trás, longe do alvo da frente
	_toca(9, jc + Vector2(0.0, raio_j), true)
	await _quadros(30)
	_check("andando com o soco na mão, os braços vão para o andar", ap.current_animation == "andar", ap.current_animation)
	_toca(9, jc + Vector2(0.0, raio_j), false)
	await _quadros(60)
	_check("parado, os braços voltam à guarda na velocidade normal", ap.current_animation == "guarda" and is_equal_approx(ap.speed_scale, 1.0),
		"%s, x%.2f" % [ap.current_animation, ap.speed_scale])

	# com o toque desligado, nada chega ao jogo
	toque.ativo = false
	_toca(11, pos_atirar, true)
	await _quadros(2)
	_check("com o toque desligado, o toque não aperta nada", not Input.is_action_pressed(&"atirar"))
	_toca(11, pos_atirar, false)
	# e o cinturão também: com o toque desligado, tocar na pistola não pega a pistola
	_toca(11, onde[&"pistola"], true)
	await _quadros(2)
	_check("com o toque desligado, o cinturão não pega arma", jogador.arma.id == &"soco", str(jogador.arma.id))
	_toca(11, onde[&"pistola"], false)
	toque.ativo = true

	print("")
	if _falhas == 0:
		print("TESTES DO TOQUE PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

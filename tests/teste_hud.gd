extends SceneTree
## Teste (headless) do HUD editável no celular: o layout de fábrica é o de antes, a âncora mantém cada botão no lugar
## relativo quando a tela muda, o botão AJUSTES abre o painel, o editor arrasta, escala, cancela e salva, e os toques do
## jogo param enquanto o editor ou o painel está na tela.

const ARQUIVO := "user://teste_hud_layout.cfg"

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


## Fator entre a janela (onde chega o toque) e a área lógica (onde ficam os elementos), como no teste de toque.
func _escala() -> Vector2:
	return Vector2(root.size) / root.get_visible_rect().size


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


## Um toque completo (aperta e solta) com espera de alguns quadros, para a entrega do evento chegar.
func _toque(indice: int, pos: Vector2) -> void:
	_toca(indice, pos, true)
	await _quadros(3)
	_toca(indice, pos, false)
	await _quadros(3)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	Controles.registrar()
	LayoutHud.caminho = ARQUIVO
	LayoutHud.restaurar_padrao()
	LayoutHud.bloqueia_toque = false

	var bc := BodycamVisual.new()
	root.add_child(bc)
	var toque := ControlesToque.new()
	toque.bodycam = bc
	root.add_child(toque)
	toque.ativo = true
	var editor := EditorHud.new()
	editor.bodycam = bc
	editor.toque = toque
	root.add_child(editor)
	var ajustes := AjustesHud.new()
	ajustes.toque = toque
	ajustes.editor = editor
	ajustes.mostra_botao = true
	root.add_child(ajustes)
	await _quadros(4)

	var tela := root.get_visible_rect().size

	# o layout de fábrica é o de antes de o HUD ser editável
	_check("o botão ATIRAR fica no canto de fábrica (130 px da direita, 230 px da base)",
		toque.posicao_do_botao(&"atirar").is_equal_approx(tela + Vector2(-130.0, -230.0)),
		str(toque.posicao_do_botao(&"atirar")))
	_check("o joystick fica no canto de fábrica (190 px da esquerda, 220 px da base)",
		toque.centro_do_joystick().is_equal_approx(Vector2(190.0, tela.y - 220.0)), str(toque.centro_do_joystick()))

	# a âncora: o botão continua preso ao canto quando a tela muda de tamanho
	_check("com outra tela, ATIRAR continua preso ao canto inferior direito",
		LayoutHud.ponto("atirar", Vector2(2000.0, 1000.0)).is_equal_approx(Vector2(1870.0, 770.0)))

	# mover: o botão vai para onde foi solto, e a âncora passa para o terço da tela em que ele caiu
	# alvo no meio da altura e a 10% da largura: a âncora vira (0; 0,5), e o botão fica no meio da borda esquerda
	var alvo := Vector2(tela.x * 0.1, tela.y * 0.5)
	LayoutHud.mover("atirar", alvo, tela)
	_check("mover ATIRAR para o alvo põe o botão ali", LayoutHud.ponto("atirar", tela).is_equal_approx(alvo),
		str(LayoutHud.ponto("atirar", tela)))
	_check("depois de mover, ATIRAR fica no meio da borda esquerda numa tela maior",
		LayoutHud.ponto("atirar", Vector2(2000.0, 1000.0)).is_equal_approx(Vector2(alvo.x, 500.0)),
		str(LayoutHud.ponto("atirar", Vector2(2000.0, 1000.0))))
	LayoutHud.restaurar_padrao()

	# a escala tem limite, e o raio do botão acompanha
	LayoutHud.definir_escala("atirar", 5.0)
	_check("a escala não passa de 1,6", is_equal_approx(LayoutHud.escala("atirar"), 1.6), str(LayoutHud.escala("atirar")))
	LayoutHud.definir_escala("atirar", 0.1)
	_check("a escala não fica abaixo de 0,6", is_equal_approx(LayoutHud.escala("atirar"), 0.6), str(LayoutHud.escala("atirar")))
	LayoutHud.definir_escala("atirar", 1.5)
	_check("o raio de ATIRAR acompanha a escala (80 px vira 120)", is_equal_approx(toque.raio_do("atirar"), 120.0),
		str(toque.raio_do("atirar")))
	LayoutHud.restaurar_padrao()

	# salvar e carregar: o que foi gravado volta igual
	LayoutHud.mover("atirar", Vector2(300.0, 400.0), tela)
	LayoutHud.definir_escala("atirar", 1.2)
	var gravou := LayoutHud.salvar()
	var salvo := LayoutHud.ponto("atirar", tela)
	LayoutHud.restaurar_padrao()
	LayoutHud.carregar()
	_check("o layout gravado é lido de volta (posição e escala)",
		gravou and LayoutHud.ponto("atirar", tela).is_equal_approx(salvo) and is_equal_approx(LayoutHud.escala("atirar"), 1.2),
		"gravou %s, lido %s" % [gravou, LayoutHud.ponto("atirar", tela)])
	LayoutHud.restaurar_padrao()

	# o botão AJUSTES abre o painel; com o painel aberto, um toque no botão do jogo não aciona nada
	await _toque(20, AjustesHud.BOTAO.get_center())
	_check("o botão AJUSTES abre o painel e bloqueia os toques do jogo", ajustes.aberto() and LayoutHud.bloqueia_toque)
	_toca(21, toque.posicao_do_botao(&"atirar"), true)
	await _quadros(3)
	_check("com o painel aberto, um toque em ATIRAR não chega ao jogo", toque._toques.is_empty())
	_toca(21, toque.posicao_do_botao(&"atirar"), false)
	await _quadros(2)
	await _toque(22, ajustes.opcao_rect(2).get_center())
	_check("o botão FECHAR fecha o painel", not ajustes.aberto() and not LayoutHud.bloqueia_toque)

	# EDITAR HUD abre o editor (no quadro seguinte, para o mesmo toque não chegar a ele)
	await _toque(23, AjustesHud.BOTAO.get_center())
	await _toque(24, ajustes.opcao_rect(0).get_center())
	_check("EDITAR HUD abre o editor", editor.ativo and editor.visible and LayoutHud.bloqueia_toque)

	# no editor: tocar em ATIRAR seleciona, não aciona; arrastar move o botão junto com o dedo
	var c := toque.posicao_do_botao(&"atirar")
	_toca(25, c, true)
	await _quadros(3)
	_check("tocar em ATIRAR no editor seleciona o botão e não aciona o jogo",
		editor.selecionado() == "atirar" and toque._toques.is_empty(), editor.selecionado())
	for i in 4:
		_arrasta(25, c + Vector2(-50.0, -30.0) * float(i + 1), Vector2(-50.0, -30.0))
		await _quadros(2)
	_toca(25, c + Vector2(-200.0, -120.0), false)
	await _quadros(3)
	_check("arrastar ATIRAR move o botão junto com o dedo",
		LayoutHud.ponto("atirar", tela).is_equal_approx(c + Vector2(-200.0, -120.0)),
		str(LayoutHud.ponto("atirar", tela)))

	# − e + mudam o tamanho do elemento selecionado, em passos de 10%
	await _toque(26, editor.centro_botao("mais"))
	_check("o botão + aumenta ATIRAR em 10%", is_equal_approx(LayoutHud.escala("atirar"), 1.1), str(LayoutHud.escala("atirar")))

	# cancelar volta ao layout de antes de abrir o editor
	await _toque(27, editor.centro_botao("cancelar"))
	_check("CANCELAR fecha o editor e volta ao layout de antes (posição e tamanho)",
		not editor.ativo and not LayoutHud.bloqueia_toque
		and LayoutHud.ponto("atirar", tela).is_equal_approx(tela + Vector2(-130.0, -230.0))
		and is_equal_approx(LayoutHud.escala("atirar"), 1.0),
		"%s, escala %s" % [str(LayoutHud.ponto("atirar", tela)), str(LayoutHud.escala("atirar"))])

	# salvar grava no arquivo: depois de zerar e carregar, o botão está onde foi solto
	editor.abrir()
	await _quadros(2)
	c = toque.posicao_do_botao(&"atirar")
	_toca(28, c, true)
	await _quadros(3)
	for i in 3:
		_arrasta(28, c + Vector2(-60.0, 0.0) * float(i + 1), Vector2(-60.0, 0.0))
		await _quadros(2)
	_toca(28, c + Vector2(-180.0, 0.0), false)
	await _quadros(3)
	var solto := LayoutHud.ponto("atirar", tela)
	await _toque(29, editor.centro_botao("salvar"))
	_check("SALVAR fecha o editor e grava o arquivo", not editor.ativo and FileAccess.file_exists(ARQUIVO))
	LayoutHud.restaurar_padrao()
	LayoutHud.carregar()
	_check("o botão salvo volta ao lugar onde foi solto",
		LayoutHud.ponto("atirar", tela).is_equal_approx(solto), str(LayoutHud.ponto("atirar", tela)))

	# um joystick arrastado para a metade direita ainda anda (não vira olhar)
	LayoutHud.mover("joystick", Vector2(tela.x * 0.75, tela.y * 0.5), tela)
	var jc := toque.centro_do_joystick()
	_toca(30, jc, true)
	await _quadros(3)
	_check("o joystick arrastado para a metade direita ainda anda", toque._dedo_joystick == 30,
		str(toque._dedo_joystick))
	_toca(30, jc, false)
	await _quadros(2)

	LayoutHud.restaurar_padrao()
	LayoutHud.caminho = LayoutHud.CAMINHO
	LayoutHud.bloqueia_toque = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ARQUIVO))

	print("")
	if _falhas == 0:
		print("TESTES DO HUD EDITÁVEL PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

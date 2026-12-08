extends SceneTree
## Teste (headless) da câmera corporal: o HUD mostra o que a partida manda, o feed de mortes e o menu; a câmera do mockup
## (REC, nome, ID, relógio com fuso, bateria, moldura e cruz) e o que se mexe com o tempo; e nenhum bloco do HUD bate na
## moldura, no AJUSTES, nos botões de toque nem em outro bloco.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


## O retângulo de um bloco do HUD na tela, já com a escala.
func _retangulo(bc: BodycamVisual, id: String, tela: Vector2) -> Rect2:
	var v: VBoxContainer = bc.caixa(id)
	return Rect2(LayoutHud.topo_do_bloco(id, tela, v.size), v.size * LayoutHud.escala(id))


## Um círculo de toque toca o retângulo? Vale o ponto do retângulo mais perto do centro, dentro do raio.
func _circulo_toca(centro: Vector2, raio: float, r: Rect2) -> bool:
	return centro.clamp(r.position, r.end).distance_to(centro) < raio


## Quantos pixels da tela, na borda de cima a partir do canto, ficam pretos (onde a máscara cruza a metade).
func _tamanho_do_canto(tela: Vector2) -> float:
	var x := 0.0
	while x < 400.0:
		if CameraDesenho.mascara_moldura(CameraDesenho.perto_da_borda(Vector2(x / tela.x, 0.0), tela)) < 0.5:
			return x
		x += 0.5
	return 400.0


func _run() -> void:
	await process_frame
	var bc := BodycamVisual.new()
	root.add_child(bc)
	await process_frame
	bc.atualizar({
		"vida": 73.0, "colete": 40.0, "arma": "SCAR-H", "arma_id": &"scar", "municao": 22, "reserva": 90,
		"recarregando": false, "dinheiro": 1800, "rodada": 3, "fase": 1, "tempo": 75.2,
		"placar": [2, 1], "vivo": true,
	})
	_check("vida aparece no HUD", bc._vida.text == "VIDA  73", bc._vida.text)
	_check("colete aparece no HUD", bc._colete.text == "COLETE  40", bc._colete.text)
	_check("munição aparece com arma e pente", bc._municao.text.contains("22 / 90") and bc._municao.text.contains("SCAR-H"),
		bc._municao.text)
	_check("o cinturão mostra o SCAR-H na mão, com pente e reserva",
		bc._cinto._arma == &"scar" and bc._cinto._municao == 22 and bc._cinto._reserva == 90)
	_check("rodada e tempo aparecem (1:16 arredondado para cima)",
		bc._rodada.text.contains("RODADA 3") and bc._rodada.text.contains("1:16"), bc._rodada.text)
	_check("placar aparece", bc._placar.text.contains("2") and bc._placar.text.contains("1"), bc._placar.text)
	_check("vivo: sem aviso de eliminado", bc._status.text == "")

	bc.atualizar({
		"vida": 0.0, "colete": 0.0, "arma": "Pistola", "municao": 17, "reserva": 51,
		"recarregando": true, "dinheiro": 200, "rodada": 4, "fase": 0, "tempo": 9.0,
		"placar": [0, 0], "vivo": false,
	})
	_check("morto mostra ELIMINADO", bc._status.text.contains("ELIMINADO"))
	_check("recarregando aparece na munição", bc._municao.text.contains("RECARREGANDO"))

	bc.atualizar({
		"vida": 73.0, "colete": 40.0, "arma": "Soco", "arma_id": &"soco", "municao": 0, "reserva": 0,
		"recarregando": false, "dinheiro": 1800, "rodada": 3, "fase": 1, "tempo": 75.2,
		"placar": [2, 1], "vivo": true,
	})
	_check("com o soco na mão, o cinturão marca o soco e a munição fica só com o nome",
		bc._cinto._arma == &"soco" and bc._municao.text == "Soco", bc._municao.text)

	bc.registrar_morte("Azul 2", "Você", "SCAR-H", true)
	bc.registrar_morte("Laranja 1", "Azul 3", "Pistola", false)
	_check("feed registra a morte com a arma e a marca de cabeça",
		bc._feed.text.contains("Você") and bc._feed.text.contains("cabeça") and bc._feed.text.contains("Azul 2"), bc._feed.text)
	for i in 10:
		bc.registrar_morte("X%d" % i, "Y", "Pistola", false)
	_check("feed guarda só as últimas cinco mortes", bc._feed_linhas.size() == 5)

	bc.mostrar_menu(true, "COMPRA\n1   SCAR-H   $0")
	_check("menu aparece com as opções", bc._menu.visible and bc._menu.text.contains("SCAR-H"))

	# a moldura escura de GoPro: os cantos pretos são do shader, e o espelho em CPU (CameraDesenho) faz a mesma conta
	var tela_16 := Vector2(1280.0, 720.0)
	var tela_celular := Vector2(1560.0, 720.0)
	var tela_4_3 := Vector2(1280.0, 960.0)
	var canto: float = CameraDesenho.mascara_moldura(CameraDesenho.perto_da_borda(Vector2.ZERO, tela_16))
	var meio: float = CameraDesenho.mascara_moldura(CameraDesenho.perto_da_borda(Vector2(0.5, 0.5), tela_16))
	_check("o canto de cima à esquerda é preto, e o centro da tela não", canto > 0.99 and meio == 0.0,
		"canto %.2f, centro %.2f" % [canto, meio])
	var retas: float = CameraDesenho.mascara_moldura(CameraDesenho.perto_da_borda(Vector2(0.5, 0.0), tela_16)) \
		+ CameraDesenho.mascara_moldura(CameraDesenho.perto_da_borda(Vector2(0.0, 0.5), tela_16))
	_check("as bordas retas ficam claras: no meio do topo e da esquerda não há preto", retas == 0.0)
	var px_16 := _tamanho_do_canto(tela_16)
	var px_celular := _tamanho_do_canto(tela_celular)
	var px_4_3 := _tamanho_do_canto(tela_4_3)
	_check("o canto preto tem o mesmo tamanho em pixels em 16:9, 2,17:1 e 4:3",
		absf(px_16 - px_celular) < 0.5 and absf(px_16 - px_4_3) < 0.5,
		"%.1f, %.1f e %.1f px" % [px_16, px_celular, px_4_3])
	# os colchetes (em px) ficam no branco: o centro de cada braço não cai no preto
	var pior := 0.0
	for tela_do_teste in [tela_16, tela_celular, tela_4_3]:
		for s in CameraDesenho.segmentos_moldura(tela_do_teste):
			for i in 21:
				var p: Vector2 = (s[0] as Vector2).lerp(s[1] as Vector2, i / 20.0)
				pior = maxf(pior, CameraDesenho.mascara_moldura(CameraDesenho.perto_da_borda(p / tela_do_teste, tela_do_teste)))
	_check("os colchetes ficam no branco, em 16:9, 2,17:1 e 4:3", pior < 0.25, "%.3f" % pior)
	# o corte de cada canto não deixa degrau: o preto muda aos poucos
	var degrau := 0.0
	var corte := CameraDesenho.MOLDURA_RAIO - CameraDesenho.MOLDURA_RECUO
	for i in 200:
		var t := i * 0.001
		degrau = maxf(degrau, absf(CameraDesenho.mascara_moldura(Vector2(corte, t + 0.001)) - CameraDesenho.mascara_moldura(Vector2(corte, t))))
		degrau = maxf(degrau, absf(CameraDesenho.mascara_moldura(Vector2(t + 0.001, corte)) - CameraDesenho.mascara_moldura(Vector2(t, corte))))
	_check("o corte de cada canto não deixa degrau: o preto muda aos poucos", degrau < 0.05, "%.3f" % degrau)
	bc.mostrar_menu(false)
	_check("menu fecha", not bc._menu.visible)

	bc.marca_acerto(true)
	_check("marca de acerto na cabeça fica ativa", bc._acerto_t > 0.0 and bc._acerto_cabeca)

	# a câmera do mockup: REC, nome, ID, data com fuso e bateria
	bc._tempo = 1.0
	bc._process(0.0)
	_check("o REC mostra REC", bc._rec.text == "REC", bc._rec.text)
	_check("o nome da câmera é CAMERA CORPORAL", bc._nome.text == "CAMERA CORPORAL", bc._nome.text)
	_check("o ID da câmera é X81273640 fora da hora de embaralhar", bc._id.text == "X81273640", bc._id.text)
	_check("o nome já terminou de digitar aos 1 s", bc._nome.visible_characters == 15, str(bc._nome.visible_characters))
	bc._tempo = 0.0
	bc._process(0.0)
	_check("no primeiro instante o nome ainda não digitou nada", bc._nome.visible_characters == 0,
		str(bc._nome.visible_characters))
	bc._tempo = 0.1
	bc._process(0.0)
	await process_frame
	await process_frame
	var largura_digitando := bc._nome.size.x
	bc._tempo = 1.0
	bc._process(0.0)
	await process_frame
	await process_frame
	_check("o nome não anda enquanto digita: a largura é a do texto inteiro",
		largura_digitando > 200.0 and is_equal_approx(largura_digitando, bc._nome.size.x),
		"%f e %f" % [largura_digitando, bc._nome.size.x])
	var formato := RegEx.new()
	formato.compile("^\\d{4}-\\d{2}-\\d{2}   \\d{2}:\\d{2}:\\d{2}   [+-]\\d{2}(:\\d{2})?$")
	_check("o relógio mostra data, hora e fuso do aparelho", formato.search(bc._relogio.text) != null, bc._relogio.text)
	_check("a bateria começa em 92%", bc._bateria_texto.text == "92%", bc._bateria_texto.text)
	bc._tempo = 90.0
	bc._process(0.0)
	_check("a bateria desce 1 ponto a cada 45 s (aos 90 s: 90%)", bc._bateria_texto.text == "90%", bc._bateria_texto.text)
	bc._tempo = 1.0
	bc._process(0.0)

	# a moldura, em pixels da tela lógica (1280 x 720); a mira é só o laser, sem cruz na tela
	var moldura := CameraDesenho.segmentos_moldura(Vector2(1280.0, 720.0))
	var primeiro: Array = moldura[0]
	var segundo: Array = moldura[1]
	_check("a moldura começa 46 px da esquerda e 42 px do topo, com braços de 74 px e 70 px",
		moldura.size() == 8 and (primeiro[0] as Vector2).is_equal_approx(Vector2(46.0, 42.0))
		and is_equal_approx((primeiro[1] as Vector2).x, 120.0) and is_equal_approx((segundo[1] as Vector2).y, 112.0))

	# com o feed cheio (cinco mortes), nenhum bloco sai da tela nem bate na moldura, no AJUSTES, nos botões ou em outro bloco
	await process_frame
	await process_frame
	await process_frame
	var tela := bc.get_viewport().get_visible_rect().size
	var margem := CameraDesenho.TRACO * 0.5 + CameraDesenho.HALO
	var batem: Array = []
	var fora: Array = []
	for i in LayoutHud.BLOCOS.size():
		var id: String = LayoutHud.BLOCOS[i]
		var r := _retangulo(bc, id, tela)
		if not Rect2(Vector2.ZERO, tela).encloses(r):
			fora.append(id)
		for s in moldura:
			var a: Vector2 = s[0]
			var b: Vector2 = s[1]
			var braco := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * margem,
				(b - a).abs() + Vector2.ONE * margem * 2.0)
			if r.intersects(braco):
				batem.append(id + " x moldura")
		if r.intersects(AjustesHud.BOTAO):
			batem.append(id + " x AJUSTES")
		for botao in LayoutHud.BOTOES:
			var raio := ControlesToque.RAIO_JOYSTICK if botao == "joystick" else float(ControlesToque.RAIO_BOTAO[botao])
			if _circulo_toca(LayoutHud.ponto(botao, tela), raio * LayoutHud.escala(botao), r):
				batem.append(id + " x " + botao)
		for j in range(i + 1, LayoutHud.BLOCOS.size()):
			if r.intersects(_retangulo(bc, LayoutHud.BLOCOS[j], tela)):
				batem.append(id + " x " + LayoutHud.BLOCOS[j])
	_check("nenhum bloco do HUD sai da tela", fora.is_empty(), str(fora))
	_check("nenhum bloco do HUD bate na moldura, no AJUSTES, nos botões de toque nem em outro bloco",
		batem.is_empty(), str(batem))

	# o que muda com o tempo (CameraAnimacao) e os formatos do mockup
	_check("a linha de data e hora sai como no mockup",
		CameraAnimacao.linha_data_hora({"year": 2026, "month": 12, "day": 5, "hour": 14, "minute": 23, "second": 17}, -180)
		== "2026-12-05   14:23:17   -03")
	_check("o fuso sai em horas, com minutos quando não é hora cheia",
		CameraAnimacao.formato_fuso(0) == "+00" and CameraAnimacao.formato_fuso(330) == "+05:30"
		and CameraAnimacao.formato_fuso(-210) == "-03:30")
	_check("o REC fica aceso nos primeiros 0,8 s de cada 1,2 s",
		CameraAnimacao.rec_aceso(0.0) and CameraAnimacao.rec_aceso(0.79) and not CameraAnimacao.rec_aceso(0.85)
		and CameraAnimacao.rec_aceso(1.25))
	_check("o nome digita letra a letra e depois fica inteiro",
		CameraAnimacao.letras_em(15, 0.0) == 0 and CameraAnimacao.letras_em(15, 0.5) == 10
		and CameraAnimacao.letras_em(15, 9.0) == 15)
	_check("o nome treme por um instante a cada ciclo",
		is_equal_approx(CameraAnimacao.opacidade_nome(2.0), 1.0) and CameraAnimacao.opacidade_nome(6.05) < 1.0
		and is_equal_approx(CameraAnimacao.opacidade_nome(15.05), CameraAnimacao.opacidade_nome(6.05)))
	_check("o ID embaralha só os últimos quatro dígitos, e só por um instante",
		CameraAnimacao.id_em(2.0) == "X81273640" and CameraAnimacao.id_em(3.2) != "X81273640"
		and CameraAnimacao.id_em(3.2).substr(0, 5) == "X8127" and CameraAnimacao.id_em(3.2).length() == 9
		and CameraAnimacao.id_em(8.0 + 3.2).substr(0, 5) == "X8127")
	_check("a bateria desce 1 ponto a cada 45 s, de 92 até no mínimo 1",
		CameraAnimacao.bateria_em(0.0) == 92 and CameraAnimacao.bateria_em(44.0) == 92
		and CameraAnimacao.bateria_em(45.0) == 91 and CameraAnimacao.bateria_em(1.0e6) >= 1)
	_check("a bateria tem 4 barras, uma por quarto da carga",
		CameraAnimacao.barras_da_bateria(92) == 4 and CameraAnimacao.barras_da_bateria(75) == 3
		and CameraAnimacao.barras_da_bateria(50) == 2 and CameraAnimacao.barras_da_bateria(25) == 1
		and CameraAnimacao.barras_da_bateria(0) == 0)
	_check("com a carga baixa a bateria pisca (some na metade do segundo)",
		not CameraAnimacao.bateria_visivel(10, 0.7) and CameraAnimacao.bateria_visivel(10, 0.2)
		and CameraAnimacao.bateria_visivel(50, 0.7))

	# desfoque de movimento: parado não borra; girar, andar e saltar borram na medida do movimento; um salto de posição
	# (nascimento, início de rodada) não borra
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	var dt := 1.0 / 60.0
	var aspecto := 16.0 / 9.0
	var f_v := 0.5 / tan(deg_to_rad(70.0) * 0.5)
	var f_u := f_v / aspecto
	var d := DesfoqueMovimento.new()
	for i in 60:
		cam.global_transform = Transform3D.IDENTITY
		d.atualizar(cam, dt, aspecto)
	_check("parado: nenhum arrasto", d.arrasto.length() < 0.0001 and absf(d.zoom) < 0.0001, str(d.arrasto))

	d = DesfoqueMovimento.new()
	var yaw := 0.0
	for i in 120:
		yaw += 2.0 * dt
		cam.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
		d.atualizar(cam, dt, aspecto)
	var esperado_giro := 2.0 * f_u * DesfoqueMovimento.OBTURADOR
	_check("girar para a esquerda a 2 rad/s: a imagem anda para a direita, na medida",
		d.arrasto.x > 0.0 and absf(d.arrasto.x - esperado_giro) < esperado_giro * 0.05,
		"%f esperado %f" % [d.arrasto.x, esperado_giro])

	d = DesfoqueMovimento.new()
	for i in 120:
		cam.global_transform = Transform3D(Basis(), Vector3(2.0 * dt * i, 0.0, 0.0))
		d.atualizar(cam, dt, aspecto)
	var esperado_lado := -(2.0 / DesfoqueMovimento.PROFUNDIDADE) * f_u * DesfoqueMovimento.OBTURADOR
	_check("andar para a direita a 2 m/s: a imagem anda para a esquerda, na medida",
		absf(d.arrasto.x - esperado_lado) < absf(esperado_lado) * 0.05,
		"%f esperado %f" % [d.arrasto.x, esperado_lado])

	d = DesfoqueMovimento.new()
	for i in 120:
		cam.global_transform = Transform3D(Basis(), Vector3(0.0, 0.0, -3.0 * dt * i))
		d.atualizar(cam, dt, aspecto)
	var esperado_zoom := (3.0 / DesfoqueMovimento.PROFUNDIDADE) * DesfoqueMovimento.OBTURADOR
	_check("andar para a frente a 3 m/s: a imagem se abre a partir do centro, na medida",
		absf(d.zoom - esperado_zoom) < esperado_zoom * 0.05, "%f esperado %f" % [d.zoom, esperado_zoom])

	cam.global_transform = Transform3D(Basis(), Vector3(500.0, 0.0, 0.0))
	d.atualizar(cam, dt, aspecto)
	_check("um salto de posição (nascimento, início de rodada) não borra",
		d.arrasto.length() == 0.0 and d.zoom == 0.0 and d.giro == 0.0)

	# a câmera do jogador é seguida pelo BodycamVisual: o filtro recebe o arrasto do quadro
	bc.seguir(cam)
	cam.global_transform = Transform3D(Basis(), Vector3.ZERO)
	bc._process(dt)
	cam.global_transform = Transform3D(Basis(Vector3.UP, 0.02), Vector3.ZERO)
	bc._process(dt)
	_check("o filtro recebe o arrasto da câmera seguida",
		bc._filtro_mat.get_shader_parameter("arrasto") == bc._desfoque.arrasto and bc._desfoque.arrasto.x > 0.0,
		str(bc._filtro_mat.get_shader_parameter("arrasto")))
	_check("o filtro recebe o tamanho da tela (a lente, o desfoque e os cantos seguem a proporção)",
		bc._filtro_mat.get_shader_parameter("tamanho_logico") == root.get_visible_rect().size,
		str(bc._filtro_mat.get_shader_parameter("tamanho_logico")))
	# o desfoque cresce para as laterais: o filtro tem o reforço (o centro fica igual, conferido na captura da tela)
	var tem_reforco := false
	for u in (load("res://shaders/bodycam.gdshader") as Shader).get_shader_uniform_list():
		tem_reforco = tem_reforco or u["name"] == "desfoque_laterais"
	_check("o desfoque cresce para as laterais (o filtro tem o reforço lateral)", tem_reforco)

	print("")
	if _falhas == 0:
		print("TESTES DA CÂMERA CORPORAL PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

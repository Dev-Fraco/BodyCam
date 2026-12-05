extends SceneTree
## Teste (headless) da câmera corporal: o HUD mostra o que a partida manda, o REC existe, o feed de mortes e o menu.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var bc := BodycamVisual.new()
	root.add_child(bc)
	await process_frame
	bc.atualizar({
		"vida": 73.0, "colete": 40.0, "arma": "AK-47", "municao": 22, "reserva": 90,
		"recarregando": false, "dinheiro": 1800, "rodada": 3, "fase": 1, "tempo": 75.2,
		"placar": [2, 1], "vivo": true,
	})
	_check("vida aparece no HUD", bc._vida.text == "VIDA  73", bc._vida.text)
	_check("colete aparece no HUD", bc._colete.text == "COLETE  40", bc._colete.text)
	_check("munição aparece com arma e pente", bc._municao.text.contains("22 / 90") and bc._municao.text.contains("AK-47"),
		bc._municao.text)
	_check("rodada e tempo aparecem (1:16 arredondado para cima)", bc._rodada.text.contains("RODADA 3") and bc._rodada.text.contains("1:16"),
		bc._rodada.text)
	_check("placar aparece", bc._placar.text.contains("2") and bc._placar.text.contains("1"), bc._placar.text)
	_check("vivo: sem aviso de eliminado", bc._status.text == "")

	bc.atualizar({
		"vida": 0.0, "colete": 0.0, "arma": "Glock", "municao": 17, "reserva": 51,
		"recarregando": true, "dinheiro": 200, "rodada": 4, "fase": 0, "tempo": 9.0,
		"placar": [0, 0], "vivo": false,
	})
	_check("morto mostra ELIMINADO", bc._status.text.contains("ELIMINADO"))
	_check("recarregando aparece na munição", bc._municao.text.contains("RECARREGANDO"))

	bc.registrar_morte("Azul 2", "Você", "AK-47", true)
	bc.registrar_morte("Laranja 1", "Azul 3", "Glock", false)
	_check("feed registra a morte com a arma e a marca de cabeça",
		bc._feed.text.contains("Você") and bc._feed.text.contains("cabeça") and bc._feed.text.contains("Azul 2"), bc._feed.text)
	for i in 10:
		bc.registrar_morte("X%d" % i, "Y", "Glock", false)
	_check("feed guarda só as últimas cinco mortes", bc._feed_linhas.size() == 5)

	bc.mostrar_menu(true, "COMPRA\n1   AK-47   $2700")
	_check("menu aparece com as opções", bc._menu.visible and bc._menu.text.contains("AK-47"))
	bc.mostrar_menu(false)
	_check("menu fecha", not bc._menu.visible)

	bc.marca_acerto(true)
	_check("marca de acerto na cabeça fica ativa", bc._acerto_t > 0.0 and bc._acerto_cabeca)
	_check("não há cruz de mira no HUD (a mira é o laser)", bc._mira.get("abertura") == null)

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
		absf(d.arrasto.x - esperado_lado) < absf(esperado_lado) * 0.05, "%f esperado %f" % [d.arrasto.x, esperado_lado])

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

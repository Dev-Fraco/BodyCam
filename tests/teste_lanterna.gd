extends SceneTree

## Teste (headless) da lanterna presa embaixo do cano: a pistola e o SCAR têm, o soco não; a tecla F (e o botão LANTERNA do
## toque) acendem e apagam o foco e o feixe; morrer e reviver apagam; o aviso LANTERNA aparece na câmera corporal; o botão
## existe no layout do HUD, com raio e rótulo.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	Controles.registrar()
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _quadros(8)
	for b in p.bots:
		b.liberar(false)
	p.jogador.set_physics_process(false)
	await _fisica(3)
	_testa_hud()
	_testa_posicao_e_luz(p)
	_testa_tecla_e_aviso(p)
	_testa_morte(p)
	if _falhas == 0:
		print("TESTES DA LANTERNA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## O botão LANTERNA entra no layout do HUD e no toque, com raio e rótulo, como os outros botões.
func _testa_hud() -> void:
	_check("o botão LANTERNA está no layout do HUD (lista, nome e posição de fábrica)",
		LayoutHud.BOTOES.has("lanterna") and LayoutHud.NOMES.has("lanterna") and LayoutHud.PADRAO.has("lanterna"))
	_check("o botão LANTERNA tem raio e rótulo no toque", ControlesToque.RAIO_BOTAO.has("lanterna")
		and ControlesToque.ROTULO_BOTAO.get("lanterna", "") == "LANTERNA")


## A lanterna fica presa à arma, embaixo do cano (abaixo e um pouco atrás da boca), na pistola e no SCAR; o soco não tem.
## O foco é de luz forte e estreita, sem sombra, e o feixe tem a franja amarela.
func _testa_posicao_e_luz(p) -> void:
	var j: Jogador = p.jogador
	var lan: Lanterna = j.lanterna
	_check("o jogador tem a lanterna, presa ao modelo da arma", lan != null and lan.get_parent() == j._arma_visual)
	j.pegar_arma(&"pistola")
	j._atualizar_modelo()
	var ponta: Vector3 = Jogador.MODELOS_ARMA[&"pistola"]["ponta"]
	_check("na pistola, a lanterna aparece embaixo do cano", lan.visible and lan.position.y < ponta.y,
		"y %.3f, boca %.3f" % [lan.position.y, ponta.y])
	_check("na pistola, a lanterna fica um pouco atrás da boca, no mesmo eixo", lan.position.z > ponta.z
		and absf(lan.position.x - ponta.x) < 0.001, str(lan.position))
	j.pegar_arma(&"scar")
	j._atualizar_modelo()
	var ponta_scar: Vector3 = Jogador.MODELOS_ARMA[&"scar"]["ponta"]
	_check("no SCAR, a lanterna aparece embaixo do cano", lan.visible and lan.position.y < ponta_scar.y
		and lan.position.z > ponta_scar.z, str(lan.position))
	j.pegar_arma(&"soco")
	j._atualizar_modelo()
	_check("no soco, não há lanterna", not lan.visible and not lan.foco.is_visible_in_tree())
	j.pegar_arma(&"pistola")
	j._atualizar_modelo()
	_check("começa apagada: o foco e o feixe estão desligados", not j.lanterna_ligada and not lan.ligada
		and not lan.foco.visible and not lan.feixe.visible)
	_check("o foco é forte e estreito, sem sombra", not lan.foco.shadow_enabled and lan.foco.spot_angle <= 15.0
		and lan.foco.light_energy >= 5.0 and lan.foco.spot_range >= 15.0,
		"ângulo %.1f, energia %.1f, alcance %.1f" % [lan.foco.spot_angle, lan.foco.light_energy, lan.foco.spot_range])
	var franja: Color = (lan.feixe.material_override as ShaderMaterial).get_shader_parameter("cor_franja")
	_check("o feixe tem a franja amarela na borda", franja.g < 0.85 and franja.b < 0.5, str(franja))
	_check("o foco tem o recorte amarelado na borda (projetor)", lan.foco.light_projector != null)


## A tecla F está na ação "lanterna" e a ação acende e apaga; o aviso LANTERNA da câmera corporal segue a lanterna.
func _testa_tecla_e_aviso(p) -> void:
	var j: Jogador = p.jogador
	var lan: Lanterna = j.lanterna
	_check("a ação lanterna está na tecla F", InputMap.has_action(&"lanterna") and _tem_tecla(&"lanterna", KEY_F))
	j.alternar_lanterna()
	_check("alternar acende o foco e o feixe", j.lanterna_ligada and lan.ligada and lan.foco.visible and lan.feixe.visible)
	j.alternar_lanterna()
	_check("alternar de novo apaga", not j.lanterna_ligada and not lan.ligada and not lan.foco.visible)
	# a tecla (e o botão do toque) chega ao jogador como ação, lida no quadro de física
	j.set_physics_process(true)
	var ev := InputEventAction.new()
	ev.action = &"lanterna"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _fisica(2)
	_check("a ação da tecla acende a lanterna no quadro de física", j.lanterna_ligada)
	ev.pressed = false
	Input.parse_input_event(ev)
	await _fisica(2)
	j.set_physics_process(false)
	p._process(0.0)
	_check("com a lanterna acesa, o aviso LANTERNA aparece na câmera corporal", p.bodycam._aviso_lanterna.visible)
	j.alternar_lanterna()
	p._process(0.0)
	_check("apagada, o aviso LANTERNA some", not p.bodycam._aviso_lanterna.visible)


## Morrer apaga a lanterna e não deixa acendê-la; reviver a deixa apagada.
func _testa_morte(p) -> void:
	var j: Jogador = p.jogador
	var lan: Lanterna = j.lanterna
	j.alternar_lanterna()
	_check("antes de morrer, a lanterna está acesa", j.lanterna_ligada and lan.foco.visible)
	j.tomar_dano(999.0, false, null, "Pistola")
	_check("morrer apaga a lanterna", not j.lanterna_ligada and not lan.foco.visible)
	j.alternar_lanterna()
	_check("morto, a lanterna não acende", not j.lanterna_ligada)
	j.reviver(Vector3(0.0, Iluminacao.ALTURA_PISO, 0.0), 0.0)
	_check("reviver deixa a lanterna apagada", not j.lanterna_ligada and not lan.foco.visible)


func _tem_tecla(acao: StringName, codigo: int) -> bool:
	for ev in InputMap.action_get_events(acao):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == codigo:
			return true
	return false

extends SceneTree
## Teste (headless) do lobby, a tela de entrada: o projeto abre nele; o soldado fica parado, na pose de repouso do modelo e
## sem arma; o arrasto, por toque ou por mouse, gira o soldado; e o COMEÇAR está ligado à ida para a linha de frente.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check("o projeto abre o lobby", ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/lobby.tscn")

	var lobby := (load("res://scenes/lobby.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(lobby)
	await process_frame
	await process_frame

	var militar := lobby.find_child("Militar", true, false) as Node3D
	var ap := lobby.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check("o soldado está na pose de repouso", militar != null and ap != null and ap.current_animation == "Mark_Idle_Pose",
			"animação: %s" % (ap.current_animation if ap != null else "-"))
	## Sem arma: não há o rig da SCAR na cena, só o esqueleto do militar.
	_check("a SCAR não está na cena", lobby.find_child("FP_ScarH", true, false) == null
			and lobby.find_children("*", "Skeleton3D", true, false).size() == 1)

	var pivo := lobby.get_node("Personagem") as Node3D
	var sensibilidade: float = (lobby.get_script() as Script).get_script_constant_map()["SENSIBILIDADE"]

	var antes := pivo.rotation.y
	lobby.girar(100.0)
	_check("girar gira o soldado pela sensibilidade", absf(pivo.rotation.y - antes - 100.0 * sensibilidade) < 0.0001)

	## Os eventos vão direto ao tratador: a janela do teste tem outra escala de tela, e o Godot converte o arrasto por ela.
	var toque := InputEventScreenDrag.new()
	toque.relative = Vector2(-120.0, 0.0)
	antes = pivo.rotation.y
	lobby._unhandled_input(toque)
	_check("o arrasto na tela gira o soldado", absf(pivo.rotation.y - antes + 120.0 * sensibilidade) < 0.0001,
			"giro: %.3f rad" % (pivo.rotation.y - antes))

	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(60.0, 0.0)
	mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
	antes = pivo.rotation.y
	lobby._unhandled_input(mouse)
	_check("o arrasto do mouse com o botão esquerdo gira o soldado", absf(pivo.rotation.y - antes - 60.0 * sensibilidade) < 0.0001)

	var sem_botao := InputEventMouseMotion.new()
	sem_botao.relative = Vector2(60.0, 0.0)
	sem_botao.button_mask = 0
	antes = pivo.rotation.y
	lobby._unhandled_input(sem_botao)
	_check("o mouse sem botão não gira o soldado", is_equal_approx(pivo.rotation.y, antes))

	var botoes := lobby.find_children("*", "TextureButton", true, false)
	var comecar: TextureButton = null
	for b in botoes:
		if (b as TextureButton).texture_normal != null and (b as TextureButton).texture_normal.resource_path.ends_with("botao_comecar.png"):
			comecar = b as TextureButton
	_check("o COMEÇAR existe", comecar != null)
	if comecar != null:
		_check("o COMEÇAR leva ao lobby para a linha de frente",
				comecar.pressed.is_connected(Callable(lobby, "comecar")) and ResourceLoader.exists("res://scenes/linha_de_frente.tscn"))

	var marca := false
	for r in lobby.find_children("*", "TextureRect", true, false):
		var tr := r as TextureRect
		if tr.texture != null and tr.texture.resource_path.ends_with("logo_bodyframe.png"):
			marca = true
	_check("a marca BODYFRAME aparece", marca)
	_check("o botão de ajustes aparece", botoes.size() == 2, "botões: %d" % botoes.size())

	print("FALHAS: %d" % _falhas)
	quit(0 if _falhas == 0 else 1)

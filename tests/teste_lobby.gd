extends SceneTree
## Teste (headless) do lobby, a tela de entrada: o projeto abre nele; o soldado segura a SCAR-H como fuzil, com as duas mãos
## nos punhos do rig da própria arma (com as texturas do jogo, sem os braços de primeira pessoa); o arrasto, por toque ou
## por mouse, gira o soldado; e o COMEÇAR está ligado à ida para a linha de frente.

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
	_check("o soldado está na pose de mira", militar != null and ap != null and ap.current_animation == "corpo/mirar_parado",
			"animação: %s" % (ap.current_animation if ap != null else "-"))

	var arma := lobby.find_child("FP_ScarH", true, false) as Node3D
	_check("a SCAR-H entra na cena", arma != null)
	if arma != null:
		var fps := arma.find_children("FPS_Hands", "MeshInstance3D", true, false)
		var braços_visiveis := 0
		for m in fps:
			if (m as MeshInstance3D).visible:
				braços_visiveis += 1
		_check("os braços de primeira pessoa da SCAR saem", fps.size() > 0 and braços_visiveis == 0, "malhas: %d" % fps.size())
		var corpo_do_pente := arma.find_child("BODY_MAG", true, false) as MeshInstance3D
		_check("a SCAR-H leva as texturas do jogo", corpo_do_pente != null and corpo_do_pente.get_surface_override_material(0) != null)

	var esqueleto: Skeleton3D = null
	if militar != null:
		esqueleto = militar.find_child("Skeleton3D", true, false) as Skeleton3D
	## As mãos do militar vão para os punhos do rig da própria SCAR (o rig que a segura em posição de fuzil).
	if esqueleto != null and arma != null:
		var rig_arma := arma.find_child("Skeleton3D", true, false) as Skeleton3D
		var pares := {"R": ["CC_Base_R_Hand_081", "hand.R"], "L": ["CC_Base_L_Hand_055", "hand.L"]}
		for lado in pares:
			var mao_militar := (esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(pares[lado][0]))).origin
			var mao_arma := (rig_arma.global_transform * rig_arma.get_bone_global_pose(rig_arma.find_bone(pares[lado][1]))).origin
			var distancia := mao_militar.distance_to(mao_arma)
			_check("a mão %s do soldado segura a SCAR no punho do rig" % ("direita" if lado == "R" else "esquerda"),
					distancia < 0.03, "distância: %.3f m" % distancia)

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

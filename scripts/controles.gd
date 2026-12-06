class_name Controles
extends RefCounted
## Teclas do jogo, registradas em código para o projeto não depender de editar o project.godot à mão.

static var _registrado := false


static func registrar() -> void:
	if _registrado:
		return
	_registrado = true
	_tecla(&"andar_frente", KEY_W)
	_tecla(&"andar_tras", KEY_S)
	_tecla(&"andar_esq", KEY_A)
	_tecla(&"andar_dir", KEY_D)
	# o analógico do toque já tem a sua zona morta (LIMIAR_JOYSTICK, em toque.gd); a do Godot (0,2) comeria os
	# empurrões leves, que são os de andar devagar
	for nome in [&"andar_frente", &"andar_tras", &"andar_esq", &"andar_dir"]:
		InputMap.action_set_deadzone(nome, 0.0)
	_tecla(&"pular", KEY_SPACE)
	_tecla(&"agachar", KEY_CTRL)
	# SHIFT segura correr (força 1); no toque, a força do empurrão do analógico vai nessa mesma ação (ver toque.gd)
	_tecla(&"correr", KEY_SHIFT)
	_tecla(&"recarregar", KEY_R)
	_tecla(&"comprar", KEY_B)
	_tecla(&"visao_noturna", KEY_N)
	_tecla(&"lanterna", KEY_F)
	_tecla(&"sair", KEY_ESCAPE)
	_botao(&"atirar", MOUSE_BUTTON_LEFT)
	_botao(&"mirar", MOUSE_BUTTON_RIGHT)
	for i in 3:
		_tecla(StringName("compra_%d" % (i + 1)), KEY_1 + i)


static func _tecla(nome: StringName, codigo: int) -> void:
	if not InputMap.has_action(nome):
		InputMap.add_action(nome)
	var ev := InputEventKey.new()
	ev.physical_keycode = codigo as Key
	InputMap.action_add_event(nome, ev)


static func _botao(nome: StringName, botao: MouseButton) -> void:
	if not InputMap.has_action(nome):
		InputMap.add_action(nome)
	var ev := InputEventMouseButton.new()
	ev.button_index = botao
	InputMap.action_add_event(nome, ev)

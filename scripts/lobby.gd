extends Node3D
## O lobby: a tela de entrada do jogo. No meio, o soldado (o militar inteiro, o mesmo dos bots) parado, que gira com o
## arrasto. Em volta, a marca BODYFRAME (canto superior esquerdo), o botão de ajustes (superior direito) e o COMEÇAR (inferior
## direito), que leva à linha de frente.

const CENA_JOGO := "res://scenes/linha_de_frente.tscn"
const ARTE := "res://assets/ui/lobby/"
## A pose de repouso do militar, a que vem no próprio modelo.
const POSE := "Mark_Idle_Pose"
## Radianos de giro por pixel de arrasto.
const SENSIBILIDADE := 0.008
## O giro com que o soldado aparece: de três quartos para a câmera.
const GIRO_INICIAL := 0.5

## A câmera fica na frente do militar, de onde ele olha para -Z.
const CAMERA_POSICAO := Vector3(0.0, 1.08, -4.3)
const CAMERA_OLHAR := Vector3(0.0, 0.97, 0.0)

var _pivo: Node3D
var _militar: Node3D


func _ready() -> void:
	_montar_cenario()
	_montar_personagem()
	_montar_interface()


## Arrasto (toque ou mouse com o botão esquerdo) gira o soldado. O que a interface não usa chega aqui.
func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventScreenDrag:
		girar((evento as InputEventScreenDrag).relative.x)
	elif evento is InputEventMouseMotion and ((evento as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		girar((evento as InputEventMouseMotion).relative.x)


## Gira o soldado por um deslocamento horizontal em pixels. Não tem limite: dá para girar as voltas que quiser.
func girar(dx: float) -> void:
	_pivo.rotation.y += dx * SENSIBILIDADE


## Vai para a linha de frente.
func comecar() -> void:
	get_tree().change_scene_to_file(CENA_JOGO)


func _montar_cenario() -> void:
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.045, 0.05, 0.058)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.5, 0.53, 0.58)
	ambiente.ambient_light_energy = 0.35
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	add_child(mundo)

	var camera := Camera3D.new()
	camera.fov = 30.0
	add_child(camera)
	camera.position = CAMERA_POSICAO
	camera.look_at(CAMERA_OLHAR)
	camera.current = true

	var chave := DirectionalLight3D.new()
	chave.light_energy = 1.8
	chave.shadow_enabled = true
	add_child(chave)
	chave.look_at_from_position(Vector3(-2.5, 3.5, -3.0), Vector3(0.0, 0.9, 0.0))

	var contraluz := DirectionalLight3D.new()
	contraluz.light_energy = 0.9
	contraluz.light_color = Color(0.75, 0.85, 1.0)
	add_child(contraluz)
	contraluz.look_at_from_position(Vector3(2.2, 2.4, 3.2), Vector3(0.0, 1.0, 0.0))

	var disco := MeshInstance3D.new()
	var malha := CylinderMesh.new()
	malha.top_radius = 1.0
	malha.bottom_radius = 1.0
	malha.height = 0.04
	disco.mesh = malha
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.11, 0.115, 0.125)
	material.metallic = 0.4
	material.roughness = 0.45
	disco.material_override = material
	disco.position = Vector3(0.0, -0.02, 0.0)
	add_child(disco)


func _montar_personagem() -> void:
	_pivo = Node3D.new()
	_pivo.name = "Personagem"
	_pivo.position = Vector3(0.0, Soldado.ALTURA_INTEIRO * 0.5, 0.0)
	_pivo.rotation.y = GIRO_INICIAL
	add_child(_pivo)

	_militar = Soldado.criar_inteiro(Soldado.ALTURA_INTEIRO)
	_pivo.add_child(_militar)
	var ap := _militar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.play(POSE)
	ap.seek(0.0, true)


func _montar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)

	var logo := TextureRect.new()
	logo.texture = load(ARTE + "logo_bodyframe.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.position = Vector2(20.0, 18.0)
	logo.size = Vector2(520.0, 104.0)
	camada.add_child(logo)

	var engrenagem := TextureButton.new()
	engrenagem.texture_normal = load(ARTE + "botao_engrenagem.png")
	engrenagem.ignore_texture_size = true
	engrenagem.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	engrenagem.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	engrenagem.offset_left = -114.0
	engrenagem.offset_top = 11.0
	engrenagem.offset_right = -18.0
	engrenagem.offset_bottom = 107.0
	camada.add_child(engrenagem)

	var botao_comecar := TextureButton.new()
	botao_comecar.texture_normal = load(ARTE + "botao_comecar.png")
	botao_comecar.ignore_texture_size = true
	botao_comecar.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	botao_comecar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	botao_comecar.offset_left = -485.0
	botao_comecar.offset_top = -160.0
	botao_comecar.offset_right = -13.0
	botao_comecar.offset_bottom = -18.0
	botao_comecar.pressed.connect(comecar)
	camada.add_child(botao_comecar)

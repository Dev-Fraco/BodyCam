extends Node3D
## O lobby: a tela de entrada do jogo. No meio, o soldado (o militar inteiro, o mesmo dos bots) segura a SCAR-H como um
## fuzil e gira com o arrasto. Em volta, a marca BODYFRAME (canto superior esquerdo), o botão de ajustes (superior direito)
## e o COMEÇAR (inferior direito), que leva à linha de frente.
##
## A pose de fuzil não vem de uma animação: as bibliotecas livres que o projeto tem (a UAL) só trazem pistola e espada. A
## SCAR traz o próprio rig de primeira pessoa, com as mãos e os cotovelos já no lugar de quem a segura. Desse rig saem, em
## relação à arma, o punho direito, o esquerdo e os dois cotovelos. A arma é posta na frente do peito, com o punho direito
## em PUNHO_DIREITO, e os braços do militar são resolvidos a cada quadro por cinemática inversa, de dois ossos cada um.

const CENA_JOGO := "res://scenes/linha_de_frente.tscn"
const ARTE := "res://assets/ui/lobby/"
## A pose base do militar. Os braços são resolvidos por cima dela, então ela só importa para as pernas e o tronco.
const POSE := "corpo/mirar_parado"
const ARMA := &"scar"
## Radianos de giro por pixel de arrasto.
const SENSIBILIDADE := 0.008
## O giro com que o soldado aparece: de três quartos para a câmera, para a SCAR se ver na primeira olhada.
const GIRO_INICIAL := 0.5

## A câmera fica na frente do militar, de onde ele olha para -Z.
const CAMERA_POSICAO := Vector3(0.0, 1.08, -4.3)
const CAMERA_OLHAR := Vector3(0.0, 0.97, 0.0)
## Onde fica o pulso direito (o do punho da arma), no espaço do pivô do soldado: à direita, na altura do peito e à
## frente dele. Com a coronha no ombro, esse é o ponto que segura a arma; o pulso esquerdo vai para o guarda-mão sozinho.
const PUNHO_DIREITO := Vector3(0.14, 0.33, -0.36)
## Os ossos de cada braço, do militar (CC_Base_*) e da SCAR (o rig de primeira pessoa): ombro, cotovelo e pulso.
const OSSOS_MILITAR := {
	"R": ["CC_Base_R_Upperarm_074", "CC_Base_R_Forearm_077", "CC_Base_R_Hand_081"],
	"L": ["CC_Base_L_Upperarm_050", "CC_Base_L_Forearm_051", "CC_Base_L_Hand_055"],
}
const OSSOS_ARMA := {
	"R": ["upper_arm.R", "forearm.R", "hand.R"],
	"L": ["upper_arm.L", "forearm.L", "hand.L"],
}

var _pivo: Node3D
var _militar: Node3D
var _ap: AnimationPlayer
var _sk_militar: Skeleton3D
var _ossos_militar := {}
var _arma: Node3D
var _sk_arma: Skeleton3D
## Do rig da arma, em coordenadas da própria arma: o pulso de cada lado (com a rotação da mão) e o cotovelo.
var _pulso_na_arma := {}
var _cotovelo_na_arma := {}


func _ready() -> void:
	_montar_cenario()
	_montar_personagem()
	_montar_arma()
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


## Resolve os braços a cada quadro: cada mão vai para o seu ponto da arma, com o cotovelo na direção que ele tem na SCAR.
func _process(_delta: float) -> void:
	if _arma == null:
		return
	var arma := _arma.global_transform
	for lado in OSSOS_MILITAR:
		var pulso: Transform3D = _pulso_na_arma[lado]
		_braco(lado, arma * pulso.origin, arma.basis * pulso.basis, arma * (_cotovelo_na_arma[lado] as Vector3))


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
	_sk_militar = _militar.find_child("Skeleton3D", true, false) as Skeleton3D
	_ap = _militar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_ap.add_animation_library("corpo", load(Soldado.ANIMACOES_CORPO) as AnimationLibrary)
	_ap.play(POSE)
	_ap.seek(0.0, true)
	for lado in OSSOS_MILITAR:
		_ossos_militar[lado] = _indices(_sk_militar, OSSOS_MILITAR[lado])


## A SCAR-H, com a mesma escala, giro e texturas que o jogo usa (ver Jogador.MODELOS_ARMA). Os braços de primeira pessoa
## saem: o militar tem os seus. Os pontos do rig da arma são medidos em relação à própria arma, e a arma é posta de modo que
## o pulso direito fique em PUNHO_DIREITO.
func _montar_arma() -> void:
	var cfg: Dictionary = Jogador.MODELOS_ARMA[ARMA]
	_arma = (load(cfg["cena"]) as PackedScene).instantiate() as Node3D
	_arma.scale = Vector3.ONE * float(cfg["escala"])
	_arma.rotation.y = float(cfg["giro"])
	Jogador._aplicar_texturas(_arma, cfg["texturas"])
	for braco in _arma.find_children("FPS_Hands", "MeshInstance3D", true, false):
		(braco as MeshInstance3D).visible = false
	_pivo.add_child(_arma)

	_sk_arma = _arma.find_child("Skeleton3D", true, false) as Skeleton3D
	var sobre_arma := _arma.global_transform.affine_inverse()
	for lado in OSSOS_ARMA:
		var ossos := _indices(_sk_arma, OSSOS_ARMA[lado])
		var pulso := sobre_arma * (_sk_arma.global_transform * _sk_arma.get_bone_global_pose(ossos[2]))
		_pulso_na_arma[lado] = Transform3D(pulso.basis.orthonormalized(), pulso.origin)
		_cotovelo_na_arma[lado] = (sobre_arma * (_sk_arma.global_transform * _sk_arma.get_bone_global_pose(ossos[1]))).origin
	var direito: Transform3D = _pulso_na_arma["R"]
	_arma.position = PUNHO_DIREITO - _arma.transform.basis * direito.origin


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


## Resolve um braço por cinemática inversa de dois ossos: o ombro fica onde está, a mão vai para `alvo` com a rotação
## `base_mao`, e o cotovelo fica no plano que passa pelo ombro, pelo alvo e pelo `polo`. Os três ossos recebem a pose
## global calculada, e o resto da cadeia (os dedos) segue a mão.
func _braco(lado: String, alvo: Vector3, base_mao: Basis, polo: Vector3) -> void:
	var sk := _sk_militar
	var ids: Array = _ossos_militar[lado]
	var ombro := (sk.global_transform * sk.get_bone_global_pose(ids[0])).origin
	var cotovelo_repouso := (sk.global_transform * sk.get_bone_global_pose(ids[1])).origin
	var pulso_repouso := (sk.global_transform * sk.get_bone_global_pose(ids[2])).origin
	var l1 := ombro.distance_to(cotovelo_repouso)
	var l2 := cotovelo_repouso.distance_to(pulso_repouso)

	var distancia := clampf(ombro.distance_to(alvo), 0.0001, (l1 + l2) * 0.9999)
	var direcao := (alvo - ombro).normalized()
	var a := (l1 * l1 - l2 * l2 + distancia * distancia) / (2.0 * distancia)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var para_polo := polo - ombro
	var lateral := (para_polo - direcao * para_polo.dot(direcao)).normalized()
	var cotovelo := ombro + direcao * a + lateral * h

	var y1 := (cotovelo - ombro).normalized()
	var z1 := (lateral - y1 * lateral.dot(y1)).normalized()
	var y2 := (alvo - cotovelo).normalized()
	var z2 := (lateral - y2 * lateral.dot(y2)).normalized()

	_pose_global(ids[0], Transform3D(Basis(y1.cross(z1), y1, z1), ombro))
	_pose_global(ids[1], Transform3D(Basis(y2.cross(z2), y2, z2), cotovelo))
	_pose_global(ids[2], Transform3D(base_mao.orthonormalized(), alvo))


## Põe a pose global (no mundo) de um osso do militar, como override do esqueleto. Tira a escala do esqueleto (o modelo vem
## em centímetros), porque a pose do osso é só rotação e posição.
func _pose_global(osso: int, mundo: Transform3D) -> void:
	var sg := _sk_militar.global_transform
	var rotacao := sg.basis.orthonormalized()
	var pose := Transform3D(rotacao.inverse() * mundo.basis, sg.affine_inverse() * mundo.origin)
	_sk_militar.set_bone_global_pose_override(osso, pose, 1.0, false)


static func _indices(sk: Skeleton3D, nomes: Array) -> Array:
	var ids := []
	for nome in nomes:
		ids.append(sk.find_bone(nome))
	return ids

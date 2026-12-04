class_name Jogador
extends Combatente
## O jogador: a câmera é o corpo dele, na altura dos olhos. Anda, agacha, pula, mira, atira e recarrega.
## O filtro e o HUD ficam na BodycamVisual; aqui só existe o que a câmera vê.

const VELOCIDADE_ANDAR := 3.4
const VELOCIDADE_CORRER := 5.8
const VELOCIDADE_AGACHADO := 1.6
const IMPULSO_PULO := 4.8
const SENSIBILIDADE := 0.0022
const OLHOS_EM_PE := 1.65
const OLHOS_AGACHADO := 1.05
const FOV_NORMAL := 72.0
const FOV_MIRA := 48.0
const LIMITE_OLHAR := 1.45
const POSICAO_ARMA := Vector3(0.22, -0.2, -0.42)
const POSICAO_MIRA := Vector3(0.0, -0.12, -0.3)

signal acertou(na_cabeca: bool)

var olhos: Node3D
var camera: Camera3D
var mirando := false
var _tempo := 0.0
var _passo := 0.0
var _tremor := 0.0
var _segurava_tiro := false
var _luz_cano_t := 0.0
var _recuo_visual := 0.0
var _arma_visual: Node3D
var _luz_cano: OmniLight3D
var _som: AudioStreamPlayer3D


func _ready() -> void:
	super._ready()
	olhos = Node3D.new()
	olhos.position.y = OLHOS_EM_PE
	add_child(olhos)
	camera = Camera3D.new()
	camera.fov = FOV_NORMAL
	camera.near = 0.04
	olhos.add_child(camera)
	camera.make_current()
	corpo.visible = false
	_arma_visual = _montar_arma()
	camera.add_child(_arma_visual)
	_luz_cano = OmniLight3D.new()
	_luz_cano.light_color = Color(1.0, 0.75, 0.4)
	_luz_cano.omni_range = 4.0
	_luz_cano.light_energy = 0.0
	_luz_cano.position = Vector3(0.0, 0.0, -0.45)
	_arma_visual.add_child(_luz_cano)
	_som = AudioStreamPlayer3D.new()
	_som.stream = Sons.tiro()
	camera.add_child(_som)


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mov := evento as InputEventMouseMotion
		girar(mov.relative.x, mov.relative.y)


## Gira o olhar por um deslocamento em pixels. Serve ao mouse e ao arrasto na tela (que tem a sua própria sensibilidade).
func girar(dx: float, dy: float) -> void:
	rotation.y -= dx * SENSIBILIDADE
	olhos.rotation.x = clampf(olhos.rotation.x - dy * SENSIBILIDADE, -LIMITE_OLHAR, LIMITE_OLHAR)


func _physics_process(delta: float) -> void:
	_tempo += delta
	if vivo:
		agachado = Input.is_action_pressed(&"agachar")
		mirando = Input.is_action_pressed(&"mirar")
		definir_altura(lerpf(altura, ALTURA_AGACHADO if agachado else ALTURA_EM_PE, minf(1.0, 12.0 * delta)))
		olhos.position.y = lerpf(olhos.position.y, OLHOS_AGACHADO if agachado else OLHOS_EM_PE, minf(1.0, 12.0 * delta))
		_mover(delta)
		_atirar_se_preciso()
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		aplicar_gravidade(delta)
		move_and_slide()
	_atualizar_visual(delta)


func velocidade_relativa() -> float:
	return clampf(Vector2(velocity.x, velocity.z).length() / VELOCIDADE_CORRER, 0.0, 1.0)


## Abertura da mira agora (rad): é o que o HUD mostra como cruz.
func abertura_mira() -> float:
	return arma.dispersao(velocidade_relativa(), agachado, mirando)


func reviver(posicao: Vector3, yaw: float) -> void:
	super.reviver(posicao, yaw)
	olhos.position.y = OLHOS_EM_PE
	olhos.rotation = Vector3.ZERO
	camera.fov = FOV_NORMAL
	corpo.visible = false
	_arma_visual.visible = true
	_recuo_visual = 0.0
	_tremor = 0.0


func _morrer(atacante: Combatente, arma_nome: String, na_cabeca: bool) -> void:
	super._morrer(atacante, arma_nome, na_cabeca)
	_arma_visual.visible = false


func _mover(delta: float) -> void:
	var entrada := Vector2.ZERO
	if liberado:
		entrada = Input.get_vector(&"andar_esq", &"andar_dir", &"andar_frente", &"andar_tras")
	var direcao: Vector3 = global_transform.basis * Vector3(entrada.x, 0.0, entrada.y)
	direcao.y = 0.0
	var veloc := VELOCIDADE_ANDAR
	if agachado:
		veloc = VELOCIDADE_AGACHADO
	elif mirando:
		veloc = VELOCIDADE_ANDAR * 0.65
	elif entrada.length() > 0.1 and Input.is_action_pressed(&"correr"):
		veloc = VELOCIDADE_CORRER
	var alvo_h := Vector3.ZERO
	if direcao.length() > 0.001:
		alvo_h = direcao.normalized() * veloc
	var k: float = minf(1.0, (14.0 if is_on_floor() else 2.5) * delta)
	velocity.x = lerpf(velocity.x, alvo_h.x, k)
	velocity.z = lerpf(velocity.z, alvo_h.z, k)
	if liberado and is_on_floor() and not agachado and Input.is_action_just_pressed(&"pular"):
		velocity.y = IMPULSO_PULO
	aplicar_gravidade(delta)
	move_and_slide()


func _atirar_se_preciso() -> void:
	var segurando: bool = liberado and Input.is_action_pressed(&"atirar")
	var quer: bool = segurando if arma.auto else (segurando and not _segurava_tiro)
	_segurava_tiro = segurando
	if quer:
		disparar()
	elif not segurando:
		arma.parar()
	if liberado and Input.is_action_just_pressed(&"recarregar"):
		arma.iniciar_recarga(_tempo)
	arma.concluir_recarga(_tempo)


func disparar() -> void:
	if not arma.pode_atirar(_tempo):
		return
	var disp: float = arma.dispersao(velocidade_relativa(), agachado, mirando)
	var origem: Vector3 = camera.global_position
	var desvio := Vector3(randf_range(-disp, disp), randf_range(-disp, disp), -1.0)
	var direcao: Vector3 = (camera.global_transform.basis * desvio).normalized()
	var recuo: Vector2 = arma.registrar_tiro(_tempo)
	olhos.rotation.x = clampf(olhos.rotation.x - recuo.x, -LIMITE_OLHAR, LIMITE_OLHAR)
	rotation.y += recuo.y
	_tremor = minf(1.0, _tremor + 0.6)
	_recuo_visual = 1.0
	_luz_cano_t = 0.05
	_som.play()
	var r: Dictionary = Balistica.atirar(self, origem, direcao)
	var alvo: Variant = r["alvo"]
	if alvo is Combatente:
		var na_cabeca: bool = bool(r["cabeca"])
		(alvo as Combatente).tomar_dano(arma.dano, na_cabeca, self, arma.nome)
		acertou.emit(na_cabeca)


func _atualizar_visual(delta: float) -> void:
	var rapidez: float = velocidade_relativa()
	if is_on_floor() and rapidez > 0.05:
		_passo += delta * (5.0 + 5.0 * rapidez)
	_tremor = maxf(0.0, _tremor - delta * 5.0)
	_recuo_visual = lerpf(_recuo_visual, 0.0, minf(1.0, 14.0 * delta))
	_luz_cano_t = maxf(0.0, _luz_cano_t - delta)
	_luz_cano.light_energy = 3.0 if _luz_cano_t > 0.0 else 0.0
	# câmera corporal: a mão e o peito tremem de leve, mais andando, e sacodem com o tiro
	var agitacao: float = 0.0015 + 0.0035 * rapidez
	camera.rotation = Vector3(
		sin(_tempo * 1.7) * agitacao + randf_range(-1.0, 1.0) * _tremor * 0.02,
		sin(_tempo * 1.1) * agitacao,
		sin(_tempo * 0.9) * agitacao * 0.6 + randf_range(-1.0, 1.0) * _tremor * 0.03)
	camera.position = Vector3(0.0, sin(_passo * 2.0) * 0.022 * rapidez, 0.0)
	camera.fov = lerpf(camera.fov, FOV_MIRA if mirando else FOV_NORMAL, minf(1.0, 10.0 * delta))
	var alvo_arma: Vector3 = POSICAO_MIRA if mirando else POSICAO_ARMA
	var balanco := Vector3(sin(_passo) * 0.006 * rapidez, absf(sin(_passo)) * -0.006 * rapidez, 0.0)
	var destino: Vector3 = alvo_arma + balanco + Vector3(0.0, 0.0, _recuo_visual * 0.06)
	_arma_visual.position = _arma_visual.position.lerp(destino, minf(1.0, 16.0 * delta))
	_arma_visual.rotation.x = _recuo_visual * 0.12


func _montar_arma() -> Node3D:
	var raiz := Node3D.new()
	raiz.position = POSICAO_ARMA
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.12, 0.12, 0.13)
	metal.metallic = 0.7
	metal.roughness = 0.35
	var polimero := StandardMaterial3D.new()
	polimero.albedo_color = Color(0.09, 0.08, 0.07)
	polimero.roughness = 0.75
	_peca(raiz, Vector3(0.055, 0.085, 0.26), Vector3.ZERO, metal)
	_peca(raiz, Vector3(0.02, 0.02, 0.22), Vector3(0.0, 0.012, -0.22), metal)
	_peca(raiz, Vector3(0.035, 0.12, 0.045), Vector3(0.0, -0.1, -0.04), polimero)
	_peca(raiz, Vector3(0.045, 0.075, 0.16), Vector3(0.0, -0.01, 0.2), polimero)
	_peca(raiz, Vector3(0.03, 0.05, 0.08), Vector3(0.0, -0.06, 0.1), polimero)
	return raiz


static func _peca(pai: Node3D, tamanho: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	mi.mesh = caixa
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)

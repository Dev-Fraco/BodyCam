class_name Jogador
extends Combatente
## O jogador: a câmera é o corpo dele, na altura dos olhos. Anda, agacha, pula, mira, atira e recarrega.
## Tem passos (curtos e lentos agachado ou mirando; longos ao correr), balanço da câmera, afundamento no pouso e som
## de tiro, recarga e passo, conforme a arma e o piso. O filtro e o HUD ficam na BodycamVisual.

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
## Comprimento do passo (m): curto e lento agachado ou mirando; normal andando; longo correndo.
const PASSO_TATICO := 0.55
const PASSO_ANDAR := 0.95
const PASSO_CORRIDA := 1.5
## Modelos de arma (Poly Haven, CC0, em escala real). Giro de PI/2 põe o cano para a frente (-Z).
## "ponta" é onde a luz do cano acende. Arma sem modelo usa a peça de caixa.
const MODELOS_ARMA := {
	&"pistola": {"cena": "res://assets/modelos/service_pistol/service_pistol_1k.gltf", "giro": PI * 0.5, "ponta": Vector3(0.0, 0.0, -0.2)},
	&"rifle": {"cena": "res://assets/modelos/bolt_action_rifle_7_62/bolt_action_rifle_7_62_1k.gltf", "giro": PI * 0.5, "ponta": Vector3(0.0, 0.0, -0.62)},
}

signal acertou(na_cabeca: bool)

var olhos: Node3D
var camera: Camera3D
var mirando := false
## Passos dados desde o início (o teste confere) e o piso do último passo.
var passos_dados := 0
var superficie := "concreto"
var _tempo := 0.0
var _ciclo := 0.0
var _movimento := 0.0
var _intensidade := 0.0
var _queda := 0.0
var _afundamento := 0.0
var _tremor := 0.0
var _segurava_tiro := false
var _luz_cano_t := 0.0
var _recuo_visual := 0.0
var _arma_visual: Node3D
var _modelo_id: StringName = &""
var _luz_cano: OmniLight3D
var _som_tiro: AudioStreamPlayer3D
var _som_mecanico: AudioStreamPlayer
var _som_passo: AudioStreamPlayer


func _ready() -> void:
	super._ready()
	Sons.preparar()
	olhos = Node3D.new()
	olhos.position.y = OLHOS_EM_PE
	add_child(olhos)
	camera = Camera3D.new()
	camera.fov = FOV_NORMAL
	camera.near = 0.04
	olhos.add_child(camera)
	camera.make_current()
	corpo.visible = false
	_arma_visual = Node3D.new()
	_arma_visual.position = POSICAO_ARMA
	camera.add_child(_arma_visual)
	_luz_cano = OmniLight3D.new()
	_luz_cano.light_color = Color(1.0, 0.75, 0.4)
	_luz_cano.omni_range = 4.0
	_luz_cano.light_energy = 0.0
	_arma_visual.add_child(_luz_cano)
	_som_tiro = AudioStreamPlayer3D.new()
	camera.add_child(_som_tiro)
	_som_mecanico = AudioStreamPlayer.new()
	add_child(_som_mecanico)
	_som_passo = AudioStreamPlayer.new()
	add_child(_som_passo)
	_atualizar_modelo()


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
	_atualizar_modelo()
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
		if arma.iniciar_recarga(_tempo):
			_tocar(_som_mecanico, Sons.recarga_carregador())
	if arma.concluir_recarga(_tempo) and arma.id == &"rifle":
		# o fuzil fecha o ferrolho depois de carregar
		_tocar(_som_mecanico, Sons.recarga_ferrolho())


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
	_tocar(_som_tiro, Sons.tiro_rifle() if arma.id == &"rifle" else Sons.tiro_9mm())
	var r: Dictionary = Balistica.atirar(self, origem, direcao)
	var alvo: Variant = r["alvo"]
	if alvo is Combatente:
		var na_cabeca: bool = bool(r["cabeca"])
		(alvo as Combatente).tomar_dano(arma.dano, na_cabeca, self, arma.nome)
		acertou.emit(na_cabeca)


func _atualizar_visual(delta: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z).length()
	var no_chao := is_on_floor()
	var cuidado := agachado or mirando
	_intensidade = lerpf(_intensidade, clampf((horizontal - VELOCIDADE_ANDAR) / (VELOCIDADE_CORRER - VELOCIDADE_ANDAR), 0.0, 1.0), minf(1.0, 6.0 * delta))
	var movendo := clampf(horizontal / VELOCIDADE_ANDAR, 0.0, 1.0) if no_chao else 0.0
	_movimento = lerpf(_movimento, movendo, minf(1.0, 8.0 * delta))
	# passos: a distância andada no chão marca os passos; cada passo dá um som e uma batida do balanço
	if no_chao and horizontal > 0.2:
		var passo := PASSO_TATICO if cuidado else lerpf(PASSO_ANDAR, PASSO_CORRIDA, _intensidade)
		var antes := floorf(_ciclo)
		_ciclo += horizontal * delta / passo
		if floorf(_ciclo) != antes:
			_dar_passo()
	# pouso: quanto mais alto caiu, mais a câmera afunda e mais forte é o passo
	if no_chao:
		if _queda < -2.0:
			_afundamento = minf(0.09, -_queda * 0.02)
			_tocar(_som_passo, Sons.passo(_superficie_sob_pe(), randi() % Sons.PASSO_VARIANTES), -4.0)
		_queda = 0.0
	else:
		_queda = minf(_queda, velocity.y)
	_afundamento = lerpf(_afundamento, 0.0, minf(1.0, 6.0 * delta))
	_tremor = maxf(0.0, _tremor - delta * 5.0)
	_recuo_visual = lerpf(_recuo_visual, 0.0, minf(1.0, 14.0 * delta))
	_luz_cano_t = maxf(0.0, _luz_cano_t - delta)
	_luz_cano.light_energy = 3.0 if _luz_cano_t > 0.0 else 0.0
	# balanço do corpo: uma batida por passo. Andando com cuidado é pouco; correndo é forte, com rolagem
	var fase := _ciclo * PI
	var passada := cos(fase)
	var batida := absf(sin(fase))
	var cuidado_f := 0.45 if cuidado else 1.0
	var amp_v := _movimento * lerpf(0.012, 0.05, _intensidade) * cuidado_f
	var amp_h := _movimento * lerpf(0.004, 0.03, _intensidade) * cuidado_f
	var rolagem := _movimento * lerpf(0.002, 0.024, _intensidade) * cuidado_f
	# câmera corporal: a respiração ao parar, o balanço ao andar e os tremores do tiro
	var respiracao := 0.0015 + 0.0015 * _movimento
	camera.rotation = Vector3(
		sin(_tempo * 1.7) * respiracao + randf_range(-1.0, 1.0) * _tremor * 0.02,
		sin(_tempo * 1.1) * respiracao,
		passada * rolagem + sin(_tempo * 0.9) * respiracao * 0.6 + randf_range(-1.0, 1.0) * _tremor * 0.03)
	camera.position = Vector3(passada * amp_h, batida * amp_v - amp_v * 0.5 - _afundamento, 0.0)
	var fov_alvo := FOV_MIRA if mirando else FOV_NORMAL + 3.0 * _intensidade
	camera.fov = lerpf(camera.fov, fov_alvo, minf(1.0, 10.0 * delta))
	var alvo_arma: Vector3 = POSICAO_MIRA if mirando else POSICAO_ARMA
	var balanco := Vector3(passada * 0.010 * _movimento * (0.5 + 0.5 * _intensidade), batida * -0.012 * _movimento * (0.4 + 0.6 * _intensidade), 0.0)
	var destino: Vector3 = alvo_arma + balanco + Vector3(0.0, 0.0, _recuo_visual * 0.06)
	_arma_visual.position = _arma_visual.position.lerp(destino, minf(1.0, 16.0 * delta))
	_arma_visual.rotation = Vector3(_recuo_visual * 0.12, 0.0, passada * 0.025 * _movimento * _intensidade)


## Um passo: escolhe o piso sob o pé e toca um dos sons daquele piso, com variação de tom e de volume.
func _dar_passo() -> void:
	passos_dados += 1
	superficie = _superficie_sob_pe()
	_tocar(_som_passo, Sons.passo(superficie, randi() % Sons.PASSO_VARIANTES), lerpf(-12.0, -6.0, _intensidade))


## O piso que está sob o jogador: a laje da zona (grama, cascalho) se tiver o metadado; senão, concreto.
func _superficie_sob_pe() -> String:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.6:
			var alvo: Object = col.get_collider()
			if alvo != null and alvo.has_meta("superficie"):
				return String(alvo.get_meta("superficie"))
	return "concreto"


## Toca um som no reprodutor dado, com um pouco de variação de tom para não soar sempre igual.
func _tocar(som, fluxo: AudioStream, volume_db: float = 0.0) -> void:
	som.stream = fluxo
	som.volume_db = volume_db
	som.pitch_scale = randf_range(0.97, 1.03)
	som.play()


## A arma na mão é a do momento: quando a arma muda (comprou, reviveu), troca o modelo.
func _atualizar_modelo() -> void:
	if arma == null or arma.id == _modelo_id:
		return
	_modelo_id = arma.id
	for c in _arma_visual.get_children():
		if c != _luz_cano:
			c.queue_free()
	_arma_visual.add_child(_montar_modelo(arma.id))
	var ponta := Vector3(0.0, 0.0, -0.45)
	if MODELOS_ARMA.has(arma.id):
		ponta = MODELOS_ARMA[arma.id]["ponta"]
	_luz_cano.position = ponta


func _montar_modelo(id: StringName) -> Node3D:
	if MODELOS_ARMA.has(id):
		var cfg: Dictionary = MODELOS_ARMA[id]
		var cena: PackedScene = load(cfg["cena"])
		var modelo: Node3D = cena.instantiate()
		modelo.rotation.y = float(cfg["giro"])
		return modelo
	return _caixa_de_arma()


## Arma de caixa, para as que ainda não têm modelo (a submetralhadora).
func _caixa_de_arma() -> Node3D:
	var raiz := Node3D.new()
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

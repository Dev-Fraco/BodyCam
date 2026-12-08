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
## Munição infinita do jogador: a bala não acaba e a recarga nunca é preciso (ver Arma.infinita). Com false, volta a
## munição contada, com pente e recarga. Os bots não mudam.
const MUNICAO_INFINITA := true
## Campo de visão na vertical, em graus. Mais aberto que antes (72), como numa câmera corporal grande-angular: a lente
## (shaders/bodycam.gdshader) tira um pouco do centro, que fica com cerca de 79 graus. A arma aparece menor na tela, porque
## o modelo tem o mesmo tamanho e o campo ficou mais largo.
const FOV_NORMAL := 88.0
## Mirar é "mira no peito": a arma sobe até o peito, com um zoom leve, e o laser mostra onde a bala acerta. Não há
## alça e massa colada no olho, como numa luneta. O zoom é o de antes: a razão entre as tangentes segue perto de 1,21.
const FOV_MIRA := 77.0
const LIMITE_OLHAR := 1.45
const POSICAO_ARMA := Vector3(0.22, -0.2, -0.42)
const POSICAO_MIRA := Vector3(0.1, -0.15, -0.34)
const COR_LASER := Color(1.0, 0.1, 0.08)
## Espessura do feixe do laser (m): fina, como um traço de luz; o ponto da marca mostra onde ele termina.
const RAIO_FEIXE := 0.0009
## Comprimento do passo (m): curto e lento agachado ou mirando; normal andando; longo correndo.
const PASSO_TATICO := 0.55
const PASSO_ANDAR := 0.95
const PASSO_CORRIDA := 1.5
## Os braços em primeira pessoa (a malha FPS_Hands) são os mesmos do SCAR e da pistola; os do soco têm o esqueleto do PSX.
const MAOS_TEXTURAS := {"albedo": "res://assets/modelos/scar/FPS_Hands_D.png", "normal": "res://assets/modelos/scar/FPS_Hands_N.png",
	"ao": "res://assets/modelos/scar/FPS_Hands_AO.png"}
## O soldado da Sketchfab (scripts/soldado.gd) é o corpo e os braços do jogador: as mangas e as luvas dele substituem os braços
## de cada arma (que seguem com o próprio esqueleto e as próprias animações), e a parte de baixo do corpo aparece ao olhar
## para baixo. Com false, volta o que havia antes: os braços das armas, e nenhum corpo por baixo da câmera.
const USAR_SOLDADO := true
## A camada da arma e dos braços na mão, um bit só dela: só a luz de preenchimento da câmera (ver _luz_mao) a ilumina, então
## a mão e a arma clareiam sem mudar a luz do mundo.
const CAMADA_ARMA := 1 << 10
## A energia e o alcance (m) da luz de preenchimento da mão e da arma.
const ENERGIA_LUZ_MAO := 1.2
const ALCANCE_LUZ_MAO := 2.0
## Modelos de arma, em escala real (em metros). O cano aponta para -Z, a frente da câmera. "giro" corrige a orientação de
## cada modelo; "escala" leva o modelo ao tamanho real (as unidades do FBX não são metros); "deslocamento" põe o modelo na
## mão (o cabo fica na origem do braço). "ponta" é a boca do cano, de onde sai a bala e onde acende o clarão; "clarao" é o
## tamanho (m) do clarão. "clipe" é a animação do próprio modelo, e "segurar", "disparo" e "recarga" são os tempos (s) dela:
## o repouso, o ponto do tiro (o gatilho e a culatra) e os pontos que a recarga percorre, espaçados igualmente de 0 a 1.
## "texturas" liga as malhas aos mapas PBR do modelo (cor, normal, metal, rugosidade e oclusão); "*" vale para todas.
## O soco não atira, então o modelo dele são só os braços ("bracos": true): a guarda (o punho fechado) é o clipe parado, e
## os jabs e o andar são os outros clipes dele (ver _animar_bracos). Sem "ponta" e "clarao", que são da boca do cano.
## "malhas_bracos" são as malhas dos braços do modelo, que o soldado substitui quando USAR_SOLDADO está ligado. "bracos_ossos" são,
## de cada lado, os ossos do rig que seguem os três pedaços do braço do soldado: "sup" (ombro ao cotovelo), "ante" (cotovelo ao
## pulso) e "mao" (ver Soldado.prender_bracos). O soco também tem esses ossos, e os seus clipes os movem.
const MODELOS_ARMA := {
	&"pistola": {"cena": "res://assets/modelos/pistola/pistola_fp.glb", "escala": 0.2455, "giro": PI,
		"deslocamento": Vector3(0.0027, -1.076, 0.2896), "ponta": Vector3(0.0657, 0.0006, -0.1815), "clarao": 0.2,
		"mira": Vector3(-0.0661, -0.0001, -0.30),
		"clipe": "Pistola", "segurar": 2.7093, "disparo": 2.7923, "recarga": [0.0, 0.835, 1.792, 2.7083],
		"movimento": {"parado": "RIG_UE5_Comando_Idle", "andar": "RIG_UE5_Comando_Walk", "correr": "RIG_UE5_Comando_Run",
			"mirar_parado": "RIG_UE5_Comando_Aim_Idle", "mirar_andar": "RIG_UE5_Comando_Aim_Walk"},
		"texturas": {},
		"malhas_bracos": ["SCAR_Bracos_FP"],
		"bracos_ossos": {"L": {"sup": "DEF-upper_arm.L_054", "ante": "DEF-forearm.L_056", "mao": "DEF-hand.L_058"},
			"R": {"sup": "DEF-upper_arm.R_084", "ante": "DEF-forearm.R_086", "mao": "DEF-hand.R_088"}}},
	&"scar": {"cena": "res://assets/modelos/scar/FP_ScarH.fbx", "escala": 0.077, "giro": PI,
		"deslocamento": Vector3(0.0, 0.07, -0.09), "ponta": Vector3(0.0, 0.093, -0.5465), "clarao": 0.34,
		"mira": Vector3(0.0, -0.17, -0.36),
		"clipe": "Dragunov_FP_Rig|Dragunov_FP_RigAction", "segurar": 2.5, "disparo": 3.6,
		"recarga": [2.5, 4.2, 5.6, 8.0, 11.667],
		"texturas": {
			"BODY_MAG": {"albedo": "res://assets/modelos/scar/ScarH_Body_D.png", "normal": "res://assets/modelos/scar/ScarH_Body_N.png",
				"metal": "res://assets/modelos/scar/ScarH_Body_M.png", "rugosidade": "res://assets/modelos/scar/ScarH_Body_R.png"},
			"BUTTSTOCK_BARREL": {"albedo": "res://assets/modelos/scar/ScarH_Buttock_D.png", "normal": "res://assets/modelos/scar/ScarH_Buttock_N.png",
				"metal": "res://assets/modelos/scar/ScarH_Buttock_M.png", "rugosidade": "res://assets/modelos/scar/ScarH_Buttock_R.png"},
			"FPS_Hands": MAOS_TEXTURAS},
		"malhas_bracos": ["FPS_Hands"],
		"bracos_ossos": {"L": {"sup": "upper_arm.L", "ante": "forearm.L", "mao": "hand.L"},
			"R": {"sup": "upper_arm.R", "ante": "forearm.R", "mao": "hand.R"}}},
	&"soco": {"cena": "res://assets/modelos/bracos/bracos_soco.glb", "escala": 1.0, "giro": PI,
		"deslocamento": Vector3(-0.22, -1.493, 0.42), "bracos": true,
		"texturas": {"FPS_Hands": MAOS_TEXTURAS},
		"malhas_bracos": ["FPS_Hands"],
		"bracos_ossos": {"L": {"sup": "upper_arm.L", "ante": "forearm.L", "mao": "hand.L"},
			"R": {"sup": "upper_arm.R", "ante": "forearm.R", "mao": "hand.R"}}},
}
## Depois da recarga, a pose da arma volta ao repouso em tantos segundos (sem salto).
const RETORNO_RECARGA := 0.2
## Clarão do tiro: uma marca de luz na boca do cano, a cada bala, por pouco tempo (s).
const TEMPO_CLARAO := 0.06
const LUZ_CLARAO := 6.0
## O soco acerta quem está num cone de COS_CONE_SOCO (cosseno do ângulo até a frente), sem parede no meio. ALTURA_PEITO é
## onde o soco pega no corpo do alvo (m). O golpe é o clipe dos braços (ver _tocar_jab); TRANSICAO_BRACOS é o tempo (s) em que
## a pose se mistura ao trocar de clipe (da guarda ao andar, ao golpe e de volta).
const COS_CONE_SOCO := 0.6
const ALTURA_PEITO := 1.3
const TRANSICAO_BRACOS := 0.12

signal acertou(na_cabeca: bool)

var olhos: Node3D
var camera: Camera3D
var mirando := false
## A mira ligada pelo botão MIRAR do toque: cada toque liga ou desliga (no PC, o botão direito do mouse segura).
var mira_alternada := false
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
## Tempo que falta para o clarão do último tiro apagar (s).
var _clarao_t := 0.0
## O coice da arma (o cano sobe e gira; a coronha recua) e a posição-base da arma na mão, sem o coice.
var _coice := Coice.new()
var _base_arma := POSICAO_ARMA
## A mira real: a posição do braço no referencial dos olhos, sem o balanço, a recarga nem o coice. Só muda com a mira (ADS).
## É dela que saem a bala e o laser (ver _atualizar_mira_real).
var _pivo_mira := POSICAO_ARMA
## A boca real do cano e a base do cano (a direção da bala), no mundo. Quem precisa chama _atualizar_mira_real().
var _boca_real := Vector3.ZERO
var _base_real := Basis.IDENTITY
## A convergência real (no referencial dos olhos): a rotação do braço que põe o cano sobre a mira, sem o coice. O laser
## parte dela e põe o coice por cima (ver _atualizar_laser).
var _conv_real := Basis.IDENTITY
var _arma_visual: Node3D
## A parte de baixo do corpo do soldado (da cintura para baixo), com USAR_SOLDADO. Aparece ao olhar para baixo.
var _corpo_inferior: Node3D

var _modelo_id: StringName = &""
## Os modelos de cada arma, já montados: ficam na cena escondidos, e só o da mão aparece (ver _mostrar_modelo).
var _modelos: Dictionary = {}
## Os arquivos das armas já lidos (ver _recurso) e os já pedidos em segundo plano (ver _preparar_armas). São estáticos: as
## armas são as mesmas para todos, e o Godot não descarrega o que está guardado aqui.
static var _recursos: Dictionary = {}
static var _pedidos: Dictionary = {}
## A animação própria da arma na mão (o modelo a tem): a recarga e o tiro a percorrem; ver _animar_arma.
var _animacao_arma: AnimationPlayer
## A pose da animação no quadro anterior; e, depois de uma recarga, a pose de onde a volta ao repouso começa.
var _pose_anterior := 0.0
## O clipe de movimento da arma que está tocando (ver _tocar_movimento); vazio quando a arma está na pose de tiro e recarga.
var _clipe_tocando := &""
var _pose_retorno := 0.0
var _retorno_t := RETORNO_RECARGA
var _luz_cano: OmniLight3D
## A luz de preenchimento da mão e da arma: presa à câmera, só ilumina a CAMADA_ARMA (ver _ready).
var _luz_mao: OmniLight3D
var _clarao: MeshInstance3D
var _material_clarao: StandardMaterial3D
var _tamanho_clarao := 0.2
var _som_mecanico: AudioStreamPlayer
var _som_passo: AudioStreamPlayer
var _laser: MeshInstance3D
var _feixe: MeshInstance3D
## O soco: o braço que bate no próximo golpe (o esquerdo e o direito, alternados) e o tempo que falta para o golpe acabar (s).
var _proximo_soco: StringName = &"soco_esquerdo"
var _soco_restante := 0.0


## O jogador tem munição infinita enquanto MUNICAO_INFINITA estiver ligada (ver Combatente._nova_arma).
func _municao_infinita() -> bool:
	return MUNICAO_INFINITA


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
	if USAR_SOLDADO:
		_corpo_inferior = Soldado.criar_corpo()
		add_child(_corpo_inferior)
	_arma_visual = Node3D.new()
	_arma_visual.position = POSICAO_ARMA
	camera.add_child(_arma_visual)
	# a luz de preenchimento: presa à câmera, só para a CAMADA_ARMA e sem sombra. A mão e a arma saem do escuro; a luz do mundo
	# não muda
	_luz_mao = OmniLight3D.new()
	_luz_mao.light_cull_mask = CAMADA_ARMA
	_luz_mao.shadow_enabled = false
	_luz_mao.omni_range = ALCANCE_LUZ_MAO
	_luz_mao.light_energy = ENERGIA_LUZ_MAO
	_luz_mao.position = Vector3(0.1, -0.1, 0.0)
	camera.add_child(_luz_mao)
	_luz_cano = OmniLight3D.new()
	_luz_cano.light_color = Color(1.0, 0.75, 0.4)
	_luz_cano.omni_range = 4.0
	_luz_cano.light_energy = 0.0
	_arma_visual.add_child(_luz_cano)
	_criar_clarao()
	_som_mecanico = AudioStreamPlayer.new()
	add_child(_som_mecanico)
	_som_passo = AudioStreamPlayer.new()
	add_child(_som_passo)
	_criar_laser()
	_atualizar_modelo()
	_preparar_armas()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mov := evento as InputEventMouseMotion
		girar(mov.relative.x, mov.relative.y)


## Gira o olhar por um deslocamento em pixels. Serve ao mouse e ao arrasto na tela (que tem a sua própria sensibilidade).
## O giro é direto: a câmera vira o tanto que o movimento pediu, e para quando o movimento para.
func girar(dx: float, dy: float) -> void:
	var delta := Vector2(-dx, -dy) * SENSIBILIDADE
	rotation.y += delta.x
	olhos.rotation.x = clampf(olhos.rotation.x + delta.y, -LIMITE_OLHAR, LIMITE_OLHAR)


## Liga ou desliga a mira do toque (o botão MIRAR).
func alternar_mira() -> void:
	mira_alternada = not mira_alternada


func _physics_process(delta: float) -> void:
	_tempo += delta
	_atualizar_modelo()
	if vivo:
		agachado = Input.is_action_pressed(&"agachar")
		mirando = mira_alternada or Input.is_action_pressed(&"mirar")
		definir_altura(lerpf(altura, ALTURA_AGACHADO if agachado else ALTURA_EM_PE, minf(1.0, 12.0 * delta)))
		olhos.position.y = lerpf(olhos.position.y, OLHOS_AGACHADO if agachado else OLHOS_EM_PE, minf(1.0, 12.0 * delta))
		_mover(delta)
		_atirar_se_preciso()
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		aplicar_gravidade(delta)
		move_and_slide()
	if _corpo_inferior != null:
		# as pernas só aparecem vivo e de pé: agachado, os olhos (1,05 m) ficam abaixo do alto do corpo (1,08 m) e o corpo taparia a tela
		_corpo_inferior.visible = vivo and not agachado
	_atualizar_visual(delta)
	_atualizar_laser()


func velocidade_relativa() -> float:
	return clampf(Vector2(velocity.x, velocity.z).length() / VELOCIDADE_CORRER, 0.0, 1.0)


## A fase da passada, um passo por unidade: a câmera corporal usa a mesma fase, para as bordas oscilarem no ritmo do balanço.
func fase_da_passada() -> float:
	return _ciclo


func reviver(posicao: Vector3, yaw: float) -> void:
	super.reviver(posicao, yaw)
	olhos.position.y = OLHOS_EM_PE
	olhos.rotation = Vector3.ZERO
	camera.fov = FOV_NORMAL
	corpo.visible = false
	_arma_visual.visible = true
	_coice.repor()
	mira_alternada = false
	_tremor = 0.0
	_clarao_t = 0.0
	_clarao.visible = false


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
	elif entrada.length() > 0.1:
		# de andar a correr pela força: o SHIFT do teclado segura 1; o analógico manda o quanto foi empurrado
		veloc = lerpf(VELOCIDADE_ANDAR, VELOCIDADE_CORRER, clampf(Input.get_action_strength(&"correr"), 0.0, 1.0))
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
			_tocar(_som_mecanico, _som_do_carregador())
	if arma.concluir_recarga(_tempo):
		# a recarga acabou: a pose volta ao repouso sem salto (ver _animar_arma); o SCAR fecha o ferrolho depois de carregar
		_pose_retorno = _pose_anterior
		_retorno_t = 0.0
		if arma.id == &"scar":
			_tocar(_som_mecanico, Sons.ferrolho())


func disparar() -> void:
	if not arma.pode_atirar(_tempo):
		return
	if arma.corpo_a_corpo:
		_socar()
		return
	var disp: float = arma.dispersao(velocidade_relativa(), agachado, mirando)
	var origem: Vector3 = camera.global_position
	_atualizar_mira_real()
	# a bala sai da boca real do cano e segue o eixo real da arma (o olhar e a mira): sem a dispersão, ela cai onde o laser
	# marcava no instante do tiro, com a queda da gravidade. O balanço, o coice, o tremor e a recarga são só visuais: não
	# entram aqui (o laser segue o coice, a bala não). A dispersão só desvia um pouco, em volta desse eixo
	var desvio := Vector3(randf_range(-disp, disp), randf_range(-disp, disp), -1.0)
	var direcao: Vector3 = (_base_real * desvio).normalized()
	# o coice é visual: a arma sobe e gira na tela, mas a bala já saiu no eixo real. O tamanho do coice depende do tiro
	var rajada := arma.em_rajada()
	arma.registrar_tiro(_tempo)
	_coice.tiro(rajada)
	_tremor = minf(1.0, _tremor + 0.6)
	_disparar_clarao()
	disparou.emit(Acustica.novo_evento(get_instance_id(), origem, direcao, arma.id, true))
	Projeteis.lancar(self, _boca_real, direcao, arma, Callable(self, "_projetil_acertou"))


## A bala de um tiro do jogador acertou um combatente: o sinal vai para a câmera corporal (a marca de acerto).
func _projetil_acertou(na_cabeca: bool) -> void:
	acertou.emit(na_cabeca)


## O soco: um por aperto do botão. Acerta quem está na frente, até o alcance da arma e sem parede no meio, e o acerto
## aparece na mira como num tiro. Não gasta munição; a cadência é a da arma.
func _socar() -> void:
	arma.registrar_tiro(_tempo)
	_tocar_jab()
	_tremor = minf(1.0, _tremor + 0.15)
	var frente := -global_transform.basis.z
	frente.y = 0.0
	frente = frente.normalized()
	var origem := global_position + Vector3(0.0, ALTURA_PEITO, 0.0)
	var acertou_alguem := false
	for no in get_tree().get_nodes_in_group(&"combatente"):
		var alvo := no as Combatente
		if alvo == null or alvo == self or not alvo.vivo:
			continue
		var para := alvo.global_position - global_position
		para.y = 0.0
		var distancia := para.length()
		if distancia < 0.01 or distancia > arma.alcance or frente.dot(para / distancia) < COS_CONE_SOCO:
			continue
		var consulta := PhysicsRayQueryParameters3D.create(origem, alvo.global_position + Vector3(0.0, ALTURA_PEITO, 0.0),
			Balistica.CAMADA_MUNDO | Balistica.CAMADA_PORTA)
		consulta.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty():
			continue  # parede no meio: o soco não atravessa
		alvo.tomar_dano(arma.dano, false, self, arma.nome)
		acertou_alguem = true
	if acertou_alguem:
		acertou.emit(false)


## O golpe do soco: o braço do lado da vez bate (o esquerdo, depois o direito, e assim por diante). O clipe toca na velocidade
## que faz o golpe acabar junto com a cadência da arma, quando o próximo soco já pode sair.
func _tocar_jab() -> void:
	var golpe := _proximo_soco
	_proximo_soco = &"soco_direito" if golpe == &"soco_esquerdo" else &"soco_esquerdo"
	if _animacao_arma == null:
		return
	var intervalo := arma.cadencia()
	# a velocidade global volta a 1 (o andar a deixa mais rápida); o golpe toca na velocidade que o faz caber na cadência
	_animacao_arma.speed_scale = 1.0
	_animacao_arma.play(golpe, TRANSICAO_BRACOS, _animacao_arma.get_animation(golpe).length / intervalo)
	_soco_restante = intervalo


## A pose dos braços do soco, a cada quadro. Um golpe toca até o fim (ver _tocar_jab). Sem golpe, andando no chão, o clipe do
## andar roda no ritmo dos passos ("ciclos" são os ciclos por segundo: um ciclo do clipe são dois passos); parado, a guarda
## (o punho fechado).
func _animar_bracos(delta: float, ciclos: float) -> void:
	if _animacao_arma == null:
		return
	if _soco_restante > 0.0:
		_soco_restante = maxf(0.0, _soco_restante - delta)
		if _soco_restante > 0.0:
			return
	if ciclos > 0.0:
		if _animacao_arma.current_animation != "andar":
			_animacao_arma.play(&"andar", TRANSICAO_BRACOS)
		_animacao_arma.speed_scale = ciclos * _animacao_arma.get_animation(&"andar").length
	else:
		if _animacao_arma.current_animation != "guarda":
			_animacao_arma.play(&"guarda", TRANSICAO_BRACOS)
		_animacao_arma.speed_scale = 1.0


## Onde a bala sai: a boca real do cano, no mundo (sem o balanço, o coice nem a recarga, que são só visuais).
func ponta_da_arma() -> Vector3:
	_atualizar_mira_real()
	return _boca_real


func _atualizar_visual(delta: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z).length()
	var no_chao := is_on_floor()
	var cuidado := agachado or mirando
	_intensidade = lerpf(_intensidade, clampf((horizontal - VELOCIDADE_ANDAR) / (VELOCIDADE_CORRER - VELOCIDADE_ANDAR), 0.0, 1.0), minf(1.0, 6.0 * delta))
	var movendo := clampf(horizontal / VELOCIDADE_ANDAR, 0.0, 1.0) if no_chao else 0.0
	_movimento = lerpf(_movimento, movendo, minf(1.0, 8.0 * delta))
	# passos: a distância andada no chão marca os passos; cada passo dá um som e uma batida do balanço
	var passo := PASSO_TATICO if cuidado else lerpf(PASSO_ANDAR, PASSO_CORRIDA, _intensidade)
	if no_chao and horizontal > 0.2:
		var antes := floorf(_ciclo)
		_ciclo += horizontal * delta / passo
		if floorf(_ciclo) != antes:
			_dar_passo()
	# pouso: quanto mais alto caiu, mais a câmera afunda e mais forte é o passo
	if no_chao:
		if _queda < -2.0:
			_afundamento = minf(0.09, -_queda * 0.02)
			_tocar(_som_passo, Sons.passo(_superficie_sob_pe(), randi() % Sons.PASSO_VARIANTES), -18.0)
		_queda = 0.0
	else:
		_queda = minf(_queda, velocity.y)
	_afundamento = lerpf(_afundamento, 0.0, minf(1.0, 6.0 * delta))
	_tremor = maxf(0.0, _tremor - delta * 5.0)
	# o clarão do tiro: a luz e a marca na boca do cano apagam juntas, em 0,06 s
	_clarao_t = maxf(0.0, _clarao_t - delta)
	var forca := _clarao_t / TEMPO_CLARAO
	_clarao.visible = _clarao_t > 0.0
	_material_clarao.albedo_color = Color(1.0, 1.0, 1.0, forca)
	_luz_cano.light_energy = LUZ_CLARAO * forca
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
	var alvo_arma: Vector3 = _posicao_mira() if mirando else POSICAO_ARMA
	var balanco := Vector3(passada * 0.010 * _movimento * (0.5 + 0.5 * _intensidade), batida * -0.012 * _movimento * (0.4 + 0.6 * _intensidade), 0.0)
	# recarga e tiro: a pose vem da animação própria do modelo (ver _animar_arma); a arma não desce por código
	if arma.corpo_a_corpo:
		# o andar dos braços vai no ritmo dos passos: um ciclo do clipe são dois passos
		_animar_bracos(delta, horizontal / (2.0 * passo) if no_chao and horizontal > 0.2 else 0.0)
	elif _animacao_arma != null:
		_animar_arma(delta)
	var destino: Vector3 = alvo_arma + balanco
	_base_arma = _base_arma.lerp(destino, minf(1.0, 16.0 * delta))
	# a mira real segue só a mira (sem o balanço nem a recarga): é dela que saem a bala e o laser
	_pivo_mira = _pivo_mira.lerp(alvo_arma, minf(1.0, 16.0 * delta))
	# o coice recua a coronha sem suavização (senão a interpolação apagaria o recuo)
	_coice.avancar(delta)
	_arma_visual.position = _base_arma + Vector3(0.0, 0.0, _coice.recuo)
	# a arma visual converge para o centro da tela da câmera, e acompanha a câmera como antes. Por cima dela vêm o balanço
	# da passada, a recarga e o coice (o cano sobe e gira). Tudo isso é só para ver: a bala e o laser usam a mira real
	var oscila := Vector3((batida - 0.5) * lerpf(0.012, 0.03, _intensidade) * _movimento * cuidado_f ,
		passada * lerpf(0.006, 0.02, _intensidade) * _movimento * cuidado_f,
		passada * 0.025 * _movimento * _intensidade)
	# o soco não converge para a mira: os braços seguem a câmera e o balanço, sem virar para o centro da tela
	var convergencia := Basis.IDENTITY
	if not arma.corpo_a_corpo:
		var frente_camera := (camera.global_transform.basis * Vector3.FORWARD).normalized()
		var mira_local: Vector3 = camera.to_local(Balistica.ponto_de_mira(self, camera.global_position, frente_camera))
		convergencia = _convergencia(_arma_visual.position, mira_local, _luz_cano.position)
	_arma_visual.basis = convergencia * Basis.from_euler(oscila) * Basis.from_euler(_coice.angulo)


## Onde a arma fica quando se mira: cada modelo pode ter a sua (o SCAR põe a alça sobre o centro da tela); senão, a padrão.
func _posicao_mira() -> Vector3:
	var cfg: Dictionary = MODELOS_ARMA.get(arma.id, {})
	return cfg.get("mira", POSICAO_MIRA)


## Para onde a mira real aponta: o olhar (o giro e a altura dos olhos). A respiração, o tremor e o balanço da câmera não
## entram, porque são visuais. O centro da tela, para onde o laser vai, é este eixo.
func direcao_de_mira() -> Vector3:
	return (olhos.global_transform.basis * Vector3.FORWARD).normalized()


## Para onde o cano aponta de verdade, na mira: a direção da bala (sem o coice, o balanço nem a recarga).
func direcao_da_arma() -> Vector3:
	_atualizar_mira_real()
	return (_base_real * Vector3.FORWARD).normalized()


## A mira real, no mundo: a boca do cano e a base do cano (a direção da bala). Sai do olhar e da posição real do braço,
## nunca da câmera visual. A conta é a mesma da arma visual (o cano converge para o centro da tela), mas sem o balanço,
## o coice, a recarga, a respiração nem o tremor.
func _atualizar_mira_real() -> void:
	var olho := olhos.global_transform
	var alvo := Balistica.ponto_de_mira(self, olho.origin, direcao_de_mira())
	var conv := _convergencia(_pivo_mira, olhos.to_local(alvo), _luz_cano.position)
	_conv_real = conv
	_boca_real = olho * (_pivo_mira + conv * _luz_cano.position)
	_base_real = olho.basis * conv


## Cria o clarão do cano: um quad com a textura do clarão, aditivo (a luz soma, não cobre). Fica escondido até o tiro.
func _criar_clarao() -> void:
	_material_clarao = StandardMaterial3D.new()
	_material_clarao.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_clarao.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_clarao.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material_clarao.albedo_texture = _textura_clarao()
	_material_clarao.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_material_clarao.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _material_clarao
	_clarao = MeshInstance3D.new()
	_clarao.mesh = quad
	_clarao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clarao.visible = false
	_arma_visual.add_child(_clarao)


## Um tiro: o clarão aparece na boca do cano, com outro giro e outro tamanho (sem ficar sempre igual).
func _disparar_clarao() -> void:
	_clarao_t = TEMPO_CLARAO
	_clarao.rotation.z = randf() * TAU
	_clarao.scale = Vector3.ONE * _tamanho_clarao * randf_range(0.85, 1.15)
	_clarao.visible = true
	_luz_cano.light_energy = LUZ_CLARAO


static var _textura_clarao_cache: ImageTexture


## A textura do clarão, desenhada em código: um núcleo claro, raios curtos em volta e borda que some. Sem arquivo.
static func _textura_clarao() -> ImageTexture:
	if _textura_clarao_cache != null:
		return _textura_clarao_cache
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var a := atan2(v, u)
			var nucleo := exp(-r * r * 22.0)
			var raios := pow(absf(cos(a * 3.0)), 10.0) * exp(-r * 3.2)
			var f := clampf(nucleo + 0.8 * raios, 0.0, 1.0) * clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.82, 0.5, f))
	_textura_clarao_cache = ImageTexture.create_from_image(img)
	return _textura_clarao_cache


## Cria o laser (a mira): a marca vermelha onde o cano aponta, e o feixe que liga a boca do cano à marca.
func _criar_laser() -> void:
	var esfera := SphereMesh.new()
	esfera.radius = 0.01
	esfera.height = 0.02
	esfera.radial_segments = 8
	esfera.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COR_LASER
	mat.emission_enabled = true
	mat.emission = COR_LASER
	mat.emission_energy_multiplier = 3.0
	esfera.material = mat
	_laser = MeshInstance3D.new()
	_laser.mesh = esfera
	_laser.top_level = true
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser.visible = false
	add_child(_laser)
	# o feixe: um cilindro de altura e raio 1, que _desenhar_feixe estica da boca do cano até a marca
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = 1.0
	cilindro.bottom_radius = 1.0
	cilindro.height = 1.0
	cilindro.radial_segments = 6
	cilindro.rings = 1
	cilindro.material = mat
	_feixe = MeshInstance3D.new()
	_feixe.mesh = cilindro
	_feixe.top_level = true
	_feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_feixe.visible = false
	add_child(_feixe)


## O laser é a mira, e vai junto com o coice: sai da boca do cano já com o coice (o cano sobe e gira, e a coronha recua) e
## vai até onde a bala cairia se saísse agora, com a queda e o arrasto da trajetória real. A bala não segue o coice (ela
## sai no eixo real), e o laser não segue o balanço, o tremor nem a recarga. Fica ligado com o jogador vivo, porque não há
## ponto de mira na tela: o laser é a mira.
func _atualizar_laser() -> void:
	# o soco não tem bala: sem laser, e o jogador morto também não tem
	if not vivo or arma.corpo_a_corpo:
		_laser.visible = false
		_feixe.visible = false
		return
	_atualizar_mira_real()
	# o coice vem de Coice, sem o balanço: o cano gira em volta da convergência real, e a coronha recua na direção dos
	# olhos, como na arma visual
	var olho := olhos.global_transform
	var base := _conv_real * Basis.from_euler(_coice.angulo)
	var cano := olho * (_pivo_mira + Vector3(0.0, 0.0, _coice.recuo) + base * _luz_cano.position)
	var direcao := (olho.basis * base * Vector3.FORWARD).normalized()
	var previsao: Dictionary = Balistica.atirar(self, cano, direcao, arma.velocidade, arma.calibre, arma.massa)
	var ponto: Vector3 = previsao["ponto"]
	_desenhar_feixe(cano, ponto)
	if not bool(previsao["acertou"]):
		_laser.visible = false
		return
	var normal: Vector3 = previsao["normal"]
	# a marca (esfera de raio 1 cm) cresce na proporção da distância: tem sempre o mesmo tamanho na tela, e fica
	# apoiada na superfície, com metade do raio para fora
	var escala := clampf(camera.global_position.distance_to(ponto) * 0.9, 1.0, 40.0)
	_laser.scale = Vector3.ONE * escala
	_laser.global_position = ponto + normal * 0.005 * escala
	_laser.visible = true


## O feixe: um cilindro fino de A até B, com a mesma espessura do começo ao fim. Perto da câmera ele aparece mais grosso
## (é a perspectiva), e a marca no fim mostra onde ele termina. Se o eixo do feixe for quase vertical, o eixo de apoio muda.
func _desenhar_feixe(a: Vector3, b: Vector3) -> void:
	var eixo := b - a
	var comprimento := eixo.length()
	if comprimento < 0.01:
		_feixe.visible = false
		return
	var direcao := eixo / comprimento
	var apoio := Vector3.UP if absf(direcao.y) < 0.99 else Vector3.RIGHT
	# o cilindro tem o eixo no Y; a base gira esse eixo para a direção do feixe
	var base := Basis.looking_at(direcao, apoio) * Basis(Vector3.RIGHT, -PI / 2.0)
	# a escala é do próprio cilindro (no eixo dele, não no do mundo): o comprimento segue a direção do feixe
	_feixe.global_transform = Transform3D(base * Basis.from_scale(Vector3(RAIO_FEIXE, comprimento, RAIO_FEIXE)), (a + b) * 0.5)
	_feixe.visible = true


## A rotação do braço que põe o eixo do cano sobre a mira. O cano sai da boca, que fica fora do eixo do braço, então a
## conta usa a boca: o eixo do cano passa pelo ponto da mira. Se a mira fica antes da boca (a arma encostada numa parede),
## o braço segue a câmera.
static func _convergencia(origem: Vector3, alvo: Vector3, boca: Vector3) -> Basis:
	var d := alvo - origem
	var sobra := d.length_squared() - boca.x * boca.x - boca.y * boca.y
	if sobra <= boca.z * boca.z:
		return Basis.IDENTITY
	# no braço, o ponto da mira tem o mesmo x e o mesmo y da boca, e a mesma distância do braço que o ponto real
	var u := Vector3(boca.x, boca.y, -sqrt(sobra))
	return Basis(Quaternion(u.normalized(), d.normalized()))


## Um passo: escolhe o piso sob o pé e toca um dos sons daquele piso, com variação de tom e de volume.
func _dar_passo() -> void:
	passos_dados += 1
	superficie = _superficie_sob_pe()
	_tocar(_som_passo, Sons.passo(superficie, randi() % Sons.PASSO_VARIANTES), lerpf(-26.0, -20.0, _intensidade))


## O piso que está sob o jogador: o colisor de baixo dele, se tiver o metadado "superficie"; senão, concreto (o padrão).
func _superficie_sob_pe() -> String:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.6:
			var alvo: Object = col.get_collider()
			if alvo != null and alvo.has_meta("superficie"):
				return String(alvo.get_meta("superficie"))
	return "concreto"


## O carregador da arma em mão: o do SCAR é de fuzil (o som é o do AK, que há gravado); a pistola usa o de pistola.
func _som_do_carregador() -> AudioStream:
	return Sons.recarga_fuzil() if arma.id == &"scar" else Sons.recarga_pistola()


## Toca um som no reprodutor dado, com um pouco de variação de tom para não soar sempre igual.
func _tocar(som, fluxo: AudioStream, volume_db: float = 0.0) -> void:
	som.stream = fluxo
	som.volume_db = volume_db
	som.pitch_scale = randf_range(0.97, 1.03)
	som.play()



## A arma na mão é a do momento: quando a arma muda (comprou, reviveu), mostra o modelo dela. Os modelos já estão montados
## (ver _preparar_armas), então trocar de arma não lê arquivo nenhum: só monta na hora se a arma ainda não estava pronta.
func _atualizar_modelo() -> void:
	if arma == null or arma.id == _modelo_id:
		return
	_modelo_id = arma.id
	var modelo: Node3D = _modelos.get(arma.id)
	if modelo == null:
		modelo = _montar_modelo(arma.id)
	_mostrar_modelo(modelo, arma.id)
	var ponta := Vector3(0.0, 0.0, -0.45)
	_tamanho_clarao = 0.2
	if MODELOS_ARMA.has(arma.id):
		ponta = MODELOS_ARMA[arma.id].get("ponta", ponta)
		_tamanho_clarao = float(MODELOS_ARMA[arma.id].get("clarao", _tamanho_clarao))
	_luz_cano.position = ponta
	_clarao.position = ponta


## O modelo da arma que está na mão, ou null enquanto ele não foi montado.
func modelo_na_mao() -> Node3D:
	return _modelos.get(_modelo_id) as Node3D


## Mostra o modelo na mão e esconde os outros. O estado da animação começa do repouso, como numa arma nova: a pose anterior, a
## volta da recarga e o soco são zerados, e o clipe fica no ponto de repouso.
func _mostrar_modelo(modelo: Node3D, id: StringName) -> void:
	for outro in _modelos.values():
		if outro != modelo:
			_esconder(outro)
	modelo.visible = true
	modelo.process_mode = Node.PROCESS_MODE_INHERIT
	_animacao_arma = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_soco_restante = 0.0
	if not MODELOS_ARMA.has(id):
		return
	var cfg: Dictionary = MODELOS_ARMA[id]
	if cfg.get("bracos", false):
		# os braços do soco: a guarda (o punho fechado) é o repouso, e o andar também roda em loop (ver _animar_bracos)
		_animacao_arma.get_animation(&"guarda").loop_mode = Animation.LOOP_LINEAR
		_animacao_arma.get_animation(&"andar").loop_mode = Animation.LOOP_LINEAR
		_animacao_arma.play(&"guarda")
		return
	_pose_anterior = float(cfg["segurar"])
	_retorno_t = RETORNO_RECARGA
	_clipe_tocando = &""
	# os clipes de movimento (parado, andar, correr, mirar) rodam em loop; a pose de tiro e recarga é a do clipe da arma
	if cfg.has("movimento"):
		for clipe in cfg["movimento"].values():
			_animacao_arma.get_animation(clipe).loop_mode = Animation.LOOP_LINEAR
	_animacao_arma.play(cfg["clipe"])
	_animacao_arma.seek(_pose_anterior, true)
	_animacao_arma.pause()


## Esconde um modelo que não está na mão: ele some da tela e para de processar (animação e ossos), para não gastar nada.
static func _esconder(modelo: Node3D) -> void:
	modelo.visible = false
	modelo.process_mode = Node.PROCESS_MODE_DISABLED


## Monta em segundo plano as armas que ainda não estão prontas. Os arquivos delas (cenas, mapas e os braços do soldado) são
## lidos numa thread à parte; quando todos chegam, cada modelo é montado num quadro separado. Assim, pegar a SCAR mostra o
## modelo já pronto, e a tela não congela no meio da rodada.
func _preparar_armas() -> void:
	var faltam: Array = []
	for id in MODELOS_ARMA.keys():
		if not _modelos.has(id):
			faltam.append(id)
	var pedidos := _arquivos_das_armas(faltam)
	for caminho in pedidos:
		if not _pedidos.has(caminho):
			_pedidos[caminho] = true
			ResourceLoader.load_threaded_request(caminho)
	var pendentes := pedidos.duplicate()
	while not pendentes.is_empty():
		await get_tree().process_frame
		if not is_instance_valid(self):
			return
		for caminho in pendentes.duplicate():
			var estado := ResourceLoader.load_threaded_get_status(caminho)
			if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			pendentes.erase(caminho)
			if estado == ResourceLoader.THREAD_LOAD_LOADED and not _recursos.has(caminho):
				_recursos[caminho] = ResourceLoader.load_threaded_get(caminho)
	for id in faltam:
		await get_tree().process_frame
		if not is_instance_valid(self):
			return
		if not _modelos.has(id):
			_montar_modelo(id)


## Os caminhos dos arquivos de cada arma (a cena e os mapas) e dos braços do soldado, sem repetir.
static func _arquivos_das_armas(ids: Array) -> Array:
	var arquivos: Array = []
	if ids.is_empty():
		return arquivos
	for id in ids:
		var cfg: Dictionary = MODELOS_ARMA[id]
		arquivos.append(cfg["cena"])
		for malha in cfg["texturas"].values():
			for mapa in malha.values():
				if not arquivos.has(mapa):
					arquivos.append(mapa)
	arquivos.append(Soldado.CENA_BRACOS)
	return arquivos


## Um arquivo das armas: o que já foi lido em segundo plano (ver _preparar_armas) ou, se não foi, lido agora. Fica guardado
## aqui, para o Godot não o descarregar e para que montar outro modelo não o leia de novo.
static func _recurso(caminho: String) -> Resource:
	if not _recursos.has(caminho):
		_recursos[caminho] = load(caminho)
	return _recursos[caminho]


## Com o soldado (USAR_SOLDADO), os braços da arma são os dele: as malhas dos braços do modelo somem e as seis peças do soldado
## seguem os ossos do rig (ver Soldado.prender_bracos). Isso vem depois de o modelo entrar na cena, porque é lá que os
## BoneAttachment3D se prendem aos ossos.
func _vestir_bracos(modelo: Node3D, id: StringName) -> void:
	var cfg: Dictionary = MODELOS_ARMA.get(id, {})
	if not USAR_SOLDADO or not cfg.has("bracos_ossos"):
		return
	for nome in cfg["malhas_bracos"]:
		for malha in modelo.find_children(String(nome), "MeshInstance3D", true, false):
			var braco := malha as MeshInstance3D
			braco.visible = false
	Soldado.prender_bracos(modelo, cfg["bracos_ossos"])



## Monta o modelo de uma arma, com os braços do soldado nele, e o guarda escondido: ele só aparece quando a arma é pega (ver
## _mostrar_modelo). A cena e os mapas vêm de _recurso, que já os leu em segundo plano quando possível.
func _montar_modelo(id: StringName) -> Node3D:
	var modelo: Node3D = Node3D.new()
	if MODELOS_ARMA.has(id):
		var cfg: Dictionary = MODELOS_ARMA[id]
		var cena: PackedScene = _recurso(cfg["cena"])
		modelo = cena.instantiate()
		modelo.scale = Vector3.ONE * float(cfg["escala"])
		modelo.rotation.y = float(cfg["giro"])
		modelo.position = cfg["deslocamento"]
		_aplicar_texturas(modelo, cfg["texturas"])
	# o modelo entra na cena antes dos braços: é lá que os BoneAttachment3D se prendem aos ossos (ver _vestir_bracos)
	_arma_visual.add_child(modelo)
	_vestir_bracos(modelo, id)
	_camada_da_arma(modelo)
	_esconder(modelo)
	_modelos[id] = modelo
	return modelo


## Põe as malhas da arma (e os braços do soldado, que são malhas do modelo) na CAMADA_ARMA: só a luz de preenchimento a
## ilumina (ver _luz_mao). Sem ela, a mão e a arma ficavam quase pretas, porque a luz do mundo quase não chega até elas.
static func _camada_da_arma(no: Node) -> void:
	for malha in no.find_children("*", "VisualInstance3D", true, false):
		(malha as VisualInstance3D).layers = CAMADA_ARMA


## A pose da arma na animação própria do modelo. Recarregando, ela percorre os pontos da recarga, no tempo dela. Atirando,
## vai do repouso ao ponto do disparo e volta no ritmo do coice (o gatilho e a culatra se mexem). Parada, fica no repouso;
## e, depois da recarga, volta do último ponto dela ao repouso em RETORNO_RECARGA segundos, sem salto.
func _animar_arma(delta: float) -> void:
	var cfg: Dictionary = MODELOS_ARMA[arma.id]
	var repouso := float(cfg["segurar"])
	# parada, andando, correndo ou mirando, a arma toca o clipe de movimento em loop; atirando ou recarregando, a pose é a do
	# clipe da arma (ver _mostrar_modelo), que volta a ser tocada aqui quando o movimento para
	if cfg.has("movimento") and not arma.recarregando() and _retorno_t >= RETORNO_RECARGA and _coice.pulso < 0.01:
		_tocar_movimento(cfg["movimento"], chave_de_movimento(velocidade_relativa(), mirando))
		return
	if _clipe_tocando != &"":
		_clipe_tocando = &""
		_animacao_arma.play(cfg["clipe"])
		_animacao_arma.pause()
	if arma.recarregando():
		_pose_anterior = _ponto_da_recarga(cfg["recarga"], arma.progresso_recarga(_tempo))
	else:
		var base := repouso
		if _retorno_t < RETORNO_RECARGA:
			_retorno_t += delta
			base = lerpf(_pose_retorno, repouso, smoothstep(0.0, RETORNO_RECARGA, _retorno_t))
		_pose_anterior = lerpf(base, float(cfg["disparo"]), _coice.pulso)
	_animacao_arma.seek(_pose_anterior, true)


## Toca o clipe de movimento da arma em loop (ver MODELOS_ARMA "movimento"); só troca quando o movimento muda.
func _tocar_movimento(movimento: Dictionary, chave: StringName) -> void:
	var clipe := StringName(movimento.get(String(chave), movimento["parado"]))
	if clipe == _clipe_tocando:
		return
	_clipe_tocando = clipe
	_animacao_arma.play(clipe, TRANSICAO_BRACOS)


## O movimento da arma a partir da velocidade (0 a 1, ver velocidade_relativa) e da mira: mirar (parado ou andando), correr,
## andar ou parado.
static func chave_de_movimento(velocidade: float, mirando_agora: bool) -> StringName:
	if mirando_agora:
		return &"mirar_andar" if velocidade > 0.05 else &"mirar_parado"
	if velocidade > 0.8:
		return &"correr"
	if velocidade > 0.05:
		return &"andar"
	return &"parado"


## O tempo do clipe no ponto da recarga: os pontos são espaçados igualmente, de 0 (início) a 1 (fim) do progresso.
static func _ponto_da_recarga(pontos: Array, progresso: float) -> float:
	var ultimo := pontos.size() - 1
	var k := clampf(progresso, 0.0, 1.0) * ultimo
	var i := mini(int(floorf(k)), ultimo - 1)
	return lerpf(float(pontos[i]), float(pontos[i + 1]), k - float(i))


## Liga as texturas às malhas do modelo: cada malha, pelo nome, ganha um material PBR com os mapas dela ("*" vale para as
## demais). Os mapas são os que vêm com o modelo: cor, normal, metal, rugosidade e oclusão.
static func _aplicar_texturas(modelo: Node, texturas: Dictionary) -> void:
	for mi in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := mi as MeshInstance3D
		var mapas: Dictionary = texturas.get(String(malha.name), texturas.get("*", {}))
		if mapas.is_empty():
			continue
		var mat := _material_pbr(mapas)
		for s in malha.mesh.get_surface_count():
			malha.set_surface_override_material(s, mat)


static func _material_pbr(mapas: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if mapas.has("albedo"):
		mat.albedo_texture = _recurso(mapas["albedo"])
	if mapas.has("normal"):
		mat.normal_enabled = true
		mat.normal_texture = _recurso(mapas["normal"])
	if mapas.has("metal"):
		mat.metallic = 1.0
		mat.metallic_texture = _recurso(mapas["metal"])
	if mapas.has("rugosidade"):
		mat.roughness_texture = _recurso(mapas["rugosidade"])
	if mapas.has("ao"):
		mat.ao_enabled = true
		mat.ao_texture = _recurso(mapas["ao"])
	return mat

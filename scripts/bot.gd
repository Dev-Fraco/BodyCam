class_name Bot
extends Combatente
## Bot: anda pela malha de navegação, enxerga com linha de visão e campo de visão, reage com atraso
## e atira com a precisão da sua personalidade. Não sabe onde o jogador está se não o viu ou se não foi atingido.

enum Estado { PARADO, PATRULHA, ATAQUE, MORTO }

const VELOCIDADE := 3.2
const DISTANCIA_VISAO := 45.0
const COS_CAMPO := 0.2
const OLHOS := Vector3(0.0, 1.6, 0.0)
const TEMPO_PROCURANDO := 4.0
## O alvo de treino volta no mesmo lugar este tempo (s) depois de morrer.
const TEMPO_PARA_VOLTAR := 3.0

var precisao := 0.5
var reacao := 0.45
var estado := Estado.PARADO
var alvo: Combatente = null
var pontos_patrulha: Array[Vector3] = []
var ultimo_ponto_visto := Vector3.ZERO
var _nav: NavigationAgent3D
var _tempo := 0.0
var _primeira_vista := 0.0
var _ultima_vista := -999.0
var _tempo_lado := 0.0
var _lado := 1.0
## O alvo de treino: um bot parado no lugar (não anda, não reage a tiro e não atira). Quando morre, volta no
## mesmo lugar depois de TEMPO_PARA_VOLTAR. Fica fora da partida, então não entra no placar nem no modo livre.
var de_treino := false
var _posto := Vector3.ZERO
var _giro_posto := 0.0


func _ready() -> void:
	super._ready()
	# o corpo visível do bot é o militar inteiro; a cápsula de Combatente segue só para a colisão
	corpo.mesh = null
	corpo.material_override = null
	corpo.add_child(Soldado.criar_inteiro(altura))
	_nav = NavigationAgent3D.new()
	_nav.path_desired_distance = 0.6
	_nav.target_desired_distance = 1.0
	add_child(_nav)


## Põe o bot de treino no lugar dele (posição e giro, em radianos). Depois de morrer, ele volta para cá.
func colocar_de_treino(posicao: Vector3, giro: float) -> void:
	de_treino = true
	_posto = posicao
	_giro_posto = giro
	global_position = posicao
	rotation.y = giro


func configurar_personalidade(prec: float, reac: float) -> void:
	precisao = clampf(prec, 0.0, 1.0)
	reacao = maxf(0.1, reac)


func liberar(valor: bool) -> void:
	super.liberar(valor)
	if valor and vivo:
		estado = Estado.PATRULHA
	elif not valor:
		estado = Estado.PARADO
		alvo = null


func reviver(posicao: Vector3, yaw: float) -> void:
	super.reviver(posicao, yaw)
	estado = Estado.PARADO
	alvo = null
	_colisor_ligar(true)


func _physics_process(delta: float) -> void:
	if not vivo:
		return  # morto: o corpo fica deitado onde caiu, sem gravidade (a colisão já está desligada e ele não atravessa o chão)
	if de_treino or estado == Estado.PARADO or estado == Estado.MORTO:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		_tempo += delta
		var visto: Combatente = _inimigo_visivel()
		_atualizar_alvo(visto)
		if estado == Estado.ATAQUE:
			_combater(delta, visto != null)
		else:
			_patrulhar(delta)
	aplicar_gravidade(delta)
	move_and_slide()


func _ao_tomar_dano(atacante: Combatente) -> void:
	if de_treino:
		return  # o alvo de treino leva o tiro e fica parado: não procura quem atirou
	if atacante != null and atacante.time != time and vivo:
		if alvo != atacante:
			alvo = atacante
			_primeira_vista = _tempo
		_ultima_vista = _tempo
		ultimo_ponto_visto = atacante.global_position
		estado = Estado.ATAQUE


func _morrer(atacante: Combatente, arma_nome: String, na_cabeca: bool) -> void:
	estado = Estado.MORTO
	super._morrer(atacante, arma_nome, na_cabeca)
	_colisor_ligar(false)
	var t := create_tween()
	t.tween_property(corpo, "rotation:z", -PI * 0.5, 0.25)
	# deitado, o militar encosta no chão pelos braços: o centro do corpo fica a metade da largura dele do piso
	t.parallel().tween_property(corpo, "position:y", Soldado.MEIA_LARGURA_INTEIRO * altura / Soldado.ALTURA_INTEIRO, 0.25)
	if de_treino:
		get_tree().create_timer(TEMPO_PARA_VOLTAR).timeout.connect(reviver.bind(_posto, _giro_posto))


func _colisor_ligar(ligado: bool) -> void:
	_colisor.disabled = not ligado


func _atualizar_alvo(visto: Combatente) -> void:
	if visto != null:
		if alvo != visto:
			alvo = visto
			_primeira_vista = _tempo
		_ultima_vista = _tempo
		ultimo_ponto_visto = visto.global_position
		estado = Estado.ATAQUE
	elif estado == Estado.ATAQUE and (alvo == null or not alvo.vivo or _tempo - _ultima_vista > TEMPO_PROCURANDO):
		alvo = null
		estado = Estado.PATRULHA


func _combater(delta: float, vendo: bool) -> void:
	if alvo == null:
		return
	if not vendo:
		_seguir_caminho_para(ultimo_ponto_visto, delta)
		return
	var mira: Vector3 = alvo.global_position + Vector3(0.0, alvo.altura * 0.75, 0.0)
	var plano: Vector3 = mira - global_position
	plano.y = 0.0
	if plano.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-plano.x, -plano.z), minf(1.0, 7.0 * delta))
	# anda de lado enquanto atira, trocando de lado de tempos em tempos
	_tempo_lado -= delta
	if _tempo_lado <= 0.0:
		_lado = -_lado
		_tempo_lado = randf_range(0.5, 1.2)
	var lateral: Vector3 = global_transform.basis.x * (_lado * 0.9)
	velocity.x = lateral.x
	velocity.z = lateral.z
	if _tempo - _primeira_vista >= reacao and arma.pode_atirar(_tempo):
		_atirar(global_position + OLHOS, mira)


func _atirar(olho: Vector3, mira: Vector3) -> void:
	var distancia: float = olho.distance_to(mira)
	var disp: float = arma.dispersao(0.5, false, false) * (1.6 - precisao)
	var ruido := Vector3(randf_range(-disp, disp), randf_range(-disp, disp), randf_range(-disp, disp))
	var direcao: Vector3 = (mira - olho) + ruido * distancia
	arma.registrar_tiro(_tempo)
	disparou.emit(Acustica.novo_evento(get_instance_id(), olho, direcao, arma.id, false))
	# a bala é um projétil de verdade: chega depois, com queda, e dá o dano quando acerta (ver Projeteis)
	Projeteis.lancar(self, olho, direcao.normalized(), arma)


func _patrulhar(delta: float) -> void:
	if pontos_patrulha.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if _nav.is_navigation_finished():
		_nav.target_position = pontos_patrulha[randi() % pontos_patrulha.size()]
	_seguir_caminho(delta)


func _seguir_caminho_para(ponto: Vector3, delta: float) -> void:
	if _nav.target_position.distance_to(ponto) > 0.5:
		_nav.target_position = ponto
	_seguir_caminho(delta)


func _seguir_caminho(delta: float) -> void:
	if _nav.is_navigation_finished():
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var prox: Vector3 = _nav.get_next_path_position()
	var dir: Vector3 = prox - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	dir = dir.normalized()
	velocity.x = dir.x * VELOCIDADE
	velocity.z = dir.z * VELOCIDADE
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 5.0 * delta))


## Quem de outro time este bot enxerga agora: o mais perto, dentro do alcance, do campo de visão e sem parede no meio.
func _inimigo_visivel() -> Combatente:
	var melhor: Combatente = null
	var melhor_d: float = DISTANCIA_VISAO
	var olho: Vector3 = global_position + OLHOS
	var frente: Vector3 = -global_transform.basis.z
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for no in get_tree().get_nodes_in_group(&"combatente"):
		var c: Combatente = no as Combatente
		if c == null or c == self or c.time == time or not c.vivo:
			continue
		var mira: Vector3 = c.global_position + Vector3(0.0, c.altura * 0.75, 0.0)
		var para_alvo: Vector3 = mira - olho
		var d: float = para_alvo.length()
		if d > melhor_d or d < 0.01:
			continue
		if frente.dot(para_alvo.normalized()) < COS_CAMPO:
			continue
		var consulta := PhysicsRayQueryParameters3D.create(olho, mira, Balistica.CAMADA_MUNDO)
		consulta.exclude = [get_rid()]
		if not espaco.intersect_ray(consulta).is_empty():
			continue
		melhor = c
		melhor_d = d
	return melhor

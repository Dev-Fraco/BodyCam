class_name Bot
extends Combatente
## Bot: anda pela malha de navegação, enxerga com linha de visão e campo de visão, reage com atraso
## e atira com a precisão da sua personalidade. Não sabe onde o jogador está se não o viu ou se não foi atingido.

enum Estado { PARADO, PATRULHA, ATAQUE, MORTO }
## A reação a um tiro (ver _reagir): tocando o começo da animação do tiro, parado nessa pose, voltando ao repouso, ou morto
## no chão.
enum Fase { NADA, REAGINDO, SEGURANDO, VOLTANDO, MORTO }

const VELOCIDADE := 3.2
const DISTANCIA_VISAO := 45.0
const COS_CAMPO := 0.2
const OLHOS := Vector3(0.0, 1.6, 0.0)
const TEMPO_PROCURANDO := 4.0
## O alvo de treino volta no mesmo lugar este tempo (s) depois de morrer.
const TEMPO_PARA_VOLTAR := 3.0
## Num tiro que não mata pelas costas, o bot toca só o começo da queda para a frente, até este tempo (s) do clipe; nesse trecho
## o militar ainda não sai do chão (ver tools/gerar_animacoes_morte.gd). Os outros tiros que não matam tocam o clipe de dano
## inteiro (ver _escolher_ferida). O tiro que mata toca o clipe da morte inteiro.
const JANELA_REACAO := {"pelas_costas": 0.2}
## A velocidade de reprodução do clipe de andar, por metro por segundo que o bot anda. Em velocidade normal, o clipe faz o
## passo de 1,08 m/s (medido com tools/gerar_animacoes_corpo.gd), então o pé fica no chão quando a reprodução é a velocidade
## do bot dividida por 1,08.
const REPRODUCAO_ANDAR := 0.93
## Abaixo desta velocidade (m/s), o bot está parado: fica no repouso, ou mira se está atacando.
const VELOCIDADE_PARADO := 0.2
## Tempo (s) em que a pose se mistura ao trocar de clipe de corpo (andar, mirar).
const TRANSICAO_CORPO := 0.15
## Quanto tempo (s) o bot fica parado na pose do tiro antes de voltar ao repouso.
const TEMPO_SEGURANDO := 0.15
## Quantas vezes mais rápido que o clipe (ao contrário) o bot volta ao repouso.
const VELOCIDADE_LEVANTAR := 2.0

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
## A animação de morte do militar (o AnimationPlayer e o esqueleto dele) e o estado da reação. A posição da animação é
## controlada aqui, no tempo do jogo: avança na reação, fica parada na pose do tiro e volta ao repouso. No tiro que mata,
## avança até o fim do clipe e o bot fica deitado.
var _anim: AnimationPlayer
var _esqueleto: Skeleton3D
var _fase := Fase.NADA
var _clip := ""
var _duracao_clip := 0.0
## Tempo (s) no clipe, e até onde ele vai nesta reação: a janela do tiro que não mata, ou o fim do clipe se o tiro mata.
var _posicao := 0.0
var _fim_reacao := 0.0
## Se a reação é de um tiro que matou (ou que mata no meio dela): o clipe vai até o fim e o bot fica deitado.
var _letal := false
var _tempo_segurando := 0.0
## O clipe de corpo que toca fora da reação (andar ou mirar; vazio no repouso), para só trocar quando o movimento muda.
var _clipe_corpo := ""


func _ready() -> void:
	super._ready()
	# o corpo visível do bot é o militar inteiro; a cápsula de Combatente segue só para a colisão
	corpo.mesh = null
	corpo.material_override = null
	var militar := Soldado.criar_inteiro(altura)
	corpo.add_child(militar)
	_esqueleto = militar.find_child("Skeleton3D", true, false) as Skeleton3D
	_anim = militar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_anim.add_animation_library("morte", load(Soldado.ANIMACOES_MORTE) as AnimationLibrary)
	_anim.add_animation_library("corpo", load(Soldado.ANIMACOES_CORPO) as AnimationLibrary)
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
	_terminar_reacao()


func _physics_process(delta: float) -> void:
	if _fase != Fase.NADA:
		# reagindo a um tiro ou morto: não anda nem atira, e a física não o move (ele fica onde levou o tiro)
		_animar_reacao(delta)
		return
	if not vivo:
		return
	var mirando := false
	if de_treino or estado == Estado.PARADO or estado == Estado.MORTO:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		_tempo += delta
		var visto: Combatente = _inimigo_visivel()
		_atualizar_alvo(visto)
		if estado == Estado.ATAQUE:
			mirando = visto != null
			_combater(delta, visto != null)
		else:
			_patrulhar(delta)
	_animar_corpo(mirando)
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


## Um tiro faz o bot reagir (ver _reagir): o dano da parte atingida, ou, pelas costas, o começo da queda (ver _escolher_ferida).
## Só o tiro que mata deixa o bot cair.
func tomar_dano(dano: float, na_cabeca: bool, atacante: Combatente, arma_nome: String) -> void:
	if not vivo:
		return
	super.tomar_dano(dano, na_cabeca, atacante, arma_nome)
	if vivo:
		_reagir(_escolher_ferida(atacante, na_cabeca), false)


func _morrer(atacante: Combatente, arma_nome: String, na_cabeca: bool) -> void:
	estado = Estado.MORTO
	_reagir(_escolher_queda(atacante, arma_nome, na_cabeca), true)
	super._morrer(atacante, arma_nome, na_cabeca)
	if de_treino:
		get_tree().create_timer(TEMPO_PARA_VOLTAR).timeout.connect(reviver.bind(_posto, _giro_posto))


## Começa a reação a um tiro com o clipe `clip` (de morte, ou de dano que não mata), ou a prolonga se o bot já está reagindo.
## O tiro que não mata toca o clipe até a janela dele (JANELA_REACAO), ou o clipe inteiro: o bot para nessa pose, espera e
## volta ao repouso, vivo e com a colisão ligada. O tiro que mata toca o clipe da morte até o fim e o bot fica deitado; se ele
## chega durante um dano, a queda troca para o clipe da morte do ponto em que o bot está. Um tiro que chega quando o bot já
## começou a voltar ao repouso faz o clipe tocar de novo do ponto em que está, sem salto.
func _reagir(clip: String, letal: bool) -> void:
	if _fase == Fase.MORTO:
		return
	if letal:
		_letal = true
		_colisor_ligar(false)
	if _fase == Fase.NADA:
		_iniciar_clipe(clip, 0.0)
	elif letal and _clip.begins_with("dano_"):
		_iniciar_clipe(clip, _posicao)
	_fim_reacao = _duracao_clip if _letal else minf(float(JANELA_REACAO.get(_clip, _duracao_clip)), _duracao_clip)
	_fase = Fase.REAGINDO


## Avança a reação um quadro de física. Até o fim da janela o clipe toca e, no tiro que não mata, o bot segura a pose; depois
## ele volta ao repouso, mais rápido que o clipe. Quem morreu toca o clipe até o fim e fica deitado no último quadro.
func _animar_reacao(delta: float) -> void:
	match _fase:
		Fase.REAGINDO:
			_posicao = minf(_posicao + delta, _fim_reacao)
			if _posicao >= _fim_reacao:
				if _letal:
					_fase = Fase.MORTO
				else:
					_fase = Fase.SEGURANDO
					_tempo_segurando = 0.0
		Fase.SEGURANDO:
			_tempo_segurando += delta
			if _tempo_segurando >= TEMPO_SEGURANDO:
				_fase = Fase.VOLTANDO
			return
		Fase.VOLTANDO:
			_posicao = maxf(_posicao - delta * VELOCIDADE_LEVANTAR, 0.0)
			if _posicao <= 0.0:
				_terminar_reacao()
				return
		_:
			return
	_anim.seek(_posicao, true)


## O bot está de pé de novo: a pose volta ao repouso do militar, a colisão volta e ele segue a vida normal.
func _terminar_reacao() -> void:
	_fase = Fase.NADA
	_letal = false
	_clipe_corpo = ""
	_anim.stop()
	_esqueleto.reset_bone_poses()
	_colisor_ligar(true)


## A animação que o tiro escolhe (ver _reagir): a cabeça dá o agachado; o fuzil automático, a rajada no corpo; quem atirou
## pelas costas (o atirador está atrás do bot, em relação à frente dele), a queda para a frente; no resto, a do tiro na barriga.
func _escolher_queda(atacante: Combatente, arma_nome: String, na_cabeca: bool) -> String:
	if na_cabeca:
		return "agachado"
	if _arma_automatica(arma_nome):
		return "rajada_corpo"
	if _atirado_das_costas(atacante):
		return "pelas_costas"
	return "tiro_barriga"


## O tiro que não mata: o dano da cabeça, o começo da queda para a frente (pelas costas) ou o dano do peito.
func _escolher_ferida(atacante: Combatente, na_cabeca: bool) -> String:
	if na_cabeca:
		return "dano_cabeca"
	if _atirado_das_costas(atacante):
		return "pelas_costas"
	return "dano_peito"


## Se o atirador está atrás do bot, em relação à frente dele.
func _atirado_das_costas(atacante: Combatente) -> bool:
	return atacante != null and (atacante.global_position - global_position).dot(-global_transform.basis.z) < 0.0


## Toca o clipe `clip` (de morte ou de dano) parado no tempo `inicio` (s). O esqueleto é mexido pela reação (ver _posicao).
func _iniciar_clipe(clip: String, inicio: float) -> void:
	var caminho := _caminho_do_clipe(clip)
	_clip = clip
	_duracao_clip = _anim.get_animation(caminho).length
	_posicao = minf(inicio, _duracao_clip)
	velocity = Vector3.ZERO
	_clipe_corpo = ""
	_anim.speed_scale = 1.0
	_anim.play(caminho)
	_anim.pause()
	_anim.seek(_posicao, true)


## O nome do clipe na biblioteca: os de dano estão em "corpo", e os de morte em "morte".
static func _caminho_do_clipe(clip: String) -> String:
	return ("corpo/" if clip.begins_with("dano_") else "morte/") + clip


## O corpo quando não está reagindo: mira parado se está atacando e vê o inimigo; anda, no ritmo da velocidade, se está se
## movendo; senão fica no repouso do militar. Só troca de clipe quando o movimento muda.
func _animar_corpo(mirando: bool) -> void:
	var horizontal := Vector2(velocity.x, velocity.z).length()
	var clipe := ""
	if mirando:
		clipe = "corpo/mirar_parado"
	elif horizontal > VELOCIDADE_PARADO:
		clipe = "corpo/andar"
	_anim.speed_scale = horizontal * REPRODUCAO_ANDAR if clipe == "corpo/andar" else 1.0
	if clipe == _clipe_corpo:
		return
	_clipe_corpo = clipe
	if clipe == "":
		_anim.stop()
		_esqueleto.reset_bone_poses()
	else:
		_anim.play(clipe, TRANSICAO_CORPO)


## Se a arma com esse nome (como aparece nas mensagens de morte) é automática, pelo catálogo de armas.
static func _arma_automatica(nome: String) -> bool:
	for id in Arma.CATALOGO:
		var d: Dictionary = Arma.CATALOGO[id]
		if String(d["nome"]) == nome:
			return bool(d["auto"])
	return false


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

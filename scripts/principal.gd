extends Node3D
## Cena principal: ambiente, o mapa (MapaArena), jogador, partida e a câmera corporal (BodycamVisual).
## Sem bots (com_bots = false, o padrão), o jogador anda sozinho e a rodada dura até ele morrer. Com com_bots = true,
## entram os bots: Azul com quatro e Laranja com cinco, em mata-mata por rodada, como num jogo de tiro tático.

## true: o cenário é a "Linha de frente" (MapaLinhaDeFrente, trincheiras e bunkers). false: a arena (MapaArena), como antes.
@export var mapa_de_guerra := false
var partida: Partida
var jogador: Jogador
var mapa: Node3D
var bodycam: BodycamVisual
var acustica: Acustica
var toque: ControlesToque
var ajustes: AjustesHud
var editor_hud: EditorHud
## Os bots estão desligados no jogo. Os testes que precisam deles ligam com_bots antes de a cena entrar na árvore.
var com_bots := false
var bots: Array[Bot] = []
## O alvo de treino: um bot parado na faixa do meio, de frente para a base azul (ver Bot.de_treino). Não atira.
const POSICAO_ALVO_TREINO := Vector3(9.0, 0.0, 0.0)
var alvo_treino: Bot
## O BODYFRAME REALISM SHADER na linha de frente: materiais, poeira e marcas de bala. Desligue para ver o mapa como antes.
## A arena não recebe o pacote: ela tem os próprios materiais, e ficam como estão.
@export var bodyframe_realismo := true
var realismo: BodyframeRealism


func _ready() -> void:
	Controles.registrar()
	# o layout do HUD que o jogador salvou (ou o de fábrica, se nunca editou)
	LayoutHud.carregar()
	_montar_ambiente()
	# o mapa é o cenário, com o chão e as paredes do limite: a arena (Military Range) ou a linha de frente (trincheiras)
	mapa = MapaLinhaDeFrente.new() if mapa_de_guerra else MapaArena.new()
	add_child(mapa)
	partida = Partida.new()
	add_child(partida)
	# cada time nasce nos seus pontos do mapa: o azul a oeste, o laranja a leste
	partida.definir_nascimentos(0, _nascimentos(0))
	partida.definir_nascimentos(1, _nascimentos(1))
	jogador = Jogador.new()
	jogador.configurar("Você", 0)
	add_child(jogador)
	partida.adicionar(jogador)
	if bodyframe_realismo and mapa_de_guerra:
		_montar_realismo()
	# o som dos disparos: a câmera do jogador é quem ouve; cada tiro (do jogador ou dos bots) chega como evento
	acustica = Acustica.new()
	add_child(acustica)
	acustica.definir_ouvinte(jogador.camera)
	jogador.disparou.connect(acustica.tocar_disparo)
	if com_bots:
		for i in 4:
			_criar_bot("Azul %d" % (i + 2), 0, i)
		for i in 5:
			_criar_bot("Laranja %d" % (i + 1), 1, i + 4)
	# o alvo de treino: um bot parado na faixa do meio, de frente para a base azul. Não atira e volta quando morre
	alvo_treino = Bot.new()
	alvo_treino.configurar("Alvo", 1)
	add_child(alvo_treino)
	alvo_treino.colocar_de_treino(_posicao_alvo_treino(), _giro_alvo_treino())
	bodycam = BodycamVisual.new()
	add_child(bodycam)
	bodycam.seguir(jogador.camera, jogador)
	partida.fase_mudou.connect(_ao_mudar_fase)
	partida.morte.connect(bodycam.registrar_morte)
	partida.partida_terminou.connect(_ao_terminar)
	jogador.acertou.connect(bodycam.marca_acerto)
	toque = ControlesToque.new()
	toque.jogador = jogador
	toque.bodycam = bodycam
	add_child(toque)
	# editar o HUD: o botão AJUSTES aparece só no celular; o editor fica fechado até o jogador abrir
	editor_hud = EditorHud.new()
	editor_hud.bodycam = bodycam
	editor_hud.toque = toque
	add_child(editor_hud)
	ajustes = AjustesHud.new()
	ajustes.toque = toque
	ajustes.editor = editor_hud
	ajustes.mostra_botao = toque.ativo
	add_child(ajustes)
	partida.iniciar()
	# no celular não há mouse para capturar; no desktop, captura como antes
	if not toque.ativo:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	bodycam.atualizar({
		"vida": jogador.vida,
		"colete": jogador.colete,
		"arma": jogador.arma.nome,
		"arma_id": jogador.arma.id,
		"municao": jogador.arma.municao,
		"reserva": jogador.arma.reserva,
		"recarregando": jogador.arma.recarregando(),
		"dinheiro": jogador.dinheiro,
		"rodada": partida.rodada,
		"fase": int(partida.fase),
		"tempo": partida.tempo,
		"placar": partida.placar,
		"vivo": jogador.vivo,
	})


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if evento.is_action_pressed(&"sair"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if evento.is_action_pressed(&"comprar"):
		var aberto: bool = not bodycam._menu.visible
		# no celular o menu são os botões do toque; o texto ao centro ficaria por cima deles
		bodycam.mostrar_menu(aberto, _texto_menu() if aberto and not toque.ativo else "")
		return
	if not bodycam._menu.visible:
		return
	for i in Partida.ITENS_COMPRA.size():
		if evento.is_action_pressed(StringName("compra_%d" % (i + 1))):
			var item: StringName = Partida.ITENS_COMPRA[i]
			var ok: bool = partida.comprar(jogador, item)
			bodycam.aviso("Comprado" if ok else "Sem dinheiro ou fora da compra", 1.5)
			return


func _criar_bot(nome_bot: String, time: int, indice: int) -> void:
	var b := Bot.new()
	b.configurar(nome_bot, time)
	b.configurar_personalidade(0.35 + 0.1 * float(indice % 5), 0.3 + 0.1 * float(indice % 4))
	add_child(b)
	b.disparou.connect(acustica.tocar_disparo)
	partida.adicionar(b)
	bots.append(b)


func _nascimentos(time: int) -> Array[Vector3]:
	return MapaLinhaDeFrente.nascimentos(time) if mapa_de_guerra else MapaArena.nascimentos(time)


func _posicao_alvo_treino() -> Vector3:
	return MapaLinhaDeFrente.POSICAO_ALVO_TREINO if mapa_de_guerra else POSICAO_ALVO_TREINO


func _giro_alvo_treino() -> float:
	return MapaLinhaDeFrente.GIRO_ALVO_TREINO if mapa_de_guerra else PI * 0.5


func _texto_menu() -> String:
	var linhas := PackedStringArray(["COMPRA", ""])
	for i in Partida.ITENS_COMPRA.size():
		linhas.append("%d   %s" % [i + 1, Partida.rotulo_compra(Partida.ITENS_COMPRA[i])])
	return "\n".join(linhas)


func _ao_mudar_fase(f: int) -> void:
	match f:
		Partida.Fase.COMPRA:
			bodycam.aviso("Compra  ·  rodada %d" % partida.rodada, 2.0)
		Partida.Fase.AO_VIVO:
			bodycam.aviso("Ao vivo", 1.5)
		Partida.Fase.FIM_DA_RODADA:
			bodycam.aviso(_texto_vencedor(), 3.0)


func _texto_vencedor() -> String:
	var v: int = partida.vencedor_da_rodada
	if v == 0:
		return "Azul vence a rodada"
	if v == 1:
		return "Laranja vence a rodada"
	return "Ninguém sobreviveu"


func _ao_terminar(vencedor: int) -> void:
	bodycam.aviso("Fim de partida  ·  %s" % ("Azul" if vencedor == 0 else "Laranja"), 60.0)


## Liga o BODYFRAME REALISM SHADER no mapa: os materiais das superfícies, a poeira no ar e a marca das balas que chegam na
## parede ou no chão. Os ajustes são os validados nas capturas da linha de frente (ver addons/bodyframe_realism/README.md).
## Feixes de luz não entram aqui: pedem uma abertura com luz de verdade (janela, buraco no teto), então são colocados à mão.
func _montar_realismo() -> void:
	realismo = BodyframeRealism.new()
	realismo.name = "Realismo"
	add_child(realismo)
	realismo.ajustar("piso_molhado", "umidade", 0.4)
	realismo.ajustar("dano", "fissuras", 0.6)
	realismo.ajustar("dano", "arranhoes", 0.3)
	realismo.ajustar("desgaste_sujeira", "desgaste", 0.4)
	realismo.ajustar("desgaste_sujeira", "sujeira", 0.6)
	realismo.ajustar("aro_luz", "forca", 0.5)
	realismo.aplicar_na_cena(mapa)
	realismo.criar_poeira(mapa, Vector3(0.0, 1.5, 0.0), Vector3(40.0, 3.0, 30.0))
	Projeteis.da_cena(jogador).impacto.connect(_marca_de_bala)


## Uma bala que termina na parede ou no chão deixa a marca. A que acerta combatente não deixa marca aqui.
func _marca_de_bala(ponto: Vector3, _normal: Vector3, alvo: Combatente) -> void:
	if alvo == null:
		realismo.registrar_impacto(ponto)


func _montar_ambiente() -> void:
	# um dia de sol sobre o mapa, como nas fotos do pacote: céu azul, o sol que faz as sombras e a luz do céu no resto. O sol não
	# ilumina a arma nem os braços (CAMADA_ARMA): eles têm a própria luz de preenchimento (ver Jogador)
	# o céu é uma imagem panorâmica (ceu_nuvens.jpg, gerada com ruído fixo): céu azul com nuvens e o chão do deserto ao fundo
	var ceu := PanoramaSkyMaterial.new()
	ceu.panorama = load("res://assets/mapa/ceu_nuvens.jpg") as Texture2D
	var sky := Sky.new()
	sky.sky_material = ceu
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.0
	if mapa_de_guerra:
		# uma névoa leve: o fundo do campo esmaece um pouco, e a distância se lê pela cor
		env.fog_enabled = true
		env.fog_light_color = Color(0.78, 0.72, 0.6)
		env.fog_density = 0.006
		env.fog_sky_affect = 0.3
	var ambiente := WorldEnvironment.new()
	ambiente.environment = env
	add_child(ambiente)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50.0, -100.0, 0.0)
	sol.light_color = Color(1.0, 0.92, 0.78)
	sol.light_energy = 3.0
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 60.0
	sol.light_cull_mask = 0xFFFFFFFF & ~Jogador.CAMADA_ARMA
	add_child(sol)

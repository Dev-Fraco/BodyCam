extends Node3D
## Cena principal: ambiente, mapa, jogador, partida e a câmera corporal (BodycamVisual).
## Sem bots (com_bots = false, o padrão), o jogador anda sozinho e a rodada dura até ele morrer. Com com_bots = true,
## entram os bots: Azul com quatro e Laranja com cinco, em mata-mata por rodada, como num jogo de tiro tático.

var mapa: Mapa
var partida: Partida
var jogador: Jogador
var bodycam: BodycamVisual
var acustica: Acustica
var toque: ControlesToque
var ajustes: AjustesHud
var editor_hud: EditorHud
## Os bots estão desligados no jogo. Os testes que precisam deles ligam com_bots antes de a cena entrar na árvore.
var com_bots := false
var bots: Array[Bot] = []


func _ready() -> void:
	Controles.registrar()
	# o layout do HUD que o jogador salvou (ou o de fábrica, se nunca editou)
	LayoutHud.carregar()
	_montar_ambiente()
	mapa = Mapa.new()
	add_child(mapa)
	mapa.construir()
	partida = Partida.new()
	add_child(partida)
	partida.definir_nascimentos(0, mapa.nascimento_azul)
	partida.definir_nascimentos(1, mapa.nascimento_laranja)
	jogador = Jogador.new()
	jogador.configurar("Você", 0)
	add_child(jogador)
	partida.adicionar(jogador)
	# o som dos disparos: a câmera do jogador é quem ouve; cada tiro (do jogador ou dos bots) chega como evento
	acustica = Acustica.new()
	add_child(acustica)
	acustica.definir_ouvinte(jogador.camera)
	# os arbustos do campo: a floresta (e o eco que se espalha nela) sai da posição real de cada um
	acustica.definir_vegetacao(mapa.arbustos.posicoes())
	jogador.disparou.connect(acustica.tocar_disparo)
	if com_bots:
		for i in 4:
			_criar_bot("Azul %d" % (i + 2), 0, i)
		for i in 5:
			_criar_bot("Laranja %d" % (i + 1), 1, i + 4)
	bodycam = BodycamVisual.new()
	add_child(bodycam)
	bodycam.seguir(jogador.camera)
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
	b.pontos_patrulha = mapa.pontos_patrulha
	add_child(b)
	b.disparou.connect(acustica.tocar_disparo)
	partida.adicionar(b)
	bots.append(b)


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


func _montar_ambiente() -> void:
	var sol := DirectionalLight3D.new()
	# sol mais baixo e mais fraco que antes: sombras longas e um mapa mais escuro. A rotação é a do galpão: a luz que
	# entra por suas aberturas (ver Galpao) só bate onde o Blender calculou
	sol.rotation_degrees = Galpao.ROTACAO_SOL
	sol.light_energy = 1.3
	sol.light_color = Color(1.0, 0.95, 0.88)
	sol.shadow_enabled = true
	add_child(sol)
	# céu HDRI real (CC0, Poly Haven): dá a luz de fundo e os reflexos do ambiente
	var ceu := PanoramaSkyMaterial.new()
	ceu.panorama = load("res://assets/ceu/kloofendal_48d_partly_cloudy_puresky_1k.hdr")
	var sky := Sky.new()
	sky.sky_material = ceu
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# luz do céu mais fraca e tonemap ACES: contraste alto, sombras fundas no quintal
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.7
	# contraste alto e cores um pouco dessaturadas, como numa câmera de segurança
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.2
	env.adjustment_saturation = 0.9
	env.fog_enabled = true
	env.fog_density = 0.0015
	env.fog_light_color = Color(0.7, 0.72, 0.75)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = env
	add_child(ambiente)
	# chuva com trovão: áudio CC0 (OpenGameArt, WuxiaScrubFriday), em loop; o trovão aparece a cada volta do arquivo
	var chuva := AudioStreamPlayer.new()
	chuva.name = "Chuva"
	var som := load("res://assets/sons/chuva/chuva_trovao.ogg") as AudioStreamOggVorbis
	som.loop = true
	chuva.stream = som
	chuva.volume_db = -8.0
	chuva.autoplay = true
	add_child(chuva)

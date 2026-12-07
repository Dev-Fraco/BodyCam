class_name BodycamVisual
extends CanvasLayer
## Câmera corporal, como no mockup: o filtro (granulado, vinheta, aberração e visão noturna), a moldura de cantos, o REC,
## o nome da câmera, o ID, a data e a hora com o fuso, a bateria e o HUD mínimo (vida, colete, munição,
## dinheiro, rodada, placar e feed). Não decide nada: mostra o que a partida manda. O que se mexe sozinho com o tempo
## está em CameraAnimacao; o desenho dos traços e do aviso, em CameraDesenho.

const COR_TEXTO := Color(0.93, 0.95, 0.9, 0.92)
const COR_REC := Color(1.0, 0.22, 0.18)
const COR_DESTAQUE := Color(1.0, 0.82, 0.25)

var _filtro_mat: ShaderMaterial
## o desfoque de movimento mede a câmera que o jogador segue (seguir) e manda o arrasto para o filtro
var _desfoque := DesfoqueMovimento.new()
var _camera: Camera3D
## as bordas escuras reagem ao corpo do jogador (BordasDinamicas): o que anda, corre e pousa vem dele
var _jogador: Jogador
var _bordas := BordasDinamicas.new()
var _enquadro: Enquadro
var _rec_linha: HBoxContainer
var _rec: Label
var _nome: Label
var _id: Label
var _relogio: Label
var _bateria_linha: HBoxContainer
var _bateria: Bateria
var _bateria_texto: Label
var _vida: Label
var _colete: Label
var _municao: Label
var _cinto: Cinto
var _dinheiro: Label
var _rodada: Label
var _placar: Label
var _status: Label
var _aviso: Label
var _menu: Label
var _feed: Label
var _tempo := 0.0
var _aviso_t := 0.0
var _acerto_t := 0.0
var _acerto_cabeca := false
var _feed_linhas := PackedStringArray()
## Blocos editáveis do HUD (rec, relogio, placar, feed, bateria, vida, municao): o LayoutHud diz onde cada um fica.
var _caixas := {}


## A moldura de cantos e a marca de acerto (um X em volta do centro, só enquanto dura). Fica sobre o filtro, então a
## lente não borra os traços.
class Enquadro extends Control:
	var acerto := 0.0
	var cabeca := false

	func _draw() -> void:
		CameraDesenho.desenhar_moldura(self, size)
		if acerto <= 0.0:
			return
		var c: Vector2 = size * 0.5
		var cor := Color(1.0, 0.25, 0.2, 1.0) if cabeca else Color(1.0, 1.0, 1.0, 1.0)
		for d in [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
			draw_line(c + d * 5.0, c + d * 10.0, cor, 2.0)


## O ponto vermelho do REC.
class PontoRec extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(20.0, 20.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		CameraDesenho.desenhar_ponto_rec(self, size * 0.5)


## O triângulo amarelo de aviso, à direita da linha do nome.
class Triangulo extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(38.0, 34.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		CameraDesenho.desenhar_triangulo(self, Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))


## A bateria: quatro barras, acesas conforme a carga. Redesenha só quando o número de barras muda.
class Bateria extends Control:
	var barras := 4:
		set(valor):
			if valor != barras:
				barras = valor
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(CameraDesenho.BAT_LARGURA + CameraDesenho.BAT_NUB + 8.0, CameraDesenho.BAT_ALTURA + 4.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		CameraDesenho.desenhar_bateria(self, Vector2(2.0, (size.y - CameraDesenho.BAT_ALTURA) * 0.5), barras)


## O cinturão de armas: a arte do mockup, sem o contador e as barras, que são desenhados por cima. O contador é pente /
## reserva da arma na mão (o soco não tem munição), e a barra da arma na mão acende. Os toques são do ControlesToque, que
## acha esta faixa pelo LayoutHud. Redesenha só quando a arma ou a munição mudam.
class Cinto extends Control:
	const ORDEM := [&"pistola", &"scar", &"soco"]
	## As três barras de baixo, em fração da arte (x0, y0, x1, y1), na mesma ordem de ORDEM.
	const BARRAS := [[0.413, 0.826, 0.4498, 0.8564], [0.4807, 0.8246, 0.5203, 0.8564], [0.5511, 0.826, 0.5875, 0.8564]]
	var _arte: Texture2D
	var _arma := &"pistola"
	var _municao := 0
	var _reserva := 0

	func _init() -> void:
		custom_minimum_size = LayoutHud.TAM_CINTO
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_arte = load("res://assets/hud/arsenal_base.png") as Texture2D

	func mostrar(arma: StringName, municao: int, reserva: int) -> void:
		if arma == _arma and municao == _municao and reserva == _reserva:
			return
		_arma = arma
		_municao = municao
		_reserva = reserva
		queue_redraw()

	func _draw() -> void:
		draw_texture_rect(_arte, Rect2(Vector2.ZERO, size), false)
		var fonte := ThemeDB.fallback_font
		# o contador (pente / reserva) fica na caixa de cima, entre as balas e a borda do SCAR
		var caixa := Rect2(size * Vector2(0.4811, 0.3122), size * Vector2(0.1363, 0.0814))
		var texto := "—" if _arma == &"soco" else "%d / %d" % [_municao, _reserva]
		var tam := int(roundf(size.y * 0.11))
		var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_string(fonte, caixa.get_center() + Vector2(-largura * 0.5, tam * 0.36), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.95, 0.97, 0.93, 0.95))
		# as três barras de baixo: a da arma na mão acende
		for i in BARRAS.size():
			var b: Array = BARRAS[i]
			var barra := Rect2(size * Vector2(b[0], b[1]), size * Vector2(b[2] - b[0], b[3] - b[1]))
			var acesa: bool = ORDEM[i] == _arma
			draw_rect(barra, Color(1.0, 1.0, 1.0, 0.95) if acesa else Color(0.5, 0.5, 0.5, 0.4))


func _init() -> void:
	layer = 10


func _ready() -> void:
	_montar()


func _process(delta: float) -> void:
	_tempo += delta
	_filtro_mat.set_shader_parameter("tempo", _tempo)
	_atualizar_desfoque(delta)
	_atualizar_bordas(delta)
	_atualizar_camera()
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.text = ""
	_acerto_t = maxf(0.0, _acerto_t - delta)
	_enquadro.acerto = _acerto_t
	_enquadro.cabeca = _acerto_cabeca
	_enquadro.queue_redraw()
	_posicionar_caixas()


## O que se mexe sozinho na câmera (ver CameraAnimacao): o REC pisca, o nome digita e treme, o ID embaralha de vez em
## quando, o relógio é o do aparelho com o fuso, e a bateria desce e pisca quando está baixa.
func _atualizar_camera() -> void:
	_rec_linha.modulate.a = 1.0 if CameraAnimacao.rec_aceso(_tempo) else 0.25
	_nome.visible_characters = CameraAnimacao.letras_em(_nome.text.length(), _tempo)
	_nome.modulate.a = CameraAnimacao.opacidade_nome(_tempo)
	_id.text = CameraAnimacao.id_em(_tempo)
	var fuso: Dictionary = Time.get_time_zone_from_system()
	_relogio.text = CameraAnimacao.linha_data_hora(Time.get_datetime_dict_from_system(), int(fuso.get("bias", 0)))
	var nivel := CameraAnimacao.bateria_em(_tempo)
	_bateria_texto.text = "%d%%" % nivel
	_bateria.barras = CameraAnimacao.barras_da_bateria(nivel)
	_bateria_linha.modulate.a = 1.0 if CameraAnimacao.bateria_visivel(nivel, _tempo) else 0.15


## A câmera que o desfoque de movimento acompanha (a do jogador): cada quadro mede quanto ela girou e andou.
## O jogador (se vier) diz se anda, corre ou pousa, para as bordas escuras reagirem a ele.
func seguir(camera: Camera3D, jogador: Jogador = null) -> void:
	_camera = camera
	_jogador = jogador


## Manda para o filtro o arrasto da imagem, medido na câmera do jogador. Parado, a imagem fica nítida.
func _atualizar_desfoque(delta: float) -> void:
	if not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return
	var tela := get_viewport().get_visible_rect().size
	var aspecto := tela.x / maxf(tela.y, 1.0)
	_desfoque.atualizar(_camera, delta, aspecto)
	_filtro_mat.set_shader_parameter("arrasto", _desfoque.arrasto)
	_filtro_mat.set_shader_parameter("zoom_arrasto", _desfoque.zoom)
	_filtro_mat.set_shader_parameter("giro_arrasto", _desfoque.giro)
	_filtro_mat.set_shader_parameter("aspecto", aspecto)


## As bordas escuras: parado, levemente; andando, um pouco mais; correndo, mais forte e com a oscilação da passada; no
## pouso, um tranco. Sem jogador (nos testes), as bordas ficam como parado.
func _atualizar_bordas(delta: float) -> void:
	var no_chao := true
	var velocidade := 0.0
	var vel_y := 0.0
	var ciclo := 0.0
	if is_instance_valid(_jogador):
		var v := _jogador.velocity
		no_chao = _jogador.is_on_floor()
		velocidade = Vector2(v.x, v.z).length()
		vel_y = v.y
		ciclo = _jogador.fase_da_passada()
	_bordas.atualizar(delta, no_chao, velocidade, vel_y, ciclo)
	_filtro_mat.set_shader_parameter("bordas", _bordas.escuro)
	_filtro_mat.set_shader_parameter("faixa_bordas", _bordas.faixa)
	_filtro_mat.set_shader_parameter("oscilacao_bordas", _bordas.oscilacao)


## O bloco editável de um id (rec, relogio, placar, feed, bateria, vida, municao), para o editor do HUD medir e arrastar.
func caixa(id: String) -> VBoxContainer:
	return _caixas.get(id)


## Põe cada bloco editável onde o LayoutHud manda, com a escala dele. O canto de âncora fica parado quando o texto cresce.
func _posicionar_caixas() -> void:
	var tela := get_viewport().get_visible_rect().size
	for id in _caixas:
		var v: VBoxContainer = _caixas[id]
		v.pivot_offset = Vector2.ZERO
		v.scale = Vector2.ONE * LayoutHud.escala(id)
		v.position = LayoutHud.topo_do_bloco(id, tela, v.size)


## Mostra o estado da partida: d traz vida, colete, arma, munição, dinheiro, fase, tempo, placar, rodada e vivo.
func atualizar(d: Dictionary) -> void:
	_vida.text = "VIDA  %d" % int(d["vida"])
	_colete.text = "COLETE  %d" % int(d["colete"])
	var recarga := "   RECARREGANDO" if bool(d["recarregando"]) else ""
	var arma_id: StringName = d.get("arma_id", &"pistola")
	_cinto.mostrar(arma_id, int(d["municao"]), int(d["reserva"]))
	if arma_id == &"soco":
		_municao.text = String(d["arma"])
	else:
		_municao.text = "%s   %d / %d%s" % [String(d["arma"]), int(d["municao"]), int(d["reserva"]), recarga]
	_dinheiro.text = "$ %d" % int(d["dinheiro"])
	_rodada.text = "RODADA %d   ·   %s   ·   %s" % [int(d["rodada"]), _nome_fase(int(d["fase"])), _formatar(float(d["tempo"]))]
	var placar: Array = d["placar"]
	_placar.text = "AZUL  %d  :  %d  LARANJA" % [int(placar[0]), int(placar[1])]
	_status.text = "" if bool(d["vivo"]) else "ELIMINADO  ·  aguarde a próxima rodada"


func aviso(texto: String, duracao: float) -> void:
	_aviso.text = texto
	_aviso_t = duracao


func registrar_morte(quem: String, causa: String, arma_nome: String, na_cabeca: bool) -> void:
	var linha: String
	if causa == "":
		linha = "%s caiu" % quem
	else:
		linha = "%s  [%s]  %s%s" % [causa, arma_nome, quem, "  ·  cabeça" if na_cabeca else ""]
	_feed_linhas.append(linha)
	while _feed_linhas.size() > 5:
		_feed_linhas.remove_at(0)
	_feed.text = "\n".join(_feed_linhas)


func marca_acerto(na_cabeca: bool) -> void:
	_acerto_t = 0.18
	_acerto_cabeca = na_cabeca


func mostrar_menu(aberto: bool, linhas: String = "") -> void:
	_menu.visible = aberto
	_menu.text = linhas


func menu_aberto() -> bool:
	return _menu.visible


func _montar() -> void:
	var filtro := ColorRect.new()
	filtro.set_anchors_preset(Control.PRESET_FULL_RECT)
	filtro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filtro_mat = ShaderMaterial.new()
	_filtro_mat.shader = load("res://shaders/bodycam.gdshader") as Shader
	filtro.material = _filtro_mat
	add_child(filtro)

	# a moldura escura de GoPro: as bordas pretas arredondadas do mockup, sobre a lente e sob o HUD
	var moldura := TextureRect.new()
	moldura.texture = load("res://assets/hud/moldura_gopro.png") as Texture2D
	moldura.set_anchors_preset(Control.PRESET_FULL_RECT)
	moldura.stretch_mode = TextureRect.STRETCH_SCALE
	# sem isso, o tamanho mínimo da textura (1672 x 941) estica a moldura para fora da tela: só o canto de cima à esquerda aparecia
	moldura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moldura)

	_enquadro = Enquadro.new()
	_enquadro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_enquadro)

	var topo_esq := _caixa_editavel("rec")
	_rec_linha = _linha(topo_esq, 14)
	_rec_linha.add_child(PontoRec.new())
	_rec = _rotulo_camera(_rec_linha, "REC", 30, 3)

	var topo_dir := _caixa_editavel("relogio")
	topo_dir.alignment = BoxContainer.ALIGNMENT_BEGIN
	var linha_cam := _linha(topo_dir, 26, BoxContainer.ALIGNMENT_END)
	_nome = _rotulo_camera(linha_cam, CameraAnimacao.NOME_CAMERA, 27, 3)
	# a largura do nome é a do texto inteiro: ao digitar, a linha da câmera não anda
	_nome.custom_minimum_size.x = _nome.get_minimum_size().x
	_id = _rotulo_camera(linha_cam, CameraAnimacao.ID_CAMERA, 27, 3)
	linha_cam.add_child(Triangulo.new())
	_relogio = _rotulo_camera(topo_dir, "", 27, 3, HORIZONTAL_ALIGNMENT_RIGHT)

	var topo_centro := _caixa_editavel("placar")
	_placar = _rotulo(topo_centro, "", 18, COR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	_rodada = _rotulo(topo_centro, "", 15, COR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)

	_feed = _rotulo(_caixa_editavel("feed"), "", 14, COR_TEXTO)

	var esq_bat := _caixa_editavel("bateria")
	_bateria_linha = _linha(esq_bat, 12)
	_bateria = Bateria.new()
	_bateria_linha.add_child(_bateria)
	_bateria_texto = _rotulo_camera(_bateria_linha, "%d%%" % CameraAnimacao.BATERIA_INICIAL, 36, 4)

	var base_esq := _caixa_editavel("vida")
	_vida = _rotulo(base_esq, "", 24, COR_TEXTO)
	_colete = _rotulo(base_esq, "", 18, COR_TEXTO)

	var base_dir := _caixa_editavel("municao")
	_municao = _rotulo(base_dir, "", 22, COR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)
	_dinheiro = _rotulo(base_dir, "", 18, COR_DESTAQUE, HORIZONTAL_ALIGNMENT_RIGHT)

	_cinto = Cinto.new()
	_caixa_editavel("arsenal").add_child(_cinto)

	_status = _rotulo(_caixa(Control.PRESET_CENTER_BOTTOM, true), "", 20, COR_REC, HORIZONTAL_ALIGNMENT_CENTER)

	var centro := _caixa(Control.PRESET_CENTER, false)
	_aviso = _rotulo(centro, "", 30, COR_DESTAQUE, HORIZONTAL_ALIGNMENT_CENTER)
	_menu = _rotulo(_caixa(Control.PRESET_CENTER_RIGHT, false), "", 20, COR_TEXTO)
	_menu.visible = false


## Bloco que o LayoutHud posiciona (sem âncora do Godot): o canto de âncora e a escala vêm do layout salvo.
func _caixa_editavel(id: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_caixas[id] = v
	return v


func _caixa(preset: Control.LayoutPreset, de_baixo: bool) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 16)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# caixas que moram na direita crescem para a esquerda, e as de baixo crescem para cima: nada sai da tela
	if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT]:
		v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if de_baixo:
		v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(v)
	return v


## Uma linha de itens lado a lado dentro de um bloco. Não toma os cliques: o bloco inteiro é do editor.
func _linha(pai: Node, separacao: int,
		alinha: BoxContainer.AlignmentMode = BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = alinha
	h.add_theme_constant_override("separation", separacao)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(h)
	return h


func _rotulo(pai: Node, texto: String, tamanho: int, cor: Color = COR_TEXTO,
		alinha: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = alinha
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	return l


## Texto da câmera, como no mockup: branco, com contorno preto e sem sombra. O contorno deixa o texto legível em qualquer cena.
func _rotulo_camera(pai: Node, texto: String, tamanho: int, contorno: int,
		alinha: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = alinha
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", CameraDesenho.COR_LUZ)
	l.add_theme_color_override("font_outline_color", CameraDesenho.COR_TRACO)
	l.add_theme_constant_override("outline_size", contorno)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	return l


static func _nome_fase(f: int) -> String:
	match f:
		0:
			return "COMPRA"
		1:
			return "AO VIVO"
		2:
			return "FIM DA RODADA"
		_:
			return "FIM DE PARTIDA"


static func _formatar(t: float) -> String:
	# sem adversários (modo livre) o relógio não conta: o tempo fica negativo e o HUD mostra traços
	if t < 0.0:
		return "--:--"
	var s: int = maxi(0, int(ceilf(t)))
	return "%d:%02d" % [s / 60, s % 60]

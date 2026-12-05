class_name BodycamVisual
extends CanvasLayer
## Câmera corporal: o filtro (granulado, vinheta, aberração e visão noturna), o REC e o relógio, e o HUD mínimo
## (vida, colete, munição, dinheiro, rodada e placar). Não decide nada: mostra o que a partida manda.

const COR_TEXTO := Color(0.93, 0.95, 0.9, 0.92)
const COR_REC := Color(1.0, 0.22, 0.18)
const COR_DESTAQUE := Color(1.0, 0.82, 0.25)

var _filtro_mat: ShaderMaterial
## o desfoque de movimento mede a câmera que o jogador segue (seguir) e manda o arrasto para o filtro
var _desfoque := DesfoqueMovimento.new()
var _camera: Camera3D
var _rec: Label
var _relogio: Label
var _info: Label
var _vida: Label
var _colete: Label
var _municao: Label
var _dinheiro: Label
var _rodada: Label
var _placar: Label
var _status: Label
var _aviso: Label
var _menu: Label
var _feed: Label
var _mira: Mira
var _tempo := 0.0
var _aviso_t := 0.0
var _acerto_t := 0.0
var _acerto_cabeca := false
var _feed_linhas := PackedStringArray()
## Blocos editáveis do HUD (rec, relógio, placar, vida, munição): o LayoutHud diz onde cada um fica.
var _caixas := {}


class Mira extends Control:
	var abertura := 6.0
	var acerto := 0.0
	var cabeca := false

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var cor := Color(1.0, 1.0, 1.0, 0.85)
		if acerto > 0.0:
			cor = Color(1.0, 0.25, 0.2, 1.0) if cabeca else Color(1.0, 1.0, 1.0, 1.0)
		var tam := 7.0
		draw_line(c + Vector2(-abertura - tam, 0.0), c + Vector2(-abertura, 0.0), cor, 2.0)
		draw_line(c + Vector2(abertura, 0.0), c + Vector2(abertura + tam, 0.0), cor, 2.0)
		draw_line(c + Vector2(0.0, -abertura - tam), c + Vector2(0.0, -abertura), cor, 2.0)
		draw_line(c + Vector2(0.0, abertura), c + Vector2(0.0, abertura + tam), cor, 2.0)
		draw_circle(c, 1.2, cor)


func _init() -> void:
	layer = 10


func _ready() -> void:
	_montar()


func _process(delta: float) -> void:
	_tempo += delta
	_filtro_mat.set_shader_parameter("tempo", _tempo)
	_atualizar_desfoque(delta)
	_rec.modulate.a = 1.0 if fmod(_tempo, 1.2) < 0.8 else 0.25
	_relogio.text = Time.get_datetime_string_from_system().replace("T", "   ")
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.text = ""
	_acerto_t = maxf(0.0, _acerto_t - delta)
	_mira.acerto = _acerto_t
	_mira.cabeca = _acerto_cabeca
	_mira.queue_redraw()
	_posicionar_caixas()


## A câmera que o desfoque de movimento acompanha (a do jogador): cada quadro mede quanto ela girou e andou.
func seguir(camera: Camera3D) -> void:
	_camera = camera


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


## O bloco editável de um id (rec, relogio, placar, vida, municao), para o editor do HUD medir e arrastar.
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


## Mostra o estado da partida: d traz vida, colete, arma, munição, dinheiro, fase, tempo, placar, rodada, vivo e abertura.
func atualizar(d: Dictionary) -> void:
	_vida.text = "VIDA  %d" % int(d["vida"])
	_colete.text = "COLETE  %d" % int(d["colete"])
	var recarga := "   RECARREGANDO" if bool(d["recarregando"]) else ""
	_municao.text = "%s   %d / %d%s" % [String(d["arma"]), int(d["municao"]), int(d["reserva"]), recarga]
	_dinheiro.text = "$ %d" % int(d["dinheiro"])
	_rodada.text = "RODADA %d   ·   %s   ·   %s" % [int(d["rodada"]), _nome_fase(int(d["fase"])), _formatar(float(d["tempo"]))]
	var placar: Array = d["placar"]
	_placar.text = "AZUL  %d  :  %d  LARANJA" % [int(placar[0]), int(placar[1])]
	_status.text = "" if bool(d["vivo"]) else "ELIMINADO  ·  aguarde a próxima rodada"
	_mira.abertura = 4.0 + float(d["abertura"]) * 600.0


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

	_mira = Mira.new()
	_mira.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mira)

	var topo_esq := _caixa_editavel("rec")
	_rec = _rotulo(topo_esq, "●  REC", 26, COR_REC)
	_info = _rotulo(topo_esq, "CAM 01   ·   CORPORAL", 16)

	var topo_dir := _caixa_editavel("relogio")
	topo_dir.alignment = BoxContainer.ALIGNMENT_BEGIN
	_relogio = _rotulo(topo_dir, "", 16, COR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)
	_feed = _rotulo(topo_dir, "", 14, COR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)

	var topo_centro := _caixa_editavel("placar")
	_placar = _rotulo(topo_centro, "", 18, COR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	_rodada = _rotulo(topo_centro, "", 15, COR_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)

	var base_esq := _caixa_editavel("vida")
	_vida = _rotulo(base_esq, "", 24, COR_TEXTO)
	_colete = _rotulo(base_esq, "", 18, COR_TEXTO)

	var base_dir := _caixa_editavel("municao")
	_municao = _rotulo(base_dir, "", 22, COR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)
	_dinheiro = _rotulo(base_dir, "", 18, COR_DESTAQUE, HORIZONTAL_ALIGNMENT_RIGHT)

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
	var s: int = maxi(0, int(ceilf(t)))
	return "%d:%02d" % [s / 60, s % 60]

class_name EditorHud
extends CanvasLayer
## Editor do HUD (celular): arraste um bloco ou botão para outro lugar e use − e + para o tamanho. Salvar grava no
## aparelho; Cancelar volta ao layout de antes de abrir; Padrão volta ao layout de fábrica (só salva com Salvar).
## Enquanto o editor está na tela, os toques são dele: o joystick e os botões do jogo param.

const BARRA_LARGURA := 520.0
const BARRA_ALTURA := 64.0
const PASSO_ESCALA := 0.1
const FOLGA := 10.0
const ESPACO := 4.0
## Botões da barra, da esquerda para a direita: nome, rótulo e largura.
const BARRA := [["menos", "−", 72.0], ["mais", "+", 72.0], ["padrao", "PADRÃO", 116.0],
	["cancelar", "CANCELAR", 124.0], ["salvar", "SALVAR", 100.0]]

var bodycam: BodycamVisual
var toque: ControlesToque
var ativo := false

var _selecionado := ""
var _dedo := -1
var _pegada := Vector2.ZERO
var _foto := {}
var _desenho: Control


class _Desenho extends Control:
	var dono: EditorHud

	func _draw() -> void:
		dono._desenhar(self)


func _init() -> void:
	layer = 20


func _ready() -> void:
	visible = false
	_desenho = _Desenho.new()
	_desenho.dono = self
	_desenho.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desenho)


func _process(_delta: float) -> void:
	if ativo:
		_desenho.queue_redraw()


## Abre o editor. O layout atual fica guardado, para Cancelar voltar a ele.
func abrir() -> void:
	_foto = LayoutHud.snapshot()
	_selecionado = ""
	_dedo = -1
	ativo = true
	visible = true
	LayoutHud.bloqueia_toque = true
	toque.soltar_tudo()


## Elemento que está selecionado (para o teste).
func selecionado() -> String:
	return _selecionado


## Centro de um botão da barra, na tela (para o teste).
func centro_botao(nome: String) -> Vector2:
	return _retangulos_barra()[nome].get_center()


func _fechar(salvar_mudancas: bool) -> void:
	if salvar_mudancas:
		LayoutHud.salvar()
	else:
		LayoutHud.restaurar(_foto)
	ativo = false
	visible = false
	_dedo = -1
	LayoutHud.bloqueia_toque = false


func _input(evento: InputEvent) -> void:
	if not ativo:
		return
	if evento is InputEventScreenTouch:
		var t := evento as InputEventScreenTouch
		if t.pressed:
			_pressionar(t.index, t.position)
		elif t.index == _dedo:
			_dedo = -1
		get_viewport().set_input_as_handled()
	elif evento is InputEventScreenDrag:
		var d := evento as InputEventScreenDrag
		if d.index == _dedo:
			_arrastar(d.position)
		get_viewport().set_input_as_handled()


func _pressionar(indice: int, pos: Vector2) -> void:
	var nome := _botao_da_barra(pos)
	if nome != "":
		_acao_da_barra(nome)
		return
	# um dedo de cada vez, e nada que caia na barra seleciona um elemento
	if _dedo != -1 or _na_barra(pos):
		return
	_selecionado = _elemento_em(pos)
	if _selecionado == "":
		return
	_dedo = indice
	_pegada = pos - LayoutHud.ponto(_selecionado, _tela())


func _arrastar(pos: Vector2) -> void:
	if _selecionado == "":
		return
	var tela := _tela()
	LayoutHud.mover(_selecionado, (pos - _pegada).clamp(Vector2.ZERO, tela), tela)


func _acao_da_barra(nome: String) -> void:
	match nome:
		"menos":
			_mudar_escala(-PASSO_ESCALA)
		"mais":
			_mudar_escala(PASSO_ESCALA)
		"padrao":
			LayoutHud.restaurar_padrao()
		"cancelar":
			_fechar(false)
		"salvar":
			_fechar(true)


func _mudar_escala(passo: float) -> void:
	if _selecionado != "":
		LayoutHud.definir_escala(_selecionado, snappedf(LayoutHud.escala(_selecionado) + passo, 0.01))


func _tela() -> Vector2:
	return get_viewport().get_visible_rect().size


## Elemento sob o dedo: primeiro os botões, depois os blocos. "" se nenhum.
func _elemento_em(pos: Vector2) -> String:
	var tela := _tela()
	for id in LayoutHud.BOTOES:
		if pos.distance_to(LayoutHud.ponto(id, tela)) <= toque.raio_do(id) + FOLGA:
			return id
	for id in LayoutHud.BLOCOS:
		if _retangulo_do_bloco(id).grow(FOLGA).has_point(pos):
			return id
	return ""


## Retângulo de um bloco do HUD na tela, já com a escala do layout.
func _retangulo_do_bloco(id: String) -> Rect2:
	var v := bodycam.caixa(id)
	return Rect2(LayoutHud.topo_do_bloco(id, _tela(), v.size), v.size * LayoutHud.escala(id))


func _barra() -> Rect2:
	var t := _tela()
	return Rect2(t.x * 0.5 - BARRA_LARGURA * 0.5, t.y - BARRA_ALTURA - 8.0, BARRA_LARGURA, BARRA_ALTURA)


func _retangulos_barra() -> Dictionary:
	var r := {}
	var y := _barra().position.y + 10.0
	var x := _barra().position.x + FOLGA
	for b in BARRA:
		r[b[0]] = Rect2(x, y, b[2], BARRA_ALTURA - 20.0)
		x += float(b[2]) + ESPACO
	return r


func _na_barra(pos: Vector2) -> bool:
	return _barra().has_point(pos)


func _botao_da_barra(pos: Vector2) -> String:
	var r := _retangulos_barra()
	for nome in r:
		if (r[nome] as Rect2).has_point(pos):
			return nome
	return ""


func _cor(id: String) -> Color:
	return Color(1.0, 0.82, 0.25, 1.0) if id == _selecionado else Color(1.0, 1.0, 1.0, 0.75)


func _desenhar(c: Control) -> void:
	if not ativo:
		return
	var fonte := ThemeDB.fallback_font
	c.draw_rect(Rect2(Vector2.ZERO, _tela()), Color(0.0, 0.0, 0.0, 0.2), true)
	for id in LayoutHud.BOTOES:
		var cor := _cor(id)
		var centro := LayoutHud.ponto(id, _tela())
		var raio := toque.raio_do(id)
		c.draw_arc(centro, raio + 6.0, 0.0, TAU, 40, cor, 3.0)
		# os botões já trazem o nome dentro do círculo; só o joystick (sem nome dentro) leva um rótulo
		if id == "joystick":
			var largura := fonte.get_string_size("JOYSTICK", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			c.draw_string(fonte, centro + Vector2(-largura * 0.5, -raio - 14.0), "JOYSTICK", HORIZONTAL_ALIGNMENT_LEFT,
				-1, 14, cor)
	for id in LayoutHud.BLOCOS:
		var r := _retangulo_do_bloco(id)
		var cor := _cor(id)
		c.draw_rect(r.grow(6.0), cor, false, 3.0)
		# o nome fica acima do bloco; se ele estiver colado no topo da tela, fica abaixo
		var y := r.position.y - 10.0
		if y < 16.0:
			y = r.end.y + 22.0
		c.draw_string(fonte, Vector2(r.position.x, y), LayoutHud.NOMES[id], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cor)
	_desenhar_barra(c, fonte)


func _desenhar_barra(c: Control, fonte: Font) -> void:
	var barra := _barra()
	c.draw_rect(barra, Color(0.0, 0.0, 0.0, 0.85), true)
	c.draw_rect(barra, Color(1.0, 1.0, 1.0, 0.4), false, 2.0)
	var r := _retangulos_barra()
	for b in BARRA:
		var caixa: Rect2 = r[b[0]]
		c.draw_rect(caixa, Color(1.0, 1.0, 1.0, 0.12), true)
		c.draw_rect(caixa, Color(1.0, 1.0, 1.0, 0.5), false, 2.0)
		c.draw_string(fonte, caixa.position + Vector2(0.0, caixa.size.y * 0.5 + 6.0), b[1],
			HORIZONTAL_ALIGNMENT_CENTER, caixa.size.x, 16, Color(1.0, 1.0, 1.0, 0.95))
	var info := "toque em um elemento e arraste"
	if _selecionado != "":
		info = "%s   ·   %d%%" % [LayoutHud.NOMES[_selecionado], roundi(LayoutHud.escala(_selecionado) * 100.0)]
	c.draw_string(fonte, Vector2(barra.position.x, barra.position.y - 12.0), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
		Color(1.0, 1.0, 1.0, 0.95))

class_name AjustesHud
extends CanvasLayer
## Ajustes do celular: um botão AJUSTES no canto superior esquerdo, logo abaixo do REC. Abre um painel com Editar HUD,
## Restaurar HUD padrão e Fechar. Só aparece no celular (mostra_botao). Enquanto o painel está aberto, os toques são dele.

const BOTAO := Rect2(72.0, 144.0, 140.0, 44.0)
const OPCOES := ["EDITAR HUD", "RESTAURAR HUD PADRÃO", "FECHAR"]
const PAINEL_LARGURA := 440.0
const PAINEL_ALTURA := 320.0

var toque: ControlesToque
var editor: EditorHud
var mostra_botao := false
var _aberto := false
var _desenho: Control


class _Desenho extends Control:
	var dono: AjustesHud

	func _draw() -> void:
		dono._desenhar(self)


func _init() -> void:
	layer = 12


func _ready() -> void:
	_desenho = _Desenho.new()
	_desenho.dono = self
	_desenho.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desenho)


func _process(_delta: float) -> void:
	_desenho.visible = mostra_botao and not editor.ativo
	if _desenho.visible:
		_desenho.queue_redraw()


## O painel de ajustes está aberto? (para o teste)
func aberto() -> bool:
	return _aberto


## Retângulo na tela da opção i do painel (0 Editar HUD, 1 Restaurar, 2 Fechar). O teste toca nele.
func opcao_rect(i: int) -> Rect2:
	var p := _painel()
	return Rect2(p.position.x + 50.0, p.position.y + 80.0 + float(i) * 72.0, p.size.x - 100.0, 56.0)


func _input(evento: InputEvent) -> void:
	if not mostra_botao or editor.ativo:
		return
	if not (evento is InputEventScreenTouch) or not (evento as InputEventScreenTouch).pressed:
		return
	var pos := (evento as InputEventScreenTouch).position
	if _aberto:
		get_viewport().set_input_as_handled()
		var i := _opcao_em(pos)
		if i >= 0:
			_escolher(i)
		elif not _painel().has_point(pos):
			_fechar()
		return
	if BOTAO.has_point(pos):
		get_viewport().set_input_as_handled()
		_aberto = true
		LayoutHud.bloqueia_toque = true
		toque.soltar_tudo()


func _tela() -> Vector2:
	return get_viewport().get_visible_rect().size


func _painel() -> Rect2:
	var t := _tela()
	return Rect2(t.x * 0.5 - PAINEL_LARGURA * 0.5, t.y * 0.5 - PAINEL_ALTURA * 0.5, PAINEL_LARGURA, PAINEL_ALTURA)


func _opcao_em(pos: Vector2) -> int:
	for i in OPCOES.size():
		if opcao_rect(i).has_point(pos):
			return i
	return -1


func _escolher(i: int) -> void:
	match i:
		0:
			# o editor abre no quadro seguinte, para o mesmo toque não chegar a ele
			_aberto = false
			call_deferred("_abrir_editor")
		1:
			LayoutHud.restaurar_padrao()
			LayoutHud.salvar()
			_fechar()
		2:
			_fechar()


func _abrir_editor() -> void:
	editor.abrir()


func _fechar() -> void:
	_aberto = false
	LayoutHud.bloqueia_toque = false


func _desenhar(c: Control) -> void:
	var fonte := ThemeDB.fallback_font
	c.draw_rect(BOTAO, Color(0.0, 0.0, 0.0, 0.5), true)
	c.draw_rect(BOTAO, Color(1.0, 1.0, 1.0, 0.55), false, 2.0)
	c.draw_string(fonte, BOTAO.position + Vector2(0.0, BOTAO.size.y * 0.5 + 6.0), "AJUSTES",
		HORIZONTAL_ALIGNMENT_CENTER, BOTAO.size.x, 16, Color(1.0, 1.0, 1.0, 0.9))
	if not _aberto:
		return
	c.draw_rect(Rect2(Vector2.ZERO, _tela()), Color(0.0, 0.0, 0.0, 0.45), true)
	var p := _painel()
	c.draw_rect(p, Color(0.06, 0.07, 0.08, 0.96), true)
	c.draw_rect(p, Color(1.0, 1.0, 1.0, 0.5), false, 2.0)
	c.draw_string(fonte, p.position + Vector2(0.0, 46.0), "AJUSTES", HORIZONTAL_ALIGNMENT_CENTER, p.size.x, 22,
		Color(1.0, 0.82, 0.25))
	for i in OPCOES.size():
		var r := opcao_rect(i)
		c.draw_rect(r, Color(1.0, 1.0, 1.0, 0.12), true)
		c.draw_rect(r, Color(1.0, 1.0, 1.0, 0.5), false, 2.0)
		c.draw_string(fonte, r.position + Vector2(0.0, r.size.y * 0.5 + 6.0), OPCOES[i], HORIZONTAL_ALIGNMENT_CENTER,
			r.size.x, 18, Color(1.0, 1.0, 1.0, 0.95))

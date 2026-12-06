class_name ControlesToque
extends CanvasLayer
## Controles de toque para celular. Um dedo no joystick (esquerda) anda, e quanto mais ele é empurrado mais rápido o
## boneco vai, até correr; arrastar na metade direita gira o olhar; os botões atiram, agacham, pulam, recarregam, abrem
## a compra e ligam ou desligam a mira (MIRAR: um toque liga, o próximo desliga). Quase todo toque manda a mesma ação do
## teclado (InputEventAction), então o jogo não sabe de qual aparelho veio o comando. A mira é a exceção: fica guardada
## no jogador, porque o toque só alterna e não segura.

const LIMIAR_JOYSTICK := 0.12
const SENSIBILIDADE_TOQUE := 1.4
const RAIO_JOYSTICK := 95.0
const ALCANCE_JOYSTICK := 150.0
## Raio de cada botão antes da escala do layout (a posição e a escala vêm do LayoutHud).
const RAIO_BOTAO := {"recarregar": 50.0, "mirar": 60.0, "atirar": 80.0, "agachar": 55.0, "pular": 55.0,
	"comprar": 40.0, "lanterna": 45.0}
const ROTULO_BOTAO := {"recarregar": "RECARGA", "mirar": "MIRAR", "atirar": "ATIRAR", "agachar": "AGACHAR",
	"pular": "PULAR", "comprar": "COMPRA", "lanterna": "LANTERNA"}

## Só liga em celular (Android e iOS). No desktop fica desligado; o teste liga à mão.
var ativo := false
var jogador: Jogador
var bodycam: BodycamVisual

var _desenho: Control
var _toques := {}
var _forcas := {}
var _dedo_joystick := -1
var _joy_vetor := Vector2.ZERO


class _Desenho extends Control:
	var dono: ControlesToque

	func _draw() -> void:
		dono._desenhar(self)


static func dispositivo_de_toque() -> bool:
	return OS.has_feature("mobile")


func _init() -> void:
	layer = 11


func _ready() -> void:
	ativo = dispositivo_de_toque()
	_desenho = _Desenho.new()
	_desenho.dono = self
	_desenho.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desenho)


func _process(_delta: float) -> void:
	_desenho.visible = ativo
	if ativo:
		_desenho.queue_redraw()


func _input(evento: InputEvent) -> void:
	if not ativo:
		return
	if LayoutHud.bloqueia_toque:
		soltar_tudo()  # o menu de ajustes ou o editor do HUD estão na tela: os toques são deles
		return
	if evento is InputEventScreenTouch:
		var t := evento as InputEventScreenTouch
		if t.pressed:
			_pressionar(t.index, t.position)
		else:
			_soltar(t.index)
		get_viewport().set_input_as_handled()
	elif evento is InputEventScreenDrag:
		var d := evento as InputEventScreenDrag
		_arrastar(d.index, d.position, d.relative)
		get_viewport().set_input_as_handled()


func _notification(o: int) -> void:
	# ao sair do app, solta tudo: sem isso uma tecla virtual pode ficar presa
	if o == NOTIFICATION_APPLICATION_FOCUS_OUT or o == NOTIFICATION_APPLICATION_PAUSED:
		soltar_tudo()


## Solta todas as ações que o toque segurava.
func soltar_tudo() -> void:
	for acao in _forcas.keys():
		_mandar(acao, 0.0)
	_toques.clear()
	_dedo_joystick = -1
	_joy_vetor = Vector2.ZERO


## Posição do botão de uma ação, na tela (para o teste e para quem for ajustar o layout).
func posicao_do_botao(acao: StringName) -> Vector2:
	for b in _botoes():
		if b["acao"] == acao:
			return _centro_de(b)
	return Vector2.ZERO


func _centro_de(b: Dictionary) -> Vector2:
	if b.has("retangulo"):
		return (b["retangulo"] as Rect2).get_center()
	return b["centro"]


func centro_do_joystick() -> Vector2:
	return _centro_joystick()


func _tamanho() -> Vector2:
	return get_viewport().get_visible_rect().size


func _centro_joystick() -> Vector2:
	return LayoutHud.ponto("joystick", _tamanho())


## Raio atual de um botão ou do joystick, já com a escala do layout.
func raio_do(id: String) -> float:
	var base: float = RAIO_JOYSTICK if id == "joystick" else float(RAIO_BOTAO[id])
	return base * LayoutHud.escala(id)


func _botao(centro: Vector2, raio: float, acao: StringName, rotulo: String) -> Dictionary:
	return {"centro": centro, "raio": raio, "acao": acao, "rotulo": rotulo}


## Os botões na posição atual da tela. Os de compra só existem com o menu aberto.
func _botoes() -> Array:
	var t := _tamanho()
	var botoes: Array = []
	for acao in LayoutHud.BOTOES:
		if acao == "joystick":
			continue
		botoes.append(_botao(LayoutHud.ponto(acao, t), raio_do(acao), StringName(acao), ROTULO_BOTAO[acao]))
	if bodycam != null and bodycam.menu_aberto():
		for i in Partida.ITENS_COMPRA.size():
			botoes.append({
				"retangulo": Rect2(24.0, 150.0 + 62.0 * i, 300.0, 52.0),
				"acao": StringName("compra_%d" % (i + 1)),
				"rotulo": "%d   %s" % [i + 1, Partida.rotulo_compra(Partida.ITENS_COMPRA[i])],
			})
	return botoes


func _botao_em(pos: Vector2) -> Dictionary:
	for b in _botoes():
		if b.has("retangulo"):
			if (b["retangulo"] as Rect2).grow(4.0).has_point(pos):
				return b
		elif pos.distance_to(b["centro"]) <= float(b["raio"]) + 4.0:
			return b
	return {}


## A arma do cinturão sob o toque: a pistola à esquerda, o SCAR no meio e o soco à direita. Vazio se o toque não está no
## cinturão. A faixa é a que o LayoutHud põe na tela, com a escala do layout.
func _arma_em(pos: Vector2) -> StringName:
	var faixa := LayoutHud.retangulo("arsenal", _tamanho(), LayoutHud.TAM_CINTO)
	if not faixa.grow(6.0).has_point(pos):
		return &""
	var frac := (pos.x - faixa.position.x) / faixa.size.x
	if frac < 0.3:
		return &"pistola"
	if frac < 0.7:
		return &"scar"
	return &"soco"


func _pressionar(indice: int, pos: Vector2) -> void:
	# o cinturão de armas vem antes dos botões: um toque pega a arma (ou volta a ela, com a munição que tinha)
	var escolhida := _arma_em(pos)
	if escolhida != &"":
		_toques[indice] = {"tipo": "arma"}
		if jogador != null and jogador.vivo:
			jogador.pegar_arma(escolhida)
		return
	var b := _botao_em(pos)
	if not b.is_empty():
		if b["acao"] == &"mirar":
			# MIRAR não segura: cada toque liga ou desliga a mira, e tirar o dedo não muda nada
			_toques[indice] = {"tipo": "mira"}
			if jogador != null and jogador.vivo:
				jogador.alternar_mira()
			return
		_toques[indice] = {"tipo": "botao", "acao": b["acao"]}
		_mandar(b["acao"], 1.0)
		return
	var t := _tamanho()
	# o joystick pode ser arrastado para qualquer lado: um dedo que cai perto dele é joystick, mesmo na metade direita
	if _dedo_joystick == -1 and pos.distance_to(_centro_joystick()) <= ALCANCE_JOYSTICK * LayoutHud.escala("joystick"):
		_dedo_joystick = indice
		_toques[indice] = {"tipo": "joystick"}
		_mover_joystick(pos)
		return
	if pos.x < t.x * 0.5:
		return
	_toques[indice] = {"tipo": "olhar"}


func _arrastar(indice: int, pos: Vector2, rel: Vector2) -> void:
	if not _toques.has(indice):
		return
	var toque: Dictionary = _toques[indice]
	var tipo: String = toque["tipo"]
	# o dedo que segura ATIRAR também mira: arrastar gira o olhar enquanto a arma dispara (como o mouse no PC)
	var mira: bool = tipo == "olhar" or (tipo == "botao" and toque["acao"] == &"atirar")
	if mira and jogador != null:
		jogador.girar(rel.x * SENSIBILIDADE_TOQUE, rel.y * SENSIBILIDADE_TOQUE)
	elif tipo == "joystick":
		_mover_joystick(pos)


func _soltar(indice: int) -> void:
	if not _toques.has(indice):
		return
	var toque: Dictionary = _toques[indice]
	_toques.erase(indice)
	var tipo: String = toque["tipo"]
	if tipo == "botao":
		_mandar(toque["acao"], 0.0)
	elif tipo == "joystick":
		_dedo_joystick = -1
		_joy_vetor = Vector2.ZERO
		_aplicar_joystick()


func _mover_joystick(pos: Vector2) -> void:
	var v := (pos - _centro_joystick()) / raio_do("joystick")
	if v.length() > 1.0:
		v = v.normalized()
	_joy_vetor = v
	_aplicar_joystick()


## Converte o joystick em quatro ações de andar, cada uma com a força do lado para onde o dedo foi. A força do empurrão
## inteiro também vai na ação correr: é ela que leva o boneco de andar (empurrão leve) a correr (até o fim).
func _aplicar_joystick() -> void:
	var v := _joy_vetor
	if v.length() < LIMIAR_JOYSTICK:
		v = Vector2.ZERO
	_mandar(&"andar_frente", maxf(0.0, -v.y))
	_mandar(&"andar_tras", maxf(0.0, v.y))
	_mandar(&"andar_esq", maxf(0.0, -v.x))
	_mandar(&"andar_dir", maxf(0.0, v.x))
	_mandar(&"correr", clampf(v.length(), 0.0, 1.0))


## Manda uma ação para o Input, como se fosse uma tecla. Só manda quando a força muda.
func _mandar(acao: StringName, forca: float) -> void:
	var ultima: float = _forcas.get(acao, 0.0)
	if is_equal_approx(ultima, forca):
		return
	_forcas[acao] = forca
	var ev := InputEventAction.new()
	ev.action = acao
	ev.pressed = forca > 0.0
	ev.strength = forca
	Input.parse_input_event(ev)


## Se o botão aparece apertado: MIRAR acende enquanto a mira estiver ligada; os outros, enquanto o dedo estiver neles.
func _aceso(acao: StringName) -> bool:
	if acao == &"mirar":
		return jogador != null and jogador.mira_alternada
	if acao == &"lanterna":
		return jogador != null and jogador.lanterna_ligada
	return float(_forcas.get(acao, 0.0)) > 0.0


func _desenhar(c: Control) -> void:
	if not ativo:
		return
	var centro := _centro_joystick()
	var raio_j := raio_do("joystick")
	c.draw_circle(centro, raio_j, Color(0.0, 0.0, 0.0, 0.28))
	c.draw_arc(centro, raio_j, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.45), 2.0)
	c.draw_circle(centro + _joy_vetor * raio_j, 34.0 * LayoutHud.escala("joystick"), Color(1.0, 1.0, 1.0, 0.35))
	var fonte := ThemeDB.fallback_font
	if bodycam != null and bodycam.menu_aberto():
		c.draw_string(fonte, Vector2(24.0, 136.0), "COMPRA", HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			Color(1.0, 0.82, 0.25, 0.95))
	for b in _botoes():
		var apertado: bool = _aceso(b["acao"])
		var rotulo: String = b["rotulo"]
		if b.has("retangulo"):
			# item do menu de compra: faixa escura com nome e preço, legível sobre o chão claro
			var r: Rect2 = b["retangulo"]
			c.draw_rect(r, Color(0.0, 0.0, 0.0, 0.6 if apertado else 0.45), true)
			c.draw_rect(r, Color(1.0, 1.0, 1.0, 0.5), false, 2.0)
			c.draw_string(fonte, r.position + Vector2(14.0, r.size.y * 0.5 + 6.0), rotulo,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 1.0, 1.0, 0.95))
			continue
		var c_b: Vector2 = b["centro"]
		var raio: float = b["raio"]
		c.draw_circle(c_b, raio, Color(0.0, 0.0, 0.0, 0.6 if apertado else 0.38))
		c.draw_arc(c_b, raio, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.7 if apertado else 0.5), 2.0)
		var tam := 16 if raio >= 50.0 else 14
		var largura := fonte.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		c.draw_string(fonte, c_b + Vector2(-largura * 0.5, tam * 0.35), rotulo,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1.0, 1.0, 1.0, 0.9))

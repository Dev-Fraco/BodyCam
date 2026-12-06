class_name LayoutHud
extends RefCounted
## Layout da tela no celular: onde ficam os blocos do HUD e os botões de toque, e o tamanho de cada um. Cada elemento
## tem uma âncora (0, 0,5 ou 1 em cada eixo: esquerda, meio ou direita; topo, meio ou base) e um deslocamento em pixels
## a partir dela. Assim o padrão fica colado nas bordas em qualquer tamanho de tela, e um elemento arrastado mantém a
## posição relativa quando a tela muda. O "ponto" de um elemento é a âncora: o canto do bloco (ou o centro do botão).

const CAMINHO := "user://layout_hud.cfg"
const ESCALA_MIN := 0.6
const ESCALA_MAX := 1.6
## Tamanho do cinturão de armas antes da escala. A arte (arsenal_base.png) é 3 por 1 e ocupa a maior parte do quadro.
const TAM_CINTO := Vector2(360.0, 120.0)

## Elementos editáveis: os blocos da câmera corporal e os botões de toque.
const BLOCOS := ["rec", "relogio", "placar", "feed", "bateria", "vida", "municao", "arsenal"]
const BOTOES := ["joystick", "recarregar", "mirar", "atirar", "agachar", "pular", "comprar", "lanterna"]
const NOMES := {
	"rec": "REC",
	"relogio": "CÂMERA E RELÓGIO",
	"placar": "PLACAR E RODADA",
	"feed": "FEED DE MORTES",
	"bateria": "BATERIA",
	"vida": "VIDA E COLETE",
	"municao": "MUNIÇÃO E DINHEIRO",
	"arsenal": "CINTURÃO DE ARMAS",
	"joystick": "JOYSTICK",
	"recarregar": "RECARGA",
	"mirar": "MIRAR",
	"atirar": "ATIRAR",
	"agachar": "AGACHAR",
	"pular": "PULAR",
	"comprar": "COMPRA",
	"lanterna": "LANTERNA",
}

## Layout de fábrica: a câmera do mockup, com os blocos fora da moldura de cantos, em qualquer tamanho de tela.
const PADRAO := {
	"rec": {"ancora": Vector2(0, 0), "desl": Vector2(72, 68)},
	"relogio": {"ancora": Vector2(1, 0), "desl": Vector2(-72, 68)},
	"placar": {"ancora": Vector2(0.5, 0), "desl": Vector2(0, 16)},
	"feed": {"ancora": Vector2(0, 0), "desl": Vector2(72, 200)},
	"bateria": {"ancora": Vector2(0, 1), "desl": Vector2(72, -64)},
	"vida": {"ancora": Vector2(0, 1), "desl": Vector2(260, -64)},
	"municao": {"ancora": Vector2(1, 1), "desl": Vector2(-72, -64)},
	"arsenal": {"ancora": Vector2(0.5, 1), "desl": Vector2(0, -40)},
	"joystick": {"ancora": Vector2(0, 1), "desl": Vector2(190, -220)},
	"recarregar": {"ancora": Vector2(1, 1), "desl": Vector2(-430, -230)},
	"mirar": {"ancora": Vector2(1, 1), "desl": Vector2(-280, -230)},
	"atirar": {"ancora": Vector2(1, 1), "desl": Vector2(-130, -230)},
	"agachar": {"ancora": Vector2(1, 1), "desl": Vector2(-280, -380)},
	"pular": {"ancora": Vector2(1, 1), "desl": Vector2(-130, -380)},
	"comprar": {"ancora": Vector2(1, 1), "desl": Vector2(-70, -520)},
	"lanterna": {"ancora": Vector2(1, 1), "desl": Vector2(-430, -380)},
}

## Enquanto o menu de ajustes ou o editor está na tela, os toques são deles: o joystick e os botões param.
static var bloqueia_toque := false
## Arquivo onde o editor salva. Os testes trocam para um arquivo próprio.
static var caminho := CAMINHO

static var _dados: Dictionary = {}


static func _garantir() -> void:
	if _dados.is_empty():
		_dados = PADRAO.duplicate(true)
		for id in _dados:
			_dados[id]["escala"] = 1.0


## Ponto de âncora de um elemento, na tela (em pixels lógicos).
static func ponto(id: String, tela: Vector2) -> Vector2:
	_garantir()
	var e: Dictionary = _dados[id]
	return (e["ancora"] as Vector2) * tela + (e["desl"] as Vector2)


static func escala(id: String) -> float:
	_garantir()
	return float(_dados[id]["escala"])


## Canto superior esquerdo de um bloco de tamanho tam: o ponto de âncora fica no mesmo lugar dentro do bloco.
static func topo_do_bloco(id: String, tela: Vector2, tam: Vector2) -> Vector2:
	_garantir()
	var a: Vector2 = _dados[id]["ancora"]
	return ponto(id, tela) - a * tam * escala(id)


## O retângulo de um bloco na tela, com a escala do layout: o mesmo que o editor mostra e o toque usa.
static func retangulo(id: String, tela: Vector2, tam: Vector2) -> Rect2:
	return Rect2(topo_do_bloco(id, tela, tam), tam * escala(id))


## Põe o ponto de um elemento em alvo: a âncora passa para o terço da tela em que ele caiu.
static func mover(id: String, alvo: Vector2, tela: Vector2) -> void:
	_garantir()
	var ancora := Vector2(_eixo(alvo.x, tela.x), _eixo(alvo.y, tela.y))
	_dados[id]["ancora"] = ancora
	_dados[id]["desl"] = alvo - ancora * tela


static func definir_escala(id: String, valor: float) -> void:
	_garantir()
	_dados[id]["escala"] = clampf(valor, ESCALA_MIN, ESCALA_MAX)


static func restaurar_padrao() -> void:
	_dados = {}
	_garantir()


static func snapshot() -> Dictionary:
	_garantir()
	return _dados.duplicate(true)


static func restaurar(foto: Dictionary) -> void:
	_dados = foto.duplicate(true)


## Grava o layout. Sem destino, usa o arquivo atual (caminho). Devolve false se não conseguiu gravar.
static func salvar(destino: String = "") -> bool:
	_garantir()
	var cfg := ConfigFile.new()
	for id in _dados:
		var e: Dictionary = _dados[id]
		cfg.set_value(id, "ancora", e["ancora"])
		cfg.set_value(id, "desl", e["desl"])
		cfg.set_value(id, "escala", e["escala"])
	return cfg.save(destino if destino != "" else caminho) == OK


## Lê o layout gravado. O que não existe ou não faz sentido volta ao padrão.
static func carregar(origem: String = "") -> void:
	restaurar_padrao()
	var cfg := ConfigFile.new()
	if cfg.load(origem if origem != "" else caminho) != OK:
		return
	for id in _dados:
		if not cfg.has_section(id):
			continue
		var e: Dictionary = _dados[id]
		var ancora: Variant = cfg.get_value(id, "ancora", e["ancora"])
		if ancora is Vector2:
			e["ancora"] = Vector2(_eixo((ancora as Vector2).x, 1.0), _eixo((ancora as Vector2).y, 1.0))
		var desl: Variant = cfg.get_value(id, "desl", e["desl"])
		if desl is Vector2:
			e["desl"] = desl
		e["escala"] = clampf(float(cfg.get_value(id, "escala", 1.0)), ESCALA_MIN, ESCALA_MAX)


## A âncora de cada eixo é 0, 0,5 ou 1, conforme o terço da tela em que o valor está.
static func _eixo(valor: float, total: float) -> float:
	if valor < total / 3.0:
		return 0.0
	if valor < total * 2.0 / 3.0:
		return 0.5
	return 1.0

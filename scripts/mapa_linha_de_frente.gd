class_name MapaLinhaDeFrente
extends Node3D
## O cenário "Linha de frente": uma região devastada por bombardeio, com as trincheiras das duas frentes (cavadas no chão, 0,8 m
## abaixo do campo), o bunker de comando de cada retaguarda, a granja em ruínas no meio da terra de ninguém, crateras, árvores
## mortas e tábuas no chão das trincheiras. Tudo vem do pacote de trincheiras (assets/trincheiras/, CC0), em metros, com o campo
## em y = 0. O desenho é feito em retângulos do chão (x e z): cada trecho de parede é dividido em peças do pacote, esticadas até
## 10% para fechar o retângulo sem frestas, e cada peça é girada para o eixo do trecho. O lado laranja é o espelho do azul em x.
## As colisões são caixas (paredes e portas), envoltórias convexas dos objetos soltos (móveis, sacos, chapas, troncos) e cilindros
## nas árvores; o próprio chão, uma malha de altura com as crateras e as trincheiras, tem colisão.
## Os números de cada peça estão em scripts/pecas_trincheiras.gd (gerados por tools/gerar_pecas_trincheiras.py).

const PASTA := "res://assets/trincheiras/"
## O retângulo do chão. As paredes invisíveis ficam logo fora dele.
const LIMITE_X := Vector2(-60.0, 60.0)
const LIMITE_Z := Vector2(-40.0, 40.0)
const ALTURA_LIMITE := 6.0
## O chão é uma malha com um ponto a cada 0,5 m (as crateras pedem mais que o piso de 4 m do pacote).
const PASSO_TERRENO := 0.5
## Trincheira: a folga entre as paredes é a largura das tábuas (1,83 m), e cada saco de areia tem 1,08 m de espessura.
const COMPRIMENTO_SACOS := 2.21
const COMPRIMENTO_TABUAS := 3.88
## Espessura das tábuas do chão, medida no modelo (hi.y - lo.y, sem escala na vertical): o topo delas fica nessa altura sobre o fundo.
const ESPESSURA_TABUAS := 0.0527
## Meia largura de uma porta de 2,22 m (o DoorWay do pacote) e da passagem da trincheira para o bunker (2,30 m).
const MEIA_PORTA := 1.11
const MEIA_PORTA_TRINCHEIRA := 1.15
## Sobreposição entre as peças de um trecho de sacos (metros): cada peça entra 0,2 m na vizinha. As pontas dos sacos são
## arredondadas, e sem essa sobra fica uma fresta visível em cada emenda (e no meio das tampas das trincheiras).
const SOBREPOSICAO_SACOS := 0.2
## A altura de um saco de areia, da base até o topo (2,485 m). As portas das trincheiras são esticadas até esta altura.
const ALTURA_DO_SACO := 2.485
## O vão livre de cada porta, em x da malha (entre os batentes). Os batentes e a verga são colisores; o vão não é.
const VAO_DA_PORTA := {"bunker_porta": Vector2(0.44, 1.54)}
## A altura da verga, no topo do vão: o jogador passa embaixo dela (ele tem 1,8 m).
const ALTURA_DA_VERGA := 2.0
## A profundidade das trincheiras: o chão de dentro fica este tanto abaixo do campo (m). Os sacos sobem desse fundo.
const PROFUNDIDADE_TRINCHEIRA := 0.8
## O talude: o campo volta ao nível normal em esta distância para fora de cada trincheira (m).
const FAIXA_DO_TALUDE := 1.0
## A rampa que desce do bunker até o fundo da trincheira de acesso: dois metros, uma inclinação de 22 graus, que o jogador anda.
const COMPRIMENTO_DA_RAMPA := 2.0
## Os pontos de nascimento de cada time, um por combatente, dentro da trincheira de acesso (oeste para o azul, leste para o
## laranja). Cada um fica no chão da rampa, que sobe do fundo da trincheira até a porta do bunker: y é a altura dessa rampa em
## x = ±40 (0,8 m vezes 0,4575, a fração do caminho dentro dela). O azul olha para +X, e o laranja é o espelho em x.
const NASCIMENTOS := [
	[Vector3(-40.0, -0.366, -5.0), Vector3(-40.0, -0.366, 5.0), Vector3(-40.0, -0.366, -10.0), Vector3(-40.0, -0.366, 10.0), Vector3(-40.0, -0.366, -15.0)],
	[Vector3(40.0, -0.366, -5.0), Vector3(40.0, -0.366, 5.0), Vector3(40.0, -0.366, -10.0), Vector3(40.0, -0.366, 10.0), Vector3(40.0, -0.366, -15.0)],
]
## O giro ao nascer do azul: para +X (o lado laranja), como no arena (-PI/2 é +X).
const GIRO_AZUL := -PI * 0.5
## O alvo de treino: no campo entre a trincheira de acesso e a frente azul, de frente para a base azul (para -X).
const POSICAO_ALVO_TREINO := Vector3(-31.0, 0.0, 0.0)
const GIRO_ALVO_TREINO := PI * 0.5
## Lugares já ocupados por peças do campo: as crateras não entram a menos de 7,5 m deles.
const OCUPADOS := [
	Vector2(-14.0, -9.5), Vector2(-12.0, 16.0), Vector2(14.0, -9.5), Vector2(12.0, 16.0),
	Vector2(-18.6, 2.3), Vector2(-18.6, -2.4), Vector2(18.6, 2.3), Vector2(18.6, -2.4),
	Vector2(-8.0, -24.5), Vector2(10.5, 25.0), Vector2(-11.0, 22.0), Vector2(-3.5, -21.0),
	Vector2(4.5, 24.0), Vector2(-10.0, 28.5), Vector2(-13.5, -15.0), Vector2(13.5, -15.0),
]

var _espelho := false
var _sementes := RandomNumberGenerator.new()
## Instâncias por peça: nome -> Array de Transform3D (já com a transformação de cada nó da cena importada).
var _multi: Dictionary = {}
## Colisores: caixas {"t": Transform3D, "tam": Vector3, "nome"}, envoltórias convexas {"pontos", "nome"} (os objetos soltos)
## e cilindros {"pos": Vector3, "raio": float} (as árvores).
var _caixas: Array = []
var _convexas: Array = []
var _cilindros: Array = []
## Cache por peça: {"malha", "pre", "lo", "hi", "convexa"}, com lo e hi na caixa da cena (depois da transformação do nó), e a
## envoltória convexa da malha (sem a transformação do nó).
var _malhas: Dictionary = {}
var _crateras: Array = []
var _corpo: StaticBody3D
## O chão rebaixado: as zonas das trincheiras, a soleira e a rampa da porta do bunker, e os retângulos do bunker, onde o talude
## não entra. Os de cada lado (o laranja é o espelho em x) são registrados antes do terreno.
var _zonas: Array = []
var _fora_do_talude: Array = []
var _soleiras: Array = []
var _rampas: Array = []
## Os trechos de parede de sacos, cada um com o retângulo e a base: atrás de cada um fica o fundo de madeira (ver _montar_fundos).
var _fundos: Array = []


## Os pontos de nascimento de um time, como o Partida pede (Array[Vector3]).
static func nascimentos(time: int) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	lista.assign(NASCIMENTOS[time])
	return lista


## Os colisores em caixa do mapa (paredes, portas e o limite), para o teste conferir a folga e a conexão das trincheiras.
func caixas_de_colisao() -> Array:
	return _caixas


## As envoltórias convexas dos objetos soltos (móveis, sacos, chapas, troncos): cada uma com os pontos no mundo.
func formas_convexas() -> Array:
	return _convexas


func cilindros_de_colisao() -> Array:
	return _cilindros


func crateras() -> Array:
	return _crateras


## A altura do chão (y) num ponto (x, z): o campo, as crateras e as trincheiras rebaixadas.
func altura_do_chao(x: float, z: float) -> float:
	return _altura_do_chao(x, z)


func _ready() -> void:
	_sementes.seed = 20261208
	_corpo = StaticBody3D.new()
	add_child(_corpo)
	_escolher_crateras()
	# o terreno precisa das trincheiras (o chão delas é rebaixado) antes de ser montado, e as peças usam o terreno ao nascer
	_registrar_trincheiras(false)
	_registrar_trincheiras(true)
	_terreno()
	_lado_do_mapa(false)
	_lado_do_mapa(true)
	_centro()
	_campo_central()
	_arvores()
	_limites()
	_montar_instancias()
	_montar_fundos()
	_montar_colisores()


## Um lado do mapa (azul com x < 0; laranja é o espelho em x): as trincheiras, o bunker de comando e o campo da frente.
func _lado_do_mapa(espelho: bool) -> void:
	_espelho = espelho
	_trincheiras()
	_bunker_de_comando()
	_campo_do_lado()
	_espelho = false


## Trincheira de acesso (x = -40, da retaguarda), duas de comunicação (z = -16 e z = 16) e a da frente (x = -22). Cada parede
## tem a espessura do saco (1,08 m) e a folga de 1,83 m entre elas. Os cruzamentos são aberturas de 1,83 m nas paredes. O chão
## das trincheiras fica no fundo rebaixado; a da frente tem três portas para a terra de ninguém (z = -26, 0 e 26).
func _trincheiras() -> void:
	var fundo := -PROFUNDIDADE_TRINCHEIRA
	# trincheira de acesso, norte-sul: a porta para o bunker fica na parede oeste, em z = 0 (ver _bunker_de_comando). Não tem
	# tábuas: o chão dela sobe em rampa até a porta, então ele é o próprio terreno rebaixado
	_sacos(_ret(-41.995, -22.0, -40.915, -MEIA_PORTA_TRINCHEIRA), fundo)
	_sacos(_ret(-41.995, MEIA_PORTA_TRINCHEIRA, -40.915, 22.0), fundo)
	_sacos(_ret(-39.085, -22.0, -38.005, -16.915), fundo)
	_sacos(_ret(-39.085, -15.085, -38.005, 15.085), fundo)
	_sacos(_ret(-39.085, 16.915, -38.005, 22.0), fundo)
	_sacos(_ret(-41.995, -23.08, -38.005, -22.0), fundo)
	_sacos(_ret(-41.995, 22.0, -38.005, 23.08), fundo)
	# comunicação norte (z = -16): liga a trincheira de acesso à frente
	_sacos(_ret(-38.005, -17.995, -23.995, -16.915), fundo)
	_sacos(_ret(-38.005, -15.085, -23.995, -14.005), fundo)
	_tabuas(_ret(-38.005, -16.915, -23.995, -15.085), fundo)
	# comunicação sul (z = 16)
	_sacos(_ret(-38.005, 14.005, -23.995, 15.085), fundo)
	_sacos(_ret(-38.005, 16.915, -23.995, 17.995), fundo)
	_tabuas(_ret(-38.005, 15.085, -23.995, 16.915), fundo)
	# trincheira da frente, norte-sul: a parede oeste tem os cruzamentos; a leste (voltada para a terra de ninguém) tem três
	# portas, em z = -26, 0 e 26, e o resto dela é fechado (sem buraco de granada)
	_sacos(_ret(-23.995, -32.0, -22.915, -16.915), fundo)
	_sacos(_ret(-23.995, -15.085, -22.915, 15.085), fundo)
	_sacos(_ret(-23.995, 16.915, -22.915, 32.0), fundo)
	_sacos(_ret(-21.085, -32.0, -20.005, -26.0 - MEIA_PORTA), fundo)
	_porta(_ret(-21.085, -26.0 - MEIA_PORTA, -20.005, -26.0 + MEIA_PORTA), "bunker_porta", fundo, ALTURA_DO_SACO)
	_sacos(_ret(-21.085, -26.0 + MEIA_PORTA, -20.005, -MEIA_PORTA), fundo)
	_porta(_ret(-21.085, -MEIA_PORTA, -20.005, MEIA_PORTA), "bunker_porta", fundo, ALTURA_DO_SACO)
	_sacos(_ret(-21.085, MEIA_PORTA, -20.005, 26.0 - MEIA_PORTA), fundo)
	_porta(_ret(-21.085, 26.0 - MEIA_PORTA, -20.005, 26.0 + MEIA_PORTA), "bunker_porta", fundo, ALTURA_DO_SACO)
	_sacos(_ret(-21.085, 26.0 + MEIA_PORTA, -20.005, 32.0), fundo)
	_sacos(_ret(-23.995, -33.08, -20.005, -32.0), fundo)
	_sacos(_ret(-23.995, 32.0, -20.005, 33.08), fundo)
	_tabuas(_ret(-22.915, -32.0, -21.085, 32.0), fundo)


## O bunker de comando da retaguarda: paredes finas de 0,07 m (do pacote de bunker), sem buraco nenhum, a porta da trincheira
## em z = 0 e uma parede interna com porta. Dentro, as camas, a mesa com a cozinha, as estantes e os caixotes.
func _bunker_de_comando() -> void:
	# as paredes de cada canto encostam na face da outra (sem sobrepor): a oeste e a leste cobrem as pontas. A parede leste
	# vai até a parede de sacos da trincheira (x = -41,995), sem a fresta de 5 mm que sobrava entre as duas
	_parede_fina(_ret(-56.0, -12.0, -55.93, 12.0))
	_parede_fina(_ret(-55.93, -12.0, -53.0, -11.93))
	_parede_fina(_ret(-53.0, -12.0, -50.0, -11.93))
	_parede_fina(_ret(-50.0, -12.0, -42.07, -11.93))
	_parede_fina(_ret(-55.93, 11.93, -42.07, 12.0))
	_parede_fina(_ret(-42.07, -12.0, -41.995, -MEIA_PORTA_TRINCHEIRA))
	_parede_fina(_ret(-42.07, MEIA_PORTA_TRINCHEIRA, -41.995, 12.0))
	# a parede interna é fina, como as externas, no eixo que a grossa tinha (x = -49)
	_parede_fina(_ret(-49.035, -11.93, -48.965, -MEIA_PORTA))
	_parede_fina(_ret(-49.035, MEIA_PORTA, -48.965, 11.93))
	_porta(_ret(-49.285, -MEIA_PORTA, -48.715, MEIA_PORTA), "bunker_porta")
	# a porta da trincheira ocupa a espessura inteira da parede de sacos (1,08 m), do bunker ao fundo da trincheira
	_porta(_ret(-41.995, -MEIA_PORTA_TRINCHEIRA, -40.915, MEIA_PORTA_TRINCHEIRA), "bunker_porta")
	# os pilares dos cantos oeste (os do lado leste ficam dentro da parede de sacos da trincheira, então não entram)
	for p in [Vector2(-56.0, -12.0), Vector2(-56.0, 12.0)]:
		_mobilia("bunker_pilar", p.x, p.y, 0.0)
	# sala oeste: duas camas, a mesa com a cozinha em cima, a cadeira, a estante e os caixotes
	var topo_mesa := _topo("mesa")
	_mobilia("cama", -55.2, -8.0, 90.0)
	_mobilia("cama", -55.2, -3.0, 90.0)
	_mobilia("mesa", -51.6, 0.0, 0.0)
	_mobilia("fogao", -52.1, -0.3, 0.0, topo_mesa, false)
	_mobilia("panela", -51.2, 0.25, 30.0, topo_mesa, false)
	_mobilia("chaleira", -51.9, 0.35, 0.0, topo_mesa, false)
	_mobilia("cadeira", -50.2, 0.0, -90.0)
	_mobilia("estante", -54.6, -11.3, 0.0)
	_mobilia("caixotes", -54.2, 8.8, 15.0)
	_mobilia("caixote", -50.6, 9.6, 40.0)
	# sala leste: uma cama junto da parede, a estante, os caixotes
	_mobilia("cama", -43.2, 6.0, 90.0)
	_mobilia("estante", -45.5, -11.3, 0.0)
	_mobilia("caixotes", -46.5, 8.0, 0.0)
	# o entulho que ficou do lado de fora da parede norte (a granada que a atingiu foi para dentro, e a parede está inteira)
	_mobilia("saco_b", -47.0, -14.4, 10.0)
	_mobilia("saco_a", -54.0, -14.6, -20.0)
	_chapa_no_chao(-49.0, -14.8, 35.0)


## O campo do lado: abrigos de chapa, barricadas de sacos e os sacos encostados na frente.
func _campo_do_lado() -> void:
	_encaixar("cobertura", _ret(-16.0, -10.5, -12.0, -8.5), false, 0.0, true)
	_encaixar("cobertura", _ret(-13.0, 14.0, -11.0, 18.0), false, 0.0, true)
	_sacos(_ret(-14.5, -21.0, -13.42, -17.0))
	_sacos(_ret(-14.5, 17.0, -13.42, 21.0))
	_mobilia("saco_b", -18.4, -28.6, 15.0)
	_mobilia("saco_a", -18.9, -23.2, -10.0)
	_mobilia("saco_c", -18.6, 2.3, 0.0)
	_mobilia("saco_c", -18.6, -2.4, 0.0)
	_mobilia("saco_b", -18.5, 28.6, -15.0)
	_mobilia("saco_a", -18.9, 23.4, 10.0)
	_mobilia("saco_a", -19.0, 12.8, 40.0)
	_mobilia("saco_b", -17.6, 9.2, 80.0)
	_chapa_no_chao(-16.0, 11.0, 60.0)
	_chapa_no_chao(-10.0, -20.0, 30.0)


## A granja em ruínas, no centro: x de -7 a 7 e z de -5 a 5. Portas em x = -7, x = 7 e z = 5, e uma parede interna com porta.
## As paredes são inteiras (a janela da norte e o buraco da leste foram fechados), e não é espelhada: é o ponto de disputa.
func _centro() -> void:
	# as paredes leste e oeste param na face das paredes norte e sul, e as norte e sul vão até a quina de fora: sem frestas
	_parede_fina(_ret(-7.035, -4.965, -6.965, -MEIA_PORTA))
	_parede_fina(_ret(-7.035, MEIA_PORTA, -6.965, 4.965))
	_parede_fina(_ret(6.965, -4.965, 7.035, -MEIA_PORTA))
	_parede_fina(_ret(6.965, MEIA_PORTA, 7.035, 2.0))
	_parede_fina(_ret(6.965, 2.0, 7.035, 4.0))
	_parede_fina(_ret(6.965, 4.0, 7.035, 4.965))
	# a parede norte é inteira, sem a janela de 3 m que ficou aberta
	_parede_fina(_ret(-7.035, -5.035, -1.5, -4.965))
	_parede_fina(_ret(-1.5, -5.035, 1.5, -4.965))
	_parede_fina(_ret(1.5, -5.035, 7.035, -4.965))
	_parede_fina(_ret(-7.035, 4.965, -MEIA_PORTA, 5.035))
	_parede_fina(_ret(MEIA_PORTA, 4.965, 7.035, 5.035))
	# a parede interna só tem o trecho norte, com a porta no meio. O trecho sul foi tirado: ele bloqueava a porta do sul
	_parede_fina(_ret(-0.035, -4.965, 0.035, -MEIA_PORTA))
	_porta(_ret(-7.285, -MEIA_PORTA, -6.715, MEIA_PORTA), "bunker_porta")
	_porta(_ret(6.715, -MEIA_PORTA, 7.285, MEIA_PORTA), "bunker_porta")
	_porta(_ret(-MEIA_PORTA, 4.715, MEIA_PORTA, 5.285), "bunker_porta")
	_porta(_ret(-0.285, -MEIA_PORTA, 0.285, MEIA_PORTA), "bunker_porta")
	for p in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(-7.0, 5.0), Vector2(7.0, 5.0)]:
		_mobilia("bunker_pilar", p.x, p.y, 0.0)


func _campo_central() -> void:
	# sala oeste da granja
	var topo_mesa := _topo("mesa")
	_mobilia("cama", -5.6, -3.2, 90.0)
	_mobilia("mesa", -3.2, 2.2, 0.0)
	_mobilia("panela", -3.6, 2.0, 0.0, topo_mesa, false)
	_mobilia("chaleira", -2.8, 2.5, 0.0, topo_mesa, false)
	_mobilia("cadeira", -3.2, 3.7, 180.0)
	_mobilia("caixotes", -5.4, 3.7, 30.0)
	# sala leste da granja
	_mobilia("estante", 3.4, -4.3, 0.0)
	_mobilia("cama", 5.6, -2.8, 90.0)
	# a mesa fica no meio da sala, longe da parede leste: a passagem da porta leste fica livre
	_mobilia("mesa", 3.4, -0.3, 0.0)
	_mobilia("fogao", 3.0, -0.6, 0.0, topo_mesa, false)
	_mobilia("frigideira", 3.8, 0.0, 60.0, topo_mesa, false)
	_mobilia("caixote", 5.8, -0.9, 0.0)
	# o entulho em volta da granja
	_mobilia("saco_c", -9.6, 0.0, 0.0)
	_mobilia("saco_b", -10.0, -2.5, 20.0)
	_mobilia("saco_a", 9.2, 0.6, -30.0)
	_mobilia("saco_b", 10.4, -2.4, 15.0)
	_chapa_no_chao(9.5, -6.0, 45.0)
	_chapa_no_chao(-10.4, 6.5, 100.0)


## As árvores mortas: uma faixa de cada lado do mapa, na beira do campo (z = ±36,5), e as árvores quebradas, caídas e tocos
## espalhados na terra de ninguém.
func _arvores() -> void:
	var nomes := ["arvore_a", "arvore_b", "arvore_c", "arvore_d", "arvore_e"]
	for faixa in [-36.5, 36.5]:
		var x := -56.0
		while x < 58.0:
			var nome: String = nomes[_sementes.randi() % nomes.size()]
			var px := x + _sementes.randf_range(-1.2, 1.2)
			var pz: float = faixa + _sementes.randf_range(-1.5, 1.5)
			_arvore(nome, px, pz, _sementes.randf_range(0.0, 360.0), 0.5)
			x += _sementes.randf_range(4.5, 7.0)
	_arvore("quebrada_a", -8.0, -24.5, 40.0, 0.4)
	_arvore("toco", 10.5, 25.0, 0.0, 0.7)
	_arvore("quebrada_b", -11.0, 22.0, 110.0, 0.4)
	_tombada("tombada_a", -3.5, -21.0, 25.0)
	_tombada("tombada_b", 4.5, 24.0, -35.0)
	_tombada("tombada_c", -10.0, 28.5, 70.0)


## As paredes externas do mapa, invisíveis, e a altura do limite.
func _limites() -> void:
	var cx := (LIMITE_X.x + LIMITE_X.y) * 0.5
	var cz := (LIMITE_Z.x + LIMITE_Z.y) * 0.5
	var lx := LIMITE_X.y - LIMITE_X.x
	var lz := LIMITE_Z.y - LIMITE_Z.x
	# as paredes norte e sul têm o comprimento do mapa; as leste e oeste são mais longas e fecham os cantos
	_caixas.append({"t": Transform3D(Basis(), Vector3(cx, ALTURA_LIMITE * 0.5, LIMITE_Z.x - 0.5)), "tam": Vector3(lx, ALTURA_LIMITE, 1.0), "nome": "limite"})
	_caixas.append({"t": Transform3D(Basis(), Vector3(cx, ALTURA_LIMITE * 0.5, LIMITE_Z.y + 0.5)), "tam": Vector3(lx, ALTURA_LIMITE, 1.0), "nome": "limite"})
	_caixas.append({"t": Transform3D(Basis(), Vector3(LIMITE_X.x - 0.5, ALTURA_LIMITE * 0.5, cz)), "tam": Vector3(1.0, ALTURA_LIMITE, lz + 2.0), "nome": "limite"})
	_caixas.append({"t": Transform3D(Basis(), Vector3(LIMITE_X.y + 0.5, ALTURA_LIMITE * 0.5, cz)), "tam": Vector3(1.0, ALTURA_LIMITE, lz + 2.0), "nome": "limite"})


# --- o chão, as crateras e as trincheiras rebaixadas ----------------------------------------------------------------------

## As crateras: sorteadas com semente fixa, na terra de ninguém (fora da granja e longe das peças e das trincheiras).
func _escolher_crateras() -> void:
	var tentativas := 0
	while _crateras.size() < 9 and tentativas < 600:
		tentativas += 1
		var c := Vector2(_sementes.randf_range(-13.0, 13.0), _sementes.randf_range(-31.0, 31.0))
		if absf(c.x) < 11.0 and absf(c.y) < 9.0:
			continue
		var livre := true
		for ocupado in OCUPADOS:
			if c.distance_to(ocupado) < 7.5:
				livre = false
		for outra in _crateras:
			if c.distance_to(outra["c"]) < 6.5:
				livre = false
		if not livre:
			continue
		_crateras.append({"c": c, "raio": _sementes.randf_range(1.8, 3.2), "fundo": _sementes.randf_range(0.45, 0.8)})


## Registra as zonas rebaixadas de um lado (o laranja é o espelho em x): as trincheiras, o bunker (onde o talude não entra), a
## soleira da porta do bunker e a rampa que desce dela até o fundo da trincheira de acesso.
func _registrar_trincheiras(espelho: bool) -> void:
	_espelho = espelho
	_zonas.append(_ret(-41.995, -23.08, -38.005, 23.08))
	_zonas.append(_ret(-38.005, -17.995, -23.995, -14.005))
	_zonas.append(_ret(-38.005, 14.005, -23.995, 17.995))
	_zonas.append(_ret(-23.995, -33.08, -20.005, 33.08))
	# o bunker, e a faixa até a parede de sacos da trincheira: o chão ali é plano (no nível do bunker), sem degrau na soleira
	_fora_do_talude.append(_ret(-56.0, -12.0, -41.0, 12.0))
	_soleiras.append(_ret(-41.995, -MEIA_PORTA_TRINCHEIRA, -40.915, MEIA_PORTA_TRINCHEIRA))
	_rampas.append({"r": _ret(-40.915, -22.0, -38.915, 22.0), "xp": _px(-40.915)})
	_espelho = false


## O desvio do chão por causa das trincheiras, num ponto: zero no campo, -0,8 m dentro delas, e o talude que sobe até o campo
## em FAIXA_DO_TALUDE para fora. A soleira da porta do bunker fica no nível do bunker (zero), e a rampa desce dela até o fundo.
func _rebaixo_da_trincheira(x: float, z: float) -> float:
	var p := Vector2(x, z)
	for s in _soleiras:
		if (s as Rect2).has_point(p):
			return 0.0
	for rampa in _rampas:
		var r: Rect2 = rampa["r"]
		if r.has_point(p):
			return -PROFUNDIDADE_TRINCHEIRA * clampf(absf(x - float(rampa["xp"])) / COMPRIMENTO_DA_RAMPA, 0.0, 1.0)
	var menor := INF
	for zona in _zonas:
		var r: Rect2 = zona
		if r.has_point(p):
			return -PROFUNDIDADE_TRINCHEIRA
		var dx := maxf(maxf(r.position.x - x, 0.0), x - r.end.x)
		var dz := maxf(maxf(r.position.y - z, 0.0), z - r.end.y)
		menor = minf(menor, Vector2(dx, dz).length())
	if menor >= FAIXA_DO_TALUDE:
		return 0.0
	for b in _fora_do_talude:
		if (b as Rect2).has_point(p):
			return 0.0
	return -PROFUNDIDADE_TRINCHEIRA * (1.0 - menor / FAIXA_DO_TALUDE)


## A altura do chão num ponto: zero, exceto nas crateras (um buraco com a borda de terra solta em volta) e nas trincheiras.
func _altura_do_chao(x: float, z: float) -> float:
	var h := 0.0
	for cr in _crateras:
		var d := Vector2(x, z).distance_to(cr["c"])
		var raio: float = cr["raio"]
		var fundo: float = cr["fundo"]
		if d < raio:
			var q := d / raio
			h -= fundo * (1.0 - q * q)
		elif d < raio * 1.35:
			h += fundo * 0.25 * sin(PI * (d - raio) / (raio * 0.35))
	h += _rebaixo_da_trincheira(x, z)
	return h


## O chão inteiro: uma malha de altura (um ponto a cada 0,5 m), com o material de terra do pacote, e a colisão dela mesma.
func _terreno() -> void:
	var nx := int(roundf((LIMITE_X.y - LIMITE_X.x) / PASSO_TERRENO)) + 1
	var nz := int(roundf((LIMITE_Z.y - LIMITE_Z.x) / PASSO_TERRENO)) + 1
	var alturas := PackedFloat32Array()
	alturas.resize(nx * nz)
	for j in nz:
		for i in nx:
			alturas[j * nx + i] = _altura_do_chao(LIMITE_X.x + PASSO_TERRENO * i, LIMITE_Z.x + PASSO_TERRENO * j)
	var vertices := PackedVector3Array()
	var normais := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for j in nz:
		for i in nx:
			var x := LIMITE_X.x + PASSO_TERRENO * i
			var z := LIMITE_Z.x + PASSO_TERRENO * j
			var h := alturas[j * nx + i]
			var ie := mini(i + 1, nx - 1)
			var io := maxi(i - 1, 0)
			var je := mini(j + 1, nz - 1)
			var jo := maxi(j - 1, 0)
			var dx := (alturas[j * nx + ie] - alturas[j * nx + io]) / (PASSO_TERRENO * float(ie - io))
			var dz := (alturas[je * nx + i] - alturas[jo * nx + i]) / (PASSO_TERRENO * float(je - jo))
			vertices.append(Vector3(x, h, z))
			normais.append(Vector3(-dx, 1.0, -dz).normalized())
			uvs.append(Vector2(x * 0.25, z * 0.25))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			# o Godot vê a face de frente no sentido horário (visto de cima, para o chão): a ordem é essa
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normais
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	malha.surface_set_material(0, (_malha("piso_4x4")["malha"] as Mesh).surface_get_material(0))
	var no := MeshInstance3D.new()
	no.name = "Terreno"
	no.mesh = malha
	add_child(no)
	var forma := CollisionShape3D.new()
	forma.shape = malha.create_trimesh_shape()
	_corpo.add_child(forma)


# --- as peças -------------------------------------------------------------------------------------------------------------

## Um retângulo do chão, em x0 a x1 e z0 a z1, espelhado em x no lado laranja.
func _ret(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	var a := -x1 if _espelho else x0
	var b := -x0 if _espelho else x1
	return Rect2(a, z0, b - a, z1 - z0)


func _px(x: float) -> float:
	return -x if _espelho else x


func _gira(graus: float) -> float:
	return -graus if _espelho else graus


## Parede de sacos: cada trecho é dividido em peças de 2,21 m, alternando os três modelos de sacos. A base fica em y0 (o fundo
## da trincheira, ou o campo, para as barricadas).
func _sacos(r: Rect2, y0: float = 0.0) -> void:
	_trecho(r, ["parede_2m_a", "parede_2m_b", "parede_2m_e"], COMPRIMENTO_SACOS, 0.0, true, SOBREPOSICAO_SACOS, y0)
	_fundos.append({"r": r, "y0": y0})


## Parede fina de bunker (0,07 m de espessura). A colisão tem a espessura real: a cápsula do jogador tem 0,7 m de largura, e a
## varredura dela não atravessa uma parede tão fina; assim as junções encostam sem se sobrepor.
func _parede_fina(r: Rect2) -> void:
	_trecho(r, ["bunker_2m_a"], 2.0, 0.0, true)


## Tábuas do chão da trincheira, na altura y0 do fundo dela. As tábuas em si não têm colisão; o que para a bala e os pés é
## uma placa fina do tamanho do trecho, de y0 até o topo das tábuas. Assim a bala para na madeira que se vê, e não no chão
## escondido embaixo dela (a marca de bala cai na superfície visível).
func _tabuas(r: Rect2, y0: float = 0.0) -> void:
	_trecho(r, ["tabuas"], COMPRIMENTO_TABUAS, 0.0, false, 0.0, y0)
	var c := r.get_center()
	_caixas.append({"t": Transform3D(Basis(), Vector3(c.x, y0 + ESPESSURA_TABUAS * 0.5, c.y)),
		"tam": Vector3(r.size.x, ESPESSURA_TABUAS, r.size.y), "nome": "tabuas"})


## Porta de bunker, encaixada no retângulo dela, com a base em y0 e, se "altura" for dada, esticada até essa altura (a porta de
## trincheira vai até o topo dos sacos). Os colisores são os dois batentes e a verga: o vão fica livre, para o jogador atravessar.
func _porta(r: Rect2, nome: String, y0: float = 0.0, altura: float = 0.0) -> void:
	var t := _encaixar(nome, r, false, 0.0, false, y0, altura)
	_colisores_da_porta(nome, t * (_malha(nome)["pre"] as Transform3D))


## Os três colisores de uma porta, com a medida da malha (lo e hi, do pacote) e a transformação completa dela no mundo.
func _colisores_da_porta(nome: String, t: Transform3D) -> void:
	var caixa: Dictionary = PecasTrincheiras.CAIXAS[nome]
	var lo: Vector3 = caixa["min"]
	var hi: Vector3 = caixa["max"]
	var vao: Vector2 = VAO_DA_PORTA[nome]
	# batente esquerdo, batente direito e verga (o que fica sobre o vão)
	_caixa_local(t, lo, Vector3(vao.x, ALTURA_DA_VERGA, hi.z), nome)
	_caixa_local(t, Vector3(vao.y, lo.y, lo.z), Vector3(hi.x, ALTURA_DA_VERGA, hi.z), nome)
	_caixa_local(t, Vector3(lo.x, ALTURA_DA_VERGA, lo.z), hi, nome)


## Uma caixa de colisão dada em medidas da malha (lo e hi), com a transformação completa "t" (a peça já encaixada e girada).
func _caixa_local(t: Transform3D, lo: Vector3, hi: Vector3, nome: String) -> void:
	var escala := Vector3(t.basis.x.length(), t.basis.y.length(), t.basis.z.length())
	_caixas.append({"t": Transform3D(t.basis.orthonormalized(), t * ((lo + hi) * 0.5)), "tam": (hi - lo) * escala, "nome": nome})


## Um trecho de parede ou de chão: a peça é repetida ao longo do comprimento, em partes iguais, e cada parte é encaixada.
## Com sobreposição, cada peça entra um pouco na vizinha (sem isso sobra fresta entre as pontas arredondadas). O colisor é um
## só para o trecho inteiro, do tamanho do retângulo, para as sobreposições não aparecerem como colisores que se batem.
func _trecho(r: Rect2, modelos: Array, comprimento_peca: float, espessura_min: float, colisor: bool, sobreposicao: float = 0.0, y0: float = 0.0) -> void:
	var compr := maxf(r.size.x, r.size.y)
	if compr < 0.2:
		return
	var longo_x := r.size.x >= r.size.y
	# o número de peças leva em conta a sobra: cada uma tem o comprimento da peça, menos a sobreposição das duas pontas
	var n := maxi(1, roundi(compr / (comprimento_peca - sobreposicao)))
	var altura := 0.0
	for modelo in modelos:
		var malha := _malha(modelo)
		altura = maxf(altura, (malha["hi"] as Vector3).y - (malha["lo"] as Vector3).y)
	var meia := sobreposicao * 0.5
	for k in n:
		var a := compr * float(k) / float(n)
		var b := compr * float(k + 1) / float(n)
		if k > 0:
			a = maxf(0.0, a - meia)
		if k < n - 1:
			b = minf(compr, b + meia)
		var sub: Rect2
		if longo_x:
			sub = Rect2(r.position.x + a, r.position.y, b - a, r.size.y)
		else:
			sub = Rect2(r.position.x, r.position.y + a, r.size.x, b - a)
		var nome: String = modelos[_sementes.randi() % modelos.size()]
		_encaixar(nome, sub, _sementes.randi() % 2 == 1, espessura_min, false, y0)
	if colisor:
		_caixa_de_trecho(r, altura, String(modelos[0]), y0)


## O fundo de cada trecho de sacos: uma parede cheia, do tamanho do colisor, atrás das peças. As tábuas do modelo deixam
## frestas entre si, e o modelo parede_2m_b não tem tábua nenhuma; sem o fundo, a terra aparece entre os postes.
func _montar_fundos() -> void:
	# uma cor de madeira velha, lisa: a textura de um caixote esticada no fundo ficava listrada
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.35, 0.25)
	material.roughness = 0.95
	for fundo in _fundos:
		var r: Rect2 = fundo["r"]
		var caixa := BoxMesh.new()
		caixa.size = Vector3(r.size.x, ALTURA_DO_SACO, r.size.y)
		var no := MeshInstance3D.new()
		no.name = "Fundo"
		no.mesh = caixa
		no.material_override = material
		var c := r.get_center()
		no.position = Vector3(c.x, float(fundo["y0"]) + ALTURA_DO_SACO * 0.5, c.y)
		add_child(no)


## O colisor de um trecho inteiro: o retângulo do chão, com a altura das peças, a partir da base y0.
func _caixa_de_trecho(r: Rect2, altura: float, nome: String, y0: float = 0.0) -> void:
	var c := r.get_center()
	_caixas.append({"t": Transform3D(Basis(), Vector3(c.x, y0 + altura * 0.5, c.y)), "tam": Vector3(r.size.x, altura, r.size.y), "nome": nome})


## Encaixa a peça no retângulo do chão: o comprimento da peça vai para o lado longo do retângulo, e a peça é esticada nesses
## dois eixos (até 10%) para que o contorno dela caia exatamente no retângulo. A base vai para y0. Com "altura" dada, a peça
## também é esticada na vertical até essa altura.
func _encaixar(nome: String, r: Rect2, virar: bool, espessura_min: float, colisor: bool, y0: float = 0.0, altura: float = 0.0) -> Transform3D:
	var m := _malha(nome)
	var lo: Vector3 = m["lo"]
	var hi: Vector3 = m["hi"]
	var ex := hi.x - lo.x
	var ez := hi.z - lo.z
	var giro := 0.0
	var sx := r.size.x / ex
	var sz := r.size.y / ez
	if (r.size.x >= r.size.y) != (ex >= ez):
		giro = PI * 0.5
		sx = r.size.y / ex
		sz = r.size.x / ez
	var sy := 1.0 if altura <= 0.0 else altura / (hi.y - lo.y)
	if virar:
		giro += PI
	var base := Basis(Vector3.UP, giro) * Basis.from_scale(Vector3(sx, sy, sz))
	var e := _envolvente(Transform3D(base, Vector3.ZERO), lo, hi)
	var origem := Vector3(r.position.x - e.position.x, y0 - e.position.y, r.position.y - e.position.z)
	var t := Transform3D(base, origem)
	_colocar(nome, t, colisor, espessura_min)
	return t


## Põe um objeto solto no ponto (x, z), com o centro do contorno nele e girado em graus (em torno de y). Sem y_base, a base vai
## para o ponto mais baixo do chão sob a peça (o lado mais alto fica enterrado, e o mais baixo não flutua).
func _mobilia(nome: String, x: float, z: float, giro_graus: float, y_base: float = NAN, colisor: bool = true) -> void:
	var t := _pose(nome, Basis(Vector3.UP, deg_to_rad(_gira(giro_graus))), _px(x), z, y_base)
	_colocar(nome, t, colisor, 0.0)


## Uma chapa de zinco caída no chão: ela vem em pé na cena, então é deitada antes de girar.
func _chapa_no_chao(x: float, z: float, giro_graus: float) -> void:
	var base := Basis(Vector3.UP, deg_to_rad(_gira(giro_graus))) * Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
	_colocar("chapa", _pose("chapa", base, _px(x), z, NAN), true, 0.0)


## Uma árvore: a base dela no ponto (x, z), com um cilindro de colisão do tronco.
func _arvore(nome: String, x: float, z: float, giro_graus: float, raio: float) -> void:
	var t := _pose(nome, Basis(Vector3.UP, deg_to_rad(giro_graus)), x, z, 0.0)
	_colocar(nome, t, false, 0.0)
	_cilindros.append({"pos": Vector3(x, 0.0, z), "raio": raio})


## Um tronco caído: a envoltória dele é o colisor.
func _tombada(nome: String, x: float, z: float, giro_graus: float) -> void:
	_colocar(nome, _pose(nome, Basis(Vector3.UP, deg_to_rad(giro_graus)), x, z, NAN), true, 0.0)


## A altura do topo da peça (a coluna onde se põem os objetos, como a cozinha em cima da mesa).
func _topo(nome: String) -> float:
	return float((_malha(nome)["hi"] as Vector3).y)


## A posição da peça com o centro do contorno em (x, z), girada. A base vai para y_base; sem ele (NAN), para o chão sob a
## peça (o ponto mais baixo entre o centro e os cantos do contorno).
func _pose(nome: String, base: Basis, x: float, z: float, y_base: float) -> Transform3D:
	var m := _malha(nome)
	var e := _envolvente(Transform3D(base, Vector3.ZERO), m["lo"], m["hi"])
	var centro := e.position + e.size * 0.5
	var y := y_base
	if is_nan(y_base):
		y = INF
		for dx in [-e.size.x * 0.5, 0.0, e.size.x * 0.5]:
			for dz in [-e.size.z * 0.5, 0.0, e.size.z * 0.5]:
				y = minf(y, _altura_do_chao(x + dx, z + dz))
	return Transform3D(base, Vector3(x - centro.x, y - e.position.y, z - centro.z))


## Guarda uma instância da peça (com a transformação do nó dela) e, se for o caso, o colisor dela.
func _colocar(nome: String, t: Transform3D, colisor: bool, espessura_min: float) -> void:
	var m := _malha(nome)
	if not _multi.has(nome):
		_multi[nome] = []
	(_multi[nome] as Array).append(t * (m["pre"] as Transform3D))
	if colisor:
		_colisor_da_peca(nome, m, t)


## O colisor de um objeto solto (móvel, saco, chapa, tronco, cobertura): a envoltória convexa da malha, no lugar dele. Assim o
## colisor segue o formato do objeto, e não uma caixa do tamanho da malha com espaço vazio em volta.
func _colisor_da_peca(nome: String, m: Dictionary, t: Transform3D) -> void:
	var transformacao: Transform3D = t * (m["pre"] as Transform3D)
	var pontos := PackedVector3Array()
	for p in m["convexa"]:
		pontos.append(transformacao * (p as Vector3))
	_convexas.append({"pontos": pontos, "nome": nome})


## A caixa que envolve a peça depois de uma transformação (oito cantos, cada um transformado).
func _envolvente(t: Transform3D, lo: Vector3, hi: Vector3) -> AABB:
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	for i in 8:
		var c := Vector3(hi.x if (i & 1) != 0 else lo.x, hi.y if (i & 2) != 0 else lo.y, hi.z if (i & 4) != 0 else lo.z)
		var w := t * c
		mn = mn.min(w)
		mx = mx.max(w)
	return AABB(mn, mx - mn)


## A peça carregada uma vez: a malha, a transformação do nó dela na cena (pre), a caixa na cena (lo e hi) e a envoltória convexa
## da malha. A caixa vem de scripts/pecas_trincheiras.gd, que o teste confere com a malha importada.
func _malha(nome: String) -> Dictionary:
	if _malhas.has(nome):
		return _malhas[nome]
	var cena := load(PASTA + nome + ".glb") as PackedScene
	var raiz := cena.instantiate()
	var no := _achar_malha(raiz)
	var pre := Transform3D.IDENTITY
	var n: Node = no
	while n != null and n != raiz:
		pre = (n as Node3D).transform * pre
		n = n.get_parent()
	var caixa: Dictionary = PecasTrincheiras.CAIXAS[nome]
	var env := _envolvente(pre, caixa["min"], caixa["max"])
	var d := {"malha": no.mesh, "pre": pre, "lo": env.position, "hi": env.position + env.size}
	d["convexa"] = (no.mesh as Mesh).create_convex_shape(true, false).points
	raiz.free()
	_malhas[nome] = d
	return d


func _achar_malha(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for f in n.get_children():
		var achada := _achar_malha(f)
		if achada != null:
			return achada
	return null


# --- montagem -------------------------------------------------------------------------------------------------------------

## Uma malha por peça: todas as instâncias de cada peça saem numa chamada só (MultiMesh), para o celular não gastar chamadas.
func _montar_instancias() -> void:
	for nome in _multi.keys():
		var lista: Array = _multi[nome]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _malha(nome)["malha"]
		mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i] as Transform3D)
		var no := MultiMeshInstance3D.new()
		no.name = "Malhas_" + nome
		no.multimesh = mm
		# as tábuas são madeira: o pacote BODYFRAME troca o material delas (ele só atua nas malhas marcadas assim)
		if nome == "tabuas":
			no.set_meta(BodyframeRealism.META_TIPO, "madeira")
		add_child(no)


## Os colisores: as caixas (paredes, portas e o limite), as envoltórias convexas dos objetos soltos e os cilindros das árvores,
## todos num corpo estático do mapa.
func _montar_colisores() -> void:
	for c in _caixas:
		var forma := CollisionShape3D.new()
		var caixa := BoxShape3D.new()
		caixa.size = c["tam"]
		forma.shape = caixa
		forma.transform = c["t"]
		_corpo.add_child(forma)
	for c in _convexas:
		var forma := CollisionShape3D.new()
		var convexa := ConvexPolygonShape3D.new()
		convexa.points = c["pontos"]
		forma.shape = convexa
		_corpo.add_child(forma)
	for c in _cilindros:
		var forma := CollisionShape3D.new()
		var cil := CylinderShape3D.new()
		cil.radius = c["raio"]
		cil.height = 10.0
		forma.shape = cil
		var p: Vector3 = c["pos"]
		forma.transform = Transform3D(Basis(), Vector3(p.x, 5.0, p.z))
		_corpo.add_child(forma)

class_name Partida
extends Node
## Regras de rodada, no estilo mata-mata por equipe: compra, rodada ao vivo, fim da rodada e nova rodada.
## Time 0 (Azul) defende: se o tempo acaba com as duas equipes vivas, o Azul vence. Time 1 (Laranja) ataca.

signal fase_mudou(fase: int)
signal morte(quem: String, causa: String, arma_nome: String, na_cabeca: bool)
signal partida_terminou(vencedor: int)

enum Fase { COMPRA, AO_VIVO, FIM_DA_RODADA, FIM_DE_PARTIDA }

const TEMPO_COMPRA := 10.0
const TEMPO_RODADA := 115.0
const TEMPO_FIM := 5.0
const VITORIAS_PARA_GANHAR := 6
const PREMIO_VITORIA := 3250
const PREMIO_DERROTA := 1400
const PREMIO_ABATE := 300
const PRECO_COLETE := 650
const ITENS_COMPRA: Array[StringName] = [&"scar", &"colete"]

var fase: Fase = Fase.COMPRA
var tempo := TEMPO_COMPRA
var rodada := 1
var placar: Array[int] = [0, 0]
var combatentes: Array[Combatente] = []
var nascimentos: Array = [[], []]
var vencedor_da_rodada := -1
var ativa := false


func adicionar(c: Combatente) -> void:
	combatentes.append(c)
	c.morreu.connect(_ao_morrer)


func definir_nascimentos(time: int, pontos: Array[Vector3]) -> void:
	nascimentos[time] = pontos


## O ponto de nascimento do combatente de número i do time. Sem pontos definidos (a cena ainda não tem mapa), o azul
## nasce a oeste e o laranja a leste, de 2 m em 2 m a partir da origem, para ninguém nascer em cima de outro.
func _nascimento(time: int, i: int) -> Vector3:
	var pontos: Array = nascimentos[time]
	if not pontos.is_empty():
		var p: Vector3 = pontos[i % pontos.size()]
		return p
	var lado := -1.0 if time == 0 else 1.0
	return Vector3(lado * (2.0 + 2.0 * i), 0.0, 0.0)


func iniciar() -> void:
	ativa = true
	rodada = 1
	placar = [0, 0]
	_comecar_compra()


## Há algum time inimigo em jogo? Sem bots, só o jogador está na partida.
func tem_adversarios() -> bool:
	for c in combatentes:
		if c.time == 1:
			return true
	return false


## A compra abre na fase de compra e, sem adversários (modo livre), o tempo todo.
func compra_aberta() -> bool:
	return fase == Fase.COMPRA or not tem_adversarios()


## Nome e preço de um item da compra, para o menu (texto no desktop, botões no celular).
static func rotulo_compra(item: StringName) -> String:
	if item == &"colete":
		return "Colete   $%d" % PRECO_COLETE
	return "%s   $%d" % [String(Arma.CATALOGO[item]["nome"]), int(Arma.CATALOGO[item]["preco"])]


## Compra um item da partida (colete ou uma arma da lista de compra), só na fase de compra. Pegar uma arma no meio da
## rodada é com o cinturão (ver Combatente.pegar_arma), que não depende da fase.
func comprar(c: Combatente, item: StringName) -> bool:
	if not compra_aberta() or not c.vivo:
		return false
	if item == &"colete":
		if c.dinheiro < PRECO_COLETE:
			return false
		c.dinheiro -= PRECO_COLETE
		c.colete = 100.0
		return true
	if not ITENS_COMPRA.has(item):
		return false
	return c.pegar_arma(item)


func _physics_process(delta: float) -> void:
	if not ativa:
		return
	tempo -= delta
	match fase:
		Fase.COMPRA:
			if tempo <= 0.0:
				_comecar_rodada()
		Fase.AO_VIVO:
			var vivos: Array[int] = _vivos_por_time()
			if not tem_adversarios():
				# modo livre (sem bots): o relógio não conta, e a rodada acaba quando o jogador morre
				tempo = -1.0
				if vivos[0] == 0:
					_acabar_rodada(-1)
			elif vivos[0] == 0 or vivos[1] == 0:
				var vencedor := -1
				if vivos[0] > 0:
					vencedor = 0
				elif vivos[1] > 0:
					vencedor = 1
				_acabar_rodada(vencedor)
			elif tempo <= 0.0:
				_acabar_rodada(0)
		Fase.FIM_DA_RODADA:
			if tempo <= 0.0:
				_proxima_rodada()


func _comecar_compra() -> void:
	vencedor_da_rodada = -1
	var contagem: Array[int] = [0, 0]
	for c in combatentes:
		var p := _nascimento(c.time, contagem[c.time])
		contagem[c.time] += 1
		# o time azul nasce a oeste olhando para o leste; o laranja, a leste olhando para o oeste
		c.reviver(p, -PI * 0.5 if c.time == 0 else PI * 0.5)
		c.liberar(false)
		if c is Bot:
			_comprar_bot(c as Bot)
	_mudar(Fase.COMPRA, TEMPO_COMPRA)
	# sem adversários não há o que esperar: a rodada começa ao vivo na hora
	if not tem_adversarios():
		_comecar_rodada()


func _comecar_rodada() -> void:
	_mudar(Fase.AO_VIVO, TEMPO_RODADA)
	for c in combatentes:
		c.liberar(true)


func _acabar_rodada(vencedor: int) -> void:
	vencedor_da_rodada = vencedor
	if vencedor >= 0:
		placar[vencedor] += 1
	for c in combatentes:
		c.dinheiro += PREMIO_VITORIA if c.time == vencedor else PREMIO_DERROTA
		c.liberar(false)
	_mudar(Fase.FIM_DA_RODADA, TEMPO_FIM)


func _proxima_rodada() -> void:
	if placar[0] >= VITORIAS_PARA_GANHAR or placar[1] >= VITORIAS_PARA_GANHAR:
		_mudar(Fase.FIM_DE_PARTIDA, 0.0)
		partida_terminou.emit(0 if placar[0] > placar[1] else 1)
		return
	rodada += 1
	_comecar_compra()


func _comprar_bot(b: Bot) -> void:
	if b.dinheiro >= int(Arma.CATALOGO[&"scar"]["preco"]):
		comprar(b, &"scar")
	if b.colete <= 0.0 and b.dinheiro >= PRECO_COLETE:
		comprar(b, &"colete")


func _mudar(nova: Fase, t: float) -> void:
	fase = nova
	tempo = t
	fase_mudou.emit(int(nova))


func _vivos_por_time() -> Array[int]:
	var v: Array[int] = [0, 0]
	for c in combatentes:
		if c.vivo:
			v[c.time] += 1
	return v


func _ao_morrer(quem: Combatente, causa: Combatente, arma_nome: String, na_cabeca: bool) -> void:
	var causa_nome := ""
	if causa != null and causa != quem:
		causa_nome = causa.nome
		if causa.time != quem.time:
			causa.dinheiro += PREMIO_ABATE
	morte.emit(quem.nome, causa_nome, arma_nome, na_cabeca)

class_name Combatente
extends CharacterBody3D
## Quem está em campo (jogador ou bot): time, vida, colete, arma e morte. Todo tiro que acerta passa por tomar_dano.
## Use configurar() antes de add_child(): a cor do corpo depende do time.

signal morreu(quem: Combatente, causa: Combatente, arma_nome: String, na_cabeca: bool)
## Um tiro saiu desta arma. O evento (ver Acustica.novo_evento) é tocado pelo som dos disparos.
signal disparou(evento: Dictionary)

const VIDA_MAXIMA := 100.0
const MULTIPLICADOR_CABECA := 4.0
const ALTURA_EM_PE := 1.8
const ALTURA_AGACHADO := 1.2
const RAIO := 0.35
const GRAVIDADE := 9.8

var nome := "Combatente"
var time := 0
var vida := VIDA_MAXIMA
var colete := 0.0
var vivo := true
var liberado := false
var agachado := false
var dinheiro := 800
var arma: Arma
## O arsenal: cada arma que o combatente tem, com a munição dela. A arma da mão é uma delas (ver pegar_arma).
var armas: Dictionary = {}
var altura := ALTURA_EM_PE
var corpo: MeshInstance3D
var _forma: CapsuleShape3D
var _colisor: CollisionShape3D


func configurar(nome_: String, time_: int) -> void:
	nome = nome_
	time = time_


func _ready() -> void:
	collision_layer = Balistica.CAMADA_COMBATENTE
	collision_mask = Balistica.CAMADA_MUNDO | Balistica.CAMADA_PORTA
	add_to_group(&"combatente")
	_armas_iniciais()
	_forma = CapsuleShape3D.new()
	_forma.radius = RAIO
	_forma.height = altura
	_colisor = CollisionShape3D.new()
	_colisor.shape = _forma
	add_child(_colisor)
	corpo = MeshInstance3D.new()
	var malha := CapsuleMesh.new()
	malha.radius = RAIO
	malha.height = altura
	corpo.mesh = malha
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.42, 0.95) if time == 0 else Color(0.95, 0.5, 0.15)
	mat.roughness = 0.8
	corpo.material_override = mat
	add_child(corpo)
	definir_altura(altura)


func definir_altura(nova: float) -> void:
	altura = nova
	_forma.height = nova
	_colisor.position.y = nova * 0.5
	if corpo.mesh is CapsuleMesh:  # o bot tem o militar no lugar da cápsula (ver Bot._ready)
		(corpo.mesh as CapsuleMesh).height = nova
	corpo.position.y = nova * 0.5


func liberar(valor: bool) -> void:
	liberado = valor


func aplicar_gravidade(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVIDADE * delta


func tomar_dano(dano: float, na_cabeca: bool, atacante: Combatente, arma_nome: String) -> void:
	if not vivo:
		return
	var d: float = dano * (MULTIPLICADOR_CABECA if na_cabeca else 1.0)
	if colete > 0.0 and not na_cabeca:
		d *= 0.5
		colete = maxf(0.0, colete - d)
	vida = maxf(0.0, vida - d)
	_ao_tomar_dano(atacante)
	if vida <= 0.0:
		_morrer(atacante, arma_nome, na_cabeca)


func reviver(posicao: Vector3, yaw: float) -> void:
	vivo = true
	vida = VIDA_MAXIMA
	colete = 0.0
	agachado = false
	arma = null
	_armas_iniciais()
	definir_altura(ALTURA_EM_PE)
	global_position = posicao
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	corpo.rotation = Vector3.ZERO
	corpo.position.y = ALTURA_EM_PE * 0.5
	corpo.visible = true
	_colisor.disabled = false


## O arsenal de partida: a arma da mão (a pistola, se não veio outra) e o soco, que todo combatente tem.
func _armas_iniciais() -> void:
	if arma == null:
		arma = _nova_arma(&"pistola")
	armas = {arma.id: arma, &"soco": _nova_arma(&"soco")}


## Uma arma nova deste combatente: com munição infinita, se ele a tem (ver _municao_infinita).
func _nova_arma(id: StringName) -> Arma:
	var nova := Arma.new(id)
	nova.infinita = _municao_infinita()
	return nova


## Se as armas deste combatente têm munição infinita. O bot não tem: segue com a munição contada. O jogador sobrescreve.
func _municao_infinita() -> bool:
	return false


## Pega a arma: se o combatente já a tem, ela volta para a mão com a munição que tinha; se não, paga o preço dela (grátis
## por enquanto) e entra com o pente cheio. Devolve false se a arma não existe ou se falta dinheiro.
func pegar_arma(id: StringName) -> bool:
	if not Arma.CATALOGO.has(id):
		return false
	if not armas.has(id):
		var preco := int(Arma.CATALOGO[id]["preco"])
		if dinheiro < preco:
			return false
		dinheiro -= preco
		armas[id] = _nova_arma(id)
	arma = armas[id]
	return true


## Gancho para quem reage a tiro (o bot passa a procurar quem atirou).
func _ao_tomar_dano(_atacante: Combatente) -> void:
	pass


func _morrer(atacante: Combatente, arma_nome: String, na_cabeca: bool) -> void:
	vivo = false
	morreu.emit(self, atacante, arma_nome, na_cabeca)

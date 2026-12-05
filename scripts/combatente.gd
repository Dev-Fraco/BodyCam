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
	if arma == null:
		arma = Arma.new(&"pistola")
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
	arma = Arma.new(&"pistola")
	definir_altura(ALTURA_EM_PE)
	global_position = posicao
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	corpo.rotation = Vector3.ZERO
	corpo.position.y = ALTURA_EM_PE * 0.5
	corpo.visible = true
	_colisor.disabled = false


## Gancho para quem reage a tiro (o bot passa a procurar quem atirou).
func _ao_tomar_dano(_atacante: Combatente) -> void:
	pass


func _morrer(atacante: Combatente, arma_nome: String, na_cabeca: bool) -> void:
	vivo = false
	morreu.emit(self, atacante, arma_nome, na_cabeca)

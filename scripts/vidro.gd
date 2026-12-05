class_name Vidro
extends StaticBody3D
## Uma janela: a vidraça é a parte que quebra. Inteira, ela segura a bala; quebrada, some (o vidro e a colisão) e a bala
## segue com menos velocidade (ver Projetil). A moldura é sólida e continua no lugar.

const ESTILHACOS := 18
const TEMPO_ESTILHACO := 0.9
const TAMANHO_ESTILHACO := 0.035

var quebrado := false
var _colisor: CollisionShape3D
var _malha: MeshInstance3D


## Liga a vidraça: o colisor e a malha que saem quando ela quebra. Quem chama é a janela (CasaModular).
func configurar(colisor: CollisionShape3D, malha: MeshInstance3D) -> void:
	_colisor = colisor
	_malha = malha
	add_to_group(&"vidro")


## Quebra a vidraça no ponto dado; os estilhaços voam no sentido da bala. Quebrada, ela não bloqueia mais nada.
func quebrar(ponto: Vector3, direcao: Vector3) -> void:
	if quebrado:
		return
	quebrado = true
	_colisor.set_deferred("disabled", true)
	_malha.visible = false
	_estilhacar(ponto, direcao)


func _estilhacar(ponto: Vector3, direcao: Vector3) -> void:
	var malha := QuadMesh.new()
	malha.size = Vector2(TAMANHO_ESTILHACO, TAMANHO_ESTILHACO)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.82, 0.92, 1.0, 0.55)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	malha.material = material
	var particulas := CPUParticles3D.new()
	particulas.mesh = malha
	particulas.one_shot = true
	particulas.explosiveness = 1.0
	particulas.amount = ESTILHACOS
	particulas.lifetime = TEMPO_ESTILHACO
	if direcao.length() > 0.001:
		particulas.direction = direcao.normalized()
	particulas.spread = 35.0
	particulas.initial_velocity_min = 0.6
	particulas.initial_velocity_max = 2.4
	particulas.gravity = Vector3(0.0, -9.8, 0.0)
	particulas.emitting = true
	particulas.finished.connect(particulas.queue_free)
	get_parent().add_child(particulas)
	particulas.global_position = ponto

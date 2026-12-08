class_name EfeitoPoeira
extends EfeitoRealismo
## Efeito 7, poeira e partículas do ambiente. Um volume de grãos de poeira flutuando, que a luz dos feixes pega. É um
## GPUParticles3D com um material próprio (shaders/poeira_ambiente.gdshader). O nó é criado com `criar`.

const SHADER := preload("res://addons/bodyframe_realism/shaders/poeira_ambiente.gdshader")

## Quantas partículas existem ao mesmo tempo. A qualidade define este número.
var quantidade := 60
## Tamanho, em metros, da caixa em que a poeira nasce e flutua.
var extensao := Vector3(6.0, 3.0, 6.0)
## Velocidade média de deriva, em metros por segundo. Poeira no ar anda devagar.
var velocidade := 0.05
## Opacidade de cada grão: a poeira é quase transparente.
var opacidade := 0.08
## Cor dos grãos.
var cor := Color(0.86, 0.8, 0.7)
## Tamanho de cada grão, em metros.
var tamanho := 0.025

var no: GPUParticles3D
var _malha: QuadMesh
var _material: ShaderMaterial


func _init() -> void:
	nome = "poeira"


func limites() -> Dictionary:
	return {"quantidade": [0.0, 400.0], "velocidade": [0.0, 1.0], "opacidade": [0.0, 1.0], "tamanho": [0.01, 0.3]}


## Cria o volume de poeira como filho de `pai`, centrado em `centro`. Substitui o anterior, se houver.
func criar(pai: Node3D, centro: Vector3, nova_extensao: Vector3 = Vector3.ZERO) -> GPUParticles3D:
	destruir()
	if nova_extensao != Vector3.ZERO:
		extensao = nova_extensao
	no = GPUParticles3D.new()
	no.name = "BodyframePoeira"
	no.local_coords = false
	no.lifetime = 9.0
	no.preprocess = 9.0
	no.visibility_aabb = AABB(-extensao, extensao * 2.0)

	var processo := ParticleProcessMaterial.new()
	processo.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	processo.emission_box_extents = extensao * 0.5
	processo.direction = Vector3(1.0, 0.2, 0.0)
	processo.spread = 180.0
	processo.gravity = Vector3.ZERO
	processo.initial_velocity_min = velocidade * 0.5
	processo.initial_velocity_max = velocidade * 1.5
	# o tamanho do grão vem do QuadMesh (em metros); a escala da partícula só varia em volta dele
	processo.scale_min = 0.6
	processo.scale_max = 1.4
	no.process_material = processo

	_malha = QuadMesh.new()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_malha.material = _material
	no.draw_pass_1 = _malha

	pai.add_child(no)
	no.global_position = centro
	aplicar()
	return no


## Atualiza quantidade, tamanho, cor e força no nó já criado.
func aplicar() -> void:
	if no == null:
		return
	# o GPUParticles3D não aceita quantidade zero (mínimo 1): desligado, para de emitir e some na hora
	no.amount = maxi(int(quantidade), 1)
	no.emitting = em_uso() and int(quantidade) > 0
	no.visible = em_uso()
	var processo := no.process_material as ParticleProcessMaterial
	if processo != null:
		processo.initial_velocity_min = velocidade * 0.5
		processo.initial_velocity_max = velocidade * 1.5
	if _malha != null:
		_malha.size = Vector2(tamanho, tamanho)
	if _material != null:
		_material.set_shader_parameter("cor", cor)
		_material.set_shader_parameter("opacidade", _forca(opacidade))


func destruir() -> void:
	if no != null and is_instance_valid(no):
		no.queue_free()
	no = null
	_malha = null
	_material = null

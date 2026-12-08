class_name EfeitoFeixesLuz
extends EfeitoRealismo
## Efeito 8, feixes de luz através de fumaça e poeira. Cada feixe é um cone aditivo (shaders/feixe_luz.gdshader), sem
## sombra. A fonte fica no topo do cone e o feixe alarga até o chão.

const SHADER := preload("res://addons/bodyframe_realism/shaders/feixe_luz.gdshader")
## Brilho máximo de um feixe com intensidade 1. Abaixo disso o feixe é sutil, como de verdade.
const BRILHO_MAXIMO := 0.07

## Cor da luz do feixe (o padrão é a luz de sol de fim de tarde).
var cor := Color(1.0, 0.94, 0.82)
## Quanta poeira aparece dentro do feixe: 0 é liso, 1 é bem marcado.
var tremulacao := 0.5

var feixes: Array[MeshInstance3D] = []
var _materiais: Array[ShaderMaterial] = []


func _init() -> void:
	nome = "feixes"


func limites() -> Dictionary:
	return {"tremulacao": [0.0, 1.0]}


## Cria um feixe que sai de `origem` na direção `direcao`, com `comprimento` e `raio` (no chão) em metros.
func criar(pai: Node3D, origem: Vector3, direcao: Vector3, comprimento: float = 3.0, raio: float = 0.6) -> MeshInstance3D:
	var sentido := direcao.normalized()
	var cone := CylinderMesh.new()
	cone.top_radius = raio * 0.25
	cone.bottom_radius = raio
	cone.height = comprimento
	cone.radial_segments = 24
	cone.rings = 6
	cone.cap_top = false
	cone.cap_bottom = false

	var material := ShaderMaterial.new()
	material.shader = SHADER
	cone.material = material
	_materiais.append(material)

	var no := MeshInstance3D.new()
	no.name = "BodyframeFeixe"
	no.mesh = cone
	# o topo do cone (raio pequeno, a fonte) fica em `origem`; o eixo +Y do cilindro aponta para a fonte
	no.transform = Transform3D(Basis(Quaternion(Vector3.UP, -sentido)), origem + sentido * comprimento * 0.5)
	pai.add_child(no)
	feixes.append(no)
	_aplicar_material(material)
	return no


## Atualiza a cor, a força e a poeira de todos os feixes.
func aplicar() -> void:
	for material in _materiais:
		_aplicar_material(material)


func _aplicar_material(material: ShaderMaterial) -> void:
	material.set_shader_parameter("cor", cor)
	material.set_shader_parameter("intensidade", _forca(BRILHO_MAXIMO))
	material.set_shader_parameter("tremulacao", tremulacao)


## Remove todos os feixes da cena.
func destruir() -> void:
	for no in feixes:
		if is_instance_valid(no):
			no.queue_free()
	feixes.clear()
	_materiais.clear()

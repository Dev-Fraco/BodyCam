class_name Mapa
extends Node3D
## Mapa de treino: um campo de 90 × 50 m com paredes, caixas e uma passagem no meio. Chão, paredes e caixas têm colisão
## e entram na malha de navegação dos bots. Os nascimentos ficam nas pontas: azul a oeste, laranja a leste.

const ALTURA_PAREDE := 3.0
const ESPESSURA := 0.5
const COR_CHAO := Color(0.3, 0.31, 0.3)
const COR_PAREDE := Color(0.55, 0.5, 0.42)
const COR_CAIXA := Color(0.45, 0.3, 0.15)
const COR_BLOCO := Color(0.3, 0.32, 0.36)

var regiao: NavigationRegion3D
var pontos_patrulha: Array[Vector3] = [
	Vector3(-25.0, 0.0, -20.0), Vector3(-5.0, 0.0, -20.0), Vector3(5.0, 0.0, -20.0), Vector3(25.0, 0.0, -20.0),
	Vector3(-25.0, 0.0, 20.0), Vector3(-5.0, 0.0, 20.0), Vector3(5.0, 0.0, 20.0), Vector3(25.0, 0.0, 20.0),
	Vector3(0.0, 0.0, 9.0), Vector3(-8.0, 0.0, -10.0), Vector3(8.0, 0.0, 10.0),
]
var nascimento_azul: Array[Vector3] = [
	Vector3(-40.0, 0.0, -20.0), Vector3(-40.0, 0.0, -14.0), Vector3(-40.0, 0.0, -8.0),
	Vector3(-40.0, 0.0, -2.0), Vector3(-40.0, 0.0, 4.0),
]
var nascimento_laranja: Array[Vector3] = [
	Vector3(40.0, 0.0, -20.0), Vector3(40.0, 0.0, -14.0), Vector3(40.0, 0.0, -8.0),
	Vector3(40.0, 0.0, -2.0), Vector3(40.0, 0.0, 4.0),
]


func construir() -> void:
	regiao = NavigationRegion3D.new()
	# a malha sai das colisões (não das malhas visuais): é mais barato e é o que se usa para bake em tempo de execução
	var malha_nav := NavigationMesh.new()
	malha_nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malha_nav.agent_radius = 0.5
	malha_nav.agent_height = 2.0
	malha_nav.cell_size = 0.25
	regiao.navigation_mesh = malha_nav
	add_child(regiao)
	_bloco(Vector3(0.0, -0.25, 0.0), Vector3(90.0, 0.5, 50.0), COR_CHAO, 0.95)
	var altura_meia: float = ALTURA_PAREDE * 0.5
	# perímetro
	_bloco(Vector3(0.0, altura_meia, -25.0), Vector3(90.0, ALTURA_PAREDE, ESPESSURA), COR_PAREDE)
	_bloco(Vector3(0.0, altura_meia, 25.0), Vector3(90.0, ALTURA_PAREDE, ESPESSURA), COR_PAREDE)
	_bloco(Vector3(-45.0, altura_meia, 0.0), Vector3(ESPESSURA, ALTURA_PAREDE, 50.0), COR_PAREDE)
	_bloco(Vector3(45.0, altura_meia, 0.0), Vector3(ESPESSURA, ALTURA_PAREDE, 50.0), COR_PAREDE)
	# divisórias com uma passagem no meio (z entre -5 e 5)
	_bloco(Vector3(-15.0, altura_meia, -15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), COR_PAREDE)
	_bloco(Vector3(-15.0, altura_meia, 15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), COR_PAREDE)
	_bloco(Vector3(15.0, altura_meia, -15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), COR_PAREDE)
	_bloco(Vector3(15.0, altura_meia, 15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), COR_PAREDE)
	# blocos grandes nas pontas e caixas espalhadas
	_bloco(Vector3(-35.0, 1.0, 0.0), Vector3(6.0, 2.0, 4.0), COR_BLOCO)
	_bloco(Vector3(35.0, 1.0, 0.0), Vector3(6.0, 2.0, 4.0), COR_BLOCO)
	_bloco(Vector3(-27.0, 0.6, -10.0), Vector3(2.5, 1.2, 1.5), COR_CAIXA)
	_bloco(Vector3(-27.0, 0.6, 10.0), Vector3(2.5, 1.2, 1.5), COR_CAIXA)
	_bloco(Vector3(27.0, 0.6, -10.0), Vector3(2.5, 1.2, 1.5), COR_CAIXA)
	_bloco(Vector3(27.0, 0.6, 10.0), Vector3(2.5, 1.2, 1.5), COR_CAIXA)
	_bloco(Vector3(0.0, 0.6, -4.0), Vector3(2.0, 1.2, 2.0), COR_CAIXA)
	_bloco(Vector3(-7.0, 0.6, 16.0), Vector3(3.0, 1.2, 2.0), COR_CAIXA)
	_bloco(Vector3(7.0, 0.6, -16.0), Vector3(3.0, 1.2, 2.0), COR_CAIXA)
	regiao.bake_navigation_mesh(false)


func _bloco(pos: Vector3, tamanho: Vector3, cor: Color, rugosidade: float = 0.85) -> void:
	var bloco := StaticBody3D.new()
	bloco.position = pos
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	bloco.add_child(colisor)
	var mi := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = tamanho
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.roughness = rugosidade
	malha.material = mat
	mi.mesh = malha
	bloco.add_child(mi)
	regiao.add_child(bloco)

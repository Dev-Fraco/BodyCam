class_name Mapa
extends Node3D
## Mapa de treino: um campo de 90 × 50 m com paredes, caixas, coberturas e uma passagem no meio. Chão, paredes, caixas
## e coberturas têm colisão e entram na malha de navegação dos bots. Os nascimentos ficam nas pontas: azul a oeste, laranja a leste.
## Há duas zonas de piso com superfície diferente (grama e cascalho): o passo do jogador muda de som em cada uma.

const ALTURA_PAREDE := 3.0
const ESPESSURA := 0.5
## Tipos de material: cada um vira um StandardMaterial3D com texturas PBR reais (CC0, Poly Haven) em mapeamento triplanar.
## "arquivos" é [difusa, normal, rugosidade, canal da rugosidade (0 = vermelho, 1 = verde do pacote ARM)].
const TIPO_CHAO := "chao"
const TIPO_PAREDE := "parede"
const TIPO_CAIXA := "caixa"
const TIPO_BLOCO := "bloco"
const TIPO_GRAMA := "grama"
const TIPO_CASCALHO := "cascalho"
const MATERIAIS := {
	"chao": {"pasta": "concrete_floor_02", "escala": 0.2,
		"arquivos": ["concrete_floor_02_diff.jpg", "concrete_floor_02_normal.jpg", "concrete_floor_02_rough.jpg", 0]},
	"parede": {"pasta": "brick_wall_001", "escala": 0.3,
		"arquivos": ["brick_wall_001_diff.jpg", "brick_wall_001_normal.jpg", "brick_wall_001_rough.jpg", 0]},
	"caixa": {"pasta": "brown_planks_03", "escala": 0.6,
		"arquivos": ["brown_planks_03_diff.jpg", "brown_planks_03_normal.jpg", "brown_planks_03_rough.jpg", 0]},
	"bloco": {"pasta": "concrete_wall_001", "escala": 0.25,
		"arquivos": ["concrete_wall_001_diff.jpg", "concrete_wall_001_normal.jpg", "concrete_wall_001_rough.jpg", 0]},
	"grama": {"pasta": "aerial_grass_rock", "escala": 0.35,
		"arquivos": ["textures/aerial_grass_rock_diff_1k.jpg", "textures/aerial_grass_rock_nor_gl_1k.jpg", "textures/aerial_grass_rock_rough_1k.jpg", 0]},
	"cascalho": {"pasta": "bicolour_gravel", "escala": 0.5,
		"arquivos": ["textures/bicolour_gravel_diff_1k.jpg", "textures/bicolour_gravel_nor_gl_1k.jpg", "textures/bicolour_gravel_arm_1k.jpg", 1]},
}
## Zonas de piso em metros (x, z): a grama é o canto sudoeste; o cascalho, o nordeste.
const ZONA_GRAMA := Rect2(-32.0, 8.0, 14.0, 14.0)
const ZONA_CASCALHO := Rect2(18.0, -23.0, 14.0, 10.0)
## Coberturas reais (Poly Haven, CC0). O tamanho e o centro da colisão vêm da medição do modelo em escala 1:1.
const MODELO_BARREIRA := "res://assets/modelos/concrete_road_barrier/concrete_road_barrier_1k.gltf"
const TAMANHO_BARREIRA := Vector3(1.55, 0.84, 0.64)
const CENTRO_BARREIRA := Vector3(0.0, 0.41, 0.02)
const MODELO_CAIXA_MILITAR := "res://assets/modelos/old_military_crate/old_military_crate_1k.gltf"
const TAMANHO_CAIXA_MILITAR := Vector3(1.82, 0.30, 0.98)
const CENTRO_CAIXA_MILITAR := Vector3(0.0, 0.15, -0.18)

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
	_bloco(Vector3(0.0, -0.25, 0.0), Vector3(90.0, 0.5, 50.0), TIPO_CHAO)
	_zona(ZONA_GRAMA, TIPO_GRAMA, "grama")
	_zona(ZONA_CASCALHO, TIPO_CASCALHO, "cascalho")
	var altura_meia: float = ALTURA_PAREDE * 0.5
	# perímetro
	_bloco(Vector3(0.0, altura_meia, -25.0), Vector3(90.0, ALTURA_PAREDE, ESPESSURA), TIPO_PAREDE)
	_bloco(Vector3(0.0, altura_meia, 25.0), Vector3(90.0, ALTURA_PAREDE, ESPESSURA), TIPO_PAREDE)
	_bloco(Vector3(-45.0, altura_meia, 0.0), Vector3(ESPESSURA, ALTURA_PAREDE, 50.0), TIPO_PAREDE)
	_bloco(Vector3(45.0, altura_meia, 0.0), Vector3(ESPESSURA, ALTURA_PAREDE, 50.0), TIPO_PAREDE)
	# divisórias com uma passagem no meio (z entre -5 e 5)
	_bloco(Vector3(-15.0, altura_meia, -15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), TIPO_PAREDE)
	_bloco(Vector3(-15.0, altura_meia, 15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), TIPO_PAREDE)
	_bloco(Vector3(15.0, altura_meia, -15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), TIPO_PAREDE)
	_bloco(Vector3(15.0, altura_meia, 15.0), Vector3(ESPESSURA, ALTURA_PAREDE, 20.0), TIPO_PAREDE)
	# blocos grandes nas pontas e caixas espalhadas
	_bloco(Vector3(-35.0, 1.0, 0.0), Vector3(6.0, 2.0, 4.0), TIPO_BLOCO)
	_bloco(Vector3(35.0, 1.0, 0.0), Vector3(6.0, 2.0, 4.0), TIPO_BLOCO)
	_bloco(Vector3(-27.0, 0.6, -10.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(-27.0, 0.6, 10.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(27.0, 0.6, -10.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(27.0, 0.6, 10.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(0.0, 0.6, -4.0), Vector3(2.0, 1.2, 2.0), TIPO_CAIXA)
	_bloco(Vector3(-7.0, 0.6, 16.0), Vector3(3.0, 1.2, 2.0), TIPO_CAIXA)
	_bloco(Vector3(7.0, 0.6, -16.0), Vector3(3.0, 1.2, 2.0), TIPO_CAIXA)
	# coberturas reais, com colisão do tamanho do modelo
	_prop(MODELO_BARREIRA, Vector3(-22.0, 0.0, -18.0), 0.0, TAMANHO_BARREIRA, CENTRO_BARREIRA)
	_prop(MODELO_BARREIRA, Vector3(22.0, 0.0, 18.0), PI * 0.5, TAMANHO_BARREIRA, CENTRO_BARREIRA)
	_prop(MODELO_CAIXA_MILITAR, Vector3(-30.0, 0.0, 18.0), 0.0, TAMANHO_CAIXA_MILITAR, CENTRO_CAIXA_MILITAR)
	_prop(MODELO_CAIXA_MILITAR, Vector3(30.0, 0.0, -2.0), PI * 0.5, TAMANHO_CAIXA_MILITAR, CENTRO_CAIXA_MILITAR)
	# campo de grama sobre a zona (instancing: um campo inteiro numa chamada de desenho)
	var grama := Grama.new()
	grama.area = ZONA_GRAMA.size
	grama.position = Vector3(ZONA_GRAMA.get_center().x, 0.02, ZONA_GRAMA.get_center().y)
	add_child(grama)
	regiao.bake_navigation_mesh(false)


func _bloco(pos: Vector3, tamanho: Vector3, tipo: String) -> StaticBody3D:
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
	malha.material = _material(tipo)
	mi.mesh = malha
	bloco.add_child(mi)
	regiao.add_child(bloco)
	return bloco


## Uma laje fina de piso com a superfície marcada: o passo do jogador lê esse nome para escolher o som.
func _zona(r: Rect2, tipo: String, superficie: String) -> void:
	var centro := r.get_center()
	var laje := _bloco(Vector3(centro.x, 0.01, centro.y), Vector3(r.size.x, 0.02, r.size.y), tipo)
	laje.set_meta("superficie", superficie)


## Um objeto de cena (modelo real) com colisão de caixa do tamanho medido. A colisão fica no mesmo lugar do modelo.
func _prop(caminho: String, pos: Vector3, giro: float, tamanho: Vector3, centro: Vector3) -> void:
	var corpo := StaticBody3D.new()
	corpo.position = pos
	corpo.rotation.y = giro
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	colisor.position = centro
	corpo.add_child(colisor)
	var cena: PackedScene = load(caminho)
	corpo.add_child(cena.instantiate())
	regiao.add_child(corpo)


static var _cache_materiais := {}


## Material PBR de um tipo: difusa, normal e rugosidade do Poly Haven, em mapeamento triplanar (a textura não estica).
static func _material(tipo: String) -> StandardMaterial3D:
	if _cache_materiais.has(tipo):
		return _cache_materiais[tipo]
	var cfg: Dictionary = MATERIAIS[tipo]
	var pasta := "res://assets/texturas/%s/" % cfg["pasta"]
	var arq: Array = cfg["arquivos"]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(pasta + String(arq[0]))
	mat.normal_enabled = true
	mat.normal_texture = load(pasta + String(arq[1]))
	mat.roughness_texture = load(pasta + String(arq[2]))
	mat.roughness_texture_channel = int(arq[3])
	mat.roughness = 1.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * float(cfg["escala"])
	_cache_materiais[tipo] = mat
	return mat

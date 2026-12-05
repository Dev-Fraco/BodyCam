class_name Mapa
extends Node3D
## Cenário completo de treino: um quintal de 120 × 80 m com uma casa de quatro cômodos, um armazém abandonado (salão,
## escritório, colunas, contêineres e estantes), barreiras, caixas e uma cerca. Chão, paredes e objetos têm colisão e
## entram na malha de navegação dos bots. Os nascimentos ficam nas laterais: azul a oeste, laranja a leste.
## Há duas zonas de piso com superfície diferente (grama e cascalho): o passo do jogador muda de som em cada uma.

const ALTURA_PAREDE := 3.0
const ESPESSURA := 0.5
const ESPESSURA_CASA := 0.3
const ESPESSURA_DIVISORIA := 0.2
const ALTURA_ARMAZEM := 6.0
const LIMITE_X := 60.0
const LIMITE_Z := 40.0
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
## Zonas de piso em metros (x, z): a grama é o canto sudoeste do quintal; o cascalho, o leste.
const ZONA_GRAMA := Rect2(-58.0, 18.0, 16.0, 16.0)
const ZONA_CASCALHO := Rect2(40.0, 14.0, 16.0, 12.0)
## Áreas fechadas do cenário (em x e z): a casa, o armazém inteiro e a parte do armazém com teto (oeste). Quem precisa
## saber se um ponto está dentro de uma delas (o som, por exemplo) usa estas constantes.
const CASA := Rect2(-48.0, -34.0, 28.0, 22.0)
const ARMAZEM := Rect2(8.0, -38.0, 38.0, 28.0)
const TETO_ARMAZEM := Rect2(8.0, -38.0, 28.0, 28.0)
## Objetos reais do Poly Haven (CC0). "tamanho" e "centro" vêm da medição do modelo em escala 1:1, no eixo do Godot
## (Y para cima). A colisão de cada objeto fica no mesmo lugar do modelo.
const OBJETOS := {
	"armario": {"cena": "res://assets/modelos/modern_wooden_cabinet/modern_wooden_cabinet_1k.gltf",
		"tamanho": Vector3(2.44, 0.68, 0.52), "centro": Vector3(0.0, 0.34, -0.01)},
	"carrinho": {"cena": "res://assets/modelos/industrial_storage_cart/industrial_storage_cart_1k.gltf",
		"tamanho": Vector3(1.603, 1.377, 1.103), "centro": Vector3(0.0, 0.691, 0.0)},
	"estante": {"cena": "res://assets/modelos/worn_metal_rack/worn_metal_rack_1k.gltf",
		"tamanho": Vector3(0.915, 1.9, 0.6), "centro": Vector3(-0.002, 0.95, 0.0)},
	"contentor": {"cena": "res://assets/modelos/plastic_container/plastic_container_1k.gltf",
		"tamanho": Vector3(0.895, 0.43, 0.626), "centro": Vector3(0.0, 0.215, 0.0)},
	"contentor_pequeno": {"cena": "res://assets/modelos/industrial_pastic_container/industrial_pastic_container_1k.gltf",
		"tamanho": Vector3(0.476, 0.423, 0.631), "centro": Vector3(0.001, 0.212, -0.001)},
	"caixa_madeira": {"cena": "res://assets/modelos/wooden_military_crate/wooden_military_crate_1k.gltf",
		"tamanho": Vector3(1.242, 0.465, 0.52), "centro": Vector3(0.0, 0.232, 0.0)},
	"caixa_militar": {"cena": "res://assets/modelos/old_military_crate/old_military_crate_1k.gltf",
		"tamanho": Vector3(1.82, 0.30, 0.98), "centro": Vector3(0.0, 0.15, -0.18)},
	"barreira": {"cena": "res://assets/modelos/concrete_road_barrier/concrete_road_barrier_1k.gltf",
		"tamanho": Vector3(1.55, 0.84, 0.64), "centro": Vector3(0.0, 0.41, 0.02)},
	"porta_enrolar": {"cena": "res://assets/modelos/rollershutter_door/rollershutter_door_1k.gltf",
		"tamanho": Vector3(3.08, 2.4, 0.3), "centro": Vector3(1.0, 1.2, 0.149)},
	"cerca": {"cena": "res://assets/modelos/modular_chainlink_fence/modular_chainlink_fence_1k.gltf",
		"tamanho": Vector3(8.115, 2.523, 1.16), "centro": Vector3(-1.983, 1.261, -0.5)},
}

var regiao: NavigationRegion3D
var pontos_patrulha: Array[Vector3] = [
	# quintal
	Vector3(-12.0, 0.0, -4.0), Vector3(-2.0, 0.0, -20.0), Vector3(0.0, 0.0, 12.0), Vector3(-14.0, 0.0, 12.0),
	Vector3(-30.0, 0.0, -4.0), Vector3(-40.0, 0.0, 6.0), Vector3(24.0, 0.0, 4.0), Vector3(48.0, 0.0, 2.0),
	Vector3(-36.0, 0.0, 28.0),
	# casa
	Vector3(-44.0, 0.0, -30.0), Vector3(-42.0, 0.0, -17.0), Vector3(-27.0, 0.0, -29.0), Vector3(-27.0, 0.0, -19.0),
	# armazém
	Vector3(18.0, 0.0, -18.0), Vector3(30.0, 0.0, -30.0), Vector3(42.0, 0.0, -32.0), Vector3(20.0, 0.0, -34.0),
]
var nascimento_azul: Array[Vector3] = [
	Vector3(-54.0, 0.0, -8.0), Vector3(-54.0, 0.0, -3.0), Vector3(-54.0, 0.0, 2.0),
	Vector3(-54.0, 0.0, 7.0), Vector3(-54.0, 0.0, 12.0),
]
var nascimento_laranja: Array[Vector3] = [
	Vector3(54.0, 0.0, -8.0), Vector3(54.0, 0.0, -3.0), Vector3(54.0, 0.0, 2.0),
	Vector3(54.0, 0.0, 7.0), Vector3(54.0, 0.0, 12.0),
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
	_bloco(Vector3(0.0, -0.25, 0.0), Vector3(LIMITE_X * 2.0, 0.5, LIMITE_Z * 2.0), TIPO_CHAO)
	_zona(ZONA_GRAMA, TIPO_GRAMA, "grama")
	_zona(ZONA_CASCALHO, TIPO_CASCALHO, "cascalho")
	_perimetro()
	_casa()
	_armazem()
	_quintal()
	# campo de grama sobre a zona (instancing: um campo inteiro numa chamada de desenho)
	var grama := Grama.new()
	grama.area = ZONA_GRAMA.size
	grama.position = Vector3(ZONA_GRAMA.get_center().x, 0.02, ZONA_GRAMA.get_center().y)
	add_child(grama)
	regiao.bake_navigation_mesh(false)


func _perimetro() -> void:
	_parede(Vector2(-LIMITE_X, -LIMITE_Z), Vector2(LIMITE_X, -LIMITE_Z), ALTURA_PAREDE, ESPESSURA, TIPO_BLOCO)
	_parede(Vector2(-LIMITE_X, LIMITE_Z), Vector2(LIMITE_X, LIMITE_Z), ALTURA_PAREDE, ESPESSURA, TIPO_BLOCO)
	_parede(Vector2(-LIMITE_X, -LIMITE_Z), Vector2(-LIMITE_X, LIMITE_Z), ALTURA_PAREDE, ESPESSURA, TIPO_BLOCO)
	_parede(Vector2(LIMITE_X, -LIMITE_Z), Vector2(LIMITE_X, LIMITE_Z), ALTURA_PAREDE, ESPESSURA, TIPO_BLOCO)


## Casa de quatro cômodos: sala e quarto a oeste, cozinha e banheiro a leste. Entrada pela face leste (cozinha).
## Janelas quebradas (vãos altos), portas de 2 m entre os cômodos.
func _casa() -> void:
	var x0 := CASA.position.x
	var x1 := CASA.end.x
	var z0 := CASA.position.y
	var z1 := CASA.end.y
	# fachada de tijolo
	_parede(Vector2(x0, z0), Vector2(x1, z0), ALTURA_PAREDE, ESPESSURA_CASA, TIPO_PAREDE,
		[Vector4(4.0, 7.0, 1.0, 2.0), Vector4(16.0, 19.0, 1.0, 2.0)])
	_parede(Vector2(x0, z1), Vector2(x1, z1), ALTURA_PAREDE, ESPESSURA_CASA, TIPO_PAREDE,
		[Vector4(4.0, 7.0, 1.0, 2.0), Vector4(14.0, 16.0, 0.0, 2.4)])
	_parede(Vector2(x1, z0), Vector2(x1, z1), ALTURA_PAREDE, ESPESSURA_CASA, TIPO_PAREDE,
		[Vector4(6.0, 7.6, 0.0, 2.4)])
	_parede(Vector2(x0, z0), Vector2(x0, z1), ALTURA_PAREDE, ESPESSURA_CASA, TIPO_PAREDE,
		[Vector4(8.0, 11.0, 1.0, 2.0)])
	# divisórias de madeira
	_parede(Vector2(-34.0, z0), Vector2(-34.0, z1), ALTURA_PAREDE, ESPESSURA_DIVISORIA, TIPO_CAIXA,
		[Vector4(5.0, 7.0, 0.0, 2.4), Vector4(15.0, 17.0, 0.0, 2.4)])
	_parede(Vector2(x0, -22.0), Vector2(-34.0, -22.0), ALTURA_PAREDE, ESPESSURA_DIVISORIA, TIPO_CAIXA,
		[Vector4(6.0, 8.0, 0.0, 2.4)])
	_parede(Vector2(-34.0, -22.0), Vector2(x1, -22.0), ALTURA_PAREDE, ESPESSURA_DIVISORIA, TIPO_CAIXA,
		[Vector4(8.0, 10.0, 0.0, 2.4)])
	# piso de tábua e teto de concreto
	_bloco(Vector3((x0 + x1) * 0.5, 0.01, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.02, z1 - z0), TIPO_CAIXA)
	_bloco(Vector3((x0 + x1) * 0.5, ALTURA_PAREDE + 0.1, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.4, 0.2, z1 - z0 + 0.4), TIPO_BLOCO)
	# móveis
	_objeto("armario", Vector3(-27.0, 0.0, -33.55), 0.0)
	_objeto("carrinho", Vector3(-41.0, 0.0, -28.0), 0.0)
	_objeto("estante", Vector3(-47.45, 0.0, -18.0), PI * 0.5)
	_objeto("contentor", Vector3(-44.0, 0.0, -14.0), 0.0)
	_objeto("caixa_madeira", Vector3(-27.0, 0.0, -17.0), 0.0)


## Armazém abandonado: um salão de 38 × 28 m com teto parcial (o resto está aberto), entrada larga a oeste, portas de
## enrolar fechadas ao sul e um escritório a nordeste. Colunas, contêineres, estantes e caixas no piso.
func _armazem() -> void:
	var x0 := ARMAZEM.position.x
	var x1 := ARMAZEM.end.x
	var z0 := ARMAZEM.position.y
	var z1 := ARMAZEM.end.y
	_parede(Vector2(x0, z0), Vector2(x1, z0), ALTURA_ARMAZEM, ESPESSURA, TIPO_BLOCO,
		[Vector4(12.0, 14.0, 2.5, 4.0), Vector4(24.0, 26.0, 2.5, 4.0), Vector4(34.0, 36.0, 2.5, 4.0)])
	_parede(Vector2(x1, z0), Vector2(x1, z1), ALTURA_ARMAZEM, ESPESSURA, TIPO_BLOCO)
	# parede sul com dois vãos de 3 m para as portas de enrolar
	_parede(Vector2(x0, z1), Vector2(x1, z1), ALTURA_ARMAZEM, ESPESSURA, TIPO_BLOCO,
		[Vector4(6.46, 9.54, 0.0, 2.4), Vector4(15.46, 18.54, 0.0, 2.4)])
	_parede(Vector2(x0, z0), Vector2(x0, z1), ALTURA_ARMAZEM, ESPESSURA, TIPO_BLOCO,
		[Vector4(11.0, 19.0, 0.0, ALTURA_ARMAZEM)])
	# teto parcial: sobre a metade oeste; a leste está aberta
	_bloco(Vector3(22.0, ALTURA_ARMAZEM + 0.15, -24.0), Vector3(28.0, 0.3, 28.0), TIPO_BLOCO)
	# escritório a nordeste, com porta
	_parede(Vector2(36.0, z0), Vector2(36.0, -28.0), ALTURA_ARMAZEM, ESPESSURA_DIVISORIA, TIPO_CAIXA,
		[Vector4(4.5, 6.5, 0.0, 2.4)])
	_parede(Vector2(36.0, -28.0), Vector2(x1, -28.0), ALTURA_ARMAZEM, ESPESSURA_DIVISORIA, TIPO_CAIXA)
	# colunas de concreto
	for p in [Vector3(16.0, 3.0, -16.0), Vector3(16.0, 3.0, -30.0), Vector3(28.0, 3.0, -16.0), Vector3(28.0, 3.0, -30.0)]:
		_bloco(p, Vector3(0.6, ALTURA_ARMAZEM, 0.6), TIPO_BLOCO)
	# portas de enrolar fechadas, encaixadas nos vãos da parede sul (x 14,5–17,5 e 23,5–26,5)
	_objeto("porta_enrolar", Vector3(15.0, 0.0, z1 - 0.25), 0.0)
	_objeto("porta_enrolar", Vector3(24.0, 0.0, z1 - 0.25), 0.0)
	# carga e estantes
	_objeto("contentor", Vector3(13.5, 0.0, -34.0), 0.0)
	_objeto("contentor_pequeno", Vector3(13.5, 0.0, -32.5), 0.0)
	_objeto("carrinho", Vector3(20.0, 0.0, -21.0), 0.0)
	_objeto("carrinho", Vector3(30.0, 0.0, -12.2), PI * 0.5)
	_objeto("estante", Vector3(22.0, 0.0, -27.0), 0.0)
	_objeto("estante", Vector3(34.0, 0.0, -22.0), PI * 0.5)
	_objeto("caixa_madeira", Vector3(38.0, 0.0, -16.0), 0.0)
	_objeto("caixa_madeira", Vector3(40.0, 0.0, -22.0), 0.0)
	_objeto("caixa_madeira", Vector3(42.0, 0.0, -14.0), 0.0)
	_objeto("caixa_militar", Vector3(26.0, 0.0, -34.0), 0.0)
	_objeto("caixa_militar", Vector3(44.0, 0.0, -20.0), PI * 0.5)
	_objeto("armario", Vector3(42.0, 0.0, -36.0), PI * 0.5)


## Quintal: barreiras e caixas para cobrir o caminho entre a casa e o armazém, contêineres ao sul do galpão e uma cerca.
func _quintal() -> void:
	_objeto("barreira", Vector3(-8.0, 0.0, -2.0), 0.0)
	_objeto("barreira", Vector3(2.0, 0.0, 8.0), PI * 0.5)
	_objeto("barreira", Vector3(-30.0, 0.0, 10.0), 0.0)
	_objeto("caixa_militar", Vector3(-14.0, 0.0, 14.0), 0.0)
	_objeto("caixa_militar", Vector3(-4.0, 0.0, 20.0), PI * 0.5)
	_objeto("contentor", Vector3(14.0, 0.0, -6.0), 0.0)
	_objeto("contentor", Vector3(15.0, 0.0, -6.0), 0.0)
	_objeto("contentor_pequeno", Vector3(30.0, 0.0, -6.0), 0.0)
	_objeto("caixa_madeira", Vector3(-22.0, 0.0, 30.0), 0.0)
	_objeto("cerca", Vector3(6.0, 0.0, 33.0), 0.0)


func _objeto(nome: String, pos: Vector3, giro: float) -> void:
	var cfg: Dictionary = OBJETOS[nome]
	_prop(String(cfg["cena"]), pos, giro, cfg["tamanho"], cfg["centro"])


## Parede de a até b (em x, z), de altura fixa, com vãos. Cada vão é Vector4(início, fim, peitoril, topo), em metros
## ao longo da parede. Peitoril 0 é porta (vão até o chão). Se o topo for menor que a altura, sobra uma verga em cima.
func _parede(a: Vector2, b: Vector2, altura: float, espessura: float, tipo: String, vaos: Array = []) -> void:
	var d := b - a
	var comprimento := d.length()
	var direcao := d / comprimento
	var giro := atan2(-direcao.y, direcao.x)
	var ordenados := vaos.duplicate()
	ordenados.sort_custom(func(p, q): return p.x < q.x)
	var t := 0.0
	for v in ordenados:
		_trecho(a, direcao, giro, t, v.x, 0.0, altura, espessura, tipo)
		if v.z > 0.0:
			_trecho(a, direcao, giro, v.x, v.y, 0.0, v.z, espessura, tipo)
		if v.w < altura:
			_trecho(a, direcao, giro, v.x, v.y, v.w, altura, espessura, tipo)
		t = v.y
	_trecho(a, direcao, giro, t, comprimento, 0.0, altura, espessura, tipo)


func _trecho(a: Vector2, direcao: Vector2, giro: float, t0: float, t1: float, y0: float, y1: float, espessura: float, tipo: String) -> void:
	if t1 - t0 <= 0.001 or y1 - y0 <= 0.001:
		return
	var meio := a + direcao * ((t0 + t1) * 0.5)
	_caixa(Vector3(meio.x, (y0 + y1) * 0.5, meio.y), Vector3(t1 - t0, y1 - y0, espessura), giro, tipo)


## Uma caixa de colisão com a malha do material do tipo, no lugar e com o giro dados.
func _caixa(pos: Vector3, tamanho: Vector3, giro: float, tipo: String) -> StaticBody3D:
	var bloco := StaticBody3D.new()
	bloco.position = pos
	bloco.rotation.y = giro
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


func _bloco(pos: Vector3, tamanho: Vector3, tipo: String) -> StaticBody3D:
	return _caixa(pos, tamanho, 0.0, tipo)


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

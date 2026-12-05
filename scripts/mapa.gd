class_name Mapa
extends Node3D
## Mapa de treino: um campo reduzido em 30% (de 90 × 50 m para 63 × 35 m), com terreno ondulado, um galpão de 18 × 12 m no
## centro (Galpao: fachada de tijolo CC0, janelas que quebram, paletes e caixas dentro), arbustos, paredes, caixas e coberturas.
## Terreno, galpão, paredes e caixas têm colisão e entram na malha de navegação dos bots. Os nascimentos ficam nas pontas:
## azul a oeste, laranja a leste. Há duas zonas de piso com superfície diferente (grama e cascalho): o passo do jogador
## muda de som em cada uma.

const ESCALA_MAPA := 0.7
## Medidas do campo antes da redução (90 × 50 m). Só as distâncias do layout encolhem; a altura das paredes, as caixas e os
## modelos mantêm o tamanho real.
const ARENA_X_ORIGINAL := 90.0
const ARENA_Z_ORIGINAL := 50.0
const LIMITE_X := ARENA_X_ORIGINAL * 0.5 * ESCALA_MAPA
const LIMITE_Z := ARENA_Z_ORIGINAL * 0.5 * ESCALA_MAPA
const ALTURA_PAREDE := 3.0
const ESPESSURA := 0.5
## Relevo: ondulações suaves por ruído, sem subir nas zonas de piso, no galpão, nas pontas e na borda da arena.
const ALTURA_RELEVO := 1.4
const FREQUENCIA_RELEVO := 0.035
const SEMENTE_RELEVO := 1407
const ALCANCE_TRANSICAO := 4.0
## Tipos de material: cada um vira um StandardMaterial3D com texturas PBR reais (CC0, Poly Haven) em mapeamento triplanar.
## "arquivos" é [difusa, normal, rugosidade, canal da rugosidade (0 = vermelho, 1 = verde do pacote ARM)].
const TIPO_PAREDE := "parede"
const TIPO_CAIXA := "caixa"
const TIPO_BLOCO := "bloco"
const TIPO_GRAMA := "grama"
const TIPO_CASCALHO := "cascalho"
const MATERIAIS := {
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
		"piso_galpao": {"pasta": "piso_galpao", "escala": 0.35,
			"arquivos": ["concrete_floor_worn_001_diff_1k.jpg", "concrete_floor_worn_001_nor_1k.jpg", "concrete_floor_worn_001_rough_1k.jpg", 0]},
		"telhado_galpao": {"pasta": "telhado_galpao", "escala": 0.8,
			"arquivos": ["corrugated_iron_diff_1k.jpg", "corrugated_iron_nor_1k.jpg", "corrugated_iron_rough_1k.jpg", 0]},
		"madeira_palete": {"pasta": "madeira_palete", "escala": 0.8,
			"arquivos": ["wood_planks_grey_diff_1k.jpg", "wood_planks_grey_nor_1k.jpg", "wood_planks_grey_rough_1k.jpg", 0]},
}
## Zonas de piso em metros (x, z), já reduzidas: a grama é o canto sudoeste; o cascalho, o nordeste.
const ZONA_GRAMA := Rect2(-32.0 * ESCALA_MAPA, 8.0 * ESCALA_MAPA, 14.0 * ESCALA_MAPA, 14.0 * ESCALA_MAPA)
const ZONA_CASCALHO := Rect2(18.0 * ESCALA_MAPA, -23.0 * ESCALA_MAPA, 14.0 * ESCALA_MAPA, 10.0 * ESCALA_MAPA)
## O galpão fica no centro do mapa, com a origem no centro (ver Galpao): 18 × 12 m. GALPAO é a área dele, em x e z: quem
## precisa saber se um ponto está dentro (o som) usa esta área.
const GALPAO := Rect2(-9.0, -6.0, 18.0, 12.0)
## Área plana sob o galpão, com uma folga de 2 m (a mesma da casa antiga): o terreno não sobe por baixo das paredes nem perto delas.
const ZONA_GALPAO_PLANA := Rect2(-11.0, -8.0, 22.0, 16.0)
## Coberturas reais (Poly Haven, CC0). O tamanho e o centro da colisão vêm da medição do modelo em escala 1:1.
const MODELO_BARREIRA := "res://assets/modelos/concrete_road_barrier/concrete_road_barrier_1k.gltf"
const TAMANHO_BARREIRA := Vector3(1.55, 0.84, 0.64)
const CENTRO_BARREIRA := Vector3(0.0, 0.41, 0.02)
const MODELO_CAIXA_MILITAR := "res://assets/modelos/old_military_crate/old_military_crate_1k.gltf"
const TAMANHO_CAIXA_MILITAR := Vector3(1.82, 0.30, 0.98)
const CENTRO_CAIXA_MILITAR := Vector3(0.0, 0.15, -0.18)

var regiao: NavigationRegion3D
var _ruido: FastNoiseLite
## Zonas que ficam planas: a terra não sobe nelas (a laje de grama, a de cascalho, o galpão e as pontas de nascimento).
var _zonas_planas: Array[Rect2] = [
	ZONA_GRAMA, ZONA_CASCALHO, ZONA_GALPAO_PLANA,
	Rect2(-LIMITE_X, -LIMITE_Z, 5.0, ARENA_Z_ORIGINAL * ESCALA_MAPA),
	Rect2(LIMITE_X - 5.0, -LIMITE_Z, 5.0, ARENA_Z_ORIGINAL * ESCALA_MAPA),
]
var pontos_patrulha: Array[Vector3] = [
	Vector3(-17.5, 0.0, -14.0), Vector3(-3.5, 0.0, -14.0), Vector3(3.5, 0.0, -14.0), Vector3(17.5, 0.0, -14.0),
	Vector3(-17.5, 0.0, 14.0), Vector3(-3.5, 0.0, 14.0), Vector3(3.5, 0.0, 14.0), Vector3(17.5, 0.0, 14.0),
	Vector3(-14.0, 0.0, 0.0), Vector3(14.0, 0.0, 0.0), Vector3(-9.0, 0.0, -7.0), Vector3(9.0, 0.0, 7.0),
	# dentro do galpão: perto da entrada, entre os racks, os barris e os paletes
	Vector3(-4.5, 0.0, -4.6), Vector3(-6.0, 0.0, -1.6), Vector3(-2.6, 0.0, -3.6), Vector3(2.0, 0.0, 2.6), Vector3(6.6, 0.0, 0.8),
]
var nascimento_azul: Array[Vector3] = [
	Vector3(-28.0, 0.0, -14.0), Vector3(-28.0, 0.0, -9.8), Vector3(-28.0, 0.0, -5.6),
	Vector3(-28.0, 0.0, -1.4), Vector3(-28.0, 0.0, 2.8),
]
var nascimento_laranja: Array[Vector3] = [
	Vector3(28.0, 0.0, -14.0), Vector3(28.0, 0.0, -9.8), Vector3(28.0, 0.0, -5.6),
	Vector3(28.0, 0.0, -1.4), Vector3(28.0, 0.0, 2.8),
]


func construir() -> void:
	regiao = NavigationRegion3D.new()
	# a malha sai das colisões (não das malhas visuais): é mais barato e é o que se usa para bake em tempo de execução
	var malha_nav := NavigationMesh.new()
	malha_nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malha_nav.geometry_collision_mask = Balistica.CAMADA_MUNDO
	# as portas do kit têm vão de 0,9 m e a folha aberta fica no batente: com raio de 0,5 m o navmesh fecharia todas elas.
	# Raio e célula de 0,2 m deixam uns 0,4 m livres ao lado da folha
	malha_nav.agent_radius = 0.2
	# altura de 1,8 m (uma pessoa). O lintel das portas fica a 2,1 m: com a grade vertical padrão (0,25 m) o piso e o lintel
	# arredondam para cima e a folga cai abaixo de 1,8 m, o que fecharia a passagem. Grade de 0,1 m deixa 2 m de folga
	malha_nav.agent_height = 1.8
	malha_nav.cell_height = 0.1
	malha_nav.cell_size = 0.2
	regiao.navigation_mesh = malha_nav
	add_child(regiao)
	# o mapa de navegação tem a mesma célula da malha (senão o motor avisa e a grade desalinha as bordas)
	NavigationServer3D.map_set_cell_size(regiao.get_navigation_map(), malha_nav.cell_size)
	NavigationServer3D.map_set_cell_height(regiao.get_navigation_map(), malha_nav.cell_height)
	_ruido = FastNoiseLite.new()
	_ruido.seed = SEMENTE_RELEVO
	_ruido.frequency = FREQUENCIA_RELEVO
	_ruido.fractal_octaves = 3
	_terreno()
	_zona(ZONA_GRAMA, TIPO_GRAMA, "grama")
	_zona(ZONA_CASCALHO, TIPO_CASCALHO, "cascalho")
	_perimetro()
	_divisorias()
	_galpao()
	_quintal()
	# arbustos espalhados pelo campo
	var arbustos := Vegetacao.new()
	add_child(arbustos)
	arbustos.construir(self)
	regiao.bake_navigation_mesh(false)


## Altura do terreno no ponto (x, z): ruído suave, zero nas zonas planas e perto da borda da arena.
func altura_do_terreno(x: float, z: float) -> float:
	var fator := 1.0
	for r in _zonas_planas:
		var d := _distancia_ao_retangulo(Vector2(x, z), r)
		fator = minf(fator, clampf(d / ALCANCE_TRANSICAO, 0.0, 1.0))
	var borda := minf(LIMITE_X - absf(x), LIMITE_Z - absf(z))
	fator = minf(fator, clampf(borda / ALCANCE_TRANSICAO, 0.0, 1.0))
	return _ruido.get_noise_2d(x, z) * ALTURA_RELEVO * fator


## Normal do terreno no ponto (x, z), pela inclinação do relevo (diferença central em 1 m).
func _normal_do_terreno(x: float, z: float) -> Vector3:
	var hx := altura_do_terreno(x + 0.5, z) - altura_do_terreno(x - 0.5, z)
	var hz := altura_do_terreno(x, z + 0.5) - altura_do_terreno(x, z - 0.5)
	return Vector3(-hx, 1.0, -hz).normalized()


func _distancia_ao_retangulo(p: Vector2, r: Rect2) -> float:
	var dx := maxf(r.position.x - p.x, p.x - r.end.x)
	var dz := maxf(r.position.y - p.y, p.y - r.end.y)
	return Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()


## O terreno é uma malha de 1 m com colisão de triângulos: os bots e o jogador andam sobre ele e a navegação o lê.
func _terreno() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_material(TIPO_GRAMA))
	var nx := int(LIMITE_X * 2.0)
	var nz := int(LIMITE_Z * 2.0)
	for i in nx:
		for j in nz:
			var x0 := -LIMITE_X + float(i)
			var x1 := x0 + 1.0
			var z0 := -LIMITE_Z + float(j)
			var z1 := z0 + 1.0
			var a := Vector3(x0, altura_do_terreno(x0, z0), z0)
			var b := Vector3(x1, altura_do_terreno(x1, z0), z0)
			var c := Vector3(x1, altura_do_terreno(x1, z1), z1)
			var d := Vector3(x0, altura_do_terreno(x0, z1), z1)
			# ordem horária vista de cima: é a face da frente em Godot (o raio de cima e a navegação a enxergam)
			for v in [a, b, d, b, c, d]:
				st.set_normal(_normal_do_terreno(v.x, v.z))
				st.add_vertex(v)
	var malha := st.commit()
	var corpo := StaticBody3D.new()
	var colisor := CollisionShape3D.new()
	var forma := malha.create_trimesh_shape()
	forma.backface_collision = true
	colisor.shape = forma
	corpo.add_child(colisor)
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	corpo.add_child(mi)
	regiao.add_child(corpo)


func _perimetro() -> void:
	var altura_meia: float = ALTURA_PAREDE * 0.5
	_bloco(Vector3(0.0, altura_meia, -LIMITE_Z), Vector3(LIMITE_X * 2.0, ALTURA_PAREDE, ESPESSURA), TIPO_PAREDE)
	_bloco(Vector3(0.0, altura_meia, LIMITE_Z), Vector3(LIMITE_X * 2.0, ALTURA_PAREDE, ESPESSURA), TIPO_PAREDE)
	_bloco(Vector3(-LIMITE_X, altura_meia, 0.0), Vector3(ESPESSURA, ALTURA_PAREDE, LIMITE_Z * 2.0), TIPO_PAREDE)
	_bloco(Vector3(LIMITE_X, altura_meia, 0.0), Vector3(ESPESSURA, ALTURA_PAREDE, LIMITE_Z * 2.0), TIPO_PAREDE)


## Divisórias com uma passagem no meio (z entre -3,5 e 3,5 m), nas posições 15 m × 0,7 (x = ±10,5).
func _divisorias() -> void:
	var altura_meia: float = ALTURA_PAREDE * 0.5
	var x := 15.0 * ESCALA_MAPA
	var zc := 15.0 * ESCALA_MAPA
	var comprimento := 20.0 * ESCALA_MAPA
	_bloco(Vector3(-x, altura_meia, -zc), Vector3(ESPESSURA, ALTURA_PAREDE, comprimento), TIPO_PAREDE)
	_bloco(Vector3(-x, altura_meia, zc), Vector3(ESPESSURA, ALTURA_PAREDE, comprimento), TIPO_PAREDE)
	_bloco(Vector3(x, altura_meia, -zc), Vector3(ESPESSURA, ALTURA_PAREDE, comprimento), TIPO_PAREDE)
	_bloco(Vector3(x, altura_meia, zc), Vector3(ESPESSURA, ALTURA_PAREDE, comprimento), TIPO_PAREDE)


## O galpão (Galpao): paredes, janelas, portão e objetos entram na malha de navegação, como as outras colisões.
func _galpao() -> void:
	var galpao := Galpao.new()
	galpao.name = "Galpao"
	regiao.add_child(galpao)
	galpao.construir()


func _malhas(no: Node) -> Array[MeshInstance3D]:
	var achadas: Array[MeshInstance3D] = []
	if no is MeshInstance3D:
		achadas.append(no)
	for filho in no.get_children():
		achadas.append_array(_malhas(filho))
	return achadas


## Quintal: blocos grandes nas pontas, caixas e coberturas espalhadas, fora do galpão.
func _quintal() -> void:
	var s := ESCALA_MAPA
	# blocos de concreto nas pontas, com 1,5 m de folga até os nascimentos (x = ±28)
	_bloco(Vector3(-23.5, 1.0, 0.0), Vector3(6.0, 2.0, 4.0), TIPO_BLOCO)
	_bloco(Vector3(23.5, 1.0, 0.0), Vector3(6.0, 2.0, 4.0), TIPO_BLOCO)
	_bloco(Vector3(-18.9, 0.6, -7.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(-18.9, 0.6, 7.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(18.9, 0.6, -7.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(18.9, 0.6, 7.0), Vector3(2.5, 1.2, 1.5), TIPO_CAIXA)
	_bloco(Vector3(-10.0, 0.6, 12.0), Vector3(3.0, 1.2, 2.0), TIPO_CAIXA)
	_bloco(Vector3(10.0, 0.6, -12.0), Vector3(3.0, 1.2, 2.0), TIPO_CAIXA)
	# coberturas reais, com colisão do tamanho do modelo
	_prop(MODELO_BARREIRA, Vector3(-22.0 * s, 0.0, -18.0 * s), 0.0, TAMANHO_BARREIRA, CENTRO_BARREIRA)
	_prop(MODELO_BARREIRA, Vector3(22.0 * s, 0.0, 18.0 * s), PI * 0.5, TAMANHO_BARREIRA, CENTRO_BARREIRA)
	_prop(MODELO_CAIXA_MILITAR, Vector3(-26.0, 0.0, 12.6), 0.0, TAMANHO_CAIXA_MILITAR, CENTRO_CAIXA_MILITAR)
	_prop(MODELO_CAIXA_MILITAR, Vector3(14.0, 0.0, 4.5), PI * 0.5, TAMANHO_CAIXA_MILITAR, CENTRO_CAIXA_MILITAR)


func _bloco(pos: Vector3, tamanho: Vector3, tipo: String) -> StaticBody3D:
	return _caixa(pos, tamanho, 0.0, tipo)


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

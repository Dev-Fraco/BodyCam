class_name Mapa
extends Node3D
## Mapa de treino: uma garagem subterrânea (47 × 54 m, teto a cerca de 6,6 m), modelo preparado por tools/montar_garagem.py.
## Os jogadores nascem dentro dela: o azul na ala oeste e o laranja na leste, os dois ao norte. O que encosta no chão (piso,
## paredes, colunas, pilha de pneus, escada e caixas) tem colisão e entra na malha de navegação dos bots. O teto tem
## colisão à parte, fora da malha: é o que o eco mede para saber que o lugar é um galpão (ver Eco). Cada faixa de luz do
## teto acende um foco voltado para o piso, com feixe visível e fumaça (ver Iluminacao). O piso é concreto molhado.

const MODELO := "res://assets/modelos/garagem/garagem.glb"
## Altura dos nascimentos e dos pontos de patrulha. O piso da garagem tem a face de cima em y = 0,027.
const ALTURA_PISO := 0.03

var regiao: NavigationRegion3D
var modelo: Node3D
## Uma base de feixe por lâmpada (a face de baixo do tubo): a fumaça usa essas posições para clarear onde cruza um feixe.
var _bases_das_luzes := PackedVector3Array()
## Cinco nascimentos por time, na ala de cada lado, ao norte (a faixa de luz de teto cobre essa parte).
var nascimento_azul: Array[Vector3] = [
	Vector3(-18.0, ALTURA_PISO, -21.0), Vector3(-18.0, ALTURA_PISO, -19.0), Vector3(-18.0, ALTURA_PISO, -17.0),
	Vector3(-18.0, ALTURA_PISO, -15.0), Vector3(-18.0, ALTURA_PISO, -13.0),
]
var nascimento_laranja: Array[Vector3] = [
	Vector3(18.0, ALTURA_PISO, -21.0), Vector3(18.0, ALTURA_PISO, -19.0), Vector3(18.0, ALTURA_PISO, -17.0),
	Vector3(18.0, ALTURA_PISO, -15.0), Vector3(18.0, ALTURA_PISO, -13.0),
]
## Pontos de patrulha dos bots: o centro, as duas alas e o sul. A luz de teto só chega até z = -8; o sul fica no escuro.
var pontos_patrulha: Array[Vector3] = [
	Vector3(0.0, ALTURA_PISO, -20.0), Vector3(0.0, ALTURA_PISO, -12.0), Vector3(-6.0, ALTURA_PISO, -8.0),
	Vector3(6.0, ALTURA_PISO, -8.0), Vector3(-16.0, ALTURA_PISO, -4.0), Vector3(16.0, ALTURA_PISO, -4.0),
	Vector3(0.0, ALTURA_PISO, 4.0), Vector3(-16.0, ALTURA_PISO, 16.0), Vector3(16.0, ALTURA_PISO, 16.0),
	Vector3(0.0, ALTURA_PISO, 18.0), Vector3(-16.0, ALTURA_PISO, -18.0), Vector3(16.0, ALTURA_PISO, -18.0),
]


## Monta a garagem: o modelo visual, a colisão das peças que a pedem, as luzes, o piso molhado, a fumaça e a malha de
## navegação.
func construir() -> void:
	regiao = NavigationRegion3D.new()
	# a malha sai das colisões (não das malhas visuais): é mais barato e é o que se usa para bake em tempo de execução
	var malha_nav := NavigationMesh.new()
	malha_nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malha_nav.geometry_collision_mask = Balistica.CAMADA_MUNDO
	# agente de 0,2 m de raio, 1,8 m de altura (uma pessoa) e degrau de até 0,2 m; célula de 0,2 m na horizontal e 0,1 m na
	# vertical. O degrau é múltiplo da célula vertical (senão o motor arredonda e avisa).
	malha_nav.agent_radius = 0.2
	malha_nav.agent_height = 1.8
	malha_nav.agent_max_climb = 0.2
	malha_nav.cell_height = 0.1
	malha_nav.cell_size = 0.2
	regiao.navigation_mesh = malha_nav
	add_child(regiao)
	# o mapa de navegação tem a mesma célula da malha (senão o motor avisa e a grade desalinha as bordas)
	NavigationServer3D.map_set_cell_size(regiao.get_navigation_map(), malha_nav.cell_size)
	NavigationServer3D.map_set_cell_height(regiao.get_navigation_map(), malha_nav.cell_height)
	modelo = (load(MODELO) as PackedScene).instantiate()
	add_child(modelo)
	for mi in _malhas(modelo):
		var nome := String(mi.name)
		_pintar_piso(mi)
		if nome.begins_with("colisao_"):
			_colisor(mi, regiao)
		elif nome.begins_with("teto_"):
			_colisor(mi, self)
		elif nome.begins_with("luz_"):
			_luz(mi)
	# a fumaça fica entre o piso e as lâmpadas; o shader a clareia onde ela cruza um feixe
	add_child(Iluminacao.criar_fumaca(_bases_das_luzes))
	regiao.bake_navigation_mesh(false)


## O piso (o material wet_road do arquivo) vira concreto molhado. A cor e a rugosidade secas são as do material do GLB.
func _pintar_piso(mi: MeshInstance3D) -> void:
	var malha := mi.mesh
	for s in malha.get_surface_count():
		var original := malha.surface_get_material(s) as StandardMaterial3D
		if original and original.resource_name.to_lower().begins_with("wet_road"):
			mi.set_surface_override_material(s, Iluminacao.material_chao(original.albedo_color, original.roughness))


## Colisão com a forma exata da malha (triângulos), no lugar dela. Quem está sob a região entra na malha de navegação;
## o teto fica fora dela.
func _colisor(mi: MeshInstance3D, pai: Node3D) -> void:
	var forma: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
	forma.backface_collision = true
	var colisor := CollisionShape3D.new()
	colisor.shape = forma
	var corpo := StaticBody3D.new()
	corpo.add_child(colisor)
	pai.add_child(corpo)
	corpo.global_transform = mi.global_transform


## Uma lâmpada do teto: um foco voltado para o piso, sem sombra, e o feixe visível. A luz sai da face de baixo do tubo.
func _luz(mi: MeshInstance3D) -> void:
	var caixa := mi.get_aabb()
	var base := mi.global_transform * caixa.get_center() - Vector3.UP * caixa.size.y * 0.5
	var foco := Iluminacao.criar_spot()
	add_child(foco)
	foco.global_position = base
	var feixe := Iluminacao.criar_feixe(base.y - Iluminacao.ALTURA_PISO)
	add_child(feixe)
	feixe.global_position = base
	_bases_das_luzes.append(base)


func _malhas(no: Node) -> Array[MeshInstance3D]:
	var achadas: Array[MeshInstance3D] = []
	if no is MeshInstance3D:
		achadas.append(no)
	for filho in no.get_children():
		achadas.append_array(_malhas(filho))
	return achadas

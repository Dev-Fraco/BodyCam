class_name Mapa
extends Node3D
## Mapa de treino: uma garagem subterrânea (47 × 54 m, teto a cerca de 6,6 m), modelo preparado por tools/montar_garagem.py.
## Os jogadores nascem dentro dela: o azul na ala oeste e o laranja na leste, os dois ao norte. O que encosta no chão (piso,
## paredes, colunas, pilha de pneus, escada e caixas) tem colisão e entra na malha de navegação dos bots. O teto tem
## colisão à parte, fora da malha: é o que o eco mede para saber que o lugar é um galpão (ver Eco). Cada faixa de luz do
## teto acende um foco voltado para o piso, com feixe visível (ver Iluminacao). O piso é o concreto do modelo
## (wet_road do GLB) com um verniz, que reflete o teto pelas sondas de reflexo (ver _sondas_de_reflexo()).

const MODELO := "res://assets/modelos/garagem/garagem.glb"
## Altura dos nascimentos e dos pontos de patrulha. O piso da garagem tem a face de cima em y = 0,027.
const ALTURA_PISO := 0.03
## As faixas de luz do teto: o modelo tem 20 na metade norte, em 5 fileiras de 3,86 m (a mais perto do centro fica em
## z ≈ -8,3). Cada uma dessas fileiras ganha FILEIRAS_NO_SUL cópias para o sul, no mesmo passo, até z ≈ 22,6.
const PASSO_FILEIRAS := 3.86
const FILEIRAS_NO_SUL := 8
## Camada 2 (bit 1) das malhas do mapa: as sondas de reflexo só veem as malhas com este bit, não os personagens.
const CAMADA_DO_MAPA := 2

var regiao: NavigationRegion3D
var modelo: Node3D
## Cinco nascimentos por time, na ala de cada lado, ao norte (a faixa de luz de teto cobre essa parte).
var nascimento_azul: Array[Vector3] = [
	Vector3(-18.0, ALTURA_PISO, -21.0), Vector3(-18.0, ALTURA_PISO, -19.0), Vector3(-18.0, ALTURA_PISO, -17.0),
	Vector3(-18.0, ALTURA_PISO, -15.0), Vector3(-18.0, ALTURA_PISO, -13.0),
]
var nascimento_laranja: Array[Vector3] = [
	Vector3(18.0, ALTURA_PISO, -21.0), Vector3(18.0, ALTURA_PISO, -19.0), Vector3(18.0, ALTURA_PISO, -17.0),
	Vector3(18.0, ALTURA_PISO, -15.0), Vector3(18.0, ALTURA_PISO, -13.0),
]
## Pontos de patrulha dos bots: o centro, as duas alas e o sul. O sul também tem luz de teto.
var pontos_patrulha: Array[Vector3] = [
	Vector3(0.0, ALTURA_PISO, -20.0), Vector3(0.0, ALTURA_PISO, -12.0), Vector3(-6.0, ALTURA_PISO, -8.0),
	Vector3(6.0, ALTURA_PISO, -8.0), Vector3(-16.0, ALTURA_PISO, -4.0), Vector3(16.0, ALTURA_PISO, -4.0),
	Vector3(0.0, ALTURA_PISO, 4.0), Vector3(-16.0, ALTURA_PISO, 16.0), Vector3(16.0, ALTURA_PISO, 16.0),
	Vector3(0.0, ALTURA_PISO, 18.0), Vector3(-16.0, ALTURA_PISO, -18.0), Vector3(16.0, ALTURA_PISO, -18.0),
]


## Monta a garagem: o modelo visual, a colisão das peças que a pedem, as luzes (com as cópias no sul) e a malha de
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
	var faixas: Array[MeshInstance3D] = []
	for mi in _malhas(modelo):
		var nome := String(mi.name)
		_pintar_piso(mi)
		if nome.begins_with("colisao_"):
			_colisor(mi, regiao)
		elif nome.begins_with("teto_"):
			_colisor(mi, self)
		elif nome.begins_with("luz_"):
			_luz(mi)
			faixas.append(mi)
	_copiar_faixas_para_o_sul(faixas)
	# as sondas de reflexo só veem as malhas do mapa: elas ganham a camada CAMADA_DO_MAPA (os personagens ficam de fora)
	for mi in _malhas(self):
		mi.layers |= CAMADA_DO_MAPA
	_sondas_de_reflexo()
	regiao.bake_navigation_mesh(false)


## O centro da malha no mundo. As faixas do GLB guardam a geometria nas coordenadas do modelo, com o nó na origem: por isso
## o centro vem da malha, e não da posição do nó.
func _centro_no_mundo(mi: MeshInstance3D) -> Vector3:
	return mi.global_transform * mi.get_aabb().get_center()


## As faixas de luz do norte (a fileira mais perto do centro, de maior z) ganham uma cópia a cada passo, para o sul, com a
## mesma luz: o galpão fica com a mesma grade do norte até a parede do sul.
func _copiar_faixas_para_o_sul(faixas: Array[MeshInstance3D]) -> void:
	var z_mais_perto := -INF
	for mi in faixas:
		z_mais_perto = maxf(z_mais_perto, _centro_no_mundo(mi).z)
	for mi in faixas:
		if absf(_centro_no_mundo(mi).z - z_mais_perto) > 0.05:
			continue
		for k in range(1, FILEIRAS_NO_SUL + 1):
			var copia := mi.duplicate() as MeshInstance3D
			copia.name = "faixa_sul_%s_%d" % [mi.name, k]
			add_child(copia)
			copia.global_transform = mi.global_transform
			copia.global_position += Vector3(0.0, 0.0, PASSO_FILEIRAS * k)
			_luz(copia)


## O piso (o material wet_road do GLB) ganha o verniz do shader piso_garagem. A cor vem do próprio material do GLB.
func _pintar_piso(mi: MeshInstance3D) -> void:
	var malha := mi.mesh
	for s in malha.get_surface_count():
		var original := malha.surface_get_material(s) as StandardMaterial3D
		if original and original.resource_name.to_lower().begins_with("wet_road"):
			mi.set_surface_override_material(s, Iluminacao.material_piso(original.albedo_color))


## As sondas de reflexo do piso: duas, uma em cada metade da garagem. Cada uma tira uma imagem da sala uma vez, no começo,
## e reflete com a caixa da sala (box projection), para o reflexo do teto e das luzes cair no lugar certo. Têm 2 m de
## sobreposição, para a passagem de uma para a outra ser suave.
func _sondas_de_reflexo() -> void:
	var sala := _caixa_do_mapa()
	var metade := sala.size.z * 0.5
	for k in 2:
		var sonda := ReflectionProbe.new()
		sonda.name = "sonda_reflexo_%d" % k
		sonda.update_mode = ReflectionProbe.UPDATE_ONCE
		sonda.box_projection = true
		sonda.size = Vector3(sala.size.x, sala.size.y, metade + 2.0)
		sonda.blend_distance = 2.0
		sonda.cull_mask = CAMADA_DO_MAPA
		add_child(sonda)
		sonda.global_position = Vector3(sala.get_center().x, sala.position.y + sala.size.y * 0.5, sala.position.z + metade * (k + 0.5))


## A caixa da sala no mundo: a união das malhas do modelo (piso, paredes e teto).
func _caixa_do_mapa() -> AABB:
	var caixa := AABB()
	var primeira := true
	for mi in _malhas(modelo):
		var parte := mi.global_transform * mi.get_aabb()
		caixa = parte if primeira else caixa.merge(parte)
		primeira = false
	return caixa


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


func _malhas(no: Node) -> Array[MeshInstance3D]:
	var achadas: Array[MeshInstance3D] = []
	if no is MeshInstance3D:
		achadas.append(no)
	for filho in no.get_children():
		achadas.append_array(_malhas(filho))
	return achadas

class_name CasaModular
extends Node3D
## Casa de um andar, com seis cômodos, montada a partir do kit modular (CC0, módulos de 2 m). Paredes, portas e janelas são
## módulos do kit, e a planta é a tabela LINHAS: uma linha por parede, com um símbolo por módulo. Todas as portas ficam
## abertas: a folha gira na dobradiça e fica encostada na parede do cômodo. Cada janela é uma Vidro, que quebra com tiro.
## Piso e teto são malhas instanciadas (um desenho só para todos os módulos); a mobília é do kit.
## Planta, em metros, com a origem no centro: sala (noroeste), cozinha (sudoeste), corredor no meio, banheiro e quarto ao
## norte, escritório (sudeste). x cresce para leste e z para o sul.

const LARGURA := 16.0
const PROFUNDIDADE := 14.0
const ALTURA := 3.0
const PASTA := "res://assets/modelos/casa_moderna/"
## Janela: a base fica a 0,9 m do chão (o vão do kit vai de 0,9 m a 2,3 m). Porta: a dobradiça fica a 0,415 m do centro.
const ALTURA_JANELA := 0.9
const DOBRADICA := 0.415
const LARGURA_FOLHA := 0.83
const ALTURA_FOLHA := 2.06
const ESPESSURA_FOLHA := 0.05

## Cada linha é uma parede, com um símbolo por módulo: S = parede, J = janela, D = porta (aberta). "origem" é o centro do
## primeiro módulo e "passo" vai de um módulo ao seguinte. "giro" é 0 para paredes ao longo de x e PI/2 para as ao longo de
## z. "dentro" é o sentido do cômodo (o peitoril da janela aponta para lá) e "lado" é para onde a porta abre. Símbolo E
## é uma porta que abre para o lado contrário ao da linha: a da sala e a do banheiro abrem para dentro desses cômodos, e
## não para o corredor, onde as folhas fechariam a passagem.
const LINHAS := [
	{"origem": Vector3(-7.0, 0.0, -7.0), "passo": Vector3(2.0, 0.0, 0.0), "giro": 0.0, "simbolos": "SSSSSJSJ",
		"dentro": Vector3(0.0, 0.0, 1.0), "lado": Vector3(0.0, 0.0, 1.0)},
	{"origem": Vector3(-7.0, 0.0, 7.0), "passo": Vector3(2.0, 0.0, 0.0), "giro": 0.0, "simbolos": "SJSDSSJJ",
		"dentro": Vector3(0.0, 0.0, -1.0), "lado": Vector3(0.0, 0.0, -1.0)},
	{"origem": Vector3(-8.0, 0.0, -6.0), "passo": Vector3(0.0, 0.0, 2.0), "giro": PI * 0.5, "simbolos": "JJSJSSS",
		"dentro": Vector3(1.0, 0.0, 0.0), "lado": Vector3(1.0, 0.0, 0.0)},
	{"origem": Vector3(8.0, 0.0, -6.0), "passo": Vector3(0.0, 0.0, 2.0), "giro": PI * 0.5, "simbolos": "SJSJSJS",
		"dentro": Vector3(-1.0, 0.0, 0.0), "lado": Vector3(-1.0, 0.0, 0.0)},
	{"origem": Vector3(-2.0, 0.0, -6.0), "passo": Vector3(0.0, 0.0, 2.0), "giro": PI * 0.5, "simbolos": "SSESDSS",
		"dentro": Vector3.ZERO, "lado": Vector3(1.0, 0.0, 0.0)},
	{"origem": Vector3(2.0, 0.0, -6.0), "passo": Vector3(0.0, 0.0, 2.0), "giro": PI * 0.5, "simbolos": "SSDDSSS",
		"dentro": Vector3.ZERO, "lado": Vector3(-1.0, 0.0, 0.0)},
	{"origem": Vector3(-1.0, 0.0, -3.0), "passo": Vector3(2.0, 0.0, 0.0), "giro": 0.0, "simbolos": "ES",
		"dentro": Vector3.ZERO, "lado": Vector3(0.0, 0.0, 1.0)},
	{"origem": Vector3(-7.0, 0.0, -1.0), "passo": Vector3(2.0, 0.0, 0.0), "giro": 0.0, "simbolos": "SDS",
		"dentro": Vector3.ZERO, "lado": Vector3(0.0, 0.0, -1.0)},
	{"origem": Vector3(3.0, 0.0, -1.0), "passo": Vector3(2.0, 0.0, 0.0), "giro": 0.0, "simbolos": "SDS",
		"dentro": Vector3.ZERO, "lado": Vector3(0.0, 0.0, -1.0)},
]

## Mobília: [nome do kit, x, z, giro]. A frente de cada peça é +Z local; o giro põe a frente para o centro do cômodo.
const MOVEIS := [
	["sofa_3seat", -5.0, -6.4, 0.0],
	["coffee_table", -5.0, -5.0, 0.0],
	["rug_2x3", -5.0, -5.4, 0.0],
	["armchair", -6.9, -5.0, PI * 0.5],
	["armchair", -3.1, -5.0, -PI * 0.5],
	["floor_lamp", -6.9, -6.5, 0.0],
	["bookshelf", -7.7, -2.2, PI * 0.5],
	["kitchen_counter_sink", -7.45, 4.0, PI * 0.5],
	["fridge", -7.45, 6.1, PI * 0.5],
	["dining_table", -4.6, 3.0, 0.0],
	["dining_chair", -5.0, 2.27, 0.0],
	["dining_chair", -4.2, 2.27, 0.0],
	["dining_chair", -5.0, 3.73, PI],
	["dining_chair", -4.2, 3.73, PI],
	["bookshelf", 1.75, 4.0, -PI * 0.5],
	["floor_lamp", 1.3, 6.0, 0.0],
	["kitchen_counter_sink", 0.0, -6.5, 0.0],
	["bed_double", 5.0, -5.8, 0.0],
	["bookshelf", 7.75, -2.5, -PI * 0.5],
	["floor_lamp", 3.2, -1.8, 0.0],
	["rug_2x3", 5.0, -3.4, 0.0],
	["office_desk", 7.2, 2.0, -PI * 0.5],
	["office_chair", 6.2, 2.0, PI * 0.5],
	["bookshelf", 3.2, -0.75, 0.0],
	["floor_lamp", 3.0, 5.6, 0.0],
]

var _contador := 0


func construir() -> void:
	_piso_e_teto()
	for linha in LINHAS:
		_linha(linha)
	for i in MOVEIS.size():
		var m: Array = MOVEIS[i]
		_movel(String(m[0]), i, float(m[1]), float(m[2]), float(m[3]))


func _nome(prefixo: String) -> String:
	_contador += 1
	return "%s_%d" % [prefixo, _contador]


func _linha(l: Dictionary) -> void:
	var simbolos: String = l["simbolos"]
	for i in simbolos.length():
		var pos: Vector3 = l["origem"] + l["passo"] * float(i)
		var giro: float = l["giro"]
		var s := simbolos.substr(i, 1)
		if s == "S":
			_instanciar("wall_2x3", pos, giro)
		elif s == "J":
			_instanciar("wall_window_2x3", pos, giro)
			_janela(pos, l["dentro"])
		elif s == "D" or s == "E":
			_instanciar("wall_door_2x3", pos, giro)
			_porta(pos, giro, l["lado"] if s == "D" else -l["lado"])


func _instanciar(nome: String, pos: Vector3, giro: float) -> Node3D:
	var no := (load(PASTA + nome + ".glb") as PackedScene).instantiate() as Node3D
	no.position = pos
	no.rotation.y = giro
	add_child(no)
	return no


func _movel(nome: String, indice: int, x: float, z: float, giro: float) -> void:
	var no := _instanciar(nome, Vector3(x, 0.0, z), giro)
	no.name = "Movel_%s_%d" % [nome, indice]


## Piso e teto: um desenho por camada (MultiMesh), com uma caixa de colisão para cada um.
func _piso_e_teto() -> void:
	_camada(_malha_do_kit("floor_2x2"), 0.0, "Piso")
	_camada(_malha_do_kit("ceiling_2x2"), ALTURA, "Teto")
	_colisor_caixa(Vector3(LARGURA, 0.05, PROFUNDIDADE), Vector3(0.0, 0.025, 0.0), "ColisorPiso")
	_colisor_caixa(Vector3(LARGURA, 0.05, PROFUNDIDADE), Vector3(0.0, ALTURA + 0.025, 0.0), "ColisorTeto")


func _camada(malha: Mesh, y: float, nome: String) -> void:
	var lugares: Array[Transform3D] = []
	for x in range(-7, 8, 2):
		for z in range(-6, 7, 2):
			lugares.append(Transform3D(Basis(), Vector3(float(x), y, float(z))))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malha
	mm.instance_count = lugares.size()
	mm.custom_aabb = AABB(Vector3(-LARGURA * 0.5, -0.5, -PROFUNDIDADE * 0.5), Vector3(LARGURA, ALTURA + 1.0, PROFUNDIDADE))
	for i in lugares.size():
		mm.set_instance_transform(i, lugares[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nome
	mmi.multimesh = mm
	add_child(mmi)


func _colisor_caixa(tamanho: Vector3, centro: Vector3, nome: String) -> void:
	var corpo := StaticBody3D.new()
	corpo.name = nome
	add_child(corpo)
	_caixa_filha(corpo, tamanho, centro)


func _caixa_filha(pai: Node, tamanho: Vector3, centro: Vector3) -> CollisionShape3D:
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	colisor.position = centro
	pai.add_child(colisor)
	return colisor


## Uma janela: a moldura (sólida) e a vidraça (um Vidro à parte, que quebra). A base fica a ALTURA_JANELA do chão.
func _janela(pos: Vector3, dentro: Vector3) -> void:
	var v := Vidro.new()
	v.name = _nome("Janela")
	v.position = pos + Vector3(0.0, ALTURA_JANELA, 0.0)
	# o peitoril (+Z local) aponta para dentro do cômodo
	v.rotation.y = atan2(dentro.x, dentro.z)
	add_child(v)
	var no := (load(PASTA + "window_1200x1400.glb") as PackedScene).instantiate()
	var m := _achar_malha(no).mesh
	var quadro: Array = []
	var vidro_i := -1
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		if mat != null and mat.resource_name == "glass":
			vidro_i = i
		else:
			quadro.append(i)
	no.free()
	var quadro_mi := MeshInstance3D.new()
	quadro_mi.mesh = _superficies(m, quadro)
	v.add_child(quadro_mi)
	var vidro_mi := MeshInstance3D.new()
	vidro_mi.mesh = _superficies(m, [vidro_i])
	v.add_child(vidro_mi)
	# colisão: a vidraça (1,08 × 1,28 m) e a moldura em quatro barras, no vão de 1,2 × 1,4 m
	var colisor_vidro := _caixa_filha(v, Vector3(1.08, 1.28, 0.01), Vector3(0.0, 0.7, 0.0))
	v.configurar(colisor_vidro, vidro_mi)
	_caixa_filha(v, Vector3(0.06, 1.4, 0.07), Vector3(-0.57, 0.7, 0.0))
	_caixa_filha(v, Vector3(0.06, 1.4, 0.07), Vector3(0.57, 0.7, 0.0))
	_caixa_filha(v, Vector3(1.08, 0.06, 0.07), Vector3(0.0, 0.03, 0.0))
	_caixa_filha(v, Vector3(1.08, 0.06, 0.07), Vector3(0.0, 1.37, 0.0))


## Uma porta aberta: o batente (a moldura, sem a folha) fica no vão; a folha gira na dobradiça (x = −0,415 m) e fica no
## sentido de "lado", encostada na parede do cômodo, com colisão própria.
func _porta(pos: Vector3, giro: float, lado: Vector3) -> void:
	var raiz := Node3D.new()
	raiz.name = _nome("Porta")
	raiz.position = pos
	raiz.rotation.y = giro
	add_child(raiz)
	var no := (load(PASTA + "door_interior.glb") as PackedScene).instantiate()
	var m := _achar_malha(no).mesh
	var batente: Array = []
	var folha: Array = []
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		if mat != null and mat.resource_name == "paint":
			batente.append(i)
		else:
			folha.append(i)
	no.free()
	var batente_mi := MeshInstance3D.new()
	batente_mi.mesh = _superficies(m, batente)
	raiz.add_child(batente_mi)
	# o ângulo da folha: o sentido de "lado" em relação à porta, descontado o giro da parede
	var dobradica := Node3D.new()
	dobradica.name = "Dobradica"
	dobradica.position = Vector3(-DOBRADICA, 0.0, 0.0)
	dobradica.rotation.y = wrapf(atan2(-lado.z, lado.x) - giro, -PI, PI)
	raiz.add_child(dobradica)
	var folha_mi := MeshInstance3D.new()
	folha_mi.mesh = _superficies(m, folha)
	folha_mi.position = Vector3(DOBRADICA, 0.0, 0.0)
	dobradica.add_child(folha_mi)
	var corpo := StaticBody3D.new()
	corpo.name = "Folha"
	# a folha fica numa camada própria: bloqueia o passo e a bala, mas o navmesh (que lê a camada 1) não a vê
	corpo.collision_layer = Balistica.CAMADA_PORTA
	dobradica.add_child(corpo)
	_caixa_filha(corpo, Vector3(LARGURA_FOLHA, ALTURA_FOLHA, ESPESSURA_FOLHA), Vector3(DOBRADICA, ALTURA_FOLHA * 0.5 + 0.01, 0.0))


func _malha_do_kit(nome: String) -> Mesh:
	var no := (load(PASTA + nome + ".glb") as PackedScene).instantiate()
	var malha := _achar_malha(no).mesh
	no.free()
	return malha


## Uma malha só com as superfícies pedidas (pelo índice) de outra: separa a folha do batente e o vidro da moldura.
static func _superficies(origem: Mesh, indices: Array) -> ArrayMesh:
	var novo := ArrayMesh.new()
	for i in indices:
		novo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, origem.surface_get_arrays(int(i)))
		novo.surface_set_material(novo.get_surface_count() - 1, origem.surface_get_material(int(i)))
	return novo


static func _achar_malha(no: Node) -> MeshInstance3D:
	if no is MeshInstance3D:
		return no
	for filho in no.get_children():
		var achada := _achar_malha(filho)
		if achada != null:
			return achada
	return null

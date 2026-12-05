class_name Galpao
extends Node3D
## Galpão de 18 × 12 m no centro do mapa. A casca é a fachada de fábrica em tijolo da Poly Haven (CC0): paredes de 3 m, cantos,
## cinco janelas e um portão de garagem duplo de 9 m. A entrada é uma abertura de 3 m no muro norte. As janelas são Vidro: a
## vidraça quebra com tiro. Telhado e piso são lajes com texturas CC0. Dentro há
## paletes (Quandtum, CC0), caixotes, caixas, racks, um carrinho, barris, pneus e uma caixa elétrica (Poly Haven, CC0).
## Todas as peças têm colisão e entram na malha de navegação dos bots, como as outras colisões do mapa.
## Planta, em metros, com a origem no centro: x de -9 a 9 (oeste a leste) e z de -6 a 6 (norte a sul).

const LARGURA := 18.0
const PROFUNDIDADE := 12.0
const ALTURA := 3.0
## Espessura da colisão das paredes. As peças da fachada são planas (a parede de tijolo tem 0 a 0,3 m de espessura); a colisão
## leva 30 cm para dentro do galpão, para a bala e o passo não atravessarem a parede.
const ESPESSURA := 0.3
const PASTA := "res://assets/modelos/galpao/"
const PASTA_OBJETOS := "res://assets/modelos/galpao_props/"


## Monta o galpão inteiro: piso e telhado, os quatro cantos, os muros com janelas e o portão, e os objetos.
func construir() -> void:
	_piso_e_telhado()
	# cantos: a origem é a quina de fora; o giro põe o L das duas paredes para dentro do galpão
	_canto(Vector3(-9.0, 0.0, -6.0), -PI * 0.5)
	_canto(Vector3(9.0, 0.0, -6.0), PI)
	_canto(Vector3(9.0, 0.0, 6.0), PI * 0.5)
	_canto(Vector3(-9.0, 0.0, 6.0), 0.0)
	# muro norte (z = -6): a abertura de entrada fica entre x = -6 e -3; as janelas, de x = -3 a 6
	_janela("parede_janela", Vector3(0.0, 0.0, -6.0), PI)
	_janela("parede_janela", Vector3(3.0, 0.0, -6.0), PI)
	_janela("parede_janela_alta", Vector3(6.0, 0.0, -6.0), PI)
	# muro sul (z = 6): o portão de garagem de x = -6 a 3, e uma parede de tijolo de 3 a 6
	_parede_reta("portao_garagem_duplo", 9.0, Vector3(-6.0, 0.0, 6.0), 0.0)
	_parede_reta("parede_tijolo", 3.0, Vector3(3.0, 0.0, 6.0), 0.0)
	# muro oeste (x = -9): parede de tijolo em z de -3 a 0, janela de 0 a 3
	_parede_reta("parede_tijolo", 3.0, Vector3(-9.0, 0.0, -3.0), -PI * 0.5)
	_janela("parede_janela", Vector3(-9.0, 0.0, 0.0), -PI * 0.5)
	# muro leste (x = 9): janela em z de -3 a 0, parede de tijolo de 0 a 3
	_janela("parede_janela", Vector3(9.0, 0.0, 0.0), PI * 0.5)
	_parede_reta("parede_tijolo", 3.0, Vector3(9.0, 0.0, 3.0), PI * 0.5)
	_objetos()


## Piso de concreto com colisão (o terreno sob o galpão é plano) e telhado de chapa corrugada, sem colisão: fica acima da cabeça.
func _piso_e_telhado() -> void:
	var piso := MeshInstance3D.new()
	var malha_piso := BoxMesh.new()
	malha_piso.size = Vector3(LARGURA, 0.04, PROFUNDIDADE)
	malha_piso.material = Mapa._material("piso_galpao")
	piso.mesh = malha_piso
	piso.position = Vector3(0.0, 0.02, 0.0)
	var corpo := StaticBody3D.new()
	corpo.add_child(piso)
	_caixa(corpo, Vector3(LARGURA, 0.04, PROFUNDIDADE), Vector3(0.0, 0.02, 0.0))
	corpo.name = "Piso"
	add_child(corpo)
	var telhado := MeshInstance3D.new()
	var malha_telhado := BoxMesh.new()
	malha_telhado.size = Vector3(LARGURA + 0.6, 0.2, PROFUNDIDADE + 0.6)
	malha_telhado.material = Mapa._material("telhado_galpao")
	telhado.mesh = malha_telhado
	telhado.position = Vector3(0.0, ALTURA + 0.1, 0.0)
	telhado.name = "Telhado"
	add_child(telhado)


## Um corpo estático na posição e com o giro dados. As peças e as colisões dele ficam no sistema local.
func _corpo(origem: Vector3, giro: float) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = origem
	corpo.rotation.y = giro
	add_child(corpo)
	return corpo


## Uma caixa de colisão no pai, com o tamanho e o centro dados (no sistema do pai).
func _caixa(pai: Node3D, tamanho: Vector3, centro: Vector3) -> CollisionShape3D:
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisor.shape = forma
	colisor.position = centro
	pai.add_child(colisor)
	return colisor


## Uma peça da fachada (GLB normalizado: a frente é +Z, a base é y = 0, a quina de baixo fica na origem) no pai.
func _visual(pai: Node3D, nome: String) -> Node3D:
	var no := (load(PASTA + nome + ".glb") as PackedScene).instantiate() as Node3D
	_sem_corte(no)
	pai.add_child(no)
	return no


## Parede reta de tijolo (ou portão): uma peça de comprimento dado, com colisão de caixa para dentro.
func _parede_reta(nome: String, comprimento: float, origem: Vector3, giro: float) -> void:
	var corpo := _corpo(origem, giro)
	_visual(corpo, nome)
	_caixa(corpo, Vector3(comprimento, ALTURA, ESPESSURA), Vector3(comprimento * 0.5, ALTURA * 0.5, -ESPESSURA * 0.5))


## Canto em L de 3 m: uma parede ao longo de +X (a frente é +Z) e outra ao longo de -Z (a frente é -X).
func _canto(origem: Vector3, giro: float) -> void:
	var corpo := _corpo(origem, giro)
	_visual(corpo, "parede_canto")
	_caixa(corpo, Vector3(3.0, ALTURA, ESPESSURA), Vector3(1.5, ALTURA * 0.5, -ESPESSURA * 0.5))
	_caixa(corpo, Vector3(ESPESSURA, ALTURA, 3.0), Vector3(ESPESSURA * 0.5, ALTURA * 0.5, -1.5))


## Uma parede de 3 m com janela. A moldura em volta do vidro é colisão de caixas, num corpo que não é o vidro, então a bala
## que bate nela não quebra nada. O vidro é um Vidro: a colisão dele são só as faces de vidro, e a bala que o atinge o quebra.
## As barras entre os painéis e o que não é vidro dentro do vão não têm colisão: a bala passa por essas brechas.
func _janela(nome: String, origem: Vector3, giro: float) -> void:
	var v := Vidro.new()
	v.position = origem
	v.rotation.y = giro
	add_child(v)
	var no := (load(PASTA + nome + ".glb") as PackedScene).instantiate()
	var m := _achar_malha(no).mesh
	var quadro: Array = []
	var vidro: Array = []
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		if mat != null and mat.resource_name.ends_with("glass"):
			vidro.append(i)
		else:
			quadro.append(i)
	# caixa da vidraça, em coordenadas da peça (a união dos vértices das superfícies de vidro)
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for i in vidro:
		for p in m.surface_get_arrays(int(i))[Mesh.ARRAY_VERTEX]:
			lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
			hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
	var malha_vidro := _superficies(m, vidro)
	no.free()
	var quadro_mi := MeshInstance3D.new()
	quadro_mi.mesh = _superficies(m, quadro)
	_sem_corte(quadro_mi)
	v.add_child(quadro_mi)
	var vidro_mi := MeshInstance3D.new()
	vidro_mi.mesh = malha_vidro
	_sem_corte(vidro_mi)
	v.add_child(vidro_mi)
	# a colisão do vidro são as faces dele, não uma caixa: o que não é vidro dentro da caixa (as barras) fica livre
	var forma := malha_vidro.create_trimesh_shape()
	forma.backface_collision = true
	var colisor_vidro := CollisionShape3D.new()
	colisor_vidro.shape = forma
	v.add_child(colisor_vidro)
	v.configurar(colisor_vidro, vidro_mi)
	# moldura sólida em volta do vidro, num corpo próprio (a parede tem 3 m de largura e de altura)
	var moldura := _corpo(origem, giro)
	var l := 3.0
	var h := ALTURA
	if lo.x > 0.001:
		_caixa(moldura, Vector3(lo.x, h, ESPESSURA), Vector3(lo.x * 0.5, h * 0.5, -ESPESSURA * 0.5))
	if hi.x < l - 0.001:
		_caixa(moldura, Vector3(l - hi.x, h, ESPESSURA), Vector3((hi.x + l) * 0.5, h * 0.5, -ESPESSURA * 0.5))
	if lo.y > 0.001:
		_caixa(moldura, Vector3(hi.x - lo.x, lo.y, ESPESSURA), Vector3((lo.x + hi.x) * 0.5, lo.y * 0.5, -ESPESSURA * 0.5))
	if hi.y < h - 0.001:
		_caixa(moldura, Vector3(hi.x - lo.x, h - hi.y, ESPESSURA), Vector3((lo.x + hi.x) * 0.5, (hi.y + h) * 0.5, -ESPESSURA * 0.5))


## Objetos dentro do galpão, no meio e perto das paredes: paletes com caixas em cima, caixotes, caixas, racks, carrinho, barris,
## pneus e a caixa elétrica. Cada objeto tem a colisão da caixa medida no modelo, e a base dele fica em pos.y.
func _objetos() -> void:
	var palete := "palete_quandtum.glb"
	# paletes no meio, com caixotes e caixas em cima
	for p in [Vector3(-1.2, 0.0, 0.6), Vector3(0.25, 0.0, 0.6), Vector3(-0.5, 0.0, -0.9)]:
		_objeto(PASTA + palete, p, 0.0, Vector3(1.016, 0.152, 1.22), Vector3(0.0, 0.076, 0.0), 0.076, 0.0, Mapa._material("madeira_palete"))
	_objeto(_caixote(), Vector3(-1.2, 0.152, 0.6), 0.0, Vector3(0.53, 0.469, 1.166), Vector3(0.0, 0.2345, 0.0), 0.034, 0.0)
	_objeto(_caixote(), Vector3(-1.2, 0.621, 0.6), 0.0, Vector3(0.53, 0.469, 1.166), Vector3(0.0, 0.2345, 0.0), 0.034, 0.0)
	_objeto(_caixa_papelao(), Vector3(0.25, 0.152, 0.2), 0.0, Vector3(0.388, 0.341, 0.516), Vector3(0.0, 0.17, 0.03), 0.183, 0.0)
	_objeto(_caixa_papelao(), Vector3(0.25, 0.152, 0.9), 0.0, Vector3(0.388, 0.341, 0.516), Vector3(0.0, 0.17, 0.03), 0.183, 0.0)
	_objeto(_caixa_plastica(), Vector3(-0.6, 0.152, -1.0), 0.0, Vector3(0.298, 0.264, 0.408), Vector3(0.0, 0.132, 0.0), 0.0, 0.0)
	_objeto(_caixa_plastica(), Vector3(-0.6, 0.416, -1.0), 0.0, Vector3(0.298, 0.264, 0.408), Vector3(0.0, 0.132, 0.0), 0.0, 0.0)
	# racks de metal contra o muro oeste (a largura do rack fica no sentido de z)
	_objeto(_rack(), Vector3(-8.3, 0.0, -3.2), PI * 0.5, Vector3(0.915, 1.9, 0.6), Vector3(0.0, 0.95, 0.0), 0.0, 0.0)
	_objeto(_rack(), Vector3(-8.3, 0.0, -1.0), PI * 0.5, Vector3(0.915, 1.9, 0.6), Vector3(0.0, 0.95, 0.0), 0.0, 0.0)
	# carrinho de armazenagem no canto nordeste; caixa elétrica no muro leste
	_objeto(_carrinho(), Vector3(5.4, 0.0, -3.5), 0.0, Vector3(1.604, 1.376, 1.102), Vector3(0.0, 0.69, 0.0), 0.0, 0.0)
	_objeto(_caixa_eletrica(), Vector3(8.15, 0.0, -4.2), 0.0, Vector3(0.52, 1.12, 0.432), Vector3(0.0, 0.56, 0.0), 0.0, 0.0)
	# barris no canto sudeste
	for p in [Vector3(3.4, 0.0, 3.6), Vector3(4.2, 0.0, 3.6), Vector3(3.8, 0.0, 4.4)]:
		_objeto(_barril(), p, 0.0, Vector3(0.634, 0.93, 0.638), Vector3(0.0, 0.465, 0.0), 0.0, 0.0)
	# caixas de plástico no sudoeste
	_objeto(_caixa_plastica(), Vector3(-4.0, 0.0, 3.2), 0.0, Vector3(0.298, 0.264, 0.408), Vector3(0.0, 0.132, 0.0), 0.0, 0.0)
	_objeto(_caixa_plastica(), Vector3(-3.4, 0.0, 3.2), 0.0, Vector3(0.298, 0.264, 0.408), Vector3(0.0, 0.132, 0.0), 0.0, 0.0)
	# pneus deitados, empilhados no noroeste (o modelo está em pé: gira 90° em x)
	# (fora da linha da entrada norte, que vai de x = -6 a -3: a pilha antes ficava bem no meio dela)
	for k in 3:
		_objeto(_pneu(), Vector3(-7.6, 0.165 * k, -4.6), 0.0, Vector3(0.6, 0.164, 0.6), Vector3(0.0, 0.082, 0.0), 0.082, PI * 0.5)
	# caixas de papelão soltas no chão
	_objeto(_caixa_papelao(), Vector3(2.2, 0.0, -1.6), 0.0, Vector3(0.388, 0.341, 0.516), Vector3(0.0, 0.17, 0.03), 0.183, 0.0)
	_objeto(_caixa_papelao(), Vector3(2.2, 0.0, -0.9), 0.0, Vector3(0.388, 0.341, 0.516), Vector3(0.0, 0.17, 0.03), 0.183, 0.0)


## Um objeto de cena com colisão de caixa. "subir" leva a base do modelo ao nível pos.y (os modelos da Poly Haven têm a origem
## fora da base em alguns casos); "inclinar" gira o modelo em torno de x (o pneu deitado); "material" troca o material.
func _objeto(caminho: String, pos: Vector3, giro: float, tamanho: Vector3, centro: Vector3, subir: float, inclinar: float, material: Material = null) -> void:
	var corpo := _corpo(pos, giro)
	corpo.add_to_group(&"objeto_galpao")
	var modelo := (load(caminho) as PackedScene).instantiate() as Node3D
	modelo.position = Vector3(0.0, subir, 0.0)
	modelo.rotation.x = inclinar
	corpo.add_child(modelo)
	if material != null:
		for mi in _malhas(modelo):
			mi.material_override = material
	_caixa(corpo, tamanho, centro + Vector3(0.0, subir, 0.0))


func _caixote() -> String:
	return PASTA_OBJETOS + "wooden_crate_02/wooden_crate_02_1k.gltf"


func _caixa_papelao() -> String:
	return PASTA_OBJETOS + "cardboard_box_01/cardboard_box_01_1k.gltf"


func _caixa_plastica() -> String:
	return PASTA_OBJETOS + "plastic_crate_01/plastic_crate_01_1k.gltf"


func _rack() -> String:
	return PASTA_OBJETOS + "worn_metal_rack/worn_metal_rack_1k.gltf"


func _carrinho() -> String:
	return PASTA_OBJETOS + "industrial_storage_cart/industrial_storage_cart_1k.gltf"


func _caixa_eletrica() -> String:
	return PASTA_OBJETOS + "utility_box_01/utility_box_01_1k.gltf"


func _barril() -> String:
	return PASTA_OBJETOS + "barrel_03/barrel_03_1k.gltf"


func _pneu() -> String:
	return PASTA_OBJETOS + "old_tyre/old_tyre_1k.gltf"


## Todas as malhas visuais (MeshInstance3D) dentro de um nó.
static func _malhas(no: Node) -> Array[MeshInstance3D]:
	var achadas: Array[MeshInstance3D] = []
	if no is MeshInstance3D:
		achadas.append(no)
	for filho in no.get_children():
		achadas.append_array(_malhas(filho))
	return achadas


## Cópia das malhas com as faces de trás visíveis: as peças da fachada são planas, e de dentro do galpão a parede tem de aparecer.
static func _sem_corte(no: Node) -> void:
	for mi in _malhas(no):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat != null:
				var copia := mat.duplicate() as BaseMaterial3D
				copia.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, copia)


## Uma malha só com as superfícies pedidas (pelo índice) de outra: separa o vidro do quadro.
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

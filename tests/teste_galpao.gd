extends SceneTree
## Teste (headless) do galpão: a casca de 18 × 12 m (cantos, muros, portão e janelas), a entrada aberta, as janelas (o vidro
## bloqueia o tiro até quebrar; as barras entre os painéis são brechas; a moldura em volta é sólida), os objetos de armazém
## dentro (com colisão, no meio e perto das paredes), a malha de navegação que atravessa a entrada e o jogador andando de fora
## para dentro pela entrada. A medida vem do próprio jogo: raios de física atravessam os muros em vários pontos.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


## Um raio de física de `de` a `ate`: true se bate em alguma colisão do mundo (parede, janela, objeto ou piso).
func _bate(galpao: Node3D, de: Vector3, ate: Vector3) -> bool:
	var espaco := galpao.get_world_3d().direct_space_state
	return not espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate)).is_empty()


## Raios paralelos ao eixo z, a 1,2 m do chão, um para cada x dado, de z_de a z_ate: quantos batem.
func _batem_em_z(galpao: Node3D, xs: Array, z_de: float, z_ate: float) -> int:
	var n := 0
	for x in xs:
		if _bate(galpao, Vector3(x, 1.2, z_de), Vector3(x, 1.2, z_ate)):
			n += 1
	return n


## Raios paralelos ao eixo x, a 1,2 m do chão, um para cada z dado, de x_de a x_ate: quantos batem.
func _batem_em_x(galpao: Node3D, zs: Array, x_de: float, x_ate: float) -> int:
	var n := 0
	for z in zs:
		if _bate(galpao, Vector3(x_de, 1.2, z), Vector3(x_ate, 1.2, z)):
			n += 1
	return n


## As janelas do galpão (Vidro, filhos diretos).
func _vidros(galpao: Node3D) -> Array:
	var achados: Array = []
	for no in galpao.get_children():
		if no is Vidro:
			achados.append(no)
	return achados


## A janela com a posição local dada (na origem do galpão), ou null.
func _vidro_em(vidros: Array, pos: Vector3) -> Vidro:
	for v in vidros:
		if v.position.distance_to(pos) < 0.01:
			return v
	return null


## O colisor (CollisionShape3D) filho direto do nó. Os nós criados em código ganham nomes como @CollisionShape3D@N,
## por isso a busca é pelo tipo, e não pelo nome.
func _colisor_de(no: Node) -> CollisionShape3D:
	for filho in no.get_children():
		if filho is CollisionShape3D:
			return filho
	return null


## Quantas malhas dentro do nó têm material próprio (o da madeira dos paletes).
func _com_material(no: Node) -> int:
	var n := 0
	var malha := no as MeshInstance3D
	if malha != null and malha.material_override != null:
		n = 1
	for filho in no.get_children():
		n += _com_material(filho)
	return n


func _testa_geometria(galpao: Galpao) -> void:
	_check("o galpão tem 18 × 12 m, paredes de 3 m, e a área do mapa (Mapa.GALPAO) bate com ele",
		Galpao.LARGURA == 18.0 and Galpao.PROFUNDIDADE == 12.0 and Galpao.ALTURA == 3.0
		and Mapa.GALPAO == Rect2(-9.0, -6.0, 18.0, 12.0))
	_check("o galpão fica no centro do mapa, na origem", galpao.position.is_zero_approx(), str(galpao.position))

	var piso := galpao.get_node_or_null("Piso")
	var caixa_piso: BoxShape3D = null
	if piso != null:
		var colisor := _colisor_de(piso)
		if colisor != null:
			caixa_piso = colisor.shape as BoxShape3D
	_check("o piso tem colisão e cobre o galpão inteiro",
		caixa_piso != null and caixa_piso.size.x >= 18.0 and caixa_piso.size.z >= 12.0,
		"" if caixa_piso == null else str(caixa_piso.size))

	var telhado := galpao.get_node_or_null("Telhado") as MeshInstance3D
	var caixa_telhado: BoxMesh = null
	if telhado != null:
		caixa_telhado = telhado.mesh as BoxMesh
	_check("o telhado cobre o galpão e fica acima das paredes",
		caixa_telhado != null and caixa_telhado.size.x >= 18.0 and caixa_telhado.size.z >= 12.0
		and telhado.position.y >= Galpao.ALTURA,
		"" if caixa_telhado == null else str(caixa_telhado.size))


func _testa_muros(galpao: Galpao) -> void:
	var norte := [-8.0, -7.0, -2.0, 1.0, 4.0, 7.5]
	var n := _batem_em_z(galpao, norte, -8.0, -4.0)
	_check("o muro norte fecha, com os cantos e as janelas (todos os raios batem)", n == norte.size(),
		"%d de %d" % [n, norte.size()])
	var entrada := [-5.5, -4.5, -3.5]
	n = _batem_em_z(galpao, entrada, -8.0, -4.0)
	_check("a entrada do muro norte, entre x = -6 e -3, está aberta (nenhum raio bate)", n == 0, "%d raios batem" % n)
	var oeste := [-4.5, -1.5, 1.5, 4.5]
	n = _batem_em_x(galpao, oeste, -11.0, -7.0)
	_check("o muro oeste fecha, com a janela e a parede de tijolo", n == oeste.size(), "%d de %d" % [n, oeste.size()])
	n = _batem_em_x(galpao, oeste, 11.0, 7.0)
	_check("o muro leste fecha, com a janela e a parede de tijolo", n == oeste.size(), "%d de %d" % [n, oeste.size()])
	var sul := [-7.5, -4.0, 0.0, 4.5, 7.5]
	n = _batem_em_z(galpao, sul, 8.0, 4.0)
	_check("o muro sul fecha, com o portão de garagem e a parede de tijolo", n == sul.size(), "%d de %d" % [n, sul.size()])


func _testa_janelas(galpao: Galpao) -> void:
	var vidros := _vidros(galpao)
	var no_grupo := 0
	for v in vidros:
		if v.is_in_group(&"vidro"):
			no_grupo += 1
	_check("o galpão tem cinco janelas de Vidro, todas no grupo vidro (quebram com tiro)",
		vidros.size() == 5 and no_grupo == 5, "%d janelas, %d no grupo" % [vidros.size(), no_grupo])
	var janela := _vidro_em(vidros, Vector3(0.0, 0.0, -6.0))
	_check("a janela central do muro norte existe", janela != null)
	if janela == null:
		return
	# no vão central (x = -1,5 m, na janela do muro norte): o vidro (y = 2,0 m), a barra entre os painéis (y = 1,45 m, sem
	# vidro) e a moldura acima do vão (y = 2,9 m, sólida)
	var vidro_de := Vector3(-1.5, 2.0, -8.0)
	var vidro_ate := Vector3(-1.5, 2.0, -4.0)
	var brecha_de := Vector3(-1.5, 1.45, -8.0)
	var brecha_ate := Vector3(-1.5, 1.45, -4.0)
	var moldura_de := Vector3(-1.5, 2.9, -8.0)
	var moldura_ate := Vector3(-1.5, 2.9, -4.0)
	_check("inteira, a janela do muro norte bate o tiro no vidro", _bate(galpao, vidro_de, vidro_ate))
	_check("a barra entre os painéis é brecha: o tiro passa e não quebra o vidro",
		not _bate(galpao, brecha_de, brecha_ate) and not janela.quebrado)
	_check("a moldura em volta do vidro bloqueia o tiro e não quebra o vidro",
		_bate(galpao, moldura_de, moldura_ate) and not janela.quebrado)
	janela.quebrar(Vector3(-1.5, 2.0, -6.0), Vector3(0.0, 0.0, 1.0))
	await _fisica(2)
	_check("quebrada, a janela deixa o tiro passar pelo vão do vidro (a colisão dele some)",
		janela.quebrado and not _bate(galpao, vidro_de, vidro_ate))
	_check("a moldura continua sólida depois de quebrar o vidro", _bate(galpao, moldura_de, moldura_ate))


func _testa_objetos(galpao: Galpao) -> void:
	var objetos: Array = []
	for no in galpao.get_children():
		if no.is_in_group(&"objeto_galpao"):
			objetos.append(no)
	var com_caixa := 0
	var com_modelo := 0
	var dentro := 0
	var no_meio := 0
	for o in objetos:
		var colisor := _colisor_de(o)
		if colisor != null and colisor.shape is BoxShape3D:
			com_caixa += 1
		if not Galpao._malhas(o).is_empty():
			com_modelo += 1
		var g: Vector3 = o.global_position
		if absf(g.x) <= 8.7 and absf(g.z) <= 5.7:
			dentro += 1
		if absf(g.x) <= 4.0 and absf(g.z) <= 3.0:
			no_meio += 1
	_check("o galpão tem 23 objetos de armazém (paletes, caixotes, caixas, racks, carrinho, barris e pneus)",
		objetos.size() == 23, str(objetos.size()))
	_check("cada objeto tem colisão de caixa e modelo 3D", com_caixa == objetos.size() and com_modelo == objetos.size(),
		"%d com caixa, %d com modelo" % [com_caixa, com_modelo])
	_check("todos os objetos estão dentro das paredes", dentro == objetos.size(), "%d de %d" % [dentro, objetos.size()])
	_check("no meio do galpão há pelo menos 8 objetos com colisão (paletes, caixas e papelão)", no_meio >= 8, str(no_meio))
	_check("os paletes têm o material de madeira (CC0)", _com_material(galpao) >= 3, str(_com_material(galpao)))


func _testa_entrada(regiao: NavigationRegion3D) -> void:
	var nav := regiao.get_navigation_map()
	var fora := NavigationServer3D.map_get_closest_point(nav, Vector3(-4.5, 0.0, -8.5))
	var dentro := NavigationServer3D.map_get_closest_point(nav, Vector3(-4.0, 0.0, -2.0))
	var caminho := NavigationServer3D.map_get_path(nav, fora, dentro, true)
	var comprimento := 0.0
	var pela_entrada := false
	for i in caminho.size():
		if i > 0:
			comprimento += caminho[i - 1].distance_to(caminho[i])
		var ponto: Vector3 = caminho[i]
		if ponto.z > -6.6 and ponto.z < -5.4 and ponto.x > -6.2 and ponto.x < -2.8:
			pela_entrada = true
	_check("de fora, a malha de navegação chega ao centro do galpão passando pela entrada norte",
		not caminho.is_empty() and pela_entrada, "%d pontos no caminho" % caminho.size())
	_check("o caminho pela entrada é curto (não dá a volta pelo muro)",
		not caminho.is_empty() and comprimento < 12.0, "%.1f m" % comprimento)


## A pé, de fora do galpão, pela entrada norte (de x = -5,5 a -3,5, em frente à abertura): o jogador anda para o sul e chega ao
## galpão. Antes, a pilha de pneus ficava no meio da abertura e parava o jogador ali.
func _testa_entrada_a_pe(p) -> void:
	var j = p.jogador
	for x in [-5.5, -4.5, -3.5]:
		j.global_position = Vector3(x, 0.0, -9.0)
		j.rotation.y = PI
		j.velocity = Vector3.ZERO
		await _fisica(30)
		Input.action_press(&"andar_frente")
		await _fisica(240)
		Input.action_release(&"andar_frente")
		_check("a pé, pela entrada norte (x = %.1f), o jogador chega ao galpão" % x, j.global_position.z > -3.0,
			"parou em z = %.2f" % j.global_position.z)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _quadros(8)
	for b in p.bots:
		b.liberar(false)
	await _fisica(10)
	var regiao: NavigationRegion3D = p.mapa.regiao
	var galpao := regiao.get_node_or_null("Galpao") as Galpao
	_check("o galpão está no mapa, com o nome Galpao", galpao != null)
	if galpao != null:
		_testa_geometria(galpao)
		_testa_muros(galpao)
		await _testa_janelas(galpao)
		_testa_objetos(galpao)
		_testa_entrada(regiao)
		await _testa_entrada_a_pe(p)

	print("")
	if _falhas == 0:
		print("TESTES DO GALPÃO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

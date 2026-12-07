extends SceneTree
## Teste (headless) do mapa: o .glb carrega com as malhas de cada material, cada uma com o seu material e a colisão certa, o
## chão e as paredes do limite existem, os pontos de nascimento estão livres de peças, e o jogador nasce no PlayerStart, fica
## em pé no chão e o sol faz sombras sem iluminar a arma.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


## A primeira malha cujo nome começa com o prefixo (cada malha se chama "mat_<chave>-<célula>").
func _malha(mapa: MapaArena, prefixo: String) -> MeshInstance3D:
	var achadas := mapa.find_children(prefixo + "*", "MeshInstance3D", true, false)
	if achadas.is_empty():
		return null
	return achadas[0] as MeshInstance3D


## Cabe um jogador (uma cápsula) neste ponto do chão sem bater em nada, a não ser nele mesmo?
func _livre(espaco: PhysicsDirectSpaceState3D, ponto: Vector3, jogador: RID) -> bool:
	var forma := CapsuleShape3D.new()
	forma.radius = 0.35
	forma.height = 1.8
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	consulta.transform = Transform3D(Basis(), ponto + Vector3(0.0, 1.0, 0.0))
	consulta.exclude = [jogador]
	return espaco.intersect_shape(consulta, 1).is_empty()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _fisica(2)

	var mapa: MapaArena = p.mapa
	_check("a cena tem o mapa", mapa != null)
	var malhas: Array = mapa.find_children("mat_*", "MeshInstance3D", true, false)
	var chaves := {}
	for no in malhas:
		chaves[String((no as MeshInstance3D).name).trim_prefix("mat_").split("-")[0]] = true
	_check("o mapa tem malhas dos dez materiais do pacote", chaves.size() == MapaArena.MATERIAIS.size(),
		"%d malhas, %d materiais" % [malhas.size(), chaves.size()])

	var sem_textura := []
	var sem_colisao := []
	var com_colisao_indevida := []
	for no in malhas:
		var malha := no as MeshInstance3D
		var nome := String(malha.name)
		var mat := malha.get_surface_override_material(0) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null or mat.normal_texture == null:
			sem_textura.append(nome)
		var corpos := 0
		for filho in malha.get_children():
			if filho is StaticBody3D:
				corpos += 1
		if nome.begins_with("mat_dec_arrows"):
			if corpos > 0:
				com_colisao_indevida.append(nome)
		elif corpos == 0:
			sem_colisao.append(nome)
	_check("cada malha tem o material com a cor e a normal do pacote", sem_textura.is_empty(), str(sem_textura))
	_check("as malhas do chão e das barreiras têm colisão", sem_colisao.is_empty(), str(sem_colisao))
	_check("as setas do chão (decais) não têm colisão", com_colisao_indevida.is_empty(), str(com_colisao_indevida))

	var mat_a := _malha(mapa, "mat_fabric_a").get_surface_override_material(0) as StandardMaterial3D
	_check("o tecido 01a (sem ORM no pacote) usa rugosidade fixa", mat_a.roughness_texture == null and mat_a.roughness < 1.0)
	var mat_b := _malha(mapa, "mat_con_barrier").get_surface_override_material(0) as StandardMaterial3D
	_check("a barreira de concreto usa o ORM (rugosidade e metal)", mat_b.roughness_texture != null and mat_b.metallic_texture != null and mat_b.ao_texture != null)
	var mat_s := _malha(mapa, "mat_dec_arrows").get_surface_override_material(0) as StandardMaterial3D
	_check("as setas são recortadas pelo alfa", mat_s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	var mat_tecido := _malha(mapa, "mat_fabric_a").get_surface_override_material(0) as StandardMaterial3D
	var mat_chao := _malha(mapa, "mat_floor").get_surface_override_material(0) as StandardMaterial3D
	_check("o tecido vê-se pelos dois lados e sem normal; o chão só pela face de fora, com a normal",
		mat_tecido.cull_mode == BaseMaterial3D.CULL_DISABLED and not mat_tecido.normal_enabled
		and mat_chao.cull_mode == BaseMaterial3D.CULL_BACK and mat_chao.normal_enabled)

	# o chão é um retângulo só, do tamanho do limite: as paredes ficam logo fora dele
	var caixa: AABB = _malha(mapa, "mat_floor").get_aabb()
	var tam_x: float = MapaArena.LIMITE_X.y - MapaArena.LIMITE_X.x
	var tam_z: float = MapaArena.LIMITE_Z.y - MapaArena.LIMITE_Z.x
	_check("o chão cobre o retângulo do limite (%.1f x %.1f m)" % [tam_x, tam_z],
		absf(caixa.size.x - tam_x) < 0.01 and absf(caixa.size.z - tam_z) < 0.01, str(caixa.size))
	var paredes := 0
	for filho in mapa.get_children():
		if filho is StaticBody3D and filho.get_child(0) is CollisionShape3D and (filho.get_child(0).shape is BoxShape3D):
			paredes += 1
	_check("o limite do chão tem quatro paredes invisíveis", paredes == 4, str(paredes))
	var mais_alto := -INF
	for no in malhas:
		mais_alto = maxf(mais_alto, (no as MeshInstance3D).get_aabb().end.y)
	_check("nenhuma peça passa de 6 m de altura", mais_alto < 6.0, "%.2f m" % mais_alto)

	var fora := []
	for time in 2:
		for ponto in MapaArena.nascimentos(time):
			if ponto.x < MapaArena.LIMITE_X.x + 0.5 or ponto.x > MapaArena.LIMITE_X.y - 0.5 \
					or ponto.z < MapaArena.LIMITE_Z.x + 0.5 or ponto.z > MapaArena.LIMITE_Z.y - 0.5:
				fora.append(str(ponto))
	_check("os pontos de nascimento dos dois times ficam dentro do chão", fora.is_empty(), str(fora))
	var j = p.jogador
	var presos := []
	for time in 2:
		for ponto in MapaArena.nascimentos(time):
			if not _livre(p.get_world_3d().direct_space_state, ponto, j.get_rid()):
				presos.append(str(ponto))
	_check("os pontos de nascimento estão livres (sem peça dentro)", presos.is_empty(), str(presos))
	_check("o jogador nasce no PlayerStart", j.position.distance_to(MapaArena.NASCIMENTOS[0][0]) < 1e-3, str(j.position))
	_check("o jogador começa olhando para +X", absf(j.rotation.y - MapaArena.GIRO_AZUL) < 1e-4, str(j.rotation.y))
	await _fisica(120)
	_check("o jogador cai e fica em pé no chão do mapa", j.is_on_floor() and j.global_position.y > -0.05 and j.global_position.y < 1.2,
		"y = %.3f" % j.global_position.y)

	var sol: DirectionalLight3D = null
	for filho in p.get_children():
		if filho is DirectionalLight3D:
			sol = filho
	_check("o sol faz sombras e não ilumina a arma", sol != null and sol.shadow_enabled and (sol.light_cull_mask & Jogador.CAMADA_ARMA) == 0)

	print("")
	if _falhas == 0:
		print("TESTES DO MAPA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

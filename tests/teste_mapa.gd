extends SceneTree
## Teste (headless) do mapa: o .glb carrega com as malhas de cada material, cada uma com o seu material e a colisão, o chão
## e as paredes do limite existem, nenhuma peça afunda nem passa de 3,5 m, as bases são espelhadas, os portões deixam passar
## um jogador, os pontos de nascimento estão livres de peças, o jogador nasce no PlayerStart e fica em pé no chão, o alvo de
## treino é o militar inteiro: fica parado (não atira), cai de lado quando morre e volta depois; e o sol faz sombras sem
## iluminar a arma.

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


## A caixa, no mundo, do militar do jeito que o motor desenha: cada vértice passa pelos ossos (a pose atual) e depois pelo
## transform do esqueleto. A caixa da malha não serve, porque ela está no espaço dos ossos e não diz a altura real.
func _caixa_do_militar(raiz: Node3D) -> AABB:
	if raiz == null:
		return AABB()
	var baixo := Vector3(INF, INF, INF)
	var alto := Vector3(-INF, -INF, -INF)
	for no in raiz.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		if malha.mesh == null:
			continue
		var esqueleto := malha.get_node_or_null(malha.skeleton) as Skeleton3D
		for s in malha.mesh.get_surface_count():
			var dados := malha.mesh.surface_get_arrays(s)
			var vertices: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
			if esqueleto == null or malha.skin == null:
				for v in vertices:
					var p := malha.global_transform * v
					baixo = baixo.min(p)
					alto = alto.max(p)
				continue
			var ossos: PackedInt32Array = dados[Mesh.ARRAY_BONES]
			var pesos: PackedFloat32Array = dados[Mesh.ARRAY_WEIGHTS]
			var poses: Array[Transform3D] = []
			for i in malha.skin.get_bind_count():
				poses.append(esqueleto.get_bone_global_pose(esqueleto.find_bone(malha.skin.get_bind_name(i))) * malha.skin.get_bind_pose(i))
			for i in vertices.size():
				var p := Vector3.ZERO
				for k in 4:
					var w := pesos[i * 4 + k]
					if w > 0.0:
						p += w * (poses[ossos[i * 4 + k]] * vertices[i])
				var mundo := esqueleto.global_transform * p
				baixo = baixo.min(mundo)
				alto = alto.max(mundo)
	return AABB(baixo, alto - baixo)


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
	_check("o mapa tem malhas dos %d materiais do pacote" % MapaArena.MATERIAIS.size(),
		chaves.size() == MapaArena.MATERIAIS.size(), "%d malhas, %d materiais" % [malhas.size(), chaves.size()])

	var sem_textura := []
	var sem_colisao := []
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
		if corpos == 0:
			sem_colisao.append(nome)
	_check("cada malha tem o material com a cor e a normal do pacote", sem_textura.is_empty(), str(sem_textura))
	_check("todas as malhas (chão, paredes, barreiras e alvos) têm colisão", sem_colisao.is_empty(), str(sem_colisao))

	var mat_a := _malha(mapa, "mat_fabric_a").get_surface_override_material(0) as StandardMaterial3D
	_check("o tecido 01a (sem ORM no pacote) usa rugosidade fixa", mat_a.roughness_texture == null and mat_a.roughness < 1.0)
	var mat_b := _malha(mapa, "mat_con_barrier").get_surface_override_material(0) as StandardMaterial3D
	_check("a barreira de concreto usa o ORM (rugosidade e metal)",
		mat_b.roughness_texture != null and mat_b.metallic_texture != null and mat_b.ao_texture != null)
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
	var mais_baixo := INF
	for no in malhas:
		var caixa_peca: AABB = (no as MeshInstance3D).get_aabb()
		mais_alto = maxf(mais_alto, caixa_peca.end.y)
		mais_baixo = minf(mais_baixo, caixa_peca.position.y)
	_check("nenhuma peça passa de 3,5 m de altura (o contorno e as paredes têm 3 m)", mais_alto < 3.5, "%.2f m" % mais_alto)
	_check("nenhuma peça afunda no chão (as bases encostam em y = 0)", mais_baixo > -0.02, "%.3f m" % mais_baixo)

	# as bases são espelhadas: cada ponto do laranja fica a 25 m do ponto do azul (x), com o mesmo z
	var espelho := true
	for i in MapaArena.NASCIMENTOS[0].size():
		var azul: Vector3 = MapaArena.NASCIMENTOS[0][i]
		var laranja: Vector3 = MapaArena.NASCIMENTOS[1][i]
		if absf(laranja.x - (25.0 - azul.x)) > 1e-3 or absf(laranja.z - azul.z) > 1e-3:
			espelho = false
	_check("as bases são espelhadas (o laranja nasce em x = 25 - x do azul, com o mesmo z)", espelho)

	var fora := []
	for time in 2:
		for ponto in MapaArena.nascimentos(time):
			if ponto.x < MapaArena.LIMITE_X.x + 0.5 or ponto.x > MapaArena.LIMITE_X.y - 0.5 \
					or ponto.z < MapaArena.LIMITE_Z.x + 0.5 or ponto.z > MapaArena.LIMITE_Z.y - 0.5:
				fora.append(str(ponto))
	_check("os pontos de nascimento dos dois times ficam dentro do chão", fora.is_empty(), str(fora))
	var j = p.jogador
	var espaco: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var presos := []
	for time in 2:
		for ponto in MapaArena.nascimentos(time):
			if not _livre(espaco, ponto, j.get_rid()):
				presos.append(str(ponto))
	_check("os pontos de nascimento estão livres (sem peça dentro)", presos.is_empty(), str(presos))

	# os portões da base azul (o do norte, em z = -8,25, e o do meio, em z = 0) deixam passar: o vão está livre, e também
	# um pouco depois dele, do lado de fora da base
	var portoes_travados := []
	for z in [-8.25, 0.0]:
		for x in [2.5, 3.3]:
			if not _livre(espaco, Vector3(x, 0.0, z), j.get_rid()):
				portoes_travados.append("(%.1f, %.2f)" % [x, z])
	_check("os portões da base azul deixam passar um jogador", portoes_travados.is_empty(), str(portoes_travados))

	_check("o jogador nasce no PlayerStart", j.position.distance_to(MapaArena.NASCIMENTOS[0][0]) < 1e-3, str(j.position))
	_check("o jogador começa olhando para +X", absf(j.rotation.y - MapaArena.GIRO_AZUL) < 1e-4, str(j.rotation.y))
	await _fisica(120)
	_check("o jogador cai e fica em pé no chão do mapa", j.is_on_floor() and j.global_position.y > -0.05 and j.global_position.y < 1.2,
		"y = %.3f" % j.global_position.y)

	# o alvo de treino: um bot parado na faixa do meio, fora da partida. Não anda, não reage a tiro nem atira; quando morre,
	# cai e volta no mesmo lugar depois de um tempo
	var alvo: Bot = p.alvo_treino
	var posicao_treino: Vector3 = p.get_script().get_script_constant_map()["POSICAO_ALVO_TREINO"]
	_check("o alvo de treino é um bot parado no lugar dele, livre de peças",
		alvo != null and alvo.de_treino and alvo.global_position.distance_to(posicao_treino) < 0.02
		and _livre(espaco, alvo.global_position, alvo.get_rid()), "sem alvo" if alvo == null else str(alvo.global_position))
	# o corpo do alvo é o militar inteiro (sem a cápsula), de 1,80 m, de pé no chão e centrado sobre o alvo
	var militar: Node3D = alvo.corpo.get_node_or_null("Militar") as Node3D
	_check("o alvo de treino tem o militar inteiro no lugar da cápsula", alvo.corpo.mesh == null and militar != null)
	if militar != null:
		var caixa_militar := _caixa_do_militar(militar)
		var centro := caixa_militar.get_center()
		_check("o militar tem 1,80 m, com os pés no chão e o centro sobre o alvo",
			absf(caixa_militar.size.y - 1.8) < 0.02 and absf(caixa_militar.position.y) < 0.02
			and absf(centro.x - alvo.global_position.x) < 0.02 and absf(centro.z - alvo.global_position.z) < 0.02,
			"altura %.3f m, pés em %.3f m" % [caixa_militar.size.y, caixa_militar.position.y])
	var tiros := [0]
	alvo.disparou.connect(func(_evento): tiros[0] += 1)
	alvo.tomar_dano(20.0, false, j, "Pistola")
	await _fisica(60)
	_check("o alvo de treino leva o tiro, fica no lugar e não atira de volta",
		alvo.vida < Combatente.VIDA_MAXIMA and alvo.estado == Bot.Estado.PARADO and tiros[0] == 0
		and alvo.global_position.distance_to(posicao_treino) < 0.02, "vida %.0f, tiros %d" % [alvo.vida, tiros[0]])
	# o tiro que não mata só dá a reação, que dura uns 0,7 s e não derruba o alvo: depois disso ele está de pé e pode levar bala
	await _fisica(200)
	_check("o alvo de treino reage ao tiro sem cair, volta de pé e com a colisão ligada",
		alvo.vivo and alvo._fase == Bot.Fase.NADA and not alvo._colisor.disabled, "fase %d" % alvo._fase)
	# uma bala de verdade (a da arma do jogador) também acerta o alvo: o caminho é o mesmo dos outros combatentes
	var vida_antes: float = alvo.vida
	var olho_jogador: Vector3 = j.global_position + Vector3(0.0, 1.6, 0.0)
	var direcao_tiro: Vector3 = (alvo.global_position + Vector3(0.0, 0.9, 0.0) - olho_jogador).normalized()
	Projeteis.lancar(j, olho_jogador, direcao_tiro, j.arma)
	await _fisica(60)
	_check("uma bala do jogador acerta o alvo de treino e tira vida",
		alvo.vida < vida_antes and alvo.vivo, "vida %.0f -> %.0f" % [vida_antes, alvo.vida])
	alvo.tomar_dano(100.0, true, j, "SCAR-H")
	_check("o alvo de treino cai quando morre", not alvo.vivo)
	# caído (o tiro na cabeça dá o agachado), o militar fica deitado no chão: encosta nele sem afundar, e fica lá até o fim
	await _fisica(120)
	_check("o alvo de treino fica caído no último quadro da queda", alvo._fase == Bot.Fase.MORTO)
	var deitado := _caixa_do_militar(militar)
	_check("o militar caído fica deitado no chão, sem afundar",
		absf(deitado.position.y) < 0.03 and maxf(deitado.size.x, deitado.size.z) > 1.6 and deitado.size.y < 1.0,
		"y mínimo %.3f m, comprimento %.2f m, altura %.2f m" % [deitado.position.y, deitado.size.x, deitado.size.y])
	await _fisica(int(Bot.TEMPO_PARA_VOLTAR * 60.0) + 30)
	_check("o alvo de treino volta no mesmo lugar, com a vida cheia",
		alvo.vivo and alvo.vida == Combatente.VIDA_MAXIMA and alvo.global_position.distance_to(posicao_treino) < 0.02,
		"vivo %s, vida %.0f" % [alvo.vivo, alvo.vida])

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

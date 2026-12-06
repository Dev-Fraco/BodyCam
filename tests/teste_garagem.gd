extends SceneTree

## Teste (headless) da garagem: o modelo e as marcas que o Blender põe (colisão, teto e luzes), a colisão de cada peça,
## as luzes sem sombra, os nascimentos dentro da garagem (piso embaixo e teto em cima), a malha de navegação, o galpão
## como lugar do eco e a ausência do campo antigo (sem arbustos, sem céu, sem chuva e sem sol).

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


## Quantos nós de uma classe há na árvore, e (se o prefixo não for vazio) só os que têm esse começo de nome.
func _contar(no: Node, classe: String, prefixo: String = "") -> int:
	var n := 1 if no.is_class(classe) and (prefixo == "" or String(no.name).begins_with(prefixo)) else 0
	for filho in no.get_children():
		n += _contar(filho, classe, prefixo)
	return n


func _malhas(no: Node, acumulado: Array) -> void:
	if no is MeshInstance3D:
		acumulado.append(no)
	for filho in no.get_children():
		_malhas(filho, acumulado)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _quadros(8)
	p.jogador.dinheiro = 5000
	for b in p.bots:
		b.liberar(false)
	await _fisica(5)
	_testa_modelo(p)
	_testa_colisao(p)
	_testa_luzes(p)
	_testa_nascimentos(p)
	_testa_lugar(p)
	_testa_sem_campo(p)

	print("")
	if _falhas == 0:
		print("TESTES DA GARAGEM PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## O modelo é o GLB de tools/montar_garagem.py: 130 malhas, com as marcas que o jogo lê e a sala do tamanho medido.
func _testa_modelo(p) -> void:
	var modelo: Node3D = p.mapa.modelo
	var malhas: Array = []
	_malhas(modelo, malhas)
	_check("o modelo da garagem tem as 130 malhas do OBJ", malhas.size() == 130, str(malhas.size()))
	var colisoes := _contar(modelo, "MeshInstance3D", "colisao_")
	_check("17 peças pedem colisão (piso, paredes, colunas, pilha de pneus, escada e caixas)", colisoes == 17, str(colisoes))
	_check("2 lajes de teto, marcadas como teto_", _contar(modelo, "MeshInstance3D", "teto_") == 2)
	_check("20 faixas de luz, marcadas como luz_", _contar(modelo, "MeshInstance3D", "luz_") == 20)
	for mi in malhas:
		if String(mi.name).begins_with("colisao_Cube"):
			var tamanho: Vector3 = (mi as MeshInstance3D).get_aabb().size
			_check("as paredes formam uma sala de 46,9 × 53,7 m", absf(tamanho.x - 46.9) < 0.1 and absf(tamanho.z - 53.7) < 0.1,
				"%.2f × %.2f m" % [tamanho.x, tamanho.z])
			break


## Colisão: cada peça marcada pede um corpo sob a região de navegação (que a malha usa); o teto tem corpo à parte.
func _testa_colisao(p) -> void:
	var mapa: Mapa = p.mapa
	var sob_regiao := _contar(mapa.regiao, "StaticBody3D")
	var no_mapa := 0
	for filho in mapa.get_children():
		if filho is StaticBody3D:
			no_mapa += 1
	_check("17 corpos de colisão sob a região de navegação", sob_regiao == 17, str(sob_regiao))
	_check("o teto tem 2 corpos de colisão fora da região (o eco mede o galpão por eles)", no_mapa == 2, str(no_mapa))
	var espaco: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var mascara := Balistica.CAMADA_MUNDO
	var acima := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, 0), Vector3(0, 20, 0), mascara))
	_check("o raio para cima bate no teto, a cerca de 6,6 m", not acima.is_empty() and absf(acima["position"].y - 6.58) < 0.1,
		"" if acima.is_empty() else "%.2f m" % acima["position"].y)
	var abaixo := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, 0), Vector3(0, -5, 0), mascara))
	_check("o raio para baixo bate no piso, a 0,03 m", not abaixo.is_empty() and absf(abaixo["position"].y - 0.027) < 0.05,
		"" if abaixo.is_empty() else "%.3f m" % abaixo["position"].y)


## Luzes: um foco de cena por faixa, sem sombra, na altura do teto; não há sol. (Iluminacao e teste_iluminacao cobrem o resto.)
func _testa_luzes(p) -> void:
	var focos: Array = p.mapa.find_children("*", "SpotLight3D", false, false)
	_check("um foco de cena por faixa de luz (52: 20 do modelo e 32 copiados para o sul)", focos.size() == 52, str(focos.size()))
	var com_sombra := 0
	var fora_da_faixa := 0
	for l in focos:
		var luz := l as SpotLight3D
		if luz.shadow_enabled:
			com_sombra += 1
		if luz.global_position.y < 3.5 or luz.global_position.y > 4.6:
			fora_da_faixa += 1
	_check("os focos não projetam sombra (20 mapas de sombra pesariam no celular)", com_sombra == 0, str(com_sombra))
	_check("os focos ficam na altura da faixa de teto (entre 3,5 e 4,6 m)", fora_da_faixa == 0, str(fora_da_faixa))
	var sois: int = p.find_children("*", "DirectionalLight3D", true, false).size()
	_check("não há sol na cena", sois == 0, str(sois))


## Nascimentos: dentro das paredes, com o piso embaixo e o teto em cima, e sobre a malha de navegação, que os liga pelo
## meio da garagem (o caminho do azul ao laranja tem a distância da linha reta, sem dar volta nas colunas).
func _testa_nascimentos(p) -> void:
	var mapa: Mapa = p.mapa
	var espaco: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var nascimentos: Array[Vector3] = []
	nascimentos.append_array(mapa.nascimento_azul)
	nascimentos.append_array(mapa.nascimento_laranja)
	var fora: Array = []
	var sem_piso: Array = []
	var sem_teto: Array = []
	for ponto in nascimentos:
		if absf(ponto.x) > 23.44 - 1.0 or absf(ponto.z) > 26.87 - 1.0:
			fora.append(ponto)
		var de_cima := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(ponto + Vector3(0, 1.5, 0),
			ponto + Vector3(0, -5, 0), Balistica.CAMADA_MUNDO))
		if de_cima.is_empty() or absf(de_cima["position"].y - 0.027) > 0.05:
			sem_piso.append(ponto)
		var de_baixo := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(ponto + Vector3(0, 1.5, 0),
			ponto + Vector3(0, 20, 0), Balistica.CAMADA_MUNDO))
		if de_baixo.is_empty() or de_baixo["position"].y < 6.4:
			sem_teto.append(ponto)
	_check("os dez nascimentos (cinco azuis e cinco laranjas) estão dentro das paredes", fora.is_empty(), str(fora))
	_check("cada nascimento tem o piso embaixo (y ≈ 0,03)", sem_piso.is_empty(), str(sem_piso))
	_check("cada nascimento tem o teto em cima (6,4 m ou mais)", sem_teto.is_empty(), str(sem_teto))

	var nav: RID = mapa.regiao.get_navigation_map()
	var pontos: Array[Vector3] = nascimentos.duplicate()
	pontos.append_array(mapa.pontos_patrulha)
	var nav_fora: Array = []
	for ponto in pontos:
		var perto: Vector3 = NavigationServer3D.map_get_closest_point(nav, ponto)
		if Vector2(perto.x, perto.z).distance_to(Vector2(ponto.x, ponto.z)) > 0.3 or perto.y > 1.0:
			nav_fora.append(ponto)
	_check("nascimentos e pontos de patrulha estão sobre a malha de navegação", nav_fora.is_empty(), str(nav_fora))
	var caminho: PackedVector3Array = NavigationServer3D.map_get_path(nav, mapa.nascimento_azul[0],
		mapa.nascimento_laranja[0], true)
	var comprimento := 0.0
	for i in range(1, caminho.size()):
		comprimento += caminho[i - 1].distance_to(caminho[i])
	_check("o caminho do azul ao laranja segue a reta de 36 m (sem dar volta)", caminho.size() >= 2
		and comprimento >= 35.9 and comprimento <= 40.0, "%.1f m" % comprimento)


## O galpão é o lugar do eco: teto e paredes longe, nada de casa nem de corredor (e nenhum arbusto).
func _testa_lugar(p) -> void:
	var espaco: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var vazio := PackedVector3Array()
	var lugares := {
		"centro": Vector3(0.0, 1.5, 0.0),
		"nascimento azul": p.mapa.nascimento_azul[0] + Vector3(0.0, 1.5, 0.0),
		"nascimento laranja": p.mapa.nascimento_laranja[0] + Vector3(0.0, 1.5, 0.0),
	}
	for nome in lugares:
		var perfil := String(Eco.analisar_ambiente(espaco, lugares[nome], vazio)["perfil"])
		_check("o perfil de acústica de %s é galpão" % nome, perfil == "galpao", perfil)


## O campo antigo saiu: nada de arbustos, céu, chuva, sol nem névoa.
func _testa_sem_campo(p) -> void:
	_check("o mapa não tem arbustos (o campo saiu)", p.mapa.get("arbustos") == null)
	_check("não há nó de chuva na cena", p.get_node_or_null("Chuva") == null)
	var ambientes: Array = p.find_children("*", "WorldEnvironment", true, false)
	var env: Environment = (ambientes[0] as WorldEnvironment).environment if ambientes.size() > 0 else null
	_check("o fundo é uma cor, sem céu HDRI", env != null and env.background_mode == Environment.BG_COLOR)
	_check("sem névoa (a garagem é fechada)", env != null and not env.fog_enabled)

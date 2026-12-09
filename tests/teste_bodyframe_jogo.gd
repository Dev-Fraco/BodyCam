extends SceneTree
## Teste (headless) da ligação do BODYFRAME REALISM SHADER no jogo: a cena da linha de frente monta o controlador, o
## mapa recebe os materiais, a poeira fica no ar, e a bala que termina na parede ou no chão deixa a marca. Com
## bodyframe_realismo desligado, a cena sobe como antes, sem o controlador.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


## Quantas superfícies de malha em `raiz` (e nos filhos) usam o material do pacote.
func _superficies_com_shader(raiz: Node) -> int:
	var total := 0
	for no in raiz.find_children("*", "MeshInstance3D", true, false):
		var m := no as MeshInstance3D
		if m.material_override is ShaderMaterial and (m.material_override as ShaderMaterial).shader != null \
				and (m.material_override as ShaderMaterial).shader.resource_path.ends_with("superficie_bodyframe.gdshader"):
			total += 1
			continue
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_surface_override_material(s)
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null \
					and (mat as ShaderMaterial).shader.resource_path.ends_with("superficie_bodyframe.gdshader"):
				total += 1
	return total


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/linha_de_frente.tscn")

	# 1. com o interruptor ligado (padrão): o controlador existe, o mapa recebe o material e a poeira entra
	var p = cena.instantiate()
	root.add_child(p)
	await physics_frame
	await physics_frame
	_check("a cena da linha de frente monta o controlador", p.realismo != null)
	_check("o controlador é filho da cena principal", p.realismo != null and p.realismo.get_parent() == p)
	_check("o mapa tem superfícies com o material do pacote", _superficies_com_shader(p.mapa) > 0,
		str(_superficies_com_shader(p.mapa)))
	_check("a poeira ambiente está em uso", p.realismo != null and p.realismo.poeira.em_uso())

	# 1b. as tábuas do chão (um MultiMesh marcado) recebem o material, e o raio de bala no chão da trincheira para no topo
	# delas (y = -0,8 de fundo + 0,0527 de espessura), não no chão escondido embaixo
	var tabuas := p.mapa.find_child("Malhas_tabuas", true, false) as MultiMeshInstance3D
	_check("as tábuas do chão recebem o material do pacote", tabuas != null and tabuas.material_override is ShaderMaterial)
	var espaco: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var hit: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(-22.0, 4.0, -15.0), Vector3(-22.0, -5.0, -15.0)))
	var y_hit: float = (hit["position"] as Vector3).y if hit.has("position") else -99.0
	_check("o raio de bala no chão da trincheira para no topo da tábua", absf(y_hit - (-0.8 + 0.0527)) < 0.002, str(y_hit))
	_check("a gradação fica nos padrões do pacote (saturação e contraste)",
		p.realismo != null and absf(p.realismo.grade.saturacao - 0.96) < 0.001)

	# 2. a bala que termina no chão ou na parede registra a marca no ponto do impacto
	var gerenciador := Projeteis.da_cena(p.jogador)
	var antes: int = p.realismo.dano.quantidade_impactos()
	gerenciador.impacto.emit(Vector3(-22.0, -0.8, -15.0), Vector3.UP, null)
	var depois: int = p.realismo.dano.quantidade_impactos()
	_check("impacto na parede ou no chão registra uma marca", depois == antes + 1, "%d -> %d" % [antes, depois])

	# 3. a bala que acerta combatente não deixa marca de parede (o alvo de treino é um Bot, ou seja, Combatente)
	var alvo: Combatente = p.alvo_treino
	gerenciador.impacto.emit(alvo.global_position, Vector3.UP, alvo)
	_check("impacto em combatente não registra marca de parede", p.realismo.dano.quantidade_impactos() == depois)

	# 4. a marca tem que cair no mapa, no ponto do impacto (o chão da trincheira fica perto de y = -0.8)
	var parametros: Dictionary = p.realismo.dano.parametros_impactos()
	var pontos: Array = parametros.get("bf_impactos", [])
	var n: int = parametros.get("bf_impactos_n", 0)
	var ultimo: Vector4 = pontos[n - 1] if n > 0 else Vector4()
	_check("a marca guarda o ponto do impacto", absf(ultimo.x + 22.0) < 0.001 and absf(ultimo.y + 0.8) < 0.001,
		str(ultimo))

	p.free()
	await process_frame

	# 5. com o interruptor desligado, a cena sobe sem o controlador
	var sem = cena.instantiate()
	sem.bodyframe_realismo = false
	root.add_child(sem)
	await physics_frame
	_check("com bodyframe_realismo desligado, não há controlador", sem.realismo == null)
	_check("com bodyframe_realismo desligado, o mapa fica sem material do pacote",
		_superficies_com_shader(sem.mapa) == 0)
	sem.free()
	await process_frame

	# 6. a arena (principal.tscn) fica como está: ela tem os próprios materiais, e o pacote não os troca
	var arena = (load("res://scenes/principal.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	await physics_frame
	_check("a arena não recebe o controlador do pacote", arena.realismo == null)
	_check("a arena mantém os materiais dela (nenhum material do pacote)", _superficies_com_shader(arena.mapa) == 0)
	arena.free()
	await process_frame

	quit(1 if _falhas > 0 else 0)

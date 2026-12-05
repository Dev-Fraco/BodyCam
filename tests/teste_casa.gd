extends SceneTree
## Teste (headless) da casa modular e do campo: os cômodos têm portas abertas, cada janela é uma vidraça que quebra com
## tiro (a bala atravessa e segue), os cômodos se ligam pelo navmesh, a recarga tem progresso e o campo tem grama e arbustos.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


## Quantos nós da árvore são do tipo (uma classe do projeto ou nativa).
func _contar(no: Node, tipo: Variant) -> int:
	var total := 1 if is_instance_of(no, tipo) else 0
	for filho in no.get_children():
		total += _contar(filho, tipo)
	return total


## Quantas dobradiças (das portas) estão giradas: a folha aberta fica a 90° do batente.
func _portas_abertas(no: Node) -> int:
	var total := 0
	for d in no.find_children("Dobradica", "", true, false):
		if absf((d as Node3D).rotation.y) > 1.0:
			total += 1
	return total


func _janela_em(casa: Node3D, centro: Vector3) -> Vidro:
	for v in _nos(casa, Vidro):
		if (v as Node3D).global_position.is_equal_approx(centro):
			return v
	return null


func _nos(no: Node, tipo: Variant) -> Array:
	var achados: Array = []
	if is_instance_of(no, tipo):
		achados.append(no)
	for filho in no.get_children():
		achados.append_array(_nos(filho, tipo))
	return achados


func _run() -> void:
	await process_frame
	var mapa := Mapa.new()
	root.add_child(mapa)
	mapa.construir()
	await _fisica(10)

	var casa: Node3D = mapa.regiao.get_node_or_null("Casa")
	_check("a casa está no mapa, com o nome Casa", casa != null)
	if casa == null:
		quit(1)
		return
	_check("a casa tem 11 janelas, todas de vidraça que quebra", _contar(casa, Vidro) == 11, str(_contar(casa, Vidro)))
	_check("as 8 portas estão abertas (a folha girada 90° na dobradiça)", _portas_abertas(casa) == 8, str(_portas_abertas(casa)))
	_check("a casa tem 25 peças de mobília do kit", casa.find_children("Movel_*", "", false, false).size() == 25,
		str(casa.find_children("Movel_*", "", false, false).size()))
	_check("a casa tem piso (malha e colisão) e teto", casa.get_node_or_null("Piso") != null and casa.get_node_or_null("Teto") != null
		and casa.get_node_or_null("ColisorPiso") != null and casa.get_node_or_null("ColisorTeto") != null)
	_check("as paredes, as folhas e as janelas têm colisão (mais de 60 corpos)", _contar(casa, StaticBody3D) >= 60,
		str(_contar(casa, StaticBody3D)))

	# os cômodos se ligam: do corredor (no meio) a cada um, pelas portas, sobre o navmesh (o bake só vale depois de o mapa
	# de navegação sincronizar)
	var nav: RID = mapa.regiao.get_navigation_map()
	NavigationServer3D.map_force_update(nav)
	await _fisica(3)
	var corredor := Vector3(0.0, 0.0, 1.0)
	var comodos := {"sala": Vector3(-4.0, 0.0, -3.0), "cozinha": Vector3(-3.0, 0.0, 5.0), "banheiro": Vector3(0.0, 0.0, -6.0),
		"quarto": Vector3(5.0, 0.0, -3.0), "escritorio": Vector3(5.0, 0.0, 4.5)}
	var sem_caminho: Array = []
	for nome in comodos:
		var alvo: Vector3 = comodos[nome]
		var caminho: PackedVector3Array = NavigationServer3D.map_get_path(nav, corredor, alvo, true)
		if caminho.is_empty() or Vector2(caminho[caminho.size() - 1].x, caminho[caminho.size() - 1].z).distance_to(Vector2(alvo.x, alvo.z)) > 0.5:
			sem_caminho.append(nome)
	_check("do corredor dá para chegar à sala, à cozinha, ao banheiro, ao quarto e ao escritório", sem_caminho.is_empty(), str(sem_caminho))

	# a janela do quarto (norte): inteira no início; a bala a quebra, atravessa e para no muro de fora
	var janela := _janela_em(casa, Vector3(3.0, 0.9, -7.0))
	_check("a janela do quarto (norte) é encontrada e está inteira", janela != null and not janela.quebrado)
	if janela == null:
		quit(1)
		return
	var espaco := mapa.get_world_3d().direct_space_state
	var bala := Projetil.new(Vector3(3.0, 1.5, -4.0), Vector3(0.0, 0.0, -350.0), 0.0, null, 34.0, "Glock")
	var r := {}
	var passos := 0
	while r.is_empty() and passos < 400:
		r = bala.avancar(0.01, espaco)
		passos += 1
	_check("a bala quebra a janela", janela.quebrado)
	_check("a bala atravessa a janela e para do outro lado (no muro de fora)",
		not r.is_empty() and bool(r["acertou"]) and (r["ponto"] as Vector3).z < -8.0, str(r.get("ponto", "")))
	_check("a bala perde velocidade ao atravessar a vidraça", bala.velocidade.length() < 350.0, str(bala.velocidade.length()))

	# recarga: o progresso vai de 0 a 1 durante a troca do pente
	var arma := Arma.new(&"glock")
	_check("sem recarga, o progresso é zero", arma.progresso_recarga(0.0) == 0.0)
	arma.registrar_tiro(0.0)
	arma.iniciar_recarga(1.0)
	# a Glock recarrega em 2,2 s (CATALOGO de Arma)
	_check("no meio da recarga, o progresso é 0,5", is_equal_approx(arma.progresso_recarga(1.0 + 1.1), 0.5),
		str(arma.progresso_recarga(2.1)))
	_check("no fim da recarga, o progresso é 1", is_equal_approx(arma.progresso_recarga(1.0 + 2.2), 1.0))

	# o chão: grama por todo o terreno (fora da casa) e arbustos espalhados
	var laminas := 0
	var arbustos := 0
	for no in mapa.get_children():
		if no is Grama:
			laminas += (no as Grama).quantidade()
		if no is Vegetacao:
			for mmi in no.get_children():
				if mmi is MultiMeshInstance3D:
					arbustos += (mmi as MultiMeshInstance3D).multimesh.instance_count
	_check("o campo tem grama por todo o terreno (mais de 6 mil laminas)", laminas > 6000, str(laminas))
	_check("há arbustos espalhados pelo campo (mais de 30)", arbustos > 30, str(arbustos))

	print("")
	if _falhas == 0:
		print("TESTES DA CASA MODULAR PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

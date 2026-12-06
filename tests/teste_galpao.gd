extends SceneTree
## Teste (headless) do galpão do canto sudeste. Cinco partes:
##  1. dados: o JSON do Blender bate com o Godot (pegada, sol, contagens e os grupos da malha);
##  2. passagem: os grupos sólidos têm colisão e o vidro e a claraboia não têm. A porta sul e a janela leste deixam
##     passar o raio; a parede fechada e a parede oeste inteira seguram. A passagem oeste fica aberta;
##  3. sol: cada amostra do piso que o Blender marcou como sol não tem nada do galpão no caminho até o sol, e cada uma
##     marcada como sombra tem. Só conta o que bate no galpão: a barreira invisível da borda não projeta sombra;
##  4. objetos e decalques: cada objeto real tem o tamanho medido e colisão; cada decalque está virado para fora da parede;
##  5. mapa: o piso do galpão é plano, a vegetação não entra nele, nenhum ponto de patrulha cai dentro e o sol do principal
##     é o do galpão. Os valores entre colchetes são os que o teste obteve.

var _falhas := 0

const GRUPOS_SOLIDOS := ["piso", "parede_externa", "parede_destruida", "divisoria", "teto", "pilar", "container", "madeira",
		"entulho", "porta"]
const GRUPOS_VAZADOS := ["vidro", "claraboia"]


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _ler_json() -> Dictionary:
	var dados = JSON.parse_string(FileAccess.get_file_as_string("res://assets/modelos/galpao/galpao.json"))
	return dados if dados is Dictionary else {}


## O raio de 'de' até 'para' bateu em algo do galpão? Quem bate fora dele (a barreira da borda, o terreno) não conta.
func _bate_no_galpao(espaco: PhysicsDirectSpaceState3D, galpao: Galpao, de: Vector3, para: Vector3) -> bool:
	var hit := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, para))
	return not hit.is_empty() and galpao.is_ancestor_of(hit["collider"])


func _tem_corpo(mi: MeshInstance3D) -> bool:
	for filho in mi.get_children():
		if filho is StaticBody3D:
			return true
	return false


func _run() -> void:
	await process_frame
	var dados := _ler_json()
	_check("dados: o JSON do galpão abriu", not dados.is_empty())
	if dados.is_empty():
		quit(1)
		return

	# 1. dados
	var p: Array = dados["pegada"]
	var pegada := Rect2(float(p[0]), float(p[1]), float(p[2]) - float(p[0]), float(p[3]) - float(p[1]))
	_check("dados: a pegada do JSON é a do Galpao", pegada.is_equal_approx(Galpao.PEGADA), str(pegada))
	var sol_json := _v3(dados["sol"])
	_check("dados: o sol do Godot é o do Blender", Galpao.direcao_do_sol().distance_to(sol_json) < 0.001,
		"%.4f" % Galpao.direcao_do_sol().distance_to(sol_json))
	var fracao := float(dados["luz"]["fracao_sol"])
	_check("dados: o sol alcança uma parte do piso (nem nada, nem tudo)", fracao > 0.03 and fracao < 0.3,
		"%.1f%%" % (100.0 * fracao))
	_check("dados: %d objetos reais, %d decalques, %d feixes" % [dados["props"].size(), dados["decalques"].size(),
		dados["feixes"].size()], dados["props"].size() >= 12 and dados["decalques"].size() >= 12
		and dados["feixes"].size() == 7)

	var mapa := Mapa.new()
	root.add_child(mapa)
	mapa.construir()
	await _fisica(3)
	var galpao: Galpao = mapa.galpao
	_check("mapa: o galpão está montado", galpao != null and galpao.get_child_count() >= 3)

	# grupos da malha: todos os do Blender viram nós, sólidos com colisão e vazados sem
	var nos := {}
	for mi in Galpao._malhas(galpao):
		nos[mi.name] = mi
	var faltam := []
	for g in GRUPOS_SOLIDOS + GRUPOS_VAZADOS:
		if not nos.has(g):
			faltam.append(g)
	_check("malha: os %d grupos do Blender estão no Godot" % (GRUPOS_SOLIDOS.size() + GRUPOS_VAZADOS.size()),
		faltam.is_empty(), str(faltam))

	# 2. passagem
	var sem_colisao_certa := true
	for g in GRUPOS_SOLIDOS:
		if nos.has(g) and not _tem_corpo(nos[g]):
			sem_colisao_certa = false
	for g in GRUPOS_VAZADOS:
		if nos.has(g) and _tem_corpo(nos[g]):
			sem_colisao_certa = false
	_check("passagem: os sólidos têm colisão e o vidro e a claraboia não têm", sem_colisao_certa)
	var espaco := galpao.get_world_3d().direct_space_state
	_check("passagem: a porta sul deixa passar (y = 1 m, do lado de fora ao de dentro)",
		not _bate_no_galpao(espaco, galpao, Vector3(20.8, 1.0, 16.6), Vector3(20.8, 1.0, 14.0)))
	_check("passagem: a parede sul fechada segura (o controle da porta)",
		_bate_no_galpao(espaco, galpao, Vector3(16.0, 1.0, 16.6), Vector3(16.0, 1.0, 14.0)))
	_check("passagem: a parede oeste destruída deixa passar pela abertura grande (y = 1 m, z = 8 m)",
		not _bate_no_galpao(espaco, galpao, Vector3(10.0, 1.0, 8.0), Vector3(16.0, 1.0, 8.0)))
	_check("passagem: a parede oeste fechada segura (controle, z = 12 m)",
		_bate_no_galpao(espaco, galpao, Vector3(10.0, 1.0, 12.0), Vector3(16.0, 1.0, 12.0)))
	_check("passagem: a janela leste deixa passar (y = 2 m)",
		not _bate_no_galpao(espaco, galpao, Vector3(25.0, 2.0, 9.2), Vector3(29.0, 2.0, 9.2)))
	_check("passagem: a parede leste acima da janela segura (controle, y = 3,5 m)",
		_bate_no_galpao(espaco, galpao, Vector3(25.0, 3.5, 9.2), Vector3(29.0, 3.5, 9.2)))

	# 3. sol: as amostras do Blender contra os raios do Godot
	var sol := Galpao.direcao_do_sol()
	var erros := 0
	var amostras: Array = dados["amostras"]
	for a in amostras:
		var de := Vector3(float(a[0]), 0.06, float(a[1]))
		var bate := _bate_no_galpao(espaco, galpao, de, de + sol * 80.0)
		var sol_no_piso := int(a[2]) == 1
		if bate == sol_no_piso:
			erros += 1
	_check("sol: as %d amostras do piso batem com os raios do Godot" % amostras.size(), erros <= 2,
		"%d divergem" % erros)

	# 4. objetos e decalques
	var objetos := galpao.get_node("Objetos")
	_check("objetos: um corpo por objeto real do JSON", objetos.get_child_count() == dados["props"].size(),
		"%d de %d" % [objetos.get_child_count(), dados["props"].size()])
	var pior := 0.0
	var colisores_certos := 0
	for i in objetos.get_child_count():
		var corpo: StaticBody3D = objetos.get_child(i)
		var info: Dictionary = dados["props"][i]
		var esperado := _v3(info["caixa"]["tamanho"])
		var forma := (corpo.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if forma != null and forma.size.distance_to(esperado) < 0.001:
			colisores_certos += 1
		var modelo: Node3D = corpo.get_child(1)
		var acumulado := AABB()
		var primeira := true
		for mi in Galpao._malhas(modelo):
			var t := modelo.global_transform.affine_inverse() * mi.global_transform
			var a := t * mi.get_aabb()
			acumulado = a if primeira else acumulado.merge(a)
			primeira = false
		var medido := acumulado.size * float(info["escala"])
		var erro := maxf(absf(medido.x - esperado.x), maxf(absf(medido.y - esperado.y), absf(medido.z - esperado.z)))
		pior = maxf(pior, erro)
	_check("objetos: cada modelo tem o tamanho medido (até 3 cm)", pior < 0.03, "pior erro %.3f m" % pior)
	_check("objetos: cada um tem a caixa de colisão do JSON", colisores_certos == objetos.get_child_count(),
		"%d de %d" % [colisores_certos, objetos.get_child_count()])
	var decalques := galpao.get_node("Decalques")
	var viradas := 0
	var com_textura := 0
	for i in decalques.get_child_count():
		var mi: MeshInstance3D = decalques.get_child(i)
		var n := _v3(dados["decalques"][i]["normal"]).normalized()
		if mi.transform.basis.z.normalized().dot(n) > 0.999:
			viradas += 1
		if (mi.mesh.material as StandardMaterial3D).albedo_texture != null:
			com_textura += 1
	_check("decalques: cada um está virado para fora da parede", viradas == decalques.get_child_count(),
		"%d de %d" % [viradas, decalques.get_child_count()])
	_check("decalques: cada um tem a textura (grafite, bala ou rachadura)", com_textura == decalques.get_child_count())
	var luz := galpao.get_node("Luz")
	_check("luz: a máscara, um feixe e a poeira por abertura", luz.get_child_count() == 1 + 2 * dados["feixes"].size(),
		"%d filhos" % luz.get_child_count())
	_check("luz: o shader do feixe carrega", load("res://shaders/feixe_sol.gdshader") is Shader)

	# 5. mapa
	var planos := [Vector2(13.0, 6.5), Vector2(20.0, 11.0), Vector2(26.0, 15.0), Vector2(17.0, 9.0)]
	var alturas := []
	for q in planos:
		alturas.append(mapa.altura_do_terreno(q.x, q.y))
	var todos_planos := true
	for h in alturas:
		if absf(float(h)) > 1e-5:
			todos_planos = false
	_check("mapa: o terreno sob o galpão é plano", todos_planos, str(alturas))
	var arbustos_dentro := 0
	for q in mapa.arbustos.posicoes():
		if Galpao.PEGADA.has_point(Vector2(q.x, q.z)):
			arbustos_dentro += 1
	_check("mapa: nenhum arbusto dentro do galpão", arbustos_dentro == 0, "%d arbustos" % arbustos_dentro)
	var patrulha_dentro := 0
	for q in mapa.pontos_patrulha:
		if Galpao.PEGADA.has_point(Vector2(q.x, q.z)):
			patrulha_dentro += 1
	_check("mapa: nenhum ponto de patrulha dentro do galpão", patrulha_dentro == 0, "%d pontos" % patrulha_dentro)
	var fonte := FileAccess.get_file_as_string("res://scripts/principal.gd")
	_check("sol: o principal usa a rotação do galpão", fonte.contains("sol.rotation_degrees = Galpao.ROTACAO_SOL"))

	quit(1 if _falhas > 0 else 0)

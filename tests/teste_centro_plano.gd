extends SceneTree
## Teste (headless) do centro plano, no lugar do galpão: não há galpão nem parede à vista (nenhuma caixa de 2,5 m ou mais de
## altura no mapa); o centro é plano (a altura do terreno é zero na área toda); a borda do campo é uma barreira invisível
## (colisão sem malha, nos quatro lados); e a malha de navegação atravessa o campo de um lado ao outro, em linha reta. A medida
## vem do próprio jogo: os nós do mapa, a altura do terreno e a malha de navegação.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


## Quantas caixas de malha com pelo menos `altura` de altura há dentro do nó (as paredes antigas eram caixas de 3 m).
func _caixas_altas(no: Node, altura: float) -> int:
	var total := 0
	if no is MeshInstance3D:
		var malha: Mesh = (no as MeshInstance3D).mesh
		if malha is BoxMesh and (malha as BoxMesh).size.y >= altura:
			total += 1
	for filho in no.get_children():
		total += _caixas_altas(filho, altura)
	return total


## Quantas barreiras invisíveis há entre os filhos da região: corpos estáticos com colisão de caixa, sem malha, na borda do campo.
func _barreiras_de_borda(regiao: Node) -> int:
	var total := 0
	for no in regiao.get_children():
		if not (no is StaticBody3D):
			continue
		var tem_colisor := false
		var tem_malha := false
		for f in no.get_children():
			if f is CollisionShape3D and (f as CollisionShape3D).shape is BoxShape3D:
				tem_colisor = true
			if f is MeshInstance3D:
				tem_malha = true
		var pos: Vector3 = (no as Node3D).position
		var na_borda := absf(absf(pos.x) - Mapa.LIMITE_X) < 0.01 or absf(absf(pos.z) - Mapa.LIMITE_Z) < 0.01
		if tem_colisor and not tem_malha and na_borda:
			total += 1
	return total


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _fisica(8)
	for b in p.bots:
		b.liberar(false)
	await _fisica(10)
	var mapa: Mapa = p.mapa
	var regiao: NavigationRegion3D = mapa.regiao

	_check("não há galpão no mapa (nenhum nó Galpao)", regiao.get_node_or_null("Galpao") == null)
	var altas := _caixas_altas(mapa, 2.5)
	_check("nenhuma parede à vista: nenhuma caixa de 2,5 m ou mais no mapa", altas == 0, str(altas))
	_check("o centro plano é a área do galpão com 2 m de folga (22 × 16 m)",
		Mapa.ZONA_CENTRO_PLANO == Rect2(-11.0, -8.0, 22.0, 16.0))

	var maior := 0.0
	var x := -10.5
	while x <= 10.5:
		var z := -7.5
		while z <= 7.5:
			maior = maxf(maior, absf(mapa.altura_do_terreno(x, z)))
			z += 0.5
		x += 0.5
	_check("o centro é plano: a altura do terreno é zero em toda a área", maior < 0.000001, "maior %.6f m" % maior)

	var barreiras := _barreiras_de_borda(regiao)
	_check("a borda do campo tem barreira invisível nos quatro lados (colisão sem malha)", barreiras == 4, str(barreiras))

	var nav: RID = regiao.get_navigation_map()
	var caminho: PackedVector3Array = NavigationServer3D.map_get_path(nav, Vector3(-20.0, 0.0, 0.0), Vector3(20.0, 0.0, 0.0), true)
	var comprimento := 0.0
	for i in range(1, caminho.size()):
		comprimento += caminho[i - 1].distance_to(caminho[i])
	_check("a malha de navegação atravessa o centro em linha reta, de -20 a 20 m (no máximo 10% a mais)",
		caminho.size() >= 2 and comprimento <= 44.0, "caminho %.2f m, %d pontos" % [comprimento, caminho.size()])

	print("")
	if _falhas == 0:
		print("TESTES DO CENTRO PLANO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

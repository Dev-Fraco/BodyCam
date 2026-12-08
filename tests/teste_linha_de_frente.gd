extends SceneTree
## Teste (headless) da linha de frente: a tabela de medidas bate com as malhas importadas, o chão é uma malha de altura com
## as crateras e as trincheiras cavadas (0,8 m abaixo do campo), tem colisão (o raio de cima acerta a face de cima), as peças
## ficam entre o chão e 3,5 m (as árvores, mais altas, ficam só na beira do campo) e dentro do mapa, as paredes não se sobrepõem
## nem os objetos soltos entram nelas, os pontos de nascimento estão livres, no chão e são espelhados, uma pessoa (cápsula) anda
## do nascimento azul ao laranja por uma grade do chão, o alvo de treino fica livre, o jogador nasce no ponto azul e o sol faz
## sombras sem iluminar a arma.
## As transformações das peças são lidas da lista que o mapa entrega ao MultiMesh: o renderizador do headless não guarda os
## dados das instâncias (devolveria a identidade), e a visão de verdade é conferida com captura de tela.

const PASSO := 0.5
## O passo de uma cápsula andando, na travessia das passagens (metros): fino o bastante para não pular uma parede de 7 cm.
const PASSO_DA_TRAVESSIA := 0.05
## Sobreposição entre dois colisores só conta se for maior que isto, em todos os eixos (metros).
const SOBREPOSICAO_TOLERADA := 0.02
## As árvores mortas ficam a pelo menos isto do centro do mapa, na beira do campo (em z).
const DISTANCIA_MINIMA_ARVORES := 30.0
## As passagens que o jogador tem de atravessar, de "de" a "para", sem bater: as portas (do bunker, da granja e da frente) e os
## cruzamentos das trincheiras. Cada uma cruza a abertura inteira, e o ponto de partida fica livre (sem peça dentro).
const PASSAGENS := [
	{"nome": "porta da trincheira para o bunker (pela rampa)", "de": Vector3(-39.8, 0.0, 0.0), "para": Vector3(-42.6, 0.0, 0.0)},
	{"nome": "porta interna do bunker", "de": Vector3(-46.5, 0.0, 0.0), "para": Vector3(-49.0, 0.0, 0.0)},
	{"nome": "porta oeste da granja", "de": Vector3(-8.0, 0.0, 0.0), "para": Vector3(-6.0, 0.0, 0.0)},
	{"nome": "porta leste da granja", "de": Vector3(6.0, 0.0, 0.0), "para": Vector3(8.0, 0.0, 0.0)},
	{"nome": "porta sul da granja", "de": Vector3(0.0, 0.0, 3.5), "para": Vector3(0.0, 0.0, 6.5)},
	{"nome": "porta interna da granja", "de": Vector3(-1.2, 0.0, 0.0), "para": Vector3(1.2, 0.0, 0.0)},
	{"nome": "porta da frente em z = -26", "de": Vector3(-21.5, 0.0, -26.0), "para": Vector3(-19.5, 0.0, -26.0)},
	{"nome": "porta da frente em z = 0", "de": Vector3(-21.5, 0.0, 0.0), "para": Vector3(-19.5, 0.0, 0.0)},
	{"nome": "porta da frente em z = 26", "de": Vector3(-21.5, 0.0, 26.0), "para": Vector3(-19.5, 0.0, 26.0)},
	{"nome": "cruzamento norte (z = -16)", "de": Vector3(-39.5, 0.0, -16.0), "para": Vector3(-21.5, 0.0, -16.0)},
	{"nome": "cruzamento sul (z = 16)", "de": Vector3(-39.5, 0.0, 16.0), "para": Vector3(-21.5, 0.0, 16.0)},
]
## As quinas das paredes (retângulos do chão de 7 cm, com a folga de 5 mm onde uma parede encosta na outra): nenhum ponto pode
## ficar sem colisor, senão a quina tem um vão.
const QUINAS := [
	Rect2(-7.035, -5.035, 0.07, 0.07), Rect2(6.965, -5.035, 0.07, 0.07),
	Rect2(-7.035, 4.965, 0.07, 0.07), Rect2(6.965, 4.965, 0.07, 0.07),
	Rect2(-56.0, -12.0, 0.07, 0.07), Rect2(-42.07, -12.0, 0.075, 0.07),
	Rect2(-56.0, 11.93, 0.07, 0.07), Rect2(-42.07, 11.93, 0.075, 0.07),
]

var _falhas := 0
var _mapa: MapaLinhaDeFrente = null


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _achar_malha(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for f in n.get_children():
		var achada := _achar_malha(f)
		if achada != null:
			return achada
	return null


## A consulta de uma cápsula de jogador (raio 0,35 m, altura 1,8 m), sem bater em "ignorar".
func _consulta(ignorar: Array[RID]) -> PhysicsShapeQueryParameters3D:
	var forma := CapsuleShape3D.new()
	forma.radius = 0.35
	forma.height = 1.8
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	consulta.exclude = ignorar
	return consulta


## Cabe uma cápsula de jogador neste ponto do chão (a altura do terreno ali), sem bater em nada?
func _livre(espaco: PhysicsDirectSpaceState3D, consulta: PhysicsShapeQueryParameters3D, ponto: Vector3) -> bool:
	var altura: float = _mapa.altura_do_chao(ponto.x, ponto.z)
	consulta.transform = Transform3D(Basis(), Vector3(ponto.x, altura + 1.0, ponto.z))
	return espaco.intersect_shape(consulta, 1).is_empty()


## Um pilar de canto da base e uma das paredes de bunker que se encontram nele: a junção de canto, que não conta.
func _junta_de_canto(a: String, b: String) -> bool:
	var pilar := "bunker_pilar"
	if a == pilar:
		return b.begins_with("bunker_2m_")
	if b == pilar:
		return a.begins_with("bunker_2m_")
	return false


## O índice da célula da grade (passo de 0,5 m) mais perto do ponto.
func _indice(ponto: Vector3, x0: float, z0: float, nx: int) -> int:
	return roundi((ponto.z - z0) / PASSO) * nx + roundi((ponto.x - x0) / PASSO)


## As células que dá para alcançar a partir de "inicio", andando nos quatro sentidos por células livres.
func _alcance(grade: PackedByteArray, nx: int, nz: int, inicio: int) -> PackedByteArray:
	var visto := PackedByteArray()
	visto.resize(grade.size())
	var fila := PackedInt32Array([inicio])
	visto[inicio] = 1
	var k := 0
	while k < fila.size():
		var c: int = fila[k]
		k += 1
		var i := c % nx
		var j := c / nx
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ii: int = i + d.x
			var jj: int = j + d.y
			if ii < 0 or jj < 0 or ii >= nx or jj >= nz:
				continue
			var n := jj * nx + ii
			if grade[n] == 1 and visto[n] == 0:
				visto[n] = 1
				fila.append(n)
	return visto


## A profundidade da sobreposição de duas caixas (cada uma com a transformação "t" e o tamanho "tam", com os eixos dela): a
## menor folga entre elas, em todos os eixos separadores (os três de cada caixa e os nove produtos cruzados). Se for zero ou
## negativa, elas não se sobrepõem. Se uma caixa estiver dentro da outra, a profundidade é o quanto ela entra.
func _profundidade(a: Dictionary, b: Dictionary) -> float:
	var ta: Transform3D = a["t"]
	var tb: Transform3D = b["t"]
	var ha: Vector3 = (a["tam"] as Vector3) * 0.5
	var hb: Vector3 = (b["tam"] as Vector3) * 0.5
	var d: Vector3 = tb.origin - ta.origin
	if d.length() > ha.length() + hb.length():
		return -1.0
	var ea: Array[Vector3] = [ta.basis.x.normalized(), ta.basis.y.normalized(), ta.basis.z.normalized()]
	var eb: Array[Vector3] = [tb.basis.x.normalized(), tb.basis.y.normalized(), tb.basis.z.normalized()]
	var eixos: Array[Vector3] = []
	eixos.append_array(ea)
	eixos.append_array(eb)
	for u in ea:
		for v in eb:
			eixos.append(u.cross(v))
	var menor := INF
	for e in eixos:
		if e.length_squared() < 1e-10:
			continue
		var eixo := e.normalized()
		var ra := ha.x * absf(ea[0].dot(eixo)) + ha.y * absf(ea[1].dot(eixo)) + ha.z * absf(ea[2].dot(eixo))
		var rb := hb.x * absf(eb[0].dot(eixo)) + hb.y * absf(eb[1].dot(eixo)) + hb.z * absf(eb[2].dot(eixo))
		menor = minf(menor, ra + rb - absf(d.dot(eixo)))
	return menor


## Uma cápsula de jogador atravessa de "de" a "para" sem bater: ela anda em passos finos, cada posição no chão (que pode subir
## ou descer, na rampa), e nenhuma delas bate.
func _atravessa(espaco: PhysicsDirectSpaceState3D, consulta: PhysicsShapeQueryParameters3D, de: Vector3, para: Vector3) -> bool:
	var passos := maxi(1, ceili(de.distance_to(para) / PASSO_DA_TRAVESSIA))
	for k in range(passos + 1):
		if not _livre(espaco, consulta, de.lerp(para, float(k) / float(passos))):
			return false
	return true


## Um ponto está dentro de uma caixa de colisão, mais fundo que a tolerância (a borda não conta)?
func _dentro_da_caixa(c: Dictionary, ponto: Vector3, tolerancia: float) -> bool:
	var local: Vector3 = (c["t"] as Transform3D).affine_inverse() * ponto
	var meia: Vector3 = (c["tam"] as Vector3) * 0.5 - Vector3.ONE * tolerancia
	return absf(local.x) < meia.x and absf(local.y) < meia.y and absf(local.z) < meia.z


## Um ponto (x, z) está coberto por algum colisor de caixa (na altura do peito, 0,5 m)?
func _coberto(caixas: Array, x: float, z: float) -> bool:
	var ponto := Vector3(x, 0.5, z)
	for c in caixas:
		var local: Vector3 = (c["t"] as Transform3D).affine_inverse() * ponto
		var meia: Vector3 = (c["tam"] as Vector3) * 0.5
		if absf(local.x) <= meia.x and absf(local.y) <= meia.y and absf(local.z) <= meia.z:
			return true
	return false


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/linha_de_frente.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _fisica(2)

	var mapa = p.mapa
	_check("a cena usa a linha de frente", mapa is MapaLinhaDeFrente and p.mapa_de_guerra)
	if not (mapa is MapaLinhaDeFrente):
		print("FALHAS: 1 (sem o mapa da linha de frente, o resto não roda)")
		quit(1)
		return
	_mapa = mapa
	var espaco: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var jogador = p.jogador
	var alvo = p.alvo_treino
	var ignorar: Array[RID] = [jogador.get_rid(), alvo.get_rid()]
	var consulta := _consulta(ignorar)

	# a tabela de medidas (scripts/pecas_trincheiras.gd) bate com as malhas que o Godot importou de cada peça
	var tabela: Dictionary = PecasTrincheiras.CAIXAS
	var grupos: Dictionary = mapa.get("_multi")
	var fora_da_tabela := []
	for nome in grupos.keys():
		if not tabela.has(nome):
			fora_da_tabela.append(nome)
	_check("cada peça usada no mapa está na tabela de medidas", fora_da_tabela.is_empty(), str(fora_da_tabela))
	var divergentes := []
	for nome in tabela.keys():
		var raiz: Node = (load("res://assets/trincheiras/%s.glb" % nome) as PackedScene).instantiate()
		var caixa: AABB = _achar_malha(raiz).mesh.get_aabb()
		var c: Dictionary = tabela[nome]
		if caixa.position.distance_to(c["min"]) > 0.005 or caixa.end.distance_to(c["max"]) > 0.005:
			divergentes.append(nome)
		raiz.free()
	_check("a tabela de medidas bate com as malhas importadas das %d peças" % tabela.size(), divergentes.is_empty(), str(divergentes))

	# o chão: uma malha de altura com colisão, cobrindo o limite; a face de cima acerta o raio de cima (o sentido do triângulo)
	var terreno: MeshInstance3D = null
	for f in mapa.get_children():
		if f is MeshInstance3D and f.name == "Terreno":
			terreno = f
	var corpo: StaticBody3D = mapa.get("_corpo")
	var formas_de_chao := 0
	for f in corpo.get_children():
		if f is CollisionShape3D and f.shape is ConcavePolygonShape3D:
			formas_de_chao += 1
	_check("o chão é uma malha de altura com colisão", terreno != null and formas_de_chao == 1)
	var cobre := false
	if terreno != null:
		var caixa_chao := terreno.mesh.get_aabb()
		cobre = absf(caixa_chao.position.x - MapaLinhaDeFrente.LIMITE_X.x) < 0.01 and absf(caixa_chao.end.x - MapaLinhaDeFrente.LIMITE_X.y) < 0.01 \
			and absf(caixa_chao.position.z - MapaLinhaDeFrente.LIMITE_Z.x) < 0.01 and absf(caixa_chao.end.z - MapaLinhaDeFrente.LIMITE_Z.y) < 0.01
	_check("o chão cobre o retângulo do limite", cobre)
	var raio_errado := []
	var campo := PhysicsRayQueryParameters3D.create(Vector3(30.0, 10.0, 30.0), Vector3(30.0, -10.0, 30.0))
	var acerto := espaco.intersect_ray(campo)
	if acerto.is_empty() or absf(acerto.position.y) > 0.02:
		raio_errado.append("campo livre")
	for cr in mapa.crateras():
		var c2: Vector2 = cr["c"]
		var ray := PhysicsRayQueryParameters3D.create(Vector3(c2.x, 10.0, c2.y), Vector3(c2.x, -10.0, c2.y))
		var hit := espaco.intersect_ray(ray)
		if hit.is_empty() or absf(hit.position.y + float(cr["fundo"])) > 0.12:
			raio_errado.append(str(c2))
	_check("o raio de cima acerta o chão e o fundo das crateras (a face de cima está voltada para cima)",
		raio_errado.is_empty(), str(raio_errado))
	_check("há nove crateras, na terra de ninguém", mapa.crateras().size() == 9, str(mapa.crateras().size()))

	# as trincheiras são cavadas: o chão de dentro fica 0,8 m abaixo do campo, e o campo fica no nível zero
	var fundo_ok: bool = absf(mapa.altura_do_chao(-21.5, 10.0) + 0.8) < 1e-3 and absf(mapa.altura_do_chao(-30.0, 16.0) + 0.8) < 1e-3 \
		and absf(mapa.altura_do_chao(-30.0, 0.0)) < 1e-3 and absf(mapa.altura_do_chao(-60.0 + 0.5, 0.0) - mapa.altura_do_chao(-59.0, 0.0)) < 1e-3
	_check("as trincheiras são cavadas: o chão de dentro fica 0,8 m abaixo do campo", fundo_ok,
		"%.3f / %.3f / %.3f" % [mapa.altura_do_chao(-21.5, 10.0), mapa.altura_do_chao(-30.0, 16.0), mapa.altura_do_chao(-30.0, 0.0)])

	# as peças (lidas da lista que vai para o MultiMesh): no chão (a base não afunda nem flutua), dentro do limite, e as estruturas
	# até 3,5 m
	var fora_do_chao := []
	var altas := []
	var fora := []
	var arvores_no_campo := []
	var total := 0
	for nome in grupos.keys():
		var c: Dictionary = tabela[nome]
		var caixa_malha := AABB(c["min"], (c["max"] as Vector3) - (c["min"] as Vector3))
		for t in grupos[nome]:
			total += 1
			var caixa: AABB = (t as Transform3D) * caixa_malha
			var alturas_sob := [mapa.altura_do_chao(caixa.get_center().x, caixa.get_center().z)]
			for cx in [caixa.position.x, caixa.end.x]:
				for cz in [caixa.position.z, caixa.end.z]:
					alturas_sob.append(mapa.altura_do_chao(cx, cz))
			var chao_baixo: float = alturas_sob.min()
			var chao_alto: float = alturas_sob.max()
			# afundada: a base fica abaixo do chão sob ela. Flutuando: a base fica acima do chão, sem estar apoiada em outra peça
			# (um fogão em cima da mesa tem a base a 0,9 m, e isso é o certo)
			var afundada := caixa.position.y < chao_baixo - 0.02
			var flutuando := caixa.position.y > chao_alto + 0.05 and caixa.position.y < 0.5
			if afundada or flutuando:
				fora_do_chao.append("%s y=%.2f chão %.2f..%.2f" % [nome, caixa.position.y, chao_baixo, chao_alto])
			if caixa.position.x < MapaLinhaDeFrente.LIMITE_X.x or caixa.end.x > MapaLinhaDeFrente.LIMITE_X.y \
					or caixa.position.z < MapaLinhaDeFrente.LIMITE_Z.x or caixa.end.z > MapaLinhaDeFrente.LIMITE_Z.y:
				fora.append(nome)
			if String(nome).begins_with("arvore_"):
				if absf(caixa.get_center().z) < DISTANCIA_MINIMA_ARVORES:
					arvores_no_campo.append("%s em z %.1f" % [nome, caixa.get_center().z])
			elif caixa.end.y > 3.5 + caixa.position.y:
				altas.append("%s %.2f m" % [nome, caixa.end.y])
	_check("o mapa tem %d peças montadas" % total, total > 400, str(total))
	_check("nenhuma peça afunda no chão nem flutua (a base encosta no chão sob ela)", fora_do_chao.is_empty(), str(fora_do_chao.slice(0, 6)))
	_check("nenhuma peça sai do limite do mapa", fora.is_empty(), str(fora))
	_check("nenhuma estrutura passa de 3,5 m acima da base", altas.is_empty(), str(altas))
	_check("as árvores mortas ficam só na beira do campo (|z| >= %.0f m)" % DISTANCIA_MINIMA_ARVORES, arvores_no_campo.is_empty(),
		str(arvores_no_campo))

	# os colisores em caixa: a caixa das paredes, portas e do limite. Nenhuma sobrepõe outra além da tolerância
	var caixas: Array = mapa.caixas_de_colisao()
	var paredes := 0
	for c in caixas:
		var o: Vector3 = c["t"].origin
		if o.x < MapaLinhaDeFrente.LIMITE_X.x or o.x > MapaLinhaDeFrente.LIMITE_X.y \
				or o.z < MapaLinhaDeFrente.LIMITE_Z.x or o.z > MapaLinhaDeFrente.LIMITE_Z.y:
			paredes += 1
	_check("o limite tem quatro paredes invisíveis", paredes == 4, str(paredes))
	var sobrepostas: Array = []
	for i in caixas.size():
		for k in range(i + 1, caixas.size()):
			# o pilar de canto da base fica onde duas paredes se encontram: a sobreposição com elas é a própria junção
			var junta := _junta_de_canto(caixas[i]["nome"], caixas[k]["nome"])
			if junta:
				continue
			var prof := _profundidade(caixas[i], caixas[k])
			if prof > SOBREPOSICAO_TOLERADA:
				sobrepostas.append([prof, "%s x %s" % [caixas[i]["nome"], caixas[k]["nome"]], str(caixas[i]["t"].origin)])
	sobrepostas.sort_custom(func(a, b): return a[0] > b[0])
	var resumo := []
	for s in sobrepostas.slice(0, 12):
		resumo.append("%.2f m %s em %s" % [s[0], s[1], s[2]])
	_check("nenhuma parede de caixa entra em outra (tolerância %.2f m; %d caixas)" % [SOBREPOSICAO_TOLERADA, caixas.size()],
		sobrepostas.is_empty(), "%d pares; os maiores: %s" % [sobrepostas.size(), " | ".join(resumo)])

	# os objetos soltos (envoltórias convexas, no formato de cada um): nenhum ponto deles entra numa parede
	var convexas: Array = mapa.formas_convexas()
	var pontos_dentro := 0
	for f in convexas:
		for ponto in f["pontos"]:
			for c in caixas:
				if _dentro_da_caixa(c, ponto, SOBREPOSICAO_TOLERADA):
					pontos_dentro += 1
					break
	_check("nenhum objeto solto (móvel, saco, chapa, tronco) entra numa parede (%d objetos)" % convexas.size(),
		pontos_dentro == 0, "%d pontos dentro de paredes" % pontos_dentro)

	# os pontos de nascimento: livres, no chão da rampa, dos dois lados e espelhados (o laranja é o azul com x trocado de sinal)
	var presos := []
	var fora_do_solo := []
	for time in 2:
		for ponto in MapaLinhaDeFrente.nascimentos(time):
			if not _livre(espaco, consulta, ponto):
				presos.append(str(ponto))
			if absf(ponto.y - mapa.altura_do_chao(ponto.x, ponto.z)) > 0.01:
				fora_do_solo.append(str(ponto))
	_check("os pontos de nascimento dos dois times estão livres (sem peça dentro)", presos.is_empty(), str(presos))
	_check("os pontos de nascimento estão no chão da rampa (a altura do terreno ali)", fora_do_solo.is_empty(), str(fora_do_solo))
	var espelho := true
	for i in MapaLinhaDeFrente.NASCIMENTOS[0].size():
		var azul: Vector3 = MapaLinhaDeFrente.NASCIMENTOS[0][i]
		var laranja: Vector3 = MapaLinhaDeFrente.NASCIMENTOS[1][i]
		if absf(laranja.x + azul.x) > 1e-3 or absf(laranja.z - azul.z) > 1e-3 or absf(laranja.y - azul.y) > 1e-3:
			espelho = false
	_check("as bases são espelhadas (o laranja nasce em x = -x do azul, com o mesmo z e a mesma altura)", espelho)

	# a grade do chão: uma cápsula de jogador anda de célula em célula (passo de 0,5 m), sem bater nas peças. O azul chega
	# ao laranja, e todos os pontos de nascimento se alcançam
	var x0: float = MapaLinhaDeFrente.LIMITE_X.x
	var z0: float = MapaLinhaDeFrente.LIMITE_Z.x
	var nx := roundi((MapaLinhaDeFrente.LIMITE_X.y - x0) / PASSO) + 1
	var nz := roundi((MapaLinhaDeFrente.LIMITE_Z.y - z0) / PASSO) + 1
	var grade := PackedByteArray()
	grade.resize(nx * nz)
	for jz in nz:
		for ix in nx:
			var ponto := Vector3(x0 + ix * PASSO, 0.0, z0 + jz * PASSO)
			grade[jz * nx + ix] = 1 if _livre(espaco, consulta, ponto) else 0
	var alcancados := _alcance(grade, nx, nz, _indice(MapaLinhaDeFrente.NASCIMENTOS[0][0], x0, z0, nx))
	var nao_alcancados := []
	for time in 2:
		for ponto in MapaLinhaDeFrente.nascimentos(time):
			if alcancados[_indice(ponto, x0, z0, nx)] == 0:
				nao_alcancados.append(str(ponto))
	_check("uma pessoa anda do nascimento azul ao laranja, e de todos os pontos aos demais", nao_alcancados.is_empty(),
		str(nao_alcancados))
	var celulas_livres := 0
	for g in grade:
		celulas_livres += g
	var alcance_azul := 0
	for a in alcancados:
		alcance_azul += a
	_check("a grade do chão tem caminho livre (%d células livres, %d alcançadas do azul)" % [celulas_livres, alcance_azul],
		alcance_azul > celulas_livres * 0.5)

	# as passagens: o jogador atravessa cada porta e cruzamento sem bater (a cápsula cruza a abertura inteira)
	var fechadas := []
	for passagem in PASSAGENS:
		if not _atravessa(espaco, consulta, passagem["de"], passagem["para"]):
			fechadas.append(passagem["nome"])
	_check("o jogador atravessa as %d passagens (portas e cruzamentos, sem buraco)" % PASSAGENS.size(), fechadas.is_empty(),
		", ".join(fechadas))

	# as quinas: nenhum ponto de um canto de parede fica sem colisor (um vão de quina é um buraco que o olho vê)
	# os pontos ficam no centro de cada célula de 5 mm (na borda exata, a conta de ponto flutuante acusaria vão falso)
	var vazios := 0
	for q in QUINAS:
		var qx := int(roundf(q.size.x / 0.005))
		var qz := int(roundf(q.size.y / 0.005))
		for i in qx:
			for k in qz:
				var x: float = q.position.x + (i + 0.5) * q.size.x / qx
				var z: float = q.position.y + (k + 0.5) * q.size.y / qz
				if not _coberto(caixas, x, z):
					vazios += 1
	_check("as quinas das paredes não têm vão (%d quinas)" % QUINAS.size(), vazios == 0, "%d pontos sem colisor" % vazios)

	# o alvo de treino: fica no lugar dele, de pé e livre de peças
	var posicao_treino: Vector3 = MapaLinhaDeFrente.POSICAO_ALVO_TREINO
	_check("o alvo de treino é um bot parado no lugar dele, livre de peças",
		alvo != null and alvo.de_treino and alvo.global_position.distance_to(posicao_treino) < 0.02
		and _livre(espaco, consulta, alvo.global_position), "sem alvo" if alvo == null else str(alvo.global_position))

	# o jogador nasce no ponto azul, olhando para +X, e fica em pé no chão
	# na rampa, o jogador pode escorregar alguns centímetros nos primeiros quadros: a tolerância é de 5 cm
	var ponto_azul: Vector3 = MapaLinhaDeFrente.NASCIMENTOS[0][0]
	var no_ponto := Vector2(jogador.position.x - ponto_azul.x, jogador.position.z - ponto_azul.z).length() < 0.05 \
		and absf(jogador.position.y - ponto_azul.y) < 0.05
	_check("o jogador nasce no ponto azul e olha para +X",
		no_ponto and absf(jogador.rotation.y - MapaLinhaDeFrente.GIRO_AZUL) < 1e-4, str(jogador.position))
	await _fisica(120)
	var chao_do_jogador: float = mapa.altura_do_chao(jogador.global_position.x, jogador.global_position.z)
	_check("o jogador cai e fica em pé no chão do mapa (na altura do terreno ali)", jogador.is_on_floor()
		and absf(jogador.global_position.y - chao_do_jogador) < 0.05, "y = %.3f, chão %.3f" % [jogador.global_position.y, chao_do_jogador])

	var sol: DirectionalLight3D = null
	for filho in p.get_children():
		if filho is DirectionalLight3D:
			sol = filho
	_check("o sol faz sombras e não ilumina a arma", sol != null and sol.shadow_enabled and (sol.light_cull_mask & Jogador.CAMADA_ARMA) == 0)

	print("")
	if _falhas == 0:
		print("TESTES DA LINHA DE FRENTE PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

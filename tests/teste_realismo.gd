extends SceneTree
## Teste (headless) do realismo: sons de tiro, recarga, passo e chuva (gravações em OGG); as
## lajes de superfície e o cenário (galpão e quintal) com a malha de navegação; o balanço da câmera (passo
## tático, andar e correr); o modelo da arma na mão e o olho de peixe.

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


## Anda sem o motor de física (a velocidade é dada à mão): cada quadro roda só a parte visual do jogador.
func _anda(j, velocidade: float, segundos: float) -> void:
	for i in int(segundos * 60.0):
		j.velocity = Vector3(velocidade, 0.0, 0.0)
		j._atualizar_visual(1.0 / 60.0)


## Quanto a câmera sobe e desce (altura) enquanto anda na velocidade dada.
func _balanco(j, velocidade: float, segundos: float) -> float:
	var baixo := 99.0
	var alto := -99.0
	for i in int(segundos * 60.0):
		j.velocity = Vector3(velocidade, 0.0, 0.0)
		j._atualizar_visual(1.0 / 60.0)
		baixo = minf(baixo, j.camera.position.y)
		alto = maxf(alto, j.camera.position.y)
	return alto - baixo


func _conta_malhas(no: Node) -> int:
	var n := 1 if no is MeshInstance3D else 0
	for c in no.get_children():
		n += _conta_malhas(c)
	return n


func _tem_uniforme(sh: Shader, nome: String) -> bool:
	for u in sh.get_shader_uniform_list():
		if u["name"] == nome:
			return true
	return false


func _testa_sons() -> void:
	var nomes := ["tiro 9 mm", "tiro de fuzil", "recarga de pistola", "recarga de fuzil", "ferrolho"]
	var sons: Array = [Sons.tiro_9mm(), Sons.tiro_ak47(), Sons.recarga_pistola(), Sons.recarga_fuzil(), Sons.ferrolho()]
	for i in sons.size():
		var s: AudioStream = sons[i]
		_check("%s é um OGG (gravação)" % nomes[i], s is AudioStreamOggVorbis)
		_check("%s dura entre 0,3 e 3 s" % nomes[i], s.get_length() > 0.3 and s.get_length() < 3.0, "%.2f s" % s.get_length())
	_check("o tiro de 9 mm e o do fuzil são gravações diferentes", sons[0] != sons[1])
	_check("a recarga de pistola e a de fuzil são diferentes", sons[2] != sons[3])

	var concreto: Array = []
	var grama: Array = []
	var cascalho: Array = []
	for v in Sons.PASSO_VARIANTES:
		concreto.append(Sons.passo("concreto", v))
		grama.append(Sons.passo("grama", v))
		cascalho.append(Sons.passo("cascalho", v))
	_check("o passo tem 6 variantes (3 de cada pé no concreto)", Sons.PASSO_VARIANTES == 6)
	_check("no concreto, pé esquerdo e direito têm arquivos diferentes", concreto[0] != concreto[1] and concreto[1] != concreto[2])
	_check("passo na grama soa diferente do concreto", grama[0] != concreto[0])
	_check("passo no cascalho soa diferente do concreto e da grama", cascalho[0] != concreto[0] and cascalho[0] != grama[0])
	_check("todos os passos são OGG", concreto[0] is AudioStreamOggVorbis and grama[0] is AudioStreamOggVorbis
		and cascalho[0] is AudioStreamOggVorbis)


func _testa_mapa(p) -> void:
	var zonas := {}
	var marcadas := 0
	for no in p.mapa.regiao.get_children():
		if no.has_meta("superficie"):
			marcadas += 1
			zonas[String(no.get_meta("superficie"))] = no.global_position
	_check("o mapa tem exatamente duas lajes de superfície", marcadas == 2, str(marcadas))
	var grama := Vector3(Mapa.ZONA_GRAMA.get_center().x, 0.01, Mapa.ZONA_GRAMA.get_center().y)
	var cascalho := Vector3(Mapa.ZONA_CASCALHO.get_center().x, 0.01, Mapa.ZONA_CASCALHO.get_center().y)
	_check("a laje de grama fica no canto sudoeste", zonas.has("grama") and zonas["grama"].distance_to(grama) < 0.05)
	_check("a laje de cascalho fica no nordeste", zonas.has("cascalho") and zonas["cascalho"].distance_to(cascalho) < 0.05)


## Cenário completo: o galpão (piso, telhado, paredes, janelas e objetos) e o quintal têm colisão; os nascimentos e os pontos de
## patrulha estão sobre a malha de navegação e são alcançáveis a partir do lado azul.
func _testa_cenario(p) -> void:
	var mapa: Mapa = p.mapa
	var regiao: NavigationRegion3D = mapa.regiao
	var galpao: Node3D = regiao.get_node_or_null("Galpao")
	var colisores := 0
	var vidros := 0
	var objetos := 0
	if galpao != null:
		colisores = _corpos(galpao)
		vidros = _conta_vidros(galpao)
		objetos = _conta_grupo(galpao, &"objeto_galpao")
	var com_modelo := 0
	for no in regiao.get_children():
		if not (no is StaticBody3D):
			continue
		for f in no.get_children():
			if not (f is CollisionShape3D or f is MeshInstance3D):
				com_modelo += 1
				break
	_check("o galpão está no mapa, com colisão no piso, nas paredes, nas janelas e nos objetos", colisores >= 30, str(colisores))
	_check("o galpão tem telhado e piso", galpao != null and galpao.get_node_or_null("Telhado") != null and galpao.get_node_or_null("Piso") != null)
	_check("o galpão tem cinco janelas de vidro, que quebram com tiro", vidros == 5, str(vidros))
	_check("o galpão tem objetos de armazém dentro (paletes, caixotes, racks, barris e pneus)", objetos >= 20, str(objetos))
	_check("o cenário tem objetos reais (barreiras e caixas militares)", com_modelo >= 4, str(com_modelo))

	await _fisica(10)
	var nav: RID = regiao.get_navigation_map()
	var pontos: Array = []
	pontos.append_array(mapa.nascimento_azul)
	pontos.append_array(mapa.nascimento_laranja)
	pontos.append_array(mapa.pontos_patrulha)
	var fora: Array = []
	for ponto in pontos:
		# o navmesh fica um pouco acima do piso (y ≈ 0,5): confere a posição no plano e que o ponto não é telhado
		var perto: Vector3 = NavigationServer3D.map_get_closest_point(nav, ponto)
		if Vector2(perto.x, perto.z).distance_to(Vector2(ponto.x, ponto.z)) > 0.3 or perto.y > 1.0:
			fora.append(ponto)
	_check("nascimentos e pontos de patrulha estão sobre a malha de navegação", fora.is_empty(), str(fora))

	var azul: Vector3 = mapa.nascimento_azul[0]
	var inalcancaveis: Array = []
	for ponto in mapa.pontos_patrulha:
		var caminho: PackedVector3Array = NavigationServer3D.map_get_path(nav, azul, ponto, true)
		if caminho.is_empty() or Vector2(caminho[caminho.size() - 1].x, caminho[caminho.size() - 1].z).distance_to(Vector2(ponto.x, ponto.z)) > 0.5:
			inalcancaveis.append(ponto)
	_check("todos os pontos de patrulha são alcançáveis a partir do nascimento azul", inalcancaveis.is_empty(), str(inalcancaveis))


func _corpos(no: Node) -> int:
	var total := 1 if no is StaticBody3D else 0
	for filho in no.get_children():
		total += _corpos(filho)
	return total


## Quantas janelas de vidro (Vidro) há dentro do nó.
func _conta_vidros(no: Node) -> int:
	var total := 1 if no is Vidro else 0
	for filho in no.get_children():
		total += _conta_vidros(filho)
	return total


## Quantos nós do grupo dado há dentro do nó.
func _conta_grupo(no: Node, grupo: StringName) -> int:
	var total := 1 if no.is_in_group(grupo) else 0
	for filho in no.get_children():
		total += _conta_grupo(filho, grupo)
	return total


## A chuva é um arquivo OGG em laço, com trovão, tocando desde o começo (CC0, OpenGameArt).
func _testa_chuva(p) -> void:
	var chuva := p.get_node_or_null("Chuva") as AudioStreamPlayer
	_check("há um som de chuva com trovão no ambiente", chuva != null)
	if chuva == null:
		return
	var som := chuva.stream as AudioStreamOggVorbis
	_check("a chuva é uma gravação OGG em laço", som != null and som.loop)
	_check("a chuva toca sozinha desde o começo (autoplay)", chuva.autoplay and chuva.playing)
	_check("a gravação da chuva dura mais de 30 s, para o laço não soar repetido", som != null and som.get_length() > 30.0,
		"%.1f s" % (som.get_length() if som != null else 0.0))


func _testa_jogador(p) -> void:
	var j = p.jogador
	_check("a pistola é a arma inicial e está na mão", j.arma.id == &"pistola" and j._modelo_id == &"pistola")
	_check("a pistola na mão tem malhas de modelo", _conta_malhas(j._arma_visual) > 0, str(_conta_malhas(j._arma_visual)))

	# arma nova: o modelo da mão troca para o do fuzil
	p.partida.comprar(j, &"scar")
	await _fisica(3)
	_check("depois de comprar o SCAR-H, a arma na mão é o SCAR-H", j._modelo_id == &"scar" and j.arma.id == &"scar")
	_check("o SCAR-H na mão tem malhas de modelo", _conta_malhas(j._arma_visual) > 0, str(_conta_malhas(j._arma_visual)))
	# o SCAR-H: as malhas levam o material PBR do modelo (cor, normal, metal e rugosidade), e o clipe é o do próprio modelo
	var corpo := j._arma_visual.find_child("BODY_MAG", true, false) as MeshInstance3D
	var mat := corpo.get_surface_override_material(0) as StandardMaterial3D
	_check("o corpo do SCAR-H usa o material PBR com as texturas do modelo", mat != null and mat.albedo_texture != null
		and mat.normal_texture != null and mat.metallic_texture != null and mat.roughness_texture != null)
	# o pause() zera current_animation no Godot 4.6, então a checagem é a do clipe no modelo (o nome vem de MODELOS_ARMA)
	_check("o SCAR-H tem o clipe de animação do próprio modelo",
		j._animacao_arma != null and j._animacao_arma.has_animation(String(Jogador.MODELOS_ARMA[&"scar"]["clipe"])))
	# parado, a pose é o ponto de repouso; no tiro, vai ao ponto do disparo e volta; na recarga, percorre os pontos dela
	var segurar := float(Jogador.MODELOS_ARMA[&"scar"]["segurar"])
	var disparo := float(Jogador.MODELOS_ARMA[&"scar"]["disparo"])
	j.arma.municao = 20
	j._tempo = 10.0
	j._atualizar_visual(0.0)
	_check("parado, o SCAR-H fica no ponto de repouso do clipe",
		absf(j._animacao_arma.current_animation_position - segurar) < 1e-3, "%f" % j._animacao_arma.current_animation_position)
	j._coice.tiro(false)
	j._coice.avancar(0.04)
	j._atualizar_visual(0.0)
	_check("no pico do tiro, o clipe vai ao ponto do disparo (gatilho e culatra)",
		absf(j._animacao_arma.current_animation_position - disparo) < 1e-3, "%f" % j._animacao_arma.current_animation_position)
	j._coice.avancar(0.2)
	j._atualizar_visual(0.0)
	_check("depois do coice, o clipe volta ao repouso",
		absf(j._animacao_arma.current_animation_position - segurar) < 1e-3, "%f" % j._animacao_arma.current_animation_position)
	j.arma.iniciar_recarga(12.0)
	j._tempo = 13.3
	j._atualizar_visual(0.0)
	var meio: float = j._animacao_arma.current_animation_position
	_check("no meio da recarga, o clipe sai do repouso e percorre a recarga", absf(meio - segurar) > 0.5, "%f" % meio)
	j._tempo = 14.5
	j._atualizar_visual(0.0)
	var fim: float = j._animacao_arma.current_animation_position
	j._tempo = 14.7
	j._atirar_se_preciso()
	j._atualizar_visual(0.0)
	_check("no fim da recarga, a pose não salta", absf(j._animacao_arma.current_animation_position - fim) < 0.05,
		"%f contra %f" % [j._animacao_arma.current_animation_position, fim])
	j._atualizar_visual(0.25)
	_check("0,2 s depois da recarga, a pose volta ao repouso",
		absf(j._animacao_arma.current_animation_position - segurar) < 1e-3, "%f" % j._animacao_arma.current_animation_position)

	# superfície sob o pé: grama, cascalho e concreto
	var centro_grama := Mapa.ZONA_GRAMA.get_center()
	j.global_position = Vector3(centro_grama.x, 1.0, centro_grama.y)
	await _fisica(40)
	_check("em cima da grama, o piso é grama", j._superficie_sob_pe() == "grama", j._superficie_sob_pe())
	var antes: int = j.passos_dados
	j._dar_passo()
	_check("um passo na grama conta e guarda o piso", j.passos_dados == antes + 1 and j.superficie == "grama")
	var centro_cascalho := Mapa.ZONA_CASCALHO.get_center()
	j.global_position = Vector3(centro_cascalho.x, 1.0, centro_cascalho.y)
	await _fisica(40)
	_check("em cima do cascalho, o piso é cascalho", j._superficie_sob_pe() == "cascalho", j._superficie_sob_pe())
	j.global_position = Vector3(-10.0, 1.0, -10.0)
	await _fisica(40)
	_check("no concreto, o piso é concreto", j._superficie_sob_pe() == "concreto", j._superficie_sob_pe())

	# daqui para baixo o motor de física fica parado: a velocidade é dada à mão e a parte visual roda sozinha
	j.set_physics_process(false)
	j.mirando = false
	j.agachado = false
	_anda(j, 3.4, 0.5)
	var p0: int = j.passos_dados
	_anda(j, 3.4, 2.0)
	var andar: int = j.passos_dados - p0
	var taxa_andar := andar / 6.8

	j.agachado = true
	_anda(j, 1.6, 0.5)
	p0 = j.passos_dados
	_anda(j, 1.6, 2.0)
	var taticos: int = j.passos_dados - p0
	var taxa_tatico := taticos / 3.2
	_check("agachado, o passo é curto (mais passos por metro que andando)", taxa_tatico > taxa_andar * 1.3, "%.2f contra %.2f por m" % [taxa_tatico, taxa_andar])
	j.agachado = false

	_anda(j, 5.8, 0.5)
	p0 = j.passos_dados
	_anda(j, 5.8, 2.0)
	var correndo: int = j.passos_dados - p0
	var taxa_correr := correndo / 11.6
	_check("correndo, o passo é longo (menos passos por metro que andando)", taxa_correr < taxa_andar * 0.85, "%.2f contra %.2f por m" % [taxa_correr, taxa_andar])

	# balanço: andando é suave, correndo é forte, agachado fica mais quieto que andando
	_anda(j, 3.4, 0.5)
	var amp_andar := _balanco(j, 3.4, 1.0)
	_anda(j, 5.8, 0.5)
	var amp_correr := _balanco(j, 5.8, 1.0)
	j.agachado = true
	_anda(j, 1.6, 0.5)
	var amp_tatico := _balanco(j, 1.6, 1.0)
	j.agachado = false
	_check("correndo, o balanço da câmera é bem mais forte que andando", amp_correr > amp_andar * 2.5, "%.4f contra %.4f" % [amp_correr, amp_andar])
	_check("agachado, o balanço é mais quieto que andando", amp_tatico < amp_andar, "%.4f contra %.4f" % [amp_tatico, amp_andar])

	# correndo abre um pouco o campo de visão, como o corpo que acelera
	_anda(j, 5.8, 1.0)
	_check("correndo, o campo de visão abre", j.camera.fov > Jogador.FOV_NORMAL + 1.5, "%.2f" % j.camera.fov)

	# o olho de peixe é um parâmetro do shader, com valor padrão
	var lente: Shader = load("res://shaders/bodycam.gdshader")
	_check("o shader da câmera tem o olho de peixe", _tem_uniforme(lente, "fisheye"))
	var fonte := FileAccess.get_file_as_string("res://shaders/bodycam.gdshader")
	_check("o olho de peixe vem ligado (0,35)", fonte.contains("uniform float fisheye : hint_range(0.0, 1.0) = 0.35;"))
	j.set_physics_process(true)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_testa_sons()
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _quadros(8)
	p.jogador.dinheiro = 5000
	for b in p.bots:
		b.liberar(false)
	_testa_mapa(p)
	_testa_chuva(p)
	await _testa_cenario(p)
	await _testa_jogador(p)

	print("")
	if _falhas == 0:
		print("TESTES DE REALISMO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

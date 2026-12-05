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
	var nomes := ["tiro 9 mm", "tiro de AK-47", "recarga de pistola", "recarga de fuzil", "ferrolho"]
	var sons: Array = [Sons.tiro_9mm(), Sons.tiro_ak47(), Sons.recarga_pistola(), Sons.recarga_fuzil(), Sons.ferrolho()]
	for i in sons.size():
		var s: AudioStream = sons[i]
		_check("%s é um OGG (gravação)" % nomes[i], s is AudioStreamOggVorbis)
		_check("%s dura entre 0,3 e 3 s" % nomes[i], s.get_length() > 0.3 and s.get_length() < 3.0, "%.2f s" % s.get_length())
	_check("o tiro de 9 mm e o do AK-47 são gravações diferentes", sons[0] != sons[1])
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
	_check("a Glock é a arma inicial e está na mão", j.arma.id == &"glock" and j._modelo_id == &"glock")
	_check("a Glock na mão tem malhas de modelo", _conta_malhas(j._arma_visual) > 0, str(_conta_malhas(j._arma_visual)))

	# arma nova: o modelo da mão troca para o do AK-47
	p.partida.comprar(j, &"ak47")
	await _fisica(3)
	_check("depois de comprar o AK-47, a arma na mão é o AK-47", j._modelo_id == &"ak47" and j.arma.id == &"ak47")
	_check("o AK-47 na mão tem malhas de modelo", _conta_malhas(j._arma_visual) > 0, str(_conta_malhas(j._arma_visual)))
	# o AK-47 do CS2: o shader de arma nas malhas, e a recarga percorre a animação do próprio modelo, no tempo da recarga
	var corpo_ak := j._arma_visual.find_child("Object_7", true, false) as MeshInstance3D
	_check("a malha do AK-47 usa o shader de arma", corpo_ak != null
		and corpo_ak.get_surface_override_material(0) is ShaderMaterial)
	_check("o AK-47 tem a animação de recarga do modelo", j._animacao_arma != null and j._animacao_arma.has_animation("firstperson_reload"))
	# o pente (clip) sai do lugar no meio da recarga (progresso 0,385, perto de 0,95 s da animação de 2,46 s)
	var esqueleto := j._arma_visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var pente := esqueleto.find_bone("v_weapon_ak47_clip_0")
	# o pente chega cheio: só se recarrega com ele gasto, então gasta algumas balas antes
	j.arma.municao = 20
	j.arma.iniciar_recarga(10.0)
	j._tempo = 10.0
	j._atualizar_visual(0.0)
	var pose_inicio := esqueleto.get_bone_pose_position(pente)
	j._tempo = 11.0
	j._atualizar_visual(0.0)
	await _fisica(1)
	var pose_meio := esqueleto.get_bone_pose_position(pente)
	_check("no meio da recarga, o pente do modelo sai da pose inicial",
		pose_inicio.distance_to(pose_meio) > 0.5, str(pose_inicio.distance_to(pose_meio)))
	j.arma.concluir_recarga(12.7)
	j._tempo = 12.7
	j._atualizar_visual(0.0)
	await _fisica(1)
	_check("depois da recarga, o modelo volta à pose de repouso",
		esqueleto.get_bone_pose_position(pente).distance_to(pose_inicio) < 0.0001)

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

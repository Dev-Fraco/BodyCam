extends SceneTree
## Teste (headless) do realismo: sons de tiro, recarga e passo; o campo de grama (instancing); as lajes de superfície
## do mapa; o balanço da câmera (passo tático, andar e correr); o modelo da arma na mão e o olho de peixe.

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


func _pico(s: AudioStreamWAV) -> int:
	var dados: PackedByteArray = s.data
	var pico := 0
	for i in range(0, dados.size(), 2):
		pico = maxi(pico, absi(dados.decode_s16(i)))
	return pico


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
	var nomes := ["tiro 9mm", "tiro de fuzil", "recarga de carregador", "recarga de ferrolho"]
	var sons: Array = [Sons.tiro_9mm(), Sons.tiro_rifle(), Sons.recarga_carregador(), Sons.recarga_ferrolho()]
	for i in sons.size():
		var s: AudioStreamWAV = sons[i]
		_check("%s é 16 bits, mono, 44,1 kHz" % nomes[i], s.format == AudioStreamWAV.FORMAT_16_BITS and s.mix_rate == 44100 and not s.stereo)
		_check("%s tem volume de sobra" % nomes[i], _pico(s) > 15000, str(_pico(s)))
		_check("%s dura mais de 0,1 s" % nomes[i], s.data.size() > 2 * 4410, str(s.data.size()))
	_check("o tiro de fuzil soa diferente do 9mm", sons[0].data != sons[1].data)
	_check("a recarga de carregador soa diferente da de ferrolho", sons[2].data != sons[3].data)

	var concreto: Array = []
	var cascalho: Array = []
	for v in Sons.PASSO_VARIANTES:
		concreto.append(Sons.passo("concreto", v).data)
		cascalho.append(Sons.passo("cascalho", v).data)
	_check("o passo tem 3 variantes por piso", Sons.PASSO_VARIANTES == 3)
	_check("as variantes de passo em concreto não são iguais", concreto[0] != concreto[1] and concreto[1] != concreto[2])
	_check("passo em cascalho soa diferente do concreto", cascalho[0] != concreto[0] and cascalho[1] != concreto[1])


func _testa_grama() -> void:
	var g := Grama.new()
	g.area = Vector2(14.0, 14.0)
	g.densidade = 9.0
	root.add_child(g)
	await process_frame
	_check("grama: 9 lâminas por metro quadrado (1764 em 14×14 m)", g.quantidade() == 1764, str(g.quantidade()))
	var mmi: MultiMeshInstance3D = g.get_child(0)
	_check("a grama é uma malha instanciada (MultiMesh)", mmi.multimesh.instance_count == 1764 and mmi.multimesh.mesh is ArrayMesh)
	_check("a grama usa o shader de vento", mmi.material_override is ShaderMaterial and mmi.material_override.shader.resource_path == "res://shaders/grama.gdshader")
	var dentro := true
	for i in mmi.multimesh.instance_count:
		var o: Vector3 = mmi.multimesh.get_instance_transform(i).origin
		if absf(o.x) > 7.0 or absf(o.z) > 7.0:
			dentro = false
			break
	_check("todas as lâminas ficam dentro da área", dentro)
	_check("o shader de grama tem vento e rajada", _tem_uniforme(load("res://shaders/grama.gdshader"), "vento") and _tem_uniforme(load("res://shaders/grama.gdshader"), "rajada"))
	g.queue_free()


func _testa_mapa(p) -> void:
	var zonas := {}
	var marcadas := 0
	for no in p.mapa.regiao.get_children():
		if no.has_meta("superficie"):
			marcadas += 1
			zonas[String(no.get_meta("superficie"))] = no.global_position
	_check("o mapa tem exatamente duas lajes de superfície", marcadas == 2, str(marcadas))
	_check("a laje de grama fica no canto sudoeste", zonas.has("grama") and zonas["grama"].distance_to(Vector3(-25.0, 0.01, 15.0)) < 0.05)
	_check("a laje de cascalho fica no canto nordeste", zonas.has("cascalho") and zonas["cascalho"].distance_to(Vector3(25.0, 0.01, -18.0)) < 0.05)
	var campos := 0
	for c in p.mapa.get_children():
		if c is Grama:
			campos += 1
	_check("há um campo de grama no mapa", campos == 1, str(campos))


func _testa_jogador(p) -> void:
	var j = p.jogador
	# arma nova: o modelo da mão troca para o do fuzil
	p.partida.comprar(j, &"rifle")
	await _fisica(3)
	_check("depois de comprar o fuzil, a arma na mão é o fuzil", j._modelo_id == &"rifle" and j.arma.id == &"rifle")
	_check("o fuzil na mão tem malhas de modelo", _conta_malhas(j._arma_visual) > 0, str(_conta_malhas(j._arma_visual)))

	# superfície sob o pé: grama, cascalho e concreto
	j.global_position = Vector3(-25.0, 1.0, 15.0)
	await _fisica(40)
	_check("em cima da grama, o piso é grama", j._superficie_sob_pe() == "grama", j._superficie_sob_pe())
	var antes: int = j.passos_dados
	j._dar_passo()
	_check("um passo na grama conta e guarda o piso", j.passos_dados == antes + 1 and j.superficie == "grama")
	j.global_position = Vector3(25.0, 1.0, -18.0)
	await _fisica(40)
	_check("em cima do cascalho, o piso é cascalho", j._superficie_sob_pe() == "cascalho", j._superficie_sob_pe())
	j.global_position = Vector3(5.0, 1.0, 8.0)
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
	await _testa_grama()
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _quadros(8)
	p.jogador.dinheiro = 5000
	for b in p.bots:
		b.liberar(false)
	_testa_mapa(p)
	await _testa_jogador(p)

	print("")
	if _falhas == 0:
		print("TESTES DE REALISMO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

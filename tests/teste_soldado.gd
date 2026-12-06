extends SceneTree
## Teste (headless) do soldado do jogador. Confere os arquivos e as peças (as seis dos braços e a parte de baixo do corpo); que
## cada arma com braços do soldado prende as peças aos ossos do próprio rig, com as juntas encaixadas (o braço de cima termina
## no cotovelo, o de baixo no pulso); e, no jogador, o interruptor USAR_SOLDADO: ligado, os braços da arma são os do soldado e
## as pernas aparecem de pé (e somem agachado); desligado, volta o que havia antes.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_testar_arquivos()
	_testar_corpo()
	_testar_pecas_por_arma()
	await _testar_jogador()
	print("")
	if _falhas == 0:
		print("TESTES DO SOLDADO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## Os arquivos do soldado estão no lugar, e as peças dos braços se cobrem nas juntas que dividem (sem buraco no braço).
func _testar_arquivos() -> void:
	_check("o GLB dos braços do soldado existe", FileAccess.file_exists(Soldado.CENA_BRACOS))
	_check("o GLB do corpo do soldado existe", FileAccess.file_exists(Soldado.CENA_CORPO))
	_check("o JSON das medidas existe", FileAccess.file_exists(Soldado.MEDIDAS))
	var comprimentos: Dictionary = Soldado._medidas().get("comprimentos", {})
	var medidas_ok := true
	for lado in ["L", "R"]:
		for seg in ["sup", "ante", "mao"]:
			medidas_ok = medidas_ok and comprimentos.has(lado) and comprimentos[lado].has(seg) and float(comprimentos[lado][seg]) > 0.05
	_check("o JSON tem o comprimento (m) dos três segmentos de cada braço", medidas_ok)
	var raiz := (load(Soldado.CENA_BRACOS) as PackedScene).instantiate()
	root.add_child(raiz)
	var faltam := []
	var sem_juntas := []
	for lado in ["L", "R"]:
		for seg in ["sup", "ante", "mao"]:
			var nome := "%s_%s" % [seg, lado]
			var peca := raiz.find_child(nome, true, false) as MeshInstance3D
			if peca == null:
				faltam.append(nome)
				continue
			var caixa := peca.get_aabb()
			var medida: float = comprimentos[lado]["ante" if seg == "mao" else seg]
			# só as juntas que dividem duas peças importam: o cotovelo (sup e ante) e o pulso (ante e mao). No ombro não há
			# vizinha, então a peça de cima pode parar um pouco antes dele
			var coberta := true
			if seg == "sup":
				coberta = caixa.end.y >= medida
			elif seg == "ante":
				coberta = caixa.position.y <= 0.0 and caixa.end.y >= medida
			else:
				coberta = caixa.position.y <= 0.0
			if not coberta:
				sem_juntas.append("%s [de %.4f a %.4f; juntas em 0 e %.4f]" % [nome, caixa.position.y, caixa.end.y, medida])
	_check("o GLB traz as seis peças dos braços", faltam.is_empty(), str(faltam))
	_check("cada peça passa da junta que divide com a vizinha (cotovelo e pulso)", sem_juntas.is_empty(), str(sem_juntas))
	raiz.queue_free()


## A parte de baixo: começa nos pés (y = 0), fica abaixo dos olhos de pé, com folga, e centrada no corpo do jogador.
func _testar_corpo() -> void:
	var corpo := Soldado.criar_corpo()
	var malhas := corpo.find_children("*", "MeshInstance3D", true, false) if corpo != null else []
	_check("a parte de baixo do corpo carrega, com malha", corpo != null and not malhas.is_empty())
	if corpo == null or malhas.is_empty():
		return
	var caixa := AABB()
	for i in malhas.size():
		var mi := malhas[i] as MeshInstance3D
		var parte: AABB = mi.transform * mi.get_aabb()
		caixa = parte if i == 0 else caixa.merge(parte)
	var centro := caixa.get_center()
	_check("a parte de baixo começa nos pés (y = 0)", absf(caixa.position.y) < 0.01, "%.3f" % caixa.position.y)
	_check("a parte de baixo fica abaixo dos olhos de pé, com folga", caixa.end.y < Jogador.OLHOS_EM_PE - 0.3, "%.3f" % caixa.end.y)
	_check("a parte de baixo fica centrada no jogador", absf(centro.x) < 0.1 and absf(centro.z) < 0.1,
		"x %.3f z %.3f" % [centro.x, centro.z])
	corpo.free()


## Cada arma com braços do soldado: as seis peças se prendem aos ossos do próprio rig, e as juntas encaixam na pose de repouso.
func _testar_pecas_por_arma() -> void:
	var medidas: Dictionary = Soldado._medidas()["comprimentos"]
	for id in [&"pistola", &"scar", &"soco"]:
		var cfg: Dictionary = Jogador.MODELOS_ARMA[id]
		var modelo := (load(cfg["cena"]) as PackedScene).instantiate() as Node3D
		root.add_child(modelo)
		var presos := Soldado.prender_bracos(modelo, cfg["bracos_ossos"])
		_check("%s: prende seis peças aos braços do rig" % id, presos.size() == 6, str(presos.size()))
		for lado in ["L", "R"]:
			_checar_juntas(modelo, presos, cfg["bracos_ossos"][lado], medidas[lado], "%s %s" % [id, lado])
		root.remove_child(modelo)
		modelo.free()


## As juntas: a peça de cima começa no ombro e termina no cotovelo; a de baixo vai do cotovelo ao pulso; a mão começa no pulso
## e segue a direção do antebraço. O erro é medido em fração do tamanho do osso.
func _checar_juntas(modelo: Node3D, presos: Array, ossos: Dictionary, medidas: Dictionary, nome: String) -> void:
	var esqueleto := Soldado._esqueleto_com(modelo, String(ossos["sup"]))
	var p_sup := _peca_do_osso(presos, String(ossos["sup"]))
	var p_ante := _peca_do_osso(presos, String(ossos["ante"]))
	var p_mao := _peca_do_osso(presos, String(ossos["mao"]))
	if esqueleto == null or p_sup == null or p_ante == null or p_mao == null:
		_check("%s: cada osso do braço tem o seu esqueleto e a sua peça" % nome, false)
		return
	var r_sup := esqueleto.get_bone_global_rest(esqueleto.find_bone(String(ossos["sup"])))
	var r_ante := esqueleto.get_bone_global_rest(esqueleto.find_bone(String(ossos["ante"])))
	var r_mao := esqueleto.get_bone_global_rest(esqueleto.find_bone(String(ossos["mao"])))
	var ombro := r_sup.origin
	var cotovelo := r_ante.origin
	var pulso := r_mao.origin
	var tam_sup := ombro.distance_to(cotovelo)
	var tam_ante := cotovelo.distance_to(pulso)
	var fim_sup := (r_sup * p_sup.transform) * Vector3(0.0, float(medidas["sup"]), 0.0)
	var fim_ante := (r_ante * p_ante.transform) * Vector3(0.0, float(medidas["ante"]), 0.0)
	var ini_mao := (r_mao * p_mao.transform) * Vector3.ZERO
	var dir_sup := (r_sup.basis * p_sup.transform.basis * Vector3.UP).normalized()
	var dir_ante := (r_ante.basis * p_ante.transform.basis * Vector3.UP).normalized()
	var dir_mao := (r_mao.basis * p_mao.transform.basis * Vector3.UP).normalized()
	var dir_braco := (cotovelo - ombro).normalized()
	var dir_antebraco := (pulso - cotovelo).normalized()
	_check("%s: o braço de cima termina no cotovelo" % nome, fim_sup.distance_to(cotovelo) < 0.01 * tam_sup,
		"%.5f de %.5f" % [fim_sup.distance_to(cotovelo), tam_sup])
	_check("%s: o antebraço termina no pulso" % nome, fim_ante.distance_to(pulso) < 0.01 * tam_ante,
		"%.5f de %.5f" % [fim_ante.distance_to(pulso), tam_ante])
	_check("%s: a mão começa no pulso" % nome, ini_mao.distance_to(pulso) < 0.01 * tam_ante,
		"%.5f de %.5f" % [ini_mao.distance_to(pulso), tam_ante])
	_check("%s: as peças seguem a direção dos ossos" % nome,
		dir_sup.dot(dir_braco) > 0.999 and dir_ante.dot(dir_antebraco) > 0.999 and dir_mao.dot(dir_antebraco) > 0.999,
		"%.4f %.4f %.4f" % [dir_sup.dot(dir_braco), dir_ante.dot(dir_antebraco), dir_mao.dot(dir_antebraco)])


func _peca_do_osso(presos: Array, osso: String) -> Node3D:
	for att in presos:
		var anexo := att as BoneAttachment3D
		if anexo.bone_name == osso:
			return anexo.get_child(0) as Node3D
	return null


## No jogador: com USAR_SOLDADO, os braços de cada arma são os do soldado, e a parte de baixo aparece de pé e some agachado.
## Desligado, volta o que havia antes (os braços da arma, e nenhum corpo por baixo da câmera).
func _testar_jogador() -> void:
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	p.toque.ativo = false
	await _quadros(5)
	var j = p.jogador
	_check("o jogador tem a parte de baixo do corpo só com USAR_SOLDADO", (j._corpo_inferior != null) == Jogador.USAR_SOLDADO)
	j.pegar_arma(&"scar")
	await _quadros(3)
	_checar_bracos_na_mao(j, "FPS_Hands", "SCAR")
	j.pegar_arma(&"pistola")
	await _quadros(3)
	_checar_bracos_na_mao(j, "SCAR_Bracos_FP", "pistola")
	j.pegar_arma(&"soco")
	await _quadros(3)
	_checar_bracos_na_mao(j, "FPS_Hands", "soco")
	var ap: AnimationPlayer = j._animacao_arma
	_check("com o soco, a guarda segue tocando nos braços do PSX", ap != null and ap.current_animation == "guarda",
		"" if ap == null else ap.current_animation)
	if Jogador.USAR_SOLDADO:
		_check("de pé e vivo, a parte de baixo aparece", j._corpo_inferior.visible)
		Input.action_press(&"agachar")
		await _quadros(3)
		_check("agachado, a parte de baixo some", j.agachado and not j._corpo_inferior.visible)
		Input.action_release(&"agachar")
		await _quadros(3)
		_check("de pé de novo, ela volta", not j.agachado and j._corpo_inferior.visible)


func _checar_bracos_na_mao(j, nome_malha: String, arma: String) -> void:
	var malha := j.modelo_na_mao().find_child(nome_malha, true, false) as MeshInstance3D
	var pecas: Array = j.modelo_na_mao().find_children("ante_R", "MeshInstance3D", true, false)
	if Jogador.USAR_SOLDADO:
		_check("%s: os braços da arma ficam escondidos" % arma, malha != null and not malha.visible)
		_check("%s: as peças do soldado aparecem nos braços" % arma, pecas.size() == 1 and (pecas[0] as Node3D).is_visible_in_tree())
	else:
		_check("%s: sem o soldado, os braços da arma aparecem" % arma, malha != null and malha.visible)
		_check("%s: sem o soldado, não há peças do soldado" % arma, pecas.is_empty())

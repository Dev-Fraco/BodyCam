extends SceneTree
## Teste (headless) da troca de arma: os modelos das armas são montados em segundo plano e ficam na cena, escondidos quando
## não estão na mão. Pegar uma arma pronta é só mostrá-la (sem ler arquivo nem montar de novo). Ida e volta não criam modelos,
## o modelo escondido para de processar, e pegar a SCAR antes do pré-carregamento terminar mostra a SCAR sem duplicar modelos.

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


## Só o modelo `id` está visível; os outros estão escondidos e sem processar.
func _so_visivel(j, id: StringName) -> bool:
	for m in j._modelos.keys():
		var modelo: Node3D = j._modelos[m]
		if modelo.visible != (m == id):
			return false
		if (m != id) != (modelo.process_mode == Node.PROCESS_MODE_DISABLED):
			return false
	return true


## Quantos modelos de arma estão presos em _arma_visual (cada um deve aparecer uma vez só).
func _modelos_na_cena(j) -> int:
	var n := 0
	for c in j._arma_visual.get_children():
		if j._modelos.values().has(c):
			n += 1
	return n


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await process_frame
	p.toque.ativo = false
	var j = p.jogador

	var quadros := 0
	while not (j._modelos.has(&"scar") and j._modelos.has(&"soco")) and quadros < 3000:
		await process_frame
		quadros += 1
	_check("a SCAR e o soco ficam prontos em segundo plano, sem o jogador pegá-los",
		j._modelos.has(&"scar") and j._modelos.has(&"soco"), "%d quadros" % quadros)
	_check("a pistola, a arma da mão, está montada", j._modelos.has(&"pistola"))
	_check("só a pistola aparece; os outros modelos estão escondidos e parados", _so_visivel(j, &"pistola"))
	_check("cada modelo aparece uma vez só na cena das armas", _modelos_na_cena(j) == 3, str(_modelos_na_cena(j)))
	for id in [&"pistola", &"scar", &"soco"]:
		var presos: Array = j._modelos[id].find_children("*", "BoneAttachment3D", true, false)
		_check("%s: as seis peças do soldado estão presas aos ossos" % id, presos.size() == 6, str(presos.size()))

	# a troca: a SCAR já está pronta, então pegar é só mostrar, sem montar de novo
	var scar_antes = j._modelos[&"scar"]
	var filhos_antes: int = j._arma_visual.get_child_count()
	var t := Time.get_ticks_usec()
	j.pegar_arma(&"scar")
	j._atualizar_modelo()
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	_check("pegar a SCAR mostra o mesmo modelo que já estava pronto", j._modelos[&"scar"] == scar_antes)
	_check("pegar a SCAR pronta leva menos de 50 ms", ms < 50.0, "%.2f ms" % ms)
	_check("com a SCAR na mão, só ela aparece", _so_visivel(j, &"scar"))
	var segurar := float(Jogador.MODELOS_ARMA[&"scar"]["segurar"])
	_check("a SCAR entra no repouso do clipe dela", j._animacao_arma != null
		and absf(j._animacao_arma.current_animation_position - segurar) < 1e-3,
		"" if j._animacao_arma == null else "%f" % j._animacao_arma.current_animation_position)

	# ida e volta: nenhum modelo novo, nada cresce na cena das armas
	for i in 3:
		j.pegar_arma(&"pistola")
		j._atualizar_modelo()
		j.pegar_arma(&"scar")
		j._atualizar_modelo()
	_check("ida e volta não montam modelos novos", j._modelos.size() == 3 and j._modelos[&"scar"] == scar_antes)
	_check("ida e volta não aumentam a cena das armas", j._arma_visual.get_child_count() == filhos_antes,
		"%d contra %d" % [j._arma_visual.get_child_count(), filhos_antes])

	# o modelo escondido não anima: com a pistola na mão, a SCAR fica parada na pose em que foi escondida
	j.pegar_arma(&"pistola")
	j._atualizar_modelo()
	var ap_scar: AnimationPlayer = j._modelos[&"scar"].find_child("AnimationPlayer", true, false)
	var pose := ap_scar.current_animation_position
	await _quadros(5)
	_check("a SCAR escondida não avança a animação", absf(ap_scar.current_animation_position - pose) < 1e-6,
		"%f contra %f" % [ap_scar.current_animation_position, pose])

	# o soco segue com a guarda nos braços
	j.pegar_arma(&"soco")
	j._atualizar_modelo()
	await _quadros(2)
	_check("com o soco, a guarda toca nos braços", j._animacao_arma != null and j._animacao_arma.current_animation == "guarda")

	# pegar cedo: uma segunda partida pega a SCAR antes de o pré-carregamento terminar
	var p2 = cena.instantiate()
	root.add_child(p2)
	await process_frame
	p2.toque.ativo = false
	var j2 = p2.jogador
	j2.pegar_arma(&"scar")
	await _quadros(2)
	_check("pegar a SCAR cedo mostra a SCAR, mesmo sem o pré-carregamento pronto",
		j2._modelo_id == &"scar" and j2._modelos.has(&"scar") and j2._modelos[&"scar"].visible)
	var quadros2 := 0
	while not (j2._modelos.has(&"pistola") and j2._modelos.has(&"soco")) and quadros2 < 3000:
		await process_frame
		quadros2 += 1
	_check("depois do pré-carregamento, cada arma continua com um modelo só",
		j2._modelos.size() == 3 and _modelos_na_cena(j2) == 3, "%d modelos na cena" % _modelos_na_cena(j2))
	_check("a SCAR segue na mão depois do pré-carregamento", j2._modelo_id == &"scar" and _so_visivel(j2, &"scar"))

	print("")
	if _falhas == 0:
		print("TESTES DA TROCA DE ARMA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

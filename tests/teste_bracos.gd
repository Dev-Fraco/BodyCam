extends SceneTree
## Teste (headless) dos braços do soco: o GLB traz a malha das mãos (FPS_Hands), com o esqueleto, e os quatro clipes (guarda,
## andar e os dois golpes). Na mão, a guarda e o andar rodam em loop, e cada soco toca um golpe, alternando o braço.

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
	var cfg: Dictionary = Jogador.MODELOS_ARMA.get(&"soco", {})
	_check("o soco usa o modelo dos braços", bool(cfg.get("bracos", false)))
	var glb: PackedScene = load(String(cfg.get("cena", "")))
	_check("o GLB dos braços carrega", glb != null)
	if glb != null:
		var raiz: Node = glb.instantiate()
		root.add_child(raiz)
		var malha := raiz.find_child("FPS_Hands", true, false) as MeshInstance3D
		_check("a malha das mãos é a FPS_Hands, com esqueleto", malha != null and malha.skin != null)
		var sk := raiz.find_child("Skeleton3D", true, false) as Skeleton3D
		_check("o esqueleto tem as duas mãos", sk != null and sk.find_bone("hand.L") >= 0 and sk.find_bone("hand.R") >= 0)
		var ap_glb := raiz.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for nome in ["guarda", "andar", "soco_esquerdo", "soco_direito"]:
			_check("o clipe '%s' está no GLB" % nome, ap_glb != null and ap_glb.has_animation(nome))
		raiz.queue_free()

	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	p.toque.ativo = false
	await _quadros(5)
	var jogador = p.jogador
	jogador.pegar_arma(&"soco")
	await _quadros(3)
	var ap: AnimationPlayer = jogador._animacao_arma
	if ap == null:
		_check("com o soco na mão há um AnimationPlayer", false)
	else:
		_check("com o soco na mão, a guarda é o repouso", ap.current_animation == "guarda", ap.current_animation)
		_check("a guarda roda em loop", ap.get_animation("guarda").loop_mode == Animation.LOOP_LINEAR)
		_check("o andar roda em loop", ap.get_animation("andar").loop_mode == Animation.LOOP_LINEAR)
		jogador.disparar()
		_check("o primeiro golpe é do braço esquerdo", ap.current_animation == "soco_esquerdo", ap.current_animation)
		await _quadros(35)
		_check("passada a cadência, a guarda volta", ap.current_animation == "guarda", ap.current_animation)
		jogador.disparar()
		_check("o segundo golpe é do braço direito", ap.current_animation == "soco_direito", ap.current_animation)

	print("")
	if _falhas == 0:
		print("TESTES DOS BRAÇOS PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

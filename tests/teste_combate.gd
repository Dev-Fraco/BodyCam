extends SceneTree
## Teste (headless) do combate: tiro que acerta, cabeça, parede que protege, colete, morte e reviver.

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
	var mundo := Node3D.new()
	root.add_child(mundo)

	var atirador := Combatente.new()
	atirador.configurar("A", 0)
	mundo.add_child(atirador)
	var alvo := Combatente.new()
	alvo.configurar("B", 1)
	mundo.add_child(alvo)
	alvo.global_position = Vector3(0.0, 0.0, -10.0)
	await _quadros(3)

	var r: Dictionary = Balistica.atirar(atirador, Vector3(0.0, 1.2, 0.0), Vector3(0.0, 0.0, -1.0))
	_check("tiro no peito acerta o alvo", r["alvo"] == alvo)
	_check("tiro no peito não é cabeça", not bool(r["cabeca"]))
	alvo.tomar_dano(33.0, false, atirador, "Rifle")
	_check("dano no peito tira 33 de vida", is_equal_approx(alvo.vida, 67.0), str(alvo.vida))

	r = Balistica.atirar(atirador, Vector3(0.0, 1.7, 0.0), Vector3(0.0, 0.0, -1.0))
	_check("tiro na altura da cabeça conta como cabeça", bool(r["cabeca"]))

	alvo.reviver(Vector3(0.0, 0.0, -10.0), 0.0)
	await _quadros(2)
	_check("reviver devolve a vida cheia", is_equal_approx(alvo.vida, 100.0))

	alvo.colete = 100.0
	alvo.tomar_dano(40.0, false, atirador, "Rifle")
	_check("colete reduz o dano pela metade", is_equal_approx(alvo.vida, 80.0), str(alvo.vida))

	var parede := StaticBody3D.new()
	parede.position = Vector3(0.0, 1.0, -5.0)
	var colisor := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(4.0, 2.0, 0.4)
	colisor.shape = forma
	parede.add_child(colisor)
	mundo.add_child(parede)
	await _quadros(2)
	r = Balistica.atirar(atirador, Vector3(0.0, 1.2, 0.0), Vector3(0.0, 0.0, -1.0))
	_check("parede bloqueia o tiro", r["alvo"] == null and float(r["distancia"]) < 6.0, str(r["distancia"]))
	parede.free()
	await _quadros(2)

	var mortes: Array = []
	alvo.morreu.connect(func(q, c, a, h): mortes.append([q, c, a, h]))
	alvo.tomar_dano(999.0, false, atirador, "Rifle")
	_check("morte: vivo vira falso", not alvo.vivo)
	_check("morte: o sinal diz quem matou e com que arma",
		mortes.size() == 1 and mortes[0][1] == atirador and mortes[0][2] == "Rifle")
	alvo.tomar_dano(10.0, false, atirador, "Rifle")
	_check("morto não toma mais dano", alvo.vida == 0.0 and mortes.size() == 1)

	print("")
	if _falhas == 0:
		print("TESTES DE COMBATE PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

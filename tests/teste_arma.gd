extends SceneTree
## Teste (headless) das armas: catálogo (Glock e AK-47), cadência, tiro único e rajada, dispersão, recarga e preços.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	var glock := Arma.new(&"glock")
	var ak := Arma.new(&"ak47")
	_check("o catálogo tem só a Glock e o AK-47", Arma.CATALOGO.size() == 2)
	_check("a submetralhadora saiu do catálogo", not Arma.CATALOGO.has(&"smg"))
	_check("AK-47 é automático e Glock não é", ak.auto and not glock.auto)
	_check("Glock começa com pente cheio (17 tiros)", glock.municao == 17, str(glock.municao))
	_check("catálogo: AK-47 custa 2700", Arma.CATALOGO[&"ak47"]["preco"] == 2700)
	_check("a Glock é a arma inicial", Arma.new().id == &"glock")
	_check("arma desconhecida cai na Glock", Arma.new(&"bazuca").id == &"glock")

	_check("pode atirar no começo", glock.pode_atirar(0.0))
	glock.registrar_tiro(0.0)
	_check("cadência: não atira de novo logo depois", not glock.pode_atirar(0.05))
	_check("cadência: atira de novo depois do intervalo", glock.pode_atirar(0.2))

	# o primeiro tiro de um aperto do gatilho é único; o que vem depois, no mesmo aperto, é rajada (o coice é da Coice)
	_check("o primeiro tiro do aperto não é rajada", not ak.em_rajada())
	var parado_antes: float = ak.dispersao(0.0, false, false)
	ak.registrar_tiro(0.0)
	_check("o tiro seguinte, no mesmo aperto, é rajada", ak.em_rajada())
	for i in 9:
		ak.registrar_tiro(float(i + 1))
	_check("a dispersão cresce com os tiros seguidos", ak.dispersao(0.0, false, false) > parado_antes)
	ak.parar()
	_check("soltar o gatilho acaba a rajada", not ak.em_rajada())
	_check("e a dispersão volta ao início", is_equal_approx(ak.dispersao(0.0, false, false), parado_antes))

	var parado: float = ak.dispersao(0.0, false, false)
	_check("andar aumenta a dispersão", ak.dispersao(1.0, false, false) > parado)
	_check("agachar reduz a dispersão", ak.dispersao(0.0, true, false) < parado)
	_check("mirar reduz a dispersão", ak.dispersao(0.0, false, true) < parado)

	var r := Arma.new(&"ak47")
	r.registrar_tiro(0.0)
	var reserva_antes: int = r.reserva
	_check("recarga do AK começa com pente faltando", r.iniciar_recarga(2.0))
	_check("não conclui a recarga antes do tempo", not r.concluir_recarga(3.0))
	_check("conclui a recarga depois do tempo", r.concluir_recarga(20.0))
	_check("recarga do AK enche o pente (30)", r.municao == 30, str(r.municao))
	_check("recarga gasta da reserva", r.reserva == reserva_antes - 1, str(r.reserva))
	_check("não recarrega com pente cheio", not r.iniciar_recarga(21.0))

	var g := Arma.new(&"glock")
	g.registrar_tiro(0.0)
	_check("recarga da Glock enche o pente de 17", g.iniciar_recarga(1.0) and g.concluir_recarga(10.0) and g.municao == 17,
		str(g.municao))

	print("")
	if _falhas == 0:
		print("TESTES DE ARMA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

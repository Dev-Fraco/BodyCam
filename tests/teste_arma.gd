extends SceneTree
## Teste (headless) das armas: catálogo (pistola e SCAR-H), cadência, tiro único e rajada, dispersão, recarga e preços.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	var glock := Arma.new(&"pistola")
	var ak := Arma.new(&"scar")
	_check("o catálogo tem a pistola, o SCAR-H e o soco", Arma.CATALOGO.size() == 3)
	_check("a submetralhadora saiu do catálogo", not Arma.CATALOGO.has(&"smg"))
	_check("SCAR-H é automático e a pistola não é", ak.auto and not glock.auto)
	_check("a pistola começa com pente cheio (17 tiros)", glock.municao == 17, str(glock.municao))
	_check("catálogo: SCAR-H e pistola são grátis por enquanto", Arma.CATALOGO[&"scar"]["preco"] == 0 and Arma.CATALOGO[&"pistola"]["preco"] == 0)
	_check("os nomes da HUD são Pistola e SCAR-H", glock.nome == "Pistola" and ak.nome == "SCAR-H", glock.nome + " / " + ak.nome)
	_check("a pistola é a arma inicial", Arma.new().id == &"pistola")
	_check("arma desconhecida cai na pistola", Arma.new(&"bazuca").id == &"pistola")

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

	var r := Arma.new(&"scar")
	r.registrar_tiro(0.0)
	var reserva_antes: int = r.reserva
	_check("recarga do SCAR-H começa com pente faltando", r.iniciar_recarga(2.0))
	_check("não conclui a recarga antes do tempo", not r.concluir_recarga(3.0))
	_check("conclui a recarga depois do tempo", r.concluir_recarga(20.0))
	_check("recarga do SCAR-H enche o pente (30)", r.municao == 30, str(r.municao))
	_check("recarga gasta da reserva", r.reserva == reserva_antes - 1, str(r.reserva))
	_check("não recarrega com pente cheio", not r.iniciar_recarga(21.0))

	var g := Arma.new(&"pistola")
	g.registrar_tiro(0.0)
	_check("recarga da pistola enche o pente de 17", g.iniciar_recarga(1.0) and g.concluir_recarga(10.0) and g.municao == 17,
		str(g.municao))

	# o soco: corpo a corpo, sem munição nem bala; cada soco segue a cadência e não pede recarga
	var soco := Arma.new(&"soco")
	_check("o soco é corpo a corpo, e a pistola e o SCAR-H não são", soco.corpo_a_corpo and not glock.corpo_a_corpo and not ak.corpo_a_corpo)
	_check("o soco não tem munição, reserva nem preço", soco.municao == 0 and soco.reserva == 0 and soco.preco == 0)
	_check("o soco pode socar agora e tem alcance", soco.pode_atirar(0.0) and soco.alcance > 0.0)
	soco.registrar_tiro(0.0)
	_check("o soco não gasta munição e a cadência segura o próximo", soco.municao == 0 and not soco.pode_atirar(0.1) and soco.pode_atirar(0.5))
	_check("o soco não recarrega", not soco.iniciar_recarga(1.0))

	# munição infinita (o jogador): o tiro não gasta o pente nem a reserva, e a recarga nem começa, porque o pente fica cheio
	var inf := Arma.new(&"scar")
	inf.infinita = true
	for i in 40:
		inf.registrar_tiro(float(i))
	_check("munição infinita: o pente não cai com os tiros", inf.municao == 30, str(inf.municao))
	_check("munição infinita: a reserva não cai", inf.reserva == 90, str(inf.reserva))
	_check("munição infinita: não começa recarga", not inf.iniciar_recarga(100.0) and not inf.recarregando())
	_check("munição infinita: continua pronta para atirar", inf.pode_atirar(200.0))
	# um pente já baixo também não gasta e não recarrega, porque é infinito
	var baixa := Arma.new(&"pistola")
	baixa.infinita = true
	baixa.municao = 3
	baixa.registrar_tiro(0.0)
	_check("munição infinita: um pente baixo não gasta e não recarrega", baixa.municao == 3 and not baixa.iniciar_recarga(1.0),
		str(baixa.municao))
	# sem a munição infinita, o tiro gasta o pente como antes
	var contada := Arma.new(&"pistola")
	contada.registrar_tiro(0.0)
	_check("sem munição infinita, o tiro gasta o pente", contada.municao == 16 and not contada.infinita, str(contada.municao))

	print("")
	if _falhas == 0:
		print("TESTES DE ARMA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

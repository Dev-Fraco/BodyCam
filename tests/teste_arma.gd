extends SceneTree
## Teste (headless) das armas: catálogo, cadência, recuo crescente, dispersão, recarga e preços.

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	var smg := Arma.new(&"smg")
	var pistola := Arma.new(&"pistola")
	_check("SMG é automática e pistola não é", smg.auto and not pistola.auto)
	_check("pistola começa com pente cheio", pistola.municao == 13, str(pistola.municao))
	_check("catálogo: rifle custa 2700", Arma.CATALOGO[&"rifle"]["preco"] == 2700)
	_check("arma desconhecida cai na pistola", Arma.new(&"bazuca").id == &"pistola")

	_check("pode atirar no começo", pistola.pode_atirar(0.0))
	pistola.registrar_tiro(0.0)
	_check("cadência: não atira de novo logo depois", not pistola.pode_atirar(0.05))
	_check("cadência: atira de novo depois do intervalo", pistola.pode_atirar(0.2))

	var rifle := Arma.new(&"rifle")
	var primeiro: Vector2 = rifle.registrar_tiro(0.0)
	var decimo := Vector2.ZERO
	for i in 9:
		decimo = rifle.registrar_tiro(float(i + 1))
	_check("recuo sobe com tiros seguidos", decimo.x > primeiro.x, "%.4f > %.4f" % [decimo.x, primeiro.x])
	rifle.parar()
	var depois: Vector2 = rifle.registrar_tiro(20.0)
	_check("parar a rajada zera o recuo", is_equal_approx(depois.x, primeiro.x))

	var parado: float = rifle.dispersao(0.0, false, false)
	_check("andar aumenta a dispersão", rifle.dispersao(1.0, false, false) > parado)
	_check("agachar reduz a dispersão", rifle.dispersao(0.0, true, false) < parado)
	_check("mirar reduz a dispersão", rifle.dispersao(0.0, false, true) < parado)

	var r := Arma.new(&"rifle")
	r.registrar_tiro(0.0)
	var reserva_antes: int = r.reserva
	_check("recarga começa com pente faltando", r.iniciar_recarga(2.0))
	_check("não conclui a recarga antes do tempo", not r.concluir_recarga(3.0))
	_check("conclui a recarga depois do tempo", r.concluir_recarga(20.0))
	_check("recarga enche o pente", r.municao == 30, str(r.municao))
	_check("recarga gasta da reserva", r.reserva == reserva_antes - 1, str(r.reserva))
	_check("não recarrega com pente cheio", not r.iniciar_recarga(21.0))

	print("")
	if _falhas == 0:
		print("TESTES DE ARMA PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

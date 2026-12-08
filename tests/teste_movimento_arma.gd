extends SceneTree
## Teste (headless) dos clipes de movimento da pistola em primeira pessoa (ver scripts/jogador.gd, MODELOS_ARMA "movimento"):
## cada movimento (parado, andar, correr, mirar parado, mirar andando) tem um clipe que existe no modelo, a escolha do
## movimento sai da velocidade e da mira, e o clipe da pose de tiro e recarga ("Pistola") continua no modelo.

const JOGADOR := preload("res://scripts/jogador.gd")
const PISTOLA := "res://assets/modelos/pistola/pistola_fp.glb"

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	var cfg: Dictionary = JOGADOR.MODELOS_ARMA[&"pistola"]
	var movimento: Dictionary = cfg["movimento"]
	var chaves := ["parado", "andar", "correr", "mirar_parado", "mirar_andar"]
	var completo := true
	for c in chaves:
		if not movimento.has(c):
			completo = false
	_check("a pistola tem os cinco movimentos", completo)

	var modelo := (load(PISTOLA) as PackedScene).instantiate() as Node3D
	root.add_child(modelo)
	await process_frame
	var ap := modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var faltando := ""
	for c in chaves:
		if not ap.has_animation(movimento[c]):
			faltando += " " + movimento[c]
	_check("os clipes de movimento existem no modelo", faltando == "", faltando)
	_check("o clipe da pose de tiro e recarga continua no modelo", ap.has_animation(cfg["clipe"]), cfg["clipe"])

	var casos := [
		[0.0, false, "parado"], [0.03, false, "parado"], [0.5, false, "andar"], [0.7, false, "andar"],
		[1.0, false, "correr"], [0.0, true, "mirar_parado"], [0.5, true, "mirar_andar"], [1.0, true, "mirar_andar"],
	]
	var escolhas_certas := true
	var erros := ""
	for caso in casos:
		var obtido := String(JOGADOR.chave_de_movimento(caso[0], caso[1]))
		if obtido != caso[2]:
			escolhas_certas = false
			erros += " (%.2f, %s) -> %s" % [caso[0], str(caso[1]), obtido]
	_check("a chave do movimento sai da velocidade e da mira", escolhas_certas, erros)

	print("")
	if _falhas == 0:
		print("TESTE MOVIMENTO DA ARMA: TODAS AS VERIFICAÇÕES PASSARAM")
		quit(0)
	else:
		print("TESTE MOVIMENTO DA ARMA: %d FALHA(S)" % _falhas)
		quit(1)

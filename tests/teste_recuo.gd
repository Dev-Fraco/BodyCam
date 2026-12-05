extends SceneTree
## Teste (headless) do coice da arma: o tiro único (o cano sobe 3° e a coronha recua 2 cm), a rajada (1,5° a cada tiro,
## mergulho de 0,5° abaixo da posição de tiro e volta em milissegundos), o giro para os lados alternado a cada tiro, a
## rajada que não acumula, a posição de tiro que volta depois de cada coice, e o pulso (quanto do tiro está no pico).

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


## O coice t segundos depois de um tiro, começado da posição de tiro.
func _depois(rajada: bool, t: float) -> Coice:
	var c := Coice.new()
	c.tiro(rajada)
	c.avancar(t)
	return c


func _initialize() -> void:
	_run()


func _run() -> void:
	# o tiro único: o cano sobe 3° em 0,04 s e a coronha recua 2 cm; volta à posição de tiro em 0,16 s
	var sobe := _depois(false, 0.04)
	_check("o tiro único faz o cano subir 3°", is_equal_approx(sobe.angulo.x, PI / 60.0), "%f" % sobe.angulo.x)
	_check("o tiro único recua a coronha 2 cm", is_equal_approx(sobe.recuo, Coice.RECUO_COLHO_TIRO_UNICO), "%f" % sobe.recuo)
	_check("o recuo da coronha é pequeno (até 3 cm)", Coice.RECUO_COLHO_TIRO_UNICO <= 0.03)
	var volta := _depois(false, 0.16)
	_check("o tiro único volta à posição de tiro em 0,16 s", volta.angulo.length() < 0.0001 and absf(volta.recuo) < 0.0001,
		str(volta.angulo))

	# o tiro único nunca passa de 5° (um coice natural, não uma cambalhota) e não afunda: o cano não desce da posição de tiro
	var maior := -10.0
	var mais_baixo := 0.0
	var c_unico := Coice.new()
	c_unico.tiro(false)
	for i in 100:
		c_unico.avancar(0.002)
		maior = maxf(maior, c_unico.angulo.x)
		mais_baixo = minf(mais_baixo, c_unico.angulo.x)
	_check("o tiro único não passa de 5°", maior < PI / 36.0, "%f" % maior)
	_check("o tiro único não afunda abaixo da posição de tiro", mais_baixo > -0.0001, "%f" % mais_baixo)

	# a rajada: sobe 1,5° no tiro, afunda 0,5° abaixo da posição de tiro e volta, tudo em 0,135 s
	_check("a rajada sobe 1,5° a cada tiro", is_equal_approx(_depois(true, 0.03).angulo.x, PI / 120.0),
		"%f" % _depois(true, 0.03).angulo.x)
	_check("a rajada afunda 0,5° abaixo da posição de tiro", is_equal_approx(_depois(true, 0.075).angulo.x, -PI / 360.0),
		"%f" % _depois(true, 0.075).angulo.x)
	_check("a rajada volta à posição de tiro em 0,135 s", _depois(true, 0.135).angulo.length() < 0.0001,
		str(_depois(true, 0.135).angulo))

	var maior_r := -10.0
	var menor_r := 10.0
	var c_raj := Coice.new()
	c_raj.tiro(true)
	for i in 200:
		c_raj.avancar(0.001)
		maior_r = maxf(maior_r, c_raj.angulo.x)
		menor_r = minf(menor_r, c_raj.angulo.x)
	_check("a rajada não passa de 1,5° nem desce de −0,5°",
		absf(maior_r - PI / 120.0) < 0.001 and absf(menor_r + PI / 360.0) < 0.001, "%f / %f" % [maior_r, menor_r])

	# cada tiro da rajada sobe os mesmos 1,5° (a cadência do SCAR-H, 0,092 s): o coice não acumula
	var c_seq := Coice.new()
	var picos: Array = []
	for i in 10:
		c_seq.tiro(true)
		c_seq.avancar(0.03)
		picos.append(c_seq.angulo.x)
		c_seq.avancar(0.092 - 0.03)
	var iguais := true
	for p in picos:
		iguais = iguais and absf(float(p) - PI / 120.0) < 0.001
	_check("na rajada, cada tiro sobe 1,5° e nenhum acumula", iguais, str(picos))

	# o giro para os lados troca de lado a cada tiro, e é pequeno (1°, com 0,75° de inclinação para o mesmo lado)
	var c_lado := Coice.new()
	c_lado.tiro(true)
	c_lado.avancar(0.03)
	var primeiro: float = c_lado.angulo.y
	c_lado.tiro(true)
	c_lado.avancar(0.03)
	var segundo: float = c_lado.angulo.y
	_check("o giro para o lado troca de lado a cada tiro", primeiro > 0.0 and segundo < 0.0,
		"%f e %f" % [primeiro, segundo])
	_check("o giro para o lado é de 1°", is_equal_approx(absf(primeiro), PI / 180.0), "%f" % primeiro)
	_check("a inclinação vai para o mesmo lado do giro, de 0,75°",
		c_lado.angulo.z < 0.0 and is_equal_approx(absf(c_lado.angulo.z), PI / 240.0), "%f" % c_lado.angulo.z)

	# um tiro começa de onde a arma está: no meio de outro, a pose não salta
	var c_meio := Coice.new()
	c_meio.tiro(true)
	c_meio.avancar(0.05)
	var antes := c_meio.angulo
	c_meio.tiro(true)
	c_meio.avancar(0.0)
	_check("um tiro no meio de outro começa de onde a arma está (sem salto)", c_meio.angulo.is_equal_approx(antes),
		str(c_meio.angulo) + " contra " + str(antes))

	# o pulso: 1 no pico da subida, 0 na posição de tiro e depois do coice, e entre os dois no meio da volta
	_check("o pulso é 1 no pico do tiro único", is_equal_approx(_depois(false, 0.04).pulso, 1.0),
		"%f" % _depois(false, 0.04).pulso)
	_check("o pulso é 1 no pico da rajada", is_equal_approx(_depois(true, 0.03).pulso, 1.0), "%f" % _depois(true, 0.03).pulso)
	_check("o pulso é 0 antes de qualquer tiro", is_equal_approx(Coice.new().pulso, 0.0))
	var meio := _depois(false, 0.1)
	_check("o pulso cai durante a volta do tiro", meio.pulso > 0.0 and meio.pulso < 1.0, "%f" % meio.pulso)
	_check("o pulso volta a 0 quando o coice acaba", is_equal_approx(_depois(false, 0.5).pulso, 0.0))

	# depois de meio segundo o coice acabou, e repor() zera tudo
	var c_fim := Coice.new()
	c_fim.tiro(false)
	c_fim.avancar(0.5)
	_check("depois de meio segundo, o coice acabou", c_fim.angulo.length() < 0.0001 and absf(c_fim.recuo) < 0.0001)
	c_fim.tiro(true)
	c_fim.avancar(0.05)
	c_fim.repor()
	_check("repor() zera o coice", c_fim.angulo == Vector3.ZERO and c_fim.recuo == 0.0 and c_fim.pulso == 0.0)

	print("")
	if _falhas == 0:
		print("TESTES DO COICE PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

extends SceneTree
## Teste (headless) do coice da arma: o tiro único (o cano sobe 180° e a coronha recua um pouco), a rajada (30° a cada
## tiro, mergulho de 10° abaixo da posição de tiro e volta em milissegundos), o giro para os lados alternado a cada tiro,
## a rajada que não acumula, e a posição de tiro que volta depois de cada coice.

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
	# o tiro único: o cano sobe 180° em 0,04 s e a coronha recua 5 cm; volta à posição de tiro em 0,16 s
	var sobe := _depois(false, 0.04)
	_check("o tiro único faz o cano subir 180°", is_equal_approx(sobe.angulo.x, PI), "%f" % sobe.angulo.x)
	_check("o tiro único recua a coronha", is_equal_approx(sobe.recuo, Coice.RECUO_COLHO_TIRO_UNICO), "%f" % sobe.recuo)
	var volta := _depois(false, 0.16)
	_check("o tiro único volta à posição de tiro em 0,16 s", volta.angulo.length() < 0.0001 and absf(volta.recuo) < 0.0001,
		str(volta.angulo))

	# o tiro único não afunda: o cano nunca desce abaixo da posição de tiro
	var mais_baixo := 0.0
	var c_unico := Coice.new()
	c_unico.tiro(false)
	for i in 100:
		c_unico.avancar(0.002)
		mais_baixo = minf(mais_baixo, c_unico.angulo.x)
	_check("o tiro único não afunda abaixo da posição de tiro", mais_baixo > -0.0001, "%f" % mais_baixo)

	# a rajada: sobe 30° no tiro, afunda 10° abaixo da posição de tiro e volta, tudo em 0,135 s
	_check("a rajada sobe 30° a cada tiro", is_equal_approx(_depois(true, 0.03).angulo.x, PI / 6.0),
		"%f" % _depois(true, 0.03).angulo.x)
	_check("a rajada afunda 10° abaixo da posição de tiro", is_equal_approx(_depois(true, 0.075).angulo.x, -PI / 18.0),
		"%f" % _depois(true, 0.075).angulo.x)
	_check("a rajada volta à posição de tiro em 0,135 s", _depois(true, 0.135).angulo.length() < 0.0001,
		str(_depois(true, 0.135).angulo))

	var maior := -10.0
	var menor := 10.0
	var c_raj := Coice.new()
	c_raj.tiro(true)
	for i in 200:
		c_raj.avancar(0.001)
		maior = maxf(maior, c_raj.angulo.x)
		menor = minf(menor, c_raj.angulo.x)
	_check("a rajada não passa de 30° nem desce de −10°",
		absf(maior - PI / 6.0) < 0.001 and absf(menor + PI / 18.0) < 0.001, "%f / %f" % [maior, menor])

	# cada tiro da rajada sobe os mesmos 30° (a cadência do AK, 0,092 s): o coice não acumula
	var c_seq := Coice.new()
	var picos: Array = []
	for i in 10:
		c_seq.tiro(true)
		c_seq.avancar(0.03)
		picos.append(c_seq.angulo.x)
		c_seq.avancar(0.092 - 0.03)
	var iguais := true
	for p in picos:
		iguais = iguais and absf(float(p) - PI / 6.0) < 0.001
	_check("na rajada, cada tiro sobe 30° e nenhum acumula", iguais, str(picos))

	# o giro para os lados troca de lado a cada tiro, e é pequeno (5°, com 3° de inclinação para o mesmo lado)
	var c_lado := Coice.new()
	c_lado.tiro(true)
	c_lado.avancar(0.03)
	var primeiro: float = c_lado.angulo.y
	c_lado.tiro(true)
	c_lado.avancar(0.03)
	var segundo: float = c_lado.angulo.y
	_check("o giro para o lado troca de lado a cada tiro", primeiro > 0.0 and segundo < 0.0,
		"%f e %f" % [primeiro, segundo])
	_check("o giro para o lado é de 5°", is_equal_approx(absf(primeiro), PI / 36.0), "%f" % primeiro)
	_check("a inclinação vai para o mesmo lado do giro", c_lado.angulo.z < 0.0 and is_equal_approx(absf(c_lado.angulo.z), PI / 60.0),
		"%f" % c_lado.angulo.z)

	# um tiro começa de onde a arma está: no meio de outro, a pose não salta
	var c_meio := Coice.new()
	c_meio.tiro(true)
	c_meio.avancar(0.05)
	var antes := c_meio.angulo
	c_meio.tiro(true)
	c_meio.avancar(0.0)
	_check("um tiro no meio de outro começa de onde a arma está (sem salto)", c_meio.angulo.is_equal_approx(antes),
		str(c_meio.angulo) + " contra " + str(antes))

	# depois de meio segundo o coice acabou, e repor() zera tudo
	var c_fim := Coice.new()
	c_fim.tiro(false)
	c_fim.avancar(0.5)
	_check("depois de meio segundo, o coice acabou", c_fim.angulo.length() < 0.0001 and absf(c_fim.recuo) < 0.0001)
	c_fim.tiro(true)
	c_fim.avancar(0.05)
	c_fim.repor()
	_check("repor() zera o coice", c_fim.angulo == Vector3.ZERO and c_fim.recuo == 0.0)

	print("")
	if _falhas == 0:
		print("TESTES DO COICE PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)

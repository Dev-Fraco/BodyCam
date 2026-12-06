extends SceneTree
## Teste (headless) do campo de visão e da lente da câmera corporal: o FOV aberto (88 na vertical, 77 na mira), o centro com
## cerca de 79 graus (a lente tira um pouco dele), as laterais e a diagonal bem mais abertas que antes, o centro quase sem
## curvatura e os cantos caindo nos cantos da cena (sem faixa preta). A conta é a do shader, feita aqui em GDScript; no fim,
## o texto do shader é conferido para ver se ele faz a mesma conta.

const ASPECTO := 16.0 / 9.0
## o valor padrão do olho de peixe (shaders/bodycam.gdshader)
const OLHO_DE_PEIXE := 0.35

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	_testa_campo()
	_testa_lente()
	_testa_shader()
	print("")
	if _falhas == 0:
		print("TESTES DO CAMPO DE VISÃO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## A escala da lente num ponto de raio ao quadrado r2 (0 no centro, 1 no canto): 1 - beta no centro e 1 no canto.
static func _escala(r2: float, olho: float) -> float:
	var beta := olho * 0.4
	return (1.0 - beta) + beta * r2


## O raio ao quadrado de um ponto da tela (em UV a partir do centro), medido em pixels e normalizado: 0 no centro, 1 no canto.
static func _r2(c: Vector2) -> float:
	var p := c * Vector2(ASPECTO, 1.0)
	return p.length_squared() / (0.25 * (ASPECTO * ASPECTO + 1.0))


## Graus que uma linha de visão ocupa: tan_meio é a tangente do meio-ângulo, já com a escala da lente naquele ponto.
static func _graus(tan_meio: float) -> float:
	return rad_to_deg(2.0 * atan(tan_meio))


## O campo de visão: o normal e a mira, e quanto a tela mostra no centro, nas laterais e na diagonal.
func _testa_campo() -> void:
	var normal := Jogador.FOV_NORMAL
	var mira := Jogador.FOV_MIRA
	_check("o campo normal abriu (88 na vertical, era 72)", normal >= 86.0 and normal <= 92.0, "%.1f" % normal)
	_check("a mira fecha um pouco mais que o normal, sem virar luneta", mira < normal and mira > 70.0 and mira < 85.0,
		"%.1f" % mira)
	var razao := tan(deg_to_rad(normal) * 0.5) / tan(deg_to_rad(mira) * 0.5)
	_check("o zoom da mira segue o de antes (razão das tangentes perto de 1,21)", absf(razao - 1.21) < 0.02, "%.3f" % razao)

	var tan_v := tan(deg_to_rad(normal) * 0.5)
	var centro := _escala(0.0, OLHO_DE_PEIXE)
	var vertical_centro := _graus(tan_v * centro)
	_check("o centro mostra cerca de 79 graus na vertical (era 58)", vertical_centro >= 75.0, "%.1f graus" % vertical_centro)
	var horizontal_centro := _graus(tan_v * ASPECTO * centro)
	_check("o centro mostra mais de 105 graus na horizontal (era 89)", horizontal_centro >= 105.0,
		"%.1f graus" % horizontal_centro)
	_check("o centro não fica muito ampliado pela lente (zoom de 1,16, era 1,32)", 1.0 / centro <= 1.2, "%.3f" % (1.0 / centro))

	# a borda do meio do lado esquerdo (c = (-0,5, 0)): a linha vai até -0,5 vezes a escala, então a tangente é tan_v * aspecto * escala
	var lateral := _graus(tan_v * ASPECTO * _escala(_r2(Vector2(-0.5, 0.0)), OLHO_DE_PEIXE))
	_check("a borda do meio, nos lados, mostra mais de 115 graus (era 97)", lateral >= 115.0, "%.1f graus" % lateral)
	# os cantos: a escala vale 1, então o canto mostra a diagonal inteira da cena
	var diagonal := _graus(tan_v * sqrt(ASPECTO * ASPECTO + 1.0))
	_check("a diagonal mostra mais de 124 graus (era 112)", diagonal >= 124.0, "%.1f graus" % diagonal)


## A curvatura: o centro quase não curva, a curvatura cresce até a borda, e os cantos caem nos cantos da cena.
func _testa_lente() -> void:
	var centro := _escala(0.0, OLHO_DE_PEIXE)
	var perto := _escala(0.04, OLHO_DE_PEIXE) - centro
	_check("o centro quase não curva (um quinto do raio muda a escala em menos de 0,01)", perto < 0.01, "%.4f" % perto)
	_check("os cantos caem nos cantos da cena (escala 1), então não sobra faixa preta",
		absf(_escala(1.0, OLHO_DE_PEIXE) - 1.0) < 0.0001)
	# o meio do raio tem r2 = 0,25 (o raio é a raiz de r2, então metade do raio é um quarto do r2)
	var do_meio := _escala(1.0, OLHO_DE_PEIXE) - _escala(0.25, OLHO_DE_PEIXE)
	_check("a curvatura cresce para a borda (do meio do raio ao canto, a escala sobe mais de 0,08)", do_meio > 0.08,
		"%.3f" % do_meio)
	# o raio é em pixels: a borda do lado (na tela 16:9) está bem mais longe do centro que a de cima, então o círculo sai redondo
	var r_lado := _r2(Vector2(-0.5, 0.0))
	var r_topo := _r2(Vector2(0.0, -0.5))
	_check("o raio é medido em pixels: a borda do lado fica bem mais longe que a de cima", r_lado > r_topo + 0.4,
		"lado %.2f, topo %.2f" % [r_lado, r_topo])


## O shader faz a mesma conta: o raio em pixels, a escala 1 - beta no centro, e a falha de cor que segue a curvatura.
func _testa_shader() -> void:
	var fonte := FileAccess.get_file_as_string("res://shaders/bodycam.gdshader")
	_check("a lente mede o raio em pixels (p = c * (aspecto, 1)) e normaliza no canto",
		fonte.contains("vec2 p = c * vec2(aspecto, 1.0);")
		and fonte.contains("float r2 = dot(p, p) / (0.25 * (aspecto * aspecto + 1.0));"))
	_check("a escala da lente é 1 - beta no centro e cresce com r2 (o canto fica em 1)",
		fonte.contains("float beta = fisheye * 0.4;") and fonte.contains("vec2 curvo = c * ((1.0 - beta) + beta * r2);"))
	_check("a conta antiga da lente (no_canto, que espremia o centro) saiu do shader", not fonte.contains("no_canto"))
	_check("a falha de cor segue a curvatura (r2 ao quadrado): some em cima e embaixo", fonte.contains("float borda = r2 * r2;"))

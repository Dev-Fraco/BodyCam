class_name EfeitoGradeCinema
extends EfeitoRealismo
## Efeito 9, gradação de cor com cores naturais. Duas partes, cada uma no lugar onde o renderizador Mobile aplica bem:
##  - saturação e contraste: os ajustes do próprio Environment (adjustment_saturation e adjustment_contrast);
##  - curva por canal (elevação, ganho e temperatura): uma LUT 256×16 em adjustment_color_correction.
## Medido no Godot 4.7 (Mobile): a LUT é lida como uma tabela de 256 valores por canal. Cada canal de saída depende só do
## mesmo canal de entrada. Por isso a saturação, que mistura canais, não entra na LUT. Os padrões são discretos.

const LARGURA_LUT := 256
const ALTURA_LUT := 16

## Saturação: 1 mantém as cores; abaixo de 1 deixa mais cinza; acima, mais vivas.
var saturacao := 0.96
## Contraste: 1 mantém.
var contraste := 1.04
## Ganho por canal (multiplica as luzes).
var ganho := Color(1.0, 1.0, 1.0)
## Elevação por canal: o preto deixa de ser preto puro, como em filme.
var levantar := Color(0.0, 0.0, 0.0)
## Temperatura: positivo esquenta (mais vermelho, menos azul), negativo esfria. Vai de -1 a 1.
var temperatura := 0.0


func _init() -> void:
	nome = "grade_cinema"


func limites() -> Dictionary:
	return {"saturacao": [0.0, 1.5], "contraste": [0.5, 1.5], "temperatura": [-1.0, 1.0]}


## Ganho por canal que a temperatura acrescenta: no máximo 6% para cada lado, para não virar filtro.
func _ganho_temperatura() -> Color:
	return Color(1.0 + 0.06 * temperatura, 1.0, 1.0 - 0.06 * temperatura)


## Curva por canal: cada canal da entrada vai para o mesmo canal da saída, sem olhar os outros. Devolve a saída de
## uma entrada cinza (r = g = b = v) para cada canal, que é o que a LUT guarda na linha de v.
func classificar(entrada: Color) -> Color:
	var g := ganho * _ganho_temperatura()
	return Color(
		clampf(entrada.r * g.r + levantar.r * (1.0 - entrada.r), 0.0, 1.0),
		clampf(entrada.g * g.g + levantar.g * (1.0 - entrada.g), 0.0, 1.0),
		clampf(entrada.b * g.b + levantar.b * (1.0 - entrada.b), 0.0, 1.0))


## A LUT: na coluna x está o valor de entrada x/255; a cor dessa coluna é a curva de cada canal naquele valor. Todas as
## linhas são iguais. A intensidade mistura a curva com a identidade, então 0 não muda nada.
func gerar_lut() -> ImageTexture:
	var imagem := Image.create(LARGURA_LUT, ALTURA_LUT, false, Image.FORMAT_RGB8)
	var escala := float(LARGURA_LUT - 1)
	for x in LARGURA_LUT:
		var v := x / escala
		var entrada := Color(v, v, v)
		var saida := entrada.lerp(classificar(entrada), _forca(1.0))
		for y in ALTURA_LUT:
			imagem.set_pixel(x, y, saida)
	return ImageTexture.create_from_image(imagem)


## Liga a gradação no Environment. Saturação e contraste vão para os ajustes dele (com a intensidade aplicada); a LUT vai
## para a correção de cor. Os outros ajustes do Environment ficam neutros, para não gradar duas vezes.
func aplicar_ao_ambiente(ambiente: Environment) -> void:
	if ambiente == null:
		return
	var ligado := em_uso()
	ambiente.adjustment_enabled = ligado
	ambiente.adjustment_brightness = 1.0
	ambiente.adjustment_saturation = lerpf(1.0, saturacao, intensidade) if ligado else 1.0
	ambiente.adjustment_contrast = lerpf(1.0, contraste, intensidade) if ligado else 1.0
	ambiente.adjustment_color_correction = gerar_lut() if ligado else null

class_name CameraDesenho
extends RefCounted
## Desenho da câmera corporal, na tela lógica (720 px de altura): a moldura de cantos, o ponto do REC, o
## triângulo de aviso e a bateria. As medidas vêm do mockup. Os traços são pretos, com um halo branco fino em volta, para
## aparecer também sobre o escuro da cena. Os segmentos são funções puras, para o teste medir a folga dos blocos.

## Moldura: cada canto tem um braço horizontal e um vertical, a partir de um recuo da borda.
const RECUO_X := 46.0
const RECUO_Y := 42.0
const BRACO_X := 74.0
const BRACO_Y := 70.0
## Espessura do traço preto e do halo branco em volta dele (px).
const TRACO := 9.0
const HALO := 3.0
const RAIO_PONTO_REC := 8.0
## Bateria: a margem entre o corpo e as barras, e a folga entre elas.
const BAT_LARGURA := 52.0
const BAT_ALTURA := 26.0
const BAT_NUB := 5.0
const BAT_MARGEM := 6.0
const BAT_FOLGA := 3.0

const COR_TRACO := Color(0.0, 0.0, 0.0, 1.0)
const COR_HALO := Color(1.0, 1.0, 1.0, 0.75)
const COR_LUZ := Color(1.0, 1.0, 1.0, 1.0)
const COR_REC := Color(1.0, 0.16, 0.14, 1.0)
const COR_AVISO := Color(1.0, 0.82, 0.12, 1.0)
## A moldura escura de GoPro (os cantos pretos, no shader do filtro): o raio do arco, o recuo do centro e a borda macia,
## em alturas de 720 px. O shader faz a mesma conta (ver shaders/bodycam.gdshader).
const MOLDURA_RAIO := 0.265
const MOLDURA_RECUO := 0.02
const MOLDURA_SUAVE := 0.012


## Os oito braços da moldura, cada um como [início, fim] (pontos da tela lógica).
static func segmentos_moldura(tela: Vector2) -> Array:
	var segs: Array = []
	for sx in [1.0, -1.0]:
		for sy in [1.0, -1.0]:
			var canto := Vector2(RECUO_X if sx > 0.0 else tela.x - RECUO_X, RECUO_Y if sy > 0.0 else tela.y - RECUO_Y)
			segs.append([canto, canto + Vector2(sx * BRACO_X, 0.0)])
			segs.append([canto, canto + Vector2(0.0, sy * BRACO_Y)])
	return segs


static func desenhar_moldura(c: CanvasItem, tela: Vector2) -> void:
	_tracos(c, segmentos_moldura(tela), TRACO)


## A distância de um ponto às bordas, em alturas de 720 px da tela lógica: o uv (0 a 1) espelhado para os quatro cantos.
## É a entrada da máscara de cantos, a mesma conta do shader.
static func perto_da_borda(uv: Vector2, tela: Vector2) -> Vector2:
	return Vector2(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y)) * tela / 720.0


## Quanto de preto (0 a 1) cai num ponto, pela distância `perto` (ver perto_da_borda). Espelho do shader: zero nas bordas
## retas e dentro do arco; cresce até 1 para fora do arco, com a borda macia de MOLDURA_SUAVE.
static func mascara_moldura(perto: Vector2) -> float:
	var centro := MOLDURA_RAIO - MOLDURA_RECUO
	if perto.x > centro or perto.y > centro:
		return 0.0
	var distancia := (perto - Vector2(centro, centro)).length()
	var t := clampf((distancia - (MOLDURA_RAIO - MOLDURA_SUAVE)) / (2.0 * MOLDURA_SUAVE), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Traços de pontas redondas. Primeiro os halos de todos e depois os pretos: assim o halo de um braço não cobre o preto
## do outro no canto.
static func _tracos(c: CanvasItem, segs: Array, espessura: float) -> void:
	var largo := espessura + HALO * 2.0
	for s in segs:
		c.draw_line(s[0], s[1], COR_HALO, largo)
		c.draw_circle(s[0], largo * 0.5, COR_HALO)
		c.draw_circle(s[1], largo * 0.5, COR_HALO)
	for s in segs:
		c.draw_line(s[0], s[1], COR_TRACO, espessura)
		c.draw_circle(s[0], espessura * 0.5, COR_TRACO)
		c.draw_circle(s[1], espessura * 0.5, COR_TRACO)


static func desenhar_ponto_rec(c: CanvasItem, centro: Vector2) -> void:
	c.draw_circle(centro, RAIO_PONTO_REC + 2.0, COR_TRACO)
	c.draw_circle(centro, RAIO_PONTO_REC, COR_REC)


## O triângulo amarelo de aviso, com o ponto de exclamação preto.
static func desenhar_triangulo(c: CanvasItem, origem: Vector2, tam: Vector2) -> void:
	var topo := origem + Vector2(tam.x * 0.5, 0.0)
	var esq := origem + Vector2(0.0, tam.y)
	var direita := origem + tam
	c.draw_colored_polygon(PackedVector2Array([topo, direita, esq]), COR_AVISO)
	c.draw_polyline(PackedVector2Array([topo, direita, esq, topo]), COR_TRACO, 2.0)
	var x := origem.x + tam.x * 0.5
	c.draw_rect(Rect2(x - 2.2, origem.y + tam.y * 0.34, 4.4, tam.y * 0.36), COR_TRACO)
	c.draw_circle(Vector2(x, origem.y + tam.y * 0.82), 2.4, COR_TRACO)


## A bateria: o corpo com contorno, a ponta à direita e as barras por dentro. 'barras' (0 a 4) é quantas acendem.
static func desenhar_bateria(c: CanvasItem, origem: Vector2, barras: int) -> void:
	var corpo := Rect2(origem, Vector2(BAT_LARGURA, BAT_ALTURA))
	var ponta := Rect2(origem + Vector2(BAT_LARGURA, BAT_ALTURA * 0.5 - 5.0), Vector2(BAT_NUB, 10.0))
	c.draw_rect(corpo.grow(1.5), COR_TRACO, false, 4.0)
	c.draw_rect(corpo, COR_LUZ, false, 2.0)
	c.draw_rect(ponta.grow(1.0), COR_TRACO)
	c.draw_rect(ponta, COR_LUZ)
	var dentro := corpo.grow(-BAT_MARGEM)
	var largura := (dentro.size.x - 3.0 * BAT_FOLGA) / 4.0
	for i in 4:
		var x := dentro.position.x + float(i) * (largura + BAT_FOLGA)
		c.draw_rect(Rect2(x, dentro.position.y, largura, dentro.size.y), Color(1.0, 1.0, 1.0, 1.0 if i < barras else 0.2))

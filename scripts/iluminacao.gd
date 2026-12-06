class_name Iluminacao
extends RefCounted
## Luz da garagem (ver Mapa). Cada lâmpada do teto acende um SpotLight3D voltado para o piso, sem sombra, e tem um feixe
## visível: um cone elíptico do tamanho do tubo (shaders/feixe.gdshader). Os ruídos e as malhas são gerados aqui, em tempo
## de execução.

## O tubo da lâmpada tem 3,07 m no eixo X e 0,15 m de espessura. O feixe começa na face de baixo do tubo e abre por metro de
## queda: MEIA_TUBO é a meia extensão no topo (X ao longo do tubo, Z de lado a lado) e ABERTURA, quanto cresce por metro.
const MEIA_TUBO := Vector2(1.55, 0.074)
const ABERTURA := Vector2(0.4, 0.6)
## Foco: ângulo do centro à borda (no piso, um disco de uns 2,9 m de raio), alcance em metros e energia.
const ANGULO_FOCO := 34.0
const ALCANCE_FOCO := 9.0
const ENERGIA_FOCO := 4.5
const COR_LUZ := Color(1.0, 0.93, 0.82)
const COR_FEIXE := Color(1.0, 0.94, 0.82)
const INTENSIDADE_FEIXE := 0.03
## Face de cima do piso: o feixe termina nela.
const ALTURA_PISO := 0.027
const SEGMENTOS := 24
const TAMANHO_TEXTURA := 512

## Texturas e materiais já gerados, por chave: cada ruído é gerado uma vez (o Godot o faz numa thread).
static var _texturas: Dictionary = {}


## Ruído tileável, para a textura do feixe (gerada uma vez e guardada).
static func ruido(semente: int, frequencia: float) -> NoiseTexture2D:
	var chave := "ruido_%d_%f" % [semente, frequencia]
	if _texturas.has(chave):
		return _texturas[chave]
	var fonte := FastNoiseLite.new()
	fonte.seed = semente
	fonte.frequency = frequencia
	fonte.fractal_octaves = 4
	var textura := NoiseTexture2D.new()
	textura.width = TAMANHO_TEXTURA
	textura.height = TAMANHO_TEXTURA
	textura.seamless = true
	textura.noise = fonte
	_texturas[chave] = textura
	return textura


## Texturas do piso, geradas uma vez e guardadas: manchas de cor (escala grande), grãos do agregado (células) e o
## microrrelevo (mapa de normais). Tileáveis e com mipmaps, para o filtro anisotrópico ficar nítido de longe e de raspão.
static func textura_piso(tipo: String) -> NoiseTexture2D:
	var chave := "piso_" + tipo
	if _texturas.has(chave):
		return _texturas[chave]
	var fonte := FastNoiseLite.new()
	var tamanho := 1024
	var como_normal := false
	match tipo:
		"variacao":
			fonte.seed = 7
			fonte.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			fonte.frequency = 0.02
			fonte.fractal_octaves = 4
			tamanho = 512
		"agregado":
			fonte.seed = 13
			fonte.noise_type = FastNoiseLite.TYPE_CELLULAR
			fonte.frequency = 0.09
			fonte.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		_:
			fonte.seed = 23
			fonte.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			fonte.frequency = 0.035
			fonte.fractal_octaves = 5
			como_normal = true
	var textura := NoiseTexture2D.new()
	textura.width = tamanho
	textura.height = tamanho
	textura.seamless = true
	textura.generate_mipmaps = true
	textura.noise = fonte
	textura.as_normal_map = como_normal
	textura.bump_strength = 3.0
	_texturas[chave] = textura
	return textura


## O material do piso: a cor do concreto (a do material wet_road do GLB) com o verniz do shader piso_garagem.gdshader.
static func material_piso(cor: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/piso_garagem.gdshader")
	mat.set_shader_parameter("cor_concreto", cor)
	mat.set_shader_parameter("tex_variacao", textura_piso("variacao"))
	mat.set_shader_parameter("tex_agregado", textura_piso("agregado"))
	mat.set_shader_parameter("tex_normal", textura_piso("normal"))
	return mat


## O foco de uma lâmpada, sem sombra. O SpotLight3D ilumina para -Z, e a rotação de -90° em X o põe apontando para o piso.
static func criar_spot() -> SpotLight3D:
	var foco := SpotLight3D.new()
	foco.rotation.x = -PI * 0.5
	foco.light_color = COR_LUZ
	foco.light_energy = ENERGIA_FOCO
	foco.spot_range = ALCANCE_FOCO
	foco.spot_angle = ANGULO_FOCO
	foco.shadow_enabled = false
	return foco


## Cone elíptico: o topo (y = 0) tem a meia extensão do tubo e a base (y = -altura) tem a do piso. UV.y vai de 0 no topo a 1
## na base, e é o que o shader do feixe usa para saber a altura.
static func malha_feixe(meia_topo: Vector2, meia_base: Vector2, altura: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTOS:
		var a0 := TAU * float(i) / SEGMENTOS
		var a1 := TAU * float(i + 1) / SEGMENTOS
		var u0 := float(i) / SEGMENTOS
		var u1 := float(i + 1) / SEGMENTOS
		var t0 := Vector3(cos(a0) * meia_topo.x, 0.0, sin(a0) * meia_topo.y)
		var t1 := Vector3(cos(a1) * meia_topo.x, 0.0, sin(a1) * meia_topo.y)
		var b0 := Vector3(cos(a0) * meia_base.x, -altura, sin(a0) * meia_base.y)
		var b1 := Vector3(cos(a1) * meia_base.x, -altura, sin(a1) * meia_base.y)
		var n0 := Vector3(cos(a0), 0.5, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.5, sin(a1)).normalized()
		# dois triângulos por faixa do cone: (t0, b0, t1) e (t1, b0, b1)
		_vertice(st, t0, n0, Vector2(u0, 0.0))
		_vertice(st, b0, n0, Vector2(u0, 1.0))
		_vertice(st, t1, n1, Vector2(u1, 0.0))
		_vertice(st, t1, n1, Vector2(u1, 0.0))
		_vertice(st, b0, n0, Vector2(u0, 1.0))
		_vertice(st, b1, n1, Vector2(u1, 1.0))
	return st.commit()


static func _vertice(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)


## O feixe de uma lâmpada, com o topo na origem do nó (a face de baixo do tubo) e a base no piso, a altura metros abaixo.
static func criar_feixe(altura: float) -> MeshInstance3D:
	var malha := MeshInstance3D.new()
	malha.mesh = malha_feixe(MEIA_TUBO, MEIA_TUBO + Vector2(altura * ABERTURA.x, altura * ABERTURA.y), altura)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/feixe.gdshader")
	mat.set_shader_parameter("cor", COR_FEIXE)
	mat.set_shader_parameter("intensidade", INTENSIDADE_FEIXE)
	mat.set_shader_parameter("ruido", ruido(41, 0.05))
	malha.material_override = mat
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return malha

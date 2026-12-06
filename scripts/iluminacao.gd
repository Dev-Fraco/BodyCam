class_name Iluminacao
extends RefCounted
## Luz, piso molhado e fumaça da garagem (ver Mapa). Cada lâmpada do teto acende um SpotLight3D voltado para o piso, sem
## sombra, e tem um feixe visível: um cone elíptico do tamanho do tubo (shaders/feixe.gdshader). O piso usa as texturas
## grey_plaster_03 (assets/texturas/piso_garagem/) com o shader de poças (shaders/chao_molhado.gdshader). A fumaça são
## partículas macias que clareiam onde cruzam um feixe (shaders/fumaca.gdshader). Ruídos, malhas e partículas são gerados
## aqui, em tempo de execução; o piso é a exceção, com imagens do projeto.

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
const PARTICULAS := 200
const TAMANHO_TEXTURA := 512

## Texturas e materiais já gerados, por chave: cada ruído é gerado uma vez (o Godot o faz numa thread).
static var _texturas: Dictionary = {}


## Ruído tileável: para as manchas de umidade e as poças do piso, e para o feixe.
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


## Material do piso: o reboco cinza das texturas grey_plaster_03 (4K) e o shader de poças. Os ruídos das poças e da umidade
## são gerados aqui.
static func material_chao() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/chao_molhado.gdshader")
	var base := "res://assets/texturas/piso_garagem/grey_plaster_03_"
	mat.set_shader_parameter("tex_cor", load(base + "diff_4k.jpg"))
	mat.set_shader_parameter("tex_normal", load(base + "nor_4k.webp"))
	mat.set_shader_parameter("tex_rug_ao", load(base + "rough_ao_4k.jpg"))
	mat.set_shader_parameter("tex_altura", load(base + "disp_4k.png"))
	# poças de uns 50 cm a 1 m (o ruído tem cerca de 6 manchas por tile de 5 m); a umidade vem em manchas de uns metros
	mat.set_shader_parameter("ruido_mancha", ruido(11, 0.012))
	mat.set_shader_parameter("ruido_umidade", ruido(3, 0.03))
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


## Sprite de fumaça: um disco de borda macia, com ruído para não parecer uma bola. Gerado uma vez.
static func textura_puff() -> ImageTexture:
	if _texturas.has("puff"):
		return _texturas["puff"]
	var n := 64
	var imagem := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fonte := FastNoiseLite.new()
	fonte.seed = 7
	fonte.frequency = 0.08
	fonte.fractal_octaves = 3
	for y in n:
		for x in n:
			var d := (Vector2(x + 0.5, y + 0.5) / float(n)) * 2.0 - Vector2.ONE
			var falta := clampf(1.0 - d.length(), 0.0, 1.0)
			var veu := 0.6 + 0.4 * fonte.get_noise_2d(x, y)
			imagem.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(falta * falta * veu * 1.4, 0.0, 1.0)))
	var textura := ImageTexture.create_from_image(imagem)
	_texturas["puff"] = textura
	return textura


## Fumaça ambiental: partículas macias, de tamanhos e velocidades variados, que derivam devagar pela garagem. bases são as
## faces de baixo dos tubos (o shader calcula os feixes com elas). A fumaça fica entre o piso e uns 4 m.
static func criar_fumaca(bases: PackedVector3Array) -> GPUParticles3D:
	var lampadas := PackedVector4Array()
	var altura := 0.0
	for b in bases:
		lampadas.append(Vector4(b.x, b.y, b.z, 0.0))
		altura = maxf(altura, b.y - ALTURA_PISO)
	var particulas := GPUParticles3D.new()
	particulas.name = "Fumaca"
	particulas.amount = PARTICULAS
	particulas.lifetime = 45.0
	particulas.preprocess = 45.0
	particulas.visibility_aabb = AABB(Vector3(-30.0, -1.0, -32.0), Vector3(60.0, 8.0, 64.0))
	var processo := ParticleProcessMaterial.new()
	processo.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	processo.emission_box_extents = Vector3(24.0, 1.8, 28.0)
	processo.emission_shape_offset = Vector3(0.0, 2.4, 0.0)
	# deriva horizontal e devagar: a direção é no plano do piso, com pouco espalhamento; a turbulência dá o movimento irregular
	processo.direction = Vector3(1.0, 0.0, 0.2)
	processo.spread = 12.0
	processo.gravity = Vector3.ZERO
	processo.initial_velocity_min = 0.03
	processo.initial_velocity_max = 0.2
	processo.damping_min = 0.01
	processo.damping_max = 0.04
	processo.scale_min = 1.0
	processo.scale_max = 3.5
	processo.turbulence_enabled = true
	processo.turbulence_noise_strength = 0.6
	processo.turbulence_noise_scale = 3.0
	processo.turbulence_influence_min = 0.05
	processo.turbulence_influence_max = 0.2
	# cada partícula surge, fica e some devagar: o alfa sobe e desce ao longo da vida
	var degrade := Gradient.new()
	degrade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	degrade.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	var rampa := GradientTexture1D.new()
	rampa.gradient = degrade
	processo.color_ramp = rampa
	particulas.process_material = processo
	var malha := QuadMesh.new()
	malha.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fumaca.gdshader")
	mat.set_shader_parameter("puff", textura_puff())
	mat.set_shader_parameter("lampadas", lampadas)
	mat.set_shader_parameter("quantas", lampadas.size())
	mat.set_shader_parameter("altura_feixe", altura)
	mat.set_shader_parameter("meia_x", MEIA_TUBO.x)
	mat.set_shader_parameter("meia_z", MEIA_TUBO.y)
	mat.set_shader_parameter("abertura_x", ABERTURA.x)
	mat.set_shader_parameter("abertura_z", ABERTURA.y)
	malha.material = mat
	particulas.draw_pass_1 = malha
	return particulas

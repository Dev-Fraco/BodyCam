class_name Lanterna
extends Node3D
## Lanterna presa embaixo do cano da pistola e do SCAR (o soco não tem). Um corpo pequeno com a lente na frente, um foco
## estreito e forte (SpotLight3D, sem sombra) e o feixe visível em funil: o núcleo é branco-quente e a borda tem uma franja
## amarela, como num farol de verdade. A lanterna aponta para -Z, como o cano. O Jogador a posiciona (ver MODELOS_ARMA) e
## acende e apaga (ver Jogador.alternar_lanterna).

## Ângulo do centro à borda, em graus: um foco estreito, que fica forte no ponto. O feixe visível vai até COMPRIMENTO_FEIXE.
const ANGULO := 11.0
const ALCANCE := 22.0
const ENERGIA := 16.0
const COMPRIMENTO_FEIXE := 16.0
const COR := Color(1.0, 0.96, 0.88)
const COR_FRANJA := Color(1.0, 0.78, 0.28)
const INTENSIDADE_FEIXE := 0.07
## Tamanho do corpo (m), na escala do modelo da arma na mão.
const LARGURA := 0.034
const COMPRIMENTO := 0.07

## Recorte da luz (o projetor do foco), gerado uma vez: branco no centro e amarelado na borda.
static var _franja: ImageTexture

var ligada := false
var foco: SpotLight3D
var feixe: MeshInstance3D
var _mat_lente: StandardMaterial3D


func _init() -> void:
	var corpo := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(LARGURA, LARGURA, COMPRIMENTO)
	corpo.mesh = caixa
	corpo.material_override = _material(Color(0.05, 0.05, 0.055), 0.3, 0.45)
	add_child(corpo)
	# a lente fica na frente do corpo, virada para -Z (o cilindro tem o eixo em Y, então gira 90° em X)
	var lente := MeshInstance3D.new()
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = LARGURA * 0.4
	cilindro.bottom_radius = LARGURA * 0.4
	cilindro.height = 0.004
	lente.mesh = cilindro
	lente.rotation.x = PI * 0.5
	lente.position.z = -COMPRIMENTO * 0.5
	_mat_lente = _material(COR, 0.1, 0.2)
	_mat_lente.emission_enabled = true
	_mat_lente.emission = COR
	lente.material_override = _mat_lente
	add_child(lente)
	# o foco sai da face da lente, para -Z (sem rotação: o próprio nó já aponta para lá)
	foco = SpotLight3D.new()
	foco.light_color = COR
	foco.light_energy = ENERGIA
	foco.spot_range = ALCANCE
	foco.spot_angle = ANGULO
	foco.shadow_enabled = false
	foco.light_projector = _textura_franja()
	foco.position.z = -COMPRIMENTO * 0.5 - 0.002
	add_child(foco)
	# o feixe vai da lente até COMPRIMENTO_FEIXE, num funil que abre na mesma medida do foco
	feixe = MeshInstance3D.new()
	var raio := tan(deg_to_rad(ANGULO)) * COMPRIMENTO_FEIXE
	feixe.mesh = Iluminacao.malha_feixe(Vector2(0.01, 0.01), Vector2(raio, raio), COMPRIMENTO_FEIXE)
	feixe.rotation.x = PI * 0.5
	feixe.position.z = -COMPRIMENTO * 0.5 - 0.002
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lanterna.gdshader")
	mat.set_shader_parameter("cor_nucleo", COR)
	mat.set_shader_parameter("cor_franja", COR_FRANJA)
	mat.set_shader_parameter("intensidade", INTENSIDADE_FEIXE)
	feixe.material_override = mat
	feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(feixe)
	definir_ligada(false)


## Acende ou apaga: o foco, o feixe e a lente (que brilha quando acesa).
func definir_ligada(acesa: bool) -> void:
	ligada = acesa
	foco.visible = acesa
	feixe.visible = acesa
	_mat_lente.emission_energy_multiplier = 4.0 if acesa else 0.0


static func _textura_franja() -> ImageTexture:
	if _franja != null:
		return _franja
	var n := 128
	var imagem := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var d := (Vector2(x + 0.5, y + 0.5) / float(n)) * 2.0 - Vector2.ONE
			var r := d.length()
			var franja := smoothstep(0.72, 0.96, r)
			var dentro := 1.0 - smoothstep(0.92, 1.0, r)
			imagem.set_pixel(x, y, Color(dentro, dentro * lerpf(1.0, 0.78, franja), dentro * lerpf(1.0, 0.28, franja)))
	_franja = ImageTexture.create_from_image(imagem)
	return _franja


static func _material(cor: Color, metal: float, rugosidade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.metallic = metal
	m.roughness = rugosidade
	return m

class_name Grama
extends Node3D
## Um campo de grama numa área retangular: milhares de lâminas desenhadas numa só chamada (MultiMesh, instancing).
## Cada lâmina é dois triângulos cruzados, com altura e giro sorteados; o vento é feito no shader.

const SHADER := preload("res://shaders/grama.gdshader")

## Tamanho do campo em metros (x, z) e lâminas por metro quadrado.
var area := Vector2(14.0, 14.0)
var densidade := 9.0
var semente := 5


func _ready() -> void:
	var contagem := int(area.x * area.y * densidade)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _malha_lamina()
	mm.instance_count = contagem
	# a caixa da área inteira: o culling não precisa conferir cada lâmina
	mm.custom_aabb = AABB(Vector3(-area.x * 0.5, 0.0, -area.y * 0.5), Vector3(area.x, 1.2, area.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	for i in contagem:
		var pos := Vector3(rng.randf_range(-area.x * 0.5, area.x * 0.5), 0.0, rng.randf_range(-area.y * 0.5, area.y * 0.5))
		var altura := rng.randf_range(0.28, 0.62)
		var largura := rng.randf_range(0.8, 1.2)
		var base := Basis.from_scale(Vector3(largura, altura, largura)).rotated(Vector3.UP, rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(base, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mmi.material_override = mat
	add_child(mmi)


func quantidade() -> int:
	var mmi := _multimesh()
	return mmi.multimesh.instance_count if mmi != null else 0


func _multimesh() -> MultiMeshInstance3D:
	for c in get_children():
		if c is MultiMeshInstance3D:
			return c
	return null


## Lâmina: dois planos cruzados de 4 cm de base e 1 m de altura. A lâmina é mais larga no meio e afina até a ponta
## (não um espinho). UV.y vai de 0 (raiz) a 1 (ponta); o shader usa esse valor para o vento e para a cor.
static func _malha_lamina() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.02
	var meio := 0.55
	for giro in [0.0, 1.0]:
		var eixo := Vector3(1.0, 0.0, 0.0) if giro == 0.0 else Vector3(0.0, 0.0, 1.0)
		var base_e := -eixo * w
		var base_d := eixo * w
		var meio_e := -eixo * w * 0.8 + Vector3(0.0, meio, 0.0)
		var meio_d := eixo * w * 0.8 + Vector3(0.0, meio, 0.0)
		var ponta := Vector3(0.0, 1.0, 0.0)
		_vertice(st, base_e, 0.0)
		_vertice(st, base_d, 0.0)
		_vertice(st, meio_d, meio)
		_vertice(st, base_e, 0.0)
		_vertice(st, meio_d, meio)
		_vertice(st, meio_e, meio)
		_vertice(st, meio_e, meio)
		_vertice(st, meio_d, meio)
		_vertice(st, ponta, 1.0)
	return st.commit()


static func _vertice(st: SurfaceTool, pos: Vector3, altura: float) -> void:
	st.set_uv(Vector2(0.5, altura))
	st.add_vertex(pos)

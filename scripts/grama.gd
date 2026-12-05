class_name Grama
extends Node3D
## Um campo de grama numa área retangular: milhares de lâminas desenhadas numa só chamada (MultiMesh, instancing).
## Cada lâmina é dois triângulos cruzados, com altura e giro sorteados; o vento é feito no shader. A grama segue o relevo
## (altura) e não nasce nos retângulos excluídos (a casa e as zonas de piso, que têm campo próprio).

const SHADER := preload("res://shaders/grama.gdshader")

## Tamanho do campo em metros (x, z) e lâminas por metro quadrado.
var area := Vector2(14.0, 14.0)
var densidade := 9.0
var semente := 5
## Altura do terreno em (x, z), no mundo: a lâmina nasce sobre o relevo. Sem ela, o campo fica no plano do nó.
var altura := Callable()
## Retângulos (x, z), no mundo, onde não nasce grama.
var excluir: Array[Rect2] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var quadros: Array[Transform3D] = []
	var contagem := int(area.x * area.y * densidade)
	for i in contagem:
		var x := rng.randf_range(-area.x * 0.5, area.x * 0.5)
		var z := rng.randf_range(-area.y * 0.5, area.y * 0.5)
		var altura_lamina := rng.randf_range(0.28, 0.62)
		var largura := rng.randf_range(0.8, 1.2)
		var giro := rng.randf() * TAU
		var mundo := Vector2(x + position.x, z + position.z)
		if _excluida(mundo):
			continue
		var base := Basis.from_scale(Vector3(largura, altura_lamina, largura)).rotated(Vector3.UP, giro)
		# a base da lâmina fica um pouco acima do terreno, para não brigar com ele
		var y := _altura_em(mundo) - position.y + 0.02
		quadros.append(Transform3D(base, Vector3(x, y, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _malha_lamina()
	mm.instance_count = quadros.size()
	# a caixa da área inteira (com folga para o relevo): o culling não precisa conferir cada lâmina
	mm.custom_aabb = AABB(Vector3(-area.x * 0.5, -2.0, -area.y * 0.5), Vector3(area.x, 4.0, area.y))
	for i in quadros.size():
		mm.set_instance_transform(i, quadros[i])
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


func _excluida(ponto: Vector2) -> bool:
	for r in excluir:
		if r.has_point(ponto):
			return true
	return false


func _altura_em(ponto: Vector2) -> float:
	return altura.call(ponto.x, ponto.y) if altura.is_valid() else 0.0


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


static func _vertice(st: SurfaceTool, pos: Vector3, altura_v: float) -> void:
	st.set_uv(Vector2(0.5, altura_v))
	st.add_vertex(pos)

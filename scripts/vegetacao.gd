class_name Vegetacao
extends Node3D
## Arbustos reais (CC0, Poly Haven) espalhados pelo campo, num MultiMesh por tipo (um desenho por tipo). O sorteio tem
## semente fixa, então o campo é sempre o mesmo. É só visual: não tem colisão, não bloqueia tiro nem passo.

const MODELOS := [
	"res://assets/modelos/vegetacao/shrub_02_cc0.glb",
	"res://assets/modelos/vegetacao/shrub_03_cc0.glb",
	"res://assets/modelos/vegetacao/wild_rooibos_bush_cc0.glb",
]
const POR_MODELO := 16
const SEMENTE := 2027
## Área do sorteio (x, z) e o que fica de fora: o centro do campo (FORA, sem arbustos) e o galpão, com meio metro de folga.
const AREA := Rect2(-19.0, -15.0, 38.0, 30.0)
const FORA := Rect2(-9.5, -8.5, 19.0, 17.0)
## Posição de cada arbusto no mundo: o eco da floresta usa (ver posicoes()).
var _posicoes := PackedVector3Array()


func construir(mapa: Mapa) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMENTE
	for caminho in MODELOS:
		var lugares: Array[Transform3D] = []
		for i in POR_MODELO:
			var p := Vector2(rng.randf_range(AREA.position.x, AREA.end.x), rng.randf_range(AREA.position.y, AREA.end.y))
			var giro := rng.randf() * TAU
			var escala := rng.randf_range(0.9, 1.4)
			if FORA.has_point(p) or Galpao.PEGADA.grow(0.5).has_point(p):
				continue
			var base := Basis(Vector3.UP, giro).scaled(Vector3.ONE * escala)
			lugares.append(Transform3D(base, Vector3(p.x, mapa.altura_do_terreno(p.x, p.y), p.y)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _malha(caminho)
		mm.instance_count = lugares.size()
		mm.custom_aabb = AABB(Vector3(-20.0, -2.0, -16.0), Vector3(40.0, 6.0, 32.0))
		for i in lugares.size():
			mm.set_instance_transform(i, lugares[i])
			_posicoes.append(lugares[i].origin)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = caminho.get_file().get_basename()
		mmi.multimesh = mm
		add_child(mmi)


## Posição de cada arbusto, no mundo (é o que a acústica usa para a floresta e para o eco espalhado).
func posicoes() -> PackedVector3Array:
	return _posicoes


## A malha do único nó de um modelo do kit (o modelo é descartado; a malha fica).
static func _malha(caminho: String) -> Mesh:
	var no := (load(caminho) as PackedScene).instantiate()
	var mi := _achar_malha(no)
	var malha := mi.mesh
	no.free()
	return malha


static func _achar_malha(no: Node) -> MeshInstance3D:
	if no is MeshInstance3D:
		return no
	for filho in no.get_children():
		var achada := _achar_malha(filho)
		if achada != null:
			return achada
	return null

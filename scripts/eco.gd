class_name Eco
extends RefCounted
## Geometria do lugar do tiro, medida com raios no mundo do jogo. Nenhum arquivo de áudio.
##   - analisar_ambiente(): o lugar do tiro (aberto, floresta, casa, galpao ou corredor), pelas paredes, pelo teto e pelos
##     arbustos. Cada lugar tem a sua cauda de reverberação (ver PERFIS no Acustica), e essa cauda é o eco.
## Nenhuma cópia do tiro é agendada: o eco não repete o som, só soa como o lugar.

const RAIO_AMBIENTE := 40.0      # m: até onde os raios medem as paredes
const TETO_MAX := 25.0           # m: teto mais alto que isto não conta (céu aberto)
const MASCARA := Balistica.CAMADA_MUNDO | Balistica.CAMADA_PORTA
const ARVORES_PERTO := 8.0       # m: raio em que se contam os arbustos ao redor do tiro
const ARVORES_FLORESTA := 12     # arbustos nesse raio para o lugar contar como floresta
const PAREDE_CASA := 7.0         # m: com teto, a média das paredes até isto é casa; acima disso, galpão
const CORREDOR_LONGO := 12.0     # m: caminho livre no eixo do corredor
const CORREDOR_LARGO := 4.5      # m: paredes dos dois lados do corredor


## Mede o lugar do tiro. O perfil é "aberto", "floresta", "casa", "galpao" ou "corredor". Devolve o perfil e os números que
## o decidiram: teto (m, -1 sem teto), média das paredes em 8 direções, se é corredor e quantos arbustos há por perto.
static func analisar_ambiente(espaco: PhysicsDirectSpaceState3D, origem: Vector3, arvores: PackedVector3Array) -> Dictionary:
	var dist: Array[float] = []
	for k in 8:
		var a := TAU * float(k) / 8.0
		var acerto: Dictionary = _acerto(espaco, origem, origem + Vector3(cos(a), 0.0, sin(a)) * RAIO_AMBIENTE)
		var d := RAIO_AMBIENTE
		if not acerto.is_empty():
			d = origem.distance_to(acerto["position"])
		dist.append(d)
	var teto := -1.0
	var acima: Dictionary = _acerto(espaco, origem, origem + Vector3.UP * TETO_MAX)
	if not acima.is_empty():
		teto = origem.distance_to(acima["position"])
	var media := 0.0
	for d in dist:
		media += d
	media /= float(dist.size())
	var corredor := _e_corredor(dist)
	var perto := 0
	for p in arvores:
		if Vector2(p.x - origem.x, p.z - origem.z).length() <= ARVORES_PERTO:
			perto += 1
	var perfil := "aberto"
	if corredor:
		perfil = "corredor"
	elif teto > 0.0 and media <= PAREDE_CASA:
		perfil = "casa"
	elif teto > 0.0:
		perfil = "galpao"
	elif perto >= ARVORES_FLORESTA:
		perfil = "floresta"
	return {"perfil": perfil, "teto_m": teto, "media_m": media, "corredor": corredor, "arvores": perto}


## Corredor: num par de direções opostas o caminho livre é longo, e as duas paredes laterais (perpendiculares) estão perto.
static func _e_corredor(dist: Array[float]) -> bool:
	for a in 4:
		var no_eixo := dist[a] + dist[a + 4]
		var lado_1 := dist[(a + 2) % 8]
		var lado_2 := dist[(a + 6) % 8]
		if no_eixo >= CORREDOR_LONGO and lado_1 <= CORREDOR_LARGO and lado_2 <= CORREDOR_LARGO:
			return true
	return false


static func _acerto(espaco: PhysicsDirectSpaceState3D, de: Vector3, ate: Vector3) -> Dictionary:
	return espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, MASCARA))

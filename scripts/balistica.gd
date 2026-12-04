class_name Balistica
extends RefCounted
## Tiro de precisão: um raio do cano até o primeiro obstáculo. Diz quem foi atingido, se foi na cabeça e onde parou.

const ALCANCE := 250.0
const CAMADA_MUNDO := 1
const CAMADA_COMBATENTE := 2


static func atirar(atirador: CollisionObject3D, origem: Vector3, direcao: Vector3) -> Dictionary:
	var fim: Vector3 = origem + direcao.normalized() * ALCANCE
	var consulta := PhysicsRayQueryParameters3D.create(origem, fim, CAMADA_MUNDO | CAMADA_COMBATENTE)
	consulta.exclude = [atirador.get_rid()]
	var espaco: PhysicsDirectSpaceState3D = atirador.get_world_3d().direct_space_state
	var acerto: Dictionary = espaco.intersect_ray(consulta)
	var resultado: Dictionary = {"alvo": null, "ponto": fim, "cabeca": false, "distancia": ALCANCE}
	if acerto.is_empty():
		return resultado
	var ponto: Vector3 = acerto["position"]
	resultado["ponto"] = ponto
	resultado["distancia"] = origem.distance_to(ponto)
	var corpo: Object = acerto["collider"]
	if corpo is Combatente:
		var c := corpo as Combatente
		resultado["alvo"] = c
		resultado["cabeca"] = (ponto.y - c.global_position.y) >= c.altura * 0.8
	return resultado

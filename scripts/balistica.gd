class_name Balistica
extends RefCounted
## Balística: a bala é um projétil de verdade (ver Projetil), com velocidade real, gravidade e arrasto do ar. Aqui ficam
## as constantes do ar e da gravidade, o ponto de mira (o centro da tela, onde o laser cai) e uma simulação completa de
## uma bala, sem esperar quadros (usada pelo laser e pelos testes).

const ALCANCE := 250.0
const CAMADA_MUNDO := 1
const CAMADA_COMBATENTE := 2
## Portas abertas: a folha é física (bloqueia o passo e a bala), mas não entra no navmesh.
const CAMADA_PORTA := 4
const GRAVIDADE := 9.81
## Ar ao nível do mar, a 20 °C (kg/m³).
const DENSIDADE_AR := 1.2
## Coeficiente de arrasto de uma bala de ponta arredondada: maior depois do som (regime supersônico).
const CD_SUBSONICO := 0.3
const CD_SUPERSONICO := 0.45
## Velocidade do som ao nível do mar (m/s): é o que separa os dois coeficientes.
const VELOCIDADE_SOM := 343.0
## Passo fixo da simulação (s): o mesmo da física do jogo (60 quadros por segundo).
const PASSO := 1.0 / 60.0


## Constante de arrasto k (1/m) de uma bala: a aceleração do arrasto é -k · Cd · |v| · v.
## Vem do diâmetro (calibre) e da massa da bala: k = densidade do ar · área da seção / (2 · massa).
static func k_arrasto(calibre: float, massa: float) -> float:
	var area := PI * calibre * calibre * 0.25
	return DENSIDADE_AR * area / (2.0 * massa)


## Onde a mira cai (o centro da tela): o primeiro obstáculo (mundo ou combatente) no raio da câmera, ou o alcance.
static func ponto_de_mira(atirador: CollisionObject3D, origem: Vector3, direcao: Vector3) -> Vector3:
	var fim := origem + direcao.normalized() * ALCANCE
	var consulta := PhysicsRayQueryParameters3D.create(origem, fim, CAMADA_MUNDO | CAMADA_COMBATENTE)
	consulta.exclude = [atirador.get_rid()]
	var acerto: Dictionary = atirador.get_world_3d().direct_space_state.intersect_ray(consulta)
	if acerto.is_empty():
		return fim
	return acerto["position"]


## Simula uma bala inteira, do cano até parar, sem esperar quadros. Devolve o primeiro acerto (ou o fim do voo):
## acertou, alvo (Combatente ou null), ponto, normal, cabeca, distancia (da origem até o ponto) e tempo (s no ar).
## O padrão é uma 9 mm (350 m/s). Usa o mesmo passo e as mesmas regras do voo real.
static func atirar(atirador: CollisionObject3D, origem: Vector3, direcao: Vector3, velocidade: float = 350.0,
		calibre: float = 0.009, massa: float = 0.008) -> Dictionary:
	var bala := Projetil.new(origem, direcao.normalized() * velocidade, k_arrasto(calibre, massa), atirador)
	var espaco: PhysicsDirectSpaceState3D = atirador.get_world_3d().direct_space_state
	var r: Dictionary = {}
	while r.is_empty():
		r = bala.avancar(PASSO, espaco)
	r["tempo"] = bala.tempo_voo
	return r

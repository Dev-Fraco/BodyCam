class_name Projetil
extends RefCounted
## Uma bala em voo: posição e velocidade reais, com gravidade e arrasto do ar. Avança em passos, e em cada passo um raio
## vai da posição anterior até a nova. Assim a bala não atravessa parede nem combatente de uma vez, mesmo a 700 m/s.

## Tempo máximo no ar (s). Uma bala que não bateu em nada e não saiu do alcance para antes disso.
const TEMPO_VIDA := 3.0
## Fração da velocidade que a bala mantém ao atravessar uma janela quebrada.
const FATOR_VIDRO := 0.85

var origem: Vector3
var posicao: Vector3
var velocidade: Vector3
var k_arrasto: float
var atirador: CollisionObject3D
var dano: float
var arma_nome: String
## Chamado quando a bala acerta um combatente: recebe um bool (acertou na cabeça).
var ao_acertar: Callable
## O nó que mostra a bala (o rasto). Quem cria e apaga é o gerenciador (Projeteis).
var visual: Node3D
## Os últimos pontos do voo, da cauda até a bala: o rasto desenha a linha deles (ver Projeteis._posicionar).
var trilha := PackedVector3Array()
var ativo := true
var tempo_voo := 0.0
var _percorrido := 0.0
var _excluir: RID


func _init(origem_: Vector3, velocidade_: Vector3, k: float, atirador_: CollisionObject3D = null,
		dano_: float = 0.0, nome: String = "") -> void:
	origem = origem_
	posicao = origem_
	velocidade = velocidade_
	k_arrasto = k
	atirador = atirador_
	dano = dano_
	arma_nome = nome
	if atirador_ != null:
		_excluir = atirador_.get_rid()


## Avança a bala por dt segundos. Devolve {} enquanto voa. Quando termina (acertou ou acabou o alcance), devolve o
## resultado: acertou, alvo (Combatente ou null), ponto, normal, cabeca e distancia (da origem até o ponto).
func avancar(dt: float, espaco: PhysicsDirectSpaceState3D) -> Dictionary:
	if not ativo or dt <= 0.0:
		return {}
	var rapidez := velocidade.length()
	# arrasto: a = -k · Cd · |v| · v, com Cd maior depois do som; a gravidade puxa para baixo
	var cd: float = Balistica.CD_SUPERSONICO if rapidez > Balistica.VELOCIDADE_SOM else Balistica.CD_SUBSONICO
	var aceleracao := -velocidade * (k_arrasto * cd * rapidez) + Vector3.DOWN * Balistica.GRAVIDADE
	var nova := velocidade + aceleracao * dt
	# o passo usa a velocidade média do intervalo (regra do trapézio): erro bem menor que o do Euler simples
	var antes := posicao
	var depois := posicao + (velocidade + nova) * 0.5 * dt
	velocidade = nova
	posicao = depois
	_percorrido += antes.distance_to(depois)
	tempo_voo += dt
	var mascara := Balistica.CAMADA_MUNDO | Balistica.CAMADA_COMBATENTE | Balistica.CAMADA_PORTA
	var direcao := (depois - antes).normalized()
	var excluidos: Array[RID] = [_excluir]
	var consulta := PhysicsRayQueryParameters3D.create(antes, depois, mascara)
	consulta.exclude = excluidos
	var acerto: Dictionary = espaco.intersect_ray(consulta)
	# uma janela inteira segura a bala; quebrada, ela deixa passar e a bala perde um pouco de velocidade
	while not acerto.is_empty() and acerto["collider"] is Vidro:
		var vidro := acerto["collider"] as Vidro
		var ponto_vidro: Vector3 = acerto["position"]
		vidro.quebrar(ponto_vidro, direcao)
		excluidos.append(vidro.get_rid())
		velocidade *= FATOR_VIDRO
		consulta = PhysicsRayQueryParameters3D.create(ponto_vidro + direcao * 0.01, depois, mascara)
		consulta.exclude = excluidos
		acerto = espaco.intersect_ray(consulta)
	if not acerto.is_empty():
		ativo = false
		var ponto: Vector3 = acerto["position"]
		var alvo := acerto["collider"] as Combatente
		var cabeca := false
		if alvo != null:
			cabeca = (ponto.y - alvo.global_position.y) >= alvo.altura * 0.8
		return {"acertou": true, "alvo": alvo, "ponto": ponto, "normal": acerto["normal"], "cabeca": cabeca,
			"distancia": origem.distance_to(ponto)}
	if _percorrido >= Balistica.ALCANCE or tempo_voo >= TEMPO_VIDA:
		ativo = false
		return {"acertou": false, "alvo": null, "ponto": posicao, "normal": Vector3.UP, "cabeca": false,
			"distancia": origem.distance_to(posicao)}
	return {}

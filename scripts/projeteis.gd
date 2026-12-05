class_name Projeteis
extends Node3D
## As balas em voo. Cada bala avança a cada quadro de física, aparece como um rasto curto e brilhante que acompanha a
## bala, dá dano ao acertar um combatente e solta poeira na parede. Quem atira só chama lancar(); o resto é daqui.

## Disparado quando uma bala termina: ponto e normal do impacto, e o combatente atingido (ou null, se foi a parede).
signal impacto(ponto: Vector3, normal: Vector3, alvo: Combatente)

const NOME := "Projeteis"
## Velocidade da simulação em relação ao tempo real. 1.0 é a velocidade real da bala. Um valor menor deixa a bala mais
## lenta na tela, sem mudar a trajetória.
const ESCALA_TEMPO := 1.0
## O rasto tem a velocidade vezes este tempo (s): é o trecho da bala que a tela mostra de uma vez. Limitado para que a
## 9 mm e o 7,62 apareçam com tamanhos parecidos na tela.
const TEMPO_RASTO := 0.0025
const RASTO_MINIMO := 0.35
const RASTO_MAXIMO := 2.0
const ESPESSURA_RASTO := 0.011
const COR_BALA := Color(1.0, 0.93, 0.72)
const COR_POEIRA := Color(0.8, 0.76, 0.68)

## Quantas balas foram lançadas desde o início (o teste confere cada tiro).
var total_lancados := 0
var _voos: Array[Projetil] = []
var _malha_rasto: BoxMesh
var _material_rasto: StandardMaterial3D


## O gerenciador da cena do atirador: um irmão dele, sob o mesmo pai. Cria o nó na primeira bala.
static func da_cena(no: Node) -> Projeteis:
	var pai := no.get_parent()
	var gerenciador := pai.get_node_or_null(NOME) as Projeteis
	if gerenciador == null:
		gerenciador = Projeteis.new()
		gerenciador.name = NOME
		pai.add_child(gerenciador)
	return gerenciador


## Solta uma bala: atirador, cano (origem), direção unitária, arma, e o que chamar quando ela acertar um combatente.
static func lancar(atirador: CollisionObject3D, origem: Vector3, direcao: Vector3, arma: Arma,
		ao_acertar: Callable = Callable()) -> Projetil:
	return da_cena(atirador)._novo(atirador, origem, direcao, arma, ao_acertar)


func _novo(atirador: CollisionObject3D, origem: Vector3, direcao: Vector3, arma: Arma, ao_acertar: Callable) -> Projetil:
	var k := Balistica.k_arrasto(arma.calibre, arma.massa)
	var bala := Projetil.new(origem, direcao.normalized() * arma.velocidade, k, atirador, arma.dano, arma.nome)
	bala.ao_acertar = ao_acertar
	bala.visual = _criar_rasto()
	add_child(bala.visual)
	_posicionar(bala)
	_voos.append(bala)
	total_lancados += 1
	return bala


func _physics_process(delta: float) -> void:
	if _voos.is_empty():
		return
	var espaco := get_world_3d().direct_space_state
	var dt := delta * ESCALA_TEMPO
	# percorre uma cópia: um acerto pode disparar sinais que mexem na lista
	for bala in _voos.duplicate():
		var r: Dictionary = bala.avancar(dt, espaco)
		if r.is_empty():
			_posicionar(bala)
		else:
			_resolver(bala, r)
	var vivas: Array[Projetil] = []
	for bala in _voos:
		if bala.ativo:
			vivas.append(bala)
	_voos = vivas


## A bala acabou: some o rasto, dá o dano (se for um combatente), chama o retorno do atirador e solta a poeira na parede.
func _resolver(bala: Projetil, r: Dictionary) -> void:
	if bala.visual != null:
		bala.visual.queue_free()
		bala.visual = null
	if not bool(r["acertou"]):
		return
	var ponto: Vector3 = r["ponto"]
	var normal: Vector3 = r["normal"]
	var alvo := r["alvo"] as Combatente
	if alvo != null:
		var cabeca := bool(r["cabeca"])
		var quem: Combatente = null
		if is_instance_valid(bala.atirador):
			quem = bala.atirador as Combatente
		alvo.tomar_dano(bala.dano, cabeca, quem, bala.arma_nome)
		if bala.ao_acertar.is_valid():
			bala.ao_acertar.call(cabeca)
	else:
		_poeira(ponto, normal)
	impacto.emit(ponto, normal, alvo)


## Põe o rasto sobre a bala: uma faixa curta, na direção do voo, que termina na posição da bala.
func _posicionar(bala: Projetil) -> void:
	var direcao := bala.velocidade.normalized()
	var comprimento := clampf(bala.velocidade.length() * TEMPO_RASTO, RASTO_MINIMO, RASTO_MAXIMO)
	var cima := Vector3.UP if absf(direcao.y) < 0.99 else Vector3.FORWARD
	var base := Basis.looking_at(direcao, cima) * Basis.from_scale(Vector3(1.0, 1.0, comprimento))
	bala.visual.global_transform = Transform3D(base, bala.posicao - direcao * comprimento * 0.5)


func _criar_rasto() -> MeshInstance3D:
	if _malha_rasto == null:
		_malha_rasto = BoxMesh.new()
		_malha_rasto.size = Vector3(ESPESSURA_RASTO, ESPESSURA_RASTO, 1.0)
		_material_rasto = StandardMaterial3D.new()
		_material_rasto.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material_rasto.albedo_color = COR_BALA
		_material_rasto.emission_enabled = true
		_material_rasto.emission = COR_BALA
		_material_rasto.emission_energy_multiplier = 4.0
		_malha_rasto.material = _material_rasto
	var rasto := MeshInstance3D.new()
	rasto.mesh = _malha_rasto
	rasto.top_level = true
	rasto.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return rasto


## Poeira que sai da parede no ponto do impacto: uma rajada curta de grãos claros, que cai devagar.
func _poeira(ponto: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	var grao := SphereMesh.new()
	grao.radius = 0.01
	grao.height = 0.02
	grao.radial_segments = 6
	grao.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COR_POEIRA
	grao.material = mat
	p.mesh = grao
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 14
	p.lifetime = 0.45
	p.direction = normal
	p.spread = 60.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0.0, -3.0, 0.0)
	add_child(p)
	p.global_position = ponto + normal * 0.01
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)

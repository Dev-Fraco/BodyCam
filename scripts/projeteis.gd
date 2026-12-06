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
## O rasto é o caminho da bala desde a boca do cano: até PONTOS_RASTO pontos do voo (um por quadro de física), desenhados como
## uma faixa de luz que apaga da boca do cano até a bala. Com a mira no centro, a bala voa para o meio da tela, então só o trecho
## desde a boca mostra a direção: por isso a trilha guarda o caminho inteiro, e não só o último pedaço. A faixa é virada para a
## câmera e tem LARGURA_RASTO vezes a distância da câmera (no mínimo ESPESSURA_MINIMA, em m), então tem uns 2 pixels na tela.
const PONTOS_RASTO := 40
const LARGURA_RASTO := 0.0035
const ESPESSURA_MINIMA := 0.0005
const COR_BALA := Color(1.0, 0.93, 0.72)
const COR_POEIRA := Color(0.8, 0.76, 0.68)

## Quantas balas foram lançadas desde o início (o teste confere cada tiro).
var total_lancados := 0
var _voos: Array[Projetil] = []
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


## Atualiza o rasto: a trilha da bala (os últimos pontos do voo) vira uma linha que vai da cauda até a bala, com a cauda
## apagando. A linha é em coordenadas do mundo (o nó é top_level), então ela fica no lugar onde a bala passou.
func _posicionar(bala: Projetil) -> void:
	bala.trilha.append(bala.posicao)
	while bala.trilha.size() > PONTOS_RASTO:
		bala.trilha.remove_at(0)
	var malha := (bala.visual as MeshInstance3D).mesh as ImmediateMesh
	malha.clear_surfaces()
	var n := bala.trilha.size()
	if n < 2:
		return
	var olho := get_viewport().get_camera_3d()
	var posicao_olho := olho.global_position if olho != null else Vector3.ZERO
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material_rasto)
	for i in n:
		var p: Vector3 = bala.trilha[i]
		var para_olho := posicao_olho - p
		# a faixa é perpendicular à direção do voo e à linha de visão: assim a largura na tela não muda com a distância
		var frente: Vector3 = bala.trilha[mini(i + 1, n - 1)] - bala.trilha[maxi(i - 1, 0)]
		var lado := frente.cross(para_olho)
		if lado.length_squared() < 0.000001:
			lado = Vector3.UP
		lado = lado.normalized() * maxf(ESPESSURA_MINIMA, para_olho.length() * LARGURA_RASTO) * 0.5
		var cor := Color(COR_BALA.r, COR_BALA.g, COR_BALA.b, 0.2 + 0.8 * float(i + 1) / float(n))
		malha.surface_set_color(cor)
		malha.surface_add_vertex(p - lado)
		malha.surface_set_color(cor)
		malha.surface_add_vertex(p + lado)
	malha.surface_end()


func _criar_rasto() -> MeshInstance3D:
	if _material_rasto == null:
		_material_rasto = StandardMaterial3D.new()
		_material_rasto.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material_rasto.vertex_color_use_as_albedo = true
		_material_rasto.albedo_color = Color(1.4, 1.4, 1.4)
		_material_rasto.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material_rasto.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rasto := MeshInstance3D.new()
	rasto.mesh = ImmediateMesh.new()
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

class_name MapaArena
extends Node3D
## O mapa do jogo: um cenário desenhado com as peças do pacote Military Range (o da página da 3DCGHub), num desenho com
## simetria. A base azul fica a oeste, com três portões; a laranja fica a leste, espelhada; entre elas há três faixas (norte,
## meio e sul) com cobertura de areia, concreto, metal e tecido. A geometria está em mapa_arena.glb, em células de 8 m por
## material (o Godot desenha só o que a câmera vê), já na escala e na posição certas (1 unidade = 1 m, o chão em y = 0). Os
## materiais são montados aqui, com as texturas do pacote. As malhas têm colisão, e paredes invisíveis fecham o chão.

const CAMINHO_CENA := "res://assets/mapa/mapa_arena.glb"
const PASTA_TEXTURAS := "res://assets/mapa/textura/"
## Os pontos de nascimento de cada time (no chão, em metros), um por combatente. O azul começa no PlayerStart (o ponto zero),
## atrás do portão do meio. O laranja é o espelho do azul na linha x = 12,5 (cada ponto em x = 25 - x, com o mesmo z). O teste
## do mapa confere que cabe um jogador em pé em cada ponto.
const NASCIMENTOS := [
	[Vector3(0.0, 0.0, 0.0), Vector3(-1.5, 0.0, -1.0), Vector3(-1.5, 0.0, 1.0), Vector3(-3.0, 0.0, -0.5), Vector3(-3.0, 0.0, 0.5)],
	[Vector3(25.0, 0.0, 0.0), Vector3(26.5, 0.0, -1.0), Vector3(26.5, 0.0, 1.0), Vector3(28.0, 0.0, -0.5), Vector3(28.0, 0.0, 0.5)],
]
## O giro do azul ao nascer: para +X (o PlayerStart do mapa olha para +X). O laranja gira para -X.
const GIRO_AZUL := -PI * 0.5
## Retângulo do chão em metros (x e z), como o glb o traz. O contorno de madeira fica dentro dele; as paredes invisíveis
## ficam logo fora.
const LIMITE_X := Vector2(-8.21, 33.21)
const LIMITE_Z := Vector2(-13.21, 13.21)
const ALTURA_PAREDE := 4.0
const ESPESSURA_PAREDE := 1.0

## Um material por chave ("mat_<chave>" no .glb). d = cor, n = normal, orm = oclusão (R), rugosidade (G) e metal (B), tudo
## do pacote. dupla: a folha se vê pelos dois lados e não usa a normal (ver _material): é o tecido e o alvo de tiro.
const MATERIAIS := {
	"con_barrier": {"d": "T_con_barrier_01_D", "n": "T_con_barrier_01_N", "orm": "T_con_barrier_01_ORM"},
	"fabric_a": {"d": "T_fabric_wall_01_a_D", "n": "T_fabric_wall_01_a_N", "orm": null, "dupla": true},
	"floor": {"d": "T_floor_D", "n": "T_floor_N", "orm": "T_floor_ORM"},
	"metall_barrier": {"d": "T_metall_barrier_01_D", "n": "T_metall_barrier_01_N", "orm": "T_metall_barrier_01_ORM"},
	"sand_barrier": {"d": "T_sand_barrier_01_D", "n": "T_sand_barrier_01_N", "orm": "T_sand_barrier_01_ORM"},
	"targets": {"d": "T_military_targets_01_D", "n": "T_military_targets_01_N", "orm": "T_military_targets_01_ORM", "dupla": true},
	"wood_part": {"d": "T_wood_part_D", "n": "T_wood_part_N", "orm": "T_wood_part_ORM"},
}


## Os pontos de nascimento de um time, como o Partida pede (Array[Vector3]).
static func nascimentos(time: int) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	lista.assign(NASCIMENTOS[time])
	return lista


func _ready() -> void:
	var cena := load(CAMINHO_CENA) as PackedScene
	add_child(cena.instantiate())
	var materiais := {}
	for no in find_children("mat_*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		# o nome é "mat_<chave>-<célula>": a chave diz o material; a célula só divide o mapa em pedaços, para o Godot poder
		# deixar de desenhar o que está fora da câmera
		var chave: String = String(malha.name).trim_prefix("mat_").split("-")[0]
		if not materiais.has(chave):
			materiais[chave] = _material(MATERIAIS[chave])
		malha.set_surface_override_material(0, materiais[chave])
		malha.create_trimesh_collision()
		_colisao_dos_dois_lados(malha)
	_paredes()


func _textura(nome: String) -> Texture2D:
	return load(PASTA_TEXTURAS + nome + ".png") as Texture2D


func _material(info: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _textura(info["d"])
	# as folhas (tecido e alvos) são de dois lados e não usam a normal: com os dois lados e a normal ligados, a face de frente
	# escurecia (medido no chão do mapa, mesmo com a normal plana). As peças fechadas mostram só a face de fora, com a normal.
	var dupla: bool = info.get("dupla", false)
	m.normal_enabled = not dupla
	m.normal_texture = _textura(info["n"])
	if info["orm"] != null:
		var orm := _textura(info["orm"])
		# o ORM do pacote segue a convenção do Unreal: R = oclusão, G = rugosidade, B = metal. Os PNGs chegaram com R e B trocados
		# (a madeira saía azul e a normal tinha Z no R); a troca foi desfeita nos arquivos, e as normais usam o remapeamento neutro.
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.5
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.roughness = 1.0
		m.metallic = 1.0
	else:
		# sem ORM no pacote (o do tecido 01a não veio): rugosidade fixa e sem metal
		m.roughness = 0.85
		m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if dupla else BaseMaterial3D.CULL_BACK
	return m


## A colisão vale dos dois lados: o tecido e as peças finas não deixam o jogador passar pelas costas delas.
func _colisao_dos_dois_lados(malha: MeshInstance3D) -> void:
	for corpo in malha.get_children():
		for forma in corpo.get_children():
			if forma is CollisionShape3D and forma.shape is ConcavePolygonShape3D:
				(forma.shape as ConcavePolygonShape3D).backface_collision = true


func _paredes() -> void:
	var meio_x := (LIMITE_X.x + LIMITE_X.y) * 0.5
	var meio_z := (LIMITE_Z.x + LIMITE_Z.y) * 0.5
	var largura := LIMITE_X.y - LIMITE_X.x
	var comprimento := LIMITE_Z.y - LIMITE_Z.x
	var e := ESPESSURA_PAREDE
	var a := ALTURA_PAREDE
	_parede(Vector3(meio_x, a * 0.5, LIMITE_Z.x - e * 0.5), Vector3(largura + 2.0 * e, a, e))
	_parede(Vector3(meio_x, a * 0.5, LIMITE_Z.y + e * 0.5), Vector3(largura + 2.0 * e, a, e))
	_parede(Vector3(LIMITE_X.x - e * 0.5, a * 0.5, meio_z), Vector3(e, a, comprimento))
	_parede(Vector3(LIMITE_X.y + e * 0.5, a * 0.5, meio_z), Vector3(e, a, comprimento))


func _parede(posicao: Vector3, tamanho: Vector3) -> void:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	corpo.add_child(forma)
	add_child(corpo)

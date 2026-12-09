class_name BodyframeRealism
extends Node
## BODYFRAME REALISM SHADER · controlador central.
##
## Por aqui você liga e desliga cada efeito, ajusta a intensidade de cada um, escolhe a qualidade (ou deixa no
## automático) e aplica os materiais nas superfícies do mapa. Ele troca o material só das superfícies que você indica
## (`aplicar_na_cena`). Modelos, armas, personagens, HUD e a cena não são tocados. `restaurar_na_cena` devolve os
## materiais originais, e a superfície com material transparente, emissivo ou sem sombreamento fica como estava.
##
## Uso mínimo: adicione um nó BodyframeRealism à cena e aponte `raiz_alvo` para o nó que contém o mapa (ver README.md).

enum Qualidade { AUTO = -1, BAIXA = 0, MEDIA = 1, ALTA = 2 }

const SHADER_SUPERFICIE := preload("res://addons/bodyframe_realism/shaders/superficie_bodyframe.gdshader")
## Meta para o controlador não mexer num nó: `no.set_meta(BodyframeRealism.META_IGNORAR, true)`.
const META_IGNORAR := "bodyframe_ignorar"
## Meta com o tipo da superfície: "concreto", "metal", "madeira", "piso" ou "parede". Sem ela, vale o nome do nó.
const META_TIPO := "bodyframe_tipo"
## Palavras no nome do nó que escolhem o tipo (minúsculas). Sem palavra conhecida, vale "parede".
const PALAVRAS_TIPO := {
	"metal": ["metal", "ferro", "aco", "grade", "arame", "chapa"],
	"madeira": ["madeira", "tabua", "tábua", "prancha", "wood"],
	"piso": ["piso", "chao", "chão", "solo", "floor"],
	"concreto": ["concreto", "concrete", "cimento"],
}

## Interruptor geral. Desligado, os materiais voltam aos originais e nenhum efeito aparece.
@export var ativo := true: set = definir_ativo
## Qualidade para o aparelho. Automático escolhe pelo número de núcleos (ver PerfisQualidade).
@export var qualidade: Qualidade = Qualidade.AUTO
## Se verdadeiro, a qualidade também ajusta escala de render, MSAA e atlas de sombra do viewport.
@export var ajustar_render := true
## Raiz do mapa, como caminho na cena. Se preenchida, as superfícies dela ganham os materiais ao iniciar.
@export var raiz_alvo: NodePath
@export var aplicar_ao_iniciar := true
## Referência de piso para a sombra de contato e a sujeira. Se verdadeiro, cada peça usa a própria base (o menor y da
## caixa no mundo), o que acerta trincheira rebaixada e chão em nível. Se falso, vale `altura_piso`.
@export var piso_automatico := true
## Altura do piso fixa, em metros (y do mundo), usada quando `piso_automatico` está falso.
@export var altura_piso := 0.0: set = definir_altura_piso

## Os nove efeitos. Cada um tem as suas configurações (ver efeitos/).
var pbr := EfeitoMateriaisPbr.new()
var contato := EfeitoSombraContato.new()
var piso := EfeitoPisoMolhado.new()
var dano := EfeitoDano.new()
var desgaste := EfeitoDesgasteSujeira.new()
var aro := EfeitoAroLuz.new()
var poeira := EfeitoPoeira.new()
var feixes := EfeitoFeixesLuz.new()
var grade := EfeitoGradeCinema.new()

# cada entrada: no (MeshInstance3D), superficie (índice, ou -1 para material_override), anterior (material original),
# material (o ShaderMaterial criado), base (o que é do material) e tipo
var _entradas: Array[Dictionary] = []
var _nos: Dictionary = {}
var _raizes: Array[Node] = []
var _ambiente_original: Dictionary = {}


func _ready() -> void:
	_aplicar_qualidade()
	if aplicar_ao_iniciar and not raiz_alvo.is_empty():
		var alvo := get_node_or_null(raiz_alvo)
		if alvo != null:
			aplicar_na_cena(alvo)
	atualizar()


## Todos os efeitos, pelo nome usado em ligar, definir_intensidade e ajustar.
func efeitos() -> Dictionary:
	return {
		"materiais_pbr": pbr, "contato_sombra": contato, "piso_molhado": piso, "dano": dano,
		"desgaste_sujeira": desgaste, "aro_luz": aro, "poeira": poeira, "feixes": feixes, "grade_cinema": grade,
	}


## Liga ou desliga um efeito pelo nome. Devolve falso se o nome não existe.
func ligar(nome_efeito: String, ligado: bool) -> bool:
	var e: EfeitoRealismo = efeitos().get(nome_efeito)
	if e == null:
		return false
	e.ativo = ligado
	atualizar()
	return true


## Intensidade de um efeito, de 0 a 1. Devolve falso se o nome não existe.
func definir_intensidade(nome_efeito: String, valor: float) -> bool:
	var e: EfeitoRealismo = efeitos().get(nome_efeito)
	if e == null:
		return false
	e.ajustar("intensidade", valor)
	atualizar()
	return true


## Muda uma configuração de um efeito, por exemplo `ajustar("sujeira", "sujeira", 0.6)`. Números respeitam os limites
## do efeito. Cores e outros valores são gravados direto. Devolve falso se o efeito ou a propriedade não existem.
func ajustar(nome_efeito: String, propriedade: String, valor: Variant) -> bool:
	var e: EfeitoRealismo = efeitos().get(nome_efeito)
	if e == null:
		return false
	if not e.ajustar(propriedade, valor):
		if e.limites().has(propriedade) or not (propriedade in e):
			return false
		e.set(propriedade, valor)
	atualizar()
	return true


## Liga ou desliga tudo de uma vez. Desligado, devolve os materiais originais e a iluminação da cena fica como estava.
func definir_ativo(ligado: bool) -> void:
	ativo = ligado
	EfeitoRealismo.ligado_geral = ligado
	if not is_node_ready():
		return
	if ligado:
		for raiz in _raizes.duplicate():
			aplicar_na_cena(raiz)
	else:
		_restaurar_tudo()
	atualizar()


func definir_altura_piso(metros: float) -> void:
	altura_piso = metros
	if is_node_ready():
		_atualizar_superficies()


## Escolhe a qualidade e aplica o perfil (efeitos, render e poeira).
func definir_qualidade(nova: Qualidade) -> void:
	qualidade = nova
	_aplicar_qualidade()
	if is_node_ready():
		atualizar()


## O nível que está valendo (0 baixa, 1 média, 2 alta), já com o automático resolvido.
func nivel_efetivo() -> int:
	if qualidade == Qualidade.AUTO:
		return PerfisQualidade.nivel_automatico()
	return int(qualidade)


## Reescreve os efeitos em todos os materiais e nós. Chame depois de mexer nas configurações dos efeitos direto.
func atualizar() -> void:
	_atualizar_superficies()
	poeira.aplicar()
	feixes.aplicar()
	_aplicar_ambiente()


## Aplica os materiais em todas as superfícies de `raiz` (e dos filhos). Devolve quantas superfícies receberam material.
func aplicar_na_cena(raiz: Node) -> int:
	if raiz == null or not ativo:
		return 0
	if not _raizes.has(raiz):
		_raizes.append(raiz)
	var quantos := 0
	for no in _malhas(raiz):
		if no.has_meta(META_IGNORAR) or _nos.has(no):
			continue
		quantos += _aplicar_no(no)
	return quantos


## Devolve os materiais originais das superfícies de `raiz` (e dos filhos). Sem `raiz`, devolve todas.
func restaurar_na_cena(raiz: Node = null) -> void:
	var restantes: Array[Dictionary] = []
	for entrada in _entradas:
		var no = entrada["no"]
		if raiz == null or no == raiz or raiz.is_ancestor_of(no):
			_desfazer(entrada)
		else:
			restantes.append(entrada)
	_entradas = restantes
	if raiz != null:
		_raizes.erase(raiz)
	else:
		_raizes.clear()


## Registra uma marca de bala no ponto `posicao` (no mundo). Vale para a cena inteira, até o máximo de marcas.
func registrar_impacto(posicao: Vector3, raio: float = 0.08) -> bool:
	if not dano.registrar(posicao, raio):
		return false
	_atualizar_impactos()
	return true


## Apaga as marcas de bala (por exemplo, ao começar outra partida).
func limpar_impactos() -> void:
	dano.limpar()
	_atualizar_impactos()


## Cria um volume de poeira filho de `pai`, centrado em `centro`. `extensao` é o tamanho da caixa (em metros).
func criar_poeira(pai: Node3D, centro: Vector3, extensao: Vector3 = Vector3.ZERO) -> GPUParticles3D:
	return poeira.criar(pai, centro, extensao)


## Cria um feixe de luz que sai de `origem` na direção `direcao`. Filho de `pai`.
func criar_feixe(pai: Node3D, origem: Vector3, direcao: Vector3, comprimento: float = 3.0, raio: float = 0.6) -> MeshInstance3D:
	return feixes.criar(pai, origem, direcao, comprimento, raio)


## O tipo de superfície de um nó: primeiro o meta META_TIPO, depois as palavras do nome, e por fim "parede".
func tipo_da_superficie(no: Node) -> String:
	if no.has_meta(META_TIPO):
		var marcado := str(no.get_meta(META_TIPO))
		if pbr.predefinicoes.has(marcado):
			return marcado
	var nome := no.name.to_lower()
	for tipo in PALAVRAS_TIPO:
		for palavra in PALAVRAS_TIPO[tipo]:
			if nome.contains(palavra):
				return tipo
	return "parede"


func _aplicar_qualidade() -> void:
	var p := PerfisQualidade.perfil(nivel_efetivo())
	pbr.relevo_permitido = p["relevo"]
	contato.permitido = p["contato"]
	piso.permitido = p["piso_molhado"]
	desgaste.permitido = p["desgaste"]
	aro.permitido = p["aro"]
	dano.permitido = p["dano"]
	dano.impactos_max = p["impactos"]
	poeira.quantidade = p["particulas"]
	feixes.permitido = p["feixes"]
	if ajustar_render and is_inside_tree():
		PerfisQualidade.aplicar_render(get_viewport(), p)


func _aplicar_no(no: GeometryInstance3D) -> int:
	var tipo := tipo_da_superficie(no)
	var feitos := 0
	if no.material_override != null:
		var base := _base_do_material(no.material_override)
		if not base.is_empty():
			_trocar(no, -1, no.material_override, base, tipo)
			feitos += 1
	elif no is MeshInstance3D and (no as MeshInstance3D).mesh != null:
		var malha := no as MeshInstance3D
		for s in malha.mesh.get_surface_count():
			var base := _base_do_material(malha.get_active_material(s))
			if base.is_empty():
				continue
			_trocar(no, s, malha.get_surface_override_material(s), base, tipo)
			feitos += 1
	elif no is MultiMeshInstance3D:
		# um conjunto de objetos iguais (as tábuas do chão): o material vale para todos, então só entra com uma superfície
		var conjunto := no as MultiMeshInstance3D
		if conjunto.multimesh != null and conjunto.multimesh.mesh != null and conjunto.multimesh.mesh.get_surface_count() == 1:
			var base := _base_do_material(conjunto.multimesh.mesh.surface_get_material(0))
			if not base.is_empty():
				_trocar(no, -1, null, base, tipo)
				feitos += 1
	if feitos > 0:
		_nos[no] = true
	return feitos


func _trocar(no: GeometryInstance3D, superficie: int, anterior: Material, base: Dictionary, tipo: String) -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER_SUPERFICIE
	var entrada := {"no": no, "superficie": superficie, "anterior": anterior, "material": material, "base": base, "tipo": tipo}
	_entradas.append(entrada)
	if superficie < 0:
		no.material_override = material
	else:
		(no as MeshInstance3D).set_surface_override_material(superficie, material)
	_escrever_material(entrada)


func _escrever_material(entrada: Dictionary) -> void:
	var base: Dictionary = entrada["base"].duplicate()
	base["tipo"] = entrada["tipo"]
	base["piso_y"] = _piso_da_entrada(entrada)
	var material: ShaderMaterial = entrada["material"]
	for efeito in [pbr, contato, piso, desgaste, dano, aro]:
		efeito.aplicar_ao_material(material, base)


## A altura de referência do piso para uma superfície: a base da própria peça (no mundo), ou a altura fixa.
func _piso_da_entrada(entrada: Dictionary) -> float:
	var no = entrada["no"]
	if not piso_automatico or not is_instance_valid(no):
		return altura_piso
	return (no.global_transform * no.get_aabb()).position.y


func _atualizar_superficies() -> void:
	for entrada in _entradas:
		_escrever_material(entrada)


func _atualizar_impactos() -> void:
	var params := dano.parametros_impactos()
	for entrada in _entradas:
		var material: ShaderMaterial = entrada["material"]
		for chave in params:
			material.set_shader_parameter(chave, params[chave])


func _desfazer(entrada: Dictionary) -> void:
	var no = entrada["no"]
	if not is_instance_valid(no):
		return
	if entrada["superficie"] < 0:
		no.material_override = entrada["anterior"]
	else:
		(no as MeshInstance3D).set_surface_override_material(entrada["superficie"], entrada["anterior"])
	_nos.erase(no)


func _restaurar_tudo() -> void:
	for entrada in _entradas:
		_desfazer(entrada)
	_entradas.clear()
	_nos.clear()


## Os dados do material original que o shader precisa. Vazio quer dizer "não mexa nesta superfície": material de
## shader próprio, transparente, emissivo ou sem sombreamento (vidro, luz, HUD).
func _base_do_material(mat: Material) -> Dictionary:
	if mat == null:
		return {"cor": Color.WHITE}
	if not (mat is StandardMaterial3D):
		return {}
	var m := mat as StandardMaterial3D
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled \
			or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return {}
	return {
		"cor": m.albedo_color,
		"textura_cor": m.albedo_texture,
		"textura_normal": m.normal_texture,
		"usa_normal": m.normal_enabled and m.normal_texture != null,
		"textura_ao": m.ao_texture,
		"usa_ao": m.ao_enabled and m.ao_texture != null,
	}


## Os nós de `raiz` que o controlador troca, contando a própria raiz: todo MeshInstance3D, e os MultiMeshInstance3D que têm
## META_TIPO. Conjunto sem a marca fica como está, para não trocar sacos, móveis e árvores sem querer.
func _malhas(raiz: Node) -> Array[GeometryInstance3D]:
	var candidatos: Array = []
	if raiz is MeshInstance3D:
		candidatos.append(raiz)
	candidatos.append_array(raiz.find_children("*", "MeshInstance3D", true, false))
	if raiz is MultiMeshInstance3D and raiz.has_meta(META_TIPO):
		candidatos.append(raiz)
	for conjunto in raiz.find_children("*", "MultiMeshInstance3D", true, false):
		if conjunto.has_meta(META_TIPO):
			candidatos.append(conjunto)
	var achadas: Array[GeometryInstance3D] = []
	for no in candidatos:
		achadas.append(no as GeometryInstance3D)
	return achadas


## Liga a gradação no ambiente da cena (o primeiro WorldEnvironment). Desligada, devolve os ajustes que o ambiente tinha.
func _aplicar_ambiente() -> void:
	var ambiente := _ambiente_da_cena()
	if ambiente == null:
		return
	if not _ambiente_original.has(ambiente):
		_ambiente_original[ambiente] = {
			"enabled": ambiente.adjustment_enabled, "brightness": ambiente.adjustment_brightness,
			"contrast": ambiente.adjustment_contrast, "saturation": ambiente.adjustment_saturation,
			"lut": ambiente.adjustment_color_correction,
		}
	if grade.em_uso():
		grade.aplicar_ao_ambiente(ambiente)
	else:
		var o: Dictionary = _ambiente_original[ambiente]
		ambiente.adjustment_enabled = o["enabled"]
		ambiente.adjustment_brightness = o["brightness"]
		ambiente.adjustment_contrast = o["contrast"]
		ambiente.adjustment_saturation = o["saturation"]
		ambiente.adjustment_color_correction = o["lut"]


func _ambiente_da_cena() -> Environment:
	if not is_inside_tree():
		return null
	var raiz: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for mundo in raiz.find_children("*", "WorldEnvironment", true, false):
		var ambiente := (mundo as WorldEnvironment).environment
		if ambiente != null:
			return ambiente
	return null

class_name Soldado
extends RefCounted
## O soldado do jogador, em duas partes, feitas por tools/montar_soldado.py a partir do modelo da Sketchfab (CC-BY-4.0):
## os braços, em seis peças rígidas presas aos ossos do rig de cada arma (prender_bracos), e a parte de baixo do corpo,
## estática (criar_corpo). O soldado troca só a malha: as animações e os esqueletos das armas continuam os mesmos.

const CENA_BRACOS := "res://assets/modelos/soldado/soldado_bracos.glb"
const CENA_CORPO := "res://assets/modelos/soldado/soldado_corpo.glb"
const MEDIDAS := "res://assets/modelos/soldado/soldado_bracos.json"
## O militar inteiro (o modelo da Sketchfab, CC-BY-4.0), que é o corpo dos bots. As medidas saem do próprio arquivo, em
## metros: ALTURA_INTEIRO é da cabeça aos pés; CENTRO_INTEIRO é o meio do corpo em x e z; MEIA_LARGURA_INTEIRO é a metade
## da largura com os braços, a altura do centro do corpo quando ele cai de lado. Ele vem com a frente em +Z.
const CENA_INTEIRO := "res://assets/modelos/soldado/soldier_full_tactical_gear.glb"
const ALTURA_INTEIRO := 1.8
const CENTRO_INTEIRO := Vector3(-0.014, 0.0, -0.0485)
const MEIA_LARGURA_INTEIRO := 0.41
## As animações de morte do militar inteiro (ver tools/gerar_animacoes_morte.gd): quatro quedas, cada uma com o nome do tiro.
const ANIMACOES_MORTE := "res://assets/modelos/soldado/morte/animacoes_morte.res"
const ANIMACOES_CORPO := "res://assets/modelos/soldado/animacoes/animacoes_corpo.res"


## A parte de baixo do corpo, da cintura para baixo: com os pés na origem, o "pra cima" em +Y e a frente em -Z.
static func criar_corpo() -> Node3D:
	var cena: PackedScene = load(CENA_CORPO)
	return cena.instantiate() as Node3D


## O militar inteiro para o corpo de um bot: de pé, com os pés a altura/2 abaixo da origem (a origem é o centro do corpo,
## como era a cápsula) e centrado em x e z. Ele é encolhido ou esticado para `altura` metros e girado de 180° para a frente
## ficar em -Z, que é a frente dos bots.
static func criar_inteiro(altura: float) -> Node3D:
	var escala := altura / ALTURA_INTEIRO
	var cena: PackedScene = load(CENA_INTEIRO)
	var militar := cena.instantiate() as Node3D
	militar.name = "Militar"
	militar.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * escala),
			Vector3(CENTRO_INTEIRO.x * escala, -altura * 0.5, CENTRO_INTEIRO.z * escala))
	return militar


## Prende as seis peças dos braços ao esqueleto da arma. `ossos` diz, para cada lado ("L" e "R"), o osso do rig que segue
## cada segmento: "sup" (ombro até cotovelo), "ante" (cotovelo até pulso) e "mao". Cada peça ganha o transform de
## transformacao_do_segmento. Devolve os BoneAttachment3D criados, um por peça.
static func prender_bracos(raiz: Node, ossos: Dictionary) -> Array[BoneAttachment3D]:
	var cena: PackedScene = load(CENA_BRACOS)
	var pecas := cena.instantiate() as Node3D
	var medidas := _medidas()
	var presos: Array[BoneAttachment3D] = []
	for lado in ["L", "R"]:
		var ossos_lado: Dictionary = ossos[lado]
		var esqueleto := _esqueleto_com(raiz, String(ossos_lado["sup"]))
		if esqueleto == null:
			push_error("Soldado: nenhum esqueleto da arma tem o osso %s" % ossos_lado["sup"])
			continue
		var comprimentos: Dictionary = medidas["comprimentos"][lado]
		for seg in ["sup", "ante", "mao"]:
			var peca := pecas.find_child("%s_%s" % [seg, lado], true, false) as MeshInstance3D
			if peca == null:
				push_error("Soldado: falta a peça %s_%s no GLB dos braços" % [seg, lado])
				continue
			var comprimento: float = float(comprimentos["ante" if seg == "mao" else seg])
			var att := BoneAttachment3D.new()
			att.bone_name = String(ossos_lado[seg])
			esqueleto.add_child(att)
			pecas.remove_child(peca)
			peca.owner = null
			att.add_child(peca)
			peca.transform = transformacao_do_segmento(esqueleto, ossos_lado, seg, comprimento)
			presos.append(att)
	pecas.queue_free()
	return presos


## O transform da peça dentro do osso do rig (o BoneAttachment3D é o pai). Na pose de repouso, a origem da peça cai na
## articulação do osso e o eixo +Y segue até a articulação seguinte; o tamanho vem da razão entre o osso do rig e o do
## soldado (`comprimento`, em metros). Depois, as animações giram o osso e a peça vai junto.
static func transformacao_do_segmento(esqueleto: Skeleton3D, ossos_lado: Dictionary, seg: String,
		comprimento: float) -> Transform3D:
	var repouso := esqueleto.get_bone_global_rest(esqueleto.find_bone(String(ossos_lado[seg])))
	var origem := repouso.origin
	var vetor: Vector3
	if seg == "mao":
		# a mão não tem osso seguinte: a direção e o tamanho são os do antebraço, que termina no pulso
		var cotovelo := esqueleto.get_bone_global_rest(esqueleto.find_bone(String(ossos_lado["ante"]))).origin
		vetor = origem - cotovelo
	else:
		var seguinte := "ante" if seg == "sup" else "mao"
		vetor = esqueleto.get_bone_global_rest(esqueleto.find_bone(String(ossos_lado[seguinte]))).origin - origem
	var escala := vetor.length() / comprimento
	var direcao := vetor.normalized()
	# o osso pode ter escala na pose de repouso: a peça desfaz essa escala e aplica a do rig
	var k := (repouso.basis.x.length() + repouso.basis.y.length() + repouso.basis.z.length()) / 3.0
	var no_osso := repouso.basis.orthonormalized().inverse() * direcao
	var giro := Basis(Quaternion(Vector3.UP, no_osso.normalized()))
	return Transform3D(giro.scaled(Vector3.ONE * (escala / k)), Vector3.ZERO)


static func _esqueleto_com(raiz: Node, osso: String) -> Skeleton3D:
	for s in raiz.find_children("*", "Skeleton3D", true, false):
		if (s as Skeleton3D).find_bone(osso) >= 0:
			return s as Skeleton3D
	return null


static func _medidas() -> Dictionary:
	var arquivo := FileAccess.open(MEDIDAS, FileAccess.READ)
	return JSON.parse_string(arquivo.get_as_text())

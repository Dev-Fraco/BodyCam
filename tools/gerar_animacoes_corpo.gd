extends SceneTree
## Gera as animações do corpo dos bots (andar, correr, mirar, pular, deslizar, levar dano) a partir da Universal Animation
## Library (CC0, Quaternius), em assets/modelos/animacoes_ual. Cada animação é refeita no militar (os ossos CC_Base_* do GLB
## soldier_full_tactical_gear.glb) pelo mesmo método de tools/gerar_animacoes_morte.gd: cada segmento do militar (do osso até
## o próximo osso da cadeia) aponta, a cada quadro, para o mesmo lado que o segmento correspondente da UAL. A conta é pela
## direção, porque os dois rigs têm repousos diferentes. O quadril sobe e desce na proporção das pernas, na vertical, e não
## sai do lugar: a animação é no lugar, o movimento pelo mundo fica por conta do código do jogo.
## Os clipes de duas partes (mirar agachado) usam um clipe para as pernas e o quadril e outro para o resto do corpo.
## Grava assets/modelos/soldado/animacoes/animacoes_corpo.res. Depois de gravar, confere no próprio motor se o militar
## fica na pose pedida (um segmento por vez, em alguns quadros) e mostra o maior erro.
## Rode de novo depois de mudar a UAL ou o GLB:
##   godot --headless --path . -s res://tools/gerar_animacoes_corpo.gd

const GLB_UAL := "res://assets/modelos/animacoes_ual/UAL1_Standard.glb"
const GLB := "res://assets/modelos/soldado/soldier_full_tactical_gear.glb"
const SAIDA := "res://assets/modelos/soldado/animacoes/animacoes_corpo.res"
const FPS := 30.0
const RAIZ_MILITAR := "CC_Base_Hip_01"
const PE_MILITAR := "CC_Base_L_Foot_05"
## Quadril e pernas da UAL: é deles que sai a altura do corpo (o clipe "de baixo" manda neles nas animações de dois clipes).
const DE_BAIXO := ["pelvis", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

## Nome da animação na biblioteca -> trechos em sequência. Cada trecho é um clipe da UAL, ou um dicionário com "baixo" (quadril
## e pernas) e "cima" (o resto do corpo): nesse caso o trecho dura o que dura o clipe de baixo.
const ANIMACOES := {
	"andar": {"laco": true, "trechos": [{"clipe": "Walk"}]},
	"correr": {"laco": true, "trechos": [{"clipe": "Sprint"}]},
	"mirar_parado": {"laco": true, "trechos": [{"clipe": "Pistol_Aim_Neutral"}]},
	"mirar_agachado": {"laco": true, "trechos": [{"clipe": {"baixo": "Crouch_Idle", "cima": "Pistol_Aim_Neutral"}}]},
	"pular": {"laco": false, "trechos": [{"clipe": "Jump_Start"}, {"clipe": "Jump"}, {"clipe": "Jump_Land"}]},
	"deslizar": {"laco": false, "trechos": [{"clipe": "Roll"}]},
	"dano_peito": {"laco": false, "trechos": [{"clipe": "Hit_Chest"}]},
	"dano_cabeca": {"laco": false, "trechos": [{"clipe": "Hit_Head"}]},
}
## Osso da UAL -> osso do militar. Dedos e pés ficam no repouso (o pé segue a perna).
const MAPA := {
	"pelvis": "CC_Base_Hip_01",
	"spine_01": "CC_Base_Waist_033",
	"spine_02": "CC_Base_Spine01_034",
	"spine_03": "CC_Base_Spine02_035",
	"neck_01": "CC_Base_NeckTwist01_036",
	"Head": "CC_Base_Head_038",
	"clavicle_l": "CC_Base_L_Clavicle_049",
	"upperarm_l": "CC_Base_L_Upperarm_050",
	"lowerarm_l": "CC_Base_L_Forearm_051",
	"hand_l": "CC_Base_L_Hand_055",
	"clavicle_r": "CC_Base_R_Clavicle_073",
	"upperarm_r": "CC_Base_R_Upperarm_074",
	"lowerarm_r": "CC_Base_R_Forearm_077",
	"hand_r": "CC_Base_R_Hand_081",
	"thigh_l": "CC_Base_L_Thigh_03",
	"calf_l": "CC_Base_L_Calf_04",
	"foot_l": "CC_Base_L_Foot_05",
	"thigh_r": "CC_Base_R_Thigh_018",
	"calf_r": "CC_Base_R_Calf_021",
	"foot_r": "CC_Base_R_Foot_022",
}
## Segmentos da UAL, em pares (osso de partida, osso de chegada). O osso de partida é o que gira para o segmento apontar igual.
const SEGMENTOS := [
	["pelvis", "spine_01"], ["spine_01", "spine_02"], ["spine_02", "spine_03"], ["spine_03", "neck_01"], ["neck_01", "Head"],
	["clavicle_l", "upperarm_l"], ["upperarm_l", "lowerarm_l"], ["lowerarm_l", "hand_l"],
	["clavicle_r", "upperarm_r"], ["upperarm_r", "lowerarm_r"], ["lowerarm_r", "hand_r"],
	["thigh_l", "calf_l"], ["calf_l", "foot_l"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"],
]

var _alvo: Skeleton3D
var _caminho := NodePath()
var _n := 0
var _ia: Dictionary = {}
var _pais: Array[int] = []
var _rest: Array[Transform3D] = []
var _rep: Array[Transform3D] = []
var _ordem: Array[int] = []
var _raiz := -1
var _up := Vector3.UP


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var ual := (load(GLB_UAL) as PackedScene).instantiate() as Node3D
	root.add_child(ual)
	var glb := (load(GLB) as PackedScene).instantiate() as Node3D
	root.add_child(glb)
	await process_frame
	var sk_u := ual.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap_u := ual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_alvo = glb.find_child("Skeleton3D", true, false) as Skeleton3D
	_caminho = glb.get_path_to(_alvo)
	_n = _alvo.get_bone_count()
	for j in _n:
		_ia[_alvo.get_bone_name(j)] = j
		_pais.append(_alvo.get_bone_parent(j))
		_rest.append(_alvo.get_bone_rest(j))
		_rep.append(_alvo.get_bone_global_rest(j))
	_ordem = _ordem_de(_pais)
	_raiz = _ia[RAIZ_MILITAR]
	_up = (_alvo.global_transform.basis.inverse() * Vector3.UP).normalized()
	# a UAL: os ossos, o repouso e a direção de cima e de lado, para levar as direções de um rig para o outro
	var ia_u: Dictionary = {}
	var rep_u: Array[Transform3D] = []
	for i in sk_u.get_bone_count():
		ia_u[sk_u.get_bone_name(i)] = i
		rep_u.append(sk_u.get_bone_global_rest(i))
	var up_u := (sk_u.global_transform.basis.inverse() * Vector3.UP).normalized()
	var lado_u: Vector3 = (rep_u[ia_u["thigh_l"]].origin - rep_u[ia_u["thigh_r"]].origin)
	lado_u = (lado_u - up_u * lado_u.dot(up_u)).normalized()
	var lado_t: Vector3 = (_rep[_ia["CC_Base_L_Thigh_03"]].origin - _rep[_ia["CC_Base_R_Thigh_018"]].origin)
	lado_t = (lado_t - _up * lado_t.dot(_up)).normalized()
	var r_u := Basis(lado_u, up_u, lado_u.cross(up_u).normalized())
	var r_t := Basis(lado_t, _up, lado_t.cross(_up).normalized())
	var conv: Basis = r_t * r_u.transposed()
	# as trilhas de cada osso do militar que segue a UAL, e os segmentos
	var seg_de: Array[int] = []
	for j in _n:
		seg_de.append(-1)
	var seg_a: Array[int] = []
	var seg_b: Array[int] = []
	var seg_rep: Array[Vector3] = []
	for par in SEGMENTOS:
		var a: int = _ia[MAPA[par[0]]]
		var b: int = _ia[MAPA[par[1]]]
		seg_de[a] = seg_a.size()
		seg_a.append(a)
		seg_b.append(b)
		seg_rep.append((_rep[b].origin - _rep[a].origin).normalized())
	var perna_militar := (_rep[_raiz].origin - _rep[_ia[PE_MILITAR]].origin).dot(_up)
	var perna_ual := (rep_u[ia_u["pelvis"]].origin - rep_u[ia_u["foot_l"]].origin).dot(up_u)
	var k := perna_militar / perna_ual
	print("militar: direção de cima %s, UAL: %s, escala das pernas %.3f" % [str(_up), str(up_u), k])
	var contexto := {
		"ap": ap_u, "sk": sk_u, "ia_u": ia_u, "rep_u": rep_u, "conv": conv, "up_u": up_u, "k": k,
		"seg_a": seg_a, "seg_b": seg_b, "seg_rep": seg_rep, "seg_de": seg_de,
	}
	var biblioteca := AnimationLibrary.new()
	var dados := {}
	for nome in ANIMACOES:
		var resultado := _gerar(nome, contexto)
		biblioteca.add_animation(nome, resultado["anim"])
		dados[nome] = resultado
	# a conferência: a biblioteca tocada no próprio militar, nos quadros de cada animação
	var ap_t := AnimationPlayer.new()
	glb.add_child(ap_t)
	ap_t.add_animation_library("", biblioteca)
	await process_frame
	for nome in ANIMACOES:
		_conferir(nome, dados[nome], ap_t)
	var pasta := SAIDA.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(pasta))
	var erro := ResourceSaver.save(biblioteca, SAIDA)
	print("biblioteca gravada em %s (erro %d)" % [SAIDA, erro])
	quit(0)


## Gera uma animação: quadro a quadro, a direção de cada segmento do militar vira a da UAL, e cada osso segue o giro.
func _gerar(nome: String, c: Dictionary) -> Dictionary:
	var quadros := _quadros(nome, c)
	var dur: float = quadros[quadros.size() - 1]["t"]
	var anim := Animation.new()
	anim.length = dur
	anim.loop_mode = Animation.LOOP_LINEAR if ANIMACOES[nome]["laco"] else Animation.LOOP_NONE
	var seg_a: Array[int] = c["seg_a"]
	var seg_b: Array[int] = c["seg_b"]
	var seg_rep: Array[Vector3] = c["seg_rep"]
	var seg_de: Array[int] = c["seg_de"]
	var ia_u: Dictionary = c["ia_u"]
	var conv: Basis = c["conv"]
	var k: float = c["k"]
	var up_u: Vector3 = c["up_u"]
	var rep_u: Array[Transform3D] = c["rep_u"]
	var pelve_u: int = ia_u["pelvis"]
	var lbs: Array = []
	var origens: Array[Vector3] = []
	var dirs_q: Array = []
	var salto_max := 0.0
	var salto_onde := ""
	var dir_ant: Array[Vector3] = []
	for q in quadros.size():
		var pb: PackedVector3Array = quadros[q]["pb"]
		var pc: PackedVector3Array = quadros[q]["pc"]
		var dirs: Array[Vector3] = []
		var giros: Array[Quaternion] = []
		for s in seg_a.size():
			var proximal: String = SEGMENTOS[s][0]
			var distal: String = SEGMENTOS[s][1]
			# o segmento inteiro vem do clipe do osso de partida (as pernas e o quadril, do clipe de baixo)
			var arr: PackedVector3Array = pb if proximal in DE_BAIXO else pc
			var dir: Vector3 = (conv * (arr[ia_u[distal]] - arr[ia_u[proximal]]).normalized()).normalized()
			dirs.append(dir)
			giros.append(_giro_minimo(seg_rep[s], dir))
			if q > 0:
				var salto := _angulo_graus(dir_ant[s], dir)
				if salto > salto_max:
					salto_max = salto
					salto_onde = "%s-%s em %.3f s" % [proximal, distal, quadros[q]["t"]]
		dir_ant = dirs
		dirs_q.append(dirs)
		var gb: Array = []
		var lb: Array = []
		gb.resize(_n)
		lb.resize(_n)
		for j in _ordem:
			var p: int = _pais[j]
			var base_pai: Basis = Basis() if p < 0 else gb[p]
			var s: int = seg_de[j]
			if s >= 0:
				gb[j] = Basis(giros[s]) * _rep[j].basis.orthonormalized()
			else:
				gb[j] = base_pai * _rest[j].basis.orthonormalized()
			lb[j] = (base_pai.inverse() * gb[j]) if p >= 0 else gb[j]
		# o quadril na vertical, na proporção das pernas, a partir da altura em pé da UAL (pelve em repouso)
		var altura := (pb[pelve_u] - rep_u[pelve_u].origin).dot(up_u) * k
		var p_raiz: int = _pais[_raiz]
		var inversa: Basis = Basis() if p_raiz < 0 else (gb[p_raiz] as Basis).inverse()
		var origem: Vector3 = _rest[_raiz].origin + inversa * (_up * altura)
		lbs.append(lb)
		origens.append(origem)
	# as trilhas: uma de rotação por osso mapeado, e a da posição do quadril (relativa ao repouso, se a escolha pede)
	for osso_u in MAPA:
		var j: int = _ia[MAPA[osso_u]]
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, NodePath(str(_caminho) + ":" + _alvo.get_bone_name(j)))
		for q in quadros.size():
			var b_q: Basis = lbs[q][j]
			anim.rotation_track_insert_key(ti, quadros[q]["t"], b_q.orthonormalized().get_rotation_quaternion())
	var tp := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(tp, NodePath(str(_caminho) + ":" + RAIZ_MILITAR))
	for q in quadros.size():
		anim.position_track_insert_key(tp, quadros[q]["t"], origens[q])
	var altura_min := INF
	var altura_max := -INF
	for o in origens:
		altura_min = minf(altura_min, _subida(o))
		altura_max = maxf(altura_max, _subida(o))
	print("%s: %.2f s, %d quadros | quadril %.3f..%.3f m (em relação ao repouso) | maior giro de segmento entre quadros: %.1f° (%s)" % [
		nome, dur, quadros.size(), altura_min, altura_max, salto_max, salto_onde])
	return {"anim": anim, "dirs": dirs_q, "origens": origens, "tempos": _tempos(quadros), "dur": dur}


## Os quadros da animação: a posição de cada osso da UAL (no espaço do esqueleto) em cada um, do clipe de baixo (pb) e do de
## cima (pc). Num clipe só, os dois são iguais. Os trechos vêm em sequência, e cada um começa onde o anterior acaba.
func _quadros(nome: String, c: Dictionary) -> Array:
	var ap: AnimationPlayer = c["ap"]
	var sk: Skeleton3D = c["sk"]
	var quadros: Array = []
	var inicio := 0.0
	for i_trecho in ANIMACOES[nome]["trechos"].size():
		var clipe = ANIMACOES[nome]["trechos"][i_trecho]["clipe"]
		var baixo: String = clipe["baixo"] if clipe is Dictionary else clipe
		var cima: String = clipe["cima"] if clipe is Dictionary else clipe
		var dur: float = ap.get_animation(baixo).length
		var dur_cima: float = ap.get_animation(cima).length
		var n := int(ceili(dur * FPS))
		for q in range(0 if i_trecho == 0 else 1, n + 1):
			var t := minf(float(q) / FPS, dur)
			var t_cima := fmod(t, dur_cima) if clipe is Dictionary else t
			quadros.append({
				"t": inicio + t,
				"pb": _posicoes(ap, sk, baixo, t),
				"pc": _posicoes(ap, sk, cima, t_cima),
			})
		inicio += dur
	return quadros


## As posições globais de todos os ossos da UAL num instante do clipe (a pose como o motor a calcula).
func _posicoes(ap: AnimationPlayer, sk: Skeleton3D, clipe: String, t: float) -> PackedVector3Array:
	ap.play(clipe)
	ap.seek(t, true)
	sk.force_update_all_bone_transforms()
	var p := PackedVector3Array()
	for i in sk.get_bone_count():
		p.append(sk.get_bone_global_pose(i).origin)
	return p


## A conferência: toca cada animação no militar, em alguns quadros, e compara a direção de cada segmento e a altura do quadril
## com o que a conta mandou. O erro sai do motor, então mede o que o jogo vai mostrar.
func _conferir(nome: String, d: Dictionary, ap_t: AnimationPlayer) -> void:
	var sk := _alvo
	var tempos: Array = d["tempos"]
	var dirs_q: Array = d["dirs"]
	var origens: Array = d["origens"]
	var seg_a: Array[int] = []
	var seg_b: Array[int] = []
	for par in SEGMENTOS:
		seg_a.append(_ia[MAPA[par[0]]])
		seg_b.append(_ia[MAPA[par[1]]])
	var erro_seg := 0.0
	var erro_onde := ""
	var erro_quadril := 0.0
	var n := tempos.size()
	for q in [0, n / 4, n / 2, 3 * n / 4, n - 1]:
		ap_t.play(nome)
		ap_t.seek(tempos[q], true)
		sk.force_update_all_bone_transforms()
		for s in seg_a.size():
			var a := sk.get_bone_global_pose(seg_a[s]).origin
			var b := sk.get_bone_global_pose(seg_b[s]).origin
			var obtido := (b - a).normalized()
			var pedido: Vector3 = dirs_q[q][s]
			var e := _angulo_graus(obtido, pedido)
			if e > erro_seg:
				erro_seg = e
				erro_onde = "%s em %.3f s" % [SEGMENTOS[s][0], tempos[q]]
		var subida := (sk.get_bone_global_pose(_raiz).origin - _rep[_raiz].origin).dot(_up)
		erro_quadril = maxf(erro_quadril, absf(subida - _subida(origens[q])))
	print("  conferência %s: maior erro de direção de segmento %.2f° (%s); quadril %.4f m" % [nome, erro_seg, erro_onde, erro_quadril])


## Quanto o quadril sobe (no espaço do esqueleto, em relação ao repouso) para a origem local `origem`.
func _subida(origem: Vector3) -> float:
	var p: int = _pais[_raiz]
	var base_pai: Basis = Basis() if p < 0 else _rep[p].basis
	return (base_pai * (origem - _rest[_raiz].origin)).dot(_up)


func _tempos(quadros: Array) -> Array:
	var t: Array = []
	for q in quadros:
		t.append(q["t"])
	return t


## O giro mínimo que leva a direção de repouso do segmento para a direção pedida.
static func _giro_minimo(de: Vector3, para: Vector3) -> Quaternion:
	if de.dot(para) < -0.9999:
		var eixo := de.cross(Vector3.RIGHT)
		if eixo.length() < 0.01:
			eixo = de.cross(Vector3.FORWARD)
		return Quaternion(eixo.normalized(), PI)
	return Quaternion(de, para)


## Os ossos em ordem de pai antes de filho, para calcular as poses de cima para baixo.
static func _ordem_de(pais: Array) -> Array[int]:
	var ordem: Array[int] = []
	var visitados := {}
	for i in pais.size():
		_empilhar(pais, i, ordem, visitados)
	return ordem


static func _empilhar(pais: Array, i: int, ordem: Array[int], visitados: Dictionary) -> void:
	if visitados.has(i):
		return
	var p: int = pais[i]
	if p >= 0:
		_empilhar(pais, p, ordem, visitados)
	visitados[i] = true
	ordem.append(i)


static func _angulo_graus(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(acos(clampf(a.dot(b), -1.0, 1.0)))

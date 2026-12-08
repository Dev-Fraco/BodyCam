extends SceneTree
## Gera as animações de morte dos bots (ver scripts/bot.gd). Cada uma sai de um FBX do Mixamo, em assets/modelos/soldado/morte,
## e é refeita no rig do militar (os ossos CC_Base_* do GLB soldier_full_tactical_gear.glb). Cada segmento do militar (do osso
## até o próximo osso da cadeia) aponta, no corpo, para o mesmo lado que o segmento correspondente do Mixamo aponta: a conta é
## pela direção, porque os dois rigs têm repousos diferentes. A animação começa com o militar de pé, na pose de repouso, sem
## pulo (a diferença entre o repouso e a primeira pose do Mixamo some devagar). O quadril desce na proporção do
## comprimento das pernas e não sai do lugar. Se o Mixamo o levanta (no pelas_costas, ele sobe o quadril no começo da queda),
## o quadril fica na altura em pé: senão o militar sairia do chão no meio da queda. No fim da queda, o corpo é empurrado
## até encostar no piso (a mesma altura mínima que tinha em pé).
## Grava a biblioteca morte/animacoes_morte.res. Rode de novo depois de mudar um FBX ou o GLB:
##   godot --headless --path . -s res://tools/gerar_animacoes_morte.gd

const PASTA := "res://assets/modelos/soldado/morte/"
const GLB := "res://assets/modelos/soldado/soldier_full_tactical_gear.glb"
const SAIDA := "res://assets/modelos/soldado/morte/animacoes_morte.res"
const FPS := 30.0
## Nome da animação na biblioteca -> FBX do Mixamo de onde ela sai (a animação de dentro dele se chama "mixamo_com").
const CLIPES := {
	"pelas_costas": "morte_pelas_costas.fbx",
	"agachado": "morte_agachado.fbx",
	"rajada_corpo": "morte_rajada_corpo.fbx",
	"tiro_barriga": "morte_tiro_barriga.fbx",
}
## Osso do Mixamo -> osso do militar. Dedos, torções e rosto ficam no repouso. O quadril do Mixamo vai no osso que é pai da
## pelve, da cintura e das pernas (CC_Base_Hip_01): é ele que sobe e desce o corpo inteiro.
const MAPA := {
	"mixamorig_Hips": "CC_Base_Hip_01",
	"mixamorig_Spine": "CC_Base_Waist_033",
	"mixamorig_Spine1": "CC_Base_Spine01_034",
	"mixamorig_Spine2": "CC_Base_Spine02_035",
	"mixamorig_Neck": "CC_Base_NeckTwist01_036",
	"mixamorig_Head": "CC_Base_Head_038",
	"mixamorig_LeftShoulder": "CC_Base_L_Clavicle_049",
	"mixamorig_LeftArm": "CC_Base_L_Upperarm_050",
	"mixamorig_LeftForeArm": "CC_Base_L_Forearm_051",
	"mixamorig_LeftHand": "CC_Base_L_Hand_055",
	"mixamorig_RightShoulder": "CC_Base_R_Clavicle_073",
	"mixamorig_RightArm": "CC_Base_R_Upperarm_074",
	"mixamorig_RightForeArm": "CC_Base_R_Forearm_077",
	"mixamorig_RightHand": "CC_Base_R_Hand_081",
	"mixamorig_LeftUpLeg": "CC_Base_L_Thigh_03",
	"mixamorig_LeftLeg": "CC_Base_L_Calf_04",
	"mixamorig_LeftFoot": "CC_Base_L_Foot_05",
	"mixamorig_RightUpLeg": "CC_Base_R_Thigh_018",
	"mixamorig_RightLeg": "CC_Base_R_Calf_021",
	"mixamorig_RightFoot": "CC_Base_R_Foot_022",
}
const RAIZ_MIXAMO := "mixamorig_Hips"
const TOPO_MIXAMO := "mixamorig_Head"
const PE_MIXAMO := "mixamorig_LeftFoot"
const RAIZ_MILITAR := "CC_Base_Hip_01"
const TOPO_MILITAR := "CC_Base_Head_038"
const PE_MILITAR := "CC_Base_L_Foot_05"
## Segmentos, em pares de ossos seguidos (o osso de partida e o de chegada), nos dois rigs. O osso de partida do militar é o
## que gira para o segmento apontar igual ao do Mixamo; os ossos entre os dois (a pelve, a torção do pescoço) seguem o pai.
const SEGMENTOS := [
	["mixamorig_Hips", "mixamorig_Spine", "CC_Base_Hip_01", "CC_Base_Waist_033"],
	["mixamorig_Spine", "mixamorig_Spine1", "CC_Base_Waist_033", "CC_Base_Spine01_034"],
	["mixamorig_Spine1", "mixamorig_Spine2", "CC_Base_Spine01_034", "CC_Base_Spine02_035"],
	["mixamorig_Spine2", "mixamorig_Neck", "CC_Base_Spine02_035", "CC_Base_NeckTwist01_036"],
	["mixamorig_Neck", "mixamorig_Head", "CC_Base_NeckTwist01_036", "CC_Base_Head_038"],
	["mixamorig_LeftShoulder", "mixamorig_LeftArm", "CC_Base_L_Clavicle_049", "CC_Base_L_Upperarm_050"],
	["mixamorig_LeftArm", "mixamorig_LeftForeArm", "CC_Base_L_Upperarm_050", "CC_Base_L_Forearm_051"],
	["mixamorig_LeftForeArm", "mixamorig_LeftHand", "CC_Base_L_Forearm_051", "CC_Base_L_Hand_055"],
	["mixamorig_RightShoulder", "mixamorig_RightArm", "CC_Base_R_Clavicle_073", "CC_Base_R_Upperarm_074"],
	["mixamorig_RightArm", "mixamorig_RightForeArm", "CC_Base_R_Upperarm_074", "CC_Base_R_Forearm_077"],
	["mixamorig_RightForeArm", "mixamorig_RightHand", "CC_Base_R_Forearm_077", "CC_Base_R_Hand_081"],
	["mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "CC_Base_L_Thigh_03", "CC_Base_L_Calf_04"],
	["mixamorig_LeftLeg", "mixamorig_LeftFoot", "CC_Base_L_Calf_04", "CC_Base_L_Foot_05"],
	["mixamorig_RightUpLeg", "mixamorig_RightLeg", "CC_Base_R_Thigh_018", "CC_Base_R_Calf_021"],
	["mixamorig_RightLeg", "mixamorig_RightFoot", "CC_Base_R_Calf_021", "CC_Base_R_Foot_022"],
]
## Quanto tempo (em segundos) a diferença entre o repouso do militar e a primeira pose do Mixamo leva para sumir.
const TEMPO_DE_ENCAIXE := 0.6
## Quedas que têm que ir para trás (o tiro veio de frente): o corpo gira em volta do quadril, aos poucos, até a cabeça
## terminar apontando para trás. A fonte pode cair de lado; isso corrige sem mudar a altura nem o chão.
const GIRO_PARA_TRAS := ["tiro_barriga"]

## O militar: o esqueleto, o repouso de cada osso, a pele e a direção de cima (no espaço do esqueleto, em unidades dele).
var _alvo: Skeleton3D
var _n := 0
var _ia: Dictionary = {}
var _pais: Array[int] = []
var _rest: Array[Transform3D] = []
var _rep: Array[Transform3D] = []
var _ordem: Array[int] = []
var _raiz := -1
var _topo := -1
var _pe := -1
var _up := Vector3.UP
var _malhas: Array = []
var _caminho := NodePath()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var glb := (load(GLB) as PackedScene).instantiate() as Node3D
	root.add_child(glb)
	await process_frame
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
	_topo = _ia[TOPO_MILITAR]
	_pe = _ia[PE_MILITAR]
	# a vertical é a do mundo (o chão é o plano dela), no espaço do esqueleto: o quadril->cabeça do repouso inclina uns 4° e
	# daria uma altura errada para o corpo deitado
	_up = (_alvo.global_transform.basis.inverse() * Vector3.UP).normalized()
	_malhas = _malhas_com_pele(glb)
	var repouso: Array[Basis] = []
	for j in _n:
		repouso.append(_rest[j].basis)
	var h_repouso := _alturas(_vertices(_globais(repouso, _rest[_raiz].origin)))
	print("militar em pé: %.2f unidades de altura, pés em %.2f" % [h_repouso.y - h_repouso.x, h_repouso.x])
	var biblioteca := AnimationLibrary.new()
	for nome in CLIPES:
		var anim: Animation = await _gerar(nome, CLIPES[nome], h_repouso)
		biblioteca.add_animation(nome, anim)
	var erro := ResourceSaver.save(biblioteca, SAIDA)
	print("biblioteca gravada em %s (erro %d)" % [SAIDA, erro])
	quit(0)


func _gerar(nome: String, arquivo: String, h_repouso: Vector2) -> Animation:
	var fbx := (load(PASTA + arquivo) as PackedScene).instantiate() as Node3D
	root.add_child(fbx)
	await process_frame
	var sk := fbx.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap := fbx.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var fonte: Animation = ap.get_animation("mixamo_com")
	var n_f := sk.get_bone_count()
	var pais_f: Array[int] = []
	var rest_f: Array[Transform3D] = []
	var rep_f: Array[Transform3D] = []
	var trilha_rot: Array[int] = []
	var trilha_pos: Array[int] = []
	for i in n_f:
		pais_f.append(sk.get_bone_parent(i))
		rest_f.append(sk.get_bone_rest(i))
		rep_f.append(sk.get_bone_global_rest(i))
		var caminho_trilha := NodePath("Skeleton3D:" + sk.get_bone_name(i))
		trilha_rot.append(fonte.find_track(caminho_trilha, Animation.TYPE_ROTATION_3D))
		trilha_pos.append(fonte.find_track(caminho_trilha, Animation.TYPE_POSITION_3D))
	var ordem_f := _ordem_de(pais_f)
	var raiz_f := sk.find_bone(RAIZ_MIXAMO)
	var topo_f := sk.find_bone(TOPO_MIXAMO)
	var pe_f := sk.find_bone(PE_MIXAMO)
	var up_f := (rep_f[topo_f].origin - rep_f[raiz_f].origin).normalized()
	# quanto o quadril sobe e desce no militar por unidade que sobe e desce no Mixamo: a razão entre as pernas dos dois
	var perna_militar := (_rep[_raiz].origin - _rep[_pe].origin).dot(_up)
	var perna_mixamo := (rep_f[raiz_f].origin - rep_f[pe_f].origin).dot(up_f)
	var k := perna_militar / perna_mixamo
	# os rigs têm eixos diferentes (o Mixamo tem Y para cima, o militar tem Z): as direções são levadas do Mixamo para o
	# militar pelo corpo de cada um, a partir das coxas (esquerda, cima e frente)
	var esq_m: Vector3 = rep_f[sk.find_bone("mixamorig_LeftUpLeg")].origin - rep_f[sk.find_bone("mixamorig_RightUpLeg")].origin
	var lado_f: Vector3 = (esq_m - up_f * esq_m.dot(up_f)).normalized()
	var r_f := Basis(lado_f, up_f, lado_f.cross(up_f).normalized())
	var esq_t: Vector3 = _rep[_ia["CC_Base_L_Thigh_03"]].origin - _rep[_ia["CC_Base_R_Thigh_018"]].origin
	var lado_t: Vector3 = (esq_t - _up * esq_t.dot(_up)).normalized()
	var r_t := Basis(lado_t, _up, lado_t.cross(_up).normalized())
	var conv: Basis = r_t * r_f.transposed()
	# osso do militar -> índice do osso do Mixamo que ele segue (-1 se ele fica no repouso)
	var fonte_de: Array[int] = []
	for j in _n:
		fonte_de.append(-1)
	for nome_fonte in MAPA:
		var j: int = _ia[MAPA[nome_fonte]]
		fonte_de[j] = sk.find_bone(nome_fonte)
		if fonte_de[j] < 0:
			push_error("o Mixamo não tem o osso %s" % nome_fonte)
	var dur := fonte.length
	var n_q := int(ceili(dur * FPS))
	var tempos: Array[float] = []
	for q in n_q + 1:
		tempos.append(minf(float(q) / FPS, dur))
	# a pose de cada osso do Mixamo em cada quadro, no espaço do esqueleto (a mesma conta que o motor faz)
	var glob_f: Array = []
	for t in tempos:
		var g: Array[Transform3D] = []
		g.resize(n_f)
		for i in ordem_f:
			var loc := _local_da_fonte(fonte, trilha_rot[i], trilha_pos[i], rest_f[i], t)
			g[i] = (g[pais_f[i]] * loc) if pais_f[i] >= 0 else loc
		glob_f.append(g)
	# os segmentos: cada osso do militar que começa um segmento gira só o necessário para o segmento apontar igual ao do
	# Mixamo, no corpo. Como a conta é pela direção, não importa se o repouso dos dois rigs é diferente (o Mixamo começa
	# com os braços abertos e o militar com eles soltos). A diferença entre o repouso e a primeira pose do Mixamo some em
	# TEMPO_DE_ENCAIXE segundos.
	var seg_de: Array[int] = []
	for j in _n:
		seg_de.append(-1)
	var seg_a: Array[int] = []
	var seg_b: Array[int] = []
	var seg_a_t: Array[int] = []
	var seg_b_t: Array[int] = []
	var seg_rep: Array[Vector3] = []
	var seg_corr: Array[Quaternion] = []
	for par in SEGMENTOS:
		var a_f: int = sk.find_bone(par[0])
		var b_f: int = sk.find_bone(par[1])
		var a_t: int = _ia[par[2]]
		var b_t: int = _ia[par[3]]
		var dir_rep: Vector3 = (_rep[b_t].origin - _rep[a_t].origin).normalized()
		var dir_inicio: Vector3 = (conv * (glob_f[0][b_f].origin - glob_f[0][a_f].origin)).normalized()
		seg_de[a_t] = seg_a.size()
		seg_a.append(a_f)
		seg_b.append(b_f)
		seg_a_t.append(a_t)
		seg_b_t.append(b_t)
		seg_rep.append(dir_rep)
		seg_corr.append(Quaternion(dir_inicio, dir_rep))
	# o giro de cada segmento em cada quadro. Cada quadro parte do giro do anterior e gira o mínimo até a direção nova: assim o
	# giro não salta quando a direção passa perto do contrário da de repouso (aí o giro mínimo não tem um eixo único)
	var giros_seg: Array = []
	var giro_seg: Array[Quaternion] = []
	var dir_ant: Array[Vector3] = []
	for s in seg_a.size():
		giro_seg.append(Quaternion())
		dir_ant.append(seg_rep[s])
	for q in tempos.size():
		var w: float = smoothstep(0.0, TEMPO_DE_ENCAIXE, tempos[q])
		var giros_q: Array[Quaternion] = []
		for s in seg_a.size():
			var parcial: Quaternion = Quaternion().slerp(seg_corr[s], 1.0 - w)
			var dir_q: Vector3 = (Basis(parcial) * (conv * (glob_f[q][seg_b[s]].origin - glob_f[q][seg_a[s]].origin))).normalized()
			if q > 0:
				giro_seg[s] = Quaternion(dir_ant[s], dir_q) * giro_seg[s]
			dir_ant[s] = dir_q
			giros_q.append(giro_seg[s])
		giros_seg.append(giros_q)
	# a orientação, no mundo, de cada osso do militar em cada quadro, de pai para filho. Quem não começa segmento segue o pai
	# com o repouso dele
	var gb_f: Array = []
	var lb_f: Array = []
	for q in tempos.size():
		var gb: Array[Basis] = []
		var lb: Array[Basis] = []
		gb.resize(_n)
		lb.resize(_n)
		var giros_q: Array[Quaternion] = giros_seg[q]
		for j in _ordem:
			var p: int = _pais[j]
			var base_pai: Basis = Basis() if p < 0 else gb[p]
			var s: int = seg_de[j]
			if s >= 0:
				gb[j] = Basis(giros_q[s]) * _rep[j].basis.orthonormalized()
			else:
				gb[j] = base_pai * _rest[j].basis.orthonormalized()
			lb[j] = (base_pai.inverse() * gb[j]) if p >= 0 else gb[j]
		gb_f.append(gb)
		lb_f.append(lb)
	# a queda para trás: o giro vai junto do quadril, então só o osso da raiz muda (os outros seguem o pai)
	if nome in GIRO_PARA_TRAS:
		var q_ultimo := tempos.size() - 1
		var g_fim := _globais(lb_f[q_ultimo], Vector3.ZERO)
		var h: Vector3 = g_fim[_topo].origin - g_fim[_raiz].origin
		h = (h - _up * h.dot(_up)).normalized()
		# no GLB, sem a rotação de 180° que o militar ganha ao ser criado (Soldado.criar_inteiro), as costas ficam em -Z
		var tras: Vector3 = _alvo.global_transform.basis.inverse() * Vector3.FORWARD
		tras = (tras - _up * tras.dot(_up)).normalized()
		var giro_total := acos(clampf(h.dot(tras), -1.0, 1.0)) * signf(h.cross(tras).dot(_up))
		print("  %s: a cabeça cai %.0f° fora de trás; o corpo gira %.0f° em volta do quadril" % [
			nome, rad_to_deg(acos(clampf(h.dot(tras), -1.0, 1.0))), rad_to_deg(giro_total)])
		for q in tempos.size():
			var fator := smoothstep(0.0, tempos[q_ultimo], tempos[q])
			var rotacao := Basis(_up, giro_total * fator)
			var base_pai: Basis = Basis() if _pais[_raiz] < 0 else gb_f[q][_pais[_raiz]]
			lb_f[q][_raiz] = base_pai.inverse() * (rotacao * gb_f[q][_raiz])
	# o quadril acompanha o do Mixamo na vertical, na proporção das pernas, e não sai do lugar; nunca passa da altura em pé (ver o cabeçalho)
	var deslocamento: Array[float] = []
	var origem_inicio: Vector3 = glob_f[0][raiz_f].origin
	for q in tempos.size():
		var origem_q: Vector3 = glob_f[q][raiz_f].origin
		deslocamento.append(minf((origem_q - origem_inicio).dot(up_f) * k, 0.0))
	# encosta no piso: no fim, a altura mínima do corpo tem que ser a mesma que tinha em pé
	var q_fim := tempos.size() - 1
	var cal := h_repouso.x - _alturas(_vertices(_globais(lb_f[q_fim], _origem_raiz(gb_f[q_fim], deslocamento[q_fim])))).x
	var v_fim := _vertices(_globais(lb_f[q_fim], _origem_raiz(gb_f[q_fim], deslocamento[q_fim] + cal)))
	var h_fim := _alturas(v_fim)
	var escala := 1.8 / (h_repouso.y - h_repouso.x)
	var giro_b: Basis = glob_f[q_fim][raiz_f].basis.orthonormalized() * glob_f[0][raiz_f].basis.orthonormalized().inverse()
	var giro := rad_to_deg(acos(clampf((giro_b.x.x + giro_b.y.y + giro_b.z.z - 1.0) / 2.0, -1.0, 1.0)))
	# a postura no fim, em alturas do corpo e relativa ao quadril: o Mixamo e o militar têm que dar o mesmo número
	var gt_fim: Array[Transform3D] = _globais(lb_f[q_fim], _origem_raiz(gb_f[q_fim], deslocamento[q_fim] + cal))
	var gs_fim: Array = glob_f[q_fim]
	var h_s: float = (rep_f[topo_f].origin - rep_f[pe_f].origin).dot(up_f)
	var h_t: float = (_rep[_topo].origin - _rep[_pe].origin).dot(_up)
	var mao_f: int = sk.find_bone("mixamorig_LeftHand")
	var mao_t: int = _ia["CC_Base_L_Hand_055"]
	var pe_f_esq: int = sk.find_bone("mixamorig_LeftFoot")
	var pe_t_esq: int = _ia["CC_Base_L_Foot_05"]
	var cabeca_s: float = (gs_fim[topo_f].origin - gs_fim[raiz_f].origin).dot(up_f) / h_s
	var cabeca_t: float = (gt_fim[_topo].origin - gt_fim[_raiz].origin).dot(_up) / h_t
	var mao_s_v: float = (gs_fim[mao_f].origin - gs_fim[raiz_f].origin).dot(up_f) / h_s
	var mao_t_v: float = (gt_fim[mao_t].origin - gt_fim[_raiz].origin).dot(_up) / h_t
	var pe_s_v: float = (gs_fim[pe_f_esq].origin - gs_fim[raiz_f].origin).dot(up_f) / h_s
	var pe_t_v: float = (gt_fim[pe_t_esq].origin - gt_fim[_raiz].origin).dot(_up) / h_t
	print("  no fim, altura relativa ao quadril (Mixamo/militar): cabeça %.2f/%.2f, mão %.2f/%.2f, pé %.2f/%.2f" % [
		cabeca_s, cabeca_t, mao_s_v, mao_t_v, pe_s_v, pe_t_v])
	var alturas_m := ""
	for nome_osso in ["CC_Base_Hip_01", "CC_Base_Spine02_035", "CC_Base_Head_038", "CC_Base_L_Upperarm_050", "CC_Base_L_Hand_055", "CC_Base_L_Calf_04", "CC_Base_L_Foot_05"]:
		var alt: float = (gt_fim[_ia[nome_osso]].origin.dot(_up) - h_fim.x) * escala
		alturas_m += "%s %.2f m, " % [nome_osso.trim_prefix("CC_Base_"), alt]
	print("  no fim, altura dos ossos acima do piso: " + alturas_m)
	# a conferência: a animação começa na pose de repouso (sem pulo), e depois de encaixar cada segmento aponta igual ao do Mixamo
	var pulo := 0.0
	for j in _n:
		var b0: Basis = lb_f[0][j]
		pulo = maxf(pulo, _angulo_bases(b0, _rest[j].basis))
	var erro_seg := 0.0
	for q in tempos.size():
		if tempos[q] < TEMPO_DE_ENCAIXE:
			continue
		var gt_q: Array[Transform3D] = _globais(lb_f[q], _rest[_raiz].origin)
		for s in seg_a.size():
			var alvo: Vector3 = (conv * (glob_f[q][seg_b[s]].origin - glob_f[q][seg_a[s]].origin)).normalized()
			var obtido: Vector3 = (gt_q[seg_b_t[s]].origin - gt_q[seg_a_t[s]].origin).normalized()
			erro_seg = maxf(erro_seg, _angulo_graus(alvo, obtido))
	print("  início: maior giro em relação ao repouso %.3f°; depois do encaixe, maior erro de segmento %.3f°" % [pulo, erro_seg])
	var salto_max := 0.0
	var osso_salto := ""
	for j in _n:
		if fonte_de[j] < 0:
			continue
		for q in range(1, tempos.size()):
			var b_ant: Basis = lb_f[q - 1][j]
			var b_atu: Basis = lb_f[q][j]
			var salto := _angulo_bases(b_ant, b_atu)
			if salto > salto_max:
				salto_max = salto
				osso_salto = _alvo.get_bone_name(j)
	print("  maior giro de um osso entre dois quadros: %.1f° (%s)" % [salto_max, osso_salto])
	var fonte_salto := 0.0
	var fonte_onde := ""
	var alvo_salto := 0.0
	var alvo_onde := ""
	var gts: Array = []
	for q in tempos.size():
		gts.append(_globais(lb_f[q], _rest[_raiz].origin))
	for s in seg_a.size():
		for q in range(1, tempos.size()):
			var fa: Vector3 = (conv * (glob_f[q - 1][seg_b[s]].origin - glob_f[q - 1][seg_a[s]].origin)).normalized()
			var fb: Vector3 = (conv * (glob_f[q][seg_b[s]].origin - glob_f[q][seg_a[s]].origin)).normalized()
			var g0: Array[Transform3D] = gts[q - 1]
			var g1: Array[Transform3D] = gts[q]
			var ta: Vector3 = (g0[seg_b_t[s]].origin - g0[seg_a_t[s]].origin).normalized()
			var tb: Vector3 = (g1[seg_b_t[s]].origin - g1[seg_a_t[s]].origin).normalized()
			var ang_f := _angulo_graus(fa, fb)
			var ang_t := _angulo_graus(ta, tb)
			if ang_f > fonte_salto:
				fonte_salto = ang_f
				fonte_onde = "%s em %.3f s" % [SEGMENTOS[s][0], tempos[q]]
			if ang_t > alvo_salto:
				alvo_salto = ang_t
				alvo_onde = "%s em %.3f s" % [SEGMENTOS[s][2], tempos[q]]
	print("  salto de direção de segmento: no Mixamo %.1f° (%s), no militar %.1f° (%s)" % [
		fonte_salto, fonte_onde, alvo_salto, alvo_onde])
	var local_fonte := 0.0
	var local_onde := ""
	for i in n_f:
		for q in range(1, tempos.size()):
			var la := _local_da_fonte(fonte, trilha_rot[i], trilha_pos[i], rest_f[i], tempos[q - 1]).basis
			var lb_ := _local_da_fonte(fonte, trilha_rot[i], trilha_pos[i], rest_f[i], tempos[q]).basis
			var sa := _angulo_bases(la, lb_)
			if sa > local_fonte:
				local_fonte = sa
				local_onde = "%s em %.3f s" % [sk.get_bone_name(i), tempos[q]]
	print("  maior giro local de um osso do Mixamo entre dois quadros: %.1f° (%s)" % [local_fonte, local_onde])
	# a biblioteca: uma trilha de rotação por osso do militar que segue o Mixamo, e a posição do quadril
	var anim := Animation.new()
	anim.length = dur
	for j in _n:
		if fonte_de[j] < 0:
			continue
		var ti := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(ti, NodePath(str(_caminho) + ":" + _alvo.get_bone_name(j)))
		for q in tempos.size():
			var lb_q: Array = lb_f[q]
			var b_q: Basis = lb_q[j]
			anim.rotation_track_insert_key(ti, tempos[q], b_q.orthonormalized().get_rotation_quaternion())
	var tp := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(tp, NodePath(str(_caminho) + ":" + RAIZ_MILITAR))
	for q in tempos.size():
		var fracao: float = tempos[q] / dur
		anim.position_track_insert_key(tp, tempos[q], _origem_raiz(gb_f[q], deslocamento[q] + cal * fracao))
	var desl_min := INF
	var desl_max := -INF
	for x in deslocamento:
		desl_min = minf(desl_min, x)
		desl_max = maxf(desl_max, x)
	print("%s: %.2f s, %d quadros | quadril %.1f..%.1f unidades | calibragem %.2f | deitado: altura %.2f m, largura %.2f m | pé no piso %.3f unidades | giro do quadril %.0f°" % [
		nome, dur, tempos.size(), desl_min, desl_max, cal,
		(h_fim.y - h_fim.x) * escala, _largura_no_chao(v_fim) * escala, h_fim.x - h_repouso.x, giro])
	root.remove_child(fbx)
	fbx.free()
	return anim


## A pose de cada osso do militar no espaço do esqueleto, a partir das bases locais `lb` e da origem do quadril.
func _globais(lb: Array, origem_raiz: Vector3) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(_n)
	for j in _ordem:
		var p: int = _pais[j]
		var origem: Vector3 = origem_raiz if j == _raiz else _rest[j].origin
		var b: Basis = lb[j]
		var loc := Transform3D(b, origem)
		g[j] = (g[p] * loc) if p >= 0 else loc
	return g


## A origem local do quadril, dado o deslocamento (em unidades do militar) na direção de cima do esqueleto.
func _origem_raiz(gb: Array, deslocamento: float) -> Vector3:
	var p: int = _pais[_raiz]
	var inversa: Basis = Basis() if p < 0 else (gb[p] as Basis).inverse()
	return _rest[_raiz].origin + inversa * (_up * deslocamento)


## Os vértices do militar na pose `g` (uma transformação global por osso), com a pele (cada vértice segue os ossos dele).
func _vertices(g: Array) -> PackedVector3Array:
	var todos := PackedVector3Array()
	for m in _malhas:
		var dic: Dictionary = m
		var vertices: PackedVector3Array = dic["vertices"]
		var ossos: PackedInt32Array = dic["ossos"]
		var pesos: PackedFloat32Array = dic["pesos"]
		var osso_do_bind: PackedInt32Array = dic["binds_osso"]
		var pose_do_bind: Array = dic["binds_pose"]
		var poses: Array = []
		for b in osso_do_bind.size():
			var g_osso: Transform3D = g[osso_do_bind[b]]
			poses.append(g_osso * (pose_do_bind[b] as Transform3D))
		for v in vertices.size():
			var p := Vector3.ZERO
			for k in 4:
				var w: float = pesos[v * 4 + k]
				if w > 0.0:
					var pose_k: Transform3D = poses[ossos[v * 4 + k]]
					p += w * (pose_k * vertices[v])
			todos.append(p)
	return todos


## A menor e a maior altura (na direção de cima) dos vértices, em unidades do militar.
func _alturas(v: PackedVector3Array) -> Vector2:
	var baixo := INF
	var alto := -INF
	for p in v:
		var h := p.dot(_up)
		baixo = minf(baixo, h)
		alto = maxf(alto, h)
	return Vector2(baixo, alto)


## A maior extensão do corpo no chão (no plano perpendicular à direção de cima), em unidades do militar.
func _largura_no_chao(v: PackedVector3Array) -> float:
	var lado: Vector3 = Vector3.RIGHT if absf(_up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var eixo_a: Vector3 = _up.cross(lado).normalized()
	var eixo_b: Vector3 = _up.cross(eixo_a).normalized()
	var a_min := INF
	var a_max := -INF
	var b_min := INF
	var b_max := -INF
	for p in v:
		var pa := p.dot(eixo_a)
		var pb := p.dot(eixo_b)
		a_min = minf(a_min, pa)
		a_max = maxf(a_max, pa)
		b_min = minf(b_min, pb)
		b_max = maxf(b_max, pb)
	return maxf(a_max - a_min, b_max - b_min)


## As malhas do militar que têm pele, com o que a conta da pele precisa (os ossos de cada vínculo e as poses de vínculo).
func _malhas_com_pele(glb: Node3D) -> Array:
	var lista: Array = []
	for no in glb.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		if malha.mesh == null or malha.skin == null:
			continue
		var osso_do_bind := PackedInt32Array()
		var pose_do_bind: Array = []
		for b in malha.skin.get_bind_count():
			var idx: int = _ia.get(malha.skin.get_bind_name(b), -1)
			if idx < 0:
				push_error("o osso %s da pele não está no esqueleto" % malha.skin.get_bind_name(b))
			osso_do_bind.append(idx)
			pose_do_bind.append(malha.skin.get_bind_pose(b))
		for s in malha.mesh.get_surface_count():
			var dados: Array = malha.mesh.surface_get_arrays(s)
			lista.append({
				"vertices": dados[Mesh.ARRAY_VERTEX],
				"ossos": dados[Mesh.ARRAY_BONES],
				"pesos": dados[Mesh.ARRAY_WEIGHTS],
				"binds_osso": osso_do_bind,
				"binds_pose": pose_do_bind,
			})
	return lista


## A transformação local de um osso no quadro `t`: a da trilha, se a animação tem uma; senão, a do repouso.
static func _local_da_fonte(fonte: Animation, ti_rot: int, ti_pos: int, rest: Transform3D, t: float) -> Transform3D:
	var base: Basis = rest.basis
	var origem: Vector3 = rest.origin
	if ti_rot >= 0:
		base = Basis(fonte.rotation_track_interpolate(ti_rot, t))
	if ti_pos >= 0:
		origem = fonte.position_track_interpolate(ti_pos, t)
	return Transform3D(base, origem)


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


## O ângulo, em graus, entre duas orientações (o giro que leva uma à outra).
static func _angulo_bases(a: Basis, b: Basis) -> float:
	var r: Basis = a.orthonormalized().transposed() * b.orthonormalized()
	return rad_to_deg(acos(clampf((r.x.x + r.y.y + r.z.z - 1.0) / 2.0, -1.0, 1.0)))

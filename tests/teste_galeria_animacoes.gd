extends SceneTree
## Teste (headless) da galeria das animações dos bots (scenes/galeria_animacoes.tscn). Cada bot da fila tem o clipe que o
## nome dele diz, as bibliotecas corpo e morte, e o esqueleto é mexido pela animação. As que fazem laço continuam tocando; as
## de uma vez acabam, esperam a pausa e voltam a tocar. Os bots ficam numa fila, espaçados e com os pés no chão.

const GALERIA := "res://scenes/galeria_animacoes.tscn"
const Galeria := preload("res://scripts/galeria_animacoes.gd")

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	var galeria := (load(GALERIA) as PackedScene).instantiate() as Node3D
	root.add_child(galeria)
	await process_frame

	var bots: Array[Node3D] = []
	for i in Galeria.FILA.size():
		bots.append(galeria.get_node("Bot%d" % i) as Node3D)
	_check("a galeria tem um bot por animação", bots.size() == 12 and not bots.has(null), "%d bots" % bots.size())

	var espacados := true
	for i in range(1, bots.size()):
		var dx := bots[i].position.x - bots[i - 1].position.x
		if absf(dx - Galeria.ESPACO) > 0.001 or absf(bots[i].position.z - bots[i - 1].position.z) > 0.001:
			espacados = false
	_check("os bots estão numa fila, espaçados", espacados)

	# o pai do militar está a meia altura dele: os pés caem no chão (y = 0)
	var pes_no_chao := true
	for b in bots:
		var militar := b.get_child(0) as Node3D
		if absf(b.position.y + militar.position.y) > 0.001:
			pes_no_chao = false
	_check("os pés dos bots ficam no chão", pes_no_chao)

	var aps: Array[AnimationPlayer] = []
	var faltando := ""
	var bibliotecas_certas := true
	var clipes_certos := true
	for i in bots.size():
		var ap := bots[i].find_child("AnimationPlayer", true, false) as AnimationPlayer
		aps.append(ap)
		if ap == null:
			bibliotecas_certas = false
			faltando += " bot%d sem AnimationPlayer;" % i
			continue
		if not ap.has_animation_library("corpo") or not ap.has_animation_library("morte"):
			bibliotecas_certas = false
			faltando += " bot%d sem biblioteca;" % i
		if not ap.has_animation(Galeria.FILA[i][1]):
			clipes_certos = false
			faltando += " bot%d sem %s;" % [i, Galeria.FILA[i][1]]
	_check("cada bot tem as bibliotecas corpo e morte", bibliotecas_certas, faltando)
	_check("cada bot tem o clipe do nome dele", clipes_certos, faltando)

	# uma janela de três segundos de tempo real: o quadril do Andar se mexe; os de laço seguem tocando; o dano para, espera a
	# pausa e volta a tocar
	var sk := bots[0].find_child("Skeleton3D", true, false) as Skeleton3D
	var quadril := sk.find_bone("CC_Base_Hip_01")
	var alturas: Array[float] = []
	var dano := aps[4]
	var dano_parou := false
	var dano_voltou := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		await process_frame
		sk.force_update_all_bone_transforms()
		alturas.append(sk.get_bone_global_pose(quadril).origin.z)
		if not dano.is_playing():
			dano_parou = true
		elif dano_parou:
			dano_voltou = true
	var variacao: float = alturas.max() - alturas.min()
	_check("o Andar mexe o quadril do militar", variacao > 0.01, "variação %.3f" % variacao)
	var laco_ok := true
	for i in [0, 1, 2, 3]:
		if not aps[i].is_playing():
			laco_ok = false
	_check("os clipes de laço continuam tocando", laco_ok)
	_check("o dano para depois de uma vez, espera e volta a tocar", dano_parou and dano_voltou)

	print("")
	if _falhas == 0:
		print("TESTE GALERIA ANIMAÇÕES: TODAS AS VERIFICAÇÕES PASSARAM")
		quit(0)
	else:
		print("TESTE GALERIA ANIMAÇÕES: %d FALHA(S)" % _falhas)
		quit(1)

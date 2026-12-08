extends Node3D
## A galeria das animações dos bots (cena scenes/galeria_animacoes.tscn): uma fila de militares, de frente para a câmera,
## cada um fazendo uma animação, com o nome dela acima. As de corpo (andar, correr, mirar, pular, dano) vêm de
## assets/modelos/soldado/animacoes, refeitas da Universal Animation Library (ver tools/gerar_animacoes_corpo.gd); as de
## morte vêm de assets/modelos/soldado/morte. Quando uma animação de uma vez acaba, o bot espera PAUSA segundos e volta a
## fazê-la, para a fila ficar sempre se mexendo.

const ESPACO := 1.4
const PAUSA := 1.5
const ANIMACOES_CORPO := "res://assets/modelos/soldado/animacoes/animacoes_corpo.res"
## O nome que aparece sobre o bot, e o clipe dele: "biblioteca/clipe".
const FILA := [
	["Andar", "corpo/andar"],
	["Correr", "corpo/correr"],
	["Mirar em pé", "corpo/mirar_parado"],
	["Mirar agachado", "corpo/mirar_agachado"],
	["Dano no peito", "corpo/dano_peito"],
	["Dano na cabeça", "corpo/dano_cabeca"],
	["Pular", "corpo/pular"],
	["Slide", "corpo/deslizar"],
	["Morte: tiro nas costas", "morte/pelas_costas"],
	["Morte: tiro pela frente", "morte/tiro_barriga"],
	["Vários tiros", "morte/rajada_corpo"],
	["Morte: tiro na cabeça", "morte/agachado"],
]

## Cada bot: o AnimationPlayer dele, o clipe e o tempo que ele espera depois de uma animação que acabou.
var _bots: Array = []


func _ready() -> void:
	_montar_cenario()
	for i in FILA.size():
		_colocar_bot(i, (i - (FILA.size() - 1) * 0.5) * ESPACO)


func _process(delta: float) -> void:
	for bot in _bots:
		var ap: AnimationPlayer = bot["ap"]
		if ap.is_playing():
			continue
		bot["pausa"] = float(bot["pausa"]) + delta
		if bot["pausa"] >= PAUSA:
			bot["pausa"] = 0.0
			ap.play(bot["clipe"])


func _colocar_bot(i: int, x: float) -> void:
	var base := Node3D.new()
	base.name = "Bot%d" % i
	# o militar tem a origem a meia altura acima dos pés (ver Soldado.criar_inteiro): o pai fica a essa altura do chão
	base.position = Vector3(x, Soldado.ALTURA_INTEIRO * 0.5, 0.0)
	add_child(base)
	var militar := Soldado.criar_inteiro(Soldado.ALTURA_INTEIRO)
	base.add_child(militar)
	var ap := militar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.add_animation_library("corpo", load(ANIMACOES_CORPO) as AnimationLibrary)
	ap.add_animation_library("morte", load(Soldado.ANIMACOES_MORTE) as AnimationLibrary)
	ap.play(FILA[i][1])
	var rotulo := Label3D.new()
	rotulo.name = "Rotulo"
	rotulo.text = FILA[i][0]
	# os nomes se alternam em duas alturas, para os vizinhos não se cobrirem
	rotulo.position = Vector3(0.0, 1.2 + 0.35 * (i % 2), 0.0)
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.font_size = 48
	rotulo.pixel_size = 0.005
	rotulo.outline_size = 12
	base.add_child(rotulo)
	_bots.append({"ap": ap, "clipe": FILA[i][1], "pausa": 0.0})


## O chão, a luz e a câmera de frente para a fila.
func _montar_cenario() -> void:
	var chao := MeshInstance3D.new()
	chao.name = "Chao"
	var plano := PlaneMesh.new()
	plano.size = Vector2(60.0, 30.0)
	chao.mesh = plano
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.37, 0.34)
	chao.material_override = material
	add_child(chao)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sol.shadow_enabled = true
	add_child(sol)
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.55, 0.6, 0.66)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.7, 0.72, 0.75)
	ambiente.ambient_light_energy = 0.6
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	add_child(mundo)
	var camera := Camera3D.new()
	camera.name = "Camera"
	# os bots olham para -Z (ver Soldado.criar_inteiro): a câmera fica na frente deles
	camera.position = Vector3(0.0, 1.5, -8.0)
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	camera.current = true

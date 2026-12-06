extends SceneTree

## Teste (headless) da iluminação da garagem: a grade de lâmpadas (8 colunas × 14 fileiras, cobrindo o teto inteiro até as
## paredes: 112 focos, sem sombra, apontados para o piso, saindo da face de baixo dos tubos), os 112 feixes visíveis (cada um no
## lugar do seu foco e chegando ao piso), o piso (o concreto do modelo, com o verniz, e o mapa de luz das lâmpadas) e as sondas
## de reflexo.

## A grade: 8 colunas (4 do modelo, mais 2 de cada lado) e 14 fileiras (5 do modelo no norte, e o resto até o sul).
const COLUNAS := 8
const FILEIRAS := 14
const TOTAL := COLUNAS * FILEIRAS

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


func _fisica(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cena: PackedScene = load("res://scenes/principal.tscn")
	var p = cena.instantiate()
	root.add_child(p)
	await _quadros(8)
	for b in p.bots:
		b.liberar(false)
	await _fisica(3)
	_testa_focos(p)
	_testa_feixes(p)
	_testa_piso(p)
	_testa_sondas(p)
	if _falhas == 0:
		print("TESTES DA ILUMINAÇÃO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## Um foco por lâmpada da grade: sem sombra, apontando para o piso, saindo da face de baixo do tubo (y entre 4,2 e 4,5 m).
func _testa_focos(p) -> void:
	var mapa: Mapa = p.mapa
	var focos := mapa.find_children("*", "SpotLight3D", false, false)
	_check("%d focos, um por lâmpada da grade (%d colunas × %d fileiras)" % [TOTAL, COLUNAS, FILEIRAS], focos.size() == TOTAL,
		str(focos.size()))
	var omnis := mapa.find_children("*", "OmniLight3D", false, false)
	_check("nenhuma luz omni na garagem (nada de luz solta)", omnis.is_empty(), str(omnis.size()))
	var com_sombra := 0
	var para_baixo := 0
	var na_faixa := 0
	var na_esquerda := 0
	var na_direita := 0
	var no_sul := 0
	var dentro_da_sala := 0
	var sem_o_piso := 0
	for f in focos:
		var foco := f as SpotLight3D
		if foco.shadow_enabled:
			com_sombra += 1
		if (-foco.global_transform.basis.z).dot(Vector3.DOWN) > 0.999:
			para_baixo += 1
		if foco.global_position.y > 4.2 and foco.global_position.y < 4.5:
			na_faixa += 1
		var x := foco.global_position.x
		var z := foco.global_position.z
		if x <= -18.0:
			na_esquerda += 1
		if x >= 18.0:
			na_direita += 1
		if z >= 26.0:
			no_sul += 1
		if absf(x) <= 22.0 and z <= 27.0:
			dentro_da_sala += 1
		# a máscara das luzes deixa o piso de fora: ele recebe a luz pelo mapa de luz
		if (foco.light_cull_mask & Iluminacao.CAMADA_DO_PISO) == 0:
			sem_o_piso += 1
	_check("nenhum foco projeta sombra (mapas de sombra pesariam no celular)", com_sombra == 0, str(com_sombra))
	_check("todos os focos apontam para o piso", para_baixo == TOTAL, str(para_baixo))
	_check("todos saem da face de baixo do tubo (entre 4,2 e 4,5 m)", na_faixa == TOTAL, str(na_faixa))
	_check("a grade chega às duas paredes laterais (%d focos de cada lado, a 18 m ou mais)" % FILEIRAS,
		na_esquerda == FILEIRAS and na_direita == FILEIRAS, "esquerda %d, direita %d" % [na_esquerda, na_direita])
	_check("a grade chega à parede do sul (%d focos a 26 m ou mais)" % COLUNAS, no_sul == COLUNAS, str(no_sul))
	_check("nenhuma lâmpada fora da sala (|x| até 22 m, z até 27 m)", dentro_da_sala == TOTAL, str(dentro_da_sala))
	_check("nenhum foco ilumina o piso (a máscara deixa a camada do piso de fora)", sem_o_piso == TOTAL, str(sem_o_piso))
	if not focos.is_empty():
		var f0 := focos[0] as SpotLight3D
		_check("o foco tem o alcance e o ângulo de Iluminacao", absf(f0.spot_range - Iluminacao.ALCANCE_FOCO) < 0.01
			and absf(f0.spot_angle - Iluminacao.ANGULO_FOCO) < 0.01, "alcance %.1f, ângulo %.1f" % [f0.spot_range, f0.spot_angle])


## Um feixe por foco: o topo no lugar do foco e a base no piso (a 0,027 m). A intensidade é pequena, para a luz ser suave.
func _testa_feixes(p) -> void:
	var mapa: Mapa = p.mapa
	var focos := mapa.find_children("*", "SpotLight3D", false, false)
	var feixes: Array[MeshInstance3D] = []
	for no in mapa.find_children("*", "MeshInstance3D", false, false):
		var mi := no as MeshInstance3D
		var mat := mi.material_override as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path.ends_with("feixe.gdshader"):
			feixes.append(mi)
	_check("%d feixes visíveis, um por foco" % TOTAL, feixes.size() == TOTAL, str(feixes.size()))
	var no_foco := 0
	var no_piso := 0
	for feixe in feixes:
		var mais_perto := INF
		for f in focos:
			mais_perto = minf(mais_perto, (f as SpotLight3D).global_position.distance_to(feixe.global_position))
		if mais_perto < 0.001:
			no_foco += 1
		var base_y := feixe.global_position.y - feixe.mesh.get_aabb().size.y
		if absf(base_y - Iluminacao.ALTURA_PISO) < 0.01:
			no_piso += 1
	_check("cada feixe começa no lugar de um foco (nenhuma luz solta)", no_foco == TOTAL, str(no_foco))
	_check("cada feixe chega ao piso", no_piso == TOTAL, str(no_piso))
	if not feixes.is_empty():
		var intensidade: float = (feixes[0].material_override as ShaderMaterial).get_shader_parameter("intensidade")
		_check("o feixe é suave: intensidade de até 0,1", intensidade > 0.0 and intensidade <= 0.1, str(intensidade))


## O piso é o concreto do modelo (a malha colisao_ de 47 × 57 m, com o material wet_road), com o verniz por cima e o mapa de luz
## das lâmpadas, e fica na camada própria.
func _testa_piso(p) -> void:
	# o piso é a malha colisao_ de 47 × 57 m (o Godot troca o ponto do nome por _, então procura pelo tamanho)
	var piso: MeshInstance3D = null
	for no in p.mapa.find_children("colisao_*", "MeshInstance3D", true, false):
		var mi := no as MeshInstance3D
		var caixa := mi.get_aabb().size
		if caixa.x > 40.0 and caixa.z > 50.0:
			piso = mi
	_check("o piso (a malha colisao_ de 47 × 57 m) existe no mapa", piso != null)
	if piso == null:
		return
	var original := piso.mesh.surface_get_material(0)
	_check("o material do modelo no piso é o wet_road", original != null
		and String(original.resource_name).to_lower().begins_with("wet_road"))
	var mat := piso.get_surface_override_material(0) as ShaderMaterial
	_check("o piso usa o shader piso_garagem (o verniz)", mat != null and mat.shader != null
		and mat.shader.resource_path.ends_with("piso_garagem.gdshader"))
	if mat == null:
		return
	var cor: Color = mat.get_shader_parameter("cor_concreto")
	_check("a cor do concreto é a do material do GLB", original is StandardMaterial3D
		and cor.is_equal_approx((original as StandardMaterial3D).albedo_color))
	for nome in ["tex_variacao", "tex_agregado", "tex_normal"]:
		var tex := mat.get_shader_parameter(nome) as NoiseTexture2D
		_check("a textura %s existe, com mipmaps" % nome, tex != null and tex.generate_mipmaps)
	_check("o piso tem a camada própria (fora das sondas e das luzes)", piso.layers == Iluminacao.CAMADA_DO_PISO,
		str(piso.layers))
	_testa_mapa_de_luz(piso, mat)


## O mapa de luz do piso: toda a sala recebe luz de alguma lâmpada. Mede a luz em uma grade de pontos sobre a área das lâmpadas.
func _testa_mapa_de_luz(piso: MeshInstance3D, mat: ShaderMaterial) -> void:
	var tex := mat.get_shader_parameter("tex_luz_piso") as ImageTexture
	_check("o piso tem o mapa de luz das lâmpadas", tex != null)
	if tex == null:
		return
	var imagem := tex.get_image()
	var area := piso.global_transform * piso.get_aabb()
	var origem := Vector2(area.position.x, area.position.z)
	var menor := INF
	var x := -19.0
	while x <= 19.0:
		var z := -22.0
		while z <= 22.0:
			var i := int((x - origem.x) / Iluminacao.PASSO_MAPA)
			var j := int((z - origem.y) / Iluminacao.PASSO_MAPA)
			menor = minf(menor, imagem.get_pixel(i, j).r)
			z += 2.0
		x += 2.0
	_check("toda a sala recebe luz de alguma lâmpada (menor luz %.2f; mínimo 0,30)" % menor, menor >= 0.30, "%.3f" % menor)


## A sonda de reflexo: uma só, com a caixa da sala (box projection), tirada uma vez no começo e só com as malhas do mapa.
## A caixa cobre a sala inteira, e o piso cabe inteiro nela: o motor só põe o reflexo numa malha que cabe na caixa da sonda.
func _testa_sondas(p) -> void:
	var sondas: Array[ReflectionProbe] = []
	for no in p.mapa.find_children("*", "ReflectionProbe", false, false):
		sondas.append(no as ReflectionProbe)
	_check("uma sonda de reflexo cobre a sala", sondas.size() == 1, str(sondas.size()))
	if sondas.is_empty():
		return
	var s := sondas[0]
	_check("a sonda é tirada uma vez (sem custo a cada quadro)", s.update_mode == ReflectionProbe.UPDATE_ONCE)
	_check("a sonda usa a caixa da sala (box projection)", s.box_projection)
	_check("a sonda só vê as malhas do mapa (sem personagens)", s.cull_mask == Mapa.CAMADA_DO_MAPA, str(s.cull_mask))
	var caixa_sonda := AABB(s.global_position - s.size * 0.5, s.size)
	_check("a caixa da sonda cobre a sala inteira", caixa_sonda.grow(0.01).encloses(p.mapa._caixa_do_mapa()))
	var piso: MeshInstance3D = null
	for no in p.mapa.find_children("colisao_*", "MeshInstance3D", true, false):
		var mi := no as MeshInstance3D
		if mi.get_aabb().size.x > 40.0 and mi.get_aabb().size.z > 50.0:
			piso = mi
	_check("o piso cabe inteiro na caixa da sonda (senão o motor não põe o reflexo nele)", piso != null
		and caixa_sonda.grow(0.01).encloses(piso.global_transform * piso.get_aabb()))

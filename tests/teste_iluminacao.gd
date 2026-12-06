extends SceneTree

## Teste (headless) da iluminação da garagem: os 52 focos (20 da metade norte, no modelo, e 32 copiados para o sul, até a
## parede; sem sombra, apontados para o piso, saindo da face de baixo dos tubos), os 52 feixes visíveis (cada um no lugar do
## seu foco e chegando ao piso), o piso (o concreto do modelo, com o verniz) e as sondas de reflexo.

## As luzes: 20 no modelo (4 colunas, 5 fileiras no norte) e 32 copiadas para o sul (4 colunas, 8 fileiras).
const TOTAL := 52
const NO_SUL := 32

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


## Um foco por faixa de luz do teto: sem sombra, apontando para o piso, saindo da face de baixo do tubo (y entre 4,2 e 4,5 m).
func _testa_focos(p) -> void:
	var mapa: Mapa = p.mapa
	var focos := mapa.find_children("*", "SpotLight3D", false, false)
	_check("52 focos, um por faixa de luz (20 do norte e 32 do sul)", focos.size() == TOTAL, str(focos.size()))
	var omnis := mapa.find_children("*", "OmniLight3D", false, false)
	_check("nenhuma luz omni na garagem (nada de luz solta)", omnis.is_empty(), str(omnis.size()))
	var com_sombra := 0
	var para_baixo := 0
	var na_faixa := 0
	var no_sul := 0
	for f in focos:
		var foco := f as SpotLight3D
		if foco.shadow_enabled:
			com_sombra += 1
		if (-foco.global_transform.basis.z).dot(Vector3.DOWN) > 0.999:
			para_baixo += 1
		if foco.global_position.y > 4.2 and foco.global_position.y < 4.5:
			na_faixa += 1
		# as cópias do sul começam depois da fileira do norte, que fica em z ≈ -8,3
		if foco.global_position.z > -8.0:
			no_sul += 1
	_check("nenhum foco projeta sombra (mapas de sombra pesariam no celular)", com_sombra == 0, str(com_sombra))
	_check("todos os focos apontam para o piso", para_baixo == TOTAL, str(para_baixo))
	_check("todos saem da face de baixo do tubo (entre 4,2 e 4,5 m)", na_faixa == TOTAL, str(na_faixa))
	_check("o sul tem luz até a parede (32 focos depois da fileira do norte)", no_sul == NO_SUL, str(no_sul))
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
	_check("52 feixes visíveis, um por foco", feixes.size() == TOTAL, str(feixes.size()))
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


## O piso é o concreto do modelo (a malha colisao_ de 47 × 57 m, com o material wet_road) e tem o verniz por cima.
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
	_check("as malhas do mapa estão na camada das sondas", (piso.layers & Mapa.CAMADA_DO_MAPA) != 0)


## As sondas de reflexo: duas, uma em cada metade da garagem, com a caixa da sala (box projection), tiradas uma vez no
## começo, e só com as malhas do mapa. Juntas, cobrem a sala inteira.
func _testa_sondas(p) -> void:
	var sondas: Array[ReflectionProbe] = []
	for no in p.mapa.find_children("*", "ReflectionProbe", false, false):
		sondas.append(no as ReflectionProbe)
	_check("duas sondas de reflexo, uma em cada metade da garagem", sondas.size() == 2, str(sondas.size()))
	var uma_vez := 0
	var com_caixa := 0
	var na_camada := 0
	var caixa_total := AABB()
	var primeira := true
	for s in sondas:
		if s.update_mode == ReflectionProbe.UPDATE_ONCE:
			uma_vez += 1
		if s.box_projection:
			com_caixa += 1
		if s.cull_mask == Mapa.CAMADA_DO_MAPA:
			na_camada += 1
		var caixa_sonda := AABB(s.global_position - s.size * 0.5, s.size)
		caixa_total = caixa_sonda if primeira else caixa_total.merge(caixa_sonda)
		primeira = false
	_check("as sondas são tiradas uma vez (sem custo a cada quadro)", uma_vez == sondas.size(), str(uma_vez))
	_check("as sondas usam a caixa da sala (box projection)", com_caixa == sondas.size(), str(com_caixa))
	_check("as sondas só veem as malhas do mapa (sem personagens)", na_camada == sondas.size(), str(na_camada))
	_check("as sondas cobrem a sala inteira", caixa_total.grow(0.01).encloses(p.mapa._caixa_do_mapa()))

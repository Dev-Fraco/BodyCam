extends SceneTree

## Teste (headless) da iluminação da garagem: os 20 focos (sem sombra, apontados para o piso, saindo da face de baixo dos
## tubos), os 20 feixes visíveis (cada um no lugar do seu foco e chegando ao piso), o piso (o shader de poças, com as texturas
## grey_plaster_03 de 4K) e a fumaça (partículas macias e de tamanhos variados, com as lâmpadas para clarear onde
## cruzam um feixe).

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
	_testa_fumaca(p)
	if _falhas == 0:
		print("TESTES DA ILUMINAÇÃO PASSARAM")
	else:
		print("FALHAS: %d" % _falhas)
	quit(1 if _falhas > 0 else 0)


## Um foco por faixa de luz do teto: sem sombra, apontando para o piso, saindo da face de baixo do tubo (y entre 4,2 e 4,5 m).
func _testa_focos(p) -> void:
	var mapa: Mapa = p.mapa
	var focos := mapa.find_children("*", "SpotLight3D", false, false)
	_check("20 focos, um por faixa de luz", focos.size() == 20, str(focos.size()))
	var omnis := mapa.find_children("*", "OmniLight3D", false, false)
	_check("nenhuma luz omni na garagem (nada de luz solta)", omnis.is_empty(), str(omnis.size()))
	var com_sombra := 0
	var para_baixo := 0
	var na_faixa := 0
	for f in focos:
		var foco := f as SpotLight3D
		if foco.shadow_enabled:
			com_sombra += 1
		if (-foco.global_transform.basis.z).dot(Vector3.DOWN) > 0.999:
			para_baixo += 1
		if foco.global_position.y > 4.2 and foco.global_position.y < 4.5:
			na_faixa += 1
	_check("nenhum foco projeta sombra (20 mapas de sombra pesariam no celular)", com_sombra == 0, str(com_sombra))
	_check("todos os focos apontam para o piso", para_baixo == 20, str(para_baixo))
	_check("todos saem da face de baixo do tubo (entre 4,2 e 4,5 m)", na_faixa == 20, str(na_faixa))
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
	_check("20 feixes visíveis, um por foco", feixes.size() == 20, str(feixes.size()))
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
	_check("cada feixe começa no lugar de um foco (nenhuma luz solta)", no_foco == 20, str(no_foco))
	_check("cada feixe chega ao piso", no_piso == 20, str(no_piso))
	if not feixes.is_empty():
		var intensidade: float = (feixes[0].material_override as ShaderMaterial).get_shader_parameter("intensidade")
		_check("o feixe é suave: intensidade de até 0,1", intensidade > 0.0 and intensidade <= 0.1, str(intensidade))


## O piso (colisao_Plane.016, com o material wet_road do GLB) usa o shader de poças e as texturas grey_plaster_03 de 4K. O
## piso não tem rotação, porque o shader põe a tangente no eixo X e a binormal em -Z.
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
	var mat := piso.get_surface_override_material(0) as ShaderMaterial
	_check("o piso usa o shader de poças", mat != null and mat.shader != null
		and mat.shader.resource_path.ends_with("chao_molhado.gdshader"))
	if mat == null:
		return
	for nome in ["tex_cor", "tex_normal", "tex_rug_ao", "tex_altura"]:
		var tex := mat.get_shader_parameter(nome) as Texture2D
		_check("a textura %s tem 4096 px" % nome, tex != null and tex.get_width() == 4096 and tex.get_height() == 4096,
			"" if tex == null else "%d × %d" % [tex.get_width(), tex.get_height()])
	_check("as manchas de umidade e as poças têm ruído", mat.get_shader_parameter("ruido_umidade") != null
		and mat.get_shader_parameter("ruido_mancha") != null)
	_check("o piso não tem rotação (o shader assume isso)", piso.global_transform.basis.is_equal_approx(Basis.IDENTITY))


## A fumaça: partículas macias de tamanhos e velocidades variados, que derivam devagar na horizontal, e o shader com as 20
## lâmpadas e a altura do feixe (do teto ao piso). A caixa de visibilidade cobre a garagem inteira.
func _testa_fumaca(p) -> void:
	var fumaca := p.mapa.find_child("Fumaca", false, false) as GPUParticles3D
	_check("a fumaça existe, com %d partículas" % Iluminacao.PARTICULAS, fumaca != null and fumaca.amount == Iluminacao.PARTICULAS,
		"" if fumaca == null else str(fumaca.amount))
	if fumaca == null:
		return
	var processo := fumaca.process_material as ParticleProcessMaterial
	_check("tamanhos e velocidades variam (sem repetição visível)", processo != null
		and processo.scale_min < processo.scale_max and processo.initial_velocity_min < processo.initial_velocity_max)
	_check("a fumaça deriva devagar e na horizontal (sem gravidade e sem subir)", processo != null
		and processo.gravity.is_zero_approx() and absf(processo.direction.y) < 0.001 and processo.initial_velocity_max <= 0.3)
	var mat := fumaca.draw_pass_1.material as ShaderMaterial
	_check("o shader da fumaça recebe as 20 lâmpadas", mat != null
		and (mat.get_shader_parameter("lampadas") as PackedVector4Array).size() == 20)
	var altura: float = mat.get_shader_parameter("altura_feixe")
	_check("a altura do feixe no shader vai do teto ao piso (4,3 m)", absf(altura - 4.3) < 0.05, str(altura))
	var caixa := fumaca.visibility_aabb
	_check("a caixa de visibilidade cobre a garagem", caixa.has_point(Vector3(-22.0, 2.0, -26.0))
		and caixa.has_point(Vector3(22.0, 2.0, 26.0)))

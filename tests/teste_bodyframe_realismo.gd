extends SceneTree
## Teste (headless) do BODYFRAME REALISM SHADER: os arquivos do pacote, os uniforms dos shaders, os nove efeitos, o
## controlador (ligar, intensidade, ajustar, ativo), a qualidade por aparelho, a troca e a devolução dos materiais
## (só nas superfícies opacas e indicadas), as marcas de bala, a gradação (LUT por canal e ajustes do Environment), a
## poeira e os feixes. A compilação para o renderizador Mobile e o desenho não acontecem aqui (headless não renderiza):
## isso é verificado à parte, com render.

const PASTA := "res://addons/bodyframe_realism/"

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _cor_perto(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func _run() -> void:
	await process_frame

	# 1. arquivos do pacote
	var arquivos := [
		"shaders/superficie_bodyframe.gdshader", "shaders/poeira_ambiente.gdshader", "shaders/feixe_luz.gdshader",
		"shaders/modulos/ruido.gdshaderinc", "shaders/modulos/pbr_materiais.gdshaderinc",
		"shaders/modulos/contato_sombra.gdshaderinc", "shaders/modulos/piso_molhado.gdshaderinc",
		"shaders/modulos/desgaste_sujeira.gdshaderinc", "shaders/modulos/dano_superficie.gdshaderinc",
		"shaders/modulos/aro_luz.gdshaderinc", "efeitos/efeito_realismo.gd", "efeitos/materiais_pbr.gd",
		"efeitos/sombra_contato.gd", "efeitos/piso_molhado.gd", "efeitos/dano.gd", "efeitos/desgaste_sujeira.gd",
		"efeitos/aro_luz.gd", "efeitos/poeira.gd", "efeitos/feixes_luz.gd", "efeitos/grade_cinema.gd",
		"perfis_qualidade.gd", "bodyframe_realism.gd", "README.md",
	]
	var faltando := []
	for arquivo in arquivos:
		if not FileAccess.file_exists(PASTA + arquivo):
			faltando.append(arquivo)
	_check("os arquivos do pacote estão todos no lugar", faltando.is_empty(), ", ".join(faltando))

	# 2. shaders: carregam e declaram os uniforms de cada módulo
	var superficie := load(PASTA + "shaders/superficie_bodyframe.gdshader") as Shader
	_check("shader de superfície carrega", superficie != null)
	var uniformes_superficie := []
	if superficie != null:
		for u in superficie.get_shader_uniform_list():
			uniformes_superficie.append(u["name"])
	var esperados := [
		"bf_cor_base", "bf_textura_cor", "bf_textura_normal", "bf_usa_normal", "bf_forca_tipo", "bf_forca_relevo",
		"bf_escala", "bf_veio", "bf_piso_y", "bf_umidade", "bf_poca_cobertura", "bf_oc_forca", "bf_oc_cavidade",
		"bf_usa_oc_textura", "bf_oc_textura", "bf_desgaste", "bf_sujeira", "bf_cor_sujeira", "bf_fissuras",
		"bf_arranhoes", "bf_marcas", "bf_impactos_n", "bf_impactos", "bf_aro_forca", "bf_aro_potencia", "bf_aro_cor",
	]
	var sem := []
	for e in esperados:
		if not uniformes_superficie.has(e):
			sem.append(e)
	_check("o shader de superfície declara os uniforms dos oito módulos", sem.is_empty(), ", ".join(sem))
	var poeira_shader := load(PASTA + "shaders/poeira_ambiente.gdshader") as Shader
	var feixe_shader := load(PASTA + "shaders/feixe_luz.gdshader") as Shader
	_check("shaders de poeira e de feixe carregam", poeira_shader != null and feixe_shader != null)

	# 3. controlador com a cena de teste
	var bf := BodyframeRealism.new()
	root.add_child(bf)
	await process_frame
	var nomes := bf.efeitos().keys()
	nomes.sort()
	_check("nove efeitos, cada um com o nome do arquivo",
		nomes == ["aro_luz", "contato_sombra", "dano", "desgaste_sujeira", "feixes", "grade_cinema", "materiais_pbr", "piso_molhado", "poeira"],
		", ".join(nomes))
	_check("ligar com nome que não existe devolve falso", not bf.ligar("nao_existe", true))
	_check("ligar o piso molhado desliga o efeito", bf.ligar("piso_molhado", false) and not bf.piso.ativo)
	bf.ligar("piso_molhado", true)
	_check("intensidade é guardada e limitada a 0..1", bf.definir_intensidade("dano", 0.5) and is_equal_approx(bf.dano.intensidade, 0.5)
		and bf.definir_intensidade("dano", 3.0) and is_equal_approx(bf.dano.intensidade, 1.0))
	bf.definir_intensidade("dano", 1.0)
	_check("ajustar respeita o limite (fissuras 2.0 vira 1.0)", bf.ajustar("dano", "fissuras", 2.0) and is_equal_approx(bf.dano.fissuras, 1.0))
	_check("ajustar propriedade que não existe devolve falso", not bf.ajustar("dano", "nao_existe", 1.0))
	_check("ajustar inteiro mantém o tipo (impactos_max 3.7 vira 4)", bf.ajustar("dano", "impactos_max", 3.7) and bf.dano.impactos_max == 4)
	bf.ajustar("dano", "impactos_max", 8)
	_check("ajustar cor grava direto", bf.ajustar("grade_cinema", "temperatura", 0.5) and is_equal_approx(bf.grade.temperatura, 0.5))
	bf.ajustar("grade_cinema", "temperatura", 0.0)

	# 4. qualidade por aparelho
	bf.definir_qualidade(BodyframeRealism.Qualidade.BAIXA)
	_check("qualidade baixa: sem relevo, sem feixes, sem aro, 2 marcas",
		not bf.pbr.relevo_permitido and not bf.feixes.permitido and not bf.aro.permitido and bf.dano.impactos_max == 2)
	_check("qualidade baixa reduz a escala 3D do viewport", is_equal_approx(root.get_viewport().scaling_3d_scale, 0.75),
		str(root.get_viewport().scaling_3d_scale))
	bf.definir_qualidade(BodyframeRealism.Qualidade.ALTA)
	_check("qualidade alta: tudo liberado, 8 marcas, escala 1", bf.pbr.relevo_permitido and bf.feixes.permitido and bf.dano.impactos_max == 8
		and is_equal_approx(root.get_viewport().scaling_3d_scale, 1.0))
	bf.definir_qualidade(BodyframeRealism.Qualidade.AUTO)
	_check("automático fora do Android vale a alta", bf.nivel_efetivo() == PerfisQualidade.ALTA)
	var chaves_iguais := true
	var chaves_base := PerfisQualidade.perfil(PerfisQualidade.ALTA).keys()
	for nivel in [PerfisQualidade.BAIXA, PerfisQualidade.MEDIA]:
		var chaves := PerfisQualidade.perfil(nivel).keys()
		if chaves.size() != chaves_base.size() or not chaves_base.all(func(c): return chaves.has(c)):
			chaves_iguais = false
	_check("os três perfis têm as mesmas chaves", chaves_iguais)

	# 5. mapa de teste: uma parede, um piso marcado como madeira, um vidro e uma peça marcada para ignorar
	var mapa := Node3D.new()
	mapa.name = "Mapa"
	root.add_child(mapa)
	var parede := _caixa(mapa, "parede_2m_a", Color(0.8, 0.1, 0.1))
	var piso_terra := _caixa(mapa, "piso_terra", Color(0.3, 0.3, 0.3))
	piso_terra.set_meta(BodyframeRealism.META_TIPO, "madeira")
	var vidro := _caixa(mapa, "vidro_janela", Color(0.5, 0.7, 0.9))
	(vidro.mesh as BoxMesh).material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ignorada := _caixa(mapa, "parede_b", Color(0.2, 0.9, 0.2))
	ignorada.set_meta(BodyframeRealism.META_IGNORAR, true)
	var material_vidro: Material = vidro.get_active_material(0)
	var material_parede_original: Material = parede.get_active_material(0)

	var solto := MeshInstance3D.new()
	solto.name = "piso_terra_2"
	_check("tipo pelo nome: parede_2m_a é parede, piso_terra_2 (sem meta) é piso",
		bf.tipo_da_superficie(parede) == "parede" and bf.tipo_da_superficie(solto) == "piso")
	solto.free()
	_check("meta bodyframe_tipo vence o nome: piso_terra marcado como madeira", bf.tipo_da_superficie(piso_terra) == "madeira")

	var trocadas := bf.aplicar_na_cena(mapa)
	_check("aplicar troca só a parede e o piso (o vidro e a peça marcada ficam)",
		trocadas == 2, "trocadas %d" % trocadas)
	var mat_parede := parede.get_active_material(0) as ShaderMaterial
	_check("a parede recebe um ShaderMaterial do BODYFRAME", mat_parede != null and mat_parede.shader == superficie)
	_check("a cor original da parede chega ao shader (bf_cor_base)", mat_parede != null and _cor_perto(mat_parede.get_shader_parameter("bf_cor_base"), Color(0.8, 0.1, 0.1)))
	_check("referência de piso é a base da própria peça (caixa de 1 m centrada na origem: y = -0.5)",
		mat_parede != null and is_equal_approx(mat_parede.get_shader_parameter("bf_piso_y"), -0.5), str(mat_parede.get_shader_parameter("bf_piso_y")))
	var pbr_parede: Dictionary = bf.pbr.predefinicoes["parede"]
	_check("parede usa a predefinição de parede (bf_cor_tipo)", mat_parede != null and _cor_perto(mat_parede.get_shader_parameter("bf_cor_tipo"), pbr_parede["cor"]))
	var mat_piso := piso_terra.get_active_material(0) as ShaderMaterial
	_check("piso marcado como madeira usa a cor de madeira", mat_piso != null and _cor_perto(mat_piso.get_shader_parameter("bf_cor_tipo"), bf.pbr.predefinicoes["madeira"]["cor"]))
	_check("vidro transparente não é trocado", vidro.get_active_material(0) == material_vidro)
	_check("peça marcada para ignorar não é trocada", not (ignorada.get_active_material(0) is ShaderMaterial))

	# 6. marcas de bala
	bf.definir_qualidade(BodyframeRealism.Qualidade.ALTA)
	for i in 10:
		bf.registrar_impacto(Vector3(float(i) * 0.1, 1.0, 0.0), 0.05)
	_check("no máximo 8 marcas valem ao mesmo tempo", bf.dano.quantidade_impactos() == 8, str(bf.dano.quantidade_impactos()))
	_check("a parede recebe a contagem de marcas (bf_impactos_n = 8)", mat_parede != null and mat_parede.get_shader_parameter("bf_impactos_n") == 8)
	bf.definir_qualidade(BodyframeRealism.Qualidade.BAIXA)
	_check("qualidade baixa corta as marcas para 2, também no shader",
		bf.dano.quantidade_impactos() == 2 and mat_parede.get_shader_parameter("bf_impactos_n") == 2)
	bf.definir_qualidade(BodyframeRealism.Qualidade.ALTA)
	bf.limpar_impactos()
	_check("limpar_impactos zera as marcas", bf.dano.quantidade_impactos() == 0 and mat_parede.get_shader_parameter("bf_impactos_n") == 0)

	# 7. restaurar e reativar
	bf.restaurar_na_cena(mapa)
	_check("restaurar devolve o material original da parede", parede.get_active_material(0) == material_parede_original)
	_check("e devolve o piso e o vidro como estavam", not (piso_terra.get_active_material(0) is ShaderMaterial) and vidro.get_active_material(0) == material_vidro)
	bf.aplicar_na_cena(mapa)
	bf.definir_ativo(false)
	_check("desligar o interruptor geral devolve os materiais", parede.get_active_material(0) == material_parede_original)
	bf.definir_ativo(true)
	_check("ligar de novo reaplica nas mesmas superfícies", parede.get_active_material(0) is ShaderMaterial)

	# 8. intensidade zero vira o original no shader
	bf.definir_intensidade("materiais_pbr", 0.0)
	var mat_zero := parede.get_active_material(0) as ShaderMaterial
	_check("intensidade 0 de materiais zera o relevo e a mistura de tipo",
		mat_zero != null and is_equal_approx(mat_zero.get_shader_parameter("bf_forca_relevo"), 0.0)
		and is_equal_approx(mat_zero.get_shader_parameter("bf_forca_tipo"), 0.0))
	bf.definir_intensidade("materiais_pbr", 1.0)

	# 9. gradação: LUT por canal (identidade, curva e temperatura) e ajustes do Environment
	var mundo := WorldEnvironment.new()
	var ambiente := Environment.new()
	ambiente.adjustment_enabled = false
	mundo.environment = ambiente
	root.add_child(mundo)

	var lut := bf.grade.gerar_lut()
	_check("LUT de cor é 256×16", lut.get_width() == 256 and lut.get_height() == 16)
	bf.definir_intensidade("grade_cinema", 0.0)
	var identidade := bf.grade.gerar_lut().get_image()
	_check("com intensidade 0, a LUT é a identidade (coluna 255 é branca, coluna 128 é cinza médio)",
		_cor_perto(identidade.get_pixel(255, 0), Color(1.0, 1.0, 1.0)) and _cor_perto(identidade.get_pixel(128, 0), Color(128.0 / 255.0, 128.0 / 255.0, 128.0 / 255.0)))
	bf.definir_intensidade("grade_cinema", 1.0)
	bf.grade.temperatura = 1.0
	var quente := bf.grade.gerar_lut().get_image().get_pixel(128, 0)
	_check("temperatura positiva esquenta: vermelho sobe e azul desce", quente.r > 128.0 / 255.0 and quente.b < 128.0 / 255.0, str(quente))
	bf.grade.temperatura = 0.0
	var canal := bf.grade.classificar(Color(1.0, 0.0, 0.0))
	_check("a curva é separável: vermelho puro não vaza para verde nem azul", is_equal_approx(canal.g, 0.0) and is_equal_approx(canal.b, 0.0))

	bf.ligar("grade_cinema", true)
	bf.grade.saturacao = 0.0
	bf.atualizar()
	_check("saturação 0 vai para o Environment (adjustment_saturation = 0)", is_equal_approx(ambiente.adjustment_saturation, 0.0), str(ambiente.adjustment_saturation))
	_check("grade ligada liga a correção de cor e os ajustes no ambiente da cena",
		ambiente.adjustment_enabled and ambiente.adjustment_color_correction is ImageTexture)
	bf.grade.saturacao = 0.96
	bf.definir_intensidade("grade_cinema", 0.0)
	_check("intensidade 0 deixa a saturação do ambiente neutra (1.0)", is_equal_approx(ambiente.adjustment_saturation, 1.0))
	bf.definir_intensidade("grade_cinema", 1.0)
	bf.ligar("grade_cinema", false)
	_check("grade desligada devolve o ambiente como estava", not ambiente.adjustment_enabled and ambiente.adjustment_color_correction == null)

	# 10. poeira e feixes
	var poeira_no := bf.criar_poeira(mapa, Vector3(0.0, 1.5, 0.0), Vector3(4.0, 2.0, 4.0))
	_check("poeira cria um GPUParticles3D com a quantidade da qualidade",
		poeira_no is GPUParticles3D and poeira_no.amount == PerfisQualidade.PERFIS[PerfisQualidade.ALTA]["particulas"], str(poeira_no.amount if poeira_no else -1))
	bf.ligar("poeira", false)
	_check("poeira desligada para de emitir e some", not poeira_no.emitting and not poeira_no.visible)
	bf.ligar("poeira", true)

	var origem := Vector3(0.0, 3.0, 0.0)
	var direcao := Vector3(0.3, -1.0, 0.1).normalized()
	var feixe := bf.criar_feixe(mapa, origem, direcao, 3.0, 0.6)
	_check("feixe é um cilindro com o material aditivo do shader",
		feixe.mesh is CylinderMesh and (feixe.mesh.material as ShaderMaterial).shader != null)
	_check("feixe fica entre a fonte e o chão, no meio do comprimento",
		feixe.position.is_equal_approx(origem + direcao * 1.5), str(feixe.position))
	_check("o topo do feixe (a fonte) aponta para a origem", feixe.transform.basis.y.dot(-direcao) > 0.999)
	bf.ligar("feixes", false)
	var brilho: float = (feixe.mesh.material as ShaderMaterial).get_shader_parameter("intensidade")
	_check("feixes desligados zeram a intensidade", is_equal_approx(brilho, 0.0), str(brilho))

	# 11. desligar tudo e sair limpo
	bf.definir_ativo(false)
	_check("interruptor geral desligado: nenhum efeito em uso", not bf.poeira.em_uso() and not bf.piso.em_uso())
	bf.definir_ativo(true)
	bf.restaurar_na_cena()

	_check("nível automático é alta fora do Android", PerfisQualidade.nivel_automatico() == PerfisQualidade.ALTA)
	quit(1 if _falhas > 0 else 0)


## Uma caixa com um material (opaco por padrão), filha de `pai`.
func _caixa(pai: Node3D, nome: String, cor: Color) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.name = nome
	var malha := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	malha.material = material
	no.mesh = malha
	pai.add_child(no)
	return no

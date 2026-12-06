class_name Galpao
extends Node3D
## Galpão do canto sudeste do campo. A geometria vem de galpao.glb (tools/montar_galpao.py, no Blender): paredes e teto com
## aberturas (porta de enrolar, parede oeste destruída, janelas, claraboias), divisória de drywall com buraco e rasgo,
## pilares, containers, barricadas e entulho. Por cima entram objetos reais (CC0, Poly Haven: caixas, tambores, baú, estante),
## decalques (grafite, marca de bala, rachadura) e a luz: a máscara do sol no piso (calculada no Blender com as mesmas caixas
## de colisão), um feixe em cada abertura e poeira no feixe. É um obstáculo: tem colisão e entra no mapa de navegação dos bots.

## Pegada (x, z em metros): a mesma do Blender. O terreno aqui é plano (ver Mapa) e a vegetação não entra.
const PEGADA := Rect2(12.5, 5.5, 15.0, 11.0)
## Rotação do sol (igual à do principal). A luz anda em -Z do nó, então o sol fica no +Z do nó.
const ROTACAO_SOL := Vector3(-42.0, 28.0, 0.0)
const ARQUIVO_GLB := "res://assets/modelos/galpao/galpao.glb"
const ARQUIVO_JSON := "res://assets/modelos/galpao/galpao.json"
const ARQUIVO_FEIXE := "res://shaders/feixe_sol.gdshader"
## Grupos que passam luz (vidro e claraboia): não têm colisão e não projetam sombra.
const GRUPOS_VAZADOS := ["vidro", "claraboia"]
## Material de cada grupo sólido: pasta do Poly Haven (texturas CC0) e escala do triplanar (1 / metros por repetição).
const TEXTURAS := {
	"piso": ["hangar_concrete_floor", 0.5],
	"parede_externa": ["corrugated_iron", 0.8],
	"parede_destruida": ["broken_wall", 0.6],
	"teto": ["corrugated_iron", 0.6],
	"divisoria": ["grey_plaster_02", 0.5],
	"pilar": ["rusty_metal_02", 0.7],
	"porta": ["rusty_metal_02", 0.7],
	"container": ["container_side", 0.5],
	"madeira": ["weathered_planks", 0.8],
	"entulho": ["concrete_debris", 0.6],
}

static var _materiais := {}
static var _brilho: Texture2D = null
var _json: Dictionary = {}


## Monta o galpão: geometria, objetos, decalques e luz. O Mapa chama isto depois de pôr o galpão na região de navegação.
func construir() -> void:
	_json = _ler_json()
	_montar_geometria()
	_montar_objetos()
	_montar_decalques()
	_montar_luz()


## A direção de onde o sol chega (do galpão para o sol). Mesma conta da luz do principal, então as sombras batem.
static func direcao_do_sol() -> Vector3:
	var base := Basis.from_euler(Vector3(deg_to_rad(ROTACAO_SOL.x), deg_to_rad(ROTACAO_SOL.y), deg_to_rad(ROTACAO_SOL.z)))
	return base.z.normalized()


static func _ler_json() -> Dictionary:
	var dados = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO_JSON))
	return dados if dados is Dictionary else {}


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _malhas(no: Node) -> Array[MeshInstance3D]:
	var achadas: Array[MeshInstance3D] = []
	if no is MeshInstance3D:
		achadas.append(no as MeshInstance3D)
	for filho in no.get_children():
		achadas.append_array(_malhas(filho))
	return achadas


## Qual grupo do GLB é o nó (o nome do objeto no Blender vira o nome do nó no Godot).
static func _grupo_de(nome: String) -> String:
	for g in TEXTURAS.keys() + GRUPOS_VAZADOS:
		if nome.begins_with(g):
			return g
	return ""


func _montar_geometria() -> void:
	var raiz: Node3D = (load(ARQUIVO_GLB) as PackedScene).instantiate()
	add_child(raiz)
	for mi in _malhas(raiz):
		var grupo := _grupo_de(mi.name)
		if grupo == "":
			continue
		if grupo in GRUPOS_VAZADOS:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = _material_vazado(grupo)
		else:
			mi.material_override = _material(grupo)
			mi.create_trimesh_collision()


## Material PBR de um grupo: difusa, normal e o pacote ARM do Poly Haven (rugosidade no verde, metal no azul), triplanar.
static func _material(grupo: String) -> StandardMaterial3D:
	if _materiais.has(grupo):
		return _materiais[grupo]
	var pasta: String = TEXTURAS[grupo][0]
	var escala: float = TEXTURAS[grupo][1]
	var base := "res://assets/texturas/%s/%s_" % [pasta, pasta]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(base + "diff_1k.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(base + "nor_gl_1k.jpg")
	mat.roughness_texture = load(base + "arm_1k.jpg")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.metallic = 1.0
	mat.metallic_texture = load(base + "arm_1k.jpg")
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * escala
	_materiais[grupo] = mat
	return mat


## Vidro (quase transparente, com brilho de espelho) e claraboia (plástico translúcido que brilha com o sol).
static func _material_vazado(grupo: String) -> StandardMaterial3D:
	if _materiais.has(grupo):
		return _materiais[grupo]
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if grupo == "vidro":
		mat.albedo_color = Color(0.72, 0.86, 0.9, 0.14)
		mat.roughness = 0.05
		mat.metallic_specular = 0.7
	else:
		mat.albedo_color = Color(0.92, 0.95, 0.9, 0.3)
		mat.roughness = 0.35
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.96, 0.85)
		mat.emission_energy_multiplier = 0.25
	_materiais[grupo] = mat
	return mat


## Objetos reais (Poly Haven, CC0): cada um com um corpo de colisão do tamanho medido, no lugar e com o giro do JSON.
func _montar_objetos() -> void:
	var no := Node3D.new()
	no.name = "Objetos"
	add_child(no)
	for p in _json.get("props", []):
		var corpo := StaticBody3D.new()
		corpo.position = _v3(p["pos"])
		corpo.rotation.y = deg_to_rad(float(p["giro"]))
		var caixa: Dictionary = p["caixa"]
		var colisor := CollisionShape3D.new()
		var forma := BoxShape3D.new()
		forma.size = _v3(caixa["tamanho"])
		colisor.shape = forma
		colisor.position = _v3(caixa["centro"])
		corpo.add_child(colisor)
		var modelo: Node3D = (load(p["arquivo"]) as PackedScene).instantiate()
		modelo.scale = Vector3.ONE * float(p["escala"])
		modelo.position = _v3(p.get("deslocamento", [0.0, 0.0, 0.0]))
		corpo.add_child(modelo)
		no.add_child(corpo)


## Decalques: um quadrado com a textura (alfa), na superfície e um pouco para fora dela. Vistos dos dois lados.
func _montar_decalques() -> void:
	var no := Node3D.new()
	no.name = "Decalques"
	add_child(no)
	for d in _json.get("decalques", []):
		var t: Array = d["tamanho"]
		var quad := QuadMesh.new()
		quad.size = Vector2(float(t[0]), float(t[1]))
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(d["textura"])
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.9
		quad.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var n := _v3(d["normal"]).normalized()
		var c := _v3(d["centro"])
		# o quadrado olha para a normal: o +Z dele aponta para fora da parede
		mi.transform = Transform3D(Basis.looking_at(-n, Vector3.UP), c + n * 0.012)
		no.add_child(mi)


## Luz: a máscara do sol no piso (aditiva, só soma), um feixe com poeira em cada abertura por onde o sol entra.
func _montar_luz() -> void:
	var no := Node3D.new()
	no.name = "Luz"
	add_child(no)
	var l: Dictionary = _json.get("luz", {})
	if l.is_empty():
		return
	var x0 := float(l["x0"])
	var x1 := float(l["x1"])
	var z0 := float(l["z0"])
	var z1 := float(l["z1"])
	var y := float(l["y"])
	var pontos := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var uvs := [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[k])
		st.add_vertex(pontos[k])
	var mat_luz := StandardMaterial3D.new()
	mat_luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_luz.albedo_texture = load(l["arquivo"])
	mat_luz.albedo_color = Color(0.26, 0.23, 0.18)
	mat_luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_luz.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_luz.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi_luz := MeshInstance3D.new()
	mi_luz.mesh = st.commit()
	mi_luz.material_override = mat_luz
	mi_luz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(mi_luz)

	var mat_feixe := ShaderMaterial.new()
	mat_feixe.shader = load(ARQUIVO_FEIXE)
	for f in _json.get("feixes", []):
		var topo: Array = f["topo"]
		var chao: Array = f["chao"]
		var st_feixe := SurfaceTool.new()
		st_feixe.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for k in 4:
			var a := _v3(topo[k])
			var b := _v3(topo[(k + 1) % 4])
			var c := _v3(chao[(k + 1) % 4])
			var d := _v3(chao[k])
			var u0 := float(k) / 4.0
			var u1 := float(k + 1) / 4.0
			# cada face vai do vão (v = 0) ao piso (v = 1)
			for vt in [[a, Vector2(u0, 0.0)], [b, Vector2(u1, 0.0)], [c, Vector2(u1, 1.0)],
					[a, Vector2(u0, 0.0)], [c, Vector2(u1, 1.0)], [d, Vector2(u0, 1.0)]]:
				st_feixe.set_uv(vt[1])
				st_feixe.add_vertex(vt[0])
			for ponto in [a, b, c, d]:
				lo = lo.min(ponto)
				hi = hi.max(ponto)
		st_feixe.generate_normals()
		var mi_feixe := MeshInstance3D.new()
		mi_feixe.mesh = st_feixe.commit()
		mi_feixe.material_override = mat_feixe
		mi_feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(mi_feixe)
		_poeira(no, lo, hi)


## Poeira que flutua dentro do volume do feixe (as partículas nascem na caixa do feixe e vão devagar).
func _poeira(no: Node3D, lo: Vector3, hi: Vector3) -> void:
	var meia := (hi - lo) * 0.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = meia
	pm.gravity = Vector3.ZERO
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.05
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color = Color(1.0, 0.96, 0.88, 0.5)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _textura_brilho()
	quad.material = mat
	var poeira := GPUParticles3D.new()
	poeira.amount = 48
	poeira.lifetime = 9.0
	poeira.process_material = pm
	poeira.draw_pass_1 = quad
	poeira.visibility_aabb = AABB(-meia - Vector3.ONE, meia * 2.0 + Vector3.ONE * 2.0)
	poeira.position = (lo + hi) * 0.5
	no.add_child(poeira)


## Um brilho redondo (branco que some na borda), gerado na hora: a partícula da poeira.
static func _textura_brilho() -> Texture2D:
	if _brilho == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_brilho = t
	return _brilho

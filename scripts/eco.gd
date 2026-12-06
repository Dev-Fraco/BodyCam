class_name Eco
extends RefCounted
## Geometria do eco: o que o som encontra ao redor do tiro, medido com raios no mundo do jogo. Nenhum arquivo de áudio.
##   - analisar_ambiente(): o lugar do tiro (aberto, floresta, casa, galpao ou corredor), pelas paredes e pelo teto;
##   - reflexoes(): os ecos especulares de primeira ordem. Para cada superfície que o tiro vê, a imagem da origem nessa
##     superfície dá o ponto P onde o som bate e volta ao ouvinte, com o ângulo de reflexão certo. Só vale se os dois
##     trechos (origem → P e P → ouvinte) estão livres;
##   - espalhamento(): na floresta, o som espalhado pelos arbustos de verdade (as posições vêm do Vegetacao).
## O Acustica agenda cada eco com o atraso (caminho extra / velocidade do som), a direção de P e o volume.

const VELOCIDADE_SOM := 343.0    # m/s, ao nível do mar
const MASCARA := Balistica.CAMADA_MUNDO | Balistica.CAMADA_PORTA
const RAIO_AMBIENTE := 40.0      # m: até onde os raios medem as paredes
const TETO_MAX := 25.0           # m: teto mais alto que isto não conta (céu aberto)
const NORMAL_CHAO := 0.6         # superfície com normal mais para cima que isto é chão: o eco dele chega junto do direto
const CAMINHO_MINIMO := 1.0      # m de caminho extra: menos que isto funde com o som direto (não se ouve como eco)
const ABSORCAO_PADRAO := 0.1     # superfície sem metadado "absorcao" (fração da energia que ela absorve)
const ABSORCAO_FOLHAGEM := 0.6   # arbusto: absorve bem e espalha
const ARVORES_PERTO := 8.0       # m: raio em que se contam os arbustos ao redor do tiro
const ARVORES_FLORESTA := 12     # arbustos nesse raio para o lugar contar como floresta
const PAREDE_CASA := 7.0         # m: com teto, a média das paredes até isto é casa; acima disso, galpão
const CORREDOR_LONGO := 12.0     # m: caminho livre no eixo do corredor
const CORREDOR_LARGO := 4.5      # m: paredes dos dois lados do corredor
const DUPLICADO_M := 0.05        # m: dois ecos no mesmo ponto são um só

static var _cache_direcoes := {}


## Mede o lugar do tiro. O perfil é "aberto", "floresta", "casa", "galpao" ou "corredor". Devolve o perfil e os números que
## o decidiram: teto (m, -1 sem teto), média das paredes em 8 direções, se é corredor e quantos arbustos há por perto.
static func analisar_ambiente(espaco: PhysicsDirectSpaceState3D, origem: Vector3, arvores: PackedVector3Array) -> Dictionary:
	var dist: Array[float] = []
	for k in 8:
		var a := TAU * float(k) / 8.0
		var acerto: Dictionary = _acerto(espaco, origem, origem + Vector3(cos(a), 0.0, sin(a)) * RAIO_AMBIENTE)
		var d := RAIO_AMBIENTE
		if not acerto.is_empty():
			d = origem.distance_to(acerto["position"])
		dist.append(d)
	var teto := -1.0
	var acima: Dictionary = _acerto(espaco, origem, origem + Vector3.UP * TETO_MAX)
	if not acima.is_empty():
		teto = origem.distance_to(acima["position"])
	var media := 0.0
	for d in dist:
		media += d
	media /= float(dist.size())
	var corredor := _e_corredor(dist)
	var perto := 0
	for p in arvores:
		if Vector2(p.x - origem.x, p.z - origem.z).length() <= ARVORES_PERTO:
			perto += 1
	var perfil := "aberto"
	if corredor:
		perfil = "corredor"
	elif teto > 0.0 and media <= PAREDE_CASA:
		perfil = "casa"
	elif teto > 0.0:
		perfil = "galpao"
	elif perto >= ARVORES_FLORESTA:
		perfil = "floresta"
	return {"perfil": perfil, "teto_m": teto, "media_m": media, "corredor": corredor, "arvores": perto}


## Ecos de primeira ordem. Para cada raio do tiro que bate numa superfície (que não é chão), o som refletido por ela chega
## ao ouvinte pelo ponto P, que sai da imagem da origem no plano da superfície. Só conta o eco cujos dois trechos (origem
## → P e P → ouvinte) estão livres. "frente" é a direção do tiro: o eco de uma superfície à frente da arma sai mais forte.
## Devolve os candidatos, do menor caminho extra para o maior, sem repetir o mesmo ponto.
static func reflexoes(espaco: PhysicsDirectSpaceState3D, origem: Vector3, ouvinte: Vector3, frente: Vector3,
		direcoes: PackedVector3Array, alcance: float) -> Array:
	var achados: Array = []
	var direta := origem.distance_to(ouvinte)
	for d in direcoes:
		var acerto: Dictionary = _acerto(espaco, origem, origem + d * alcance)
		if acerto.is_empty():
			continue
		var n: Vector3 = acerto["normal"]
		if n.y > NORMAL_CHAO:
			continue
		var h: Vector3 = acerto["position"]
		var s_o := (origem - h).dot(n)
		var s_l := (ouvinte - h).dot(n)
		if s_o * s_l <= 0.0:
			continue  # origem e ouvinte precisam estar do mesmo lado da superfície
		var imagem := origem - 2.0 * s_o * n
		var p := imagem.lerp(ouvinte, s_o / (s_o + s_l))
		# origem → P: o primeiro obstáculo tem que ser a própria superfície, no ponto P
		var ida: Dictionary = _acerto(espaco, origem, p + (p - origem).normalized() * 0.1)
		if ida.is_empty() or (ida["position"] as Vector3).distance_to(p) > 0.15:
			continue
		# P → ouvinte: livre, saindo da superfície pelo lado do ouvinte
		var de := p + n * (0.02 if s_l > 0.0 else -0.02)
		if not _acerto(espaco, de, ouvinte).is_empty():
			continue
		var caminho := (ouvinte - imagem).length()  # = |O-P| + |P-L|
		var extra := caminho - direta
		if extra < CAMINHO_MINIMO or _ja_tem(achados, p):
			continue
		var cosseno := 1.0
		if frente.length() > 0.001:
			cosseno = frente.normalized().dot((p - origem).normalized())
		achados.append({"ponto": p, "caminho": caminho, "extra": extra, "da_origem": origem.distance_to(p),
			"absorcao": _absorcao(ida), "cos": cosseno})
	achados.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["extra"]) < float(b["extra"]))
	return achados


## Floresta: o som espalhado pelos arbustos. Sorteia até "quantidade" arbustos dentro de "alcance" e usa cada um como um
## ponto de reflexão, com o caminho de verdade (origem → arbusto → ouvinte). Não se checa folha no caminho: a folhagem
## abafa, por isso o absorvente é alto (ver ABSORCAO_FOLHAGEM).
static func espalhamento(origem: Vector3, ouvinte: Vector3, arvores: PackedVector3Array, quantidade: int, alcance: float,
		rng: RandomNumberGenerator) -> Array:
	var perto: Array = []
	for p in arvores:
		var d := Vector2(p.x - origem.x, p.z - origem.z).length()
		if d > 0.5 and d <= alcance:
			perto.append(p)
	# embaralha (Fisher-Yates com o rng do Acustica: o teste consegue repetir o sorteio)
	for i in range(perto.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = perto[i]
		perto[i] = perto[j]
		perto[j] = tmp
	var direta := origem.distance_to(ouvinte)
	var achados: Array = []
	for i in mini(quantidade, perto.size()):
		var p: Vector3 = perto[i]
		var caminho := origem.distance_to(p) + p.distance_to(ouvinte)
		var extra := caminho - direta
		if extra < CAMINHO_MINIMO:
			continue
		achados.append({"ponto": p, "caminho": caminho, "extra": extra, "da_origem": origem.distance_to(p),
			"absorcao": ABSORCAO_FOLHAGEM, "cos": 1.0})
	return achados


## n direções espalhadas por uma esfera (Fibonacci). São as mesmas em todo tiro: o eco é determinístico.
static func direcoes_esfera(n: int) -> PackedVector3Array:
	if _cache_direcoes.has(n):
		return _cache_direcoes[n]
	var saida := PackedVector3Array()
	var ouro := PI * (3.0 - sqrt(5.0))
	for i in n:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / float(n)
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var a := ouro * float(i)
		saida.append(Vector3(cos(a) * r, y, sin(a) * r))
	_cache_direcoes[n] = saida
	return saida


## Corredor: num par de direções opostas o caminho livre é longo, e as duas paredes laterais (perpendiculares) estão perto.
static func _e_corredor(dist: Array[float]) -> bool:
	for a in 4:
		var no_eixo := dist[a] + dist[a + 4]
		var lado_1 := dist[(a + 2) % 8]
		var lado_2 := dist[(a + 6) % 8]
		if no_eixo >= CORREDOR_LONGO and lado_1 <= CORREDOR_LARGO and lado_2 <= CORREDOR_LARGO:
			return true
	return false


static func _acerto(espaco: PhysicsDirectSpaceState3D, de: Vector3, ate: Vector3) -> Dictionary:
	return espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, MASCARA))


## Absorção da superfície atingida: o metadado "absorcao" do colisor (ver Mapa), ou ABSORCAO_PADRAO.
static func _absorcao(acerto: Dictionary) -> float:
	var alvo: Object = acerto["collider"]
	if alvo != null and alvo.has_meta("absorcao"):
		return float(alvo.get_meta("absorcao"))
	return ABSORCAO_PADRAO


static func _ja_tem(achados: Array, p: Vector3) -> bool:
	for a in achados:
		if (a["ponto"] as Vector3).distance_to(p) < DUPLICADO_M:
			return true
	return false

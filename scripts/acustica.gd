class_name Acustica
extends Node3D
## Som dos disparos da câmera corporal. Cada tiro vira camadas (estalo, explosão, grave e cauda), tocadas em vozes
## reutilizadas com:
##   - posição 3D e panorâmica, e direção (o tiro cai quando o ouvinte está atrás da arma);
##   - volume e filtros por distância (curvas contínuas, sem saltos), com graves reduzidos a meia distância;
##   - oclusão: cada parede entre a arma e a câmera abafa e baixa o tiro;
##   - eco: a reverberação do lugar em que o tiro acontece (perfis com AudioEffectReverb, escolhidos pela geometria; ver
##     Eco). A cauda é o próprio eco: nenhuma cópia do tiro é tocada de novo, nem por parede, teto ou arbusto;
##   - saturação do microfone quando o tiro é muito próximo, que volta ao normal em segundos.
##
## Um tiro chega como evento (dicionário com id, origem, direção, arma e proprio). O id único impede tocar o mesmo tiro
## duas vezes. Num multiplayer, o evento chegaria pela rede e o som seria tocado aqui, no cliente que o recebeu, a partir
## das gravações locais: nenhum arquivo de áudio é transmitido.

## Parâmetros ajustáveis em tempo de execução (ajustar()). As curvas foram conferidas medindo a saída do mix, não só no
## código (tests/teste_acustica.gd e tests/teste_eco.gd).
const AJUSTES_PADRAO := {
	"ganho_tiros_db": 6.0,       # ganho geral dos disparos (tiros, camadas e cápsula)
	"referencia_m": 1.0,         # distância onde o volume é 0 dB (antes disso, o som não sobe mais)
	"piso_audivel_db": -60.0,    # abaixo disto o tiro nem é tocado
	"graves_longe": 1.0,         # quanto os graves somem entre 20 e 50 m (0 desliga a redução)
	"saturacao_max": 0.10,       # drive máximo da distorção do microfone (0,45 deixava o tiro próprio achatado)
	"saturacao_alcance_m": 5.0,  # a partir de qual distância um tiro começa a saturar o microfone
	"saturacao_soltura_s": 0.45, # tempo para o microfone voltar ao normal depois do tiro
	"compressao_db": 0.0,        # quanto o limiar do compressor desce com a saturação
	"reverb_escala": 1.0,        # multiplica a parte molhada de todos os perfis (a cauda do eco)
	"cauda_db": 0.0,             # volume da camada "cauda" (o rabo do tiro), somado ao ganho geral
	"oclusao_parede_db": -7.0,   # volume a menos por parede entre a arma e a câmera (conta até duas)
	"panoramica": 1.5,           # força da panorâmica (1 é o padrão do Godot)
	"direcao_db": -10.0,         # quanto cai o tiro atrás da arma (de 120° para trás; suave a partir de 60°)
}

## Predefinições do som dos disparos: o que cada uma muda em AJUSTES_PADRAO. "atual" é o som de antes destas mudanças (nada
## muda); "seco" é o padrão: tiros 4 dB mais altos, com a parte molhada do eco em 35% e a cauda 4 dB mais baixa. Para voltar
## ao som de antes, troque PREDEFINIDO_ATIVO por "atual".
const PREDEFINIDOS := {
	"atual": {},
	"seco": {"ganho_tiros_db": 10.0, "reverb_escala": 0.35, "cauda_db": -4.0},
}
const PREDEFINIDO_ATIVO := "seco"


## Os ajustes de uma predefinição: AJUSTES_PADRAO com as mudanças dela por cima (uma cópia, que a instância pode mudar).
static func ajustes_de(nome: String) -> Dictionary:
	var resultado: Dictionary = AJUSTES_PADRAO.duplicate()
	var mudancas: Dictionary = PREDEFINIDOS.get(nome, {})
	resultado.merge(mudancas, true)
	return resultado


## Qualidade: quantas vozes podem tocar ao mesmo tempo e até onde a cauda do tiro é tocada. Android começa em "baixa".
const QUALIDADES := {
	"alta": {"vozes": 24, "eq_microfone": true, "cauda_longe_m": 120.0},
	"media": {"vozes": 16, "eq_microfone": true, "cauda_longe_m": 80.0},
	"baixa": {"vozes": 10, "eq_microfone": false, "cauda_longe_m": 50.0},
}

## Perfis de acústica: cada um é um barramento com reverberação nativa (AudioEffectReverb), a cauda do lugar. "sala" é o
## tamanho, "amortecimento" o quanto o som morre nas superfícies, "wet" a parte molhada e "predelay_ms" o atraso até a
## cauda. O lugar sai da geometria (Eco.analisar_ambiente): nenhum perfil é pintado no mapa.
const PERFIS := {
	"aberto": {"sala": 0.05, "amortecimento": 0.9, "wet": 0.02, "predelay_ms": 0.0},
	"floresta": {"sala": 0.2, "amortecimento": 0.8, "wet": 0.08, "predelay_ms": 6.0},
	"casa": {"sala": 0.3, "amortecimento": 0.55, "wet": 0.22, "predelay_ms": 3.0},
	"corredor": {"sala": 0.55, "amortecimento": 0.25, "wet": 0.3, "predelay_ms": 4.0},
	"galpao": {"sala": 0.85, "amortecimento": 0.35, "wet": 0.42, "predelay_ms": 18.0},
}

## Peso de cada camada na prioridade de voz: a explosão e o grave seguram a voz; o estalo e a cauda cedem primeiro.
const PESO_CAMADA := {"explosao": 1.0, "crack": 0.6, "corpo": 0.9, "cauda": 0.45}
## Quanto o corte do passa-baixa cai com 0, 1 ou 2 paredes entre a arma e a câmera.
const FATORES_OCLUSAO_CORTE := [1.0, 0.35, 0.18]
const VOZES_MAX := 24
const TEMPO_SUAVE := 0.04        # s: constante de tempo das mudanças de volume e de filtro (sem saltos)
const TEMPO_PERFIL_OCIOSO := 3.0 # s: depois disto sem tiro no ambiente, o reverb dele é desligado (economiza CPU)
const MAX_IDS := 64
const NOME_MICROFONE := "Acus_Microfone"
const PREFIXO_PERFIL := "Acus_Perfil_"
const PREFIXO_VOZ := "Acus_Voz_"

## Contador de tiros deste processo: o id de cada evento é (atirador, sequência).
static var _sequencia := 0

var ajustes: Dictionary = ajustes_de(PREDEFINIDO_ATIVO)
var qualidade := "alta"
var debug_ligado := false

var _ouvinte: Node3D
var _arvores := PackedVector3Array()  # posições dos arbustos (no mundo): o lugar "floresta" sai delas
var _vozes: Array = []
var _mic_eq: AudioEffectEQ6
var _mic_comp: AudioEffectCompressor
var _mic_dist: AudioEffectDistortion
var _saturacao := 0.0
var _ids: Array[int] = []
var _ultima_variante := {}
var _perfil_ate := {}
var _tempo := 0.0
var _capsulas: Array = []  # cápsulas que ainda vão cair: tempo que falta, origem, direção e perfil
var _capsulas_tocadas := 0
var _ultimo := {}
var _rng := RandomNumberGenerator.new()
var _rotulo: Label


## Suavização de uma curva: 0 abaixo de a, 1 acima de b, em S (sem quina).
static func suavizado(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Volume (dB) de um tiro a d metros. Até 20 m segue 1/d (cada vez que a distância dobra, cai 6 dB). De 20 a 100 m
## cai mais 12 dB, suavemente, e depois segue caindo devagar. É contínua e sempre decrescente.
static func curva_volume_db(d: float, referencia: float = 1.0) -> float:
	var dd := maxf(d, referencia)
	var base := -20.0 * log(dd / referencia) / log(10.0)
	var extra := -6.0 * suavizado(20.0, 50.0, dd) - 6.0 * suavizado(50.0, 100.0, dd) - 0.12 * maxf(0.0, dd - 100.0)
	return base + extra


## Corte do passa-baixa (Hz): aberto até 20 m; depois cai em escala logarítmica, abafando o tiro, até 1,2 kHz em 100 m.
static func curva_corte_lp(d: float) -> float:
	if d <= 20.0:
		return 18000.0
	if d <= 100.0:
		return exp(lerpf(log(18000.0), log(1200.0), (d - 20.0) / 80.0))
	return exp(lerpf(log(1200.0), log(800.0), minf(1.0, (d - 100.0) / 100.0)))


## Corte do passa-alta (Hz): os graves somem aos poucos entre 20 e 50 m (graves_longe = 1 chega a 150 Hz).
static func curva_corte_hp(d: float, graves_longe: float) -> float:
	return 20.0 + 130.0 * graves_longe * suavizado(20.0, 50.0, d)


## Quanto um tiro muito perto satura o microfone: 1 à queima-roupa, 0 a partir de saturacao_alcance_m.
static func proximidade(d: float, alcance: float) -> float:
	var t := clampf(1.0 - d / maxf(alcance, 0.01), 0.0, 1.0)
	return t * t


## Próximo id de tiro. O atirador entra no id para que dois atiradores nunca gerem o mesmo número.
static func novo_evento(atirador_id: int, origem: Vector3, direcao: Vector3, arma: StringName, proprio: bool) -> Dictionary:
	_sequencia += 1
	return {
		"id": atirador_id * 1000000 + _sequencia,
		"origem": origem,
		"direcao": direcao.normalized(),
		"arma": arma,
		"proprio": proprio,
	}


func _ready() -> void:
	_rng.randomize()
	qualidade = "baixa" if OS.get_name() == "Android" else "alta"
	_montar_barramentos()
	_montar_vozes()
	_montar_debug()


func _process(delta: float) -> void:
	_tempo += delta
	_saturacao *= exp(-delta / maxf(0.01, float(ajustes["saturacao_soltura_s"])))
	_atualizar_microfone()
	_processar_capsulas(delta)
	var k := 1.0 - exp(-delta / TEMPO_SUAVE)
	for v in _vozes:
		var p: AudioStreamPlayer3D = v["p"]
		if not p.playing:
			continue
		# a distância muda enquanto o tiro toca (o jogador anda): volume e filtros acompanham, sem saltos
		var d := _distancia_da_voz(v)
		var vol_alvo := curva_volume_db(d, float(ajustes["referencia_m"])) + float(v["ganho_db"]) + _ganho_direcao(v)
		var lp_alvo: float = curva_corte_lp(d) * float(v["fator_oclusao"])
		var hp_alvo := curva_corte_hp(d, float(ajustes["graves_longe"]))
		v["vol"] = lerpf(float(v["vol"]), vol_alvo, k)
		v["lp"] = lerpf(float(v["lp"]), lp_alvo, k)
		v["hp"] = lerpf(float(v["hp"]), hp_alvo, k)
		p.volume_db = float(v["vol"])
		AudioServer.get_bus_effect(int(v["idx_bus"]), 1).cutoff_hz = float(v["lp"])
		AudioServer.get_bus_effect(int(v["idx_bus"]), 0).cutoff_hz = float(v["hp"])
	for perfil in _perfil_ate.keys():
		if _tempo > float(_perfil_ate[perfil]):
			var i := AudioServer.get_bus_index(PREFIXO_PERFIL + perfil)
			if AudioServer.is_bus_effect_enabled(i, 0):
				AudioServer.set_bus_effect_enabled(i, 0, false)
			_perfil_ate.erase(perfil)
	if debug_ligado:
		_rotulo.text = relatorio()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_F3:
		debug_ligado = not debug_ligado
		_rotulo.visible = debug_ligado


## Quem ouve: a câmera do jogador. Dele vêm a distância, a panorâmica e a oclusão.
func definir_ouvinte(no: Node3D) -> void:
	_ouvinte = no


## Muda um parâmetro de ajustes (ver AJUSTES_PADRAO). Os de reverb e de panorâmica valem na hora.
func ajustar(chave: String, valor: Variant) -> void:
	ajustes[chave] = valor
	if chave == "reverb_escala":
		_aplicar_wet()
	elif chave == "panoramica":
		for v in _vozes:
			(v["p"] as AudioStreamPlayer3D).panning_strength = float(valor)


## Qualidade "alta", "media" ou "baixa": muda o número de vozes e o que o microfone processa.
func definir_qualidade(nome: String) -> void:
	if QUALIDADES.has(nome):
		qualidade = nome


## Os arbustos do mapa (posições no mundo): dão o perfil "floresta". Sem eles, nenhum lugar é floresta.
func definir_vegetacao(pontos: PackedVector3Array) -> void:
	_arvores = pontos


## Toca um tiro. Devolve false se o tiro já tinha sido tocado, se está longe demais ou se não coube no som.
func tocar_disparo(ev: Dictionary) -> bool:
	var id: int = ev["id"]
	if _ids.has(id):
		return false
	_ids.append(id)
	if _ids.size() > MAX_IDS:
		_ids.remove_at(0)
	var proprio: bool = ev.get("proprio", false)
	var arma: StringName = ev["arma"]
	var origem: Vector3 = ev["origem"]
	var direcao: Vector3 = ev.get("direcao", Vector3.FORWARD)
	var tabela := Sons.camadas_do_tiro(arma)
	var potencia: float = tabela["potencia"]
	var d := _distancia(origem)
	if proprio:
		d = maxf(d, 0.5)
	if d > float(tabela["alcance"]):
		return false
	var volume_base := curva_volume_db(d, float(ajustes["referencia_m"])) + 20.0 * log(potencia) / log(10.0)
	volume_base += float(ajustes["ganho_tiros_db"])
	if volume_base < float(ajustes["piso_audivel_db"]):
		return false
	_saturar(potencia * proximidade(d, float(ajustes["saturacao_alcance_m"])))
	var ambiente: Dictionary = analisar_ambiente(origem)
	var perfil: String = ambiente["perfil"]
	var paredes := 0 if proprio else mini(contar_paredes(origem), 2)
	_ativar_perfil(perfil)
	var tocadas := 0
	var camadas_usadas := PackedStringArray()
	for camada in Sons.ORDEM_CAMADAS:
		if camada == "cauda" and d > float(QUALIDADES[qualidade]["cauda_longe_m"]):
			continue
		var c: Dictionary = tabela["camadas"][camada]
		var variante := _sortear(arma, camada, (c["arquivos"] as Array).size())
		var voz := _pegar_voz(potencia * float(PESO_CAMADA[camada]) / (1.0 + d))
		if voz < 0:
			continue
		var ganho := float(c["ganho_db"]) + 20.0 * log(potencia) / log(10.0)
		ganho += float(ajustes["ganho_tiros_db"]) + float(ajustes["oclusao_parede_db"]) * float(paredes)
		ganho += _rng.randf_range(-1.0, 1.0)  # ±1 dB de variação por camada: nenhum tiro sai idêntico
		if camada == "cauda":
			ganho += float(ajustes["cauda_db"])
		_tocar_em(voz, Sons.arquivo_camada(arma, camada, variante), arma, origem, direcao, perfil, ganho, paredes,
			potencia * float(PESO_CAMADA[camada]) / (1.0 + d))
		camadas_usadas.append(camada)
		tocadas += 1
	if tocadas > 0 and arma == Sons.CAPSULA["arma"]:
		_agendar_capsula(origem, direcao, perfil, paredes)
	_ultimo = {
		"id": id, "arma": String(arma), "distancia": d, "perfil": perfil, "paredes": paredes,
		"camadas": camadas_usadas, "volume_db": volume_base, "saturacao": _saturacao, "ambiente": ambiente,
	}
	return tocadas > 0


## A cápsula do cartucho cai no chão do lado direito da arma, Sons.CAPSULA["atraso"] segundos depois do tiro.
func _agendar_capsula(origem: Vector3, direcao: Vector3, perfil: String, paredes: int) -> void:
	var plano := Vector3(direcao.x, 0.0, direcao.z)
	var lado := plano.normalized().cross(Vector3.UP) if plano.length() > 0.001 else Vector3.RIGHT
	var chao := Vector3(origem.x, 0.02, origem.z) + lado * float(Sons.CAPSULA["lado_m"])
	_capsulas.append({"falta": float(Sons.CAPSULA["atraso"]), "origem": chao, "direcao": direcao,
		"perfil": perfil, "paredes": paredes})


## Conta o tempo das cápsulas que ainda vão cair e toca as que chegaram ao chão.
func _processar_capsulas(delta: float) -> void:
	var i := _capsulas.size() - 1
	while i >= 0:
		var c: Dictionary = _capsulas[i]
		c["falta"] = float(c["falta"]) - delta
		if float(c["falta"]) <= 0.0:
			_capsulas.remove_at(i)
			_tocar_capsula(c)
		i -= 1


## Toca uma cápsula no chão, com as mesmas regras de distância, oclusão e reverb dos tiros. A prioridade é baixa:
## um tiro seguinte pode tomar a voz dela.
func _tocar_capsula(c: Dictionary) -> void:
	var origem: Vector3 = c["origem"]
	var direcao: Vector3 = c["direcao"]
	var paredes: int = c["paredes"]
	var arma: StringName = Sons.CAPSULA["arma"]
	var d := _distancia(origem)
	var ganho := float(Sons.CAPSULA["ganho_db"]) + _rng.randf_range(-1.0, 1.0)
	ganho += float(ajustes["ganho_tiros_db"]) + float(ajustes["oclusao_parede_db"]) * float(paredes)
	if curva_volume_db(d, float(ajustes["referencia_m"])) + ganho < float(ajustes["piso_audivel_db"]):
		return
	var prio := 0.25 / (1.0 + d)
	var voz := _pegar_voz(prio)
	if voz < 0:
		return
	var variante := _sortear(arma, "capsula", (Sons.CAPSULA["arquivos"] as Array).size())
	_tocar_em(voz, Sons.arquivo_capsula(variante), arma, origem, direcao, String(c["perfil"]), ganho, paredes, prio)
	_capsulas_tocadas += 1


## Quantas cápsulas ainda não caíram (para o teste).
func capsulas_pendentes() -> int:
	return _capsulas.size()


## Quantas cápsulas já caíram e foram tocadas (para o teste).
func capsulas_tocadas() -> int:
	return _capsulas_tocadas


## Perfil de acústica do ponto: medido no mundo, pelos mesmos raios do lugar (ver analisar_ambiente).
func perfil_em(pos: Vector3) -> String:
	return String(analisar_ambiente(pos)["perfil"])


## Mede o lugar de um ponto: paredes, teto e arbustos, com raios no mundo do jogo. Devolve o perfil e os números que
## o decidiram (ver Eco.analisar_ambiente).
func analisar_ambiente(pos: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {"perfil": "aberto", "teto_m": -1.0, "media_m": Eco.RAIO_AMBIENTE, "corredor": false, "arvores": 0}
	return Eco.analisar_ambiente(get_world_3d().direct_space_state, pos, _arvores)


## Quantas paredes (ou obstáculos do mundo) há entre a câmera e a origem do tiro. Conta até três.
func contar_paredes(origem: Vector3) -> int:
	if _ouvinte == null or not is_inside_tree():
		return 0
	var espaco := get_world_3d().direct_space_state
	var de := _ouvinte.global_position
	var n := 0
	for k in 3:
		var consulta := PhysicsRayQueryParameters3D.create(de, origem, Balistica.CAMADA_MUNDO)
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if acerto.is_empty():
			break
		n += 1
		var ponto: Vector3 = acerto["position"]
		de = ponto + (origem - de).normalized() * 0.05
	return n


## Quantas vozes tocam agora.
func vozes_ativas() -> int:
	var n := 0
	for v in _vozes:
		if (v["p"] as AudioStreamPlayer3D).playing:
			n += 1
	return n


func saturacao() -> float:
	return _saturacao


## Resumo do que está acontecendo: usado pelo painel de debug (F3) e pelos testes.
func relatorio() -> String:
	var linhas := PackedStringArray()
	linhas.append("ACÚSTICA  qualidade %s  vozes %d/%d" % [qualidade, vozes_ativas(), int(QUALIDADES[qualidade]["vozes"])])
	linhas.append("microfone: saturação %.2f" % _saturacao)
	if not _ultimo.is_empty():
		linhas.append("último tiro: %s a %.1f m" % [_ultimo["arma"], _ultimo["distancia"]])
		linhas.append("  ambiente %s   paredes %d   volume %.1f dB" % [_ultimo["perfil"], _ultimo["paredes"], _ultimo["volume_db"]])
		linhas.append("  camadas: %s" % ", ".join(_ultimo["camadas"]))
		linhas.append("  teto %.1f m   paredes a %.1f m" % [_ultimo["ambiente"]["teto_m"], _ultimo["ambiente"]["media_m"]])
	for v in _vozes:
		if (v["p"] as AudioStreamPlayer3D).playing:
			linhas.append("  %-12s %5.1f m  %6.1f dB  corte %5.0f Hz  graves>%4.0f Hz  %s" % [
				v["arma"], _distancia_da_voz(v), float(v["vol"]), float(v["lp"]), float(v["hp"]), v["perfil"]])
	return "\n".join(linhas)


func _distancia(origem: Vector3) -> float:
	if _ouvinte == null:
		return 0.0
	return origem.distance_to(_ouvinte.global_position)


## Distância de uma voz até o ouvinte: acompanha o jogador enquanto o som toca.
func _distancia_da_voz(v: Dictionary) -> float:
	return _distancia(v["origem"])


## Quanto o tiro cai por o ouvinte estar atrás da arma: nada dentro de 60° da direção do tiro, direcao_db a partir de
## 120° para trás, com transição suave. É feito aqui, e não pelo cone de emissão do Godot, que não atenua com a
## atenuação desligada (medido: o cone não mudava nada).
func _ganho_direcao(v: Dictionary) -> float:
	if _ouvinte == null:
		return 0.0
	var para_ouvinte: Vector3 = _ouvinte.global_position - v["origem"]
	if para_ouvinte.length() < 0.01:
		return 0.0
	var cosseno := (v["dir"] as Vector3).dot(para_ouvinte.normalized())
	return float(ajustes["direcao_db"]) * suavizado(-0.5, 0.5, -cosseno)


## A parte molhada de cada perfil (o eco) é a do PERFIS vezes reverb_escala. Os barramentos são únicos no jogo: cada instância,
## ao montá-los ou ao mudar reverb_escala, põe este valor neles.
func _aplicar_wet() -> void:
	for nome in PERFIS:
		var i := AudioServer.get_bus_index(PREFIXO_PERFIL + nome)
		(AudioServer.get_bus_effect(i, 0) as AudioEffectReverb).wet = float(PERFIS[nome]["wet"]) * float(ajustes["reverb_escala"])


func _montar_barramentos() -> void:
	if AudioServer.get_bus_index(NOME_MICROFONE) == -1:
		var m := _novo_barramento(NOME_MICROFONE)
		AudioServer.add_bus_effect(m, AudioEffectEQ6.new())
		AudioServer.add_bus_effect(m, AudioEffectCompressor.new())
		AudioServer.add_bus_effect(m, AudioEffectDistortion.new())
		for nome in PERFIS:
			var b := _novo_barramento(PREFIXO_PERFIL + nome)
			var r := AudioEffectReverb.new()
			r.room_size = PERFIS[nome]["sala"]
			r.damping = PERFIS[nome]["amortecimento"]
			r.wet = PERFIS[nome]["wet"]
			r.dry = 1.0
			r.predelay_msec = PERFIS[nome]["predelay_ms"]
			AudioServer.add_bus_effect(b, r)
			AudioServer.set_bus_effect_enabled(b, 0, false)
			AudioServer.set_bus_send(b, NOME_MICROFONE)
		for i in VOZES_MAX:
			var v := _novo_barramento(PREFIXO_VOZ + str(i))
			AudioServer.add_bus_effect(v, AudioEffectHighPassFilter.new())
			AudioServer.add_bus_effect(v, AudioEffectLowPassFilter.new())
			AudioServer.set_bus_send(v, PREFIXO_PERFIL + "aberto")
	_aplicar_wet()
	_mic_eq = AudioServer.get_bus_effect(AudioServer.get_bus_index(NOME_MICROFONE), 0) as AudioEffectEQ6
	_mic_comp = AudioServer.get_bus_effect(AudioServer.get_bus_index(NOME_MICROFONE), 1) as AudioEffectCompressor
	_mic_dist = AudioServer.get_bus_effect(AudioServer.get_bus_index(NOME_MICROFONE), 2) as AudioEffectDistortion
	_mic_dist.mode = AudioEffectDistortion.MODE_ATAN


func _novo_barramento(nome: String) -> int:
	var i := AudioServer.get_bus_count()
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, nome)
	return i


func _montar_vozes() -> void:
	for i in VOZES_MAX:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.panning_strength = float(ajustes["panoramica"])
		p.bus = PREFIXO_VOZ + str(i)
		add_child(p)
		_vozes.append({
			"p": p, "idx_bus": AudioServer.get_bus_index(PREFIXO_VOZ + str(i)), "prio": 0.0, "perfil": "aberto",
			"origem": Vector3.ZERO, "ganho_db": 0.0, "fator_oclusao": 1.0, "vol": -80.0, "lp": 18000.0, "hp": 20.0,
			"arma": "", "dir": Vector3.FORWARD,
		})


func _montar_debug() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)
	_rotulo = Label.new()
	_rotulo.position = Vector2(12.0, 150.0)
	_rotulo.add_theme_font_size_override("font_size", 14)
	_rotulo.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	_rotulo.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_rotulo.visible = false
	camada.add_child(_rotulo)


func _atualizar_microfone() -> void:
	var s := _saturacao
	_mic_dist.drive = clampf(float(ajustes["saturacao_max"]) * s, 0.0, 0.6)
	_mic_dist.pre_gain = 6.0 * s
	_mic_comp.threshold = -6.0 - float(ajustes["compressao_db"]) * s
	_mic_comp.ratio = 1.0 + 4.0 * s  # razão 1 sem saturação: o compressor não mexe no som normal
	_mic_comp.gain = 2.0 * s
	var eq_ligado: bool = QUALIDADES[qualidade]["eq_microfone"]
	# graves: o microfone empurra o grave quando satura (o som fica mais pesado, e volta sozinho)
	_mic_eq.set_band_gain_db(0, 4.0 * s if eq_ligado else 0.0)
	_mic_eq.set_band_gain_db(1, 2.0 * s if eq_ligado else 0.0)


func _saturar(valor: float) -> void:
	_saturacao = maxf(_saturacao, clampf(valor, 0.0, 1.0))


func _ativar_perfil(perfil: String) -> void:
	var i := AudioServer.get_bus_index(PREFIXO_PERFIL + perfil)
	if not AudioServer.is_bus_effect_enabled(i, 0):
		AudioServer.set_bus_effect_enabled(i, 0, true)
	_perfil_ate[perfil] = _tempo + TEMPO_PERFIL_OCIOSO


## Escolhe uma gravação da camada sem repetir a última. O sorteio é uniforme entre as outras.
func _sortear(arma: StringName, camada: String, n: int) -> int:
	if n <= 1:
		return 0
	var chave := "%s/%s" % [arma, camada]
	var ultima: int = _ultima_variante.get(chave, -1)
	var e := _rng.randi_range(0, n - 2)
	if ultima != -1 and e >= ultima:
		e += 1
	_ultima_variante[chave] = e
	return e


## Pega uma voz livre. Se não há, rouba a de menor prioridade, mas só se o novo som for mais importante. Devolve -1 se
## o som não entra. Quem está perto e forte tem prioridade.
func _pegar_voz(prio: float) -> int:
	var limite := int(QUALIDADES[qualidade]["vozes"])
	var menor := -1
	for i in limite:
		var v: Dictionary = _vozes[i]
		if not (v["p"] as AudioStreamPlayer3D).playing:
			return i
		if menor == -1 or float(v["prio"]) < float(_vozes[menor]["prio"]):
			menor = i
	if menor != -1 and prio > float(_vozes[menor]["prio"]):
		(_vozes[menor]["p"] as AudioStreamPlayer3D).stop()
		return menor
	return -1


## Toca uma camada numa voz: posiciona no tiro, aponta o cone de emissão para onde a arma aponta e aplica o volume e os
## filtros do momento. A voz guarda o que precisa para acompanhar a distância enquanto o som toca.
func _tocar_em(i: int, stream: AudioStream, arma: StringName, origem: Vector3, direcao: Vector3, perfil: String,
		ganho_db: float, paredes: int, prio: float) -> void:
	var v: Dictionary = _vozes[i]
	var p: AudioStreamPlayer3D = v["p"]
	var idx: int = v["idx_bus"]
	p.stream = stream
	p.pitch_scale = 1.0 + _rng.randf_range(-0.02, 0.02)  # ±2%: a arma continua a mesma
	var frente := direcao if direcao.length() > 0.001 else Vector3.FORWARD
	p.global_position = origem
	AudioServer.set_bus_send(idx, PREFIXO_PERFIL + perfil)
	v["origem"] = origem
	v["dir"] = frente
	v["ganho_db"] = ganho_db
	v["fator_oclusao"] = float(FATORES_OCLUSAO_CORTE[paredes])
	v["prio"] = prio
	v["perfil"] = perfil
	v["arma"] = String(arma)
	var d := _distancia_da_voz(v)
	v["vol"] = curva_volume_db(d, float(ajustes["referencia_m"])) + ganho_db + _ganho_direcao(v)
	v["lp"] = curva_corte_lp(d) * float(v["fator_oclusao"])
	v["hp"] = curva_corte_hp(d, float(ajustes["graves_longe"]))
	p.volume_db = float(v["vol"])
	AudioServer.get_bus_effect(idx, 1).cutoff_hz = float(v["lp"])
	AudioServer.get_bus_effect(idx, 0).cutoff_hz = float(v["hp"])
	p.play()

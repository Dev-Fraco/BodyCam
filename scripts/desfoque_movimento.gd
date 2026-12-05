class_name DesfoqueMovimento
extends RefCounted
## Desfoque de movimento da câmera corporal. A cada quadro mede quanto a câmera girou e andou desde o quadro anterior e
## converte isso no quanto a imagem se mexeu na tela durante o tempo de exposição (OBTURADOR). O filtro esfrega a imagem
## nessa direção. Um giro move a imagem inteira por igual; andar move mais o que está perto (a profundidade aqui é uma
## média, PROFUNDIDADE); andar para a frente abre a imagem a partir do centro; rolar gira a imagem em volta do centro.
## Não cobre o que se mexe sozinho, como os bots: isso pediria um vetor de movimento por objeto.

## Tempo de exposição (s). A câmera corporal trabalha com pouca luz, então abre mais que uma câmera de dia: 1/30 s.
const OBTURADOR := 1.0 / 30.0
## Quão depressa a medida acompanha o movimento (1/s). Suaviza o tremor do quadro e faz o borrão entrar e sair aos poucos.
const SUAVIZACAO := 18.0
## Distância média (m) para converter o movimento da câmera em movimento na tela (o que está perto borra mais).
const PROFUNDIDADE := 4.0
## Acima disso (m/s) a câmera não andou, deu um salto (nascimento, início de rodada): não borra.
const TELEPORTE := 25.0

## Quanto a imagem anda na tela durante a exposição, em UV (x para a direita, y para baixo).
var arrasto := Vector2.ZERO
## Quanto a imagem se abre a partir do centro durante a exposição (andar para a frente).
var zoom := 0.0
## Quanto a imagem gira em volta do centro durante a exposição, em radianos (rolar).
var giro := 0.0

var _anterior := Transform3D.IDENTITY
var _tem_anterior := false
var _vel := Vector2.ZERO
var _vel_zoom := 0.0
var _vel_giro := 0.0


## Mede a câmera neste quadro. dt é o tempo do quadro (s) e aspecto é a largura sobre a altura da tela.
func atualizar(camera: Camera3D, dt: float, aspecto: float) -> void:
	if dt <= 0.0:
		return
	var agora := camera.global_transform
	if not _tem_anterior:
		_anterior = agora
		_tem_anterior = true
		return
	var desloc := agora.origin - _anterior.origin
	if desloc.length() / dt > TELEPORTE:
		_zerar()
		_anterior = agora
		return
	var inversa := _anterior.basis.inverse()
	# o giro e o deslocamento são medidos no referencial da câmera do quadro anterior
	var angulo := (inversa * agora.basis).get_euler()
	var v_local := inversa * (desloc / dt)
	# o fov da câmera é o vertical: uma radiano vira f_v UV na vertical e f_v / aspecto na horizontal
	var f_v := 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
	var f_u := f_v / maxf(aspecto, 0.01)
	# olhar para cima (x positivo) faz a imagem descer; virar à esquerda (y positivo) faz a imagem ir para a direita;
	# andar para a direita (x) ou para cima (y) faz a imagem ir para a esquerda ou para baixo, na profundidade média
	var alvo := Vector2(
		(angulo.y / dt - v_local.x / PROFUNDIDADE) * f_u,
		(angulo.x / dt + v_local.y / PROFUNDIDADE) * f_v)
	var t := 1.0 - exp(-SUAVIZACAO * dt)
	_vel = _vel.lerp(alvo, t)
	_vel_zoom = lerpf(_vel_zoom, -v_local.z / PROFUNDIDADE, t)
	_vel_giro = lerpf(_vel_giro, angulo.z / dt, t)
	arrasto = _vel * OBTURADOR
	zoom = _vel_zoom * OBTURADOR
	giro = _vel_giro * OBTURADOR
	_anterior = agora


func _zerar() -> void:
	_vel = Vector2.ZERO
	_vel_zoom = 0.0
	_vel_giro = 0.0
	arrasto = Vector2.ZERO
	zoom = 0.0
	giro = 0.0

class_name EfeitoRealismo
extends RefCounted
## Base dos efeitos do BODYFRAME REALISM SHADER. Cada efeito guarda as suas configurações, com limites, e diz quais
## uniforms escreve nos materiais (`parametros_shader`). Os efeitos de poeira e de feixes também criam o seu nó.

## Interruptor geral de todos os efeitos (BodyframeRealism.definir_ativo). Desligado, nenhum efeito aparece.
static var ligado_geral := true

## Nome pelo qual o controlador acessa o efeito (BodyframeRealism.ligar, intensidade, ajustar).
var nome := ""
## Liga e desliga o efeito. Desligado, os uniforms de força vão a zero (e o nó, se houver, para de emitir).
var ativo := true
## Quanto do efeito aparece, de 0 a 1. Multiplica a força de cada uniform.
var intensidade := 1.0
## Liberado pela qualidade do aparelho (PerfisQualidade). Falso desliga o efeito sem mudar `ativo`.
var permitido := true


## Limites das configurações numéricas: nome -> [mínimo, máximo]. Cada efeito sobrescreve com os seus.
func limites() -> Dictionary:
	return {}


## Muda uma configuração, respeitando os limites. Devolve falso se a configuração não existe.
func ajustar(propriedade: String, valor: Variant) -> bool:
	if propriedade == "intensidade":
		intensidade = clampf(float(valor), 0.0, 1.0)
		return true
	var lim := limites()
	if not lim.has(propriedade) or not (propriedade in self):
		return false
	var faixa: Array = lim[propriedade]
	var novo := clampf(float(valor), float(faixa[0]), float(faixa[1]))
	# propriedade inteira continua inteira; set() com float numa var int não converte sozinho
	set(propriedade, int(roundf(novo)) if typeof(get(propriedade)) == TYPE_INT else novo)
	return true


## Se o efeito está em uso agora: ligado pelo usuário e liberado pela qualidade.
func em_uso() -> bool:
	return EfeitoRealismo.ligado_geral and ativo and permitido


## Força efetiva de um uniform de força: o valor, multiplicado pela intensidade, ou zero se o efeito está desligado.
func _forca(valor: float) -> float:
	return valor * intensidade if em_uso() else 0.0


## Uniforms que este efeito escreve num material de superfície. `base` traz o que é do material (cor, texturas) e do
## objeto (tipo de superfície, altura do piso).
func parametros_shader(_base: Dictionary = {}) -> Dictionary:
	return {}


## Escreve os uniforms deste efeito no material.
func aplicar_ao_material(material: ShaderMaterial, base: Dictionary = {}) -> void:
	var params := parametros_shader(base)
	for chave in params:
		material.set_shader_parameter(chave, params[chave])

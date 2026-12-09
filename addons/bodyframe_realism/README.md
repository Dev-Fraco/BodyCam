# BODYFRAME REALISM SHADER

Pacote de realismo visual para o Bodycam (Godot 4.7, renderizador **Mobile**, alvo Android). Nove efeitos independentes,
cada um com o seu arquivo e as suas configurações, e um controlador central que liga, desliga e ajusta a intensidade de
cada um. Não substitui modelos, armas, personagens, animações, HUD nem a cena: só troca o material das superfícies que
você indicar, e `restaurar_na_cena` devolve os originais.

## Estrutura

```
addons/bodyframe_realism/
├── bodyframe_realism.gd        controlador central (BodyframeRealism)
├── perfis_qualidade.gd         perfis baixa, média e alta para os aparelhos (PerfisQualidade)
├── efeitos/                    um arquivo por efeito, com as suas configurações
│   ├── efeito_realismo.gd      base comum (ligar, intensidade, limites)
│   ├── materiais_pbr.gd        1 · materiais PBR
│   ├── sombra_contato.gd       2 · sombra de contato (oclusão ambiente)
│   ├── piso_molhado.gd         3 · piso molhado e poças
│   ├── dano.gd                 4 · fissuras, arranhões e marcas de bala
│   ├── aro_luz.gd              5 · luz de contorno (rim light)
│   ├── desgaste_sujeira.gd     6 · desgaste e sujeira
│   ├── poeira.gd               7 · poeira e partículas do ambiente
│   ├── feixes_luz.gd           8 · feixes de luz através de fumaça e poeira
│   └── grade_cinema.gd         9 · gradação de cor (LUT por canal e ajustes do Environment)
└── shaders/
    ├── superficie_bodyframe.gdshader   material de superfície (junta os módulos 1 a 6)
    ├── modulos/*.gdshaderinc           um arquivo por módulo de superfície, mais o ruído comum
    ├── poeira_ambiente.gdshader        partículas de poeira (módulo 7)
    └── feixe_luz.gdshader              cones de luz (módulo 8)
```

## Como usar

**No jogo (linha de frente), já está ligado.** `scripts/principal.gd` cria o nó `Realismo` depois que o mapa entra na cena,
com os ajustes validados nas capturas, e liga as marcas de bala ao sistema de projéteis. O interruptor é
`bodyframe_realismo` no nó Principal (padrão: ligado). A arena não recebe o pacote: ela tem os próprios materiais.

Para fazer o nó à mão em outra cena:

1. No editor: Add Child Node → procure `BodyframeRealism` → dê o nome `Realismo`.
2. Em `raiz_alvo`, aponte o nó do mapa. Isso só funciona se o mapa já estiver no `.tscn`. Se o mapa é criado por código,
   não use `raiz_alvo`: chame `aplicar_na_cena(mapa)` logo depois de criar o mapa.
3. Escolha `qualidade` (ou deixe em automático).

Código:

```gdscript
var realismo: BodyframeRealism = $BodyframeRealism

realismo.ligar("piso_molhado", true)
realismo.definir_intensidade("dano", 0.8)
realismo.ajustar("piso_molhado", "umidade", 0.6)
realismo.ajustar("grade_cinema", "temperatura", -0.2)    # um pouco mais frio
realismo.definir_qualidade(BodyframeRealism.Qualidade.MEDIA)

realismo.aplicar_na_cena(mapa)                            # troca os materiais das superfícies do mapa
realismo.restaurar_na_cena(mapa)                          # devolve os materiais originais

realismo.registrar_impacto(ponto_no_piso, 0.12)           # marca de bala (até 8 valem ao mesmo tempo)
realismo.criar_poeira(mapa, centro, Vector3(6, 3, 6))     # volume de poeira
realismo.criar_feixe(mapa, origem_da_luz, direcao, 3.0, 0.6)  # feixe de luz
realismo.definir_ativo(false)                             # desliga tudo e devolve os materiais
```

Se você mudar uma configuração direto no efeito (`realismo.piso.umidade = 0.3`), chame `realismo.atualizar()` depois.

### Tipo de superfície

Cada superfície recebe um tipo, que escolhe a predefinição de cor, rugosidade, metal, relevo e veio:

- `concreto`, `metal`, `madeira`, `piso`, `parede` (padrão).
- Por meta: `no.set_meta(BodyframeRealism.META_TIPO, "madeira")`.
- Por nome do nó: se o nome contém "metal", "madeira", "piso", "concreto" etc. (lista `PALAVRAS_TIPO` no controlador).

Para uma peça que o controlador não deve tocar: `no.set_meta(BodyframeRealism.META_IGNORAR, true)`.

Conjuntos de objetos iguais (um `MultiMeshInstance3D`, como as tábuas do chão da trincheira) só entram quando têm
`META_TIPO`: `no.set_meta(BodyframeRealism.META_TIPO, "madeira")`. Sem a marca, o conjunto fica como está, para não trocar
sacos, móveis e árvores sem querer. Um conjunto só entra se a malha tem uma superfície.

As predefinições são editáveis: `realismo.pbr.predefinicoes["metal"]["rugosidade"] = 0.2`.

Superfícies com material **transparente**, **emissivo**, **sem sombreamento** ou de **shader próprio** são deixadas como
estão (vidro, luz, HUD). Modelos com textura de cor, normal ou oclusão no material original usam essas texturas.

### Referência de piso

A sombra de contato e a sujeira precisam saber onde é o chão. Por padrão (`piso_automatico`), cada peça usa a própria base
no mundo, o que acerta trincheira rebaixada e chão em nível. Se o seu mapa tiver um piso plano único, desligue
`piso_automatico` e ajuste `altura_piso`.

## Os nove efeitos

| # | Nome (`ligar`) | Configurações principais | O que faz |
|---|---|---|---|
| 1 | `materiais_pbr` | `intensidade`, `predefinicoes` | Cor, rugosidade e relevo procedural por tipo de superfície, em escala de mundo (sem UV). |
| 2 | `contato_sombra` | `forca`, `altura`, `cavidade` | Escurece a luz ambiente junto às paredes e nas cavidades. Usa a oclusão do modelo, se houver. |
| 3 | `piso_molhado` | `umidade`, `poca_cobertura`, `poca_escala`, `poca_escurece`, `poca_rugosidade` | Piso úmido e poças. Na poça a rugosidade cai e a superfície reflete o ambiente. |
| 4 | `dano` | `fissuras`, `arranhoes`, `marcas`, `impactos_max` | Fissuras em placas, riscos finos e marcas de bala registradas no tiro. |
| 5 | `aro_luz` | `forca`, `potencia`, `cor` | Luz de contorno: acende a borda de objetos com a luz vindo de trás. |
| 6 | `desgaste_sujeira` | `desgaste`, `sujeira`, `sujeira_altura`, cores | Pintura gasta em pontos altos; poeira assentada na base e nas superfícies de cima. |
| 7 | `poeira` | `quantidade`, `extensao`, `velocidade`, `opacidade`, `cor`, `tamanho` | Grãos de poeira flutuando; partículas em billboard. |
| 8 | `feixes` | `cor`, `tremulacao` | Cones aditivos de luz, mais fortes no centro e que somem na fonte e no chão. |
| 9 | `grade_cinema` | `saturacao`, `contraste`, `ganho`, `levantar`, `temperatura` | Gradação de cor com cores naturais. |

Todo efeito tem `intensidade` (0 a 1) e `ativo`. A intensidade multiplica a força dos uniforms, então 0 apaga o efeito
sem desligar o nó. Os valores padrão são conservadores; a partir deles, ajuste para o seu gosto.

`ajustar` aceita só números. As cores (`cor`) e a extensão da poeira são propriedades diretas do efeito, por exemplo
`realismo.poeira.cor = Color(0.8, 0.75, 0.65)`, seguido de `realismo.atualizar()`.

### Gradação (módulo 9)

Medido no Godot 4.7 com o renderizador Mobile: o `adjustment_color_correction` do `Environment` é lido como uma tabela
**por canal**, então cada canal de saída depende só do mesmo canal de entrada. Por isso o pacote divide a gradação em duas
partes, cada uma no lugar certo:

- **Saturação e contraste**: os ajustes do próprio `Environment` (`adjustment_saturation`, `adjustment_contrast`).
- **Elevação, ganho e temperatura**: uma LUT 256×16 com a curva de cada canal.

O pacote não adiciona passe de tela: a LUT entra pelo ajuste de cor que o `Environment` já aplica no fim do quadro.

## Qualidade por aparelho

`PerfisQualidade` tem três perfis. No automático, no Android o nível sai do número de núcleos (até 4 é baixa, até 6 é
média, mais é alta). Fora do Android, vai para alta.

| Perfil | Escala 3D | MSAA | Atlas de sombra | Poeira | Marcas | Feixes | Relevo | Aro | Desgaste |
|---|---|---|---|---|---|---|---|---|---|
| baixa | 0,75 | off | 2048 | 30 | 2 | não | não | não | não |
| média | 0,9 | 2× | 4096 | 80 | 4 | sim | sim | sim | sim |
| alta | 1,0 | 2× | 4096 | 160 | 8 | sim | sim | sim | sim |

Os números são uma escolha inicial, não medida em aparelho. Ajuste em `perfis_qualidade.gd`. Com `ajustar_render`
ligado (padrão), a qualidade também muda a escala de render, o MSAA e os atlas de sombra do viewport.

## O que o Mobile não tem (e o que foi feito no lugar)

Pela documentação do Godot 4.7, o renderizador Mobile não oferece SSAO, SSR nem névoa volumétrica. Por isso o pacote não
depende de nenhum deles (isso não foi conferido num aparelho):

- **Oclusão ambiente (sombra de contato)**: conta por pixel, pela altura e por ruído de cavidade (módulo 2), mais a
  oclusão do próprio modelo quando ele tem.
- **Reflexo no piso molhado**: rugosidade baixa na poça, para o PBR refletir o ambiente da cena. Sem SSR.
- **Feixes de luz**: cones aditivos sem sombra, em vez de névoa volumétrica.
- **Gradação de cor**: ajustes do `Environment` e LUT por canal, não um passe de tela.
- **Marcas de bala**: lista de até 8 pontos no shader, sem textura de decal.

## Verificação feita e o que ainda falta

Feito, no Godot 4.7:

- Os shaders e os módulos carregam e compilam sem erro, no renderizador Mobile com Vulkan (renderização de teste, com
  lavapipe).
- `tests/teste_bodyframe_realismo.gd` (52 verificações): troca e devolução de materiais, limites, qualidade, marcas de
  bala, LUT, poeira e feixes.
- `tests/teste_bodyframe_jogo.gd` (12 verificações): a cena da linha de frente monta o nó, o mapa recebe os materiais,
  a poeira fica em uso, o impacto registra a marca, e a arena e o interruptor desligado ficam como estavam.
- A suíte inteira passa com 28 scripts e nenhum erro de script.
- Capturas do mapa, antes e depois, com a mesma câmera. Ajustes feitos por elas: a intensidade do feixe, o tamanho e a
  opacidade da poeira, a suavidade das fissuras e a referência do piso (o chão da trincheira fica a 0,8 m abaixo de y = 0).
- Luz de contorno: numa esfera com o sol de trás e de lado, a borda iluminada aparece com `aro_luz` em 1 e some em 0.
  Com a câmera exatamente do lado oposto ao sol, o termo é zero por construção (a borda visível não está de frente para a
  luz). Na trincheira, com a câmera de lado, aparece como um brilho fino nas arestas voltadas para o sol.

Ainda não feito, ou com problema conhecido:

- **Desempenho em aparelho Android real não foi medido.** Antes de deixar tudo ligado por padrão, meça o FPS no aparelho
  de entrada e ajuste os perfis.
- **Marcas de bala no chão da trincheira: corrigido.** As tábuas do chão não tinham colisor, e a bala parava no chão
  escondido embaixo delas, 0,053 m abaixo. Agora cada trecho de tábuas tem uma placa fina no topo delas, e a marca cai na
  madeira que se vê (confirmado numa captura de perto e numa de longe).
- **Poças do piso molhado não foram identificadas nas capturas.** A umidade muda o chão, mas não vi uma poça nítida. Falta
  uma captura dedicada.
- **O pacote muda a aparência das superfícies da trincheira.** As tábuas agora usam a predefinição de madeira, e ficam mais escuras que o original. Num A/B com a mesma câmera, o chão claro fica mais claro
  (brilho médio 99 com o pacote, 83 sem) e o detalhe de pedras da parede some sob a sujeira. É o look pretendido, mas
  precisa de olho humano. Para voltar ao original, use `bodyframe_realismo = false` no Principal.

## Limites conhecidos

- O relevo procedural e as manchas são em escala de mundo, então não respeitam a UV original do modelo.
- As marcas de bala são até 8 para a cena inteira. A nona tira a mais antiga.
- `EfeitoRealismo.ligado_geral` é um interruptor estático: vale para todos os controladores de uma vez.

## Testes

```bash
GODOT=/caminho/godot-4.7 bash tests/rodar_testes.sh
```

O teste `tests/teste_bodyframe_realismo.gd` roda sem render. Para ver o resultado visual, faça uma captura com render
(Xvfb com o driver Vulkan, ou um aparelho).

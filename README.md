# BodyCam

Mata-mata em equipe, em primeira pessoa, com a visão de uma câmera corporal (bodycam): REC, relógio, granulado, vinheta e lente olho de peixe na tela. Feito em Godot 4.6, para Android e desktop.

**Estado:** protótipo jogável contra bots. Cinco contra seis, rodadas de compra e combate, economia (abates e prêmio de rodada), duas armas (Glock e AK-47) e colete. Ainda não tem multiplayer.

## Como abrir e jogar

1. Abra a pasta no Godot 4.6 e aperte F5 (cena principal: `scenes/principal.tscn`).
2. Controles: W A S D andar, Shift correr, Ctrl agachar, Espaço pular, botão esquerdo atirar, botão direito mirar, R recarregar, B abre a compra (1 compra o AK-47, 2 compra o colete), Esc solta o mouse.
3. Na fase de compra você fica parado. Na rodada ao vivo, o time que sobrar vence; se o tempo acabar com os dois times vivos, vence o Azul (defesa).

### Armas

- **Glock** (9 mm, semiautomática, pente de 17): a arma inicial de todo mundo.
- **AK-47** (7,62 × 39, automático, pente de 30): compra por $2700 na fase de compra.

### Movimento e câmera

- **Passos:** a cada passo, um som do piso sob o pé (concreto, grama ou cascalho), em volume baixo (andando, entre −20 e −14 dB; ao pousar, −12 dB). Agachado ou mirando, os passos são curtos e táticos. Andando, passos normais. Correndo, passadas longas com balanço forte e leve rolagem da câmera e campo de visão um pouco mais aberto.
- **Pouso:** cair de uma altura afunda a câmera e toca um baque.
- **Recarga:** a Glock e o AK-47 têm o som do próprio carregador; o AK fecha o ferrolho depois de carregar.
- **Lente:** a tela é curvada como uma GoPro (olho de peixe). O valor está no shader `shaders/bodycam.gdshader` (`fisheye`, padrão 0,35).
- **Imagem:** bordas escuras (vinheta), franjas de cor nas bordas (aberração cromática) e contraste alto. A luz do sol entra pelas janelas e portas, e o interior fica escuro (tonemap ACES no ambiente, `_montar_ambiente()` em `scripts/principal.gd`).

### Mira

- **Mira livre:** o mouse mexe a arma e a cruz um pouco antes de a tela inteira girar. Arma e cruz andam dentro de uma zona pequena; só o que passa dela gira a câmera. Sem movimento, tudo volta ao centro em cerca de um segundo.
- **Mirar (botão direito):** não há luneta. A arma sobe até o peito, com um zoom leve, e um **laser tático** (ponto vermelho no mundo) mostra onde a bala acerta, já com a queda e o arrasto da trajetória real.

### Balas e tiros

- **Bala de verdade:** cada tiro lança um projétil (`scripts/projetil.gd`, gerenciado por `scripts/projeteis.gd`). A 9 mm sai a 350 m/s e o 7,62 × 39 a 715 m/s, com massa, calibre e arrasto do ar (`Arma.CATALOGO`). A bala cai com a gravidade e perde velocidade no ar; o coeficiente de arrasto é maior depois do som. Ela anda a cada quadro de física e checa com um raio o trecho entre a posição anterior e a nova, então não atravessa parede nem combatente de uma vez.
- **Onde a bala passa:** o cano é apontado para o ponto que a cruz marca (`Balistica.direcao_do_cano`). A bala sai da boca do cano, então ela chega exatamente à cruz no alcance em que foi mirada e cai um pouco depois, como numa arma de verdade. A 12 m a diferença é de milímetros; a 100 m, a 9 mm cai uns 0,45 m.
- **Clarão:** cada tiro acende um clarão na boca do cano (um quad com textura desenhada em código, aditivo, e uma luz) por 0,06 s. O clarão muda de giro e de tamanho a cada tiro.
- **Rastro:** a bala aparece como uma faixa curta e brilhante, do tamanho de um trecho de voo (velocidade × 0,0025 s, entre 0,35 e 2 m). Quando ela bate na parede, solta uma rajada de poeira; contra um combatente, o dano e a marca de acerto da câmera corporal.
- **Velocidade real:** a bala cruza o mapa em uns 0,1 s (a 9 mm em cerca de 0,13 s até 40 m). Na tela ela aparece como um traço rápido. `ESCALA_TEMPO` em `scripts/projeteis.gd` deixa a bala mais lenta para ver, sem mudar a trajetória (o padrão é 1.0).
- **Bots:** os bots atiram com as mesmas balas, então também chegam com queda e levam tempo para acertar.

### No celular

- Joystick no canto inferior esquerdo anda. Arrastar na metade direita da tela gira o olhar.
- Segurando ATIRAR, o mesmo dedo arrasta e mira: a arma continua disparando enquanto o olhar gira. No PC, o mouse faz o mesmo com o botão esquerdo pressionado.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, CORRER (segurar), RECARGA e COMPRA. Com o menu de compra aberto, os itens aparecem à esquerda.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- **Editar HUD:** o botão AJUSTES (canto superior esquerdo, abaixo do REC) abre um painel com EDITAR HUD, RESTAURAR HUD PADRÃO e FECHAR. No editor, arraste o REC, o relógio e feed, o placar, a vida, a munição e cada botão (joystick incluído); os botões − e + mudam o tamanho do que está selecionado. SALVAR grava no aparelho (`user://layout_hud.cfg`); CANCELAR volta ao que estava antes. A cruz da mira e o menu de compra não são editáveis.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet, pasta `tests/` fora do pacote).

## O cenário

Um campo de 63 × 35 m, reduzido 30% em relação aos 90 × 50 m da versão anterior (`ESCALA_MAPA` em `scripts/mapa.gd`), com muro em volta e terreno ondulado. O relevo é ruído suave gerado pelo código e fica plano só nas zonas de piso, na casa, nos nascimentos e na borda.

- **Casa de dois andares no centro:** modelo CC0 com escada externa, varanda, janelas, portas, piso de madeira e ladrilho, paredes de madeira e pedra e mobília. Parte da mobília está quebrada: cama tombada, poltrona caída, mesa de centro inclinada e estante no chão. A casa tem escala real (1:1); o que encolhe é o campo.
- **Quintal:** blocos de concreto nas pontas, caixas de papelão e madeira, barreiras de concreto e caixas militares.
- **Pisos:** grama no canto sudoeste e cascalho no nordeste; o passo muda de som em cada uma. Fora dessas zonas, o passo usa o som de concreto.
- **Nascimentos:** azul a oeste, laranja a leste. Os pontos de patrulha ficam fora da casa, e o teste confere que todos são alcançáveis a partir do nascimento azul.

## Som dos disparos

Feito em `scripts/acustica.gd` (classe `Acustica`, criada pela cena principal). Cada tiro, do jogador ou de um bot, sai como um evento (`Acustica.novo_evento`) e vira camadas, tocadas em vozes reutilizadas:

- **Camadas:** explosão (a própria gravação do tiro), estalo (o transiente), corpo (o grave) e cauda (o eco). As três últimas são geradas pelo `tools/gerar_camadas_tiros.py` a partir das gravações da arma, em `assets/sons/tiros/camadas/`. Para gerar de novo: `python3 tools/gerar_camadas_tiros.py` (precisa de numpy e ffmpeg).
- **Distância:** até 20 m o volume segue 1/d. De 20 a 100 m cai mais 12 dB, em curva suave. O passa-baixa abre até 20 m e fecha até 1,2 kHz aos 100 m; os graves somem entre 20 e 50 m. Os disparos têm +6 dB de ganho geral (`ganho_tiros_db`), somados ao ganho de cada camada (`CAMADAS_TIRO`). O piso audível (−60 dB) compara só o volume de base, sem o ganho das camadas: com o ganho atual, ele não corta a Glock dentro do alcance de 160 m e corta a AK-47 a partir de uns 175 m.
- **Direção e panorâmica:** a panorâmica vem do `AudioStreamPlayer3D`. Volume e filtros são calculados aqui, porque o cone de emissão do Godot não atenua com a atenuação desligada. O tiro cai até 10 dB quando o ouvinte está atrás da arma (fora de 60° da direção do tiro).
- **Oclusão:** cada parede entre a arma e a câmera (até duas) baixa 7 dB e abafa os agudos.
- **Reverberação por ambiente:** perfis com `AudioEffectReverb`: aberto e casa pequena. O perfil é escolhido pela área em que o ouvinte está (`Mapa.CASA`). Cada um só liga enquanto há tiro ali, e desliga 3 s depois.
- **Saturação do microfone:** um tiro a menos de 5 m satura o microfone: um compressor (limiar −6 dB, razão até 5:1) e uma distorção leve (até 0,10 de drive). A distorção foi reduzida de 0,45 para 0,10 porque, com o volume novo, ela achatava o tiro próprio. O efeito cai a 37% em 0,45 s e some em cerca de 2 s. Nunca fica permanente.
- **Vozes:** 24 no computador, 10 no Android (qualidade "baixa"). Quando faltam vozes, um tiro mais forte e mais perto toma a voz de um som menos importante. Tiro além do alcance da arma ou abaixo de −60 dB não toca.
- **Variações:** duas gravações por camada, sem repetir a última; ±2% de tom e ±1 dB por camada.
- **Multiplayer (só desenho, sem rede):** o id do tiro impede tocar o mesmo tiro duas vezes. Em rede, só o evento viajaria, e cada cliente tocaria o som com as gravações locais. Nenhum arquivo de áudio é transmitido.
- **Ajustes:** `AJUSTES_PADRAO` em `scripts/acustica.gd` (ganho, distância de referência, piso audível, graves, saturação, reverberação, oclusão, panorâmica, direção). Por arma, `CAMADAS_TIRO` em `scripts/sons.gd` (potência, alcance e ganho de cada camada).
- **Debug:** F3 mostra as vozes, a distância, o volume, os cortes, o perfil, as paredes e a saturação do último tiro.

**Medido** por `tests/teste_acustica.gd`, que grava a mistura do próprio Godot (três rodadas completas no computador de desenvolvimento): de 5 m para 20 m o tiro caiu 12,6 dB (previsto 12,0); a cauda no galpão com teto ficou 15,3 a 17,0 dB acima do pátio aberto; a diferença entre quem está na frente e atrás da arma foi de 8,8 a 10,1 dB; uma parede no meio deu 5,6 a 7,8 dB; a panorâmica chegou a 6,4 dB entre os ouvidos. Custo de atualizar as vozes: 107 µs por quadro com 24 vozes (uma medição). No celular nada disso foi medido.

## Testes

```
GODOT=/caminho/do/godot bash tests/rodar_testes.sh
```

Roda onze testes headless: armas, som, combate, câmera corporal, a partida inteira com bots, os controles de toque, o HUD editável (layout, âncoras, painel, editor e toques), o realismo (sons, passos, grama, lajes de superfície, o cenário com a malha de navegação, balanço e lente), a mira (giro direto da câmera, laser, cruz no HUD, lente e ambiente) o som dos disparos (curvas, vozes, perfis, oclusão, saturação e medições do áudio mixado) e os projéteis (queda, cruz, clarão e rastro). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

## Assets e créditos

Tudo abaixo é **CC0** (domínio público).

**Armas (modelos)**

| Asset | Fonte | Usado para |
|---|---|---|
| High Poly Glock-18 (sem textura própria, com `Glock.png`) | OpenGameArt | a Glock na mão (`assets/modelos/armas/glock18.glb`) |
| High Poly AK-47 | OpenGameArt | o AK-47 na mão, sem textura (`assets/modelos/armas/ak47.glb`) |

**Casa de dois andares (CC0)**

| Asset | Usado para |
|---|---|
| `casa_dois_andares/casa_dois_andares.glb` | a casa inteira (paredes, escada, varanda, telhado, portas, janelas e mobília), montada a partir de *Two Story House*, de 13black_cat69 (OpenGameArt, CC0). Ver `assets/modelos/casa_dois_andares/LICENCA.md` |

**Mobília e objetos (CC0, [Poly Haven](https://polyhaven.com)), colocados dentro da casa**

| Asset | Usado para |
|---|---|
| `old_bed_frame` | cama (quebrada, tombada) |
| `ClassicNightstand_01`, `painted_wooden_cabinet_02` | criado-mudo e guarda-roupa |
| `sofa_02`, `ArmChair_01`, `coffee_table_round_01` | sofá, poltrona caída e mesa de centro tombada |
| `dining_table`, `dining_chair_02` | mesa e cadeiras da sala de jantar |
| `electric_stove`, `drawer_cabinet`, `Shelf_01` | fogão, gaveteiro e estante caída |
| `cardboard_box_01` | caixas de papelão |

**Quintal (CC0, Poly Haven)**

| Asset | Usado para |
|---|---|
| `concrete_road_barrier` | barreira de concreto |
| `old_military_crate` | caixa militar |

**Texturas e céu (Poly Haven)**

| Asset | Usado para |
|---|---|
| `aerial_grass_rock` | piso de grama e terreno (PBR: cor, normal, rugosidade) |
| `bicolour_gravel` | piso de cascalho (PBR) |
| `concrete_floor_02`, `concrete_wall_001`, `brick_wall_001`, `brown_planks_03` | pisos e paredes (PBR) |
| `kloofendal_48d_partly_cloudy_puresky` | céu (HDRI) |

**Sons (gravações em OGG, em `assets/sons/`)**

| Sons | Fonte | Usado para |
|---|---|---|
| tiro da pistola (Glock): arquivo enviado pelo usuário (`dragon-studio-gunshot-504030.mp3`), cortado no estalo, mono, 44,1 kHz, RMS −30 dBFS | **licença não verificada** (não é CC0 comprovado) | tiro da Glock, nas duas versões (perto e distante) e nas camadas |
| tiro de AK-47: arquivo enviado pelo usuário (`db07675a-mg_single_near_01.wav`), cortado no disparo, mono, 44,1 kHz, RMS −27 dBFS, com o grave (abaixo de 260 Hz, 350 ms) da gravação antiga do AK somado | **licença não verificada** (arquivo do usuário); o grave é da gravação antiga, The Free Firearm Sound Library, OpenGameArt | tiro do AK-47, nas duas versões (perto e distante) e nas camadas |
| cápsula de cartucho quicando no chão: arquivo enviado pelo usuário (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), quatro trechos de 1 s (`tiros/capsulas/`), mono, 44,1 kHz, RMS −30 dBFS | **licença não verificada** (arquivo do usuário, de Freesound; a licença depende do autor) | queda da cápsula da Glock, 0,33 s depois do tiro |
| carregador de pistola, carregador de fuzil, ferrolho (cock de espingarda) | pacotes de recarga, OpenGameArt | recargas e ciclo do AK |
| passos em concreto, grama e cascalho | pacotes de passos, OpenGameArt (Fantozzi, DifferentSteps) | passos |
| estalo, corpo e cauda dos disparos (derivados dos dois tiros de cada arma, por filtros, com `tools/gerar_camadas_tiros.py`) | os tiros acima | camadas dos disparos (`assets/sons/tiros/camadas/`) |

A grama é um campo de instancing (MultiMesh) com shader de vento (`scripts/grama.gd`, `shaders/grama.gdshader`).

## Ainda falta

- **Escada interior e vidro nas janelas:** o modelo da casa não tem. A escada que existe é a externa.
- **Terreno sem solo próprio:** o relevo usa a textura de grama em toda a parte; o passo de terra não tem som próprio e usa o de concreto fora das zonas de grama e cascalho.

- **Glock 19:** o pedido era a G19, mas não há modelo CC0 baixável daqui. O jogo usa a **Glock 18**, que é da mesma família (a G18 tem tiro seletivo; no jogo ela é semiautomática, como a G19). Se você baixar um modelo de G19 CC0 pelo navegador, ele pode entrar no lugar da G18 (`MODELOS_ARMA` em `scripts/jogador.gd`).
- **Som da pistola:** o tiro é o arquivo que o usuário enviou (`dragon-studio-gunshot-504030.mp3`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. Só há uma gravação, então as duas versões da Glock e as camadas são iguais (não há variação entre tiros). O modelo continua sendo a Glock 18.
- **Balas simplificadas:** a bala não atravessa parede, não ricocheteia, não sofre vento e usa um coeficiente de arrasto fixo por regime (som ou não), não um valor medido por calibre. O som do disparo não espera a bala (o estalo do supersônico não existe). Na tela, a bala anda até 12 m a cada quadro com o AK-47; por isso ela aparece como um traço que pula, não como um objeto contínuo, a menos que `ESCALA_TEMPO` seja reduzido.
- **Som do AK-47:** o tiro é o arquivo que o usuário enviou (`db07675a-mg_single_near_01.wav`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. O arquivo quase não tem grave (abaixo de 150 Hz, menos de 1% da energia), então o grave dos primeiros 350 ms foi somado da gravação antiga do AK; sem ele, a camada `corpo` cai cerca de 20 dB. As duas versões do AK são iguais, como na Glock.
- **Som da cápsula:** os quatro trechos vêm do arquivo que o usuário enviou (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), não de um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. A cápsula cai do lado direito da arma, 1 m, 0,33 s depois do tiro da Glock; o AK-47 não tem cápsula agendada.
- **Ciclo do fuzil:** o ferrolho do AK é um cock de espingarda, como substituto.
- **AK-47 sem textura:** o modelo tem cor única.
- **Cascalho:** um único passo gravado (o tom varia a cada passo).
- **Casa:** o modelo é CC0, mas tem janelas sem vidro e não tem escada interior: a escada que existe é a externa. A mobília é parte do modelo e parte de objetos CC0 do Poly Haven, e a parte quebrada é posicionada à mão.
- **Multiplayer.** Não há código de rede. O som dos disparos já está pensado para ele (ver *Som dos disparos*): o que viajaria pela rede é o evento do tiro, nunca o áudio.
- **Armas do pedido de áudio:** o pedido citava M4, SCAR, UMP, UZI, Magnum, Desert Eagle, espingardas e sniper, e um modo Battle Royale. Nada disso existe neste projeto, que só tem Glock e AK-47. Cada arma nova é uma entrada em `CAMADAS_TIRO`, mas precisa das próprias gravações.
- **Variação e camadas do som:** duas gravações por arma, então a variação é limitada. Estalo, corpo e cauda são derivados por filtro das mesmas gravações, não gravados à parte. Falta a camada mecânica (ação do ferrolho ou da corrediça). A cauda da 9 mm é fraca e fica perto do ruído de fundo.
- **Perfis de acústica sem área:** casa grande, concreto, corredor e túnel existem em `PERFIS`, mas o mapa atual não tem essas áreas.
- **Animações** de personagem e de arma.
- **Teste em celular de verdade:** os controles de toque e o realismo são testados headless, com toques simulados e capturas de tela. O editor do HUD também foi testado só com toques simulados; o APK ainda precisa ser instalado e jogado num aparelho; a lente, a grama, o balanço e o som dos disparos não foram avaliados num celular.
- **Mira no peito:** a Glock e o AK-47 usam a mesma posição e o mesmo zoom (`POSICAO_MIRA`, `FOV_MIRA`), sem calibração por arma.
- **Ícone do app:** usa o padrão do Godot.

## Onde mexer

- `scripts/arma.gd`: números das armas (`CATALOGO`: dano, cadência, recuo, precisão, pente, preço).
- `scripts/partida.gd`: regras de rodada, prêmios e compra (`ITENS_COMPRA`: AK-47 e colete).
- `scripts/bot.gd`: visão, reação e tiro dos bots (as balas são lançadas com `Projeteis.lancar`).
- `scripts/jogador.gd`: passos, balanço, pouso e o modelo na mão (`MODELOS_ARMA`: cena, giro, deslocamento, ponta do cano e tamanho do clarão); o clarão do tiro (`TEMPO_CLARAO`) e o laser (`_atualizar_laser()`).
- `scripts/projetil.gd`: uma bala em voo (gravidade, arrasto, passo com raio). `scripts/projeteis.gd`: o gerenciador das balas (rastro, dano, poeira e `ESCALA_TEMPO`). `scripts/balistica.gd`: constantes do ar, ponto de mira, direção do cano e a simulação completa usada pelo laser e pelos testes.
- `scripts/mapa.gd`: o cenário. `_terreno()` gera o relevo, `_casa()` instancia o modelo da casa com colisão triangular, `_quintal()` põe as caixas e as coberturas; `ESCALA_MAPA` reduz o campo; `ZONA_GRAMA`, `ZONA_CASCALHO` e `ZONA_CASA_PLANA` marcam os pisos e as áreas planas; `MATERIAIS` tem as texturas PBR; `pontos_patrulha`, `nascimento_azul` e `nascimento_laranja` ficam no topo da classe.
- `scripts/sons.gd`: escolhe os arquivos de som (`PASSOS` para os passos, funções `tiro_9mm()`, `tiro_ak47()`, `recarga_pistola()`, `recarga_fuzil()` e `ferrolho()`) as camadas de cada tiro (`CAMADAS_TIRO`) e a cápsula que cai depois da pistola (`CAPSULA`, agendada em `scripts/acustica.gd`).
- `scripts/acustica.gd`: o som dos disparos. `AJUSTES_PADRAO` (volume, graves, saturação, reverberação, oclusão, panorâmica e direção), `QUALIDADES` (vozes por qualidade), `PERFIS` (reverberação de cada ambiente) e `_zonas_do_mapa()` (qual área é cada perfil).
- `scripts/grama.gd` e `shaders/grama.gdshader`: o campo de grama e o vento.
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro, inclusive o olho de peixe).
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular. Posição e tamanho vêm do `LayoutHud`.
- `scripts/layout_hud.gd`: o layout do HUD no celular. Cada bloco e botão tem âncora (esquerda, meio ou direita; topo, meio ou base), deslocamento e escala, e é salvo em `user://layout_hud.cfg`. `PADRAO` é o layout de fábrica.
- `scripts/editor_hud.gd`: o editor (arrastar, escala, salvar, cancelar e padrão). `scripts/ajustes_hud.gd`: o botão AJUSTES e o painel.

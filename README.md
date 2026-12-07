# BodyCam

Tiro em primeira pessoa, com a visão de uma câmera corporal (bodycam): REC, nome e ID da câmera, data e hora com o fuso, bateria, moldura escura de GoPro, granulado, vinheta e lente olho de peixe na tela. Feito em Godot 4.6, para Android e desktop.

**Estado:** sem mapa desde a remoção da garagem. O jogo abre, mas o cenário está vazio: não há chão, e o jogador cai sem fim, até o próximo mapa entrar (ver *O cenário*). O resto segue: o jogador compra (SCAR-H e colete) e tira a rodada até morrer, com três armas (pistola, SCAR-H e soco) e colete. Os bots estão desligados (`com_bots` em `scripts/principal.gd`); as partidas por time continuam no código e os testes as usam. Ainda não tem multiplayer.

## Como abrir e jogar

1. Abra a pasta no Godot 4.6 e aperte F5 (cena principal: `scenes/principal.tscn`).
2. Controles: W A S D andar, Shift correr, Ctrl agachar, Espaço pular, botão esquerdo atirar, botão direito mirar, R recarregar, B abre a compra (1 compra o SCAR-H, 2 compra o colete), Esc solta o mouse.
3. No modo livre (sem bots), a rodada começa ao vivo e não tem relógio (o HUD mostra `--:--`): ela acaba quando você morre, e a próxima começa logo, com a compra aberta. Com os bots ligados (`com_bots = true`), as regras são as de time contra time: na fase de compra você fica parado; na rodada ao vivo, o time que sobrar vence; se o tempo acabar com os dois times vivos, vence o Azul (defesa).

### Armas

- **Pistola** (9 mm, semiautomática, pente de 17): a arma inicial de todo mundo. O modelo é o pacote *FPS Character Animation Pack Pistol* (CC-BY 4.0, ver *Assets e créditos*): o esqueleto, o clipe de recarga e disparo e a arma com a textura do próprio pacote. Os braços em primeira pessoa são os mesmos do SCAR-H (`FPS_Hands`), amarrados ao esqueleto do pacote.
- **SCAR-H** (automático, pente de 30): compra na fase de compra, ou pega no cinturão a qualquer hora da rodada (grátis por enquanto: preço 0 no `CATALOGO`; o preço antigo era $2700), com os números do antigo AK-47 (dano, cadência e balística de 7,62 × 39 a 715 m/s). A balística real do SCAR-H é 7,62 × 51; trocar é mudar os números no `CATALOGO` de `scripts/arma.gd`. O modelo é o `FP_ScarH.fbx` enviado pelo usuário, com as texturas `ScarH_*` e os braços em primeira pessoa (`FPS_Hands_*`). Só o jogador vê os braços; para os outros jogadores, o personagem completo ainda não entrou (ver *Ainda falta*).

Cada arma troca de modelo na mão, e cada modelo toca os próprios clipes de animação (repouso, disparo e recarga): `MODELOS_ARMA` em `scripts/jogador.gd`.

### Movimento e câmera

- **Passos:** a cada passo, um som de concreto (o piso padrão), em volume baixo (andando, entre −26 e −20 dB; ao pousar, −18 dB). Agachado ou mirando, os passos são curtos e táticos. Andando, passos normais. Correndo, passadas longas com balanço forte e leve rolagem da câmera e campo de visão um pouco mais aberto.
- **Pouso:** cair de uma altura afunda a câmera e toca um baque.
- **Soco** (corpo a corpo, sem munição): a mão que todo combatente tem, no cinturão (ver *No celular*). Um soco por aperto do botão ATIRAR, com dano 35, cadência de 0,45 s e alcance de 1,3 m (centro a centro), e não atravessa parede. Os braços são os do SCAR-H e da pistola (`FPS_Hands`), amarrados ao esqueleto do pacote *PSX First Person Arms* (`assets/modelos/bracos/bracos_soco.glb`, ver *Assets e créditos*): o punho fechado parado, o andar sem arma (no ritmo dos passos) e um soco por aperto, alternando o braço esquerdo e o direito. O soco ainda não tem som.
- **Corpo do soldado** (modelo da Sketchfab, CC-BY 4.0): o corpo do jogador é o soldado do modelo *Soldier Full Tactical Gear*. As mangas e as luvas dele substituem os braços de cada arma (cada arma segue com o próprio esqueleto e as próprias animações), e a parte de baixo do corpo, da cintura para baixo, aparece ao olhar para baixo. Para voltar ao que havia antes, `USAR_SOLDADO = false` em `scripts/jogador.gd`. A mão e a arma têm uma luz de preenchimento própria (`_luz_mao`, presa à câmera e só para a `CAMADA_ARMA`, um bit de camada que só elas usam). Sem ela, a mão e a arma saíam pretas na renderização de teste. Essa luz não muda o resto do mundo: na medição feita com o mapa antigo, a diferença fora da arma ficou entre 0,000 e 0,002.
- **Recarga:** a pistola e o SCAR-H têm o som do próprio carregador; o SCAR-H fecha o ferrolho depois de carregar. A recarga é a animação do próprio modelo: o clipe percorre a recarga no tempo de cada arma (`Arma.progresso_recarga`; os pontos `recarga` em `MODELOS_ARMA` marcam em que parte do clipe fica cada etapa). Ao terminar, a pose volta à de segurar em 0,2 s (`RETORNO_RECARGA`), sem salto.
- **Desfoque de movimento:** a imagem borra conforme a câmera se mexe: virar, andar, correr, saltar, cair e o balanço do corpo. A cada quadro, `scripts/desfoque_movimento.gd` mede o giro e o deslocamento da câmera do jogador e converte isso no quanto a imagem anda durante uma exposição de 1/30 s (câmera de pouca luz). O filtro (`shaders/bodycam.gdshader`) esfrega a imagem nessa direção, com oito amostras por pixel. Parado, a imagem fica nítida. Nas laterais o desfoque é maior (até o dobro na borda, uniforme `desfoque_laterais`), como numa lente grande-angular: no terço central da tela ele fica como antes.
- **Lente:** a tela é curvada como uma GoPro (olho de peixe). O valor está no shader `shaders/bodycam.gdshader` (`fisheye`, padrão 0,35). O raio é medido em pixels, então o círculo sai redondo: o centro quase não curva e a curvatura cresce até o canto, que cai no canto da cena. Assim a imagem cobre a tela toda, sem faixa preta. O preço: o centro fica cerca de 1,16 vez mais aproximado (antes, 1,3), e o campo mais aberto (ver *Campo de visão*) compensa.
- **Campo de visão:** 88 graus na vertical no normal (era 72) e 77 na mira (era 62), com o mesmo zoom de antes. Com a lente, o centro mostra cerca de 79 graus na vertical e 112 na horizontal, e a diagonal cerca de 126 (era 112). O preço do campo mais largo: a arma aparece cerca de 29% menor na tela, porque o modelo não mudou, e o desfoque de movimento fica cerca de 25% mais fraco, porque o mesmo giro ocupa mais tela. Um campo só para a arma manteria o tamanho dela; não foi feito porque mexe no sistema de armas.
- **Imagem:** a vinheta escurece mais os cantos (`vinheta` no shader, padrão 0,75; para tirar, `vinheta = 0`). Há também franjas de cor nas bordas (aberração cromática) e contraste alto. O ambiente é escuro: sem sol nem céu, com luz do ambiente 0,85, exposição 1,0, contraste 1,1 e saturação 0,95, com tonemap ACES (`_montar_ambiente()` em `scripts/principal.gd`). A luz vem da luz do ambiente; o próximo mapa traz as suas luzes (ver *O cenário*).
- **Bordas que reagem ao corpo:** as quatro bordas escurecem conforme o jogador se mexe. Tudo sai de `scripts/bordas_dinamicas.gd` (classe `BordasDinamicas`), que a câmera corporal atualiza a cada quadro e manda ao filtro (`bordas`, `faixa_bordas` e `oscilacao_bordas` no shader). Parado, a borda fica levemente escura (0,30, numa faixa de 16% da altura); andando, um pouco mais (0,42); correndo, mais escura e mais larga (0,60, numa faixa de 20%), com uma oscilação de 10% da largura no ritmo da passada: a cada passo, um lado alarga e o oposto encolhe. Ao começar a correr, o escuro sobe em menos de meio segundo; ao parar, desce devagar (cerca de 2 s para sumir). Ao pousar, um tranco de até +0,10 que some em um segundo, proporcional à queda (um degrau de 2 m/s não tranca, um pulo de volta ao chão dá um tranco pequeno). O escuro é o produto das faixas dos dois eixos: os cantos escurecem mais que os lados, e o centro fica como estava (em captura, a luz média do centro varia 0,03% entre parado e correndo). Para ajustar, os valores ficam nas constantes do `BordasDinamicas` (`ESCURO_PARADO`, `ESCURO_ANDANDO`, `ESCURO_CORRENDO`, `TRANCO_POUSO` e as outras).

### Mira

- **Mira:** o mouse gira a câmera direto, sem zona morta e sem volta ao centro. A arma balança com o movimento. O laser sai da boca do cano e é a única mira: acompanha o coice (a marca sobe e gira junto com a arma), mas não o balanço nem o tremor da câmera. Não há cruz na tela: só o ponto vermelho do laser, onde a bala cai.
- **Mirar (botão direito):** não há luneta. A arma sobe até o peito, com um zoom leve. O laser é a mira: ele sai do cano, vai para o centro da tela e mostra, com um ponto vermelho no mundo, onde a bala acerta, já com a queda e o arrasto da trajetória real. Sem mirar, o laser continua ligado.

### Balas e tiros

- **Bala de verdade:** cada tiro lança um projétil (`scripts/projetil.gd`, gerenciado por `scripts/projeteis.gd`). A 9 mm sai a 350 m/s e o 7,62 × 39 a 715 m/s, com massa, calibre e arrasto do ar (`Arma.CATALOGO`). A bala cai com a gravidade e perde velocidade no ar; o coeficiente de arrasto é maior depois do som. Ela anda a cada quadro de física e checa com um raio o trecho entre a posição anterior e a nova, então não atravessa parede nem combatente de uma vez.
- **Onde a bala passa:** a bala sai da boca real do cano, no eixo real da mira, que aponta para o centro da tela (é o laser). Esse eixo vem do olhar e da posição real do braço: o balanço, o coice, o tremor da câmera e a pose da recarga são só visuais e não mudam a bala. A dispersão só desvia um pouco. O laser mostra por onde ela cai, com a queda e o arrasto. Durante o coice a marca sobe com o cano, mas a bala sai no eixo de antes do tiro. No teste, a 12 m a bala ficou a 5 mm do ponto do laser; a 100 m, a 9 mm cai uns 0,45 m.
- **Clarão:** cada tiro acende um clarão na boca do cano (um quad com textura desenhada em código, aditivo, e uma luz) por 0,06 s. O clarão muda de giro e de tamanho a cada tiro.
- **Coice:** o coice é visual: a arma sobe e gira na tela, a câmera não se mexe, e a bala não muda de direção por causa dele. O tiro único (o primeiro de um aperto do gatilho) faz o cano subir 3° e a coronha recuar 2 cm, e volta à posição de tiro em 0,16 s. Na rajada (os tiros seguintes, enquanto o gatilho está apertado, no SCAR-H, que é automático), o cano sobe 1,5° a cada tiro, afunda 0,5° abaixo da posição de tiro e volta em 0,135 s. Cada tiro também gira a arma 1° para um lado e a inclina 0,75° para o mesmo lado, alternando o lado a cada tiro. Soltar o gatilho faz o próximo tiro ser único de novo. A pistola é semiautomática, então só dá tiro único. O laser acompanha o coice: a boca e a marca vão junto com o cano, e voltam com ele. A bala não: ela sai no eixo real, sem o coice. Por isso, na rajada, a marca sobe a cada tiro enquanto as balas seguem o eixo real. O clipe de disparo do modelo segue o coice (o `pulso` de `scripts/coice.gd`): o gatilho e a culatra se movem junto com o tiro.
- **Rastro:** a bala deixa um rasto de luz desde a boca do cano até onde ela está. A trilha guarda até `PONTOS_RASTO` (40) pontos do voo, um por quadro de física, e a faixa vira para a câmera com a largura de `LARGURA_RASTO` vezes a distância (no mínimo `ESPESSURA_MINIMA`, 0,0005 m), o que dá de 1 a 3 pixels na tela. A cor apaga em direção à cauda. Quando ela bate na parede, solta uma rajada de poeira; contra um combatente, o dano e a marca de acerto da câmera corporal.
- **Velocidade real:** a bala cruza o mapa em uns 0,1 s (a 9 mm em cerca de 0,13 s até 40 m). Como o rasto vai até a boca do cano, a direção aparece mesmo com a mira no centro da tela. `ESCALA_TEMPO` em `scripts/projeteis.gd` deixa a bala mais lenta para ver, sem mudar a trajetória (o padrão é 1.0).
- **Bots:** desligados no jogo (`com_bots = false` em `scripts/principal.gd`). Quando ligados, atiram com as mesmas balas, então também chegam com queda e levam tempo para acertar.
- **Janelas:** o cenário atual não tem janela, mas o sistema fica no código. Cada janela tem vidro (`scripts/vidro.gd`), e a colisão dele são só as faces de vidro. A bala que bate no vidro o quebra: os cacos saem em partículas, o vidro some e a bala segue, perdendo 15% da velocidade.
### No celular

- Joystick no canto inferior esquerdo anda: quanto mais ele é empurrado, mais rápido, de andar até correr. Arrastar na metade direita da tela gira o olhar.
- Segurando ATIRAR, o mesmo dedo arrasta e mira: a arma continua disparando enquanto o olhar gira. No PC, o mouse faz o mesmo com o botão esquerdo pressionado.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, RECARGA e COMPRA. MIRAR liga a mira com um toque e desliga com o próximo. Com o menu de compra aberto, os itens aparecem à esquerda.
- **Cinturão de armas** (embaixo, no meio da tela): toque na pistola (esquerda), no SCAR-H (meio) ou no soco (direita) para pegar essa arma. Voltar a uma arma que já se tinha mantém o pente dela. O contador mostra pente / reserva (no soco, um traço), e a barra de baixo acende na arma na mão. Pegar a arma vale a qualquer hora da rodada; a compra do menu só na fase de compra. Os modelos das três armas são montados em segundo plano ao começar a partida (`_preparar_armas` em `scripts/jogador.gd`) e ficam escondidos até a arma ser pega: pegar uma arma é só mostrar o modelo, sem ler arquivo nem travar a tela. A arte é o mockup enviado pelo usuário (`assets/hud/arsenal_base.png`), sem o número e as barras, que o jogo desenha por cima.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- **Editar HUD:** o botão AJUSTES (canto superior esquerdo, logo abaixo do REC) abre um painel com EDITAR HUD, RESTAURAR HUD PADRÃO e FECHAR. No editor, arraste o REC, a câmera (nome, ID e relógio), o placar, o feed de mortes, a bateria, a vida, a munição, o cinturão de armas e cada botão (joystick incluído); os botões − e + mudam o tamanho do que está selecionado. SALVAR grava no aparelho (`user://layout_hud.cfg`); CANCELAR volta ao que estava antes. O X de acerto, a moldura e o menu de compra não são editáveis. Um layout salvo antes desta versão continua nos lugares antigos até tocar em RESTAURAR HUD PADRÃO.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet, pastas `tests/` e `tools/` fora do pacote).

## O cenário

Não há mapa no momento. A garagem (*Underground Garage Scene*, enviada pelo usuário) saiu do projeto, junto com o modelo e os arquivos que ela usava: as luzes e os feixes, o piso com verniz, a sonda de reflexo, o conversor do OBJ e os testes dela. A cena abre vazia: sem chão, o jogador cai sem fim.

O próximo mapa entra no lugar dela. O que a cena espera de um mapa:

- **Nascimentos:** `Partida.definir_nascimentos(time, pontos)`, uma lista por time. Sem nascimentos, o azul nasce a oeste e o laranja a leste, de 2 m em 2 m a partir da origem (`Partida._nascimento()`).
- **Patrulha dos bots:** `pontos_patrulha` de cada bot. Sem pontos, o bot fica parado.
- **Colisão e navegação:** o chão e as paredes na camada do mundo (`Balistica.CAMADA_MUNDO`), e a malha de navegação, que os bots usam para andar.
- **Eco:** o lugar sai da geometria (ver *Eco*), então o eco depende das paredes e do teto que o mapa trouxer.
- **Passos:** só o som de concreto, que é o piso padrão (`scripts/sons.gd`).

## Som dos disparos

Feito em `scripts/acustica.gd` (classe `Acustica`, criada pela cena principal). Cada tiro, do jogador ou de um bot, sai como um evento (`Acustica.novo_evento`) e vira camadas, tocadas em vozes reutilizadas:

- **Camadas:** explosão (a própria gravação do tiro), estalo (o transiente), corpo (o grave) e cauda (o rabo do tiro). As três últimas são geradas pelo `tools/gerar_camadas_tiros.py` a partir das gravações da arma, em `assets/sons/tiros/camadas/`. Para gerar de novo: `python3 tools/gerar_camadas_tiros.py` (precisa de numpy e ffmpeg). O SCAR-H usa a gravação do AK-47 já cortada em 1,315 s, sem o segundo estouro de 1,32 s; as camadas dele são geradas dessa gravação, então a cauda acaba no corte.
- **Distância:** até 20 m o volume segue 1/d. De 20 a 100 m cai mais 12 dB, em curva suave. O passa-baixa abre até 20 m e fecha até 1,2 kHz aos 100 m; os graves somem entre 20 e 50 m. Os disparos têm +10 dB de ganho geral no padrão `seco` (`ganho_tiros_db`; +6 dB no `atual`), somados ao ganho de cada camada (`CAMADAS_TIRO`). O piso audível (−60 dB) compara só o volume de base, sem o ganho das camadas: com o ganho do `seco`, ele não corta a pistola dentro do alcance de 160 m e corta o SCAR-H (com a gravação do AK-47) a partir de uns 200 m (no `atual`, a partir de uns 175 m).
- **Direção e panorâmica:** a panorâmica vem do `AudioStreamPlayer3D`. Volume e filtros são calculados aqui, porque o cone de emissão do Godot não atenua com a atenuação desligada. O tiro cai até 10 dB quando o ouvinte está atrás da arma (fora de 60° da direção do tiro).
- **Oclusão:** cada parede entre a arma e a câmera (até duas) baixa 7 dB e abafa os agudos.
- **Eco (reverberação por ambiente):** perfis com `AudioEffectReverb` (aberto, floresta, casa, corredor e galpão). A cauda de cada lugar é o eco do jogo, sem cópia do tiro (ver *Eco*). O perfil sai da geometria do lugar em cada tiro (`Eco.analisar_ambiente`), não de uma área pintada no mapa. Cada um só liga enquanto há tiro ali, e desliga 3 s depois.
- **Saturação do microfone:** um tiro a menos de 5 m satura o microfone: um compressor (limiar −6 dB, razão até 5:1) e uma distorção leve (até 0,10 de drive). A distorção foi reduzida de 0,45 para 0,10 porque, com o volume novo, ela achatava o tiro próprio. O efeito cai a 37% em 0,45 s e some em cerca de 2 s. Nunca fica permanente.
- **Vozes:** 24 no computador, 10 no Android (qualidade "baixa"). Quando faltam vozes, um tiro mais forte e mais perto toma a voz de um som menos importante. Tiro além do alcance da arma ou abaixo de −60 dB não toca.
- **Variações:** duas gravações por camada, sem repetir a última; ±2% de tom e ±1 dB por camada.
- **Multiplayer (só desenho, sem rede):** o id do tiro impede tocar o mesmo tiro duas vezes. Em rede, só o evento viajaria, e cada cliente tocaria o som com as gravações locais. Nenhum arquivo de áudio é transmitido.
- **Predefinições:** `PREDEFINIDOS` em `scripts/acustica.gd` muda o que o padrão diz. `seco` (o padrão) deixa os tiros 4 dB mais altos (o ganho geral vai de 6 para 10 dB), o eco em 35% da parte molhada e a cauda 4 dB mais baixa: o tiro sai mais seco, e a cauda, com o mesmo volume de antes, fica menor em relação à explosão. `atual` é o som de antes destas mudanças. Para voltar a ele, troque `PREDEFINIDO_ATIVO` por `"atual"` (não há botão no jogo para isso).
- **Ajustes:** `AJUSTES_PADRAO` em `scripts/acustica.gd` (ganho, distância de referência, piso audível, graves, saturação, reverberação, cauda, oclusão, panorâmica, direção). Por arma, `CAMADAS_TIRO` em `scripts/sons.gd` (potência, alcance e ganho de cada camada).
- **Debug:** F3 mostra as vozes, a distância, o volume, os cortes, o perfil, as paredes e a saturação do último tiro.

**Medido** por `tests/teste_acustica.gd`, que grava a mistura do próprio Godot. Na parte de medição, a cauda do eco fica desligada (`reverb_escala` 0), para medir só o tiro direto; o eco tem teste próprio. Na última rodada, com o `seco`: de 9 m para 15 m o tiro caiu 5,7 dB (previsto 4,4 dB, tolerância de 2 dB); quem está na frente da arma ouviu 11,8 dB a mais que quem está atrás; uma parede no meio abafou o tiro em 8,0 dB e tirou os agudos (brilho de 0,054 para 0,022); a panorâmica chegou a 6,4 dB entre os ouvidos; o brilho a 100 m ficou em 1% do de 7 m; o tiro à queima-roupa teve pico de 0,58, sem clipe. Essas medições variam cerca de 1 dB de uma rodada para outra. Custo de atualizar as vozes: 104 a 145 µs por quadro com 24 vozes (duas medições no computador de desenvolvimento). No celular nada disso foi medido.

### Eco

O eco é a cauda de reverberação do lugar: um perfil de `AudioEffectReverb` por ambiente (ver *Som dos disparos*). O tiro não se repete. Nenhuma explosão é tocada de novo, nem por parede, teto ou arbusto, e é a geometria do lugar que escolhe a cauda.

- **Lugar pela geometria:** `Eco.analisar_ambiente` lança oito raios horizontais de 40 m e um para cima (25 m). Corredor: duas paredes laterais a até 4,5 m e um trecho livre de 12 m ou mais no mesmo eixo. Casa: teto, e média das paredes até 7 m. Galpão: teto, e média acima de 7 m. Floresta: 12 arbustos ou mais a menos de 8 m. Sem nada disso, aberto.
- **Ajuste:** `reverb_escala` em `AJUSTES_PADRAO` multiplica a parte molhada de todos os perfis (0 tira a cauda; 1 é o som de antes; o padrão `seco` usa 0,35). `ajustar("reverb_escala", valor)` vale na hora.

**Medido** por `tests/teste_eco.gd`, no mix do Master, com o mesmo tiro (mesma distância e direção) em cada lugar. Sem reverb, o que sobra do tiro em casa, no galpão, no corredor e na floresta, comparado ao campo aberto, fica entre −51 e −58 dB: nenhuma cópia. A cauda do galpão (de 100 a 300 ms depois do tiro) fica 8,7 dB acima da casa e 25 dB acima do campo; de 600 a 1000 ms, fica 13 dB acima da casa. Com `reverb_escala` 0,5, a cauda do galpão cai 5,9 dB. O teste mede o sinal, não o peso do eco comparado a um ouvido: isso ainda precisa de ouvido.

## Testes

```
GODOT=/caminho/do/godot bash tests/rodar_testes.sh
```

Roda vinte testes headless: armas, a troca de arma (os modelos prontos, a ida e volta e a SCAR pega antes do pré-carregamento), som, combate, câmera corporal (com as bordas que reagem ao corpo e o campo de visão da lente), a partida inteira com bots, o modo livre (sem bots), os controles de toque, o HUD editável (layout, âncoras, painel, editor e toques), o realismo (sons, passos, lajes de superfície, balanço e lente), a mira (giro direto da câmera, laser, lente e ambiente), o coice da arma (tiro único, rajada e giro para os lados), o som dos disparos (curvas, vozes, perfis, oclusão, saturação, as predefinições e medições do áudio mixado, com a chuva calada), o eco dos tiros (lugares, cópias do tiro e a cauda de cada lugar, medidas no mix), os projéteis (queda, mira, clarão, rastro e a janela de vidro, que quebra e deixa a bala passar), os braços do soco e o soldado do jogador (peças, juntas e o interruptor `USAR_SOLDADO`). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

## Assets e créditos

Salvo onde a linha diz outra licença, tudo abaixo é **CC0** (domínio público). Onde a licença é própria ou ainda não foi verificada, a linha diz isso.

**Armas (modelos)**

| Asset | Fonte | Usado para |
|---|---|---|
| `pistola_fp.glb`: esqueleto, animações e arma com textura do pacote *FPS Character Animation Pack Pistol* (Cristian David Duque Camacho) | **CC-BY 4.0** (crédito obrigatório, abaixo) | a pistola na mão (`assets/modelos/pistola/`, ver `LICENCA.md`), com os braços do SCAR-H (`FPS_Hands`, licença não verificada) |
| `FP_ScarH.fbx`, com as texturas `ScarH_*` e `FPS_Hands_*` (arquivo enviado pelo usuário) | **licença não verificada** | o SCAR-H na mão, com os braços em primeira pessoa e as animações do próprio modelo (`assets/modelos/scar/`). As texturas são comprimidas na importação (4K mantido; ETC2 no celular), então carregam sem decodificar PNG |
| `bracos_soco.glb`: esqueleto e clipes de guarda e de soco do pacote *PSX First Person Arms* (autor e licença não verificados), com a malha `FPS_Hands` amarrada a ele; o clipe do andar é feito pelo script | **licença não verificada** | os braços do soco (`assets/modelos/bracos/`, ver `LICENCA.md`) |

**Pistola (CC-BY 4.0, Sketchfab)**

- *FPS Character Animation Pack Pistol*, de Cristian David Duque Camacho ([perfil](https://sketchfab.com/DuqueCD7)), no [Sketchfab](https://sketchfab.com/3d-models/fps-character-animation-pack-pistol-e2815a5bea3a4e3895b3c29a2586e671), licença [CC-BY 4.0](http://creativecommons.org/licenses/by/4.0/). Usado em `assets/modelos/pistola/pistola_fp.glb`, com as mudanças listadas em `assets/modelos/pistola/LICENCA.md`: saíram as malhas de corpo do pacote, e os braços são os do SCAR-H.

**Braços do soco (PSX First Person Arms, licença não verificada)**

- *PSX First Person Arms*: o esqueleto e os clipes de guarda e de soco de `assets/modelos/bracos/bracos_soco.glb` vêm do arquivo enviado pelo usuário. O autor e a licença não foram verificados (o arquivo não traz essa informação), e a imagem `arms_01.png` do pacote não é usada. Antes de distribuir o jogo, conferir a origem e a licença. Ver `assets/modelos/bracos/LICENCA.md`.

**Soldado (CC-BY 4.0, Sketchfab)**

- *Soldier Full Tactical Gear*, de DanlyVostok ([perfil](https://sketchfab.com/1799danly)), no [Sketchfab](https://sketchfab.com/3d-models/soldier-full-tactical-gear-850593a8c7114c188395ba1849a66eb9), licença [CC-BY 4.0](http://creativecommons.org/licenses/by/4.0/). Usado em `assets/modelos/soldado/`, com as mudanças listadas em `assets/modelos/soldado/LICENCA.md`: o modelo foi cortado nos braços e na parte de baixo do corpo.

**Sons (gravações em OGG, em `assets/sons/`)**

| Sons | Fonte | Usado para |
|---|---|---|
| tiro da pistola: arquivo enviado pelo usuário (`dragon-studio-gunshot-504030.mp3`), cortado no estalo, mono, 44,1 kHz, RMS −30 dBFS | **licença não verificada** (não é CC0 comprovado) | tiro da pistola, nas duas versões (perto e distante) e nas camadas |
| tiro de AK-47 (usado pelo SCAR-H): arquivo enviado pelo usuário (`db07675a-mg_single_near_01.wav`), cortado no disparo e em 1,315 s (a gravação tinha um segundo estouro em 1,32 s, depois do tiro), mono, 44,1 kHz, RMS −27 dBFS, com o grave (abaixo de 260 Hz, 350 ms) da gravação antiga do AK somado | **licença não verificada** (arquivo do usuário); o grave é da gravação antiga, The Free Firearm Sound Library, OpenGameArt | tiro do SCAR-H (a gravação do AK-47), nas duas versões (perto e distante) e nas camadas |
| cápsula de cartucho quicando no chão: arquivo enviado pelo usuário (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), quatro trechos de 1 s (`tiros/capsulas/`), mono, 44,1 kHz, RMS −30 dBFS | **licença não verificada** (arquivo do usuário, de Freesound; a licença depende do autor) | queda da cápsula da pistola, 0,33 s depois do tiro |
| carregador de pistola, carregador de fuzil, ferrolho (cock de espingarda) | pacotes de recarga, OpenGameArt | recargas e ferrolho do SCAR-H |
| passos em concreto | pacotes de passos, OpenGameArt (Fantozzi, DifferentSteps) | passos |
| estalo, corpo e cauda dos disparos (derivados dos dois tiros de cada arma, por filtros, com `tools/gerar_camadas_tiros.py`) | os tiros acima | camadas dos disparos (`assets/sons/tiros/camadas/`) |

**Eco (pesquisa, sem arquivo de terceiros)**

O eco não usa som de terceiros: é a reverberação de cada lugar (ver *Som dos disparos*). Antes de decidir, procurei respostas ao impulso (IR, o som de uma sala medido com um tiro ou uma varredura) com licença CC0 para campo, floresta, casa, galpão e corredor. Não achei um pacote CC0 que cobrisse os cinco, e nenhum arquivo foi baixado. Candidatos vistos, com a licença como aparece em cada página (conferir antes de usar):

- pasta de IRs de salas, ligada ao KVR no Dropbox, rotulada como CC0;
- IR de um salão grande no Freesound, rotulado como CC0;
- IRs de galpão da Audio Ease, sem licença mostrada;
- *Sonic Palimpsest*, projeto da Universidade de Kent, licença não verificada;
- sets comerciais (Sound Ideas, asoundeffect, BOOM), vendidos com licença própria;
- OpenAIR, com a licença de cada IR no download, não verificada.

## Ainda falta

- **Desfoque só da câmera:** os bots e outros objetos que se mexem sozinhos não borram. O desfoque vem do movimento da câmera; para borrar cada objeto seria preciso um buffer de vetores de movimento.
- **Som de vidro quebrando:** não há. A janela quebra só com o som do disparo.
- **Brechas da janela:** a janela da versão anterior deixava a bala passar pelas barras entre os painéis, porque foi assim que entendi o pedido. Esse código saiu do projeto e continua no histórico do git. Se a próxima casa tiver janela, falta decidir se as barras são brechas ou sólidas.
- **Modelo do SCAR-H e braços em primeira pessoa:** são o `FP_ScarH.fbx` enviado pelo usuário e os `FPS_Hands` dele, com as texturas. A licença deles não foi verificada e precisa ser conferida antes de distribuir o jogo; os braços da pistola são esses mesmos. O resto da pistola (esqueleto, animações e arma) é do pacote CC-BY 4.0, que exige crédito (ver *Assets e créditos*).
- **Braços do soco:** o esqueleto e os clipes vêm do pacote *PSX First Person Arms* enviado pelo usuário, com autor e licença não verificados; a malha dos braços é a `FPS_Hands` do SCAR-H, como nas outras armas. Conferir antes de distribuir o jogo.
- **Som da pistola:** o tiro é o arquivo que o usuário enviou (`dragon-studio-gunshot-504030.mp3`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. Só há uma gravação, então as duas versões da pistola e as camadas são iguais (não há variação entre tiros).
- **Mão, arma e rasto no aparelho:** a luz da mão e da arma e o rasto foram medidos numa renderização por software (Xvfb, lavapipe), não num celular. Falta conferir no aparelho se a mão ficou clara o bastante e se o rasto aparece sem perder a leitura do laser.
- **AK e SCAR com animações CC0 (não feito):** o SCAR-H segue com o clipe `Dragunov_FP_Rig` do próprio arquivo, e não achei SCAR com animação CC0 verificada. Para o AK, o pacote *Low Poly Animated Guns* (Quaternius, CC0) tem um rifle com os clipes `FireWBullet`, `FireWOBullet` e `Reload`, mas o jogo não tem AK como arma e esse modelo não tem osso de braço, então os braços em primeira pessoa não se prendem a ele. Falta decidir se ele entra como arma nova e como os braços são presos.
- **Balas simplificadas:** a bala não atravessa parede, não ricocheteia, não sofre vento e usa um coeficiente de arrasto fixo por regime (som ou não), não um valor medido por calibre. O som do disparo não espera a bala (o estalo do supersônico não existe). Na tela, a bala anda até 12 m a cada quadro com o SCAR-H, então a cabeça dela salta de quadro em quadro. O rasto liga esses pontos desde a boca do cano, então a direção aparece, mas o movimento só fica contínuo se `ESCALA_TEMPO` for reduzido.
- **Som do SCAR-H (gravação do AK-47):** o tiro é o arquivo que o usuário enviou (`db07675a-mg_single_near_01.wav`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. O arquivo quase não tem grave (abaixo de 150 Hz, menos de 1% da energia), então o grave dos primeiros 350 ms foi somado da gravação antiga do AK; sem ele, a camada `corpo` cai cerca de 20 dB. As duas versões são iguais, como na pistola.
- **Som da cápsula:** os quatro trechos vêm do arquivo que o usuário enviou (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), não de um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. A cápsula cai do lado direito da arma, 1 m, 0,33 s depois do tiro da pistola; o SCAR-H não tem cápsula agendada.
- **Ciclo do fuzil:** o ferrolho do SCAR-H é um cock de espingarda, como substituto.
- **Drywall e placas OSB com janela:** pedido, mas não encontrei modelo CC0 dessas peças. A Poly Haven não tem; CGTrader, TurboSquid e Fab vendem com licença própria ou paga. Não há drywall de verdade nem placa OSB com janela no jogo.
- **Pistola, possível segundo estouro:** a gravação da 9 mm tem picos parecidos entre 0,04 e 0,36 s (de −18 a −22 dB), que podem ser um segundo estouro como o do SCAR-H. Não foi cortada: confira ao ouvido antes.
- **Multiplayer.** Não há código de rede. O som dos disparos já está pensado para ele (ver *Som dos disparos*): o que viajaria pela rede é o evento do tiro, nunca o áudio.
- **Armas do pedido de áudio:** o pedido citava M4, UMP, UZI, Magnum, Desert Eagle, espingardas e sniper, e um modo Battle Royale. Nada disso existe neste projeto, que tem a pistola e o SCAR-H. Cada arma nova é uma entrada em `CAMADAS_TIRO`, mas precisa das próprias gravações.
- **Variação e camadas do som:** duas gravações por arma, então a variação é limitada. Estalo, corpo e cauda são derivados por filtro das mesmas gravações, não gravados à parte. Falta a camada mecânica (ação do ferrolho ou da corrediça). A cauda da 9 mm é fraca e fica perto do ruído de fundo.
- **Perfis de acústica:** o perfil galpão é conferido numa sala de teste, não num mapa; casa e corredor existem em `PERFIS`, mas só aparecem nos testes.
- **Personagem completo:** os bots são a cápsula de teste (`CapsuleMesh` em `scripts/combatente.gd`). O personagem completo que o usuário vai enviar ainda não entrou, então não há animação de andar, agachar ou tiro para ele. As armas tocam os próprios clipes (ver *Armas*). O SCAR-H tem outros dois clipes no arquivo, que não são usados: `L96_Weapon_Rig` (um quadro só, pose de outro fuzil) e `PoseLib` (0,38 s, uma biblioteca de poses). A pistola usa um clipe só, `Pistola`, de 3,29 s: a recarga (`Reload`, até 2,708 s) e o disparo (`Fire`, a partir de 2,709 s) em sequência, com o repouso no começo do disparo. Os outros clipes do pacote (andar, correr, mirar...) ficam no arquivo sem uso.
- **Teste em celular de verdade:** os controles de toque e o realismo são testados headless, com toques simulados e capturas de tela. O editor do HUD também foi testado só com toques simulados; o APK ainda precisa ser instalado e jogado num aparelho; a lente, o balanço, as animações das armas, o desfoque de movimento e o som dos disparos não foram avaliados num celular.
- **Mira no peito:** a pistola e o SCAR-H têm cada um o seu `mira` em `MODELOS_ARMA` (pistola `(-0.0661, -0.0001, -0.30)`, SCAR-H `(0, -0.17, -0.36)`): com elas, a boca do cano da pistola (com a alça logo acima) e a objetiva do SCAR-H ficam sobre o ponto do laser, no centro da tela. O zoom é leve (`FOV_NORMAL` 88 para `FOV_MIRA` 77, ver *Campo de visão*). Essas posições foram ajustadas em capturas de tela de uma renderização por software (Xvfb), não num aparelho nem com um jogador olhando pela câmera: a conferência com o olho e no celular ainda falta. A boca do cano (`ponta`) da pistola foi medida na renderização, com vistas laterais e de cima em projeção ortográfica (sem ambiguidade de profundidade): é a ponta visível do cano, e o laser e o clarão saem dela. Na mira, a boca cai em (640, 360), o centro da tela.
- **Eco:** é a reverberação de cada lugar (`AudioEffectReverb`), não uma resposta ao impulso medida. Não há reflexões de tempo certo, então o corredor e o galpão têm uma cauda lisa, sem o eco distinto de uma parede que devolve o som. O eco ainda não foi ouvido por uma pessoa: as medições são do sinal mixado, não de um ouvido.
- **Ícone do app:** usa o padrão do Godot.

## Onde mexer

- `scripts/arma.gd`: números das armas (`CATALOGO`: dano, cadência, precisão, pente, preço); `em_rajada()` diz se o próximo tiro é de rajada.
- `scripts/partida.gd`: regras de rodada, prêmios e compra (`ITENS_COMPRA`: SCAR-H e colete). Sem adversários (modo livre), a rodada começa ao vivo, não tem relógio e acaba quando o jogador morre (`tem_adversarios()`, `compra_aberta()`). Os nascimentos vêm de `definir_nascimentos()`; sem eles, `_nascimento()` põe o azul a oeste e o laranja a leste.
- `scripts/bot.gd`: visão, reação e tiro dos bots (as balas são lançadas com `Projeteis.lancar`).
- `scripts/jogador.gd`: passos, balanço, pouso e o modelo na mão (`MODELOS_ARMA`: cena, giro, deslocamento, ponta do cano, tamanho do clarão, clipe e os pontos de repouso, disparo e recarga); o clarão do tiro (`TEMPO_CLARAO`), o laser (`_atualizar_laser()`), a arma apontada para o centro da tela (`_convergencia()`) e o coice (`_coice`). A luz que ilumina a mão e a arma fica em `_luz_mao` (`ENERGIA_LUZ_MAO`, `ALCANCE_LUZ_MAO`, camada `CAMADA_ARMA`).
- `scripts/projetil.gd`: uma bala em voo (gravidade, arrasto, passo com raio). `scripts/projeteis.gd`: o gerenciador das balas (rastro com `PONTOS_RASTO`, `LARGURA_RASTO` e `ESPESSURA_MINIMA`, dano, poeira e `ESCALA_TEMPO`). `scripts/balistica.gd`: constantes do ar, ponto de mira (o centro da tela) e a simulação completa usada pelo laser e pelos testes.
- `scripts/coice.gd`: o coice da arma, com o tiro único e a rajada como posições-chave no tempo (`tiro()`, `avancar()`, `repor()`), e o `pulso`, que diz quanto do tiro está no pico e comanda o clipe de disparo.
- Sem mapa no código: `mapa.gd` e `iluminacao.gd` saíram com a garagem. Um mapa novo passa os nascimentos a `Partida.definir_nascimentos()`, os pontos de patrulha aos bots (`pontos_patrulha`) e monta a malha de navegação deles.
- `scripts/principal.gd`: `_montar_ambiente()` monta só o ambiente: fundo, luz do ambiente, tonemap, exposição e contraste (sem sol, céu, névoa nem chuva).
- `scripts/vidro.gd`: a vidraça que quebra (o cenário atual não tem janela).
- `scripts/sons.gd`: escolhe os arquivos de som (`PASSOS`, só o concreto, para os passos; funções `tiro_9mm()`, `tiro_ak47()`, `recarga_pistola()`, `recarga_fuzil()` e `ferrolho()`) as camadas de cada tiro (`CAMADAS_TIRO`) e a cápsula que cai depois da pistola (`CAPSULA`, agendada em `scripts/acustica.gd`).
- `scripts/acustica.gd`: o som dos disparos. `AJUSTES_PADRAO` (volume, graves, saturação, reverberação, cauda, oclusão, panorâmica e direção) e `PREDEFINIDOS` (as predefinições do som: `seco`, o padrão, e `atual`), `QUALIDADES` (vozes e alcance da cauda por qualidade) e `PERFIS` (a reverberação de cada ambiente, que é o eco). `scripts/eco.gd`: a geometria do lugar (`analisar_ambiente()`).
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro, inclusive o olho de peixe e as bordas). `scripts/bordas_dinamicas.gd` diz quanto as bordas escurecem a cada quadro (parado, andando, correndo e pouso). `scripts/camera_animacao.gd` tem o que se mexe com o tempo (REC, nome, ID, relógio e bateria); `scripts/camera_desenho.gd` desenha a moldura, o ponto do REC, o aviso e a bateria.
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular. Posição e tamanho vêm do `LayoutHud`.
- `scripts/layout_hud.gd`: o layout do HUD no celular. Cada bloco e botão tem âncora (esquerda, meio ou direita; topo, meio ou base), deslocamento e escala, e é salvo em `user://layout_hud.cfg`. `PADRAO` é o layout de fábrica.
- `scripts/editor_hud.gd`: o editor (arrastar, escala, salvar, cancelar e padrão). `scripts/ajustes_hud.gd`: o botão AJUSTES e o painel.

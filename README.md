# BodyCam

Tiro em primeira pessoa, com a visão de uma câmera corporal (bodycam): REC, nome e ID da câmera, data e hora com o fuso, bateria, moldura escura de GoPro, granulado, vinheta e lente olho de peixe na tela. Feito em Godot 4.6, para Android e desktop.

**Estado:** protótipo jogável sozinho, no modo livre: o jogador anda pelo mapa, compra (SCAR-H e colete) e tira a rodada até morrer. Os bots estão desligados (`com_bots` em `scripts/principal.gd`); as partidas por time continuam no código e os testes as usam. Três armas (pistola, SCAR-H e soco) e colete. Ainda não tem multiplayer. O mapa é uma garagem subterrânea (ver *O cenário*).

## Como abrir e jogar

1. Abra a pasta no Godot 4.6 e aperte F5 (cena principal: `scenes/principal.tscn`).
2. Controles: W A S D andar, Shift correr, Ctrl agachar, Espaço pular, botão esquerdo atirar, botão direito mirar, R recarregar, B abre a compra (1 compra o SCAR-H, 2 compra o colete), Esc solta o mouse.
3. No modo livre (sem bots), a rodada começa ao vivo e não tem relógio (o HUD mostra `--:--`): ela acaba quando você morre, e a próxima começa logo, com a compra aberta. Com os bots ligados (`com_bots = true`), as regras são as de time contra time: na fase de compra você fica parado; na rodada ao vivo, o time que sobrar vence; se o tempo acabar com os dois times vivos, vence o Azul (defesa).

### Armas

- **Pistola** (9 mm, semiautomática, pente de 17): a arma inicial de todo mundo. O modelo é o pacote *FPS Character Animation Pack Pistol* (CC-BY 4.0, ver *Assets e créditos*): o esqueleto, o clipe de recarga e disparo e a arma com a textura do próprio pacote. Os braços em primeira pessoa são os mesmos do SCAR-H (`FPS_Hands`), amarrados ao esqueleto do pacote.
- **SCAR-H** (automático, pente de 30): compra na fase de compra, ou pega no cinturão a qualquer hora da rodada (grátis por enquanto: preço 0 no `CATALOGO`; o preço antigo era $2700), com os números do antigo AK-47 (dano, cadência e balística de 7,62 × 39 a 715 m/s). A balística real do SCAR-H é 7,62 × 51; trocar é mudar os números no `CATALOGO` de `scripts/arma.gd`. O modelo é o `FP_ScarH.fbx` enviado pelo usuário, com as texturas `ScarH_*` e os braços em primeira pessoa (`FPS_Hands_*`). Só o jogador vê os braços; para os outros jogadores, o personagem completo ainda não entrou (ver *Ainda falta*).

Cada arma troca de modelo na mão, e cada modelo toca os próprios clipes de animação (repouso, disparo e recarga): `MODELOS_ARMA` em `scripts/jogador.gd`.

### Movimento e câmera

- **Passos:** a cada passo, um som de concreto (o único piso do mapa, a garagem), em volume baixo (andando, entre −26 e −20 dB; ao pousar, −18 dB). Agachado ou mirando, os passos são curtos e táticos. Andando, passos normais. Correndo, passadas longas com balanço forte e leve rolagem da câmera e campo de visão um pouco mais aberto.
- **Pouso:** cair de uma altura afunda a câmera e toca um baque.
- **Soco** (corpo a corpo, sem munição): a mão que todo combatente tem, no cinturão (ver *No celular*). Um soco por aperto do botão ATIRAR, com dano 35, cadência de 0,45 s e alcance de 1,3 m (centro a centro), e não atravessa parede. Os braços são os do SCAR-H e da pistola (`FPS_Hands`), amarrados ao esqueleto do pacote *PSX First Person Arms* (`assets/modelos/bracos/bracos_soco.glb`, ver *Assets e créditos*): o punho fechado parado, o andar sem arma (no ritmo dos passos) e um soco por aperto, alternando o braço esquerdo e o direito. O soco ainda não tem som.
- **Corpo do soldado** (modelo da Sketchfab, CC-BY 4.0): o corpo do jogador é o soldado do modelo *Soldier Full Tactical Gear*. As mangas e as luvas dele substituem os braços de cada arma (cada arma segue com o próprio esqueleto e as próprias animações), e a parte de baixo do corpo, da cintura para baixo, aparece ao olhar para baixo. Para voltar ao que havia antes, `USAR_SOLDADO = false` em `scripts/jogador.gd`.
- **Recarga:** a pistola e o SCAR-H têm o som do próprio carregador; o SCAR-H fecha o ferrolho depois de carregar. A recarga é a animação do próprio modelo: o clipe percorre a recarga no tempo de cada arma (`Arma.progresso_recarga`; os pontos `recarga` em `MODELOS_ARMA` marcam em que parte do clipe fica cada etapa). Ao terminar, a pose volta à de segurar em 0,2 s (`RETORNO_RECARGA`), sem salto.
- **Desfoque de movimento:** a imagem borra conforme a câmera se mexe: virar, andar, correr, saltar, cair e o balanço do corpo. A cada quadro, `scripts/desfoque_movimento.gd` mede o giro e o deslocamento da câmera do jogador e converte isso no quanto a imagem anda durante uma exposição de 1/30 s (câmera de pouca luz). O filtro (`shaders/bodycam.gdshader`) esfrega a imagem nessa direção, com oito amostras por pixel. Parado, a imagem fica nítida. Nas laterais o desfoque é maior (até o dobro na borda, uniforme `desfoque_laterais`), como numa lente grande-angular: no terço central da tela ele fica como antes.
- **Lente:** a tela é curvada como uma GoPro (olho de peixe). O valor está no shader `shaders/bodycam.gdshader` (`fisheye`, padrão 0,35). A conta é dividida pelo que a lente faz no canto, então a imagem cobre a tela toda, sem faixa preta nas laterais (antes, 25% da tela caía fora da cena). O preço: o centro fica cerca de 1,3 vez mais aproximado do que antes.
- **Imagem:** as quatro bordas da tela escurecem (`bordas` no shader, padrão 0,5, numa faixa de 16% da altura; para tirar, `bordas = 0`), e a vinheta escurece mais os cantos (`vinheta` no shader, padrão 0,75; para tirar, `vinheta = 0`). Há também franjas de cor nas bordas (aberração cromática) e contraste alto. A garagem é escura: sem sol nem céu, com luz do ambiente 0,85, exposição 1,0, contraste 1,1 e saturação 0,95, com tonemap ACES (`_montar_ambiente()` em `scripts/principal.gd`). A luz vem dos focos das faixas do teto e da luz do ambiente (ver *O cenário*).

### Mira

- **Mira:** o mouse gira a câmera direto, sem zona morta e sem volta ao centro. A arma balança com o movimento. O laser sai da boca do cano e é a única mira: acompanha o coice (a marca sobe e gira junto com a arma), mas não o balanço nem o tremor da câmera. Não há cruz na tela: só o ponto vermelho do laser, onde a bala cai.
- **Mirar (botão direito):** não há luneta. A arma sobe até o peito, com um zoom leve. O laser é a mira: ele sai do cano, vai para o centro da tela e mostra, com um ponto vermelho no mundo, onde a bala acerta, já com a queda e o arrasto da trajetória real. Sem mirar, o laser continua ligado.

### Balas e tiros

- **Bala de verdade:** cada tiro lança um projétil (`scripts/projetil.gd`, gerenciado por `scripts/projeteis.gd`). A 9 mm sai a 350 m/s e o 7,62 × 39 a 715 m/s, com massa, calibre e arrasto do ar (`Arma.CATALOGO`). A bala cai com a gravidade e perde velocidade no ar; o coeficiente de arrasto é maior depois do som. Ela anda a cada quadro de física e checa com um raio o trecho entre a posição anterior e a nova, então não atravessa parede nem combatente de uma vez.
- **Onde a bala passa:** a bala sai da boca real do cano, no eixo real da mira, que aponta para o centro da tela (é o laser). Esse eixo vem do olhar e da posição real do braço: o balanço, o coice, o tremor da câmera e a pose da recarga são só visuais e não mudam a bala. A dispersão só desvia um pouco. O laser mostra por onde ela cai, com a queda e o arrasto. Durante o coice a marca sobe com o cano, mas a bala sai no eixo de antes do tiro. No teste, a 12 m a bala ficou a 5 mm do ponto do laser; a 100 m, a 9 mm cai uns 0,45 m.
- **Clarão:** cada tiro acende um clarão na boca do cano (um quad com textura desenhada em código, aditivo, e uma luz) por 0,06 s. O clarão muda de giro e de tamanho a cada tiro.
- **Coice:** o coice é visual: a arma sobe e gira na tela, a câmera não se mexe, e a bala não muda de direção por causa dele. O tiro único (o primeiro de um aperto do gatilho) faz o cano subir 3° e a coronha recuar 2 cm, e volta à posição de tiro em 0,16 s. Na rajada (os tiros seguintes, enquanto o gatilho está apertado, no SCAR-H, que é automático), o cano sobe 1,5° a cada tiro, afunda 0,5° abaixo da posição de tiro e volta em 0,135 s. Cada tiro também gira a arma 1° para um lado e a inclina 0,75° para o mesmo lado, alternando o lado a cada tiro. Soltar o gatilho faz o próximo tiro ser único de novo. A pistola é semiautomática, então só dá tiro único. O laser acompanha o coice: a boca e a marca vão junto com o cano, e voltam com ele. A bala não: ela sai no eixo real, sem o coice. Por isso, na rajada, a marca sobe a cada tiro enquanto as balas seguem o eixo real. O clipe de disparo do modelo segue o coice (o `pulso` de `scripts/coice.gd`): o gatilho e a culatra se movem junto com o tiro.
- **Rastro:** a bala aparece como uma faixa curta e brilhante, do tamanho de um trecho de voo (velocidade × 0,0025 s, entre 0,35 e 2 m). Quando ela bate na parede, solta uma rajada de poeira; contra um combatente, o dano e a marca de acerto da câmera corporal.
- **Velocidade real:** a bala cruza o mapa em uns 0,1 s (a 9 mm em cerca de 0,13 s até 40 m). Na tela ela aparece como um traço rápido. `ESCALA_TEMPO` em `scripts/projeteis.gd` deixa a bala mais lenta para ver, sem mudar a trajetória (o padrão é 1.0).
- **Bots:** desligados no jogo (`com_bots = false` em `scripts/principal.gd`). Quando ligados, atiram com as mesmas balas, então também chegam com queda e levam tempo para acertar.
- **Janelas:** a garagem não tem janela, mas o sistema fica no código. Cada janela tem vidro (`scripts/vidro.gd`), e a colisão dele são só as faces de vidro. A bala que bate no vidro o quebra: os cacos saem em partículas, o vidro some e a bala segue, perdendo 15% da velocidade.
### No celular

- Joystick no canto inferior esquerdo anda: quanto mais ele é empurrado, mais rápido, de andar até correr. Arrastar na metade direita da tela gira o olhar.
- Segurando ATIRAR, o mesmo dedo arrasta e mira: a arma continua disparando enquanto o olhar gira. No PC, o mouse faz o mesmo com o botão esquerdo pressionado.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, RECARGA e COMPRA. MIRAR liga a mira com um toque e desliga com o próximo. Com o menu de compra aberto, os itens aparecem à esquerda.
- **Cinturão de armas** (embaixo, no meio da tela): toque na pistola (esquerda), no SCAR-H (meio) ou no soco (direita) para pegar essa arma. Voltar a uma arma que já se tinha mantém o pente dela. O contador mostra pente / reserva (no soco, um traço), e a barra de baixo acende na arma na mão. Pegar a arma vale a qualquer hora da rodada; a compra do menu só na fase de compra. Os modelos das três armas são montados em segundo plano ao começar a partida (`_preparar_armas` em `scripts/jogador.gd`) e ficam escondidos até a arma ser pega: pegar uma arma é só mostrar o modelo, sem ler arquivo nem travar a tela. A arte é o mockup enviado pelo usuário (`assets/hud/arsenal_base.png`), sem o número e as barras, que o jogo desenha por cima.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- **Editar HUD:** o botão AJUSTES (canto superior esquerdo, logo abaixo do REC) abre um painel com EDITAR HUD, RESTAURAR HUD PADRÃO e FECHAR. No editor, arraste o REC, a câmera (nome, ID e relógio), o placar, o feed de mortes, a bateria, a vida, a munição, o cinturão de armas e cada botão (joystick incluído); os botões − e + mudam o tamanho do que está selecionado. SALVAR grava no aparelho (`user://layout_hud.cfg`); CANCELAR volta ao que estava antes. O X de acerto, a moldura e o menu de compra não são editáveis. Um layout salvo antes desta versão continua nos lugares antigos até tocar em RESTAURAR HUD PADRÃO.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet, pasta `tests/` fora do pacote).

## O cenário

A garagem é o mapa inteiro: uma garagem subterrânea (arquivo *Underground Garage Scene*, enviado pelo usuário) com uma sala de 46,9 × 53,7 m e o teto a cerca de 6,6 m. Não há nada fora das paredes. O OBJ é convertido por `tools/montar_garagem.py` (Blender em modo de fundo) para `assets/modelos/garagem/garagem.glb`, que sai em metros, com Y para cima, e é carregado por `scripts/mapa.gd`.

- **Peças e marcas:** o prefixo do nome de cada peça diz ao jogo o que ela faz. `colisao_` (17 peças: piso, paredes, colunas, pilha de pneus, escada e caixas) ganha colisão e entra na malha de navegação dos bots. `teto_` (2 lajes) tem colisão à parte, fora da malha: é o que o eco mede. `luz_` (20 faixas, na metade norte do modelo) são as lâmpadas do modelo; o código completa a grade com outras 92 (ver *Luz*), e cada lâmpada vira um foco de luz e um feixe visível (ver *Luz* e *Feixes*). As outras 91 são só visuais. Ao todo, o modelo tem 130 malhas e 724 mil triângulos.
- **Luz:** cada lâmpada do teto (a cerca de 4,4 m, com 3,07 m de comprimento) tem um foco `SpotLight3D` voltado para o piso, sem sombra (112 mapas de sombra pesariam no celular), com ângulo de 34°, alcance de 9 m e energia 4,5 (`scripts/iluminacao.gd`). A grade tem 112 lâmpadas: 8 colunas (as 4 do modelo, no centro, e mais 2 de cada lado, no passo de 5,5 m, até perto das paredes) por 14 fileiras de 3,86 m (as 5 do norte, do modelo, e as outras até a última, a uns 3,6 m da parede do sul). Ela é montada por `Mapa._completar_grade_de_luzes()`. O piso não recebe os focos: recebe a soma da luz de todas as lâmpadas por um mapa de luz pré-calculado (`Iluminacao.mapa_de_luz()`, aplicado em `Mapa._iluminar_piso()`), porque o motor limita quantas luzes uma malha recebe, e o piso é uma malha só. Não há sol, e no mapa não há luz fora das lâmpadas (o clarão do tiro é do jogador).
- **Feixes:** cada foco tem um feixe visível, um cone elíptico do tamanho do tubo (`shaders/feixe.gdshader`): mais forte perto da lâmpada, com borda macia, e apagando até o piso. A intensidade é baixa (0,03), para o feixe ser suave e não virar uma tenda de luz.
- **Piso:** o concreto do próprio modelo (a cor do material `wet_road` do GLB), polido: o shader `shaders/piso_garagem.gdshader` põe o especular no máximo, rugosidade 0,05 e um verniz (`CLEARCOAT`, 0,6) por cima, para o piso refletir o teto e as luzes. Há manchas, grãos e microrrelevo de ruído gerados em tempo de execução (`Iluminacao.textura_piso()`), e desgaste onde o verniz aparece mais fosco. A malha do GLB tem as normais viradas para baixo, então o shader fixa a normal para cima (sem isso, o reflexo caía para dentro do piso). O reflexo vem da sonda (ver *Reflexo no chão*).
- **Nascimentos:** azul na ala oeste (x = −18 m) e laranja na leste (x = +18 m), cinco de cada, de z = −21 a −13 m, sob a faixa de luz. Os dois times ficam a 36 m, e o caminho entre eles é a reta (o teste confere que não dá volta).
- **Patrulha dos bots:** 12 pontos (`pontos_patrulha`): o centro, as duas alas, o norte e o sul. A grade de lâmpadas cobre a sala toda, até as paredes, então o sul também tem luz.
- **Navegação:** a malha sai das colisões, com agente de 0,2 m de raio, 1,8 m de altura e degrau de 0,2 m; célula de 0,2 m na horizontal e 0,1 m na vertical.
- **Passos:** só o som de concreto. A garagem é o único piso; o campo (grama e cascalho) saiu.
- **Eco:** o lugar é galpão, medido no centro e nos nascimentos (ver *Eco*).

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

Roda vinte testes headless: armas, a troca de arma (os modelos prontos, a ida e volta e a SCAR pega antes do pré-carregamento), som, combate, câmera corporal, a partida inteira com bots, o modo livre (sem bots), os controles de toque, o HUD editável (layout, âncoras, painel, editor e toques), o realismo (sons, passos, lajes de superfície, balanço e lente), a mira (giro direto da câmera, laser, lente e ambiente), o coice da arma (tiro único, rajada e giro para os lados), o som dos disparos (curvas, vozes, perfis, oclusão, saturação, as predefinições e medições do áudio mixado, com a chuva calada), o eco dos tiros (lugares, cópias do tiro e a cauda de cada lugar, medidas no mix), os projéteis (queda, mira, clarão, rastro e a janela de vidro, que quebra e deixa a bala passar) os braços do soco e o soldado do jogador (peças, juntas e o interruptor `USAR_SOLDADO`), a garagem (o modelo e as marcas, a colisão de cada peça, as luzes sem sombra, os nascimentos sob o teto, a malha de navegação e a ausência do campo antigo) e a iluminação (os focos, os feixes e o piso). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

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

**Garagem (licença não verificada)**

- *Underground Garage Scene*, enviado pelo usuário (`f8a11be8-Underground_Garage_Scene.zip`). O OBJ veio sem o arquivo de materiais (MTL) e sem texturas, e o zip não traz autor nem licença. A malha virou `assets/modelos/garagem/garagem.glb` (com `tools/montar_garagem.py`), e as cores são as que o próprio script define. Antes de distribuir o jogo, conferir a origem e a licença.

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
- **Balas simplificadas:** a bala não atravessa parede, não ricocheteia, não sofre vento e usa um coeficiente de arrasto fixo por regime (som ou não), não um valor medido por calibre. O som do disparo não espera a bala (o estalo do supersônico não existe). Na tela, a bala anda até 12 m a cada quadro com o SCAR-H; por isso ela aparece como um traço que pula, não como um objeto contínuo, a menos que `ESCALA_TEMPO` seja reduzido.
- **Som do SCAR-H (gravação do AK-47):** o tiro é o arquivo que o usuário enviou (`db07675a-mg_single_near_01.wav`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. O arquivo quase não tem grave (abaixo de 150 Hz, menos de 1% da energia), então o grave dos primeiros 350 ms foi somado da gravação antiga do AK; sem ele, a camada `corpo` cai cerca de 20 dB. As duas versões são iguais, como na pistola.
- **Som da cápsula:** os quatro trechos vêm do arquivo que o usuário enviou (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), não de um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. A cápsula cai do lado direito da arma, 1 m, 0,33 s depois do tiro da pistola; o SCAR-H não tem cápsula agendada.
- **Ciclo do fuzil:** o ferrolho do SCAR-H é um cock de espingarda, como substituto.
- **Drywall e placas OSB com janela:** pedido, mas não encontrei modelo CC0 dessas peças. A Poly Haven não tem; CGTrader, TurboSquid e Fab vendem com licença própria ou paga. Não há drywall de verdade nem placa OSB com janela no jogo.
- **Reflexo no chão:** uma sonda de reflexo (`ReflectionProbe`) cobre a sala inteira, com a caixa da sala (box projection), e tira uma imagem dela no começo; o piso reflete o teto e as luzes por ela. O motor só põe o reflexo numa malha que cabe inteira dentro da caixa da sonda: com duas sondas pela metade, o piso (57 m de comprimento) não cabia em nenhuma e ficava sem reflexo (o teste de iluminação confere isso). As sondas só veem as malhas do mapa, não os personagens, e não se atualizam depois: um personagem ou um tiro não aparece nelas. A imagem tem 512 px por face (`rendering/reflections/reflection_atlas/reflection_size` no `project.godot`), e o filtro anisotrópico vai a 16x.
- **Pistola, possível segundo estouro:** a gravação da 9 mm tem picos parecidos entre 0,04 e 0,36 s (de −18 a −22 dB), que podem ser um segundo estouro como o do SCAR-H. Não foi cortada: confira ao ouvido antes.
- **Multiplayer.** Não há código de rede. O som dos disparos já está pensado para ele (ver *Som dos disparos*): o que viajaria pela rede é o evento do tiro, nunca o áudio.
- **Armas do pedido de áudio:** o pedido citava M4, UMP, UZI, Magnum, Desert Eagle, espingardas e sniper, e um modo Battle Royale. Nada disso existe neste projeto, que tem a pistola e o SCAR-H. Cada arma nova é uma entrada em `CAMADAS_TIRO`, mas precisa das próprias gravações.
- **Variação e camadas do som:** duas gravações por arma, então a variação é limitada. Estalo, corpo e cauda são derivados por filtro das mesmas gravações, não gravados à parte. Falta a camada mecânica (ação do ferrolho ou da corrediça). A cauda da 9 mm é fraca e fica perto do ruído de fundo.
- **Perfis de acústica:** o mapa é uma sala só. O teste confere o perfil galpão no centro e nos nascimentos; casa e corredor existem em `PERFIS`, mas só aparecem nos testes.
- **Personagem completo:** os bots são a cápsula de teste (`CapsuleMesh` em `scripts/combatente.gd`). O personagem completo que o usuário vai enviar ainda não entrou, então não há animação de andar, agachar ou tiro para ele. As armas tocam os próprios clipes (ver *Armas*). O SCAR-H tem outros dois clipes no arquivo, que não são usados: `L96_Weapon_Rig` (um quadro só, pose de outro fuzil) e `PoseLib` (0,38 s, uma biblioteca de poses). A pistola usa um clipe só, `Pistola`, de 3,29 s: a recarga (`Reload`, até 2,708 s) e o disparo (`Fire`, a partir de 2,709 s) em sequência, com o repouso no começo do disparo. Os outros clipes do pacote (andar, correr, mirar...) ficam no arquivo sem uso.
- **Teste em celular de verdade:** os controles de toque e o realismo são testados headless, com toques simulados e capturas de tela. O editor do HUD também foi testado só com toques simulados; o APK ainda precisa ser instalado e jogado num aparelho; a lente, o balanço, as animações das armas, o desfoque de movimento e o som dos disparos não foram avaliados num celular. A garagem (130 malhas, 724 mil triângulos e 20 luzes de cena) também não foi medida no aparelho.
- **Mira no peito:** a pistola e o SCAR-H têm cada um o seu `mira` em `MODELOS_ARMA` (pistola `(-0.0661, -0.0001, -0.30)`, SCAR-H `(0, -0.17, -0.36)`): com elas, a boca do cano da pistola (com a alça logo acima) e a objetiva do SCAR-H ficam sobre o ponto do laser, no centro da tela. O zoom é leve (`FOV_NORMAL` 72 para `FOV_MIRA` 62). Essas posições foram ajustadas em capturas de tela de uma renderização por software (Xvfb), não num aparelho nem com um jogador olhando pela câmera: a conferência com o olho e no celular ainda falta. A boca do cano (`ponta`) da pistola foi medida na renderização, com vistas laterais e de cima em projeção ortográfica (sem ambiguidade de profundidade): é a ponta visível do cano, e o laser e o clarão saem dela. Na mira, a boca cai em (640, 360), o centro da tela.
- **Eco:** é a reverberação de cada lugar (`AudioEffectReverb`), não uma resposta ao impulso medida. Não há reflexões de tempo certo, então o corredor e o galpão têm uma cauda lisa, sem o eco distinto de uma parede que devolve o som. O eco ainda não foi ouvido por uma pessoa: as medições são do sinal mixado, não de um ouvido.
- **Ícone do app:** usa o padrão do Godot.

## Onde mexer

- `scripts/arma.gd`: números das armas (`CATALOGO`: dano, cadência, precisão, pente, preço); `em_rajada()` diz se o próximo tiro é de rajada.
- `scripts/partida.gd`: regras de rodada, prêmios e compra (`ITENS_COMPRA`: SCAR-H e colete). Sem adversários (modo livre), a rodada começa ao vivo, não tem relógio e acaba quando o jogador morre (`tem_adversarios()`, `compra_aberta()`).
- `scripts/bot.gd`: visão, reação e tiro dos bots (as balas são lançadas com `Projeteis.lancar`).
- `scripts/jogador.gd`: passos, balanço, pouso e o modelo na mão (`MODELOS_ARMA`: cena, giro, deslocamento, ponta do cano, tamanho do clarão, clipe e os pontos de repouso, disparo e recarga); o clarão do tiro (`TEMPO_CLARAO`), o laser (`_atualizar_laser()`), a arma apontada para o centro da tela (`_convergencia()`) e o coice (`_coice`).
- `scripts/projetil.gd`: uma bala em voo (gravidade, arrasto, passo com raio). `scripts/projeteis.gd`: o gerenciador das balas (rastro, dano, poeira e `ESCALA_TEMPO`). `scripts/balistica.gd`: constantes do ar, ponto de mira (o centro da tela) e a simulação completa usada pelo laser e pelos testes.
- `scripts/coice.gd`: o coice da arma, com o tiro único e a rajada como posições-chave no tempo (`tiro()`, `avancar()`, `repor()`), e o `pulso`, que diz quanto do tiro está no pico e comanda o clipe de disparo.
- `scripts/mapa.gd`: a garagem. `construir()` carrega o `garagem.glb`, põe a colisão das peças `colisao_`, as lajes `teto_`, as luzes `luz_` (um foco e um feixe por lâmpada), a grade de lâmpadas (`_completar_grade_de_luzes()`), o verniz do piso (`_pintar_piso()`), o mapa de luz do piso (`_iluminar_piso()`), as sondas de reflexo (`_sondas_de_reflexo()`) e a malha de navegação; `nascimento_azul`, `nascimento_laranja` e `pontos_patrulha` ficam no topo da classe. `tools/montar_garagem.py` converte o OBJ.
- `scripts/iluminacao.gd`: a luz da garagem: os focos (`criar_spot()`) e os feixes (`criar_feixe()`), o material do piso (`material_piso()`), com as texturas de ruído de `textura_piso()`, e o mapa de luz das lâmpadas (`mapa_de_luz()`). As constantes do topo (`ANGULO_FOCO`, `ALCANCE_FOCO`, `ENERGIA_FOCO`, `INTENSIDADE_FEIXE`, `ABERTURA`) são os números para ajustar. Os shaders são `shaders/piso_garagem.gdshader` (o verniz do piso) e `shaders/feixe.gdshader`. Os parâmetros do piso (`especular`, `rugosidade_concreto`, `verniz`, `rugosidade_verniz`, `escala_detalhe`, `forca_normal`, `forca_luz` etc.) estão no topo de `shaders/piso_garagem.gdshader`.
- `scripts/principal.gd`: `_montar_ambiente()` monta só o ambiente: fundo, luz do ambiente, tonemap, exposição e contraste (sem sol, céu, névoa nem chuva).
- `scripts/vidro.gd`: a vidraça que quebra (a garagem não tem janela).
- `scripts/sons.gd`: escolhe os arquivos de som (`PASSOS`, só o concreto, para os passos; funções `tiro_9mm()`, `tiro_ak47()`, `recarga_pistola()`, `recarga_fuzil()` e `ferrolho()`) as camadas de cada tiro (`CAMADAS_TIRO`) e a cápsula que cai depois da pistola (`CAPSULA`, agendada em `scripts/acustica.gd`).
- `scripts/acustica.gd`: o som dos disparos. `AJUSTES_PADRAO` (volume, graves, saturação, reverberação, cauda, oclusão, panorâmica e direção) e `PREDEFINIDOS` (as predefinições do som: `seco`, o padrão, e `atual`), `QUALIDADES` (vozes e alcance da cauda por qualidade) e `PERFIS` (a reverberação de cada ambiente, que é o eco). `scripts/eco.gd`: a geometria do lugar (`analisar_ambiente()`).
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro, inclusive o olho de peixe). `scripts/camera_animacao.gd` tem o que se mexe com o tempo (REC, nome, ID, relógio e bateria); `scripts/camera_desenho.gd` desenha a moldura, o ponto do REC, o aviso e a bateria.
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular. Posição e tamanho vêm do `LayoutHud`.
- `scripts/layout_hud.gd`: o layout do HUD no celular. Cada bloco e botão tem âncora (esquerda, meio ou direita; topo, meio ou base), deslocamento e escala, e é salvo em `user://layout_hud.cfg`. `PADRAO` é o layout de fábrica.
- `scripts/editor_hud.gd`: o editor (arrastar, escala, salvar, cancelar e padrão). `scripts/ajustes_hud.gd`: o botão AJUSTES e o painel.

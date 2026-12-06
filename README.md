# BodyCam

Tiro em primeira pessoa, com a visão de uma câmera corporal (bodycam): REC, nome e ID da câmera, data e hora com o fuso, bateria, moldura escura de GoPro, granulado, vinheta e lente olho de peixe na tela. Feito em Godot 4.6, para Android e desktop.

**Estado:** protótipo jogável sozinho, no modo livre: o jogador anda pelo mapa, compra (SCAR-H e colete) e tira a rodada até morrer. Os bots estão desligados (`com_bots` em `scripts/principal.gd`); as partidas por time continuam no código e os testes as usam. Três armas (pistola, SCAR-H e soco) e colete. Ainda não tem multiplayer.

## Como abrir e jogar

1. Abra a pasta no Godot 4.6 e aperte F5 (cena principal: `scenes/principal.tscn`).
2. Controles: W A S D andar, Shift correr, Ctrl agachar, Espaço pular, botão esquerdo atirar, botão direito mirar, R recarregar, B abre a compra (1 compra o SCAR-H, 2 compra o colete), Esc solta o mouse.
3. No modo livre (sem bots), a rodada começa ao vivo e não tem relógio (o HUD mostra `--:--`): ela acaba quando você morre, e a próxima começa logo, com a compra aberta. Com os bots ligados (`com_bots = true`), as regras são as de time contra time: na fase de compra você fica parado; na rodada ao vivo, o time que sobrar vence; se o tempo acabar com os dois times vivos, vence o Azul (defesa).

### Armas

- **Pistola** (9 mm, semiautomática, pente de 17): a arma inicial de todo mundo. O modelo é o pacote *FPS Character Animation Pack Pistol* (CC-BY 4.0, ver *Assets e créditos*): o esqueleto, o clipe de recarga e disparo e a arma com a textura do próprio pacote. Os braços em primeira pessoa são os mesmos do SCAR-H (`FPS_Hands`), amarrados ao esqueleto do pacote.
- **SCAR-H** (automático, pente de 30): compra na fase de compra, ou pega no cinturão a qualquer hora da rodada (grátis por enquanto: preço 0 no `CATALOGO`; o preço antigo era $2700), com os números do antigo AK-47 (dano, cadência e balística de 7,62 × 39 a 715 m/s). A balística real do SCAR-H é 7,62 × 51; trocar é mudar os números no `CATALOGO` de `scripts/arma.gd`. O modelo é o `FP_ScarH.fbx` enviado pelo usuário, com as texturas `ScarH_*` e os braços em primeira pessoa (`FPS_Hands_*`). Só o jogador vê os braços; para os outros jogadores, o personagem completo ainda não entrou (ver *Ainda falta*).

Cada arma troca de modelo na mão, e cada modelo toca os próprios clipes de animação (repouso, disparo e recarga): `MODELOS_ARMA` em `scripts/jogador.gd`.

### Movimento e câmera

- **Passos:** a cada passo, um som do piso sob o pé (concreto, grama ou cascalho), em volume baixo (andando, entre −20 e −14 dB; ao pousar, −12 dB). Agachado ou mirando, os passos são curtos e táticos. Andando, passos normais. Correndo, passadas longas com balanço forte e leve rolagem da câmera e campo de visão um pouco mais aberto.
- **Pouso:** cair de uma altura afunda a câmera e toca um baque.
- **Soco** (corpo a corpo, sem munição): a mão que todo combatente tem, no cinturão (ver *No celular*). Um soco por aperto do botão ATIRAR, com dano 35, cadência de 0,45 s e alcance de 1,3 m (centro a centro), e não atravessa parede. Os braços são os do SCAR-H e da pistola (`FPS_Hands`), amarrados ao esqueleto do pacote *PSX First Person Arms* (`assets/modelos/bracos/bracos_soco.glb`, ver *Assets e créditos*): o punho fechado parado, o andar sem arma (no ritmo dos passos) e um soco por aperto, alternando o braço esquerdo e o direito. O soco ainda não tem som.
- **Corpo do soldado** (modelo da Sketchfab, CC-BY 4.0): o corpo do jogador é o soldado do modelo *Soldier Full Tactical Gear*. As mangas e as luvas dele substituem os braços de cada arma (cada arma segue com o próprio esqueleto e as próprias animações), e a parte de baixo do corpo, da cintura para baixo, aparece ao olhar para baixo. Para voltar ao que havia antes, `USAR_SOLDADO = false` em `scripts/jogador.gd`.
- **Recarga:** a pistola e o SCAR-H têm o som do próprio carregador; o SCAR-H fecha o ferrolho depois de carregar. A recarga é a animação do próprio modelo: o clipe percorre a recarga no tempo de cada arma (`Arma.progresso_recarga`; os pontos `recarga` em `MODELOS_ARMA` marcam em que parte do clipe fica cada etapa). Ao terminar, a pose volta à de segurar em 0,2 s (`RETORNO_RECARGA`), sem salto.
- **Desfoque de movimento:** a imagem borra conforme a câmera se mexe: virar, andar, correr, saltar, cair e o balanço do corpo. A cada quadro, `scripts/desfoque_movimento.gd` mede o giro e o deslocamento da câmera do jogador e converte isso no quanto a imagem anda durante uma exposição de 1/30 s (câmera de pouca luz). O filtro (`shaders/bodycam.gdshader`) esfrega a imagem nessa direção, com oito amostras por pixel. Parado, a imagem fica nítida. Nas laterais o desfoque é maior (até o dobro na borda, uniforme `desfoque_laterais`), como numa lente grande-angular: no terço central da tela ele fica como antes.
- **Lente:** a tela é curvada como uma GoPro (olho de peixe). O valor está no shader `shaders/bodycam.gdshader` (`fisheye`, padrão 0,35). A conta é dividida pelo que a lente faz no canto, então a imagem cobre a tela toda, sem faixa preta nas laterais (antes, 25% da tela caía fora da cena). O preço: o centro fica cerca de 1,3 vez mais aproximado do que antes.
- **Imagem:** bordas escurecidas de leve pela vinheta (`vinheta` no shader, padrão 0,75; para tirar, `vinheta = 0`), franjas de cor nas bordas (aberração cromática) e contraste alto. O mapa é escuro (sol 1,3, luz do ambiente 0,22 e exposição 0,7, com tonemap ACES; `_montar_ambiente()` em `scripts/principal.gd`).

### Mira

- **Mira:** o mouse gira a câmera direto, sem zona morta e sem volta ao centro. A arma balança com o movimento. O laser sai da boca real do cano e é a única mira: não acompanha o balanço, o coice nem o tremor da câmera. Não há cruz na tela: só o ponto vermelho do laser, onde a bala cai.
- **Mirar (botão direito):** não há luneta. A arma sobe até o peito, com um zoom leve. O laser é a mira: ele sai do cano, vai para o centro da tela e mostra, com um ponto vermelho no mundo, onde a bala acerta, já com a queda e o arrasto da trajetória real. Sem mirar, o laser continua ligado.

### Balas e tiros

- **Bala de verdade:** cada tiro lança um projétil (`scripts/projetil.gd`, gerenciado por `scripts/projeteis.gd`). A 9 mm sai a 350 m/s e o 7,62 × 39 a 715 m/s, com massa, calibre e arrasto do ar (`Arma.CATALOGO`). A bala cai com a gravidade e perde velocidade no ar; o coeficiente de arrasto é maior depois do som. Ela anda a cada quadro de física e checa com um raio o trecho entre a posição anterior e a nova, então não atravessa parede nem combatente de uma vez.
- **Onde a bala passa:** a bala sai da boca real do cano, no eixo real da mira, que aponta para o centro da tela (é o laser). Esse eixo vem do olhar e da posição real do braço: o balanço, o coice, o tremor da câmera e a pose da recarga são só visuais e não mudam a bala. A dispersão só desvia um pouco. O laser mostra por onde ela cai, com a queda e o arrasto. No teste, a 12 m a bala ficou a 5 mm do ponto do laser; a 100 m, a 9 mm cai uns 0,45 m.
- **Clarão:** cada tiro acende um clarão na boca do cano (um quad com textura desenhada em código, aditivo, e uma luz) por 0,06 s. O clarão muda de giro e de tamanho a cada tiro.
- **Coice:** o coice é visual: a arma sobe e gira na tela, a câmera não se mexe, e a bala não muda de direção por causa dele. O tiro único (o primeiro de um aperto do gatilho) faz o cano subir 3° e a coronha recuar 2 cm, e volta à posição de tiro em 0,16 s. Na rajada (os tiros seguintes, enquanto o gatilho está apertado, no SCAR-H, que é automático), o cano sobe 1,5° a cada tiro, afunda 0,5° abaixo da posição de tiro e volta em 0,135 s. Cada tiro também gira a arma 1° para um lado e a inclina 0,75° para o mesmo lado, alternando o lado a cada tiro. Soltar o gatilho faz o próximo tiro ser único de novo. A pistola é semiautomática, então só dá tiro único. O laser não acompanha o coice: ele é a mira real. O clipe de disparo do modelo segue o coice (o `pulso` de `scripts/coice.gd`): o gatilho e a culatra se movem junto com o tiro.
- **Rastro:** a bala aparece como uma faixa curta e brilhante, do tamanho de um trecho de voo (velocidade × 0,0025 s, entre 0,35 e 2 m). Quando ela bate na parede, solta uma rajada de poeira; contra um combatente, o dano e a marca de acerto da câmera corporal.
- **Velocidade real:** a bala cruza o mapa em uns 0,1 s (a 9 mm em cerca de 0,13 s até 40 m). Na tela ela aparece como um traço rápido. `ESCALA_TEMPO` em `scripts/projeteis.gd` deixa a bala mais lenta para ver, sem mudar a trajetória (o padrão é 1.0).
- **Bots:** desligados no jogo (`com_bots = false` em `scripts/principal.gd`). Quando ligados, atiram com as mesmas balas, então também chegam com queda e levam tempo para acertar.
- **Janelas:** nenhum mapa atual tem janela, mas o sistema fica no código. Cada janela tem vidro (`scripts/vidro.gd`), e a colisão dele são só as faces de vidro. A bala que bate no vidro o quebra: os cacos saem em partículas, o vidro some e a bala segue, perdendo 15% da velocidade.
### No celular

- Joystick no canto inferior esquerdo anda: quanto mais ele é empurrado, mais rápido, de andar até correr. Arrastar na metade direita da tela gira o olhar.
- Segurando ATIRAR, o mesmo dedo arrasta e mira: a arma continua disparando enquanto o olhar gira. No PC, o mouse faz o mesmo com o botão esquerdo pressionado.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, RECARGA e COMPRA. MIRAR liga a mira com um toque e desliga com o próximo. Com o menu de compra aberto, os itens aparecem à esquerda.
- **Cinturão de armas** (embaixo, no meio da tela): toque na pistola (esquerda), no SCAR-H (meio) ou no soco (direita) para pegar essa arma. Voltar a uma arma que já se tinha mantém o pente dela. O contador mostra pente / reserva (no soco, um traço), e a barra de baixo acende na arma na mão. Pegar a arma vale a qualquer hora da rodada; a compra do menu só na fase de compra. A arte é o mockup enviado pelo usuário (`assets/hud/arsenal_base.png`), sem o número e as barras, que o jogo desenha por cima.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- **Editar HUD:** o botão AJUSTES (canto superior esquerdo, logo abaixo do REC) abre um painel com EDITAR HUD, RESTAURAR HUD PADRÃO e FECHAR. No editor, arraste o REC, a câmera (nome, ID e relógio), o placar, o feed de mortes, a bateria, a vida, a munição, o cinturão de armas e cada botão (joystick incluído); os botões − e + mudam o tamanho do que está selecionado. SALVAR grava no aparelho (`user://layout_hud.cfg`); CANCELAR volta ao que estava antes. O X de acerto, a moldura e o menu de compra não são editáveis. Um layout salvo antes desta versão continua nos lugares antigos até tocar em RESTAURAR HUD PADRÃO.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet, pasta `tests/` fora do pacote).

## O cenário

Um campo de 63 × 35 m, reduzido 30% em relação aos 90 × 50 m da versão anterior (`ESCALA_MAPA` em `scripts/mapa.gd`), com terreno ondulado e uma barreira invisível em volta (não há parede à vista). O relevo é ruído suave gerado pelo código e fica plano só nas zonas de piso, no centro plano (`ZONA_CENTRO_PLANO`, 22 × 16 m), nos nascimentos, na borda e sob o galpão.

- **Centro plano:** 22 × 16 m, sem construção e sem paredes, com o terreno plano e a grama por cima (`ZONA_CENTRO_PLANO`, em `scripts/mapa.gd`).
- **Chuva e luz:** um laço de chuva com trovões (`assets/sons/chuva/chuva_trovao.ogg`, cerca de 44 s, CC0) toca o tempo todo como ambiente, sem posição, no nó `Chuva` de `scripts/principal.gd`. O teste de acústica a cala para medir só o tiro. O mapa está mais escuro: sol 1,3 (antes 2,2), luz do ambiente 0,22 (antes 0,4) e exposição 0,7 (antes 0,85). Não há shader visual de chuva (ver *Ainda falta*).
- **Quintal:** blocos de concreto nas pontas, caixas de papelão e madeira, barreiras de concreto e caixas militares.
- **Vegetação:** arbustos de Poly Haven (CC0) espalhados pelo campo, fora do centro plano e do galpão (`scripts/vegetacao.gd`). Não há árvores nem lâminas de grama: o chão é a textura de grama do relevo.
- **Pisos:** grama no canto sudoeste e cascalho no nordeste; o passo muda de som em cada uma. Fora dessas zonas, o passo usa o som de concreto.
- **Nascimentos:** azul a oeste, laranja a leste. O teste confere que a malha de navegação atravessa o campo de um lado ao outro, pelo centro, em linha reta.

### Galpão

No canto sudeste há um galpão de 15 × 11 m (`Galpao.PEGADA`), com paredes de chapa ondulada, uma parede destruída com uma abertura grande a oeste, uma divisória de reboco, teto de chapa com claraboias, pilares de metal, porta ao sul e janela a leste. A estrutura é de caixas feitas no Blender, não um modelo de galpão pronto: `tools/montar_galpao.py` gera a geometria, os objetos, os decalques e a luz do sol, e `scripts/galpao.gd` (classe `Galpao`, criada por `scripts/mapa.gd`) monta tudo no Godot. O terreno sob ele é plano e não tem arbustos nem pontos de patrulha.

- **Cobertura:** containers, barricadas de madeira, barris, caixas, uma caixa de ferramentas e prateleiras de aço. Cada objeto real tem a caixa de colisão do tamanho medido. As superfícies usam texturas PBR (cor, normal, rugosidade e oclusão) em projeção triplanar, então a textura não estica nas paredes.
- **Passagens:** a porta sul aberta, a abertura oeste e a janela leste deixam passar os tiros; a parede fechada e a parede oeste inteira seguram. A janela e a claraboia não têm colisão (ver *Ainda falta*).
- **Sol:** o Blender lança um raio de cada ponto do piso na direção do sol, a mesma de `Galpao.ROTACAO_SOL` (o sol do `scripts/principal.gd`), e marca o que chega até ele. A máscara (`assets/texturas/galpao/luz_sol.png`) vira uma luz aditiva no piso, com um feixe por abertura (`shaders/feixe_sol.gdshader`) e poeira em partículas. Cerca de 7,7% do piso recebe sol.
- **Decalques:** grafite (três), marcas de bala (duas) e uma rachadura, desenhados por código (`tools/gerar_decalques.py`) e colados um pouco fora da parede, de frente para o lado de fora.
- **Gerar de novo:** `blender -b --factory-startup -P tools/montar_galpao.py` (testado com o Blender 4.0.2) e `python3 tools/gerar_decalques.py` (precisa de numpy e Pillow).

## Som dos disparos

Feito em `scripts/acustica.gd` (classe `Acustica`, criada pela cena principal). Cada tiro, do jogador ou de um bot, sai como um evento (`Acustica.novo_evento`) e vira camadas, tocadas em vozes reutilizadas:

- **Camadas:** explosão (a própria gravação do tiro), estalo (o transiente), corpo (o grave) e cauda (o rabo do tiro). As três últimas são geradas pelo `tools/gerar_camadas_tiros.py` a partir das gravações da arma, em `assets/sons/tiros/camadas/`. Para gerar de novo: `python3 tools/gerar_camadas_tiros.py` (precisa de numpy e ffmpeg).
- **Distância:** até 20 m o volume segue 1/d. De 20 a 100 m cai mais 12 dB, em curva suave. O passa-baixa abre até 20 m e fecha até 1,2 kHz aos 100 m; os graves somem entre 20 e 50 m. Os disparos têm +6 dB de ganho geral (`ganho_tiros_db`), somados ao ganho de cada camada (`CAMADAS_TIRO`). O piso audível (−60 dB) compara só o volume de base, sem o ganho das camadas: com o ganho atual, ele não corta a pistola dentro do alcance de 160 m e corta o SCAR-H (com a gravação do AK-47) a partir de uns 175 m.
- **Direção e panorâmica:** a panorâmica vem do `AudioStreamPlayer3D`. Volume e filtros são calculados aqui, porque o cone de emissão do Godot não atenua com a atenuação desligada. O tiro cai até 10 dB quando o ouvinte está atrás da arma (fora de 60° da direção do tiro).
- **Oclusão:** cada parede entre a arma e a câmera (até duas) baixa 7 dB e abafa os agudos.
- **Reverberação por ambiente:** perfis com `AudioEffectReverb` (aberto, floresta, casa, corredor e galpão). O perfil sai da geometria do lugar em cada tiro (`Eco.analisar_ambiente`, ver *Eco*), não de uma área pintada no mapa. Cada um só liga enquanto há tiro ali, e desliga 3 s depois.
- **Saturação do microfone:** um tiro a menos de 5 m satura o microfone: um compressor (limiar −6 dB, razão até 5:1) e uma distorção leve (até 0,10 de drive). A distorção foi reduzida de 0,45 para 0,10 porque, com o volume novo, ela achatava o tiro próprio. O efeito cai a 37% em 0,45 s e some em cerca de 2 s. Nunca fica permanente.
- **Vozes:** 24 no computador, 10 no Android (qualidade "baixa"). Quando faltam vozes, um tiro mais forte e mais perto toma a voz de um som menos importante. Tiro além do alcance da arma ou abaixo de −60 dB não toca.
- **Variações:** duas gravações por camada, sem repetir a última; ±2% de tom e ±1 dB por camada.
- **Multiplayer (só desenho, sem rede):** o id do tiro impede tocar o mesmo tiro duas vezes. Em rede, só o evento viajaria, e cada cliente tocaria o som com as gravações locais. Nenhum arquivo de áudio é transmitido.
- **Ajustes:** `AJUSTES_PADRAO` em `scripts/acustica.gd` (ganho, distância de referência, piso audível, graves, saturação, reverberação, oclusão, panorâmica, direção). Por arma, `CAMADAS_TIRO` em `scripts/sons.gd` (potência, alcance e ganho de cada camada).
- **Debug:** F3 mostra as vozes, a distância, o volume, os cortes, o perfil, as paredes e a saturação do último tiro.

**Medido** por `tests/teste_acustica.gd`, que grava a mistura do próprio Godot, com a chuva calada. Na última rodada: de 9 m para 15 m o tiro caiu 5,3 dB (previsto 4,4 dB, tolerância de 2 dB); quem está na frente da arma ouviu 12,3 dB a mais que quem está atrás; uma parede no meio abafou o tiro em 7,7 dB e tirou os agudos (brilho de 0,038 para 0,019); a panorâmica chegou a 6,3 dB entre os ouvidos; o brilho a 100 m ficou em 5% do de 7 m; o tiro à queima-roupa teve pico de 0,58, sem clipe. Essas medições variam cerca de 1 dB de uma rodada para outra. Custo de atualizar as vozes: 104 a 145 µs por quadro com 24 vozes (duas medições no computador de desenvolvimento). No celular nada disso foi medido.

### Eco

O eco é geométrico, feito em `scripts/eco.gd`, sem arquivo de resposta ao impulso (ver a pesquisa em *Assets e créditos*). Para cada tiro, do jogador ou de um bot:

- **Reflexões:** `Eco.reflexoes` lança raios da arma (48 direções na qualidade alta, 32 na média, 16 na baixa) e acha as superfícies que devolvem o som ao ouvinte. A imagem da origem no plano de cada superfície dá o ponto de reflexão P, e o eco só vale se os dois trechos (origem → P e P → ouvinte) estão livres. O chão não ecoa: o eco dele chegaria junto do som direto.
- **Atraso:** o caminho extra, |O−P| + |P−L| − |O−L|, dividido por 343 m/s. Caminho extra abaixo de 1 m não é eco, é o próprio som direto.
- **Nível:** a curva de volume do tiro, pelo caminho total, mais o ganho do tiro, menos o que a superfície absorve (10·log10(1 − absorção)), menos 10 dB quando a superfície está atrás da arma (de 120° para trás, com transição suave a partir de 60°), mais `eco_db` (−4 dB). O piso é −60 dB, como no tiro.
- **Material:** a absorção vem do metadado `absorcao` do colisor: caixas 0,12, blocos 0,04, grama 0,6, cascalho 0,45, limites e objetos 0,08, e 0,1 quando não há metadado. Superfície que absorve mais também deixa o eco mais escuro.
- **Floresta:** além das reflexões, `Eco.espalhamento` usa até quatro arbustos de verdade como pontos de reflexão espalhados, com absorção de folhagem (0,6).
- **Fila:** no máximo 8 ecos por tiro na qualidade alta (5 na média, 2 na baixa). Ecos com a mesma direção e o mesmo atraso viram um só. Cada eco é uma voz que começa quando o som chegaria ao ouvinte, e vai direto ao microfone, porque o ambiente já está na cauda do tiro.
- **Lugar pela geometria:** `Eco.analisar_ambiente` lança oito raios horizontais de 40 m e um para cima (25 m). Corredor: duas paredes laterais a até 4,5 m e um trecho livre de 12 m ou mais no mesmo eixo. Casa: teto, e média das paredes até 7 m. Galpão: teto, e média acima de 7 m. Floresta: 12 arbustos ou mais a menos de 8 m. Sem nada disso, aberto.
- **Ajustes:** `eco` em `AJUSTES_PADRAO` (1 liga, 0 desliga; `definir_eco(ligado)`), `eco_db` (nível) e `eco_alcance_m` (90 m, até onde os raios procuram superfícies).

**Medido** por `tests/teste_eco.gd`, com o tiro direto mudo, para que só o eco entre na gravação do Master. Uma parede a 30 m atrás da arma, com 60 m de caminho extra: o eco chegou em 194,8 ms (previsto 174,9 ms). A diferença vem da mistura do Godot, que entrega o som em blocos (cerca de 14 ms até o primeiro som), e da explosão, que leva uns 10 ms para subir. O tiro direto tem o mesmo atraso, então o eco fica no tempo certo em relação a ele. Quem está à frente da arma ouviu o eco 10,1 dB mais forte que quem está atrás (previsto 10 dB). As partes 1 a 3 do teste conferem a geometria (ponto e caminho de uma parede, direção, chão, obstáculo e absorção), os cinco lugares e o que entra na fila em cada um: no campo nenhum eco; na casa, ecos abaixo de 30 ms; no galpão, pelo menos quatro, nenhum antes de 25 ms; no corredor, pelo menos dois abaixo de 15 ms; na floresta, só eco dos arbustos. O teste mede a forma e o tempo do eco, não o peso dele na mistura comparado ao tiro: isso ainda precisa de ouvido.

## Testes

```
GODOT=/caminho/do/godot bash tests/rodar_testes.sh
```

Roda dezenove testes headless: armas, som, combate, câmera corporal, a partida inteira com bots, o modo livre (sem bots), os controles de toque, o HUD editável (layout, âncoras, painel, editor e toques), o realismo (sons, passos, lajes de superfície, o cenário com a malha de navegação, a chuva, balanço e lente), a mira (giro direto da câmera, laser, lente e ambiente), o coice da arma (tiro único, rajada e giro para os lados), o som dos disparos (curvas, vozes, perfis, oclusão, saturação e medições do áudio mixado, com a chuva calada), o eco dos tiros (geometria, lugares, fila de ecos e medições do eco no mix, com o tiro direto mudo), os projéteis (queda, mira, clarão, rastro e a janela de vidro, que quebra e deixa a bala passar) os braços do soco e o soldado do jogador (peças, juntas e o interruptor `USAR_SOLDADO`), e o centro plano (sem parede, o terreno plano no centro, a barreira invisível na borda e a malha de navegação atravessando o campo), e o galpão (os dados do Blender, a passagem dos tiros, o sol contra os raios do Godot, os objetos, os decalques e o terreno em volta). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

## Assets e créditos

Salvo onde a linha diz outra licença, tudo abaixo é **CC0** (domínio público). Onde a licença é própria ou ainda não foi verificada, a linha diz isso.

**Armas (modelos)**

| Asset | Fonte | Usado para |
|---|---|---|
| `pistola_fp.glb`: esqueleto, animações e arma com textura do pacote *FPS Character Animation Pack Pistol* (Cristian David Duque Camacho) | **CC-BY 4.0** (crédito obrigatório, abaixo) | a pistola na mão (`assets/modelos/pistola/`, ver `LICENCA.md`), com os braços do SCAR-H (`FPS_Hands`, licença não verificada) |
| `FP_ScarH.fbx`, com as texturas `ScarH_*` e `FPS_Hands_*` (arquivo enviado pelo usuário) | **licença não verificada** | o SCAR-H na mão, com os braços em primeira pessoa e as animações do próprio modelo (`assets/modelos/scar/`) |
| `bracos_soco.glb`: esqueleto e clipes de guarda e de soco do pacote *PSX First Person Arms* (autor e licença não verificados), com a malha `FPS_Hands` amarrada a ele; o clipe do andar é feito pelo script | **licença não verificada** | os braços do soco (`assets/modelos/bracos/`, ver `LICENCA.md`) |

**Pistola (CC-BY 4.0, Sketchfab)**

- *FPS Character Animation Pack Pistol*, de Cristian David Duque Camacho ([perfil](https://sketchfab.com/DuqueCD7)), no [Sketchfab](https://sketchfab.com/3d-models/fps-character-animation-pack-pistol-e2815a5bea3a4e3895b3c29a2586e671), licença [CC-BY 4.0](http://creativecommons.org/licenses/by/4.0/). Usado em `assets/modelos/pistola/pistola_fp.glb`, com as mudanças listadas em `assets/modelos/pistola/LICENCA.md`: saíram as malhas de corpo do pacote, e os braços são os do SCAR-H.

**Braços do soco (PSX First Person Arms, licença não verificada)**

- *PSX First Person Arms*: o esqueleto e os clipes de guarda e de soco de `assets/modelos/bracos/bracos_soco.glb` vêm do arquivo enviado pelo usuário. O autor e a licença não foram verificados (o arquivo não traz essa informação), e a imagem `arms_01.png` do pacote não é usada. Antes de distribuir o jogo, conferir a origem e a licença. Ver `assets/modelos/bracos/LICENCA.md`.

**Soldado (CC-BY 4.0, Sketchfab)**

- *Soldier Full Tactical Gear*, de DanlyVostok ([perfil](https://sketchfab.com/1799danly)), no [Sketchfab](https://sketchfab.com/3d-models/soldier-full-tactical-gear-850593a8c7114c188395ba1849a66eb9), licença [CC-BY 4.0](http://creativecommons.org/licenses/by/4.0/). Usado em `assets/modelos/soldado/`, com as mudanças listadas em `assets/modelos/soldado/LICENCA.md`: o modelo foi cortado nos braços e na parte de baixo do corpo.

**Pistola antiga (sem uso):** `Pistola_animada.fbx`, com as texturas `DefaultMaterial_*` (enviados pelo usuário, licença não verificada), não é mais carregada por cena nenhuma. Os arquivos continuam no repositório.

**Casa antiga (sem uso):** `assets/modelos/casa_dois_andares/` (*Two Story House*, de 13black_cat69, CC0, com a mobília embutida no modelo; ver `LICENCA.md`) não é mais carregada por cena nenhuma. Os arquivos continuam no repositório.

**Vegetação (CC0, Poly Haven)**

| Asset | Usado para |
|---|---|
| `shrub_02_cc0`, `shrub_03_cc0`, `wild_rooibos_bush_cc0` | arbustos no campo (`scripts/vegetacao.gd`), ver `assets/modelos/vegetacao/LICENCA.md` |

**Quintal (CC0, Poly Haven)**

| Asset | Usado para |
|---|---|
| `concrete_road_barrier` | barreira de concreto |
| `old_military_crate` | caixa militar |

**Galpão (CC0, Poly Haven, e próprio)**

| Asset | Usado para |
|---|---|
| `steel_frame_shelves_01`, `Barrel_01`, `plastic_crate_01`, `wooden_crate_02`, `cardboard_box_01`, `metal_tool_chest` | objetos do galpão (`assets/modelos/<nome>/`) |
| `hangar_concrete_floor`, `corrugated_iron`, `peeling_painted_wall`, `plaster_grey_04`, `damaged_plaster`, `container_side`, `weathered_planks`, `rusty_metal_02` | texturas PBR das superfícies (`TEXTURAS` em `scripts/galpao.gd`, em `assets/texturas/<nome>/`) |
| geometria, aberturas, posição dos objetos e máscara do sol | próprio, gerado por `tools/montar_galpao.py` (`assets/modelos/galpao/`, `assets/texturas/galpao/luz_sol.png`) |
| grafite (3), marcas de bala (2) e uma rachadura | próprio, desenhados por `tools/gerar_decalques.py` (`assets/texturas/galpao/decalques/`); a Poly Haven não tem grafite nem marca de bala |

Links e licenças: `assets/modelos/galpao/LICENCA.md`.

**Texturas e céu (Poly Haven)**

| Asset | Usado para |
|---|---|
| `aerial_grass_rock` | piso de grama e terreno (PBR: cor, normal, rugosidade) |
| `bicolour_gravel` | piso de cascalho (PBR) |
| `concrete_wall_001`, `brown_planks_03` | materiais PBR do mapa (`MATERIAIS` em `scripts/mapa.gd`); `brick_wall_001` (as paredes) e `concrete_floor_02` não têm mais uso desde que as paredes e a casa saíram do mapa |
| `kloofendal_48d_partly_cloudy_puresky` | céu (HDRI) |

**Sons (gravações em OGG, em `assets/sons/`)**

| Sons | Fonte | Usado para |
|---|---|---|
| tiro da pistola: arquivo enviado pelo usuário (`dragon-studio-gunshot-504030.mp3`), cortado no estalo, mono, 44,1 kHz, RMS −30 dBFS | **licença não verificada** (não é CC0 comprovado) | tiro da pistola, nas duas versões (perto e distante) e nas camadas |
| tiro de AK-47 (usado pelo SCAR-H): arquivo enviado pelo usuário (`db07675a-mg_single_near_01.wav`), cortado no disparo, mono, 44,1 kHz, RMS −27 dBFS, com o grave (abaixo de 260 Hz, 350 ms) da gravação antiga do AK somado | **licença não verificada** (arquivo do usuário); o grave é da gravação antiga, The Free Firearm Sound Library, OpenGameArt | tiro do SCAR-H (a gravação do AK-47), nas duas versões (perto e distante) e nas camadas |
| cápsula de cartucho quicando no chão: arquivo enviado pelo usuário (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), quatro trechos de 1 s (`tiros/capsulas/`), mono, 44,1 kHz, RMS −30 dBFS | **licença não verificada** (arquivo do usuário, de Freesound; a licença depende do autor) | queda da cápsula da pistola, 0,33 s depois do tiro |
| chuva com trovão em laço (`chuva_trovao.ogg`, cerca de 44 s): *rain long thunder*, WuxiaScrubFriday, CC0, [OpenGameArt](https://opengameart.org/content/rain-long-thunder) | a chuva do ambiente (nó `Chuva`, em `scripts/principal.gd`) |
| carregador de pistola, carregador de fuzil, ferrolho (cock de espingarda) | pacotes de recarga, OpenGameArt | recargas e ferrolho do SCAR-H |
| passos em concreto, grama e cascalho | pacotes de passos, OpenGameArt (Fantozzi, DifferentSteps) | passos |
| estalo, corpo e cauda dos disparos (derivados dos dois tiros de cada arma, por filtros, com `tools/gerar_camadas_tiros.py`) | os tiros acima | camadas dos disparos (`assets/sons/tiros/camadas/`) |

**Eco (pesquisa, sem arquivo de terceiros)**

O eco não usa som de terceiros: ele sai da geometria do lugar (ver *Som dos disparos*). Antes de decidir, procurei respostas ao impulso (IR, o som de uma sala medido com um tiro ou uma varredura) com licença CC0 para campo, floresta, casa, galpão e corredor. Não achei um pacote CC0 que cobrisse os cinco, e nenhum arquivo foi baixado. Candidatos vistos, com a licença como aparece em cada página (conferir antes de usar):

- pasta de IRs de salas, ligada ao KVR no Dropbox, rotulada como CC0;
- IR de um salão grande no Freesound, rotulado como CC0;
- IRs de galpão da Audio Ease, sem licença mostrada;
- *Sonic Palimpsest*, projeto da Universidade de Kent, licença não verificada;
- sets comerciais (Sound Ideas, asoundeffect, BOOM), vendidos com licença própria;
- OpenAIR, com a licença de cada IR no download, não verificada.

Os arbustos (`scripts/vegetacao.gd`) são MultiMesh, um por modelo.

## Ainda falta

- **Desfoque só da câmera:** os bots e outros objetos que se mexem sozinhos não borram. O desfoque vem do movimento da câmera; para borrar cada objeto seria preciso um buffer de vetores de movimento.
- **Som de vidro quebrando:** não há. A janela quebra só com o som do disparo.
- **Brechas da janela:** a janela da versão anterior deixava a bala passar pelas barras entre os painéis, porque foi assim que entendi o pedido. Esse código saiu do projeto e continua no histórico do git. Se a próxima casa tiver janela, falta decidir se as barras são brechas ou sólidas.
- **Terreno sem solo próprio:** o relevo usa a textura de grama em toda a parte; o passo de terra não tem som próprio e usa o de concreto fora das zonas de grama e cascalho.

- **Modelo do SCAR-H e braços em primeira pessoa:** são o `FP_ScarH.fbx` enviado pelo usuário e os `FPS_Hands` dele, com as texturas. A licença deles não foi verificada e precisa ser conferida antes de distribuir o jogo; os braços da pistola são esses mesmos. O resto da pistola (esqueleto, animações e arma) é do pacote CC-BY 4.0, que exige crédito (ver *Assets e créditos*).
- **Braços do soco:** o esqueleto e os clipes vêm do pacote *PSX First Person Arms* enviado pelo usuário, com autor e licença não verificados; a malha dos braços é a `FPS_Hands` do SCAR-H, como nas outras armas. Conferir antes de distribuir o jogo.
- **Som da pistola:** o tiro é o arquivo que o usuário enviou (`dragon-studio-gunshot-504030.mp3`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. Só há uma gravação, então as duas versões da pistola e as camadas são iguais (não há variação entre tiros).
- **Balas simplificadas:** a bala não atravessa parede, não ricocheteia, não sofre vento e usa um coeficiente de arrasto fixo por regime (som ou não), não um valor medido por calibre. O som do disparo não espera a bala (o estalo do supersônico não existe). Na tela, a bala anda até 12 m a cada quadro com o SCAR-H; por isso ela aparece como um traço que pula, não como um objeto contínuo, a menos que `ESCALA_TEMPO` seja reduzido.
- **Som do SCAR-H (gravação do AK-47):** o tiro é o arquivo que o usuário enviou (`db07675a-mg_single_near_01.wav`), não um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. O arquivo quase não tem grave (abaixo de 150 Hz, menos de 1% da energia), então o grave dos primeiros 350 ms foi somado da gravação antiga do AK; sem ele, a camada `corpo` cai cerca de 20 dB. As duas versões são iguais, como na pistola.
- **Som da cápsula:** os quatro trechos vêm do arquivo que o usuário enviou (`4204f139-freesound_community-bouncing-shell-casings-various-sizes-32291.mp3`), não de um som CC0 verificado. A licença precisa ser conferida antes de distribuir o jogo. A cápsula cai do lado direito da arma, 1 m, 0,33 s depois do tiro da pistola; o SCAR-H não tem cápsula agendada.
- **Ciclo do fuzil:** o ferrolho do SCAR-H é um cock de espingarda, como substituto.
- **Cascalho:** um único passo gravado (o tom varia a cada passo).
- **Drywall e placas OSB com janela:** pedido, mas não encontrei modelo CC0 dessas peças. A Poly Haven não tem; CGTrader, TurboSquid e Fab vendem com licença própria ou paga. O galpão tem só divisórias de reboco, feitas como caixas no Blender com a textura de reboco da Poly Haven: não há drywall de verdade nem placa OSB com janela.
- **Galpão sem modelo pronto:** a estrutura é de caixas com textura, feitas por código. Não foi usado um modelo de galpão nem de container pronto; containers e divisórias são caixas, e o detalhe vem das texturas, dos decalques e da luz. Um modelo de verdade daria mais realismo.
- **Janela e claraboia do galpão sem colisão:** o vidro é só visual, então a bala atravessa a janela leste e a claraboia. Não usam `scripts/vidro.gd`, que quebra o vidro.
- **Sol só visto por renderização por software:** a luz e a poeira foram conferidas com Xvfb, não numa GPU de verdade nem num celular. Na conferência de sombra, 1 de 228 amostras do piso diverge entre o Blender e o Godot (dentro da tolerância de duas); esse caso ainda não foi investigado.
- **Shader visual de chuva:** não encontrei shader CC0. Os candidatos têm licença MIT (*Rain and Snow Shader with Parallax Effect*, *TCA Weather System*, *NIMBLUX Lite*) ou CC-BY 4.0 (*Weather FX Free*), e os sites deles estão fora da lista de rede do ambiente. Só o som de chuva está no jogo.
- **Poças que geram ondas ao pisar:** não encontrei sistema CC0. O *Puddle System* é MIT e 2D, e o *Rain Drop* é 2D. Não foi feito.
- **Chão molhado com reflexo:** a textura molhada da ambientCG (*Ground050*, CC0) não baixou: o site redireciona para um host fora da lista de rede. A Poly Haven não tem textura molhada, então o chão não reflete a chuva.
- **Multiplayer.** Não há código de rede. O som dos disparos já está pensado para ele (ver *Som dos disparos*): o que viajaria pela rede é o evento do tiro, nunca o áudio.
- **Armas do pedido de áudio:** o pedido citava M4, UMP, UZI, Magnum, Desert Eagle, espingardas e sniper, e um modo Battle Royale. Nada disso existe neste projeto, que tem a pistola e o SCAR-H. Cada arma nova é uma entrada em `CAMADAS_TIRO`, mas precisa das próprias gravações.
- **Variação e camadas do som:** duas gravações por arma, então a variação é limitada. Estalo, corpo e cauda são derivados por filtro das mesmas gravações, não gravados à parte. Falta a camada mecânica (ação do ferrolho ou da corrediça). A cauda da 9 mm é fraca e fica perto do ruído de fundo.
- **Perfis de acústica sem área:** casa grande, concreto, corredor e túnel existem em `PERFIS`, mas o mapa atual não tem essas áreas.
- **Personagem completo:** os bots são a cápsula de teste (`CapsuleMesh` em `scripts/combatente.gd`). O personagem completo que o usuário vai enviar ainda não entrou, então não há animação de andar, agachar ou tiro para ele. As armas tocam os próprios clipes (ver *Armas*). O SCAR-H tem outros dois clipes no arquivo, que não são usados: `L96_Weapon_Rig` (um quadro só, pose de outro fuzil) e `PoseLib` (0,38 s, uma biblioteca de poses). A pistola usa um clipe só, `Pistola`, de 3,29 s: a recarga (`Reload`, até 2,708 s) e o disparo (`Fire`, a partir de 2,709 s) em sequência, com o repouso no começo do disparo. Os outros clipes do pacote (andar, correr, mirar...) ficam no arquivo sem uso.
- **Teste em celular de verdade:** os controles de toque e o realismo são testados headless, com toques simulados e capturas de tela. O editor do HUD também foi testado só com toques simulados; o APK ainda precisa ser instalado e jogado num aparelho; a lente, os arbustos, o balanço, as animações das armas, o desfoque de movimento e o som dos disparos não foram avaliados num celular.
- **Mira no peito:** a pistola e o SCAR-H têm cada um o seu `mira` em `MODELOS_ARMA` (pistola `(-0.0661, -0.0001, -0.30)`, SCAR-H `(0, -0.17, -0.36)`): com elas, a boca do cano da pistola (com a alça logo acima) e a objetiva do SCAR-H ficam sobre o ponto do laser, no centro da tela. O zoom é leve (`FOV_NORMAL` 72 para `FOV_MIRA` 62). Essas posições foram ajustadas em capturas de tela de uma renderização por software (Xvfb), não num aparelho nem com um jogador olhando pela câmera: a conferência com o olho e no celular ainda falta. A boca do cano (`ponta`) da pistola foi medida na renderização, com vistas laterais e de cima em projeção ortográfica (sem ambiguidade de profundidade): é a ponta visível do cano, e o laser e o clarão saem dela. Na mira, a boca cai em (640, 360), o centro da tela.
- **Eco:** é só de primeira ordem (um salto de reflexão, mais os arbustos da floresta). Não há segunda ordem, superfícies irregulares que espalham o som, nem convolução com resposta ao impulso. O galpão e o corredor usam só as paredes que existem no mapa. O eco ainda não foi ouvido por uma pessoa: as medições são do sinal mixado, não de um ouvido.
- **Ícone do app:** usa o padrão do Godot.

## Onde mexer

- `scripts/arma.gd`: números das armas (`CATALOGO`: dano, cadência, precisão, pente, preço); `em_rajada()` diz se o próximo tiro é de rajada.
- `scripts/partida.gd`: regras de rodada, prêmios e compra (`ITENS_COMPRA`: SCAR-H e colete). Sem adversários (modo livre), a rodada começa ao vivo, não tem relógio e acaba quando o jogador morre (`tem_adversarios()`, `compra_aberta()`).
- `scripts/bot.gd`: visão, reação e tiro dos bots (as balas são lançadas com `Projeteis.lancar`).
- `scripts/jogador.gd`: passos, balanço, pouso e o modelo na mão (`MODELOS_ARMA`: cena, giro, deslocamento, ponta do cano, tamanho do clarão, clipe e os pontos de repouso, disparo e recarga); o clarão do tiro (`TEMPO_CLARAO`), o laser (`_atualizar_laser()`), a arma apontada para o centro da tela (`_convergencia()`) e o coice (`_coice`).
- `scripts/projetil.gd`: uma bala em voo (gravidade, arrasto, passo com raio). `scripts/projeteis.gd`: o gerenciador das balas (rastro, dano, poeira e `ESCALA_TEMPO`). `scripts/balistica.gd`: constantes do ar, ponto de mira (o centro da tela) e a simulação completa usada pelo laser e pelos testes.
- `scripts/coice.gd`: o coice da arma, com o tiro único e a rajada como posições-chave no tempo (`tiro()`, `avancar()`, `repor()`), e o `pulso`, que diz quanto do tiro está no pico e comanda o clipe de disparo.
- `scripts/mapa.gd`: o cenário. `_terreno()` gera o relevo, `_perimetro()` põe a barreira invisível em volta, `_quintal()` põe as caixas e as coberturas; `ESCALA_MAPA` reduz o campo; `ZONA_GRAMA`, `ZONA_CASCALHO`, `ZONA_CENTRO_PLANO` e a pegada do galpão (`Galpao.PEGADA`) marcam os pisos e as áreas planas; `construir()` monta o galpão depois do quintal; `MATERIAIS` tem as texturas PBR e a absorção do som de cada material (`absorcao`); `pontos_patrulha`, `nascimento_azul` e `nascimento_laranja` ficam no topo da classe.
- `scripts/galpao.gd`: o galpão no Godot: as malhas e a colisão (`_montar_geometria()`), os materiais (`TEXTURAS`), os objetos, os decalques e a luz do sol (`_montar_luz()`).
- `tools/montar_galpao.py`: o galpão no Blender: a pegada (`X0`, `Z0`, `X1`, `Z1`), a geometria, as aberturas, os objetos, os decalques e a máscara do sol. Grava em `assets/modelos/galpao/` e `assets/texturas/galpao/luz_sol.png`.
- `tools/gerar_decalques.py`: os desenhos de grafite, de marca de bala e de rachadura.
- `shaders/feixe_sol.gdshader`: o feixe de luz que entra pelas aberturas (cor, intensidade e queda).
- `scripts/principal.gd`: `_montar_ambiente()` monta o sol (a rotação é `Galpao.ROTACAO_SOL`), a luz do ambiente, a exposição e o nó `Chuva`.
- `scripts/vidro.gd`: a vidraça que quebra (nenhum mapa atual tem janela). `scripts/vegetacao.gd`: os arbustos. No `construir()` de `scripts/mapa.gd`, o navmesh tem altura de agente de 1,8 m, célula de 0,2 m na horizontal e 0,1 m na vertical.
- `scripts/sons.gd`: escolhe os arquivos de som (`PASSOS` para os passos, funções `tiro_9mm()`, `tiro_ak47()`, `recarga_pistola()`, `recarga_fuzil()` e `ferrolho()`) as camadas de cada tiro (`CAMADAS_TIRO`) e a cápsula que cai depois da pistola (`CAPSULA`, agendada em `scripts/acustica.gd`).
- `scripts/acustica.gd`: o som dos disparos. `AJUSTES_PADRAO` (volume, graves, saturação, reverberação, oclusão, panorâmica, direção e eco), `QUALIDADES` (vozes, ecos e raios por qualidade), `PERFIS` (reverberação de cada ambiente) e `_agendar_ecos()` (os ecos de cada tiro). `scripts/eco.gd`: a geometria do eco (`analisar_ambiente()`, `reflexoes()` e `espalhamento()`).
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro, inclusive o olho de peixe). `scripts/camera_animacao.gd` tem o que se mexe com o tempo (REC, nome, ID, relógio e bateria); `scripts/camera_desenho.gd` desenha a moldura, o ponto do REC, o aviso e a bateria.
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular. Posição e tamanho vêm do `LayoutHud`.
- `scripts/layout_hud.gd`: o layout do HUD no celular. Cada bloco e botão tem âncora (esquerda, meio ou direita; topo, meio ou base), deslocamento e escala, e é salvo em `user://layout_hud.cfg`. `PADRAO` é o layout de fábrica.
- `scripts/editor_hud.gd`: o editor (arrastar, escala, salvar, cancelar e padrão). `scripts/ajustes_hud.gd`: o botão AJUSTES e o painel.

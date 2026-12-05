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

- **Passos:** a cada passo, um som do piso sob o pé (concreto, grama ou cascalho). Agachado ou mirando, os passos são curtos e táticos. Andando, passos normais. Correndo, passadas longas com balanço forte e leve rolagem da câmera e campo de visão um pouco mais aberto.
- **Pouso:** cair de uma altura afunda a câmera e toca um baque.
- **Recarga:** a Glock e o AK-47 têm o som do próprio carregador; o AK fecha o ferrolho depois de carregar.
- **Lente:** a tela é curvada como uma GoPro (olho de peixe). O valor está no shader `shaders/bodycam.gdshader` (`fisheye`, padrão 0,35).
- **Imagem:** bordas escuras (vinheta), franjas de cor nas bordas (aberração cromática) e contraste alto. A luz do sol entra pelas janelas e portas, e o interior fica escuro (tonemap ACES no ambiente, `_montar_ambiente()` em `scripts/principal.gd`).

### Mira

- **Mira livre:** o mouse mexe a arma e a cruz um pouco antes de a tela inteira girar. Arma e cruz andam dentro de uma zona pequena; só o que passa dela gira a câmera. Sem movimento, tudo volta ao centro em cerca de um segundo.
- **Mirar (botão direito):** não há luneta. A arma sobe até o peito, com um zoom leve, e um **laser tático** (ponto vermelho no mundo) mostra onde a bala acerta.

### No celular

- Joystick no canto inferior esquerdo anda. Arrastar na metade direita da tela gira o olhar.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, CORRER (segurar), RECARGA e COMPRA. Com o menu de compra aberto, os itens aparecem à esquerda.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet, pasta `tests/` fora do pacote).

## O cenário

Um quintal de 120 × 80 m, com muro em volta, e três áreas:

- **Casa** a noroeste: quatro cômodos (sala, quarto, cozinha e banheiro), com divisórias de madeira, portas entre os cômodos, janelas quebradas e teto. Móveis: armário, carrinho, estante, contêiner e caixa.
- **Armazém abandonado** a nordeste: salão de 38 × 28 m, com teto só na metade oeste (o resto está aberto para o céu), entrada larga a oeste, duas portas de enrolar fechadas no lado sul, escritório no canto nordeste e colunas de concreto. Dentro, contêineres, estantes, carrinhos e caixas.
- **Quintal:** barreiras de concreto, caixas militares, contêineres e uma cerca de arame.
- **Pisos:** grama no canto sudoeste e cascalho a leste; o passo muda de som em cada uma.
- **Nascimentos:** azul a oeste, laranja a leste. Os pontos de patrulha dos bots ficam dentro da casa, do armazém e do quintal, e o teste confere que todos são alcançáveis a partir do nascimento azul.

## Testes

```
GODOT=/caminho/do/godot bash tests/rodar_testes.sh
```

Roda oito testes headless (armas, som, combate, câmera corporal, a partida inteira com bots, os controles de toque e o realismo: sons, passos, grama, lajes de superfície, o cenário com a malha de navegação, balanço e lente), e a mira (mira livre, laser, cruz no HUD, lente e ambiente). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

## Assets e créditos

Tudo abaixo é **CC0** (domínio público).

**Armas (modelos)**

| Asset | Fonte | Usado para |
|---|---|---|
| High Poly Glock-18 (sem textura própria, com `Glock.png`) | OpenGameArt | a Glock na mão (`assets/modelos/armas/glock18.glb`) |
| High Poly AK-47 | OpenGameArt | o AK-47 na mão, sem textura (`assets/modelos/armas/ak47.glb`) |

**Cenário (modelos, [Poly Haven](https://polyhaven.com))**

| Asset | Usado para |
|---|---|
| `concrete_road_barrier` | barreira de concreto (quintal) |
| `old_military_crate`, `wooden_military_crate` | caixas militares (armazém e quintal) |
| `plastic_container`, `industrial_pastic_container` | contêineres |
| `industrial_storage_cart`, `worn_metal_rack`, `modern_wooden_cabinet` | carrinhos, estantes e armário (casa e armazém) |
| `rollershutter_door` | portas de enrolar do armazém |
| `modular_chainlink_fence` | cerca de arame (quintal) |

**Texturas e céu (Poly Haven)**

| Asset | Usado para |
|---|---|
| `aerial_grass_rock` | piso de grama (PBR: cor, normal, rugosidade) |
| `bicolour_gravel` | piso de cascalho (PBR) |
| `concrete_floor_02`, `concrete_wall_001`, `brick_wall_001`, `brown_planks_03` | pisos e paredes (PBR) |
| `kloofendal_48d_partly_cloudy_puresky` | céu (HDRI) |

**Sons (gravações em OGG, em `assets/sons/`)**

| Sons | Fonte | Usado para |
|---|---|---|
| tiro de 9 mm (Walther PPQ) | The Free Firearm Sound Library, OpenGameArt | tiro da Glock |
| tiro de AK-47 | The Free Firearm Sound Library, OpenGameArt | tiro do AK-47 |
| carregador de pistola, carregador de fuzil, ferrolho (cock de espingarda) | pacotes de recarga, OpenGameArt | recargas e ciclo do AK |
| passos em concreto, grama e cascalho | pacotes de passos, OpenGameArt (Fantozzi, DifferentSteps) | passos |

A grama é um campo de instancing (MultiMesh) com shader de vento (`scripts/grama.gd`, `shaders/grama.gdshader`).

## Ainda falta

- **Glock 19:** o pedido era a G19, mas não há modelo CC0 baixável daqui. O jogo usa a **Glock 18**, que é da mesma família (a G18 tem tiro seletivo; no jogo ela é semiautomática, como a G19). Se você baixar um modelo de G19 CC0 pelo navegador, ele pode entrar no lugar da G18 (`MODELOS_ARMA` em `scripts/jogador.gd`).
- **Tiro de 9 mm:** é uma Walther PPQ 9 mm, não uma Glock. A diferença é pequena, mas existe.
- **Ciclo do fuzil:** o ferrolho do AK é um cock de espingarda, como substituto.
- **AK-47 sem textura:** o modelo tem cor única.
- **Cascalho:** um único passo gravado (o tom varia a cada passo).
- **Casa e armazém:** montados com blocos e objetos reais; não são modelos de prédio.
- **Multiplayer.**
- **Animações** de personagem e de arma.
- **Teste em celular de verdade:** os controles de toque e o realismo são testados headless, com toques simulados e capturas de tela. O APK ainda precisa ser instalado e jogado num aparelho; a lente, a grama e o balanço não foram avaliados num celular.
- **Mira no peito:** a Glock e o AK-47 usam a mesma posição e o mesmo zoom (`POSICAO_MIRA`, `FOV_MIRA`), sem calibração por arma.
- **Ícone do app:** usa o padrão do Godot.

## Onde mexer

- `scripts/arma.gd`: números das armas (`CATALOGO`: dano, cadência, recuo, precisão, pente, preço).
- `scripts/partida.gd`: regras de rodada, prêmios e compra (`ITENS_COMPRA`: AK-47 e colete).
- `scripts/bot.gd`: visão, reação e tiro dos bots.
- `scripts/jogador.gd`: passos, balanço, pouso e o modelo na mão (`MODELOS_ARMA`: cena, giro, deslocamento e ponta do cano); a mira livre (`ZONA_MIRA_LIVRE`, `RETORNO_MIRA_LIVRE`) e o laser (`_atualizar_laser()`).
- `scripts/mapa.gd`: o cenário. `_casa()`, `_armazem()` e `_quintal()` montam cada área; `OBJETOS` tem os modelos com a colisão medida; `ZONA_GRAMA` e `ZONA_CASCALHO` marcam os pisos; `MATERIAIS` tem as texturas PBR; `pontos_patrulha`, `nascimento_azul` e `nascimento_laranja` ficam no topo da classe.
- `scripts/sons.gd`: escolhe os arquivos de som (`PASSOS` para os passos, funções `tiro_9mm()`, `tiro_ak47()`, `recarga_pistola()`, `recarga_fuzil()` e `ferrolho()`).
- `scripts/grama.gd` e `shaders/grama.gdshader`: o campo de grama e o vento.
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro, inclusive o olho de peixe).
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular (posição e tamanho).

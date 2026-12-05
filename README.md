# BodyCam

Mata-mata em equipe, em primeira pessoa, com a visão de uma câmera corporal (bodycam): REC, relógio, granulado, vinheta e lente olho de peixe na tela. Feito em Godot 4.6, para Android e desktop.

**Estado:** protótipo jogável contra bots. Cinco contra seis, rodadas de compra e combate, economia (abates e prêmio de rodada), três armas e colete. Ainda não tem multiplayer.

## Como abrir e jogar

1. Abra a pasta no Godot 4.6 e aperte F5 (cena principal: `scenes/principal.tscn`).
2. Controles: W A S D andar, Shift correr, Ctrl agachar, Espaço pular, botão esquerdo atirar, botão direito mirar, R recarregar, B abre a compra (1, 2, 3 compram), Esc solta o mouse.
3. Na fase de compra você fica parado. Na rodada ao vivo, o time que sobrar vence; se o tempo acabar com os dois times vivos, vence o Azul (defesa).

### Movimento e câmera

- **Passos:** a cada passo, um som do piso sob o pé (concreto ou cascalho; a grama tem o seu). Agachado ou mirando, os passos são curtos e táticos. Andando, passos normais. Correndo, passadas longas com balanço forte e leve rolagem da câmera e campo de visão um pouco mais aberto.
- **Pouso:** cair de uma altura afunda a câmera e toca um baque.
- **Recarga:** o carregador tem seu som de encaixe; o fuzil fecha o ferrolho depois de carregar.
- **Lente:** a tela é curvada como uma GoPro (olho de peixe). O valor está no shader `shaders/bodycam.gdshader` (`fisheye`, padrão 0,35).

### No celular

- Joystick no canto inferior esquerdo anda. Arrastar na metade direita da tela gira o olhar.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, CORRER (segurar), RECARGA e COMPRA. Com o menu de compra aberto, os itens aparecem à esquerda.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet, pasta `tests/` fora do pacote).

## Testes

```
GODOT=/caminho/do/godot bash tests/rodar_testes.sh
```

Roda sete testes headless (armas, som, combate, câmera corporal, a partida inteira com bots, os controles de toque e o realismo: sons, passos, grama, lajes de superfície, balanço e lente). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

## Assets e créditos

Tudo abaixo é **CC0** (domínio público), baixado do [Poly Haven](https://polyhaven.com), na resolução 1K:

| Asset | Onde | Usado para |
|---|---|---|
| `service_pistol` (polyhaven.com/a/service_pistol) | `assets/modelos/` | modelo da pistola na mão |
| `bolt_action_rifle_7_62` (polyhaven.com/a/bolt_action_rifle_7_62) | `assets/modelos/` | modelo do fuzil na mão |
| `concrete_road_barrier` (polyhaven.com/a/concrete_road_barrier) | `assets/modelos/` | barreira de concreto (cobertura) |
| `old_military_crate` (polyhaven.com/a/old_military_crate) | `assets/modelos/` | caixa militar (cobertura) |
| `aerial_grass_rock` | `assets/texturas/` | piso de grama (PBR: cor, normal, rugosidade) |
| `bicolour_gravel` | `assets/texturas/` | piso de cascalho (PBR) |
| `concrete_floor_02`, `concrete_wall_001`, `brick_wall_001`, `brown_planks_03` | `assets/texturas/` | piso e paredes (PBR) |
| `kloofendal_48d_partly_cloudy_puresky` | `assets/ceu/` | céu (HDRI) |

Os sons são **sintetizados em código** (`scripts/sons.gd`): tiro de 9 mm, tiro de fuzil com reverberação, encaixe de carregador, ferrolho, passos em concreto e cascalho. Não são gravações.

A grama é um campo de instancing (MultiMesh) com shader de vento (`scripts/grama.gd`, `shaders/grama.gdshader`). A casa e o armazém não foram baixados: o mapa é montado com blocos e as coberturas são os modelos acima.

## Onde mexer

- `scripts/arma.gd`: números das armas (dano, cadência, recuo, precisão, preço).
- `scripts/partida.gd`: regras de rodada, prêmios e compra.
- `scripts/bot.gd`: visão, reação e tiro dos bots.
- `scripts/jogador.gd`: passos, balanço, pouso, modelo da arma na mão (`MODELOS_ARMA`: cena, giro e ponta do cano).
- `scripts/mapa.gd`: piso, paredes, zonas de grama e cascalho (`ZONA_GRAMA`, `ZONA_CASCALHO`), coberturas e materiais PBR (`MATERIAIS`).
- `scripts/grama.gd` e `shaders/grama.gdshader`: o campo de grama e o vento.
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro, inclusive o olho de peixe).
- `scripts/sons.gd`: todos os sons sintetizados (tiro, recarga, passos). Quando houver gravações reais, troque o stream aqui.
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular (posição e tamanho).

## Ainda falta

- Modelo de **Glock 19** e de **AK-47** com licença CC0: não achamos um na fonte usada. Hoje a pistola é a Service Pistol (Poly Haven) e o fuzil é o Bolt Action Rifle 7.62, que é um fuzil de ferrolho, não um AK. A submetralhadora ainda é uma caixa de cor.
- Casa e armazém abandonado como modelos 3D: o mapa é montado com blocos e props.
- Sons gravados de tiro e recarga (hoje são sintetizados).
- Animações de personagem e de arma.
- Multiplayer.
- Teste em celular de verdade: os controles de toque e o realismo são testados headless, com toques simulados e capturas de tela. O APK ainda precisa ser instalado e jogado num aparelho; a lente, a grama e o balanço não foram avaliados num celular.
- Ícone do app: usa o padrão do Godot.

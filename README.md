# BodyCam

Mata-mata em equipe, em primeira pessoa, com a visão de uma câmera corporal (bodycam): REC, relógio, granulado e vinheta na tela. Feito em Godot 4.6, para Android e desktop.

**Estado:** protótipo jogável contra bots. Cinco contra seis, rodadas de compra e combate, economia (abates e prêmio de rodada), três armas e colete. Ainda não tem multiplayer.

## Como abrir e jogar

1. Abra a pasta no Godot 4.6 e aperte F5 (cena principal: `scenes/principal.tscn`).
2. Controles: W A S D andar, Shift correr, Ctrl agachar, Espaço pular, botão esquerdo atirar, botão direito mirar, R recarregar, B abre a compra (1, 2, 3 compram), Esc solta o mouse.
3. Na fase de compra você fica parado. Na rodada ao vivo, o time que sobrar vence; se o tempo acabar com os dois times vivos, vence o Azul (defesa).

### No celular

- Joystick no canto inferior esquerdo anda. Arrastar na metade direita da tela gira o olhar.
- Botões: ATIRAR, MIRAR, AGACHAR, PULAR, CORRER (segurar), RECARGA e COMPRA. Com o menu de compra aberto, os itens aparecem à esquerda.
- Os controles aparecem só em Android e iOS. No desktop o jogo usa teclado e mouse, como antes.
- Gerar o APK de teste (debug): `godot --headless --path . --export-debug Android build/bodycam.apk`. O preset está em `export_presets.cfg` (arm64, sem permissão de internet).

## Testes

```
GODOT=/caminho/do/godot bash tests/rodar_testes.sh
```

Roda seis testes headless (armas, som, combate, câmera corporal, a partida inteira com bots e os controles de toque). Passa só se nenhum teste falhar e nenhum log tiver erro de script ou de shader.

## Onde mexer

- `scripts/arma.gd`: números das armas (dano, cadência, recuo, precisão, preço).
- `scripts/partida.gd`: regras de rodada, prêmios e compra.
- `scripts/bot.gd`: visão, reação e tiro dos bots.
- `scripts/bodycam.gd` e `shaders/bodycam.gdshader`: a câmera corporal (HUD e filtro).
- `scripts/sons.gd`: o tiro sintetizado. Quando houver gravações reais de tiro, troque o stream aqui.
- `scripts/toque.gd`: o joystick, o arrasto para olhar e os botões do celular (posição e tamanho).

## Ainda falta

- Texturas e modelos de verdade (hoje são caixas e cores lisas).
- Sons de tiro gravados.
- Animações de personagem e de arma.
- Multiplayer.
- Teste em celular de verdade: os controles de toque são testados headless (toques simulados). O APK ainda precisa ser instalado e jogado num aparelho.
- Ícone do app: usa o padrão do Godot.

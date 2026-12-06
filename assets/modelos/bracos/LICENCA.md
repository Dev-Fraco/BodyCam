# Braços do soco (PSX First Person Arms, licença não verificada)

- `bracos_soco.glb`: montado a partir de dois arquivos enviados pelo usuário, pelo script `tools/montar_bracos_soco.py`
  (Blender 4.0.2, em modo de fundo):
  - `arms_rig.fbx`, do pacote *PSX First Person Arms* (o zip enviado pelo usuário, `psx-first-person-arms.zip`). Dele vêm o
    esqueleto (67 ossos) e os clipes `guard_idle`, `jab.L` e `jab.R`. O autor e a licença do pacote **não foram verificados**:
    o arquivo não traz essa informação. A imagem `arms_01.png` do pacote não é usada.
  - `FP_ScarH.fbx`, do usuário: a malha `FPS_Hands` (os braços em primeira pessoa, os mesmos da pistola e do SCAR-H), com os
    pesos dos ossos do SCAR passados para os ossos do PSX pelo nome. A licença dele não foi verificada, como no resto de
    `assets/modelos/scar/`.
- Clipes no GLB e o que são no jogo:
  - `guarda` (2,167 s, em loop): o `guard_idle` do pacote, o punho fechado parado.
  - `soco_esquerdo` e `soco_direito` (1 s cada): os `jab.L` e `jab.R` do pacote. Um toca por soco, alternando o braço, na
    velocidade que os faz caber na cadência de 0,45 s (ver `_tocar_jab` em `scripts/jogador.gd`).
  - `andar` (1 s, em loop): não existe no pacote. O script faz um ciclo a partir da guarda: os braços balançam com
    `AMPLITUDE_BRACO` e o conjunto sobe com `SUBIDA_ANDAR` a cada passo (30 quadros por segundo; um ciclo são dois passos).
- As texturas da malha são `assets/modelos/scar/FPS_Hands_D.png`, `FPS_Hands_N.png` e `FPS_Hands_AO.png`, ligadas em
  `MODELOS_ARMA` (`scripts/jogador.gd`), e não no arquivo do GLB.
- A escala do GLB é a do metro (escala 1,0 em `MODELOS_ARMA`); o deslocamento põe os braços na frente da câmera.

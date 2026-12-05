# Pistola em primeira pessoa (CC-BY 4.0)

- `pistola_fp.glb`: montado a partir do pacote *FPS Character Animation Pack Pistol*, de Cristian David Duque Camacho
  (https://sketchfab.com/DuqueCD7), licença CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Fonte:
  https://sketchfab.com/3d-models/fps-character-animation-pack-pistol-e2815a5bea3a4e3895b3c29a2586e671
  (título no arquivo: *FPS Character Animation Pack Pistol*).
- Do pacote vêm: o esqueleto da arma (13 ossos), o esqueleto do corpo (106 ossos), as animações (11 clipes) e a arma com
  textura (malha `Pistol_HIpistol_0`, com as texturas embutidas no GLB).
- Mudanças em relação ao pacote (a CC-BY pede que se indique as alterações):
  - saíram as malhas do corpo do pacote (luvas e camisa);
  - os braços em primeira pessoa são a malha `FPS_Hands` do `FP_ScarH.fbx` enviado pelo usuário (licença não verificada),
    amarrada aos ossos do esqueleto do pacote; as texturas dela são `assets/modelos/scar/FPS_Hands_D.png`,
    `FPS_Hands_N.png` e `FPS_Hands_AO.png`;
  - o clipe `Pistola` junta a recarga (`Reload`, de 0 a 2,708 s) e o disparo (`Fire`, a partir de 2,709 s), com o disparo
    começando na pose de segurar. Os outros clipes continuam no arquivo, sem uso;
  - a escala da arma (0,2455) fica em `MODELOS_ARMA` em `scripts/jogador.gd`, e não no arquivo.
- A montagem do GLB foi feita por um script de conversão que não está no repositório.

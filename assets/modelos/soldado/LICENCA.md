# Soldado (*Soldier Full Tactical Gear*, CC-BY 4.0)

- **Autor:** DanlyVostok ([perfil](https://sketchfab.com/1799danly))
- **Título:** *Soldier Full Tactical Gear*
- **Fonte:** https://sketchfab.com/3d-models/soldier-full-tactical-gear-850593a8c7114c188395ba1849a66eb9
- **Licença:** [CC-BY 4.0](http://creativecommons.org/licenses/by/4.0/). O crédito está no `README.md`, em *Assets e créditos*.
- **Modificações:** o modelo original foi cortado e reamarrado pelo script `tools/montar_soldado.py` (Blender 4.0.2, em modo de fundo):
  - `soldado_bracos.glb`: os braços em seis peças rígidas (ombro até cotovelo, cotovelo até pulso e a mão, de cada lado), com as juntas sobrepostas em 4 cm. As faces de corte foram fechadas e trianguladas. `soldado_bracos.json` guarda o comprimento de cada peça. Em tempo de execução, `scripts/soldado.gd` prende cada peça ao osso do rig da arma.
  - `soldado_corpo.glb`: a parte de baixo do corpo, da cintura para baixo, com os pés na origem.
  - `soldier_full_tactical_gear.glb`: o modelo inteiro, sem corte nem mudança. É o corpo dos bots: `criar_inteiro()` em `scripts/soldado.gd` o põe de pé, com 1,80 m, e o gira 180° para a frente ficar em -Z. Ele só tem a pose parada (`Mark_Idle_Pose`), sem animação de andar ou de tiro.
  - As texturas (`soldado_*_Image_*` e `soldier_full_tactical_gear_*`) são as do modelo original, extraídas do GLB pelo Godot. Nada foi repintado.
  - A cabeça e o tronco do soldado do jogador não entram no jogo: ele usa só os braços e a parte de baixo do corpo.

# Soldado (*Soldier Full Tactical Gear*, CC-BY 4.0)

- **Autor:** DanlyVostok ([perfil](https://sketchfab.com/1799danly))
- **Título:** *Soldier Full Tactical Gear*
- **Fonte:** https://sketchfab.com/3d-models/soldier-full-tactical-gear-850593a8c7114c188395ba1849a66eb9
- **Licença:** [CC-BY 4.0](http://creativecommons.org/licenses/by/4.0/). O crédito está no `README.md`, em *Assets e créditos*.
- **Modificações:** o modelo original foi cortado e reamarrado pelo script `tools/montar_soldado.py` (Blender 4.0.2, em modo de fundo):
  - `soldado_bracos.glb`: os braços em seis peças rígidas (ombro até cotovelo, cotovelo até pulso e a mão, de cada lado), com as juntas sobrepostas em 4 cm. As faces de corte foram fechadas e trianguladas. `soldado_bracos.json` guarda o comprimento de cada peça. Em tempo de execução, `scripts/soldado.gd` prende cada peça ao osso do rig da arma.
  - `soldado_corpo.glb`: a parte de baixo do corpo, da cintura para baixo, com os pés na origem.
  - As texturas (`soldado_*_Image_*`) são as do modelo original, extraídas do GLB pelo Godot. Nada foi repintado.
  - A cabeça e o tronco não entram no jogo.

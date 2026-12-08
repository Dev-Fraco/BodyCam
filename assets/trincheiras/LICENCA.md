# Peças de trincheira e bunker

**Autor:** HEARTGRINDER (@heartgrinder).

**Licença:** CC0 (domínio público), segundo o texto que o próprio autor deixou no pacote (`HELLO.txt`): *"This pack is released under CC0. Attribution is not required but is appreciated it."* O autor também pede que o avisem se usarem as peças, e gostaria de ver o projeto.

**Origem:** um pacote de modelos de baixo polígono, inspirado na Primeira Guerra, com trincheiras modulares e um interior de bunker, enviado pelo usuário em FBX e GLB. O `HELLO.txt` não traz o nome do pacote.

**O que está aqui:** os 39 modelos GLB do pacote, copiados para esta pasta com nomes curtos em português (por exemplo `parede_2m_a.glb`, a parede de trincheira de 2 m). Cada GLB traz as próprias texturas de cor embutidas (512 px, como o autor disse), então não há arquivos de textura soltos. Os arquivos originais do envio não foram alterados.

**Uso no projeto:**
- `scripts/pecas_trincheiras.gd`: a caixa de cada peça (mínimo e máximo, em metros), gerada por `tools/gerar_pecas_trincheiras.py` a partir dos GLB desta pasta.
- `scripts/mapa_linha_de_frente.gd` e `scenes/linha_de_frente.tscn`: o cenário que usa as peças (ver a seção *A linha de frente* do README).

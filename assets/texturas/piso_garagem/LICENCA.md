# Textura do piso da garagem (grey_plaster_03)

Quatro mapas em 4096 px. Três são usados pelo piso (`material_chao()` em `scripts/iluminacao.gd`, shader em `shaders/piso_garagem.gdshader`); o de altura fica no projeto, sem uso:

| arquivo | conteúdo |
|---|---|
| `grey_plaster_03_diff_4k.jpg` | cor (difusa), em sRGB |
| `grey_plaster_03_nor_4k.webp` | normal map, na convenção OpenGL (Y para cima da imagem) |
| `grey_plaster_03_rough_ao_4k.jpg` | rugosidade no canal R e oclusão no G (o B repete o R, e não é usado) |
| `grey_plaster_03_disp_4k.png` | altura, em 8 bits: o canal cinza do arquivo original (16 bits) normalizado para a faixa inteira de 0 a 255. O alfa do original é 1 em todo o mapa e não foi usado. O piso não carrega este mapa desde que ficou sem poças |

Os mapas de rugosidade e de oclusão enviados separadamente não estão no projeto: o R e o G do arquivo empacotado são os mesmos (correlação de 0,998 e 0,983 medida em 1024 px). O canal de altura é o mesmo do arquivo original, convertido só na profundidade de cor.

**Origem e licença: não verificadas.** Os arquivos vieram do usuário, sem a página de origem nem a licença. Antes de distribuir o jogo, conferir de onde vêm e sob qual licença.

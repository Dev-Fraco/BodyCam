# Galpão (CC0 e próprio)

O galpão usa dois tipos de material: objetos e texturas da **Poly Haven**, todos CC0, e a geometria, a máscara do sol e os
decalques gerados pelo código do projeto. Nenhuma peça exige crédito; os links são só para registro.

## Objetos (Poly Haven, CC0)

Modelos glTF em 1k, em `assets/modelos/<nome>/`:

- `steel_frame_shelves_01`: prateleira de aço. https://polyhaven.com/a/steel_frame_shelves_01
- `Barrel_01`: barril. https://polyhaven.com/a/Barrel_01
- `plastic_crate_01`: caixa de plástico. https://polyhaven.com/a/plastic_crate_01
- `wooden_crate_02`: caixa de madeira. https://polyhaven.com/a/wooden_crate_02
- `cardboard_box_01`: caixa de papelão. https://polyhaven.com/a/cardboard_box_01
- `metal_tool_chest`: caixa de ferramentas. https://polyhaven.com/a/metal_tool_chest

## Texturas (Poly Haven, CC0)

PBR em 1k, em `assets/texturas/<nome>/`: cor (diff), normal (nor_gl), rugosidade (rough) e ARM (R = oclusão, G =
rugosidade, B = metal). Cada uma cobre a superfície indicada em `TEXTURAS` de `scripts/galpao.gd`:

- `hangar_concrete_floor` (piso). https://polyhaven.com/a/hangar_concrete_floor
- `corrugated_iron` (paredes externas e teto). https://polyhaven.com/a/corrugated_iron
- `peeling_painted_wall` (parede destruída). https://polyhaven.com/a/peeling_painted_wall
- `plaster_grey_04` (divisória). https://polyhaven.com/a/plaster_grey_04
- `damaged_plaster` (entulho). https://polyhaven.com/a/damaged_plaster
- `container_side` (containers). https://polyhaven.com/a/container_side
- `weathered_planks` (barricadas de madeira). https://polyhaven.com/a/weathered_planks
- `rusty_metal_02` (pilares e portas). https://polyhaven.com/a/rusty_metal_02

## Próprio (gerado pelo código)

- `galpao.glb` e `galpao.json`: a estrutura (paredes, teto, pilares, containers, barricadas, divisória, entulho e
  aberturas) e a posição dos objetos. Gerados por `tools/montar_galpao.py` (Blender, sem interface).
- `assets/texturas/galpao/luz_sol.png`: a máscara do sol no piso, calculada pelo mesmo script.
- `assets/texturas/galpao/decalques/`: grafite (3), marca de bala (2) e rachadura (1). Gerados por
  `tools/gerar_decalques.py`; a Poly Haven não tem grafite nem marca de bala.

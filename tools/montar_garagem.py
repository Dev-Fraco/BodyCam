"""Prepara a garagem subterrânea (OBJ do Blender 3.5, enviado pelo usuário) para o jogo.

Uso, no Blender 4.0 em modo de fundo:
  blender -b --factory-startup -P tools/montar_garagem.py -- <Underground+Garage+Scene.obj> <saida.glb>

O OBJ traz 130 objetos e 40 materiais, mas não traz o MTL nem as texturas. Por isso:
- cada material ganha cor, metal e rugosidade próprios (ver estilo_do_material), e as faixas de luz ganham emissão;
- os materiais valem dos dois lados: as paredes do arquivo têm as normais para fora, e o jogador vê o interior;
- o prefixo do nome diz ao jogo o que cada objeto faz:
  "colisao_": encosta no chão e tem os dois lados da planta com pelo menos 10 cm (piso, paredes, colunas, pilha de
    pneus, escada e caixas). Ganha colisão e entra na malha de navegação dos bots (ver scripts/mapa.gd);
  "teto_": as duas lajes do teto. Ganham colisão, fora da malha de navegação (o eco mede o teto pelos raios);
  "luz_": cada faixa de luz do teto (material "light"). O jogo põe uma luz de cena no centro de cada uma;
  o resto (tubulação, cabos, letreiros) é só visual.
O GLB sai nas mesmas coordenadas do OBJ, em metros, com Y para cima.
"""
import os
import sys

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
ENTRADA, SAIDA = ARGS[0], ARGS[1]

# No Blender o alto é Z (o importador troca os eixos do OBJ, e o exportador desfaz a troca no GLB).
ALTURA_CHAO = 0.3    # m: o objeto que começa abaixo disto encosta no chão
LADO_MINIMO = 0.1    # m: menor lado da planta para ter colisão; letreiros planos e riscos ficam de fora
ALTURA_TETO = 5.0    # m: a laje do teto começa acima disto...
LAJE_MINIMA = 20.0   # m: ...e tem pelo menos isto nos dois lados da planta


def estilo_do_material(nome):
    """Cor, metal e rugosidade por nome de material (o OBJ não traz as cores originais). As cores são lineares, como o
    Godot lê o albedo: são as que aparecem no jogo."""
    n = nome.lower()
    if n.startswith("wet_road"):  # piso de concreto industrial: cinza claro e fosco (antes era molhado, quase preto)
        return {"cor": (0.22, 0.22, 0.215), "metal": 0.0, "rugosidade": 0.75}
    if n.startswith("concrete"):
        return {"cor": (0.28, 0.28, 0.27), "metal": 0.0, "rugosidade": 0.85}
    if n == "material.014":  # as quatro paredes
        return {"cor": (0.30, 0.29, 0.27), "metal": 0.0, "rugosidade": 0.9}
    if n.startswith(("metalic", "car_shader", "piston")):
        return {"cor": (0.42, 0.44, 0.47), "metal": 0.85, "rugosidade": 0.35}
    if n == "light":
        return {"cor": (0.9, 0.9, 0.9), "metal": 0.0, "rugosidade": 0.5,
            "emissao": (1.0, 0.93, 0.8), "forca": 8.0}
    if n.startswith("blinking_light"):
        return {"cor": (0.8, 0.1, 0.05), "metal": 0.0, "rugosidade": 0.4,
            "emissao": (1.0, 0.1, 0.05), "forca": 3.0}
    if n.startswith("metal_surface"):
        return {"cor": (0.12, 0.12, 0.13), "metal": 0.6, "rugosidade": 0.5}
    if n.startswith(("black_plastic", "plastic_casing")):
        return {"cor": (0.02, 0.02, 0.02), "metal": 0.0, "rugosidade": 0.5}
    if n.startswith("ladders"):
        return {"cor": (0.7, 0.45, 0.06), "metal": 0.3, "rugosidade": 0.6}
    if n.startswith("m_workshop"):  # pilha de pneus
        return {"cor": (0.02, 0.02, 0.02), "metal": 0.0, "rugosidade": 0.9}
    return {"cor": (0.12, 0.12, 0.13), "metal": 0.3, "rugosidade": 0.6}


def srgb_para_linear(c):
    """Inverso da codificação sRGB. O exportador glTF do Blender grava as cores já em sRGB; dar o valor linear aqui faz o
    Godot ler a cor que foi escrita em estilo_do_material."""
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def aplicar_estilo(mat, estilo):
    mat.use_backface_culling = False  # vira doubleSided no GLB
    mat.use_nodes = True
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return
    bsdf.inputs["Base Color"].default_value = (*(srgb_para_linear(c) for c in estilo["cor"]), 1.0)
    bsdf.inputs["Metallic"].default_value = estilo["metal"]
    bsdf.inputs["Roughness"].default_value = estilo["rugosidade"]
    if "emissao" in estilo:
        bsdf.inputs["Emission Color"].default_value = (*(srgb_para_linear(c) for c in estilo["emissao"]), 1.0)
        bsdf.inputs["Emission Strength"].default_value = estilo["forca"]


def marcar(o):
    """Põe o prefixo que diz ao jogo o que o objeto é. Devolve a categoria, para o resumo."""
    cantos = [Vector(c) for c in o.bound_box]  # depois de aplicar as transformações, é o mundo
    mn = Vector((min(c.x for c in cantos), min(c.y for c in cantos), min(c.z for c in cantos)))
    mx = Vector((max(c.x for c in cantos), max(c.y for c in cantos), max(c.z for c in cantos)))
    tam = mx - mn
    if any(m is not None and m.name.lower() == "light" for m in o.data.materials):
        o.name = "luz_" + o.name
        return "luz"
    if mn.z < ALTURA_CHAO and min(tam.x, tam.y) >= LADO_MINIMO:
        o.name = "colisao_" + o.name
        return "colisao"
    if mn.z >= ALTURA_TETO and tam.x >= LAJE_MINIMA and tam.y >= LAJE_MINIMA:
        o.name = "teto_" + o.name
        return "teto"
    return "visual"


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.obj_import(filepath=ENTRADA, forward_axis="NEGATIVE_Z", up_axis="Y")

objetos = [o for o in bpy.context.scene.objects if o.type == "MESH"]
# o OBJ não traz transformações: aplicá-las deixa explícito que as coordenadas dos vértices são as do mundo
bpy.ops.object.select_all(action="DESELECT")
for o in objetos:
    o.select_set(True)
bpy.context.view_layer.objects.active = objetos[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

padrao = bpy.data.materials.new("Padrao")
aplicar_estilo(padrao, estilo_do_material("padrao"))
for mat in list(bpy.data.materials):
    if mat != padrao:
        aplicar_estilo(mat, estilo_do_material(mat.name))

contagem = {"colisao": 0, "teto": 0, "luz": 0, "visual": 0}
triangulos = 0
for o in objetos:
    for i, mat in enumerate(o.data.materials):
        if mat is None:
            o.data.materials[i] = padrao
    if len(o.data.materials) == 0:
        o.data.materials.append(padrao)
    triangulos += sum(len(p.vertices) - 2 for p in o.data.polygons)
    contagem[marcar(o)] += 1

os.makedirs(os.path.dirname(os.path.abspath(SAIDA)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", use_selection=False, export_yup=True,
    export_apply=False, export_cameras=False, export_lights=False)

print("GARAGEM: %d objetos, %d triângulos" % (len(objetos), triangulos))
print("GARAGEM: colisão %(colisao)d, teto %(teto)d, luzes %(luz)d, visual %(visual)d" % contagem)
print("GARAGEM: %s (%.1f MB)" % (SAIDA, os.path.getsize(SAIDA) / 1e6))

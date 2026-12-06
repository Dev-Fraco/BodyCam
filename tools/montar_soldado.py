"""Prepara o soldado do jogador (Sketchfab, "Mark", full tactical gear) para o jogo.

Uso, no Blender 4.0 em modo de fundo:
  blender -b --factory-startup -P tools/montar_soldado.py -- <soldado.glb> <pasta_de_saida>

Gera, em <pasta_de_saida>:
  soldado_bracos.glb: as mangas e as luvas em seis peças rígidas: sup_L, ante_L e mao_L (ombro-cotovelo, cotovelo-pulso
    e a mão do lado esquerdo) e as do direito. Cada peça está num quadro do próprio braço: a origem é a articulação e
    +Y segue o osso. Em tempo de execução, scripts/soldado.gd prende cada peça ao osso do rig da arma; as animações e os
    esqueletos continuam os mesmos, só a malha muda.
  soldado_bracos.json: o comprimento de cada osso do braço, em metros, e a margem de sobreposição nas articulações.
  soldado_corpo.glb: a calça, as botas, o cós e as bolsas da cintura para baixo, estático, em metros, com os pés na
    origem, o "pra cima" em +Y e a frente em -Z (a direção para onde o jogador olha no Godot).

Os ossos de ombro, cotovelo e pulso vêm dos ossos "UpperarmTwist01", "ForearmTwist01" e "Hand": são os que têm matriz de
bind válida no GLB. Os ossos "Upperarm" e "Forearm" têm matriz identidade e o Blender os deixa na origem.
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:]
ORIGEM, SAIDA = ARGS[0], ARGS[1]
os.makedirs(SAIDA, exist_ok=True)

MATERIAIS_BRACOS = {"Mark_Kitel_1", "Mark_Gloves_1"}
MATERIAIS_CORPO = {"Mark_Pants_1", "Mark_Boots_2", "Mark_Kitel_1", "Mark_Pouches_1"}
REGIOES_CORPO = {"perna", "cintura", "bolsa"}
# Sobreposição, em metros, de cada peça além da articulação: cobre a fresta que aparece quando o cotovelo dobra.
MARGEM = 0.04
ARTICULACOES = {
    "L": {"ombro": "CC_Base_L_UpperarmTwist01_071", "cotovelo": "CC_Base_L_ForearmTwist01_052",
          "pulso": "CC_Base_L_Hand_055"},
    "R": {"ombro": "CC_Base_R_UpperarmTwist01_075", "cotovelo": "CC_Base_R_ForearmTwist01_078",
          "pulso": "CC_Base_R_Hand_081"},
}
PE_ESQ = "CC_Base_L_Foot_05"
PE_DIR = "CC_Base_R_Foot_022"
PONTA_PE = "CC_Base_L_ToeBase_07"
CINTURA = "CC_Base_Waist_033"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ORIGEM)

arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
ossos = arm.data.bones
malhas = [o for o in bpy.data.objects if o.type == "MESH"]


def mundo(nome):
    return arm.matrix_world @ ossos[nome].head_local


def eixo_x_do_osso(nome):
    return (arm.matrix_world.to_3x3() @ ossos[nome].matrix_local.to_3x3().col[0]).normalized()


def regiao_do_osso(nome):
    # Antes de tudo, os ossos do pé e do dedão: "_IndexToe" e "_PinkyToe" não são dedos da mão.
    if "Toe" in nome or any(k in nome for k in ("_Hip_", "_Pelvis", "_Thigh", "_Calf", "_Foot", "KneeShareBone")):
        return "perna"
    if "_Clavicle_" in nome:
        return "ombro"
    if any(k in nome for k in ("_Upperarm", "_Forearm", "_Hand_", "_Mid", "_Index", "_Ring", "_Pinky", "_Thumb",
                               "ElbowShareBone")):
        return "braco"
    if "_Waist_" in nome:
        return "cintura"
    if any(k in nome for k in ("_Spine", "_Ribs", "_Breast")):
        return "torso"
    if any(k in nome for k in ("_Neck", "_Head", "_Jaw", "_Teeth", "_Tongue", "_Eye", "_Facial")):
        return "cabeca"
    return "outro"


def regiao_do_grupo(nome):
    osso = ossos.get(nome)
    if osso is None:
        return "outro"
    if "Pouch" in nome:
        # a bolsa segue o osso em que está presa: se estiver na cintura ou na coxa, faz parte da parte de baixo
        pai = osso.parent
        while pai is not None and "Pouch" in pai.name:
            pai = pai.parent
        if pai is None:
            return "outro"
        regiao = regiao_do_osso(pai.name)
        return "bolsa" if regiao in ("cintura", "perna") else regiao
    return regiao_do_osso(nome)


def lado_do_grupo(nome):
    if "_L_" in nome:
        return "L"
    if "_R_" in nome:
        return "R"
    return None


def segmento_do_grupo(nome):
    if "Clavicle" in nome or "Upperarm" in nome:
        return "sup"
    if "Forearm" in nome or "ElbowShareBone" in nome:
        return "ante"
    return "mao"


def classificar(obj):
    """Por vértice: (região, lado, segmento) do osso que mais pesa nele."""
    nomes = {grupo.index: grupo.name for grupo in obj.vertex_groups}
    saida = []
    for v in obj.data.vertices:
        if not v.groups:
            saida.append(("outro", None, None))
            continue
        dominante = max(v.groups, key=lambda g: g.weight)
        nome = nomes[dominante.group]
        saida.append((regiao_do_grupo(nome), lado_do_grupo(nome), segmento_do_grupo(nome)))
    return saida


def materiais_do(obj):
    return {s.material.name for s in obj.material_slots if s.material}


def quadros_dos_bracos(lado):
    """Por segmento: (origem, direção, eixo_x, eixo_y) no mundo; a direção é o +Z do quadro."""
    nomes = ARTICULACOES[lado]
    p_ombro = mundo(nomes["ombro"])
    p_cotovelo = mundo(nomes["cotovelo"])
    p_pulso = mundo(nomes["pulso"])
    vetor_sup = p_cotovelo - p_ombro
    vetor_ante = p_pulso - p_cotovelo
    quadros = {}
    for seg, origem, direcao, osso in (
        ("sup", p_ombro, vetor_sup.normalized(), nomes["ombro"]),
        ("ante", p_cotovelo, vetor_ante.normalized(), nomes["cotovelo"]),
        ("mao", p_pulso, vetor_ante.normalized(), nomes["pulso"]),
    ):
        eixo_x = eixo_x_do_osso(osso)
        eixo_x = (eixo_x - direcao * eixo_x.dot(direcao)).normalized()
        eixo_y = direcao.cross(eixo_x)
        quadros[seg] = (origem, direcao, eixo_x, eixo_y)
    comprimentos = {"sup": vetor_sup.length, "ante": vetor_ante.length, "mao": vetor_ante.length}
    return quadros, comprimentos


def matriz_do_quadro(origem, direcao, eixo_x, eixo_y):
    """Leva o mundo para o quadro do segmento: coordenadas (eixo_x, eixo_y, direção), a partir da origem."""
    linhas = (eixo_x, eixo_y, direcao)
    return Matrix(tuple((v.x, v.y, v.z, -v.dot(origem)) for v in linhas) + ((0.0, 0.0, 0.0, 1.0),))


def peca(obj, faces, transformacao, nome):
    """Cópia de obj só com as faces escolhidas, no mundo e depois na transformação dada."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    if transformacao is not None:
        bm.transform(transformacao)
    apagar = [f for f in bm.faces if f.index not in faces]
    bmesh.ops.delete(bm, geom=apagar, context="FACES")
    soltas = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=soltas, context="VERTS")
    malha = bpy.data.meshes.new(nome)
    bm.to_mesh(malha)
    bm.free()
    for material in obj.data.materials:
        malha.materials.append(material)
    objeto = bpy.data.objects.new(nome, malha)
    bpy.context.collection.objects.link(objeto)
    return objeto


def unir(objetos, nome):
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objetos:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objetos[0]
    if len(objetos) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = nome
    obj.data.name = nome
    return obj


def exportar(objetos, caminho):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objetos:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objetos[0]
    bpy.ops.export_scene.gltf(filepath=caminho, export_format="GLB", use_selection=True, export_apply=False,
                              export_skins=False, export_animations=False, export_yup=True, export_tangents=True,
                              export_materials="EXPORT", export_image_format="AUTO")


# --- braços: seis peças rígidas, uma por segmento e lado, com sobreposição nas articulações ---
quadros_lado = {}
comprimentos = {}
for lado in ("L", "R"):
    quadros_lado[lado], comprimentos[lado] = quadros_dos_bracos(lado)
    print("R|bracos", lado, "ombro-cotovelo", round(comprimentos[lado]["sup"], 4),
          "cotovelo-pulso", round(comprimentos[lado]["ante"], 4))

escolhas = {(lado, seg): {} for lado in ("L", "R") for seg in ("sup", "ante", "mao")}
for obj in malhas:
    if not materiais_do(obj) & MATERIAIS_BRACOS:
        continue
    classes = classificar(obj)
    for p in obj.data.polygons:
        contagem = {}
        for vi in p.vertices:
            chave = classes[vi]
            contagem[chave] = contagem.get(chave, 0) + 1
        regiao, lado, seg = max(contagem, key=contagem.get)
        if regiao != "braco" or lado is None:
            continue
        centro = obj.matrix_world @ p.center
        destinos = [(lado, seg)]
        q = quadros_lado[lado]
        t_sup = (centro - q["sup"][0]).dot(q["sup"][1])
        t_ante = (centro - q["ante"][0]).dot(q["ante"][1])
        t_mao = (centro - q["mao"][0]).dot(q["mao"][1])
        if seg == "sup" and t_sup >= comprimentos[lado]["sup"] - MARGEM:
            destinos.append((lado, "ante"))
        elif seg == "ante":
            if t_ante <= MARGEM:
                destinos.append((lado, "sup"))
            if t_ante >= comprimentos[lado]["ante"] - MARGEM:
                destinos.append((lado, "mao"))
        elif seg == "mao" and t_mao <= MARGEM:
            destinos.append((lado, "ante"))
        for destino in destinos:
            escolhas[destino].setdefault(obj.name, set()).add(p.index)

bracos = []
for lado in ("L", "R"):
    for seg in ("sup", "ante", "mao"):
        origem, direcao, eixo_x, eixo_y = quadros_lado[lado][seg]
        transformacao = matriz_do_quadro(origem, direcao, eixo_x, eixo_y)
        pecas = []
        for obj in malhas:
            faces = escolhas[(lado, seg)].get(obj.name)
            if faces:
                pecas.append(peca(obj, faces, transformacao, f"{seg}_{lado}_{obj.name}"))
        if not pecas:
            raise SystemExit(f"R|ERRO: nenhuma face para {seg}_{lado}")
        bracos.append(unir(pecas, f"{seg}_{lado}"))
        print("R|peca", f"{seg}_{lado}", "faces", sum(len(v) for v in escolhas[(lado, seg)].values()))

with open(os.path.join(SAIDA, "soldado_bracos.json"), "w", encoding="utf-8") as f:
    json.dump({"margem": MARGEM,
               "comprimentos": {lado: {"sup": comprimentos[lado]["sup"], "ante": comprimentos[lado]["ante"],
                                       "mao": comprimentos[lado]["mao"]} for lado in ("L", "R")}},
              f, indent=2)
exportar(bracos, os.path.join(SAIDA, "soldado_bracos.glb"))

# --- corpo: da cintura para baixo, estático; pés na origem, "pra cima" em +Y e frente em -Z no Godot ---
pe_esq = mundo(PE_ESQ)
pe_dir = mundo(PE_DIR)
meio = (pe_esq + pe_dir) * 0.5
cintura = mundo(CINTURA)
cima = (cintura - meio).normalized()
frente = mundo(PONTA_PE) - pe_esq
frente = (frente - cima * frente.dot(cima)).normalized()
# Blender: frente vira +Y e cima vira +Z; no glTF, +Y de Blender vira -Z e +Z vira +Y.
direita = frente.cross(cima)
girar = Matrix((tuple(direita), tuple(frente), tuple(cima))).to_4x4()
corte_cintura = cintura.dot(cima)

pecas_corpo = []
for obj in malhas:
    if not materiais_do(obj) & MATERIAIS_CORPO:
        continue
    classes = classificar(obj)
    faces = set()
    for p in obj.data.polygons:
        contagem = {}
        for vi in p.vertices:
            regiao = classes[vi][0]
            contagem[regiao] = contagem.get(regiao, 0) + 1
        regiao = max(contagem, key=contagem.get)
        if regiao not in REGIOES_CORPO:
            continue
        if (obj.matrix_world @ p.center).dot(cima) > corte_cintura:
            continue
        faces.add(p.index)
    if faces:
        pecas_corpo.append(peca(obj, faces, None, f"corpo_{obj.name}"))

corpo = unir(pecas_corpo, "soldado_corpo")
gira3 = girar.to_3x3()
minz = min((gira3 @ v.co).z for v in corpo.data.vertices)
centro_r = gira3 @ meio
corpo.data.transform(Matrix.Translation((-centro_r.x, -centro_r.y, -minz)) @ girar)

bm = bmesh.new()
bm.from_mesh(corpo.data)
bordas = [e for e in bm.edges if e.is_boundary]
if bordas:
    bmesh.ops.holes_fill(bm, edges=bordas, sides=0)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bm.to_mesh(corpo.data)
bm.free()

xs = [v.co.x for v in corpo.data.vertices]
ys = [v.co.y for v in corpo.data.vertices]
zs = [v.co.z for v in corpo.data.vertices]
print("R|cima (mundo)", [round(v, 3) for v in cima], "frente (mundo)", [round(v, 3) for v in frente])
print("R|corpo caixa x", round(min(xs), 3), round(max(xs), 3), "y", round(min(ys), 3), round(max(ys), 3),
      "z(altura)", round(min(zs), 3), round(max(zs), 3), "vertices", len(corpo.data.vertices))
exportar([corpo], os.path.join(SAIDA, "soldado_corpo.glb"))

for objeto in bracos:
    print("R|caixa", objeto.name, "vertices", len(objeto.data.vertices), "faces", len(objeto.data.polygons))
print("R|pronto", SAIDA)

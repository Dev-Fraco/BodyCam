"""Monta os braços do soco: a malha FPS_Hands (do FP_ScarH.fbx) amarrada ao esqueleto do PSX First Person Arms.

Uso (Blender 4.0.2, em modo de fundo, a partir da raiz do projeto):
  blender -b --factory-startup -P tools/montar_bracos_soco.py -- --scar FP_ScarH.fbx --psx arms_rig.fbx --saida assets/modelos/bracos/bracos_soco.glb

Os dois FBX são os arquivos enviados pelo usuário (ver assets/modelos/bracos/LICENCA.md). A saída é o GLB que o jogo carrega.

Passos: os braços da malha do SCAR são posados, por rotação, na direção dos ossos do PSX (o braço, o antebraço e a mão
apontam para onde os do PSX apontam); a escala e a posição da malha são levadas às do PSX (metros, pelos ossos); os pesos
dos ossos do SCAR passam para os ossos do PSX pelo nome (a torção do antebraço vira o antebraço); e saem quatro clipes:
guarda (o punho fechado, parado), soco_esquerdo e soco_direito (os dois jabs do PSX) e andar (um ciclo de braços andando,
feito aqui a partir da guarda).
"""
import math
import re
import sys

import bpy
from mathutils import Matrix, Vector

# os clipes do PSX que viram clipes do jogo: o nome da ação no FBX -> o nome no GLB
CLIPES_PSX = {
    "ArmsRig|ArmsRig|guard_idle": "guarda",
    "ArmsRig|ArmsRig|jab.L": "soco_esquerdo",
    "ArmsRig|ArmsRig|jab.R": "soco_direito",
}
# o clipe andar: um ciclo de 30 quadros (30 por segundo) são dois passos, um de cada perna
QUADROS_ANDAR = 30
AMPLITUDE_BRACO = 0.12  # rad: quanto o braço balança para a frente e para trás
SUBIDA_ANDAR = 0.006  # m: quanto o conjunto sobe a cada passo
# os ossos do braço que se posam para a direção do PSX (na ordem: do ombro para a mão)
OSSOS_POSADOS = ["upper_arm", "forearm", "hand"]


def argumentos():
    extra = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    cfg = {"scar": None, "psx": None, "saida": None}
    for i, a in enumerate(extra):
        for chave in cfg:
            if a == "--" + chave:
                cfg[chave] = extra[i + 1]
    if not all(cfg.values()):
        raise SystemExit("uso: -- --scar FP_ScarH.fbx --psx arms_rig.fbx --saida bracos_soco.glb")
    return cfg


def nome_psx(nome):
    """O nome do osso do SCAR no esqueleto do PSX: palm_02.L -> palm.02.L, forearm01.R e rot_arm.R -> forearm.R."""
    m = re.match(r"^(.*?)\.([LR])(_end)?$", nome)
    if m is None:
        base, lado, fim = nome, "", ""
    else:
        base, lado, fim = m.group(1), m.group(2), m.group(3) or ""
    if base.startswith("forearm") or base.startswith("rot_arm"):
        base = "forearm"
    base = re.sub(r"_(\d{2})(?=\.|$)", r".\1", base)
    if lado:
        return base + "." + lado + fim
    return base + fim


def apagar(obj):
    dados = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if dados is not None and dados.users == 0:
        if isinstance(dados, bpy.types.Armature):
            bpy.data.armatures.remove(dados)
        elif isinstance(dados, bpy.types.Mesh):
            bpy.data.meshes.remove(dados)


def direcao_psx(rig, nome):
    osso = rig.data.bones[nome]
    return (osso.tail_local - osso.head_local).normalized()


def alinhar(rig, nome, alvo):
    """Gira o osso (com a cabeça parada) para que ele aponte para o vetor alvo, no espaço do esqueleto."""
    pb = rig.pose.bones[nome]
    cabeca = pb.head.copy()
    atual = (pb.tail - pb.head).normalized()
    giro = atual.rotation_difference(alvo.normalized()).to_matrix().to_4x4()
    pb.matrix = Matrix.Translation(cabeca) @ giro @ Matrix.Translation(-cabeca) @ pb.matrix
    bpy.context.view_layer.update()


def ajustar_escala(pontos_scar, pontos_psx):
    """Escala e posição (s, t) que levam os pontos do SCAR aos do PSX, no sentido dos mínimos quadrados."""
    n = len(pontos_scar)
    pc = sum(pontos_scar, Vector()) / n
    qc = sum(pontos_psx, Vector()) / n
    num = sum((p - pc).dot(q - qc) for p, q in zip(pontos_scar, pontos_psx))
    den = sum((p - pc).length_squared for p in pontos_scar)
    s = num / den
    t = qc - s * pc
    erro = math.sqrt(sum(((s * p + t) - q).length_squared for p, q in zip(pontos_scar, pontos_psx)) / n)
    return s, t, erro


def main():
    cfg = argumentos()
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # o esqueleto do PSX (o alvo); a malha de exemplo do PSX não serve, só o esqueleto
    bpy.ops.import_scene.fbx(filepath=cfg["psx"])
    rig_psx = bpy.data.objects["ArmsRig"]
    apagar(bpy.data.objects["ArmsMesh"])

    # a malha dos braços do SCAR, com o esqueleto dele; o corpo da arma sai
    bpy.ops.import_scene.fbx(filepath=cfg["scar"])
    rig_scar = bpy.data.objects["Dragunov_FP_Rig"]
    malha = bpy.data.objects["FPS_Hands"]
    for nome in ("BODY_MAG", "BUTTSTOCK_BARREL"):
        apagar(bpy.data.objects[nome])
    # o FBX chega com a animação da arma no quadro 1; a malha está na pose de repouso (a de amarrar), então sem animação
    rig_scar.animation_data_clear()
    for pb in rig_scar.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    assert abs(rig_scar.rotation_euler.x) + abs(rig_scar.rotation_euler.y) + abs(rig_scar.rotation_euler.z) < 1e-6
    # os dois esqueletos já chegam sem giro nem escala (só ruído de ponto flutuante): o espaço é o do esqueleto
    assert max(abs(rig_psx.matrix_world[i][j] - (1.0 if i == j else 0.0)) for i in range(4) for j in range(4)) < 1e-4

    # 1) os braços do SCAR apontam como os do PSX (a pose de repouso do PSX)
    for lado in ("L", "R"):
        for osso in OSSOS_POSADOS:
            nome = f"{osso}.{lado}"
            alinhar(rig_scar, nome, direcao_psx(rig_psx, nome))
    bpy.context.view_layer.update()

    # 2) a escala e a posição: os pontos dos ossos, já posados, no SCAR e no PSX
    pontos_scar, pontos_psx = [], []
    for lado in ("L", "R"):
        marcas = [
            (f"upper_arm.{lado}", "head"), (f"upper_arm.{lado}", "tail"),
            (f"forearm.{lado}", "head"), (f"hand.{lado}", "head"), (f"hand.{lado}", "tail"),
            (f"palm_02.{lado}", "head"), (f"f_middle_01.{lado}", "head"),
            (f"f_middle_03.{lado}_end", "tail"), (f"thumb_03.{lado}_end", "tail"),
        ]
        for nome_scar, ponto in marcas:
            pb = rig_scar.pose.bones[nome_scar]
            p = rig_scar.matrix_world @ (pb.head if ponto == "head" else pb.tail)
            osso_psx = rig_psx.data.bones[nome_psx(nome_scar)]
            q = osso_psx.head_local if ponto == "head" else osso_psx.tail_local
            pontos_scar.append(p.copy())
            pontos_psx.append(q.copy())
    s, t, erro = ajustar_escala(pontos_scar, pontos_psx)
    print(f"ESCALA s={s:.5f}  erro médio dos pontos={erro:.5f} m  pontos={len(pontos_scar)}")
    assert 0.02 < s < 0.5, s
    assert erro < 0.03, erro
    transf = Matrix.Translation(t) @ Matrix.Diagonal(Vector((s, s, s, 1.0)))

    # 3) a malha posada, com a pose já aplicada (o modificador de braço vira a malha)
    bpy.context.view_layer.objects.active = malha
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    malha.select_set(True)
    modificador = [m for m in malha.modifiers if m.type == "ARMATURE"][0]
    bpy.ops.object.modifier_apply(modifier=modificador.name)
    print("MALHA vértices:", len(malha.data.vertices))

    # 4) os pesos: os ossos do SCAR viram os do PSX (os de torção do antebraço contam no antebraço)
    ossos_psx = {b.name for b in rig_psx.data.bones}
    grupos_src = [g.name for g in malha.vertex_groups]
    mapa = {}
    for nome in grupos_src:
        destino = nome_psx(nome)
        if destino not in ossos_psx:
            destino = destino.replace("_end", "")
        if destino not in ossos_psx:
            raise SystemExit(f"osso sem par no PSX: {nome} -> {destino}")
        mapa[nome] = destino
    print("MAPA", {k: v for k, v in mapa.items() if k != v})
    pesos = {}
    for v in malha.data.vertices:
        d = {}
        for g in v.groups:
            destino = mapa[malha.vertex_groups[g.group].name]
            d[destino] = d.get(destino, 0.0) + g.weight
        maiores = sorted(d.items(), key=lambda kv: kv[1], reverse=True)[:4]
        total = sum(w for _, w in maiores)
        pesos[v.index] = {k: w / total for k, w in maiores} if total > 0.0 else {}
    for g in list(malha.vertex_groups):
        malha.vertex_groups.remove(g)
    grupos = {}
    for d in pesos.values():
        for nome in d:
            if nome not in grupos:
                grupos[nome] = malha.vertex_groups.new(name=nome)
    for indice, d in pesos.items():
        for nome, w in d.items():
            grupos[nome].add([indice], w, "REPLACE")
    print("GRUPOS", len(grupos))

    # 5) a malha vai para o espaço do PSX (metros): tira o pai e aplica a transformação nos vértices
    m_final = transf @ malha.matrix_world
    malha.parent = None
    malha.matrix_world = Matrix.Identity(4)
    for v in malha.data.vertices:
        v.co = m_final @ v.co
    malha.data.update()
    apagar(rig_scar)

    # 6) a malha passa a ser amarrada ao esqueleto do PSX, na pose de repouso dele
    mod = malha.modifiers.new("Armature", "ARMATURE")
    mod.object = rig_psx
    malha.parent = rig_psx
    bbox = [v.co.copy() for v in malha.data.vertices]
    print("BBOX malha (m) min", tuple(round(c, 3) for c in (min(p.x for p in bbox), min(p.y for p in bbox), min(p.z for p in bbox))),
          "max", tuple(round(c, 3) for c in (max(p.x for p in bbox), max(p.y for p in bbox), max(p.z for p in bbox))))

    # 7) os clipes: guarda e os dois jabs vêm do PSX; andar é feito aqui, a partir da guarda
    for acao in list(bpy.data.actions):
        if acao.name not in CLIPES_PSX:
            bpy.data.actions.remove(acao)
    rig_psx.animation_data_create()
    for nome_fbx, nome_novo in CLIPES_PSX.items():
        acao = bpy.data.actions[nome_fbx]
        acao.name = nome_novo
        acao.id_root = "OBJECT"
    guarda = bpy.data.actions["guarda"]
    cena = bpy.context.scene
    cena.render.fps = 30
    cena.render.fps_base = 1.0
    rig_psx.animation_data.action = guarda
    cena.frame_set(1)
    bpy.context.view_layer.update()
    base = {}
    for pb in rig_psx.pose.bones:
        base[pb.name] = pb.matrix_basis.copy()
    andar = bpy.data.actions.new("andar")
    andar.id_root = "OBJECT"
    rig_psx.animation_data.action = andar
    ordem = [pb.name for pb in rig_psx.pose.bones]
    for quadro in range(0, QUADROS_ANDAR + 1):
        th = 2.0 * math.pi * quadro / QUADROS_ANDAR
        for nome in ordem:
            rig_psx.pose.bones[nome].matrix_basis = base[nome]
        raiz = rig_psx.pose.bones["root"]
        raiz.location = raiz.location + Vector((0.0, SUBIDA_ANDAR * (1.0 - math.cos(2.0 * th)) / 2.0, 0.0))
        bpy.context.view_layer.update()
        for lado, sinal in (("L", 1.0), ("R", -1.0)):
            pb = rig_psx.pose.bones[f"upper_arm.{lado}"]
            cabeca = pb.head.copy()
            giro = Matrix.Rotation(sinal * AMPLITUDE_BRACO * math.sin(th), 4, "Z")
            pb.matrix = Matrix.Translation(cabeca) @ giro @ Matrix.Translation(-cabeca) @ pb.matrix
            bpy.context.view_layer.update()
        for nome in ordem:
            pb = rig_psx.pose.bones[nome]
            pb.keyframe_insert(data_path="location", frame=quadro, group=nome)
            propriedade = "rotation_quaternion" if pb.rotation_mode == "QUATERNION" else "rotation_euler"
            pb.keyframe_insert(data_path=propriedade, frame=quadro, group=nome)
    rig_psx.animation_data.action = guarda
    print("ACOES", sorted((a.name, a.frame_range[0], a.frame_range[1]) for a in bpy.data.actions))

    # 8) o GLB: só o esqueleto e a malha, com os clipes
    for obj in bpy.context.view_layer.objects:
        obj.select_set(obj in (rig_psx, malha))
    bpy.context.view_layer.objects.active = rig_psx
    bpy.ops.export_scene.gltf(
        filepath=cfg["saida"],
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_yup=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
    )
    print("GLB salvo:", cfg["saida"])


main()

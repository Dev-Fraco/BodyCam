"""Monta o galpão do canto sudeste do campo no Blender (sem interface) e grava o que o Godot lê.

Uso:  blender -b --factory-startup -P tools/montar_galpao.py

Tudo é descrito em medidas do jogo: x e z no chão, y para cima, em metros. O Blender tem Z para cima e Y = -z do jogo;
caixa() faz essa troca, e o GLB sai já no sistema do Godot.

Saídas (em assets/):
  modelos/galpao/galpao.glb    a geometria, um objeto por material: piso, parede_externa, parede_destruida, divisoria,
                               teto, claraboia, vidro, porta, pilar, container, madeira, entulho
  modelos/galpao/galpao.json   o que o Godot instancia: os objetos reais (Poly Haven), os decalques, os feixes de sol
                               e uma amostra de sombra para o teste
  texturas/galpao/luz_sol.png  máscara do sol no piso (claro onde o sol chega), suavizada

O sol é calculado aqui com as mesmas caixas que o Godot tem como colisão: cada ponto do piso lança um raio na direção
do sol, e o que o raio bate é sombra. A luz cai onde a geometria deixa, e o teste confere isso no Godot.
As caixas invisíveis da borda do campo não entram no cálculo: no jogo elas não têm malha, então não projetam sombra.
"""
import bmesh
import bpy
import json
import math
import os
import random
import struct
import zlib
from mathutils import Matrix, Vector

RAIZ = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SAIDA_GLB = os.path.join(RAIZ, "assets", "modelos", "galpao", "galpao.glb")
SAIDA_JSON = os.path.join(RAIZ, "assets", "modelos", "galpao", "galpao.json")
SAIDA_LUZ = os.path.join(RAIZ, "assets", "texturas", "galpao", "luz_sol.png")

# Pegada (x0, z0, x1, z1): a mesma de Galpao.PEGADA no Godot. O galpão ocupa o canto sudeste do campo.
X0, Z0, X1, Z1 = 12.5, 5.5, 27.5, 16.5
ESP = 0.3  # espessura das paredes externas
DESCIDA = -1.5  # as paredes descem abaixo do chão: se o terreno ondular em volta, não sobra fresta
ALTURA = 7.0  # topo das paredes = face de baixo do teto
TETO = 0.3  # espessura do teto (y de 7,0 a 7,3)
PISO = 0.05  # face de cima do piso (o terreno sob o galpão é plano, em y = 0)
IX0, IX1 = X0 + ESP, X1 - ESP  # interior: x de 12,8 a 27,2
IZ0, IZ1 = Z0 + ESP, Z1 - ESP  # interior: z de 5,8 a 16,2
PASSO_LUZ = 0.1  # metros por pixel da máscara de sol
RAIO_SUAVE = 2  # pixels de suavização da borda da sombra (0,2 m)
ROTACAO_SOL = (-42.0, 28.0, 0.0)  # igual a Galpao.ROTACAO_SOL no Godot (a luz do principal)

# Claraboias (translúcidas) no teto, janelas baixas na parede leste e a porta de enrolar no sul
CLARABOIAS = [(16.2, 18.6, 13.0, 15.4), (20.8, 23.2, 13.0, 15.4), (24.4, 26.8, 13.0, 15.4)]
JANELAS = [(8.4, 10.2), (12.0, 13.8), (14.4, 15.8)]  # (z0, z1) das janelas da parede leste: peitoril 1,1 m, topo 2,7 m
PORTA = (19.0, 22.6)  # (x0, x1) da porta de enrolar, na parede sul, até 3,4 m de altura

# Tamanho de cada modelo do Poly Haven (CC0), em metros, e onde fica a origem dele: (x, altura, z, cx, pé, cz). Medido no
# próprio GLB, em escala 1:1, pela caixa das malhas com a transformação dos nós (o mesmo que o Godot carrega). cx e cz são
# o centro da caixa em relação à origem, e pé é a base (y mínimo). Ver prop().
MEDIDAS = {
    "Barrel_01": (0.563, 0.880, 0.563, -0.000, -0.007, 0.000),
    "plastic_crate_01": (0.298, 0.264, 0.408, 0.000, 0.000, 0.000),
    "wooden_crate_02": (0.529, 0.464, 1.166, 0.000, -0.010, -0.000),
    "cardboard_box_01": (0.387, 0.342, 0.516, 0.001, -0.007, 0.033),
    "metal_tool_chest": (0.685, 0.652, 0.407, -0.027, 0.001, 0.006),
    "steel_frame_shelves_01": (10.974, 21.405, 5.021, 0.000, -0.011, 0.000),
    "industrial_storage_cart": (1.603, 1.377, 1.103, 0.000, 0.002, 0.000),
    "concrete_road_barrier_02": (1.565, 1.112, 0.442, 0.007, -0.003, -0.033),
    "portable_generator": (0.818, 0.577, 0.564, -0.005, 0.000, 0.000),
    "propane_tank": (0.337, 0.554, 0.337, 0.000, 0.000, 0.000),
    "old_tyre": (0.600, 0.600, 0.165, 0.000, -0.300, 0.000),
    "wooden_barrels_01": (4.440, 0.957, 3.345, -0.112, -0.040, -0.260),
    "worn_metal_rack": (0.915, 1.900, 0.600, -0.002, 0.000, 0.000),
    "oil_tin": (0.115, 0.205, 0.154, -0.009, -0.001, -0.001),
}

# Partes que formam a casca do galpão: não são checadas contra os objetos de dentro (ver verificar_sobreposicoes).
CASCA = {"piso", "parede_externa", "parede_destruida", "teto", "porta", "claraboia", "vidro"}


def direcao_do_sol():
    """Do galpão para o sol. O nó de luz anda em -Z, então o sol fica no +Z do nó (rotação YXZ, como no Godot)."""
    r = Matrix.Rotation(math.radians(ROTACAO_SOL[1]), 3, "Y") @ Matrix.Rotation(math.radians(ROTACAO_SOL[0]), 3, "X")
    return (r @ Vector((0.0, 0.0, 1.0))).normalized()


SOL = direcao_do_sol()

GRUPOS = {}  # nome do grupo -> malha (bmesh) que vira um objeto do GLB
SOLIDOS = []  # (grupo, x0, y0, z0, x1, y1, z1) de cada caixa com malha que faz sombra e bloqueia o corpo
PROPS = []  # objetos reais: modelo do Poly Haven, posição, giro, escala e a caixa de colisão (tamanho sem giro)
DECALQUES = []  # grafite, marca de bala e rachadura: textura, centro, normal (para fora da parede) e tamanho
FEIXES = []  # feixes de sol: a abertura (4 cantos) e a mesma abertura projetada no piso


def grupo(nome):
    if nome not in GRUPOS:
        GRUPOS[nome] = bmesh.new()
    return GRUPOS[nome]


def caixa(nome, x0, x1, y0, y1, z0, z1, sombra=True):
    """Uma caixa alinhada aos eixos, em coordenadas do jogo (x, altura y, z)."""
    cx, cy, cz = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
    # Blender: o eixo Y é o -z do jogo e o Z é a altura
    m = Matrix.Translation(Vector((cx, -cz, cy))) @ Matrix.Diagonal(Vector((x1 - x0, z1 - z0, y1 - y0, 1.0)))
    bmesh.ops.create_cube(grupo(nome), size=1.0, matrix=m)
    if sombra:
        SOLIDOS.append((nome, x0, y0, z0, x1, y1, z1))


def cortar(retangulo, furo):
    """O retângulo (a0, a1, b0, b1) menos o furo: a lista de pedaços que sobram."""
    a0, a1, b0, b1 = retangulo
    f0, f1, g0, g1 = furo
    if f1 <= a0 or f0 >= a1 or g1 <= b0 or g0 >= b1:
        return [retangulo]
    pecas = []
    if f0 > a0:
        pecas.append((a0, f0, b0, b1))
    if f1 < a1:
        pecas.append((f1, a1, b0, b1))
    m0, m1 = max(a0, f0), min(a1, f1)
    if g0 > b0:
        pecas.append((m0, m1, b0, g0))
    if g1 < b1:
        pecas.append((m0, m1, g1, b1))
    return pecas


def recortar(retangulo, furos):
    pecas = [retangulo]
    for furo in furos:
        pecas = [p for r in pecas for p in cortar(r, furo)]
    return pecas


def parede_z(nome, x0, x1, z0, z1, y0, y1, furos=()):
    """Parede num plano de z constante (espessura de z0 a z1). Os furos são (x0, x1, y0, y1)."""
    for a0, a1, b0, b1 in recortar((x0, x1, y0, y1), furos):
        caixa(nome, a0, a1, b0, b1, z0, z1)


def parede_x(nome, x0, x1, z0, z1, y0, y1, furos=()):
    """Parede num plano de x constante (espessura de x0 a x1). Os furos são (z0, z1, y0, y1)."""
    for a0, a1, b0, b1 in recortar((z0, z1, y0, y1), furos):
        caixa(nome, x0, x1, b0, b1, a0, a1)


def barricada(x0, x1, z0, z1):
    """Barricada de tábuas: cinco tábuas empilhadas e um pé em cada ponta, do piso a 1,25 m."""
    for k in range(5):
        y = PISO + 0.25 * k
        caixa("madeira", x0, x1, y, y + 0.2, z0, z1)
    if (z1 - z0) >= (x1 - x0):
        caixa("madeira", x0, x1, 0.0, 1.35, z0, z0 + 0.12)
        caixa("madeira", x0, x1, 0.0, 1.35, z1 - 0.12, z1)
    else:
        caixa("madeira", x0, x0 + 0.12, 0.0, 1.35, z0, z1)
        caixa("madeira", x1 - 0.12, x1, 0.0, 1.35, z0, z1)


def construir_predio(rng):
    # piso: laje de concreto. O topo fica em PISO; a base some no terreno. Não faz sombra (o sol vem de cima).
    caixa("piso", X0, X1, DESCIDA, PISO, Z0, Z1, sombra=False)

    # norte: parede externa com um buraco alto (de bala ou de demolição)
    parede_z("parede_externa", X0, X1, Z0, IZ0, DESCIDA, ALTURA, furos=[(25.2, 26.0, 5.0, 6.2)])

    # sul: a porta de enrolar, aberta e recolhida no alto, com a caixa do motor por cima do vão
    parede_z("parede_externa", X0, X1, IZ1, Z1, DESCIDA, ALTURA, furos=[(PORTA[0], PORTA[1], DESCIDA, 3.4)])
    caixa("porta", PORTA[0] - 0.1, PORTA[1] + 0.1, 3.4, 3.8, IZ1, Z1)

    # leste: duas janelas baixas, com vidro (o sol entra por elas)
    parede_x("parede_externa", IX1, X1, Z0, Z1, DESCIDA, ALTURA, furos=[(a, b, 1.1, 2.7) for a, b in JANELAS])
    for a, b in JANELAS:
        caixa("vidro", IX1 + 0.06, IX1 + 0.08, 1.1, 2.7, a, b, sombra=False)

    # oeste: parede destruída. Uma passagem grande, uma fresta rente ao chão e o topo partido em pedaços
    furos = [(7.5, 10.5, DESCIDA, 2.6), (12.9, 13.7, DESCIDA, 1.1)]
    for k in range(22):
        z0 = Z0 + 0.5 * k
        furos.append((z0, z0 + 0.5, rng.uniform(5.0, 6.8), ALTURA + 0.5))
    parede_x("parede_destruida", X0, IX0, Z0, Z1, DESCIDA, ALTURA, furos=furos)

    # teto com três claraboias: o retângulo do teto menos os vãos, e um painel translúcido em cada vão
    for a0, a1, b0, b1 in recortar((X0, X1, Z0, Z1), CLARABOIAS):
        caixa("teto", a0, a1, ALTURA, ALTURA + TETO, b0, b1)
    for a0, a1, b0, b1 in CLARABOIAS:
        caixa("claraboia", a0, a1, ALTURA, ALTURA + TETO, b0, b1, sombra=False)

    # divisória de drywall: a sala da quina nordeste, com porta, um rasgo no alto e um buraco de bala
    parede_x("divisoria", 21.94, 22.06, IZ0, 10.0, 0.0, 2.8, furos=[(7.6, 8.9, 0.0, 2.1), (6.8, 7.4, 2.1, 3.0)])
    parede_z("divisoria", 22.0, IX1, 9.94, 10.06, 0.0, 2.8, furos=[(24.1, 24.7, 1.0, 1.9)])

    # pilares de aço, do piso ao teto
    for x, z in ((14.2, 6.3), (21.4, 6.3), (14.2, 15.3), (21.4, 15.3)):
        caixa("pilar", x - 0.15, x + 0.15, 0.0, ALTURA, z - 0.15, z + 0.15)

    # containers de 20 pés (6,06 x 2,44 x 2,59 m): dois empilhados no sul e um encostado na parede leste
    caixa("container", 14.6, 20.66, 0.0, 2.59, 12.9, 15.34)
    caixa("container", 14.6, 20.66, 2.59, 5.18, 12.9, 15.34)
    caixa("container", 23.3, 25.74, 0.0, 2.59, 10.1, 16.16)

    # barricadas de tábua: uma na entrada da parede oeste, outra no centro-leste
    barricada(14.0, 14.12, 9.0, 11.4)
    barricada(22.5, 22.62, 11.0, 13.4)


def entulho(rng):
    """Pedaços de reboco e concreto no chão, junto da parede oeste (nunca mais de 35 cm)."""
    for _ in range(14):
        x = rng.uniform(12.85, 13.5)
        z = rng.uniform(7.6, 10.4)
        sx, sz = rng.uniform(0.15, 0.35), rng.uniform(0.15, 0.35)
        sy = rng.uniform(0.08, 0.22)
        caixa("entulho", x, x + sx, PISO, PISO + sy, z, z + sz)
    for _ in range(6):
        x = rng.uniform(12.85, 13.2)
        z = rng.uniform(12.9, 13.5)
        sx, sz = rng.uniform(0.15, 0.3), rng.uniform(0.15, 0.3)
        sy = rng.uniform(0.08, 0.2)
        caixa("entulho", x, x + sx, PISO, PISO + sy, z, z + sz)


def prop(modelo, x, z, giro=0, escala=1.0):
    """Um objeto real (GLB do Poly Haven) apoiado no piso. O giro é 0 ou 90 graus, então a caixa continua alinhada.
    A origem do modelo nem sempre é o centro da base (o pneu tem a origem no centro): o deslocamento leva o pé do modelo
    ao piso e o centro da caixa ao ponto do objeto. O Godot aplica o mesmo deslocamento (scripts/galpao.gd)."""
    tx, ty, tz, cx, pe, cz = MEDIDAS[modelo]
    tx, ty, tz = tx * escala, ty * escala, tz * escala
    ex, ez = (tz, tx) if giro == 90 else (tx, tz)
    SOLIDOS.append(("objeto", x - ex / 2, 0.0, z - ez / 2, x + ex / 2, ty, z + ez / 2))
    PROPS.append({
        "modelo": modelo,
        "arquivo": "res://assets/modelos/%s/%s_1k.gltf" % (modelo, modelo),
        "pos": [x, 0.0, z],
        "giro": giro,
        "escala": escala,
        "deslocamento": [round(-cx * escala, 4), round(-pe * escala, 4), round(-cz * escala, 4)],
        "caixa": {"tamanho": [tx, ty, tz], "centro": [0.0, ty / 2, 0.0]},
    })


def objetos():
    # Do acervo antigo: caixas de madeira, tambores, caixas de papelão e de plástico, baú de ferramenta e a estante de aço.
    # Do Poly Haven (CC0): carrinho de estoque, duas barreiras de concreto (barricada), gerador, dois botijões, dois pneus,
    # um conjunto de barris, uma prateleira de metal e duas latas de óleo.
    prop("wooden_crate_02", 13.4, 14.6)
    prop("wooden_crate_02", 19.6, 9.4, giro=90)
    prop("wooden_crate_02", 26.4, 15.2)
    prop("Barrel_01", 13.3, 12.2)
    prop("Barrel_01", 16.0, 11.2)
    prop("wooden_barrels_01", 23.2, 8.6)
    prop("plastic_crate_01", 19.4, 6.05)
    prop("plastic_crate_01", 19.4, 6.5)
    prop("plastic_crate_01", 19.9, 6.05)
    prop("plastic_crate_01", 25.4, 6.4)
    prop("cardboard_box_01", 26.1, 12.3)
    prop("cardboard_box_01", 26.1, 11.6)
    prop("metal_tool_chest", 13.6, 6.8)
    prop("metal_tool_chest", 21.6, 11.2)
    prop("steel_frame_shelves_01", 17.5, 6.65, escala=0.3)
    prop("industrial_storage_cart", 16.3, 13.9)
    prop("concrete_road_barrier_02", 15.9, 15.6)
    prop("concrete_road_barrier_02", 17.5, 15.6)
    prop("portable_generator", 23.7, 13.4)
    prop("propane_tank", 13.2, 15.9)
    prop("propane_tank", 13.7, 16.0)
    prop("old_tyre", 24.9, 15.5)
    prop("old_tyre", 24.9, 15.1)
    prop("worn_metal_rack", 21.9, 5.9)
    prop("oil_tin", 16.8, 9.9)
    prop("oil_tin", 17.1, 10.1)


def decalque(textura, centro, normal, tamanho):
    """Um grafite, marca de bala ou rachadura numa superfície. A normal aponta para fora dela (para onde a tinta é vista)."""
    DECALQUES.append({
        "textura": "res://assets/texturas/galpao/decalques/%s" % textura,
        "centro": list(centro),
        "normal": list(normal),
        "tamanho": list(tamanho),
    })


def decalques():
    # grafites: na parede norte por dentro, na parede leste do escritório e por fora da parede norte
    decalque("grafite_1.png", (13.8, 2.3, IZ0), (0, 0, 1), (2.2, 1.6))
    decalque("grafite_2.png", (IX1, 1.9, 7.2), (-1, 0, 0), (1.8, 1.4))
    decalque("grafite_3.png", (19.0, 2.4, Z0), (0, 0, -1), (2.4, 1.8))
    # marcas de bala: nas paredes externas, na divisória, nos containers
    decalque("buraco_bala_1.png", (X1, 3.5, 11.0), (1, 0, 0), (0.34, 0.34))
    decalque("buraco_bala_2.png", (X1, 1.5, 15.0), (1, 0, 0), (0.3, 0.3))
    decalque("buraco_bala_2.png", (16.5, 3.2, Z0), (0, 0, -1), (0.28, 0.28))
    decalque("buraco_bala_1.png", (21.6, 3.9, Z1), (0, 0, 1), (0.3, 0.3))
    decalque("buraco_bala_1.png", (22.06, 1.7, 6.6), (1, 0, 0), (0.3, 0.3))
    decalque("buraco_bala_2.png", (23.2, 1.8, 10.06), (0, 0, 1), (0.3, 0.3))
    decalque("buraco_bala_2.png", (17.0, 1.5, 12.9), (0, 0, -1), (0.25, 0.25))
    decalque("buraco_bala_1.png", (23.3, 1.4, 12.2), (-1, 0, 0), (0.25, 0.25))
    # rachaduras: na parede oeste destruída e por fora da parede norte
    decalque("rachadura_1.png", (IX0, 4.6, 9.2), (1, 0, 0), (1.8, 2.0))
    decalque("rachadura_1.png", (25.6, 4.0, Z0), (0, 0, -1), (1.6, 1.6))


def projetar_no_piso(p):
    """Onde o raio de sol que passa por p bate no piso: anda na direção do sol ao contrário até y = PISO."""
    x, y, z = p
    t = (y - PISO) / SOL.y
    return (x - SOL.x * t, PISO, z - SOL.z * t)


def feixe(nome, abertura):
    """Um feixe de luz: a abertura (4 cantos em ordem) e a mesma abertura no piso. O Godot desenha o volume entre elas."""
    FEIXES.append({
        "nome": nome,
        "topo": [list(p) for p in abertura],
        "chao": [list(projetar_no_piso(p)) for p in abertura],
    })


def feixes():
    for i, (a0, a1, b0, b1) in enumerate(CLARABOIAS, 1):
        feixe("claraboia_%d" % i, [(a0, ALTURA, b0), (a1, ALTURA, b0), (a1, ALTURA, b1), (a0, ALTURA, b1)])
    for i, (a, b) in enumerate(JANELAS, 1):
        feixe("janela_%d" % i, [(IX1, 1.1, a), (IX1, 2.7, a), (IX1, 2.7, b), (IX1, 1.1, b)])
    feixe("porta_sul", [(PORTA[0], PISO, IZ1), (PORTA[1], PISO, IZ1), (PORTA[1], 3.4, IZ1), (PORTA[0], 3.4, IZ1)])


def bate(px, py, pz, dx, dy, dz, caixa_, longe):
    """O raio de (px, py, pz) na direção (dx, dy, dz) bate na caixa a menos de 'longe'? (método das faixas)"""
    x0, y0, z0, x1, y1, z1 = caixa_
    t0, t1 = 0.0, longe
    for origem, direcao, lo, hi in ((px, dx, x0, x1), (py, dy, y0, y1), (pz, dz, z0, z1)):
        if abs(direcao) < 1e-12:
            if origem < lo or origem > hi:
                return False
            continue
        ta = (lo - origem) / direcao
        tb = (hi - origem) / direcao
        if ta > tb:
            ta, tb = tb, ta
        if ta > t0:
            t0 = ta
        if tb < t1:
            t1 = tb
        if t0 > t1:
            return False
    return True


def dentro(x, y, z, caixa_):
    x0, y0, z0, x1, y1, z1 = caixa_
    return x0 <= x <= x1 and y0 <= y <= y1 and z0 <= z <= z1


def borrar(linhas, raio):
    """Média deslizante em cada linha (um passo para x, depois o outro para z: ver mascara_de_luz)."""
    saida = []
    for linha in linhas:
        n = len(linha)
        acc = [0.0] * (n + 1)
        for k in range(n):
            acc[k + 1] = acc[k] + linha[k]
        nova = []
        for k in range(n):
            a = max(0, k - raio)
            b = min(n, k + raio + 1)
            nova.append((acc[b] - acc[a]) / (b - a))
        saida.append(nova)
    return saida


def transpor(m):
    return [list(linha) for linha in zip(*m)]


def mascara_de_luz():
    """Para cada quadrado do piso interior: sol se o raio até o sol não bate em nada, sombra se bate.

    Devolve a máscara suavizada (linhas de cima para baixo, valores de 0 a 1), o tamanho, as amostras sem suavizar
    (x, z, 1 = sol) que o teste compara com o Godot, e a fração do piso que o sol alcança."""
    nx = int(round((IX1 - IX0) / PASSO_LUZ))
    nz = int(round((IZ1 - IZ0) / PASSO_LUZ))
    caixas = [s[1:] for s in SOLIDOS]
    y = PISO + 0.001
    grade = []
    amostras = []
    for j in range(nz):
        z = IZ0 + (j + 0.5) * PASSO_LUZ
        linha = []
        for i in range(nx):
            x = IX0 + (i + 0.5) * PASSO_LUZ
            sombra = any(bate(x, y, z, SOL.x, SOL.y, SOL.z, c, 60.0) for c in caixas)
            linha.append(0.0 if sombra else 1.0)
            if (j * nx + i) % 47 == 0 and not any(dentro(x, y, z, c) for c in caixas):
                amostras.append([round(x, 3), round(z, 3), 0 if sombra else 1])
        grade.append(linha)
    frac = sum(sum(linha) for linha in grade) / float(nx * nz)
    suave = transpor(borrar(transpor(borrar(grade, RAIO_SUAVE)), RAIO_SUAVE))
    return suave, nx, nz, amostras, frac


def salvar_png(caminho, largura, altura, linhas):
    """PNG de tons de cinza (8 bits) sem dependências. 'linhas' vai de cima para baixo, com valores de 0 a 1."""
    def pedaco(tipo, dados):
        corpo = tipo + dados
        return struct.pack(">I", len(dados)) + corpo + struct.pack(">I", zlib.crc32(corpo) & 0xFFFFFFFF)

    bruto = bytearray()
    for linha in linhas:
        bruto.append(0)  # filtro 0 (nenhum) nesta linha
        for v in linha:
            c = max(0, min(255, int(round(v * 255))))
            bruto += bytes((c, c, c))
    cabecalho = struct.pack(">IIBBBBB", largura, altura, 8, 2, 0, 0, 0)  # 8 bits, RGB
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + pedaco(b"IHDR", cabecalho) + pedaco(b"IDAT", zlib.compress(bytes(bruto), 9))
                + pedaco(b"IEND", b""))


def verificar_sobreposicoes():
    """Avisa se dois objetos de dentro ocupam o mesmo lugar (um container dentro de uma caixa, por exemplo)."""
    itens = [s for s in SOLIDOS if s[0] not in CASCA]
    achados = []
    for i, a in enumerate(itens):
        for b in itens[i + 1:]:
            if a[0] == b[0]:
                continue
            ox = min(a[4], b[4]) - max(a[1], b[1])
            oy = min(a[5], b[5]) - max(a[2], b[2])
            oz = min(a[6], b[6]) - max(a[3], b[3])
            if ox > 1e-4 and oy > 1e-4 and oz > 1e-4:
                achados.append((a[0], b[0], a[1:], b[1:]))
    for achado in achados:
        print("GALPAO: sobreposicao", achado)
    return achados


def salvar_json(nx, nz, amostras, frac):
    dados = {
        "versao": 1,
        "pegada": [X0, Z0, X1, Z1],
        "interior": [IX0, IZ0, IX1, IZ1],
        "piso": PISO,
        "sol": [SOL.x, SOL.y, SOL.z],
        "luz": {
            "arquivo": "res://assets/texturas/galpao/luz_sol.png",
            "x0": IX0, "z0": IZ0, "x1": IX1, "z1": IZ1,
            "y": round(PISO + 0.01, 4),
            "largura": nx, "altura": nz,
            "fracao_sol": round(frac, 4),
        },
        "props": PROPS,
        "decalques": DECALQUES,
        "feixes": FEIXES,
        "amostras": amostras,
    }
    os.makedirs(os.path.dirname(SAIDA_JSON), exist_ok=True)
    with open(SAIDA_JSON, "w", encoding="utf-8") as f:
        json.dump(dados, f, ensure_ascii=False, indent=1)


def salvar_glb():
    """Um objeto por grupo, com a malha dos cubos. O material fica no Godot (triplanar, texturas do Poly Haven)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for nome, bm in GRUPOS.items():
        malha = bpy.data.meshes.new(nome)
        bm.to_mesh(malha)
        bm.free()
        objeto = bpy.data.objects.new(nome, malha)
        bpy.context.collection.objects.link(objeto)
    os.makedirs(os.path.dirname(SAIDA_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=SAIDA_GLB, export_format="GLB", use_selection=False, export_materials="NONE")


def principal():
    rng = random.Random(9031)
    construir_predio(rng)
    entulho(rng)
    objetos()
    decalques()
    feixes()
    verificar_sobreposicoes()
    grade, nx, nz, amostras, frac = mascara_de_luz()
    salvar_png(SAIDA_LUZ, nx, nz, grade)
    salvar_json(nx, nz, amostras, frac)
    salvar_glb()
    print("GALPAO: %d grupos, %d objetos reais, %d decalques, %d feixes, %d amostras, sol em %.1f%% do piso"
          % (len(GRUPOS), len(PROPS), len(DECALQUES), len(FEIXES), len(amostras), 100.0 * frac))


if __name__ == "__main__":
    principal()

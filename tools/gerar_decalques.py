"""Gera os decalques do galpão (grafite, marca de bala e rachadura) como PNG com transparência.

Não há textura CC0 de grafite nem de marca de bala na Poly Haven, então eles são desenhados aqui, por código, com
sementes fixas (o resultado é sempre o mesmo). Saem em assets/texturas/galpao/decalques/.

Uso:  python3 tools/gerar_decalques.py      (precisa de numpy e Pillow)
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "texturas", "galpao", "decalques")
CORES_TINTA = [(228, 42, 40), (255, 214, 38), (38, 196, 240), (248, 248, 246), (26, 24, 24), (110, 220, 90)]


def buraco_de_bala(nome, semente, tamanho=256):
    """Marca de bala: um furo escuro, borda clara lascada e rachaduras radiais. Canal alfa = o formato do furo."""
    rng = np.random.default_rng(semente)
    y, x = np.mgrid[0:tamanho, 0:tamanho].astype(np.float64)
    c = (tamanho - 1) / 2.0
    dx, dy = (x - c) / (tamanho / 2.0), (y - c) / (tamanho / 2.0)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    borda = 0.16 * np.sin(7.0 * ang + rng.uniform(0, 6.28)) + 0.07 * rng.standard_normal(ang.shape).cumsum(0).mean(0)
    limite = 0.42 + 0.05 * np.sin(5.0 * ang + semente) + 0.03 * np.cos(11.0 * ang)
    furo = np.clip((limite - r) * 30.0, 0.0, 1.0)
    anel = np.exp(-((r - (limite + 0.07)) ** 2) / 0.0018)
    rachadura = np.zeros_like(r)
    for k in range(9):
        a = rng.uniform(0, 2 * math.pi)
        comp = np.abs(np.sin(ang - a)) < 0.03
        rachadura = np.maximum(rachadura, comp * (r > limite) * (r < 0.98) * (1.0 - r) * rng.uniform(0.5, 1.0))
    ruido = 0.06 * rng.standard_normal(r.shape)
    escuro = np.clip(furo * (0.10 + 0.05 * ruido), 0, 1)
    cor = np.zeros((tamanho, tamanho, 4))
    cor[..., 0] = np.clip(0.11 + 0.16 * anel + 0.25 * rachadura, 0, 1) * (1 - furo) + 0.07 * furo
    cor[..., 1] = np.clip(0.10 + 0.15 * anel + 0.22 * rachadura, 0, 1) * (1 - furo) + 0.06 * furo
    cor[..., 2] = np.clip(0.09 + 0.14 * anel + 0.20 * rachadura, 0, 1) * (1 - furo) + 0.06 * furo
    alfa = np.clip(np.maximum(furo, np.maximum(anel * 0.85, rachadura * 0.55)) * (r < 1.0), 0, 1)
    cor[..., 3] = alfa * (1.0 - 0.2 * escuro)
    img = Image.fromarray((np.clip(cor, 0, 1) * 255).astype(np.uint8), "RGBA")
    img.save(os.path.join(SAIDA, nome))


def grafite(nome, semente, tamanho=512):
    """Grafite de spray: traços grossos com contorno, respingos e escorridos, com a borda suavizada."""
    rng = random.Random(semente)
    camada = Image.new("RGBA", (tamanho, tamanho), (0, 0, 0, 0))
    d = ImageDraw.Draw(camada)
    for _ in range(rng.randint(3, 5)):
        pts = []
        x, y = rng.uniform(0.15, 0.85) * tamanho, rng.uniform(0.2, 0.8) * tamanho
        ang = rng.uniform(0, 2 * math.pi)
        for _ in range(rng.randint(4, 7)):
            ang += rng.uniform(-1.4, 1.4)
            passo = rng.uniform(0.08, 0.22) * tamanho
            x = min(max(x + math.cos(ang) * passo, 0.05 * tamanho), 0.95 * tamanho)
            y = min(max(y + math.sin(ang) * passo, 0.05 * tamanho), 0.95 * tamanho)
            pts.append((x, y))
        largura = rng.randint(16, 30)
        cor = rng.choice(CORES_TINTA)
        for px, py in pts:
            d.ellipse([px - largura, py - largura, px + largura, py + largura], fill=(12, 12, 12, 255))
        d.line(pts, fill=(12, 12, 12, 255), width=largura * 2, joint="curve")
        for px, py in pts:
            d.ellipse([px - largura + 4, py - largura + 4, px + largura - 4, py + largura - 4], fill=cor + (255,))
        d.line(pts, fill=cor + (255,), width=largura * 2 - 8, joint="curve")
        for _ in range(rng.randint(2, 4)):  # escorrido
            px, py = rng.choice(pts)
            d.line([(px, py), (px + rng.uniform(-3, 3), py + rng.uniform(40, 120))], fill=cor + (230,), width=5)
        for _ in range(60):  # respingos
            px, py = rng.choice(pts)
            raio = rng.uniform(1.5, 5.0)
            ox, oy = rng.gauss(0, 34), rng.gauss(0, 34)
            d.ellipse([px + ox - raio, py + oy - raio, px + ox + raio, py + oy + raio], fill=cor + (255,))
    camada = camada.filter(ImageFilter.GaussianBlur(1.1))
    arr = np.array(camada)
    rng_np = np.random.default_rng(semente)
    arr[..., 3] = np.clip(arr[..., 3].astype(np.float64) * (0.82 + 0.18 * rng_np.random(arr.shape[:2])), 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGBA").save(os.path.join(SAIDA, nome))


def rachadura(nome, semente, tamanho=512):
    """Rachaduras finas e ramificadas, escuras, para paredes partidas."""
    rng = random.Random(semente)
    camada = Image.new("RGBA", (tamanho, tamanho), (0, 0, 0, 0))
    d = ImageDraw.Draw(camada)
    for _ in range(rng.randint(3, 5)):
        x, y = rng.uniform(0.45, 0.55) * tamanho, rng.uniform(0.45, 0.55) * tamanho
        ang = rng.uniform(0, 2 * math.pi)
        ramos = [((x, y), ang, 0)]
        while ramos:
            (px, py), a, nivel = ramos.pop()
            pts = [(px, py)]
            for _ in range(rng.randint(5, 9)):
                a += rng.uniform(-0.5, 0.5)
                px += math.cos(a) * rng.uniform(10, 24)
                py += math.sin(a) * rng.uniform(10, 24)
                pts.append((px, py))
            d.line(pts, fill=(18, 16, 14, 230), width=max(1, 4 - nivel))
            if nivel < 2 and rng.random() < 0.8:
                ramos.append((pts[-1], a + rng.uniform(0.5, 1.0), nivel + 1))
    camada = camada.filter(ImageFilter.GaussianBlur(0.8))
    camada.save(os.path.join(SAIDA, nome))


if __name__ == "__main__":
    os.makedirs(SAIDA, exist_ok=True)
    buraco_de_bala("buraco_bala_1.png", 11)
    buraco_de_bala("buraco_bala_2.png", 23)
    grafite("grafite_1.png", 101)
    grafite("grafite_2.png", 202)
    grafite("grafite_3.png", 303)
    rachadura("rachadura_1.png", 7)
    print("decalques gerados em", os.path.normpath(SAIDA))

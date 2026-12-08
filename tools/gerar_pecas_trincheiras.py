#!/usr/bin/env python3
"""Gera scripts/pecas_trincheiras.gd a partir dos .glb de assets/trincheiras/: a caixa de cada peça (min e max, em metros),
no espaço da própria peça, sem giro nem escala. O teste do mapa confere esses números com as malhas importadas.
Uso: python3 tools/gerar_pecas_trincheiras.py"""
import glob
import json
import os
import struct

import numpy as np

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PASTA = os.path.join(RAIZ, 'assets', 'trincheiras')
SAIDA = os.path.join(RAIZ, 'scripts', 'pecas_trincheiras.gd')


def ler_json(caminho):
    dados = open(caminho, 'rb').read()
    magia, _, _ = struct.unpack('<4sII', dados[:12])
    if magia != b'glTF':
        raise ValueError(caminho + ' não é GLB')
    off = 12
    while off + 8 <= len(dados):
        clen, ctipo = struct.unpack('<II', dados[off:off + 8])
        if ctipo == 0x4E4F534A:
            return json.loads(dados[off + 8:off + 8 + clen].decode('utf-8'))
        off += 8 + clen
    raise ValueError(caminho + ' sem bloco JSON')


def caixa(js, arquivo):
    """A caixa da malha na própria peça: a união dos POSITION de todas as primitivas. As transformações dos nós não entram
    aqui: o mapa lê a posição de cada malha na cena importada (ver MapaLinhaDeFrente._pre)."""
    malhas, acess = js.get('meshes', []), js.get('accessors', [])
    mn = np.full(3, np.inf)
    mx = np.full(3, -np.inf)
    for malha in malhas:
        for p in malha['primitives']:
            a = acess[p['attributes']['POSITION']]
            mn = np.minimum(mn, a['min'])
            mx = np.maximum(mx, a['max'])
    if not np.all(np.isfinite(mn)):
        raise ValueError(arquivo + ': sem malha')
    return mn, mx


def fmt(v):
    return 'Vector3(%.4f, %.4f, %.4f)' % (float(v[0]), float(v[1]), float(v[2]))


def main():
    linhas = []
    for caminho in sorted(glob.glob(os.path.join(PASTA, '*.glb'))):
        chave = os.path.splitext(os.path.basename(caminho))[0]
        mn, mx = caixa(ler_json(caminho), os.path.basename(caminho))
        linhas.append('\t"%s": {"min": %s, "max": %s},' % (chave, fmt(mn), fmt(mx)))
    with open(SAIDA, 'w', encoding='utf-8') as f:
        f.write('## Gerado por tools/gerar_pecas_trincheiras.py a partir de assets/trincheiras/*.glb. Para cada peça, a caixa\n')
        f.write('## (min e max, em metros) no espaço da própria peça, sem giro nem escala. Não edite à mão.\n')
        f.write('class_name PecasTrincheiras\n')
        f.write('extends RefCounted\n\n')
        f.write('const CAIXAS := {\n')
        f.write('\n'.join(linhas))
        f.write('\n}\n')
    print('pecas:', len(linhas), '->', os.path.relpath(SAIDA, RAIZ))


if __name__ == '__main__':
    main()

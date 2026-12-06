#!/usr/bin/env python3
"""Gera as camadas de cada disparo a partir das gravações de tiro que o projeto já tem (CC0).

Cada gravação de tiro vira três camadas, todas alinhadas ao início do estalo:
  crack  - o transiente: os primeiros 40 ms, só agudos (passa-alta de 2,5 kHz)
  corpo  - o grave do disparo: 350 ms, só graves (passa-baixa de 260 Hz)
  cauda  - o eco da arma no espaço: do 50 ms ao 1,4 s, passa-baixa de 3,2 kHz
A explosão principal é a própria gravação (assets/sons/tiros/*.ogg). A do AK-47 (o SCAR-H) já vem cortada em 1,315 s, com
um fade de 15 ms: a gravação original tinha um segundo estouro em 1,32 s, depois do tiro, que o corte tira. A da 9 mm
fica como estava. As camadas são geradas desses arquivos já cortados, então a cauda acaba no corte.

Os níveis não são normalizados: cada camada guarda a energia que tinha na gravação original, e o volume relativo
entre elas é ajustado no jogo (scripts/sons.gd). Uso (precisa de numpy e do ffmpeg):

    python3 tools/gerar_camadas_tiros.py
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TIROS = os.path.join(RAIZ, "assets", "sons", "tiros")
SAIDA = os.path.join(TIROS, "camadas")
TAXA = 44100

# arma -> (take a, take b): as duas gravações de cada arma
FONTES = {
    "glock": ("tiro_9mm.ogg", "tiro_9mm_perto.ogg"),
    "ak47": ("tiro_ak47.ogg", "tiro_ak47_perto.ogg"),
}


def ler(caminho):
    bruto = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", caminho, "-f", "f32le", "-ac", "1", "-ar", str(TAXA), "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(bruto, dtype=np.float32).astype(np.float64)


def filtrar(x, passa_alta=None, passa_baixa=None):
    """Filtro no domínio da frequência, com transição suave (cosseno) de 25%."""
    n = len(x)
    espectro = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / TAXA)
    mascara = np.ones_like(f)
    if passa_alta is not None:
        a, b = passa_alta * 0.75, passa_alta * 1.25
        rampa = np.clip((f - a) / (b - a), 0.0, 1.0)
        mascara *= 0.5 - 0.5 * np.cos(np.pi * rampa)
    if passa_baixa is not None:
        a, b = passa_baixa * 0.75, passa_baixa * 1.25
        rampa = np.clip((f - a) / (b - a), 0.0, 1.0)
        mascara *= 0.5 + 0.5 * np.cos(np.pi * rampa)
    return np.fft.irfft(espectro * mascara, n)


def fade(x, entrada_s=0.0, saida_s=0.0):
    x = x.copy()
    n_in = int(entrada_s * TAXA)
    n_out = int(saida_s * TAXA)
    if n_in > 0:
        x[:n_in] *= np.linspace(0.0, 1.0, n_in)
    if n_out > 0:
        x[-n_out:] *= np.linspace(1.0, 0.0, n_out)
    return x


def inicio_do_estalo(x):
    """Primeira amostra acima de 10% do pico, menos 2 ms (para o transiente não ser cortado)."""
    pico = np.abs(x).max()
    i = int(np.argmax(np.abs(x) > 0.1 * pico))
    return max(0, i - int(0.002 * TAXA))


def escrever_wav(caminho, x):
    x = np.clip(x, -1.0, 1.0)
    dados = (x * 32767.0).astype("<i2").tobytes()
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(TAXA)
        w.writeframes(dados)


def para_ogg(wav, ogg):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", ogg], check=True)


def camadas(x):
    i = inicio_do_estalo(x)
    crack = fade(filtrar(x[i:i + int(0.040 * TAXA)], passa_alta=2500.0), 0.0, 0.010)
    corpo = fade(filtrar(x[i:i + int(0.350 * TAXA)], passa_baixa=260.0), 0.0, 0.080)
    cauda = fade(filtrar(x[i + int(0.050 * TAXA):i + int(1.400 * TAXA)], passa_baixa=3200.0), 0.015, 0.250)
    return {"crack": crack, "corpo": corpo, "cauda": cauda}


def main():
    os.makedirs(SAIDA, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for arma, takes in FONTES.items():
            for rotulo, arquivo in zip(["a", "b"], takes):
                x = ler(os.path.join(TIROS, arquivo))
                for nome, dados in camadas(x).items():
                    wav = os.path.join(tmp, "%s_%s_%s.wav" % (arma, rotulo, nome))
                    escrever_wav(wav, dados)
                    destino = os.path.join(SAIDA, "%s_%s_%s.ogg" % (arma, rotulo, nome))
                    para_ogg(wav, destino)
                    print("gerado", os.path.relpath(destino, RAIZ), "%.3f s" % (len(dados) / TAXA))


if __name__ == "__main__":
    main()

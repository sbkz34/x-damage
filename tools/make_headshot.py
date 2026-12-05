"""Son de tir à la tête (« tink » métallique et sec), synthétisé : assets/sfx/headshot_0.ogg et _1.ogg.

Partiels inharmoniques à décroissance rapide (comme une petite cloche ou une pièce frappée) et un
claquement de bruit filtré très court à l'attaque. Deux variantes, de hauteur légèrement différente.
Usage : python3 tools/make_headshot.py
"""
import os
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100


def ding(f0, seed):
    t = np.arange(int(SR * 0.5)) / SR
    out = np.zeros_like(t)
    for ratio, amp, decay in [(1.0, 1.0, 9.0), (2.76, 0.55, 15.0), (5.40, 0.3, 24.0), (8.93, 0.15, 34.0)]:
        out += amp * np.sin(2 * np.pi * f0 * ratio * t) * np.exp(-t * decay)
    out *= 1 - np.exp(-t * 2500.0)
    rng = np.random.default_rng(seed)
    crack = sosfilt(butter(2, 2500, 'high', fs=SR, output='sos'), rng.standard_normal(t.size)) * np.exp(-t * 180.0)
    out += 0.8 * crack / (np.abs(crack).max() + 1e-9)
    # petit « toc » grave sous le métal, pour l'impact
    out += 0.45 * np.sin(2 * np.pi * 180 * t) * np.exp(-t * 40.0)
    return out * 0.9 / np.abs(out).max()


def save(sig, path):
    raw = path + '.raw'
    np.stack([sig, sig]).T.astype(np.float32).tofile(raw)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', raw,
                    '-c:a', 'libvorbis', '-q:a', '5', path], check=True)
    os.remove(raw)


def main():
    out = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sfx')
    for i, f0 in enumerate([1850.0, 1960.0]):
        save(ding(f0, i), os.path.join(out, 'headshot_%d.ogg' % i))
    print('écrit : headshot_0.ogg, headshot_1.ogg')


if __name__ == '__main__':
    main()

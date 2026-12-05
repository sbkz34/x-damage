"""Battement de cœur synthétisé (« poum-poum ») pour l'alerte PV bas : assets/sfx/heartbeat_0.ogg.

Deux coups sourds : une sinusoïde grave dont la hauteur chute vite, une attaque douce et un peu de
bruit filtré pour le « toc ». Le second coup est plus faible. Usage : python3 tools/make_heartbeat.py
"""
import os
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100


def thump(dur, f0, f1, amp, seed):
    t = np.arange(int(SR * dur)) / SR
    freq = f1 + (f0 - f1) * np.exp(-t * 28.0)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    env = (1 - np.exp(-t * 400.0)) * np.exp(-t * 11.0)
    body = np.sin(phase) * env
    rng = np.random.default_rng(seed)
    noise = sosfilt(butter(2, 180, 'low', fs=SR, output='sos'), rng.standard_normal(t.size)) * np.exp(-t * 60.0)
    return amp * (body + 0.6 * noise / (np.abs(noise).max() + 1e-9))


def main():
    total = np.zeros(int(SR * 0.62))
    a = thump(0.36, 95, 48, 1.0, 1)
    b = thump(0.34, 85, 44, 0.72, 2)
    total[:a.size] += a
    off = int(SR * 0.2)
    total[off:off + b.size] += b[:total.size - off]
    total = sosfilt(butter(2, 30, 'high', fs=SR, output='sos'), total)
    total *= 0.9 / np.abs(total).max()
    out = os.path.join(os.path.dirname(__file__), '..', 'assets', 'sfx', 'heartbeat_0.ogg')
    raw = out + '.raw'
    np.stack([total, total]).T.astype(np.float32).tofile(raw)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', raw,
                    '-c:a', 'libvorbis', '-q:a', '5', out], check=True)
    os.remove(raw)
    print('écrit :', os.path.abspath(out))


if __name__ == '__main__':
    main()

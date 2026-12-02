"""Analyse des sons (durée, pic, centroïde spectral, attaque) via ffmpeg -> PCM.
Usage : python3 -I analyze_sfx.py <fichier> [...]"""
import subprocess, sys
import numpy as np

for path in sys.argv[1:]:
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', path, '-f', 's16le', '-ac', '1', '-ar', '22050', '-'],
                         capture_output=True).stdout
    x = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    if x.size == 0:
        print(path, 'vide'); continue
    env = np.abs(x)
    peak = env.max()
    # durée utile : jusqu'au dernier échantillon > 5 % du pic
    active = np.nonzero(env > 0.05 * peak)[0]
    dur = (active[-1] - active[0]) / 22050 if active.size else 0
    attack = (np.argmax(env > 0.5 * peak) - active[0]) / 22050 * 1000 if active.size else 0
    spec = np.abs(np.fft.rfft(x[active[0]:active[0] + 4096] if active.size else x))
    freqs = np.fft.rfftfreq(len(spec) * 2 - 2, 1 / 22050)
    centroid = (spec * freqs[:len(spec)]).sum() / max(spec.sum(), 1e-9)
    name = path.split('/')[-1]
    print('%-34s %5.2fs pic %.2f attaque %4.0fms timbre %5.0fHz' % (name, dur, peak, attack, centroid))

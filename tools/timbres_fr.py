"""Timbres français de Zip, Gong et Mira : une phrase dite par la voix « siwis » de Piper (données CC BY 4.0),
décalée de quelques demi-tons pour donner trois personnes différentes.
Usage : python3 timbres_fr.py <modele_siwis.onnx> <dossier_timbres>"""
import os, subprocess, sys, wave
from piper import PiperVoice, SynthesisConfig
model, out = sys.argv[1:3]
base = os.path.join(out, 'fr_siwis.wav')
voice = PiperVoice.load(model, config_path=model + '.json')
with wave.open(base, 'wb') as w:
    voice.synthesize_wav("Bonjour à toutes et à tous ! Je suis vraiment contente d'être ici avec vous ce soir. On va jouer ensemble, et je vous promets une sacrée partie. Alors, vous êtes prêts ?",
                         w, syn_config=SynthesisConfig(noise_scale=.8, noise_w_scale=.9))
for st in (2.5, -1, -2.2):  # Zip, Mira, Gong
    r = 2 ** (st / 12)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', base, '-af', 'aresample=24000,asetrate=%d,aresample=24000,atempo=%.4f' % (24000 * r, 1 / r),
                    '-ac', '1', os.path.join(out, 'fr_siwis_%s.wav' % st)], check=True)

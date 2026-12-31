"""Voix de Gong, Mira, Bosco, Doc Fizz, Bulle, Brikk et de l'annonceuse avec OmniVoice, le moteur par défaut de
VoiceStudio (https://github.com/debpalash/VoiceStudio). Zip reste sur Chatterbox (build_voices.py).

ATTENTION : le modèle OmniVoice est sous licence CC BY-NC (usage non commercial). Pour vendre le jeu, refaire ces
voix avec build_voices.py (CASTING y garde les réglages Chatterbox de tous les héros).

Remplace les prises de ces voix, puis lancer « build_voices.py traiter » comme d'habitude. Reprend où il s'était arrêté.
Usage : python build_voices_omni.py <dépôt VoiceStudio> <modèle> <timbres> <whisper> <prises>"""
import difflib, glob, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_voices as b

HERE = os.path.dirname(os.path.abspath(__file__))
PRESENTATION = "Bonsoir à tous ! Ce soir, on va jouer ensemble, et je vous promets une sacrée partie. Alors, vous êtes prêts ?"
# Timbres existants rejoués par OmniVoice (9 premières secondes)
SAME = {'gong': 'fr_siwis_-2.2.wav', 'mira': 'fr_siwis_-1.wav', 'bulle': 'unmute_fabieng-enhanced-v2.wav'}
# Timbres inventés par OmniVoice d'après une description ; la phrase de présentation obtenue sert de référence (timbres/)
INVENTED = {'bosco': 'male, middle-aged, very low pitch', 'doc_fizz': 'male, elderly, moderate pitch',
            'brikk': 'male, middle-aged, low pitch', 'annonce': 'female, young adult, moderate pitch'}
TAKES, GOOD = 3, 0.82


def main(repo, model, refs, whisper, takes):
    sys.path.insert(0, repo)
    import torch, soundfile as sf, sherpa_onnx
    from scipy.signal import resample_poly
    from omnivoice.models.omnivoice import OmniVoice
    torch.set_num_threads(os.cpu_count())
    w = lambda n: glob.glob(os.path.join(whisper, n))[0]
    ear = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=w('*encoder.int8.onnx'), decoder=w('*decoder.int8.onnx'), tokens=w('*tokens.txt'), language='fr', num_threads=2)

    def heard(x, sr):
        s = ear.create_stream()
        s.accept_waveform(16000, np.concatenate([np.zeros(4800, np.float32), resample_poly(x, 16000, sr).astype(np.float32), np.zeros(8000, np.float32)]))
        ear.decode_stream(s)
        return s.result.text.strip()

    m = OmniVoice.from_pretrained(model, device_map='cpu', dtype=torch.bfloat16)  # 5 fois plus rapide que float32 sur processeur récent
    prompts = {}
    path = os.path.join(takes, 'bilan.json')
    report = json.load(open(path))
    for lid, voice, text in b.lines():
        old = report.get(lid, {})
        if voice not in SAME and voice not in INVENTED or old.get('texte') == text and old.get('moteur') == 'omnivoice':
            continue
        if voice not in prompts:
            if voice in SAME:
                x = b.read(os.path.join(refs, SAME[voice]))[:9 * 24000]
                words = heard(x, 24000)
            else:
                x, words = b.read(os.path.join(HERE, 'timbres', voice + '.flac')), PRESENTATION
            tmp = os.path.join(takes, '_ref.wav')
            sf.write(tmp, x, 24000)
            prompts[voice] = m.create_voice_clone_prompt(ref_audio=tmp, ref_text=words)
            os.remove(tmp)
        best = None
        for take in range(TAKES):
            torch.manual_seed(7 + take)
            x = np.asarray(m.generate(text=text, language='fr', voice_clone_prompt=prompts[voice], num_step=32)[0]).squeeze().astype(np.float32)
            h = heard(x, m.sampling_rate)
            score = difflib.SequenceMatcher(None, b.plain(text), b.plain(h)).ratio()
            if best is None or score > best[0]:
                best = (score, x, h)
            if score >= GOOD:
                break
        sf.write(os.path.join(takes, lid.replace('|', '__') + '.wav'), best[1], m.sampling_rate)
        report[lid] = {'texte': text, 'entendu': best[2], 'note': round(best[0], 2), 'duree': round(len(best[1]) / m.sampling_rate, 2), 'prises': take + 1, 'moteur': 'omnivoice'}
        json.dump(report, open(path, 'w'), ensure_ascii=False, indent=1)
        print('%-20s %.2f ×%d « %s » → « %s »' % (lid, best[0], take + 1, text, best[2]), flush=True)
    print('FINI')


if __name__ == '__main__':
    main(*sys.argv[1:])

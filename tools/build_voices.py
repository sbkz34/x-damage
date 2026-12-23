"""Voix du jeu, synthétisées hors ligne avec Chatterbox Multilingual V3 (Resemble AI, licence MIT).
Timbres : voix données par des volontaires au projet « Unmute Voice Donation » de Kyutai (CC0), voir
assets/sfx/LICENSE-voix.txt. Les textes sont dans repliques.py.

1. generer : calcule les prises (long : ~10 s par seconde de voix sur processeur). Chaque prise est relue par
   reconnaissance vocale (Whisper) ; une prise mal dite ou trop longue est refaite, on garde la meilleure.
   Reprend où il s'était arrêté.
2. traiter : coupe les silences, applique le caractère de chaque voix, égalise les niveaux, écrit les .ogg.

Usage : python build_voices.py generer <modèle> <timbres> <whisper> <prises>
        python build_voices.py traiter <prises> <sons_kenney> <assets>"""
import difflib, glob, json, os, re, subprocess, sys, unicodedata
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from repliques import ANNONCES, HEROS

# fr_siwis_<n> : phrase dite par la voix française « siwis » de Piper, décalée de n demi-tons (voir timbres_fr.py).
# voix -> (timbre, intensité du jeu, fidélité au timbre [0 = sans accent étranger])
CASTING = {
    'annonce': ('unmute_developpeuse-3.wav', 0.75, 0.5),
    'zip': ('fr_siwis_2.5.wav', 0.8, 0.5),
    'gong': ('fr_siwis_-2.2.wav', 0.85, 0.5),
    'mira': ('fr_siwis_-1.wav', 0.6, 0.5),
    'bosco': ('Erick.wav', 0.75, 0.5),
    'doc_fizz': ('SSA150803.wav', 0.6, 0.6),
    'bulle': ('unmute_fabieng-enhanced-v2.wav', 0.6, 0.6),
    'brikk': ('2181.wav', 0.5, 0.5),
}
TAKES = 3
GOOD = 0.82


def lines():
    """[(identifiant, voix, texte)], les plus importantes d'abord."""
    out = [('ann|' + k, 'annonce', t) for k, t in ANNONCES.items()]
    for ev in ('ult', 'ult_enemy'):
        out += [('%s|%s' % (h, ev), h, v[ev]) for h, v in HEROS.items()]
    for n in range(4):
        for ev in ('elim', 'serie', 'merci', 'bas', 'combo', 'retour'):
            out += [('%s|%s|%d' % (h, ev, n), h, v[ev][n]) for h, v in HEROS.items() if n < len(v[ev])]
    return out


def plain(s):
    s = unicodedata.normalize('NFD', s.lower().replace('œ', 'oe').replace('k.o.', 'kao').replace('50%', 'cinquante pour cent').replace('50 %', 'cinquante pour cent'))
    return re.sub('[^a-z]', '', ''.join(c for c in s if unicodedata.category(c) != 'Mn'))


def trim(x, sr, floor=0.02):
    """Retire les silences de tête et de fin."""
    w = int(sr * 0.02)
    e = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same'))
    on = np.nonzero(e > floor * np.max(e))[0]
    return x[max(0, on[0] - int(0.03 * sr)):min(len(x), on[-1] + int(0.10 * sr))]


def cuts(x, sr):
    """La prise entière, puis ses débuts coupés à chaque pause : le modèle ajoute parfois des mots après une phrase courte."""
    w = int(sr * 0.02)
    e = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same'))
    quiet = e < 0.05 * np.max(e)
    out, start = [x], None
    for i in range(0, len(x), w):
        if quiet[i]:
            start = i if start is None else start
        elif start is not None:
            if i - start > 0.16 * sr and start > 0.3 * sr:
                y = x[:start + int(0.05 * sr)].copy()
                y[-w * 2:] *= np.linspace(1, 0, w * 2)
                out.append(y)
            start = None
    return out[:4]


def generate(model_dir, refs, whisper, takes):
    import torch, soundfile as sf, sherpa_onnx
    from pathlib import Path
    from safetensors.torch import load_file
    import chatterbox.mtl_tts as M
    from scipy.signal import resample_poly
    torch.set_num_threads(2)
    d = Path(model_dir)
    ve = M.VoiceEncoder(); ve.load_state_dict(torch.load(d / 've.pt', map_location='cpu', weights_only=True))
    t3 = M.T3(M.T3Config.multilingual()); t3.load_state_dict(load_file(str(d / 't3_mtl23ls_v3.safetensors')))
    gen = M.S3Gen(); gen.load_state_dict(torch.load(d / 's3gen_v3.pt', map_location='cpu', weights_only=True), strict=False)
    m = M.ChatterboxMultilingualTTS(t3.eval(), gen.eval(), ve.eval(), M.MTLTokenizer(str(d / 'grapheme_mtl_merged_expanded_v1.json')), 'cpu')
    m.DEC_COND_LEN = 5 * 24000  # 5 s de référence suffisent, deux fois plus rapide
    voices, infer = {}, m.t3.inference
    cap = [1000]
    m.t3.inference = lambda **k: infer(**{**k, 'max_new_tokens': cap[0]})
    w = lambda n: glob.glob(os.path.join(whisper, n))[0]
    ear = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=w('*encoder.int8.onnx'), decoder=w('*decoder.int8.onnx'), tokens=w('*tokens.txt'), language='fr', num_threads=2)
    os.makedirs(takes, exist_ok=True)
    report_path = os.path.join(takes, 'bilan.json')
    report = json.load(open(report_path)) if os.path.exists(report_path) else {}
    for lid, voice, text in lines():
        if report.get(lid, {}).get('texte') == text:
            continue
        ref, drama, fidelity = CASTING[voice]
        if voice not in voices:
            m.prepare_conditionals(os.path.join(refs, ref), exaggeration=drama)
            voices[voice] = m.conds
        m.conds = voices[voice]
        cap[0] = int(25 * (1.6 + 0.12 * len(text)))  # coupe court aux bavardages
        best = None
        for take in range(TAKES):
            torch.manual_seed(100 + take * 17)
            x = m.generate(text, 'fr', exaggeration=drama, cfg_weight=fidelity).squeeze().numpy().astype(np.float32)
            for x in cuts(trim(x, m.sr), m.sr):
                s = ear.create_stream()
                y = resample_poly(x, 16000, m.sr).astype(np.float32)
                s.accept_waveform(16000, np.concatenate([np.zeros(4800, np.float32), y, np.zeros(8000, np.float32)]))
                ear.decode_stream(s)
                heard = s.result.text.strip()
                score = difflib.SequenceMatcher(None, plain(text), plain(heard)).ratio()
                sec, limit = len(x) / m.sr, 0.9 + 0.095 * len(text)
                if sec > limit:  # paroles ajoutées ou hésitation
                    score -= min(0.5, (sec - limit) * 0.5)
                if best is None or score > best[0]:
                    best = (score, x, heard, sec)
            if best[0] >= GOOD:
                break
        sf.write(os.path.join(takes, lid.replace('|', '__') + '.wav'), best[1], m.sr)
        report[lid] = {'texte': text, 'entendu': best[2], 'note': round(best[0], 2), 'duree': round(best[3], 2), 'prises': take + 1}
        json.dump(report, open(report_path, 'w'), ensure_ascii=False, indent=1)
        print('%-20s %.2f %.1fs ×%d « %s » → « %s »' % (lid, best[0], best[3], take + 1, text, best[2]), flush=True)
    print('FINI')


# --- traitement --------------------------------------------------------------------------------------

COMP = 'acompressor=threshold=-22dB:ratio=3.5:attack=4:release=90:makeup=2'
AIR = 'highpass=f=85,equalizer=f=3200:t=q:w=1.1:g=2.5'  # présence : passe mieux sur un haut-parleur de téléphone
SMALL_ROOM = 'aecho=0.95:0.5:23|37:0.06|0.04'
STADIUM = 'aecho=0.95:0.6:60|150:0.09|0.05'
BIG = 'aecho=0.95:0.6:70|190:0.12|0.08'


def pitch(st):
    r = 2 ** (st / 12)
    return 'rubberband=pitch=%.4f:formant=shifted' % r


CHARACTER = {  # couleur propre à chaque voix
    'annonce': AIR, 'zip': AIR, 'gong': AIR, 'mira': AIR, 'bosco': 'highpass=f=70,equalizer=f=160:t=q:w=1:g=2,equalizer=f=3000:t=q:w=1.2:g=2',
    'doc_fizz': AIR, 'bulle': AIR,
}
ULT_STING = {'zip': 'laser_large_000', 'doc_fizz': 'force_field_004', 'brikk': 'low_frequency_explosion_000', 'gong': 'impact_punch_heavy_000',
             'bulle': 'force_field_001', 'mira': 'impact_bell_heavy_002', 'bosco': 'slime_001'}


def run(args):
    subprocess.run(['ffmpeg', '-v', 'error', '-y'] + args, check=True)


def process(takes, kenney, assets):
    import tempfile
    tmp = tempfile.mkdtemp()
    rb = b'rubberband' in subprocess.run(['ffmpeg', '-hide_banner', '-filters'], capture_output=True).stdout
    sfx, vox = os.path.join(assets, 'sfx'), os.path.join(assets, 'voix')
    os.makedirs(vox, exist_ok=True)
    report = json.load(open(os.path.join(takes, 'bilan.json')))
    done = 0
    for lid, voice, text in lines():
        if lid not in report or report[lid]['note'] < 0.45:
            continue
        part = lid.split('|')
        chain = [CHARACTER.get(voice, AIR)]
        if voice == 'brikk':  # robot de chantier : plus grave, métallique, sans perdre l'articulation
            chain = ['highpass=f=70', 'asetrate=24000*0.92,aresample=24000,atempo=1.05', 'aecho=0.95:0.6:8:0.22', 'equalizer=f=2600:t=q:w=1.2:g=4']
        if voice == 'bulle' and rb:
            chain.append(pitch(1.5))
        chain.append(COMP)
        if part[0] == 'ann':
            chain.append(STADIUM); out, level = os.path.join(sfx, part[1] + '_0.ogg'), -15
        elif part[1].startswith('ult'):
            chain.append(BIG); out, level = os.path.join(sfx, 'ult_%s%s_0.ogg' % (voice, '_enemy' if part[1] == 'ult_enemy' else '')), -14
        else:
            chain.append(SMALL_ROOM); out, level = os.path.join(vox, '%s_%s_%s.ogg' % (voice, part[1], part[2])), -16
        src, mid = os.path.join(takes, lid.replace('|', '__') + '.wav'), os.path.join(tmp, 'a.wav')
        run(['-i', src, '-af', 'apad=pad_dur=0.5,' + ','.join(chain) + ',aresample=44100', '-ac', '1', mid])
        if part[0] != 'ann' and part[1].startswith('ult'):
            sting = os.path.join(kenney, (ULT_STING[voice] if part[1] == 'ult' else 'low_frequency_explosion_001') + '.ogg')
            mixed = os.path.join(tmp, 'b.wav')
            run(['-i', mid, '-i', sting, '-filter_complex', '[0]adelay=120[v];[1]aresample=44100,volume=-17dB[s];[v][s]amix=2:normalize=0:duration=first', '-ac', '1', mixed])
            mid = mixed
        run(['-i', mid, '-af', 'loudnorm=I=%d:TP=-1.5:LRA=7,aresample=44100,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse' % level,
             '-ac', '1', '-c:a', 'libvorbis', '-q:a', '4', out])
        done += 1
    print('%d voix écrites' % done)


if __name__ == '__main__':
    {'generer': generate, 'traiter': process}[sys.argv[1]](*sys.argv[2:])

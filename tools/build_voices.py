"""Voix du jeu (annonceur et ultimes), synthétisées hors ligne avec Piper (piper-tts) et des voix françaises,
puis traitées avec ffmpeg (écho, compression, ton plus grave). Vérification par reconnaissance vocale (Whisper).

Usage : python3 -I build_voices.py <dossier_modèles> <dossier_sons_kenney> <dossier_sortie> [id1,id2…]
  dossier_modèles : vits-piper-fr_FR-upmc-medium, vits-piper-fr_FR-siwis-medium,
                    sherpa-onnx-whisper-base (publiés par k2-fsa/sherpa-onnx sur GitHub)
Licences : voix Piper siwis (annonceuse, Zip, Gong : données CC-BY 4.0) et upmc Pierre (Doc Fizz, Brikk, Bulle : CC-BY-SA 4.0),
sons Kenney CC0.
La voix « tom » n'est pas utilisée (données sous AGPLv3).
"""
import os, subprocess, sys, tempfile, wave
import numpy as np
import sherpa_onnx  # uniquement pour la vérification (Whisper)
from piper import PiperVoice, SynthesisConfig

models, kenney, out = sys.argv[1:4]
os.makedirs(out, exist_ok=True)
tmp = tempfile.mkdtemp()

VOICES = {
    'pierre': ('vits-piper-fr_FR-upmc-medium', 'fr_FR-upmc-medium.onnx', 1),
    'siwis': ('vits-piper-fr_FR-siwis-medium', 'fr_FR-siwis-medium.onnx', 0),
}

# Effets ffmpeg
ANNOUNCER = 'highpass=f=90,asetrate=22050*0.97,aresample=44100,aecho=0.8:0.5:60:0.12,' \
            'acompressor=threshold=-20dB:ratio=4:attack=5:release=80,volume=2dB'
ULT = 'highpass=f=80,asetrate=22050*0.95,aresample=44100,aecho=0.8:0.9:35|55|360:0.25|0.2|0.16,' \
      'acompressor=threshold=-18dB:ratio=5:attack=3:release=120'
ROBOT = 'highpass=f=70,asetrate=22050*0.9,aresample=44100,flanger=delay=0.6:depth=0.8:speed=0.3:regen=10:width=30,' \
        'aecho=0.8:0.9:35|55|360:0.25|0.2|0.16,acompressor=threshold=-18dB:ratio=5:attack=3:release=120'

# id -> (voix, texte, vitesse, effet, son d'accompagnement Kenney ou None)
LINES = {
    'ann_point_open': ('siwis', 'Le point est ouvert.', 0.95, ANNOUNCER, None),
    'ann_we_took': ('siwis', 'Nous avons pris le point.', 0.95, ANNOUNCER, None),
    'ann_we_retook': ('siwis', 'Nous avons repris le point.', 0.95, ANNOUNCER, None),
    'ann_enemy_took': ('siwis', "L'ennemi a pris le point.", 0.95, ANNOUNCER, None),
    'ann_we_50': ('siwis', 'Nous sommes à cinquante pour cent.', 0.95, ANNOUNCER, None),
    'ann_enemy_50': ('siwis', "L'ennemi est à cinquante pour cent.", 0.95, ANNOUNCER, None),
    'ann_overtime': ('siwis', 'Prolongations.', 0.95, ANNOUNCER, None),
    'ann_round_won': ('siwis', 'Nous remportons la manche.', 0.95, ANNOUNCER, None),
    'ann_round_lost': ('siwis', 'Nous perdons la manche.', 0.95, ANNOUNCER, None),
    'ann_victory': ('siwis', 'Victoire !', 0.9, ANNOUNCER, None),
    'ann_defeat': ('siwis', 'La partie est perdue.', 0.92, ANNOUNCER, None),
    # Mode Convoi
    'ann_convoy_attack': ('siwis', 'Escortez le convoi !', 0.95, ANNOUNCER, None),
    'ann_convoy_defend': ('siwis', 'Arrêtez le convoi !', 0.95, ANNOUNCER, None),
    'ann_checkpoint_us': ('siwis', 'Nous avons franchi un point de passage.', 0.95, ANNOUNCER, None),
    'ann_checkpoint_enemy': ('siwis', "L'ennemi a franchi un point de passage.", 0.95, ANNOUNCER, None),
    'ann_delivered_us': ('siwis', 'Nous avons livré le convoi !', 0.95, ANNOUNCER, None),
    'ann_delivered_enemy': ('siwis', "L'ennemi a livré le convoi.", 0.95, ANNOUNCER, None),
    'ann_swap': ('siwis', 'Changement de camp.', 0.95, ANNOUNCER, None),
    'ult_zip': ('siwis', "C'est parti !", 0.92, ULT.replace('*0.95', '*1.06'), 'laser_large_000.ogg'),
    'ult_doc_fizz': ('pierre', "L'expérience commence !", 0.9, ULT.replace('*0.95', '*1.03'), 'force_field_004.ogg'),
    'ult_brikk': ('pierre', 'Rien ne restera debout !', 0.9, ROBOT, 'low_frequency_explosion_000.ogg'),
    'ult_gong': ('siwis', 'Sonnez la cloche !', 0.88, ULT, 'impact_punch_heavy_000.ogg'),
    'ult_bulle': ('pierre', 'Tout le monde dans la bulle !', 0.92, ULT.replace('*0.95', '*1.08'), 'force_field_001.ogg'),
    'ult_mira': ('siwis', "Personne ne m'échappe !", 0.9, ULT, 'impact_bell_heavy_002.ogg'),
    'ult_bosco': ('pierre', "À l'abordage !", 0.92, ULT, 'slime_001.ogg'),
    # Versions entendues par l'équipe adverse : réplique menaçante, son d'accompagnement plus sombre
    'ult_zip_enemy': ('siwis', 'Vous ne me verrez pas venir !', 0.95, ULT.replace('*0.95', '*1.0'), 'low_frequency_explosion_001.ogg'),
    'ult_doc_fizz_enemy': ('pierre', 'Vous serez mes cobayes !', 0.9, ULT.replace('*0.95', '*1.0'), 'low_frequency_explosion_001.ogg'),
    'ult_brikk_enemy': ('pierre', 'Je vais tout raser !', 0.9, ROBOT, 'low_frequency_explosion_001.ogg'),
    'ult_gong_enemy': ('siwis', 'Direction le tapis !', 0.88, ULT, 'low_frequency_explosion_001.ogg'),
    'ult_bulle_enemy': ('pierre', 'Vous ne passerez pas !', 0.88, ULT, 'low_frequency_explosion_001.ogg'),
    'ult_mira_enemy': ('siwis', 'Je vous ai dans le viseur !', 0.9, ULT, 'low_frequency_explosion_001.ogg'),
    'ult_bosco_enemy': ('pierre', 'Tous à la mer !', 0.9, ULT, 'low_frequency_explosion_001.ogg'),
}

_voices = {}


def synthesize(name, text, speed, path):
    folder, onnx, sid = VOICES[name]
    if folder not in _voices:
        d = os.path.join(models, folder)
        _voices[folder] = PiperVoice.load(os.path.join(d, onnx), config_path=os.path.join(d, onnx + '.json'))
    cfg = SynthesisConfig(speaker_id=sid if _voices[folder].config.num_speakers > 1 else None, length_scale=1.0 / speed,
                          noise_scale=0.5, noise_w_scale=0.6)
    with wave.open(path, 'wb') as w:
        _voices[folder].synthesize_wav(text, w, syn_config=cfg)
    with wave.open(path) as w:
        return w.getframerate()


d = os.path.join(models, 'sherpa-onnx-whisper-base')
asr = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=os.path.join(d, 'base-encoder.int8.onnx'),
                                                 decoder=os.path.join(d, 'base-decoder.int8.onnx'),
                                                 tokens=os.path.join(d, 'base-tokens.txt'), language='fr', task='transcribe')


def transcribe(path):
    with wave.open(path) as w:
        rate = w.getframerate()
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
        if w.getnchannels() == 2:
            data = data[::2]
    s = asr.create_stream()
    s.accept_waveform(rate, data)
    asr.decode_stream(s)
    return s.result.text.strip()


only = set(sys.argv[4].split(',')) if len(sys.argv) > 4 else None
for lid, (voice, text, speed, fx, sting) in LINES.items():
    if only and lid not in only:
        continue
    raw = os.path.join(tmp, lid + '_raw.wav')
    rate = synthesize(voice, text, speed, raw)
    voiced = os.path.join(tmp, lid + '_fx.wav')
    chain = fx.replace('22050', str(rate))
    # 0,5 s de silence à la fin pour laisser sonner l'écho
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', raw, '-af', 'apad=pad_dur=0.6,' + chain, '-ac', '1', voiced], check=True)
    final = voiced
    if sting:
        # Son d'ultime (Kenney) sous la voix, légèrement en avance
        mixed = os.path.join(tmp, lid + '_mix.wav')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', os.path.join(kenney, sting), '-i', voiced, '-filter_complex',
                        '[0:a]aformat=channel_layouts=mono,aresample=44100,volume=-9dB,atrim=0:1.0,afade=t=out:st=0.35:d=0.6[s];'
                        '[1:a]adelay=450[v];[s][v]amix=inputs=2:normalize=0:duration=longest', mixed], check=True)
        final = mixed
    # Crête à -1 dB, puis OGG
    vol = subprocess.run(['ffmpeg', '-i', final, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(vol.split('max_volume:')[1].split('dB')[0])
    dst = os.path.join(out, lid + '_0.ogg')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', final, '-af', 'volume=%gdB' % (-1.0 - peak), '-ac', '1',
                    '-c:a', 'libvorbis', '-q:a', '5', dst], check=True)
    check_wav = os.path.join(tmp, lid + '_check.wav')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', raw, '-ar', '16000', check_wav], check=True)
    heard_raw = transcribe(check_wav)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', voiced, '-ar', '16000', check_wav], check=True)
    heard_voice_fx = transcribe(check_wav)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', dst, '-ar', '16000', check_wav], check=True)
    heard_fx = transcribe(check_wav)
    print(f'{lid:16} « {text} »  → brut : « {heard_raw} » / voix + écho : « {heard_voice_fx} » / final : « {heard_fx} »')

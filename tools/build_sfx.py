"""Construit la banque de sons du jeu à partir des packs Kenney (CC0) : découpe, fondu, hauteur,
mono OGG. Usage : python3 -I build_sfx.py <dossier_sons_kenney> <dossier_sortie> [noms,séparés,par,virgules]"""
import os, subprocess, sys

src, dst = sys.argv[1:3]
only = set(sys.argv[3].split(',')) if len(sys.argv) > 3 else None
os.makedirs(dst, exist_ok=True)

def f(name, trim=None, fade=0.05, pitch=1.0, gain=0.0):
    return (name, trim, fade, pitch, gain)

# nom dans le jeu -> variantes (fichier Kenney, durée max, fondu de fin, hauteur, gain dB)
BANK = {
    # Mira (tireuse d'élite) : carabine à bouchon, fléchette pisteuse
    'cork_shot': [f('explosion_crunch_%03d.ogg' % i, 0.2, 0.1, 1.9, -1) for i in (0, 2)],
    'dart_throw': [f('scratch_%03d.wav' % i, 0.14, 0.05, 2.2, -2) for i in (1, 2)],
    'dart_hit': [f('impact_wood_light_%03d.ogg' % i, 0.15, 0.05, 1.5) for i in (0, 1)],
    # Bosco (marin) : tromblon à rivets, grappin, raz-de-marée
    'rivet_shot': [f('explosion_crunch_%03d.ogg' % i, 0.28, 0.12, 1.35, -1) for i in (0, 1, 3)],
    'hook_throw': [f('impact_metal_light_%03d.ogg' % i, 0.25, 0.1, 0.75) for i in (0, 2)],
    'ult_splash': [f('slime_001.ogg', 1.2, 0.5, 0.55, 4), f('slime_000.ogg', 1.2, 0.5, 0.5, 4)],
    # Gong (boxeuse) et Bulle (souffleur de bulles)
    'punch_swing': [f('scratch_%03d.wav' % i, 0.16, 0.06, 1.7) for i in (1, 2, 3)],
    'punch_hit': [f('impact_punch_heavy_%03d.ogg' % i, 0.22) for i in (0, 1, 2, 3)],
    'bubble_shot': [f('pluck_%03d.wav' % i, 0.12, 0.04, 1.6) for i in (1, 2)],
    'bubble_pop': [f('drop_%03d.wav' % i, 0.12, 0.04, 1.9) for i in (1, 2, 3)],
    'hit': [f('impact_plate_light_%03d.ogg' % i, 0.12) for i in range(5)],
    'heal_hit': [f('drop_%03d.wav' % i, 0.08, 0.02, 1.25) for i in (2, 3, 4)],
    'kill_bell': [f('impact_bell_heavy_003.ogg', 0.3), f('impact_bell_heavy_002.ogg', 0.3)],
    'kill_glass': [f('glass_004.wav', 0.4)],
    'assist': [f('impact_bell_heavy_002.ogg', 0.25, 0.1, 1.3, -4)],
    'nail_shot': [f('impact_tin_medium_%03d.ogg' % i, 0.1, 0.04, 1.3) for i in range(5)],
    'brick_shot': [f('impact_punch_heavy_%03d.ogg' % i, 0.22, 0.06, 0.8) for i in (0, 2, 4)],
    'brick_impact': [f('impact_mining_%03d.ogg' % i, 0.4, 0.15) for i in range(5)],
    'soda_shot': [f('drop_%03d.wav' % i, 0.1, 0.03, 0.9) for i in (1, 2, 3, 4)],
    'splash': [f('slime_000.ogg', 0.5, 0.2, 1.1)],
    'explosion': [f('explosion_crunch_000.ogg', 0.7, 0.3), f('explosion_crunch_002.ogg', 0.9, 0.4)],
    'slam': [f('low_frequency_explosion_000.ogg', 1.0, 0.4, 1.0, 2)],
    'barrier_up': [f('force_field_%03d.ogg' % i, 0.55, 0.2) for i in (0, 2)],
    'barrier_break': [f('impact_mining_%03d.ogg' % i, 0.5, 0.2, 0.8) for i in range(5)],
    'dash': [f('thruster_fire_001.ogg', 0.35, 0.2, 1.3, -2), f('thruster_fire_003.ogg', 0.35, 0.2, 1.3, -2)],
    'charge': [f('thruster_fire_003.ogg', 0.55, 0.25, 0.9)],
    'ult_dash': [f('laser_large_%03d.ogg' % i, 0.4, 0.15, 0.9) for i in range(3)],
    'fountain': [f('maximize_008.wav', 0.5, 0.2)],
    'throw': [f('impact_soft_medium_%03d.ogg' % i, 0.15, 0.05, 1.3, -6) for i in range(3)],
    'reload': [f('toggle_002.wav', 0.15, 0.05)],
    'hurt': [f('impact_punch_medium_%03d.ogg' % i, 0.17, 0.05, 1.0, -4) for i in range(5)],
    'death': [f('impact_punch_heavy_001.ogg', 0.25, 0.08, 0.7)],
    'step': [f('footstep_wood_%03d.ogg' % i, None, 0.0, 1.0, -8) for i in range(5)],
    'ui_move': [f('select_%03d.wav' % i, 0.1) for i in (1, 2)],
    'ui_ok': [f('confirmation_002.wav', 0.4, 0.1)],
    'ui_back': [f('back_001.wav', 0.2)],
    'point_won': [f('confirmation_004.wav', 0.5, 0.15)],
    'point_lost': [f('error_004.wav', 0.4, 0.15)],
}

for name, variants in BANK.items():
    if only and name not in only:
        continue
    for i, (file, trim, fade, pitch, gain) in enumerate(variants):
        path = os.path.join(src, file)
        if not os.path.exists(path):
            sys.exit('introuvable : ' + file)
        filters = []
        if pitch != 1.0:
            filters += ['asetrate=44100*%g' % pitch, 'aresample=44100']
        if trim:
            filters.append('atrim=0:%g' % trim)
            if fade:
                filters.append('afade=t=out:st=%g:d=%g' % (max(0.0, trim - fade), fade))
        filters.append('volume=%gdB' % gain)
        out = os.path.join(dst, '%s_%d.ogg' % (name, i))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', path, '-ac', '1', '-ar', '44100',
                        '-af', ','.join(filters), '-c:a', 'libvorbis', '-q:a', '5', out], check=True)
print('banque : %d sons, %d fichiers' % (len(BANK), sum(len(v) for v in BANK.values())))

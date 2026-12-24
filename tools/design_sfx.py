"""Sons « en couches » de X Damage : armes, explosions, pas, ambiances et musique de match.
Chaque son associe une attaque (claquement), un corps (échantillon Kenney CC0 et coup grave synthétisé) et une
résonance (espace, débris, métal). Cinq variantes différentes par arme : aucun tir n'est la copie du précédent.
Usage : python3 design_sfx.py <dossier_sons_kenney> <dossier_sfx> <dossier_ambiance> [armes,ultime,pas,ambiance]
(la musique de match est dans compose_music.py). Dépendances : numpy, scipy, ffmpeg."""
import os, subprocess, sys
import numpy as np
from scipy import signal

SR = 44100
SRC, OUT, AMB = sys.argv[1:4]
PARTS = set((sys.argv[4] if len(sys.argv) > 4 else 'armes,ultime,pas,ambiance').split(','))
rng = np.random.default_rng(11)
os.makedirs(AMB, exist_ok=True)
_cache = {}


def decode(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def kenney(name, pitch=1.0, dur=None):
    """Échantillon Kenney, normalisé, silence de tête retiré, hauteur modifiée."""
    if name not in _cache:
        p = os.path.join(SRC, name)
        x = decode(p + '.ogg' if os.path.exists(p + '.ogg') else p + '.wav')
        x = x / (np.max(np.abs(x)) + 1e-9)
        start = np.argmax(np.abs(x) > 0.02)
        _cache[name] = x[max(0, start - 20):]
    x = _cache[name]
    if pitch != 1.0:
        x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    if dur:
        n = min(len(x), int(dur * SR))
        x = x[:n] * np.linspace(1, 0, n) ** 1.4
    return x


def filt(x, kind, f, order=2):
    f = np.minimum(np.atleast_1d(f), SR * 0.45) / (SR / 2)
    return signal.sosfilt(signal.butter(order, f if len(f) > 1 else f[0], kind, output='sos'), x)


def env(n, tau, attack=0.0005):
    t = np.arange(n) / SR
    return np.exp(-t / tau) * np.minimum(1.0, t / attack)


def noise(dur, tau, lo=None, hi=None, attack=0.0005):
    n = int(dur * SR)
    x = rng.standard_normal(n)
    if lo and hi:
        x = filt(x, 'band', [lo, hi])
    elif lo:
        x = filt(x, 'high', lo)
    elif hi:
        x = filt(x, 'low', hi)
    x /= np.sqrt(np.mean(x ** 2)) + 1e-9
    return x * env(n, tau, attack) * 0.4


def thump(f0, f1, tau, sweep=0.02, dur=None):
    """Coup grave : fréquence qui tombe de f0 à f1. Un peu de saturation le rend audible au téléphone."""
    n = int((dur or tau * 6) * SR)
    t = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-t / sweep)
    return np.tanh(2.2 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, tau * 0.75, 0.001)) * 0.42


def ring(freqs, tau, dur=None):
    """Résonance d'un objet : modes inharmoniques qui s'éteignent, les aigus d'abord."""
    n = int((dur or tau * 6) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, f in enumerate(freqs):
        x += np.sin(2 * np.pi * f * rng.uniform(0.985, 1.015) * t + rng.uniform(0, 6)) * np.exp(-t / (tau / (1 + 0.5 * k))) / (1 + 0.4 * k)
    return x * np.minimum(1, t / 0.0008) / len(freqs) * 1.6


def mix(*layers):
    """layers : (son, gain, retard en s)."""
    n = max(int(l[2] * SR) + len(l[0]) for l in layers)
    x = np.zeros(n)
    for s, g, d in layers:
        i = int(d * SR)
        x[i:i + len(s)] += s * g
    return x


def space(x, seconds, wet, hi=4500, pre=0.012):
    """Court espace autour du son (réverbération par convolution)."""
    n = int(seconds * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 6.9 / seconds)
    ir = filt(filt(ir, 'low', hi), 'high', 180)
    ir[:int(pre * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    y = signal.fftconvolve(x, ir) * wet
    y[:len(x)] += x
    return y


def debris(names, count, start, spread, pitch=(0.9, 1.6)):
    return mix(*[(kenney(str(rng.choice(names)), rng.uniform(*pitch), 0.09), rng.uniform(0.15, 0.6), start + spread * rng.random() ** 1.6)
                 for _ in range(count)])


def loudness(x):
    """Niveau de la fenêtre de 60 ms la plus forte, en dB, pondéré comme l'oreille (graves atténués)."""
    y = filt(x, 'high', 150)
    w = int(0.06 * SR)
    if len(y) < w:
        y = np.pad(y, (0, w - len(y)))
    e = np.convolve(y ** 2, np.ones(w) / w, 'valid')
    return 10 * np.log10(np.max(e) + 1e-12)


def write(path, x, target=None, stereo=False, q='5', fade=0.03):
    if not stereo:
        x = filt(x, 'high', 35)
        k = int(fade * SR)
        x[-k:] *= np.linspace(1, 0, k)
        # Coupe la fin inaudible
        loud = np.nonzero(np.abs(x) > 0.0015 * np.max(np.abs(x)))[0]
        x = x[:loud[-1] + 1]
        if target is not None:
            for _ in range(4):  # la limitation douce change le niveau : quelques passes
                x = x * 10 ** ((target - loudness(x)) / 20)
                x = np.where(np.abs(x) > 0.7, np.sign(x) * (0.7 + 0.28 * np.tanh((np.abs(x) - 0.7) / 0.28)), x)
        else:
            x = x / np.max(np.abs(x)) * 0.9
    data = (x.T if stereo else x).astype(np.float32).tobytes()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2' if stereo else '1', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', q, path], input=data, check=True)


def bank(name, make, target, count=5):
    """Remplace toutes les variantes d'un son ; target = niveau perçu (dB)."""
    for f in os.listdir(OUT):
        if f.startswith(name + '_') and f[len(name) + 1:].split('.')[0].isdigit() and int(f[len(name) + 1:].split('.')[0]) >= count:
            os.remove(os.path.join(OUT, f))
    for i in range(count):
        write(os.path.join(OUT, '%s_%d.ogg' % (name, i)), make(i), target)
    print('%-14s %d variantes, %.1f dB' % (name, count, target))


u = rng.uniform
pick = lambda base, k: '%s_%03d' % (base, k)

# --- armes -----------------------------------------------------------------------------------------

def nail_shot(i):  # cloueur pneumatique : tôle, bouffée d'air, petit ressort
    return space(mix((noise(0.006, 0.0015, 3000), 1.0, 0), (kenney(pick('impact_tin_medium', i), u(1.2, 1.35), 0.1), 0.75, 0),
                     (thump(230, 95, 0.022, 0.008), 0.8, 0), (noise(0.09, 0.022, 900, 4200), 0.45, 0.004),
                     (ring([2350, 3710, 5230], 0.03), 0.16, 0.003)), 0.16, 0.10)

def brick_shot(i):  # lance-briques : mortier lourd et souffle
    return space(mix((noise(0.012, 0.004, 1200, 7000), 0.8, 0), (thump(165, 48, 0.085, 0.02), 1.25, 0),
                     (kenney(pick('impact_punch_heavy', i), u(0.72, 0.85), 0.25), 0.8, 0),
                     (kenney(pick('impact_mining', i), u(0.75, 0.9), 0.22), 0.45, 0.006),
                     (noise(0.3, 0.07, 250, 1500), 0.35, 0.01), (ring([410, 690, 1130], 0.08), 0.12, 0.004)), 0.45, 0.16)

def soda_shot(i):  # capsule qui saute, puis pétillement
    n = int(0.03 * SR); t = np.arange(n) / SR
    pop = np.sin(2 * np.pi * np.cumsum(900 * np.exp(-t / 0.012) + 260) / SR) * env(n, 0.008)
    fizz = noise(0.16, 0.05, 4500, 12000, 0.004) * (0.6 + 0.4 * np.repeat(rng.random(int(0.16 * SR) // 180 + 1), 180)[:int(0.16 * SR)])
    return space(mix((pop, 1.0, 0), (noise(0.004, 0.001, 2500), 0.6, 0), (kenney(pick('drop', i % 4 + 1), u(0.85, 1.05), 0.1), 0.6, 0.002),
                     (fizz, 0.35, 0.008), (thump(210, 120, 0.02, 0.01), 0.45, 0)), 0.14, 0.08)

def bubble_shot(i):  # souffle rond et bulle qui se forme
    n = int(0.11 * SR); t = np.arange(n) / SR
    f0 = u(330, 420)
    blip = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 1.5 * (t / 0.11) ** 1.4)) / SR) * env(n, 0.035, 0.004)
    small = np.sin(2 * np.pi * np.cumsum(f0 * 2.1 * (1 + 0.9 * t / 0.11)) / SR) * env(n, 0.018, 0.003)
    return space(mix((blip, 0.9, 0), (small, 0.35, u(0.015, 0.035)), (kenney(pick('pluck', i % 2 + 1), u(1.5, 1.7), 0.09), 0.4, 0),
                     (noise(0.07, 0.02, 700, 2600, 0.003), 0.22, 0)), 0.14, 0.08)

def cork_shot(i):  # carabine de foire : claquement sec, corps grave, écho entre les stands
    body = mix((noise(0.004, 0.0009, 1800), 1.7, 0), (noise(0.05, 0.011, 1000, 9000), 0.9, 0),
               (kenney(pick('explosion_crunch', i), u(1.7, 1.95), 0.22), 0.85, 0), (thump(260, 58, 0.075, 0.014), 1.25, 0),
               (ring([1480, 2630, 4170], 0.05), 0.16, 0.002))
    echo = filt(body, 'low', 1700)
    return space(mix((body, 1, 0), (echo, 0.20, u(0.10, 0.12)), (filt(echo, 'low', 1000), 0.12, u(0.22, 0.26))), 0.9, 0.20, 3200)

def rivet_shot(i):  # tromblon : déflagration large et ferraille
    return space(mix((noise(0.01, 0.003, 1200), 1.0, 0), (kenney(pick('explosion_crunch', i), u(1.15, 1.35), 0.35), 1.0, 0),
                     (thump(190, 46, 0.10, 0.02), 1.2, 0), (kenney(pick('impact_metal_heavy', i), u(1.0, 1.2), 0.25), 0.4, 0.004),
                     (debris(['impact_tin_medium_%03d' % k for k in range(5)], 7, 0.03, 0.16, (1.2, 2.0)), 0.35, 0)), 0.6, 0.18)

def whoosh(dur, peak, i):
    n = int(dur * SR); x = rng.standard_normal(n); out = np.zeros(n)
    steps = 14; h = n // steps
    for k in range(steps):  # filtre qui balaie : le gant passe près de l'oreille
        c = 350 + (peak - 350) * np.sin(np.pi * (k + 0.5) / steps) ** 1.5
        seg = filt(x, 'band', [c * 0.6, c * 1.5])
        w = np.maximum(0, 1 - np.abs(np.arange(n) - (k + 0.5) * h) / h)
        out += seg / (np.std(seg) + 1e-9) * w
    return out * np.sin(np.pi * np.arange(n) / n) ** 1.6 * 0.4

def punch_swing(i):
    return mix((whoosh(u(0.14, 0.18), u(1300, 1900), i), 1.0, 0), (kenney(pick('scratch', i % 4 + 1), u(1.5, 1.8), 0.12), 0.15, 0.03))

def punch_hit(i):  # gant de cuir : claque, chair, coup sourd
    return space(mix((noise(0.03, 0.006, 900, 4500), 1.0, 0), (kenney(pick('impact_punch_heavy', i), u(0.92, 1.05), 0.24), 0.9, 0),
                     (thump(150, 52, 0.06, 0.015), 1.2, 0), (kenney(pick('impact_soft_heavy', i), u(0.8, 1.0), 0.2), 0.4, 0.004)), 0.22, 0.10)

def explosion(i):
    return space(mix((noise(0.02, 0.006, 900), 1.1, 0), (kenney(pick('explosion_crunch', i), u(0.85, 1.05), 0.9), 0.9, 0),
                     (thump(120, 34, 0.24, 0.05), 1.3, 0), (noise(0.7, 0.16, 90, 900), 0.6, 0.01),
                     (debris(['impact_mining_%03d' % k for k in range(5)] + ['impact_wood_light_%03d' % k for k in range(5)], 12, 0.12, 0.7), 0.35, 0)), 1.1, 0.22)

def slam(i):
    return space(mix((noise(0.015, 0.005, 700), 0.9, 0), (kenney('low_frequency_explosion_00%d' % (i % 2), u(0.9, 1.1), 1.0), 0.8, 0),
                     (thump(105, 32, 0.28, 0.05), 1.4, 0), (kenney(pick('impact_plate_heavy', i), u(0.7, 0.85), 0.5), 0.5, 0.002),
                     (debris(['impact_mining_%03d' % k for k in range(5)], 9, 0.08, 0.5), 0.35, 0)), 1.0, 0.2)

if 'armes' in PARTS:
    bank('nail_shot', nail_shot, -16.5)
    bank('brick_shot', brick_shot, -10.5)
    bank('soda_shot', soda_shot, -12.5)
    bank('bubble_shot', bubble_shot, -16.0)
    bank('cork_shot', cork_shot, -12.0)
    bank('rivet_shot', rivet_shot, -12.5)
    bank('punch_swing', punch_swing, -15.5)
    bank('punch_hit', punch_hit, -10.0)
    bank('explosion', explosion, -10.5, 4)
    bank('slam', slam, -9.5, 3)

# --- signal « ultime prêt » -----------------------------------------------------------------------------

def ult_ready(_i):
    """Souffle qui monte, puis accord brillant (ré, la, ré, fa dièse) sur un coup grave : reconnaissable en plein combat."""
    n = int(0.26 * SR); t = np.arange(n) / SR / 0.26
    rise = filt(rng.standard_normal(n), 'high', 1800); rise = rise / np.std(rise) * t ** 2.5 * 0.16
    f = 300 * 4 ** t
    rise += np.sin(2 * np.pi * np.cumsum(f) / SR) * t ** 2 * 0.22
    def bell(freq, tau):
        m = int(tau * 5 * SR); k = np.arange(m) / SR
        x = sum(g * np.sin(2 * np.pi * freq * h * k) * np.exp(-k / (tau / h ** 0.7)) for h, g in ((1, 1.0), (2, 0.45), (3.01, 0.22), (4.2, 0.1)))
        return x * np.minimum(1, k / 0.002)
    chord = mix((bell(587.3, 0.30), 0.42, 0), (bell(880.0, 0.30), 0.38, 0.055), (bell(1174.7, 0.34), 0.42, 0.11), (bell(1480.0, 0.30), 0.22, 0.11))
    spark = mix(*[(ring([u(3200, 6500)], 0.05), 0.10, 0.12 + 0.045 * k) for k in range(7)])
    return space(mix((rise, 1, 0), (chord, 1, 0.25), (thump(150, 62, 0.09), 0.8, 0.25), (noise(0.02, 0.005, 2500), 0.3, 0.25), (spark, 1, 0.25)), 0.9, 0.22, 7000)

if 'ultime' in PARTS:
    bank('ult_ready', ult_ready, -13.0, 1)

# --- pas ---------------------------------------------------------------------------------------------

def step(surface, heavy):
    def make(i):
        p = 0.78 if heavy else 1.0
        base = {'pierre': 'footstep_concrete', 'bois': 'footstep_wood', 'metal': 'footstep_concrete', 'herbe': 'footstep_grass'}[surface]
        layers = [(kenney(pick(base, i), p * u(0.94, 1.06), 0.3), 1.0, 0)]
        if surface == 'metal':
            layers.append((kenney(pick('impact_metal_light', i), p * u(0.55, 0.65), 0.22), 0.35, 0.004))
        if surface == 'bois':
            layers.append((thump(150 * p, 85 * p, 0.03, 0.01), 0.4, 0))
        if heavy:
            layers.append((thump(95, 48, 0.05, 0.012), 0.9, 0))
            layers.append((kenney(pick('impact_soft_heavy', i), 0.7, 0.18), 0.35, 0))
        return mix(*layers)
    return make

def roller(i):  # rollers de Zip : roulement bref, puis petit clac de l'appui
    n = int(u(0.24, 0.3) * SR); t = np.arange(n) / SR
    roll = filt(rng.standard_normal(n), 'band', [700, 2600]); roll /= np.std(roll)
    grain = 0.75 + 0.25 * signal.square(2 * np.pi * u(48, 60) * t, 0.4)
    roll *= filt(grain, 'low', 300) * np.sin(np.pi * t / t[-1]) ** 0.8 * 0.35
    return mix((roll, 1, 0), (kenney(pick('impact_generic_light', i), u(1.3, 1.6), 0.05), 0.35, 0.01))

if 'pas' in PARTS:
    for s in ('pierre', 'bois', 'metal', 'herbe'):
        bank('step_' + s, step(s, False), -25.0)
        bank('step_lourd_' + s, step(s, True), -22.5)
    bank('step_roller', roller, -25.0)

# --- ambiances ---------------------------------------------------------------------------------------

def loopable(make, seconds, cross=2.0):
    """Boucle sans raccord audible : la fin se fond dans le début (puissance constante)."""
    n, k = int(seconds * SR), int(cross * SR)
    x = make(n + k)
    a = np.sin(np.linspace(0, np.pi / 2, k)); b = np.cos(np.linspace(0, np.pi / 2, k))
    y = x[..., :n].copy()
    y[..., :k] = y[..., :k] * a + x[..., n:n + k] * b
    return y

def slow(n, period, lo, hi):
    """Courbe aléatoire lente."""
    m = int(n / SR / period) + 4
    return np.interp(np.arange(n) / SR / period, np.arange(m), rng.uniform(lo, hi, m))

def smooth(x, sec=0.4):
    return signal.sosfiltfilt(signal.butter(1, 1 / sec / (SR / 2), output='sos'), x)

def level(x, db):
    return x * 10 ** ((db - 10 * np.log10(np.mean(x ** 2))) / 20)

def waves(n):
    out = np.zeros((2, n))
    for c in range(2):  # ressac : grondement de fond et lames qui déferlent
        base = filt(rng.standard_normal(n), 'low', 420) * 1.2
        out[c] += base * smooth(slow(n, 3.0, 0.5, 1.0))
    t = 0.4
    while t < n / SR - 1:
        d = u(2.6, 4.2); m = int(d * SR); i = int(t * SR); m = min(m, n - i)
        tt = np.linspace(0, 1, m)
        w = filt(rng.standard_normal(m), 'band', [350, 3200]) * (tt ** 1.4) * np.exp(-((tt - 0.42) / 0.26) ** 2) * 2.4
        foam = filt(rng.standard_normal(m), 'high', 3500) * np.exp(-((tt - 0.62) / 0.2) ** 2) * 0.35
        p = u(0.25, 0.75)
        out[0, i:i + m] += (w + foam) * np.sqrt(p); out[1, i:i + m] += (w + foam) * np.sqrt(1 - p)
        t += u(1.8, 3.4)
    return level(out, -24)

def gull(i):  # cri de mouette : notes qui montent puis tombent, riches en harmoniques, un peu rauques
    parts, t0 = [], 0.0
    for k in range(int(u(2, 6))):
        d = u(0.22, 0.42) * (1.5 if k == 0 else 1); n = int(d * SR); t = np.linspace(0, 1, n)
        f = u(1050, 1250) * (1 + 0.55 * np.sin(np.pi * t ** 0.6) - 0.25 * t) * (1 + 0.012 * np.sin(2 * np.pi * 28 * t * d))
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = sum(np.sin(h * ph) * g for h, g in ((1, 0.6), (2, 1.0), (3, 0.6), (4, 0.3)))
        x *= 1 + 0.25 * filt(rng.standard_normal(n), 'low', 120) * 6
        parts.append((x * np.sin(np.pi * t) ** 0.7, u(0.6, 1.0), t0)); t0 += d + u(0.04, 0.16)
    return space(filt(mix(*parts), 'low', 6000), 1.2, 0.35)

def buoy(i):
    x = mix((ring([523 * u(0.99, 1.01), 1240, 1893, 2710], 1.4, 3.5), 1.0, 0), (noise(0.02, 0.005, 1500), 0.2, 0))
    return space(mix((x, 1, 0), (x, 0.6, u(0.8, 1.2))), 1.5, 0.3)

def horn(i):  # corne de brume d'un cargo, au loin
    n = int(3.2 * SR); t = np.arange(n) / SR; f = (92, 110)[i % 2]
    x = sum(np.sin(2 * np.pi * f * h * t + rng.random() * 6) / h ** 0.8 for h in range(1, 12))
    return space(filt(x, 'low', 700) * np.minimum(1, t / 0.25) * np.minimum(1, (3.2 - t) / 0.6), 2.5, 0.5, 1500)

def coaster(i):  # wagon de montagnes russes qui passe au loin
    n = int(3.5 * SR); t = np.arange(n) / SR
    x = filt(rng.standard_normal(n), 'band', [120, 900]) * (0.6 + 0.4 * signal.square(2 * np.pi * np.cumsum(9 + 5 * np.sin(np.pi * t / 3.5)) / SR, 0.3))
    clack = mix(*[(kenney(pick('impact_metal_light', int(u(0, 5))), u(0.6, 0.8), 0.08), u(0.2, 0.5), k * 0.11 + 0.2) for k in range(26)])
    m = min(n, len(clack)); x[:m] += clack[:m] * 0.8
    return space(filt(x, 'low', 2600) * np.sin(np.pi * t / 3.5) ** 1.3, 1.4, 0.35)

def game_bell(i):  # stand de tir : une cible touchée
    return space(mix((ring([1870, 3120, 4630], 0.35, 1.4), 1, 0), (ring([1870, 3120], 0.35, 1.4), 0.7, 0.14 if i % 2 else 0.24)), 0.9, 0.3)

def crowd(n):
    """Brouhaha : des dizaines de phrases en français superposées, trop nombreuses pour être comprises."""
    folder = os.environ.get('FOULE', '')
    clips = [decode(os.path.join(folder, f)) for f in sorted(os.listdir(folder)) if f.endswith('.wav')]
    out = np.zeros((2, n))
    for v in range(34):
        t, pan, rate, far = 0, u(0.1, 0.9), u(0.84, 1.18), u(0.25, 1.0)
        while t < n:
            x = clips[int(u(0, len(clips)))]
            x = np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)
            x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * far
            m = min(len(x), n - t)
            out[0, t:t + m] += x[:m] * np.sqrt(1 - pan); out[1, t:t + m] += x[:m] * np.sqrt(pan)
            t += len(x) + int(u(0.2, 1.6) * SR)
    for c in range(2):
        y = space(filt(filt(out[c], 'low', 2400), 'high', 220), 1.6, 0.9, 2600)[:n]
        out[c] = y
    return level(out, -27)

def hum(n):
    t = np.arange(n) / SR
    out = np.stack([filt(rng.standard_normal(n), 'low', 260) * 0.7 for _ in range(2)])
    out += sum(np.sin(2 * np.pi * f * t) * g for f, g in ((50, 0.12), (100, 0.10), (150, 0.05))) * smooth(slow(n, 2.0, 0.7, 1.0))
    return level(out, -32)

def organ_waltz():
    """Valse d'orgue de foire (composition originale), 16 mesures à 3 temps : boucle exacte."""
    beat = 60 / 150; n = int(48 * beat * SR); out = np.zeros(n)
    F = lambda m: 440 * 2 ** ((m - 69) / 12)
    def pipe(m, d, kind):
        k = int((d + 0.08) * SR); t = np.arange(k) / SR; f = F(m)
        vib = 1 + 0.004 * np.sin(2 * np.pi * 6.2 * t)
        ph = 2 * np.pi * np.cumsum(f * vib) / SR
        h = {'flute': ((1, 1), (2, 0.35), (3, 0.12)), 'anche': ((1, 0.6), (2, 0.7), (3, 0.6), (4, 0.35), (5, 0.25), (6, 0.15)), 'basse': ((1, 1), (2, 0.5), (3, 0.3))}[kind]
        x = sum(np.sin(a * ph) * g for a, g in h) + filt(rng.standard_normal(k), 'band', [f, f * 3]) * 0.03
        return x * np.minimum(1, t / 0.02) * np.clip((d + 0.08 - t) / 0.07, 0, 1)
    def put(x, b, g):
        i = int(b * beat * SR); idx = (i + np.arange(len(x))) % n; np.add.at(out, idx, x * g)
    chords = [(48, (64, 67, 72)), (48, (64, 67, 72)), (43, (62, 65, 71)), (43, (62, 65, 71)), (43, (62, 65, 71)), (43, (62, 65, 71)), (48, (64, 67, 72)), (48, (64, 67, 72)),
              (53, (65, 69, 72)), (53, (65, 69, 72)), (48, (64, 67, 72)), (45, (64, 69, 72)), (50, (62, 66, 72)), (43, (62, 65, 71)), (48, (64, 67, 72)), (48, (64, 67, 72))]
    tune = [(76, 1), (79, 1), (84, 1), (83, 2), (79, 1), (77, 1), (79, 1), (83, 1), (81, 2), (77, 1), (74, 1), (77, 1), (81, 1), (79, 2), (77, 1), (76, 1), (77, .5), (78, .5), (79, 1), (79, 3),
            (81, 1), (84, 1), (89, 1), (88, 2), (84, 1), (86, .5), (84, .5), (83, .5), (84, .5), (88, 1), (84, 2), (81, 1), (78, 1), (81, 1), (86, 1), (83, 1), (79, 1), (77, 1), (76, 1), (79, 1), (84, 1), (84, 2), (79, 1)]
    for bar, (low, notes) in enumerate(chords):
        put(pipe(low - (0 if bar % 2 == 0 else 5), 0.8 * beat, 'basse'), bar * 3, 0.5)
        for b in (1, 2):
            for m in notes:
                put(pipe(m, 0.4 * beat, 'flute'), bar * 3 + b, 0.13)
            put(noise(0.05, 0.012, 5000), bar * 3 + b, 0.16)
        put(thump(110, 60, 0.05), bar * 3, 0.35)
    b = 0.0
    for m, d in tune:
        put(pipe(m, d * beat * 0.92, 'anche'), b, 0.22); put(pipe(m + 12, d * beat * 0.92, 'flute'), b, 0.10); b += d
        if d >= 1:
            put(ring([F(m + 24), F(m + 24) * 2.76], 0.18, 0.8), b - d, 0.08)
    assert abs(b - 48) < 1e-6, b
    y = np.concatenate([out, out])
    return space(filt(y, 'low', 7000), 0.8, 0.22)[n:2 * n]

if 'ambiance' in PARTS:
    A = lambda name: os.path.join(AMB, name + '.ogg')
    write(A('port_mer'), loopable(waves, 24), stereo=True, q='3')
    write(A('arene'), loopable(hum, 10), stereo=True, q='2')
    x = organ_waltz(); np.save('/tmp/orgue.npy', x)
    write(A('fete_orgue'), np.stack([x, x]) / np.max(np.abs(x)) * 0.6, stereo=True, q='3')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', A('fete_orgue'), '-ac', '1', '-c:a', 'libvorbis', '-q:a', '3', A('m')], check=True); os.replace(A('m'), A('fete_orgue'))
    if os.environ.get('FOULE'):
        write(A('fete_foule'), loopable(crowd, 26), stereo=True, q='3')
    for name, make, count in (('mouette', gull, 5), ('bouee', buoy, 2), ('corne', horn, 2), ('wagon', coaster, 3), ('stand', game_bell, 3)):
        for i in range(count):
            write(A('%s_%d' % (name, i)), make(i), -16, q='3')
    print('ambiances ok')

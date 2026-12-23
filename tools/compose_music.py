"""Compose et synthétise les musiques de X Damage (créations originales, aucun échantillon externe).
- intro_theme : thème épique de l'intro (35 s) : nappe et coups sourds, ostinato de cordes, thème des cuivres,
  chœur, montée, silence puis accord final (frappe du titre à 30,6 s).
- menu_loop : boucle plus calme pour le menu (20 s, raccord sans coupure).
Style « bande-annonce hybride » : tambours taiko et coups de basse synthétisés, cordes et cuivres en
dents de scie filtrées, chœur par formants, réverbération par convolution.
- match_1 à match_3 : couches synchronisées de la musique de match (20 s, voir scripts/core/match_music.gd).
Usage : python3 -I compose_music.py <dossier_sortie> [match]
Dépendances : numpy, scipy ; ffmpeg pour l'encodage OGG."""
import os, subprocess, sys
import numpy as np
from scipy import signal

SR = 44100
BPM = 96.0
BEAT = 60.0 / BPM
BAR = BEAT * 4
rng = np.random.default_rng(7)


def note_freq(n):
    """Nom de note (« D4 », « Bb3 ») → fréquence."""
    names = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
    k = names[n[0]]
    i = 1
    if n[i] in '#b':
        k += 1 if n[i] == '#' else -1
        i += 1
    octave = int(n[i:])
    midi = 12 * (octave + 1) + k
    return 440.0 * 2 ** ((midi - 69) / 12)


def saw(f, n, phase0=0.0):
    """Dent de scie à bande limitée (polyBLEP)."""
    dt = f / SR
    ph = (phase0 + dt * np.arange(n)) % 1.0
    s = 2 * ph - 1
    m = ph < dt
    t = ph[m] / dt
    s[m] -= t + t - t * t - 1
    m = ph > 1 - dt
    t = (ph[m] - 1) / dt
    s[m] -= t * t + t + t + 1
    return s


def adsr(n, a, d, s, r, total=None):
    env = np.ones(n) * s
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n)
    env[:na] = np.linspace(0, 1, na, endpoint=False)
    nd = min(nd, n - na)
    env[na:na + nd] = np.linspace(1, s, nd, endpoint=False)
    if nr > 0:
        nr = min(nr, n)
        env[n - nr:] *= np.linspace(1, 0, nr) ** 1.5
    return env


def lowpass(x, fc, order=2):
    b, a = signal.butter(order, min(fc, SR * 0.45) / (SR / 2), 'low')
    return signal.lfilter(b, a, x)


def highpass(x, fc, order=2):
    b, a = signal.butter(order, fc / (SR / 2), 'high')
    return signal.lfilter(b, a, x)


def bandpass(x, lo, hi, order=2):
    b, a = signal.butter(order, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], 'band')
    return signal.lfilter(b, a, x)


class Track:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.buses = {}  # nom → [gauche, droite, réverb]

    def add(self, bus, t, x, pan=0.0, gain=1.0):
        if bus not in self.buses:
            self.buses[bus] = np.zeros((2, self.n))
        i = int(t * SR)
        if i >= self.n:
            return
        x = x[: self.n - i] * gain
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        self.buses[bus][0, i:i + len(x)] += x * l * 1.414
        self.buses[bus][1, i:i + len(x)] += x * r * 1.414


# --- instruments -------------------------------------------------------------------------------

def taiko(vel=1.0, low=True):
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    f0, f1 = (110, 52) if low else (190, 95)
    f = f1 + (f0 - f1) * np.exp(-t * 28)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (4.5 if low else 7))
    hit = lowpass(rng.standard_normal(n), 900) * np.exp(-t * 35) * 0.6
    return np.tanh((body + hit) * 1.6) * vel


def boom(vel=1.0):
    n = int(3.0 * SR)
    t = np.arange(n) / SR
    f = 30 + 40 * np.exp(-t * 6)
    sub = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 1.3)
    crack = lowpass(rng.standard_normal(n), 2500) * np.exp(-t * 18) * 0.5
    return np.tanh((sub * 1.4 + crack) * 1.8) * vel * 0.9


def crash(length=3.0, vel=1.0):
    n = int(length * SR)
    t = np.arange(n) / SR
    noise = highpass(rng.standard_normal(n), 4500) * 0.7
    metal = sum(np.sin(2 * np.pi * f * t + rng.random() * 6) for f in (3120, 4480, 5370, 6830, 8210)) * 0.08
    return (noise + metal) * np.exp(-t * (1.6 / length * 3)) * vel * 0.5


def reverse_crash(length=2.5):
    x = crash(length, 1.0)[::-1]
    return x * np.linspace(0, 1, len(x)) ** 2


def riser(length):
    n = int(length * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    steps = 24
    seg = n // steps
    for k in range(steps):
        c = 300 * (12000 / 300) ** (k / steps)
        part = bandpass(noise[k * seg:(k + 1) * seg + 200], c * 0.7, c * 1.4)
        out[k * seg:k * seg + len(part)] += part[: n - k * seg]
    tone = saw(1.0, n)
    f = 110 * (2 ** (np.linspace(0, 3, n)))
    tone = lowpass(np.sin(2 * np.pi * np.cumsum(f) / SR), 3000) * 0.25
    return (out * 0.5 + tone) * (np.linspace(0, 1, n) ** 2) * 0.8


def strings_pad(freqs, length, vel=1.0, bright=1800):
    n = int(length * SR)
    x = np.zeros(n)
    for f in freqs:
        for det in (-0.12, 0.0, 0.11):
            x += saw(f * 2 ** (det / 12), n, rng.random())
    x = lowpass(x / (3 * len(freqs)), bright, 2)
    vib = 1 + 0.02 * np.sin(2 * np.pi * 5.2 * np.arange(n) / SR)
    return x * adsr(n, 0.45, 0.3, 0.85, 0.6) * vel * vib


def string_stab(f, length=0.22, vel=1.0):
    n = int((length + 0.15) * SR)
    x = sum(saw(f * 2 ** (d / 12), n, rng.random()) for d in (-0.1, 0.0, 0.1)) / 3
    x = lowpass(x, 2600, 2)
    return x * adsr(n, 0.008, length, 0.0, 0.08) * vel


def brass(f, length, vel=1.0, bright=1.0):
    n = int((length + 0.25) * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.3) * 3, 0, 1)
    ph = np.cumsum(f * vib) / SR
    x = 0.0
    for d in (-0.06, 0.06):
        x = x + saw(f * 2 ** (d / 12), n, rng.random())
    x = x / 2 + 0.3 * np.sign(np.sin(2 * np.pi * ph))
    env = adsr(n, 0.06, 0.25, 0.8, 0.25)
    dark = lowpass(x, 900 * bright)
    light = lowpass(x, 2600 * bright)
    attack = np.exp(-t * 5)
    return (dark * (1 - attack) + light * attack) * env * vel * 0.6


def braam(root, length=2.4, vel=1.0):
    n = int(length * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for semis in (0, 7, 12, 15, 19):
        for d in (-0.15, 0.0, 0.15):
            x += saw(root * 2 ** ((semis + d) / 12), n, rng.random())
    x /= 15
    # Filtre qui s'ouvre d'un coup puis se referme (par tranches)
    out = np.zeros(n)
    seg = 2048
    for k in range(0, n, seg):
        c = 250 + 2600 * np.exp(-(k / SR) * 1.6) * min(1.0, (k / SR) * 12 + 0.1)
        out[k:k + seg] = lowpass(x[max(0, k - 2048):k + seg], c)[-len(x[k:k + seg]):]
    return np.tanh(out * 2.5) * adsr(n, 0.02, 0.4, 0.75, 1.0) * vel * 0.7


def choir(freqs, length, vel=1.0):
    n = int(length * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f in freqs:
        for d in (-0.15, -0.05, 0.05, 0.15):
            vib = 1 + 0.006 * np.sin(2 * np.pi * (4.8 + rng.random()) * t + rng.random() * 6)
            ph = np.cumsum(f * 2 ** (d / 12) * vib) / SR
            x += 2 * (ph % 1) - 1
    x /= 4 * len(freqs)
    # Voyelle « a » : trois formants
    y = bandpass(x, 650, 950) * 1.0 + bandpass(x, 1050, 1300) * 0.6 + bandpass(x, 2500, 3000) * 0.25
    return y * adsr(n, 0.8, 0.5, 0.9, 1.0) * vel * 2.2


def bass(f, length, vel=1.0):
    n = int((length + 0.1) * SR)
    x = lowpass(saw(f, n) + 0.5 * saw(f / 2, n), 420)
    return x * adsr(n, 0.01, 0.2, 0.7, 0.12) * vel


def reverb(stereo, seconds=2.4, wet=0.28):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = []
    for _ in range(2):
        noise = rng.standard_normal(n) * np.exp(-t * 6.9 / seconds)
        noise = lowpass(noise, 6000)
        noise[: int(0.02 * SR)] = 0
        ir.append(noise / np.sqrt(np.sum(noise ** 2)))
    out = np.zeros((2, stereo.shape[1] + n - 1))
    for c in range(2):
        out[c] = signal.fftconvolve(stereo[c], ir[c])
    dry = np.zeros_like(out)
    dry[:, : stereo.shape[1]] = stereo
    return dry * (1 - wet) + out * wet * 2.2


BUS_GAIN = {'tambours': 0.7, 'basse': 0.65, 'braam': 0.85, 'cuivres': 1.35, 'cordes': 1.2, 'choeur': 1.2,
            'nappe': 1.0, 'effets': 0.8}


def mixdown(track, wets, tail=False):
    total = None
    for bus, x in track.buses.items():
        y = reverb(x * BUS_GAIN.get(bus, 1.0), 2.6, wets.get(bus, 0.25))
        if total is None:
            total = np.zeros((2, track.n + int(2.6 * SR)))
        total[:, : y.shape[1]] += y[:, : total.shape[1]]
    if not tail:
        # Boucle : la queue de réverbération revient au début (raccord sans coupure)
        loop = total[:, : track.n].copy()
        loop[:, : total.shape[1] - track.n] += total[:, track.n:]
        total = loop
    # Pas d'infragraves inutiles (haut-parleurs de téléphone), présence un peu relevée
    for c in range(2):
        total[c] = highpass(total[c], 38)
        total[c] += bandpass(total[c], 1200, 4000) * 0.25
    peak = np.max(np.abs(total))
    total = np.tanh(total / peak * 1.25) / np.tanh(1.25) * 0.93
    return total


def save(stereo, path):
    raw = path + '.raw'
    (stereo.T.astype(np.float32)).tofile(raw)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', raw,
                    '-c:a', 'libvorbis', '-q:a', '5', path], check=True)
    os.remove(raw)


# --- partitions --------------------------------------------------------------------------------

CHORDS = [  # ré mineur : i – VI – III – VII
    ('D', ['D3', 'F3', 'A3'], 'D2'),
    ('Bb', ['Bb2', 'D3', 'F3'], 'Bb1'),
    ('F', ['F3', 'A3', 'C4'], 'F2'),
    ('C', ['C3', 'E3', 'G3'], 'C2'),
]
OSTINATO = ['D4', 'D4', 'A3', 'D4', 'F4', 'D4', 'A3', 'D4']
OST_FOR = {'D': 0, 'Bb': -4, 'F': 3, 'C': -2}
THEME = [  # cuivres : (note, durée en temps)
    ('D4', 1), ('A4', 1.5), ('G4', 0.5), ('F4', 1),
    ('E4', 1), ('F4', 1), ('D4', 2),
    ('D4', 1), ('A4', 1), ('C5', 1), ('Bb4', 1),
    ('A4', 3), ('G4', 0.5), ('A4', 0.5),
    ('D5', 1.5), ('C5', 0.5), ('Bb4', 1), ('A4', 1),
    ('G4', 1), ('A4', 1), ('F4', 2),
    ('E4', 1), ('F4', 1), ('G4', 1), ('E4', 1),
    ('D4', 4),
]


def transpose(n, semis):
    f = note_freq(n)
    return f * 2 ** (semis / 12)


def ostinato_bar(tr, t0, chord, vel=1.0, octave=1.0, bus='cordes'):
    shift = OST_FOR[chord]
    for k, n in enumerate(OSTINATO):
        f = transpose(n, shift) * octave
        tr.add(bus, t0 + k * BEAT / 2, string_stab(f, 0.2, vel * (1.0 if k % 2 == 0 else 0.75)),
               pan=-0.3 if k % 2 else 0.3, gain=0.5)


def drum_bar(tr, t0, full=True, vel=1.0):
    pattern = [(0, 1.0, True), (1.5, 0.7, False), (2, 0.9, True), (3, 0.6, False), (3.5, 0.7, False)]
    if full:
        pattern += [(0.75, 0.5, False), (2.75, 0.5, False), (3.75, 0.8, True)]
    for b, v, low in pattern:
        tr.add('tambours', t0 + b * BEAT, taiko(v * vel, low), pan=-0.2 if low else 0.25)


def theme(tr, t0, vel=1.0, octave=1.0):
    t = t0
    for n, beats in THEME:
        f = note_freq(n) * octave
        tr.add('cuivres', t, brass(f, beats * BEAT * 0.95, vel), pan=0.1)
        t += beats * BEAT
    return t


def compose_intro():
    tr = Track(35.5)
    # Mesures 1-2 : nappe grave, coups sourds, crash inversé vers la mesure 3
    tr.add('nappe', 0.0, strings_pad([note_freq('D2'), note_freq('A2'), note_freq('D3')], BAR * 2 + 0.6, 0.8, 900))
    tr.add('tambours', 0.0, boom(0.9))
    tr.add('tambours', BAR, boom(0.8))
    tr.add('tambours', BAR * 1.5, taiko(0.5))
    tr.add('effets', BAR * 2 - 2.5, reverse_crash(2.5), gain=0.6)
    # Mesures 3-6 : ostinato de cordes, accords, tambours
    for bar in range(2, 6):
        name, pad, low = CHORDS[(bar - 2) % 4]
        t0 = bar * BAR
        ostinato_bar(tr, t0, name, 0.9)
        tr.add('nappe', t0, strings_pad([note_freq(n) for n in pad], BAR + 0.3, 0.55))
        tr.add('basse', t0, bass(note_freq(low), BAR * 0.9, 0.8))
        drum_bar(tr, t0, full=bar >= 4, vel=0.8)
    tr.add('effets', 2 * BAR, crash(3.0, 0.6))
    # Mesures 7-10 : thème des cuivres et chœur
    tr.add('effets', 6 * BAR, crash(3.5, 0.9))
    tr.add('tambours', 6 * BAR, boom(0.8))
    for bar in range(6, 10):
        name, pad, low = CHORDS[(bar - 6) % 4]
        t0 = bar * BAR
        ostinato_bar(tr, t0, name, 1.0)
        tr.add('nappe', t0, strings_pad([note_freq(n) for n in pad], BAR + 0.3, 0.6, 2200))
        tr.add('choeur', t0, choir([note_freq(n) * 2 for n in pad], BAR + 0.5, 0.55))
        tr.add('basse', t0, bass(note_freq(low), BAR * 0.9, 0.9))
        drum_bar(tr, t0, full=True, vel=1.0)
    t = 6 * BAR
    for n, beats in THEME[:13]:  # première moitié du thème sur 4 mesures
        tr.add('cuivres', t, brass(note_freq(n), beats * BEAT * 0.95, 0.9), pan=0.1)
        tr.add('cuivres', t, brass(note_freq(n) / 2, beats * BEAT * 0.95, 0.5, 0.8), pan=-0.2)
        t += beats * BEAT
    # Mesures 11-12 : montée (braams, ostinato à l'octave, roulement qui accélère, souffle montant)
    for bar in (10, 11):
        name, pad, low = CHORDS[bar - 10 + 2]
        t0 = bar * BAR
        tr.add('braam', t0, braam(note_freq(low), BAR * 0.95, 1.0))
        ostinato_bar(tr, t0, name, 1.0, octave=2.0)
        tr.add('choeur', t0, choir([note_freq(n) * 2 for n in pad], BAR + 0.3, 0.7))
    roll_t = 10 * BAR
    k = 0
    while roll_t < 12 * BAR - BEAT * 0.3:
        frac = (roll_t - 10 * BAR) / (2 * BAR)
        tr.add('tambours', roll_t, taiko(0.35 + 0.6 * frac, low=k % 2 == 0), pan=0.3 if k % 2 else -0.3)
        roll_t += BEAT / 2 * (1 - 0.75 * frac)
        k += 1
    tr.add('effets', 10 * BAR, riser(2 * BAR - BEAT * 0.25), gain=0.55)
    # Silence d'un temps puis accord final (frappe du titre)
    hit = 12 * BAR + BEAT
    tr.add('tambours', hit, boom(1.0))
    tr.add('tambours', hit, taiko(1.0))
    tr.add('effets', hit, crash(4.5, 1.0))
    tr.add('braam', hit, braam(note_freq('D1') * 2, 3.8, 1.0))
    tr.add('nappe', hit, strings_pad([note_freq(n) for n in ('D3', 'A3', 'D4', 'F4', 'A4')], 3.8, 0.8, 2600))
    tr.add('choeur', hit, choir([note_freq(n) for n in ('D4', 'F4', 'A4', 'D5')], 3.6, 0.8))
    for n in ('D4', 'A4', 'D5'):
        tr.add('cuivres', hit, brass(note_freq(n), 3.0, 0.8))
    print('frappe du titre à %.2f s' % hit)
    return mixdown(tr, {'tambours': 0.15, 'cordes': 0.22, 'nappe': 0.35, 'choeur': 0.45, 'cuivres': 0.3,
                        'effets': 0.3, 'braam': 0.25, 'basse': 0.08}, tail=True)


def compose_menu():
    tr = Track(8 * BAR)
    for bar in range(8):
        name, pad, low = CHORDS[bar % 4]
        t0 = bar * BAR
        ostinato_bar(tr, t0, name, 0.55)
        tr.add('nappe', t0, strings_pad([note_freq(n) for n in pad], BAR + 0.4, 0.5, 1500))
        tr.add('basse', t0, bass(note_freq(low), BAR * 0.9, 0.6))
        for b, v in ((0, 0.55), (2, 0.4), (3.5, 0.35)):
            tr.add('tambours', t0 + b * BEAT, taiko(v), pan=-0.15)
        if bar >= 4:
            tr.add('choeur', t0, choir([note_freq(n) * 2 for n in pad], BAR + 0.5, 0.35))
    t = 4 * BAR
    for n, beats in THEME[:13]:
        tr.add('cuivres', t, brass(note_freq(n), beats * BEAT * 0.95, 0.5, 0.8), pan=0.1)
        t += beats * BEAT
    return mixdown(tr, {'tambours': 0.15, 'cordes': 0.25, 'nappe': 0.4, 'choeur': 0.5, 'cuivres': 0.35,
                        'basse': 0.08}, tail=False) * 0.8


def compose_match():
    """Musique de match : trois couches de même durée, jouées ensemble et dosées en direct selon la tension.
    1 = pulsation grave, 2 = cordes et percussions, 3 = cuivres, chœur et tambours (prolongation)."""
    length = 8 * BAR
    layers = [Track(length) for _ in range(3)]
    for bar in range(8):
        name, pad, low = CHORDS[bar % 4]
        t0 = bar * BAR
        f = note_freq(low)
        for k in range(8):  # basse en croches, accent sur les temps
            layers[0].add('basse', t0 + k * BEAT / 2, bass(f, BEAT * 0.36, 0.75 if k % 2 == 0 else 0.45))
        layers[0].add('nappe', t0, strings_pad([note_freq(n) for n in pad], BAR + 0.4, 0.32, 1100))
        layers[0].add('tambours', t0, taiko(0.5), pan=-0.1)
        layers[0].add('tambours', t0 + 2.5 * BEAT, taiko(0.3), pan=0.1)
        ostinato_bar(layers[1], t0, name, 0.8)
        drum_bar(layers[1], t0, full=False, vel=0.6)
        for k in range(16):  # charleston serré
            layers[1].add('effets', t0 + k * BEAT / 4, highpass(rng.standard_normal(2200), 7000) * np.exp(-np.arange(2200) / 380) * (0.16 if k % 4 == 2 else 0.08), pan=0.3)
        ostinato_bar(layers[2], t0, name, 0.8, octave=2.0)
        drum_bar(layers[2], t0, full=True, vel=0.9)
        layers[2].add('choeur', t0, choir([note_freq(n) * 2 for n in pad], BAR + 0.5, 0.5))
        if bar % 4 == 0:
            layers[2].add('effets', t0, crash(3.0, 0.6))
            layers[2].add('braam', t0, braam(f, BAR * 0.95, 0.6))
    t = 0.0
    for n, beats in THEME:
        if t >= length - 0.01:
            break
        layers[2].add('cuivres', t, brass(note_freq(n), beats * BEAT * 0.95, 0.8), pan=0.1)
        t += beats * BEAT
    wets = {'tambours': 0.12, 'cordes': 0.2, 'nappe': 0.35, 'choeur': 0.4, 'cuivres': 0.28, 'effets': 0.2, 'braam': 0.2, 'basse': 0.06}
    return [mixdown(l, wets) * g for l, g in zip(layers, (0.55, 0.55, 0.7))]


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for k, x in enumerate(compose_match()):
        save(x, os.path.join(out, 'match_%d.ogg' % (k + 1)))
    if len(sys.argv) > 2 and sys.argv[2] == 'match':
        sys.exit()
    save(compose_intro(), os.path.join(out, 'intro_theme.ogg'))
    save(compose_menu(), os.path.join(out, 'menu_loop.ogg'))
    print('ok')

"""Génère la texture de tenue d'un héros en repeignant les zones du corps (pose de repos) dans
l'espace UV. Les seuils sont relatifs à la taille du modèle (hauteur H, envergure X).
Usage : python3 -I bake_outfit.py <gltf> <texture_corps.png> <profil> <sortie.png>
Profils : brikk (robot), fizz (blouse de chimiste), gong (boxeuse), bulle (souffleur de bulles), bosco (marin), mira (tireuse d'élite)."""
import json, sys, os
import numpy as np
from PIL import Image, ImageDraw

gltf_path, tex_path, profile, out = sys.argv[1:5]
g = json.load(open(gltf_path))
buf = open(os.path.join(os.path.dirname(gltf_path), g['buffers'][0]['uri']), 'rb').read()

def acc(i):
    a = g['accessors'][i]; bv = g['bufferViews'][a['bufferView']]
    comp = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a['componentType']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(buf, dtype=comp, count=a['count'] * n, offset=off).reshape(a['count'], n)

# Le corps est le maillage le plus lourd
mesh = max(g['meshes'], key=lambda m: g['accessors'][m['primitives'][0]['indices']]['count'])
prim = mesh['primitives'][0]
pos = acc(prim['attributes']['POSITION'])
uv = acc(prim['attributes']['TEXCOORD_0'])
idx = acc(prim['indices']).reshape(-1, 3)
H = float(pos[:, 1].max())
X = float(np.abs(pos[:, 0]).max())

def zones(c):
    """Zone du corps d'un point (pose de repos, bras à l'horizontale)."""
    x, y = abs(c[0]) / X, c[1] / H
    if x > 0.743: return 'hand'
    if y > 0.844 and x < 0.24: return 'head'
    if x > 0.24 and y > 0.68: return 'forearm' if x > 0.563 else 'upperarm'
    if y >= 0.566: return 'collar' if (y > 0.804 and x < 0.24) else 'torso'
    if y >= 0.527: return 'belt'
    if y >= 0.34: return 'thigh'
    if 0.25 <= y < 0.306: return 'knee'
    if y >= 0.068: return 'shin'
    return 'foot'

PROFILES = {
    # Championne du stand de tir (Mira) : chemise blanche, gilet émeraude, foulard rouge, ceinture de cuir,
    # pantalon sombre, gants et bottes de cuir
    'mira': {'hand': (110, 70, 40), 'head': None, 'forearm': (246, 246, 246), 'upperarm': (246, 246, 246),
             'collar': (210, 40, 50), 'torso': (30, 140, 95), 'belt': (74, 46, 28),
             'thigh': (46, 42, 62), 'knee': (46, 42, 62), 'shin': (36, 30, 34), 'foot': (30, 26, 30)},
    # Marin (Bosco) : caban bleu marine, col de tricot crème, ceinture de cuir, pantalon gris-bleu, bottes
    'bosco': {'hand': None, 'head': None, 'forearm': (34, 50, 96), 'upperarm': (34, 50, 96),
              'collar': (236, 226, 200), 'torso': (34, 50, 96), 'belt': (112, 72, 40),
              'thigh': (64, 70, 86), 'knee': (64, 70, 86), 'shin': (44, 36, 32), 'foot': (32, 27, 24)},
    # Robot de démolition : acier, plastron orange, bandes de danger, genouillères jaunes
    'brikk': {'hand': (45, 48, 56), 'head': (120, 128, 140), 'forearm': (120, 128, 140),
              'upperarm': (242, 140, 40), 'collar': (60, 64, 72), 'torso': (242, 140, 40),
              'belt': (255, 205, 0), 'thigh': (95, 102, 114), 'knee': (255, 205, 0),
              'shin': (120, 128, 140), 'foot': (45, 48, 56)},
    # Chimiste : blouse blanche jusqu'aux genoux, gants verts, pantalon violet
    'fizz': {'hand': (70, 220, 110), 'head': None, 'forearm': None,
             'upperarm': (238, 240, 244), 'collar': (200, 205, 215), 'torso': (238, 240, 244),
             'belt': (238, 240, 244), 'thigh': (238, 240, 244), 'knee': (91, 58, 140),
             'shin': (91, 58, 140), 'foot': (40, 34, 50)},
    # Boxeuse de foire : débardeur blanc, ceinture de championne dorée, short rouge, bottines blanches
    'gong': {'hand': (215, 30, 45), 'head': None, 'forearm': None, 'upperarm': None,
             'collar': (245, 245, 248), 'torso': (245, 245, 248), 'belt': (255, 200, 30),
             'thigh': (215, 30, 45), 'knee': None, 'shin': (245, 245, 248), 'foot': (245, 245, 248)},
    # Souffleur de bulles : chemise bleu ciel, gants blancs de magicien, pantalon marine
    'bulle': {'hand': (250, 250, 252), 'head': None, 'forearm': (110, 190, 245),
              'upperarm': (110, 190, 245), 'collar': (250, 250, 252), 'torso': (110, 190, 245),
              'belt': (40, 36, 70), 'thigh': (52, 56, 110), 'knee': (52, 56, 110),
              'shin': (52, 56, 110), 'foot': (30, 28, 40)},
}
palette = PROFILES[profile]

SIZE = 1024
base = Image.open(tex_path).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS)
paint = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(paint)
for tri in idx:
    color = palette[zones(pos[tri].mean(axis=0))]
    if color is None:
        continue
    pts = [(float(uv[i][0] * SIZE), float(uv[i][1] * SIZE)) for i in tri]
    draw.polygon(pts, fill=color + (255,), outline=color + (255,))

lum = np.asarray(base.convert('L'), dtype=np.float32) / 255.0
shade = 0.82 + 0.18 * (lum / max(lum.mean(), 1e-3)).clip(0.6, 1.25)
p = np.asarray(paint, dtype=np.float32)
p[..., :3] = (p[..., :3] * shade[..., None]).clip(0, 255)
result = Image.alpha_composite(base.convert('RGBA'), Image.fromarray(p.astype(np.uint8), 'RGBA')).convert('RGB')
result.save(out, optimize=True)
print(profile, 'H=%.3f X=%.3f' % (H, X), '->', out)

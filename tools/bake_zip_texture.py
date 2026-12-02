"""Génère la texture de tenue de Zip : repeint les zones du corps (pose de repos) dans l'espace UV.
Usage : python3 -I bake_zip_texture.py <dossier_gltf> <sortie.png>"""
import json, sys, os
import numpy as np
from PIL import Image, ImageDraw

src, out = sys.argv[1], sys.argv[2]
g = json.load(open(os.path.join(src, 'Superhero_Female_FullBody.gltf')))
buf = open(os.path.join(src, g['buffers'][0]['uri']), 'rb').read()

def acc(i):
    a = g['accessors'][i]; bv = g['bufferViews'][a['bufferView']]
    comp = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a['componentType']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(buf, dtype=comp, count=a['count'] * n, offset=off).reshape(a['count'], n)

mesh = next(m for m in g['meshes'] if m['name'] == 'Superhero_Female')
prim = mesh['primitives'][0]
pos = acc(prim['attributes']['POSITION'])
uv = acc(prim['attributes']['TEXCOORD_0'])
idx = acc(prim['indices']).reshape(-1, 3)

SIZE = 1024
base = Image.open(os.path.join(src, 'T_Superhero_Female_Dark_BaseColor.png')).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS)

YELLOW = (255, 204, 0)
YELLOW_DARK = (222, 160, 0)
NAVY = (35, 42, 77)
PINK = (255, 61, 110)
GLOVE = (29, 26, 43)
SHOE = (242, 242, 242)

def region(c):
    x, y, z = abs(c[0]), c[1], c[2]
    if x > 0.62:
        return GLOVE                      # mains : gants
    if y > 1.49 and x < 0.2:
        return None                       # tête et cou : peau (texture d'origine)
    if x > 0.2 and y > 1.2:               # bras
        return YELLOW if x < 0.47 else None  # manches courtes, avant-bras nus
    if y >= 1.0:
        if y > 1.42 and x < 0.2:
            return YELLOW_DARK            # col
        return YELLOW                     # veste
    if y >= 0.93:
        return GLOVE                      # ceinture
    if y >= 0.6:
        return NAVY                       # short
    if 0.44 <= y < 0.54:
        return PINK                       # genouillères
    if y >= 0.12:
        return NAVY                       # collant
    return SHOE                           # chaussures

paint = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(paint)
counts = {}
for tri in idx:
    color = region(pos[tri].mean(axis=0))
    counts[color] = counts.get(color, 0) + 1
    if color is None:
        continue
    pts = [(float(uv[i][0] * SIZE), float(uv[i][1] * SIZE)) for i in tri]
    draw.polygon(pts, fill=color + (255,), outline=color + (255,))

# Léger ombrage d'origine conservé sur les vêtements (plis), atténué pour rester « toon ».
lum = np.asarray(base.convert('L'), dtype=np.float32) / 255.0
shade = 0.82 + 0.18 * (lum / max(lum.mean(), 1e-3)).clip(0.6, 1.25)
p = np.asarray(paint, dtype=np.float32)
p[..., :3] = (p[..., :3] * shade[..., None]).clip(0, 255)
paint = Image.fromarray(p.astype(np.uint8), 'RGBA')
result = Image.alpha_composite(base.convert('RGBA'), paint).convert('RGB')
result.save(out, optimize=True)
print('triangles par zone :', {str(k): v for k, v in counts.items()})

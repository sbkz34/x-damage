"""Prépare un modèle masculin pour un héros : texture de tenue, sans cartes normal/roughness,
avec ou sans visage (yeux, sourcils). Optionnel : une coiffure/barbe riggée, recolorée.
Usage : python3 -I prep_male.py <gltf_corps> <texture_tenue.png> <dossier_sortie> <nom> <garder_visage 0|1>
        [<texture_yeux.png>] [<cheveux.gltf> <texture_cheveux.png> ...]"""
import json, os, shutil, sys

src, tex, dst, name, keep_face = sys.argv[1:6]
extra = sys.argv[6:]
os.makedirs(dst, exist_ok=True)
g = json.load(open(src))
body_mesh = max(range(len(g['meshes'])), key=lambda i: g['accessors'][g['meshes'][i]['primitives'][0]['indices']]['count'])
for node in g['nodes']:
    if 'mesh' in node and node['mesh'] != body_mesh and keep_face == '0':
        node.pop('mesh'); node.pop('skin', None)
images = [{'uri': 'T_%s_BaseColor.png' % name}]
eye_tex = extra.pop(0) if extra and extra[0].endswith('.png') else None
if eye_tex:
    images.append({'uri': os.path.basename(eye_tex)})
    shutil.copy(eye_tex, os.path.join(dst, os.path.basename(eye_tex)))
g['images'] = images
g['textures'] = [{'source': i} for i in range(len(images))]
body_mat = g['meshes'][body_mesh]['primitives'][0].get('material')
for i, m in enumerate(g['materials']):
    pbr = m.setdefault('pbrMetallicRoughness', {})
    for k in ('metallicRoughnessTexture',):
        pbr.pop(k, None)
    m.pop('normalTexture', None); m.pop('occlusionTexture', None)
    pbr['metallicFactor'] = 0.0; pbr['roughnessFactor'] = 1.0
    if i == body_mat:
        pbr['baseColorTexture'] = {'index': 0}
    elif 'Eye' in m['name'] and eye_tex:
        pbr['baseColorTexture'] = {'index': 1}
    else:
        pbr.pop('baseColorTexture', None)
bin_name = '%s_body.bin' % name.lower()
shutil.copy(os.path.join(os.path.dirname(src), g['buffers'][0]['uri']), os.path.join(dst, bin_name))
g['buffers'][0]['uri'] = bin_name
json.dump(g, open(os.path.join(dst, '%s_body.gltf' % name.lower()), 'w'))
shutil.copy(tex, os.path.join(dst, 'T_%s_BaseColor.png' % name))
# Coiffures riggées (même squelette), avec la texture fournie
while len(extra) >= 2:
    hair, htex = extra.pop(0), extra.pop(0)
    h = json.load(open(hair))
    base = os.path.splitext(os.path.basename(hair))[0].lower()
    h['images'] = [{'uri': os.path.basename(htex)}]
    h['textures'] = [{'source': 0}]
    for m in h['materials']:
        pbr = m.setdefault('pbrMetallicRoughness', {})
        pbr['baseColorTexture'] = {'index': 0}
        pbr.pop('metallicRoughnessTexture', None); m.pop('normalTexture', None)
    shutil.copy(os.path.join(os.path.dirname(hair), h['buffers'][0]['uri']), os.path.join(dst, base + '.bin'))
    h['buffers'][0]['uri'] = base + '.bin'
    json.dump(h, open(os.path.join(dst, base + '.gltf'), 'w'))
    shutil.copy(htex, os.path.join(dst, os.path.basename(htex)))
print('ok', dst, os.listdir(dst))

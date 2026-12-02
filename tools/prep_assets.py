"""Prépare les assets Quaternius pour X Damage.
Usage : python3 -I prep_assets.py <dossier_gltf_perso> <glb_animations> <texture_zip.png> <dossier_projet>"""
import json, os, shutil, struct, sys

char_dir, anim_glb, zip_tex, project = sys.argv[1:5]

# 1) Modèle de Zip : corps + yeux, texture de tenue, sans sourcils ni cartes normal/roughness.
dst = os.path.join(project, 'assets', 'characters', 'zip')
os.makedirs(dst, exist_ok=True)
g = json.load(open(os.path.join(char_dir, 'Superhero_Female_FullBody.gltf')))
for node in g['nodes']:
    if node.get('name') == 'Eyebrows':
        node.pop('mesh', None)
        node.pop('skin', None)
g['images'] = [{'uri': 'T_Zip_BaseColor.png'}, {'uri': 'T_Eye_Brown.png'}]
sampler = g['textures'][0].get('sampler')
g['textures'] = [dict(source=0, **({'sampler': sampler} if sampler is not None else {})),
                 dict(source=1, **({'sampler': sampler} if sampler is not None else {}))]
for m in g['materials']:
    pbr = m.setdefault('pbrMetallicRoughness', {})
    pbr.pop('metallicRoughnessTexture', None)
    m.pop('normalTexture', None)
    m.pop('occlusionTexture', None)
    pbr['metallicFactor'] = 0.0
    pbr['roughnessFactor'] = 1.0
    if m['name'] == 'MI_Superhero_Female':
        pbr['baseColorTexture'] = {'index': 0}
    elif m['name'] == 'MI_Eyes':
        pbr['baseColorTexture'] = {'index': 1}
    else:
        pbr.pop('baseColorTexture', None)
g['buffers'][0]['uri'] = 'zip_body.bin'
json.dump(g, open(os.path.join(dst, 'zip_body.gltf'), 'w'))
shutil.copy(os.path.join(char_dir, 'Superhero_Female_FullBody.bin'), os.path.join(dst, 'zip_body.bin'))
shutil.copy(os.path.join(char_dir, 'T_Eye_Brown.png'), os.path.join(dst, 'T_Eye_Brown.png'))
shutil.copy(zip_tex, os.path.join(dst, 'T_Zip_BaseColor.png'))

# 2) Animations : on ne garde que celles utilisées (le reste du binaire est ignoré à l'import).
KEEP = {'Idle_Loop', 'Pistol_Idle_Loop', 'Pistol_Aim_Neutral', 'Pistol_Aim_Up', 'Pistol_Aim_Down',
        'Pistol_Reload', 'Pistol_Shoot', 'Jog_Fwd_Loop', 'Sprint_Loop', 'Walk_Loop', 'Jump_Start',
        'Jump_Loop', 'Jump_Land', 'Roll', 'Spell_Simple_Shoot', 'Death01', 'Hit_Chest',
        'Crouch_Idle_Loop', 'Crouch_Fwd_Loop', 'Dance_Loop', 'Punch_Jab'}
data = open(anim_glb, 'rb').read()
magic, version, _ = struct.unpack('<III', data[:12])
jlen, jtype = struct.unpack('<II', data[12:20])
j = json.loads(data[20:20 + jlen])
rest = data[20 + jlen:]
j['animations'] = [a for a in j['animations'] if a['name'] in KEEP]
jb = json.dumps(j, separators=(',', ':')).encode()
jb += b' ' * ((4 - len(jb) % 4) % 4)
out = struct.pack('<II', 0x46546C67, 2) + struct.pack('<I', 12 + 8 + len(jb) + len(rest))
out += struct.pack('<II', len(jb), 0x4E4F534A) + jb + rest
adst = os.path.join(project, 'assets', 'animations')
os.makedirs(adst, exist_ok=True)
open(os.path.join(adst, 'ual_standard.glb'), 'wb').write(out)
print('animations gardées :', sorted(a['name'] for a in j['animations']))

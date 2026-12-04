"""Réduit la bibliothèque d'animations Quaternius (UAL Standard) aux clips utilisés par le jeu.
Usage : python3 -I trim_animations.py <UAL1_Standard.glb> <sortie.glb>"""
import json, struct, sys

src, dst = sys.argv[1:3]
KEEP = {'Idle_Loop', 'Pistol_Idle_Loop', 'Pistol_Aim_Neutral', 'Pistol_Aim_Up', 'Pistol_Aim_Down',
        'Pistol_Reload', 'Pistol_Shoot', 'Jog_Fwd_Loop', 'Sprint_Loop', 'Walk_Loop', 'Jump_Start',
        'Jump_Loop', 'Jump_Land', 'Roll', 'Spell_Simple_Shoot', 'Spell_Simple_Enter', 'Death01',
        'Hit_Chest', 'Hit_Head', 'Crouch_Idle_Loop', 'Crouch_Fwd_Loop', 'Dance_Loop', 'Punch_Jab',
        'Punch_Cross'}
data = open(src, 'rb').read()
jlen, _ = struct.unpack('<II', data[12:20])
j = json.loads(data[20:20 + jlen])
rest = data[20 + jlen:]
j['animations'] = [a for a in j['animations'] if a['name'] in KEEP]
jb = json.dumps(j, separators=(',', ':')).encode()
jb += b' ' * ((4 - len(jb) % 4) % 4)
out = struct.pack('<II', 0x46546C67, 2) + struct.pack('<I', 12 + 8 + len(jb) + len(rest))
out += struct.pack('<II', len(jb), 0x4E4F534A) + jb + rest
open(dst, 'wb').write(out)
print('animations gardées :', sorted(a['name'] for a in j['animations']))

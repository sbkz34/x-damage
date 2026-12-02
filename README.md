# X Damage

Hero shooter arcade en 4v4, vue à la 3e personne, pour Android, à jouer à la manette.
Moteur : Godot 4.7 (rendu Mobile, physique Jolt).

## Phase 0 : socle de réactivité

Cette phase contient une arène grise, un héros de test (capsule), cinq mannequins (dont deux mobiles), un HUD, un overlay de mesure et un menu d'options.

| Action | Manette | Clavier/souris (PC) |
| --- | --- | --- |
| Se déplacer / viser | Stick gauche / stick droit | ZQSD / souris |
| Tirer | RT | Clic gauche |
| Dash (aptitude 1) | LB | Maj |
| Sauter | A | Espace |
| Options (pause) | Start | Échap |
| Afficher/masquer les mesures | Select | F3 |

### Réactivité : choix techniques

- **La caméra est mise à jour à chaque image** (`_process`) avec la valeur brute du stick. Aucun lissage n'est appliqué, seule la zone morte et la courbe réglables le sont.
- **Les entrées ne sont pas cumulées** : `Input.use_accumulated_input = false`, et `agile_event_flushing` est activé.
- **La physique tourne à 120 Hz**, avec l'interpolation activée pour l'affichage.
- **Les actions partent à l'appui.** Un saut ou un dash pressé trop tôt est mémorisé 100 ms.
- **Le premier tir part dans l'événement d'entrée lui-même.** Le flash, le son et l'indicateur de touche s'affichent dans la même image.
- **La limite d'images par défaut est de 120 FPS.** Dans les options, on peut aussi choisir la VSync (activée, désactivée ou mailbox) et l'échelle de rendu.

### Mesurer la latence

1. Dans Options, activer **Flash test de latence**.
2. Filmer la manette et l'écran au ralenti (240 i/s) avec un autre téléphone.
3. Compter les images entre l'appui et l'apparition du carré blanc en haut à gauche. Chaque image du film vaut environ 4,2 ms.

## Build de l'APK

À chaque push sur `main`, GitHub Actions produit un APK et le publie dans la release
[derniere-version](https://github.com/sbkz34/x-damage/releases/tag/derniere-version), à télécharger directement depuis le téléphone.
En local : Godot 4.7.2, les modèles d'export et le SDK Android, puis
`godot --headless --export-debug "Android" build/x-damage.apk`.

## Assets prévus

Héros : Quaternius, *Universal Base Characters* et *Universal Animation Library* (licence CC0).

# Lumière précalculée des cartes

`GODOT=/chemin/vers/godot tools/bake/bake.sh fete port arena` (environ une minute par carte, sur processeur).

**À relancer après toute modification du décor** : sinon les ombres et les reflets colorés restent ceux de l'ancienne version.
Il faut `gcc` et `python3` avec `opencv`.

1. `export_map.gd` exporte les triangles de la carte, leur couleur et leur lumière propre (ampoules, néons).
2. `lightbake.c` lance des rayons et calcule le volume de lumière indirecte (un point tous les 50 cm), la carte d'ombres du soleil et l'occlusion au sol.
3. `sky.c` peint le ciel panoramique.
4. `import_bake.gd` range le tout dans `assets/bake/`.

Les couleurs du soleil et du ciel sont dans `bake.sh`. Celles utilisées en jeu sont dans `scripts/world/world_light.gd` : garder les deux d'accord.
`make_detail.py` fabrique la texture de détail commune (grain, coups de pinceau).

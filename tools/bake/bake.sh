#!/bin/bash
# Recalcule la lumière d'une ou plusieurs cartes : tools/bake/bake.sh fete port arena
# À relancer après toute modification du décor. Demande gcc, python3 (opencv) et Godot (variable GODOT).
set -e
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/../.."; W=${TMPDIR:-/tmp}/xd_bake; mkdir -p $W
gcc -O3 -march=native -ffast-math -fopenmp tools/bake/lightbake.c -lm -o $W/lightbake
gcc -O3 -march=native -ffast-math -fopenmp tools/bake/sky.c -lm -o $W/sky
for m in "${@:-fete}"; do
	mkdir -p $W/$m
	case $m in
		fete) SUN="0.80 0.50 0.33"; L="-sunc 2.35 1.42 0.80 -zen 0.10 0.12 0.42 -hor 0.95 0.44 0.32 -grd 0.12 0.08 0.10 -emit 5";;
		port) SUN="-0.62 0.66 0.42"; L="-sunc 1.75 1.62 1.36 -zen 0.16 0.36 0.85 -hor 0.62 0.80 0.98 -grd 0.10 0.25 0.35 -emit 9";;
		arena) SUN="0.45 0.72 0.53"; L="-sunc 1.5 1.45 1.6 -zen 0.12 0.15 0.5 -hor 0.42 0.46 0.95 -grd 0.05 0.05 0.12 -emit 5";;
	esac
	$GODOT --headless --path . --script tools/bake/export_map.gd -- $m $W/$m.tri | grep dbg
	$W/lightbake $W/$m.tri $W/$m -sun $SUN $L
	read AZ EL < <(python3 -c "import sys,math;x,y,z=map(float,sys.argv[1:]);print(math.atan2(x,-z)+math.pi, math.atan2(y,math.hypot(x,z)))" $SUN)
	$W/sky $m $W/$m.ppm $AZ $EL
	python3 -c "import cv2;cv2.imwrite('assets/bake/${m}_sky.webp', cv2.imread('$W/$m.ppm'), [cv2.IMWRITE_WEBP_QUALITY, 92])"
	$GODOT --headless --path . --script tools/bake/import_bake.gd -- $m $W/$m | grep dbg
done

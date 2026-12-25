# ship.sh <kit folder> <pieces...>: name textures, import small, only what changed
kit=$1; shift; cd /home/user/art/hunter; mkdir -p assets/models/$kit
for k in "$@"; do python3 tools/name_glb_textures.py /home/user/work/out/pw_$k.glb assets/models/$kit/$k.glb; rm -f .godot/imported/${k}_*-* ; done
timeout 110 godot --headless --path . --import 2>&1 | grep -iE "error" | head -5

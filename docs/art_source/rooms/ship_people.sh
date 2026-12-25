cd /home/user/art/hunter; for k in "$@"; do python3 -W ignore tools/name_glb_textures.py /home/user/work/drop/out/cast_$k.glb assets/models/people/$k.glb; done
timeout 110 godot --headless --path . --import 2>&1 | grep -iE "error" | head -5
tools/set_texture_imports.sh assets/models/people 0 512
timeout 110 godot --headless --path . --import 2>&1 | grep -iE "error" | head -5

# ship2.sh kit...: put every baked piece of these kits in the repo, small, import only what changed
cd /home/user/art/hunter
for k in "$@"; do mkdir -p assets/models/$k; for f in /home/user/work/out/${k}_*.glb; do b=$(basename $f .glb); o=assets/models/$k/${b#${k}_}.glb; python3 -W ignore tools/name_glb_textures.py $f /tmp/s_$$.glb; cmp -s /tmp/s_$$.glb $o || cp /tmp/s_$$.glb $o; done; done
timeout 110 godot --headless --path . --import 2>&1 | grep -iE "error" | head -5
for k in "$@"; do tools/set_texture_imports.sh assets/models/$k 512 256 $( [ $k = casino ] && echo roul; [ $k = price ] && echo fine); done
timeout 110 godot --headless --path . --import 2>&1 | grep -iE "error" | head -5

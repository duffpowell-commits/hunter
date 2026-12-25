cd /home/user/art/fr1; python3 -W ignore tools/name_glb_textures.py /home/user/work/drop/out/$1.glb assets/models/people/price.glb
timeout 200 godot --headless --path . --import 2>&1 | grep -E "^ERROR" | head -3
tools/set_texture_imports.sh assets/models/people 0 512 >/dev/null 2>&1; timeout 200 godot --headless --path . --import >/dev/null 2>&1
sed 's#im.resize(256, 256, Image.INTERPOLATE_LANCZOS)#pass#; s#res://assets/art/faces/%s.jpg" % id, 0.88#/home/user/art/out/f_%s.jpg" % id, 0.95#; s#Vector2i(512, 512)#Vector2i(768, 768)#' tools/render_portraits.gd > /home/user/art/rp.gd
timeout 110 xvfb-run -a -s "-screen 0 800x600x24" godot --path . --rendering-driver opengl3 --script /home/user/art/rp.gd -- price,cain 2>&1 | grep -E "FACE|SCRIPT|NO MODEL"

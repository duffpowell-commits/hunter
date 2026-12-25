cd /home/user/art/fr1; python3 -W ignore tools/name_glb_textures.py /home/user/work/drop/out/$1.glb assets/models/people/price.glb
rm -f .godot/imported/price*; timeout 200 godot --headless --path . --import >/dev/null 2>&1
sed -i "s/^process\/size_limit=.*/process\/size_limit=0/; s/^compress\/mode=.*/compress\/mode=0/" assets/models/people/price_{color.jpg,n.png,mask.jpg}.import; rm -f .godot/imported/price_* .godot/editor/filesystem_cache10; timeout 200 godot --headless --path . --import >/dev/null 2>&1
timeout 110 xvfb-run -a -s "-screen 0 800x600x24" godot --path . --rendering-driver opengl3 --script /home/user/art/rp.gd -- price 2>&1 | grep -E "FACE|SCRIPT|NO MODEL"

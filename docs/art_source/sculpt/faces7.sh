# faces7.sh c|p out-prefix : c = close models at full size, p = the ones the game would ship
cd /home/user/art/fr1; W="vesper gus rook ines hollis furfur price"
for k in $W; do s=$([ $1 = c ] && echo _c); python3 -W ignore tools/name_glb_textures.py /home/user/work/drop/out/n_$k$s.glb assets/models/people/$k.glb; rm -f .godot/imported/$k.glb* .godot/imported/${k}_*; done
timeout 250 godot --headless --path . --import >/dev/null 2>&1
if [ $1 = c ]; then for k in $W; do sed -i "s/^process\/size_limit=.*/process\/size_limit=0/; s/^compress\/mode=.*/compress\/mode=0/" assets/models/people/${k}_{color.jpg,n.png,mask.jpg}.import; rm -f .godot/imported/${k}_*; done; rm -f .godot/editor/filesystem_cache10
else tools/set_texture_imports.sh assets/models/people 0 512 >/dev/null 2>&1; fi
timeout 250 godot --headless --path . --import >/dev/null 2>&1
timeout 250 xvfb-run -a -s "-screen 0 800x600x24" godot --path . --rendering-driver opengl3 --script /home/user/art/rp.gd -- vesper,gus,rook,ines,hollis,furfur,price,cain 2>&1 | grep -E "SCRIPT|NO MODEL"
for k in $W cain; do cp /home/user/art/out/f_$k.jpg /home/user/art/out/$2_$k.jpg; done
python3 -c "
from PIL import Image
n='vesper gus rook ines hollis furfur price cain'.split();o=Image.new('RGB',(2000,1000))
for k,f in enumerate(n): o.paste(Image.open('/home/user/art/out/$2_%s.jpg'%f).resize((500,500),Image.LANCZOS),((k%4)*500,k//4*500))
o.save('/home/user/art/out/$2.jpg',quality=90)"

#!/bin/sh
# Painted model textures (tools/name_glb_textures.py names them), set small to download.
# WebP for everything at 512 and under: about a sixth of the download of Basis Universal, and a whole
# realm still fits in ~25 MB of graphics memory (measured Dec 23, 2026: the lair 7.8 MB -> 2.6 MB, no
# visible change). Models named at the end keep their colour map at full size in Basis Universal, which
# stays compressed on the phone: floors that fill the screen, Cain. The VRAM-compressed mode is out:
# it ships two copies of each in the browser build.
# Usage: tools/set_texture_imports.sh <folder> <color size> <normal and mask size> [full-size model ...]
# then re-import.
dir=$1; cs=$2; ns=$3; shift 3
for f in "$dir"/*_color.jpg.import "$dir"/*_n.png.import "$dir"/*_mask.jpg.import; do
  b=$(basename "$f"); nm=2; lim=$ns; mode=1
  case $b in *_n.png.import) nm=1 ;; *_color.jpg.import) lim=$cs; for k in "$@"; do [ "$b" = "${k}_color.jpg.import" ] && lim=0 && mode=4; done ;; esac
  sed "s/^compress\/normal_map=.*/compress\/normal_map=$nm/; s/^compress\/mode=.*/compress\/mode=$mode/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.8/; s/^compress\/rdo_quality_loss=.*/compress\/rdo_quality_loss=2.0/; s/^mipmaps\/generate=.*/mipmaps\/generate=true/; s/^process\/size_limit=.*/process\/size_limit=$lim/; s/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/" "$f" > /tmp/imp.$$
  cmp -s /tmp/imp.$$ "$f" || { cp /tmp/imp.$$ "$f"; rm -f .godot/imported/"$(basename "$f" .import)"-*; }
done
rm -f /tmp/imp.$$ .godot/editor/filesystem_cache10

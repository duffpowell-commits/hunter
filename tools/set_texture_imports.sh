#!/bin/sh
# Painted model textures (tools/name_glb_textures.py names them): small to download, compressed on every
# phone. Basis Universal = one file for Android, iPhone browsers and computers; the VRAM-compressed mode
# ships two copies of each in the browser build (81 MB instead of about 30, measured Dec 23, 2026).
# Usage: tools/set_texture_imports.sh <folder> <color size> <normal and mask size> [full-size model ...]
# then re-import. The named models keep their colour map at full size (floors, pews: big on screen).
dir=$1; cs=$2; ns=$3; shift 3
for f in "$dir"/*_color.jpg.import "$dir"/*_n.png.import "$dir"/*_mask.jpg.import; do
  b=$(basename "$f"); nm=2; lim=$ns
  case $b in *_n.png.import) nm=1 ;; *_color.jpg.import) lim=$cs; for k in "$@"; do [ "$b" = "${k}_color.jpg.import" ] && lim=0; done ;; esac
  sed -i "s/^compress\/normal_map=.*/compress\/normal_map=$nm/; s/^compress\/mode=.*/compress\/mode=4/; s/^compress\/rdo_quality_loss=.*/compress\/rdo_quality_loss=2.0/; s/^mipmaps\/generate=.*/mipmaps\/generate=true/; s/^process\/size_limit=.*/process\/size_limit=$lim/; s/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/" "$f"
  rm -f .godot/imported/"$(basename "$f" .import)"-*
done
rm -f .godot/editor/filesystem_cache10

W=/home/user/work/ckpt; X=$W/x_surf; O=$W/surf; rm -rf $X $O; mkdir -p $X/godot/app_userdata/Hunter $O; cp $W/files/rook/*.json $X/godot/app_userdata/Hunter/
cd /home/user/art/fr1; cp $W/fist_surf.gd scripts/fist.gd; sed -i 's#^Fullrun=.*#&\nFist="*res://scripts/fist.gd"#' project.godot
EVI_OUT=$O XDG_DATA_HOME=$X GALLIUM_OVERRIDE_CPU_CAPS=avx timeout 500 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 > $O/log 2>&1
rm -f scripts/fist.gd*; git checkout -q -- .

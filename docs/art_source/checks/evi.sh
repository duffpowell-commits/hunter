# mode save left
W=/home/user/work/ckpt; X=$W/x_$1_$3; O=$W/evi_$1_$3; rm -rf $X $O; mkdir -p $X/godot/app_userdata/Hunter $O; cp $W/files/$2/*.json $X/godot/app_userdata/Hunter/
cd /home/user/art/fr1; EVI=$1 EVI_LEFT=$3 EVI_OUT=$O XDG_DATA_HOME=$X timeout 560 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 844x390 --fixed-fps 30 > $O/log 2>&1

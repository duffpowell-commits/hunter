place () 
{ 
    ( cd $1;
    XDG_DATA_HOME=/tmp/xp_$(basename $1)_$3;
    export XDG_DATA_HOME;
    timeout 60 xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1560x720 --fixed-fps 60 --script tools/render_place.gd -- $2 $3 "$4" $5 $6 $7 $8 2>&1 | grep -E "^PLACE|SCRIPT ERR|Parse|at: .*res://.*gd" )
}

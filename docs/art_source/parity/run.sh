# run.sh TREE TAG ARGS...
d=$1; t=$2; shift 2; cd /home/user/art/$d || exit 1
cp /home/user/work/par/trace.gd scripts/trace.gd; sed -i 's#^Fullrun=.*#&\nTrace="*res://scripts/trace.gd"#' project.godot
TRACE_OUT=/tmp/tr_$t.txt timeout 580 tools/fullrun.sh "$@" > /tmp/trl_$t.log 2>&1
git checkout -q project.godot; rm -f scripts/trace.gd*

# bake.sh <kit> <pieces...>: four at a time
cd /home/user/work/src; kit=$1; shift; printf '%s\n' "$@" | OPENBLAS_NUM_THREADS=1 xargs -P 4 -n 3 timeout 170 python3 realms.py $kit 2>&1 | grep -E "glb [0-9]|ERR|Error|EMPTY|line [0-9]+, in [a-z]"

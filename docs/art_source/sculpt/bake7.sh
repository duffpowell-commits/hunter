cd /home/user/work/cast
printf '%s\n' "$@" | OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 xargs -P 4 -L 1 sh -c 'timeout 580 python3 folk.py $0 $1 > /tmp/bk_$0_$1.log 2>&1; echo $0 $1 $(tail -1 /tmp/bk_$0_$1.log)'

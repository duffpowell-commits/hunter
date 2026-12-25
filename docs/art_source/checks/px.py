import re,glob,sys
from PIL import Image
import numpy as np
W='/home/user/work/ckpt/'
for h in (0,1):
    ok=bad=0;low=[]
    for l in open(W+f'evi_ram_{h}/log'):
        m=re.search(r'^W ([\d.]+) .* n=(\d+) rect=(-?\d+),(-?\d+),(\d+),(\d+)',l)
        if not m: continue
        p=W+f'evi_ram_{h}/ram_{int(m[2]):05d}.png'
        try: im=np.asarray(Image.open(p).convert('RGB')).astype(int)
        except FileNotFoundError: continue
        k=im.shape[1]/1168; x,y,w,hh=[int(int(v)*k) for v in m.groups()[2:]]
        a=im[y:y+hh,x:x+w]; red=((abs(a[...,0]-0xe5)<45)&(a[...,1]<110)&(a[...,2]<110)&(a[...,0]>a[...,1]*2)).mean()
        dark=(a.max(2)<25).mean()
        if red>.05: ok+=1
        else: bad+=1; low.append((m[1],round(red,3)))
    print(h,'drawn',ok,'missing',bad,low[:8])

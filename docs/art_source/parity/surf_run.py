import sys; sys.path.insert(0,'/home/user/work/ckpt')
from surf_an import *
rng=np.random.default_rng(1)
for h,(hit) in enumerate([56,79,107,134,157,185],1):
    for k in range(hit-4,hit+2):
        o=load(k); V,T,N,_=o['hero']; W,U,_,_=o['dummy']; r=[]
        for side in 'lr':
            for part in ('fist','forearm'):
                m=np.array([ (n.endswith('_'+side) and (n.startswith('lowerarm') if part=='forearm' else n.split('_')[0] in('hand','index','middle','ring','pinky','thumb'))) for n in N])
                P=V[m]; 
                if len(P)>90: P=P[rng.choice(len(P),90,False)]
                d=dist(P,W,U); ins=np.abs(wind(P,W,U))>.5
                r.append(f"{part}_{side} {d.min()*100:5.1f}cm in {ins.mean()*100:3.0f}%")
        print('hit',h,'frame',k,'HP' if k==hit else '  ',' | '.join(r))

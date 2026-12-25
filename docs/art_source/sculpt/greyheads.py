"""plain grey heads, no hair, no beard, no clothes: can you tell the three apart by bone alone?"""
from vesperhead import *
import pricehead as PH,sys
PH.BEARD=0.
P,C,S,Cs=pickle.load(open('full.pkl','rb'));q,g,_=weld(*P[0][:2]);gy=lambda v:np.full((len(v),3),.62);rows=[]
def orient(v,f):
    N=normals(v,f);return (v,f,N) if (N*(v-[0,-14,27])).sum()>0 else (v,f[:,::-1],-N)
s=PH.skin_();pw=PH.WP;w=vskin();vw=VW if False else __import__('vesperhead').vbones()
def rest(kx,W,ea):nv=P[1][0].copy();nv[:,0]*=kx;nv=W(nv);return [(nv,P[1][1],normals(nv,P[1][1]))]+[ear_(P,i,*ea,W) for i in(2,3)]
I=lambda p:p
for v,f,ex in((q,g,rest(1,I,([1,1,1],0,0))),(s[0],s[1],rest(1.06,pw,([1.05,1.06,1.22],1.,.9))),(w[0],w[1],rest(.92,vw,([1.,1.16,1.06],.9,1.8)))):
    M=[orient(v,f)]+ex;rows.append(np.vstack([render([(*m,0) for m in M],[gy(m[0]) for m in M],y,(620,520),6.4,350,.62) for y in(0,-45,-90)]))
Image.fromarray((np.hstack(rows)*255).clip(0,255).astype(np.uint8)).save('../out/grey.png')

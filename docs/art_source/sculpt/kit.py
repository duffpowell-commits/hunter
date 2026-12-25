"""small tools for the demon forms: horns, claws, teeth, cracks, eyes, feathers, one-bone weights"""
from forge import *
from hair3 import tube,rs_path,lap
import skel2 as SK2
def one(bone):
    def W(X,J):w=np.zeros((len(X),65));w[:,SK.IX[bone]]=1;return w
    return W
def near(bones,p=4.,off={}):
    """weights by distance to a set of bones (each bone = segment to its child joint)"""
    def W(X,J):
        w=np.zeros((len(X),65))
        for b in bones:
            i=SK.IX[b];c=[k for k in range(65) if SK.PAR[k]==i];n={'pelvis':'spine_01','spine_03':'neck_01','hand_l':'middle_01_l','hand_r':'middle_01_r'}.get(b);e=J[n] if n else J[SK.names[c[0]]] if c else J[b]+[0,.12,0] if b=='Head' else J[b]
            if b=='Head':e=J[b]+[0,.15,0]
            w[:,i]=1/np.clip(seg(X,J[b],e)-off.get(b,0),.006,None)**p
        return w/w.sum(1,keepdims=True)
    return W
def join(P):
    """[(v,f,c)] -> one mesh"""
    o=0;V=[];F=[];C=[]
    for v,f,c in P:V.append(v);F.append(f+o);C.append(c);o+=len(v)
    return np.vstack(V),np.vstack(F),np.vstack(C)
def frame(c,up=None):
    T=nz(np.gradient(c,axis=0))
    if up is not None and np.ndim(up)==2:
        up=np.array(up,float);U=np.stack([np.interp(np.linspace(0,1,len(c)),np.linspace(0,1,len(up)),up[:,i]) for i in range(3)],1);return T,nz(U-T*(U*T).sum(1,keepdims=True))
    u=np.array([0,-1.,0]) if up is None else np.array(up,float);U=[];p=u-T[0]*(u@T[0])
    for t in T:p=p-t*(p@t);p=p/np.linalg.norm(p).clip(1e-9);U.append(p)
    return T,np.array(U)
def limb(path,rad,nl,na,flat=1.,up=None,hgt=1.,rg=None,tw=0.,ph=0.):
    c=rs_path(np.array(path,float),nl);t=np.linspace(0,1,nl);r=PI(np.linspace(0,1,len(rad)),rad)(t);T,U=frame(c,up);v,f,x=tube(c,T,U,r,r*hgt,na,0.,ph,tw,flat);return v,f,x,c,r
def fbm(X,s,seed=0,o=3):
    """cheap smooth noise -1..1"""
    r=np.random.default_rng(int(seed)+50);out=np.zeros(len(X))
    for k in range(o):
        for _ in range(5):d=nz(r.normal(size=3));out+=np.sin((X@d)*(2**k)*2.2/s+r.uniform(0,6.28))*.5**k/2.6
    return np.clip(out,-1.3,1.3)
def cells(X,s,seed=0,sq=(1,1,1)):
    """Worley edges: distance to the border between cells, units"""
    r=np.random.default_rng(int(seed)+50);Y=X*np.array(sq);lo,hi=Y.min(0)-s*2,Y.max(0)+s*2;n=int(np.prod((hi-lo)/s))+8;P=r.uniform(lo,hi,(min(n,60000),3));d,i=cKDTree(P).query(Y,k=3,workers=-1);a,b=P[i[:,0]],P[i[:,1]];return np.abs(((Y-(a+b)/2)*nz(b-a)).sum(1)),d,i
def horn(path,rad,rings,nl=(150,18),na=(26,8),col=(np.array([.10,.065,.065]),np.array([.33,.225,.21]),np.array([.62,.42,.31])),seed=0):
    """ridged horn: rings that overlap like growth steps"""
    def shape(t):q=t*rings;fr=q-np.floor(q);return fr
    c=rs_path(np.array(path,float),nl[0]);t=np.linspace(0,1,nl[0]);r=PI(np.linspace(0,1,len(rad)),rad)(t);fr=shape(t);T,U=frame(c);v,f,(q,a)=tube(c,T,U,r*(1.10-.17*fr),r*(1.10-.17*fr),na[0],.04,0,.8,1.)
    N=normals(v,f);fq=shape(q);st=fbm(np.c_[a*3,q*rings*.6,a*0],1.,seed)+.6*np.sin(a*9+seed)*.5;l=(.95-.55*fq+.28*st)*(1-.25*(q<.12));l=np.clip(l,0,1.);C=col[0]*(1-l[:,None])+col[1]*l[:,None];e=np.exp(-(fq/.10)**2)+.7*np.exp(-((1-fq)/.05)**2)*0;C=C*(1-e[:,None]*.75)+col[2]*e[:,None]*.75;d=np.exp(-((fq-.93)/.06)**2)[:,None];C=C*(1-.6*d)
    c2=rs_path(np.array(path,float),nl[1]);t2=np.linspace(0,1,nl[1]);r2=PI(np.linspace(0,1,len(rad)),rad)(t2)*1.0;T2,U2=frame(c2);lv,lf,_=tube(c2,T2,U2,r2,r2,na[1],0,0,0,1.);return v,f,N,C,(lv,lf)
def cone(base,tip,r,na=5,n=5,bend=(0,0,0),flat=1.):
    b,t=np.array(base,float),np.array(tip,float);m=(b+t)/2+np.array(bend,float);return limb([b,m,t],[r,r*.72,.03*r],n,na,flat)

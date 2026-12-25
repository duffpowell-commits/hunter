"""second go at the other men's heads (Duff, Dec 24: "the portraits still need work"). What made them flat: heads.cain() healed and blurred most of
Duff's painted face away, and the iris was painted two units under the real eye. Here the painter's face stays; only Cain's brows, hair and moles go."""
from pricehead import *
import heads
from heads import warp,lines,drop,out
EYEC=(10.9,-10.6)
def keep(iris,tone=(1,1,1),grey=0.):
    P,C,S,Cs=pickle.load(open('full.pkl','rb'));v,f=P[0][:2];q,g,inv=weld(v,f);c=np.zeros((len(q),3));n=np.zeros(len(q));np.add.at(c,inv,C[0]);np.add.at(n,inv,1);c/=n[:,None];A=adj(g,len(q));N=normals(q,g)
    if (N*(q-[0,-14,27])).sum()<0:g=g[:,::-1];N=-N
    x,y,z=q.T;ax=np.abs(x);L=c.mean(1);eye=((((ax-10.9)/7.2)**2+((y+10.6)/3.4)**2)<1)&(z<20)
    side=((ax>14.5)&(z>9)&(y<4)&(z<60))|(z>30);brow_=(y<-12.6)&(y>-21)&(ax>1.6)&(ax<23)&(z<26)&(L<.47)
    m=(side&((L<.50)|(z>22)))|brow_|(y<-23.)|((np.abs(ax-15.6)<3.2)&(np.abs(y+.6)<2.2)&(z<18));m|=(y>8)&(z>30)
    for _ in range(5):m|=(A@m.astype(float))>.30
    m&=~eye;c=heal(c,m,A,q,300)
    ir=np.hypot(ax-EYEC[0],y-EYEC[1]);k=(np.clip((2.35-ir)/.5,0,1)*np.clip((ir-.7)/.35,0,1)*np.clip((y+12.5)/.7,0,1)*(z<12))[:,None];lum=np.clip(.45+L/.30+.35*g2(y+9.6,1.),.5,1.7)[:,None];c=c*(1-.72*k)+np.array(iris)*lum*.72*k
    tone=np.array(tone);c=(c*(1-grey)+c.mean(1,keepdims=True)*grey)*tone
    return q,g,A,N,c,eye
def planes(q,c,P_):
    """painted light and shade: (x,y,z) middle, (rx,ry,rz) reach, amount: <0 darker and redder, >0 lighter"""
    for (a,b,d),(rx,ry,rz),k in P_:
        w=np.exp(-(((np.abs(q[:,0])-a)/rx)**2+((q[:,1]-b)/ry)**2+((q[:,2]-d)/rz)**2))*abs(k)
        t=np.array([.42,.27,.225]) if k<0 else np.array([1.,.84,.72]);c=c*(1-w[:,None])+t*w[:,None]
    return c
def brows(q,c,pts,dark,light,w=1.6,seed=3,lift=.5):return heads.brow(q,c,pts,dark,light,w,.95,seed,lift)
def tufts(sk,seeds,flow,L,W,up,pal,rg,lo=(6,4),hi=(32,44),prof=(.55,.95,1.,.75,.05),curl=.6,flat=.6,und=.7,dk=0.,bend=None):
    """separate locks laid along the skin. seeds (n,3); flow(p,n)->direction; L,W,up arrays or numbers"""
    v,f,N=sk[:3];kd=cKDTree(v);o=[];n0=len(seeds);L=np.broadcast_to(L,n0);W=np.broadcast_to(W,n0);up=np.broadcast_to(up,n0);dk=np.broadcast_to(dk,n0);ns=10
    p=np.array(seeds,float);n=N[kd.query(p,k=6)[1]].mean(1);n=nz(n);X=[p];Nn=[n];d=flow(p,n)
    for _ in range(ns):
        p=p+d*(L/ns)[:,None];dd,j=kd.query(p,k=6);n=nz(N[j].mean(1));h=((p-v[j[:,0]])*n).sum(1);p=p-n*np.where(h<0,h,h*.6)[:,None];X.append(p);Nn.append(n);d=nz(.45*d+.55*flow(p,n))
    X=np.stack(X,1);Nn=np.stack(Nn,1);t=np.linspace(0,1,ns+1)
    for a in range(n0):
        nn=nz(gaussian_filter1d(Nn[a],1.4,axis=0));c=X[a]+nn*(up[a]*(.25+.75*np.sin(np.pi*np.clip(t*.86+.10,0,1)))-1.6*(1-t)**4)[:,None]
        T=nz(np.gradient(c,axis=0));sd_=nz(np.cross(T,nn));sg=rg.choice([-1,1]);c=c+sd_*(sg*curl*rg.uniform(.5,1.4)*np.sin(t*rg.uniform(3.,5.)+rg.uniform(0,6))*t**.6)[:,None]
        if bend is not None:c=c+bend(t,a)
        pr=lambda t:np.interp(t,[0,.15,.45,.78,1],prof);ph=rg.uniform(0,6.28);w=W[a]
        def mk(nl,na,rid):cc=rs_path(c,nl);tt=np.linspace(0,1,nl);T=nz(np.gradient(cc,axis=0));U=np.stack([np.interp(tt,t,nn[:,k]) for k in range(3)],1);U=nz(U-T*(U*T).sum(1,keepdims=True));return tube(cc,T,U,w*pr(tt),w*flat*pr(tt)**.8,na,rid,ph,sg*.9)
        hv,hf,(ht,ha)=mk(hi[0],hi[1],.07);lv,lf,_=mk(lo[0],lo[1],0.)
        st=sum(am*np.cos(fr*ha+ph*(k+1)+sg*1.1*ht*(1+.2*k)+rg.uniform(0,6)) for k,(fr,am) in enumerate(((4,.40),(9,.36),(15,.32))));top=np.sin(ha);bd=g2(ht-rg.uniform(.28,.42),.15)+.5*g2(ht-.80,.09)
        l=1.12-dk[a]+.80*np.sign(st)*np.abs(st)**.75*(.5+.5*top)+1.05*bd*np.clip(top,0,1)-und*np.clip(-top,0,1)-.7*np.clip(.18-ht,0,1)/.18+rg.uniform(-.18,.18);l=l.clip(0,2.999);i=l.astype(int);u=(l-i)[:,None];col=pal[i]*(1-u)+pal[i+1]*u
        o.append(E('hair',hv,hf,normals(hv,hf),col,0,(lv,lf)))
    return o
def spread(pt,r,rg,sq=(1,1,1)):
    k=[]
    for p in pt[rg.permutation(len(pt))]:
        if all(np.linalg.norm((p-q)*np.array(sq))>r for q in k):k.append(p)
    return np.array(k)
def onskin(v,f,mask,n,rg):
    fm=f[mask[f].all(1)];ar=np.linalg.norm(np.cross(v[fm[:,1]]-v[fm[:,0]],v[fm[:,2]]-v[fm[:,0]]),axis=1);return v[fm[rg.choice(len(fm),n,p=ar/ar.sum())]].mean(1)

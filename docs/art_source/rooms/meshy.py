"""Raw Meshy shapes (existing credits, Duff's yes Dec 23) cut down and repainted by the same bake as everything else: their colour is only a guide. python3 meshy.py <piece>  -> out/<kit>_<piece>.glb"""
from realms import *
import trimesh,fast_simplification as fs
from scipy.spatial import cKDTree
RAW='/mnt/project-files/hunter/art-pass/meshy/'
def raw(name,n,place,paint_,res=.02,seed=1):
    """place(p): Godot metres (x, y up, z) -> sculpt metres (x, y, z up). paint_(c, base) -> colour"""
    m=trimesh.load(RAW+name+'.glb',force='mesh',process=False); V=np.asarray(m.vertices,float); F=np.asarray(m.faces); im=np.asarray(m.visual.material.baseColorTexture.convert('RGB')).astype(float)/255; uv=np.asarray(m.visual.uv); W=place(V); tm=trimesh.Trimesh(W,F,process=False)
    if (np.cross(W[F[:,1]]-W[F[:,0]],W[F[:,2]]-W[F[:,0]])*np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])[:,[0,2,1]]*A([1,-1,1])).sum()<0: F=F[:,::-1]; tm=trimesh.Trimesh(W,F,process=False)
    rg=np.random.default_rng(0); ar=ln(np.cross(W[F[:,1]]-W[F[:,0]],W[F[:,2]]-W[F[:,0]])); k=rg.choice(len(F),260000,p=ar/ar.sum()); b=rg.dirichlet((1,1,1),len(k)); S=(W[F[k]]*b[...,None]).sum(1); vn=np.asarray(tm.vertex_normals); fn=nz(np.cross(W[F[k,1]]-W[F[k,0]],W[F[k,2]]-W[F[k,0]])); SN=nz((vn[F[k]]*b[...,None]).sum(1)); SN=np.where(((SN*fn).sum(1)>.5)[:,None],SN,fn)
    q=(uv[F[k]]*b[...,None]).sum(1); h,w=im.shape[:2]; C=im[np.clip(((1-q[:,1]%1)*h).astype(int),0,h-1),np.clip((q[:,0]%1*w).astype(int),0,w-1)]; C=C**2.2 if False else C; kd=cKDTree(S)
    f=lambda p: (lambda d,i: ((p-S[i])*SN[i]).sum(1))(*kd.query(p,workers=1))
    def col(c): d,i=kd.query(c.P,k=6,workers=1); al=np.clip((SN[i]*c.N[:,None]).sum(-1)+.1,0,1)/(d+.002); al/=al.sum(1,keepdims=True).clip(1e-9); base=(C[i]*al[...,None]).sum(1); return paint_(c,base)
    wv,wi=np.unique(np.round(W,5),axis=0,return_inverse=True); wf=wi.ravel()[F]; wf=wf[(wf[:,0]!=wf[:,1])&(wf[:,1]!=wf[:,2])&(wf[:,0]!=wf[:,2])]; lv,lf=fs.simplify(wv.astype('f4'),wf.astype('i4'),target_count=n,agg=4.)
    p=Part(name,f,W.min(0)-.02,W.max(0)+.02,res,col,n,cve=.012); p.low=(np.asarray(lv,float),np.asarray(lf)); return p
up=lambda sx,sy,sz,yaw=0.,z0=None: (lambda V: (lambda q: q-A([0,0,q[:,2].min() if z0 is None else z0]))(np.stack([V[:,0]*sx,-V[:,2]*sz,V[:,1]*sy],1)@rz(yaw).T))
def duo(lo,hi,hue=.55,gr=None):
    """keep their lights and darks, use our colours"""
    def f(c,b): l=b.mean(1); l=np.clip((l-.06)/.5,0,1); n=fbm(c.P,9,3,2); k=mix(H(lo),H(hi),np.clip(l*.8+.35*(n-.4)+c.cv*.25,0,1)); s=(b.max(1)-b.min(1)); return dict(c=AOC(c,mix(k,b*(.7+.5*n)[:,None],np.clip(s*2.2,0,1)*hue),.45),r=.6)
    return f
def grub():
    def bend(V):    # tail on the floor, front half reared up. head toward the game's +z = sculpt -y
        s=2.0; t=-V[:,0]*s; h=(V[:,1]+.14)*s*1.05; w=V[:,2]*s*1.05            # t: along the body, + = head
        tt=np.linspace(-1.1,1.1,400); an=np.interp(tt,[-1.1,-.35,.25,.75,1.1],[0,0,.95,1.05,.35]); dx=np.cumsum(np.cos(an))*(tt[1]-tt[0]); dz=np.cumsum(np.sin(an))*(tt[1]-tt[0]); i=np.interp(t,tt,np.arange(400)); a=np.interp(i,np.arange(400),an); cx=np.interp(i,np.arange(400),dx)-dx[215]; cz=np.interp(i,np.arange(400),dz)
        return np.stack([w,-(cx-np.sin(a)*h),cz+np.cos(a)*h],1)
    def pnt(c,b): l=np.clip((b.mean(1)-.10)/.45,0,1); n=fbm(c.P,7,3,2); k=mix(H('5a4c24'),H('d9cf9a'),np.clip(l*.85+.4*(n-.45)+c.cv*.3,0,1)); bel=sst(.2,-.6,c.N[:,2]); k=mix(k,H('b98a6a'),bel*.35*l); eye=(b.mean(1)<.10)&(c.P[:,2]>.8); return dict(c=np.where(eye[:,None],H('120c0a'),AOC(c,k,.4)),r=np.where(eye,.05,.35))
    return [raw('grub',2600,bend,pnt)]
def slot_(): return [raw('slot_machine',1700,up(.80/.70,1.55,.96/.48),lambda c,b: (lambda o,red: dict(o,c=np.where(red[:,None],AOC(c,mix(H('3f0a14'),H('8a1a2c'),np.clip(b[:,0]*1.0+.5*(fbm(c.P,6,3,3)-.4)+c.cv*.2,0,1)),.4),o['c']),r=.4))(duo('1a1214','c9b48a',.5)(c,b),(b[:,0]>b[:,1]*2.2)&(b[:,0]>.18)))]
def roulette(): return [raw('roulette_table',2200,up(1.24/.88,.96/.64,1.98/1.0,np.pi/2),lambda c,b: (lambda o,g: dict(o,c=np.where(g[:,None],AOC(c,mix(H('0f2a22'),H('2a5a48'),np.clip(fbm(c.P,14,3,3)*1.1,0,1))),o['c'])))(duo('1c0f0c','8a5a38',.75)(c,b),(b[:,1]>b[:,0]*1.25)))]
def chand_():
    R=rx(1.18)@rz(.5)
    def pl(V): q=up(1.9,1.9,1.9,z0=0.)(V)@R.T; q=q-A([q[:,0].mean(),q[:,1].mean(),q[:,2].min()+.10]); return q
    return [raw('chandelier',2600,pl,duo('2a1c0e','c69a4e',.35),res=.016)]
def cribs(eggs=False):
    P=[]
    for s in(-1,1): p=raw('crib',1500,lambda V,s=s: up(1.6,1.02/.76,.74/.54,np.pi/2)(V)+A([s*.375,0,0]),duo('1d1c1a','b9b39a',.15),res=.014); p.name='c%d'%s; P.append(p)
    if eggs: P+=[pt('eg%d'%i,lambda q: ell(q,(0,0,.10),(.10,.10,.14)),(x,y,.40),(.11,.11,-.05,.25),.022,lambda c: dict(c=AOC(c,mix(H('7a6a2c'),H('d8cf7a'),np.clip(fbm(c.P,9,3,4)*.7+c.N[:,2]*.35,0,1)),.4),r=.25),70) for i,(x,y) in enumerate(((-.42,-.5),(-.28,-.2),(-.48,.1),(-.3,.42),(.3,-.45),(.48,-.12),(.28,.2),(.45,.5)))]
    return P
MK=dict(grub=('people',grub,1024),slot=('casino',slot_,512),roulette=('casino',roulette,512),chandelier=('ballroom',chand_,512),crib=('nursery',cribs,512),cribb=('nursery',lambda: cribs(True),512))
if __name__=='__main__':
    for k in sys.argv[1:]: kit,fn,r=MK[k]; static('%s_%s'%(kit,k),fn(),r)

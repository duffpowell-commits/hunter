"""hair as separate curls: each lock is traced along the strokes in Duff's pictures, over a small cap. out: list of (hi v,f,N,c, lo v,f)"""
from body import *
from scipy.spatial import cKDTree;from scipy import sparse
nz=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-9)
def lap(v,f):
    q,inv=np.unique(np.round(v,3),axis=0,return_inverse=True);inv=inv.ravel();g=inv[f];g=g[(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])];n=len(q);e=np.vstack([g[:,[0,1]],g[:,[1,2]],g[:,[2,0]]]);A=sparse.coo_matrix((np.ones(len(e)*2,'f4'),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr();A.data[:]=1;return q.astype('f4'),g,sparse.diags(1/np.asarray(A.sum(1)).ravel().clip(1))@A
CEN=np.array([0,-17.,37.])
def base(P,inset=0.):
    """clean round hull: how far the hair reaches in every direction from the middle of the head, smoothed"""
    m=trimesh.creation.icosphere(5);U=np.asarray(m.vertices);f=np.asarray(m.faces);hv=P[4][0][::4]-CEN;hr=np.linalg.norm(hv,axis=1);sv=P[0][0][::3]-CEN;sr=np.linalg.norm(sv,axis=1);th=cKDTree(hv/hr[:,None]);ts=cKDTree(sv/sr[:,None])
    d,i=th.query(U,k=300);r=np.percentile(hr[i],82,axis=1);far=d[:,60]>.10;ds,j=ts.query(U,k=20);rs=sr[j].mean(1)+1.;r=np.where(far,np.where(ds[:,0]<.1,rs,35.),r);r=np.where(ds[:,0]<.12,np.maximum(r,rs+2.),r);q,g,A=lap(U,f);order=cKDTree(q).query(U)[1];x=np.zeros(len(q));x[order]=r
    for _ in range(14):x=.5*x+.5*(A@x)
    v=q*(x-inset)[:,None]+CEN;n=normals(v,g)
    if (n*(v-CEN)).sum()<0:g=g[:,::-1];n=-n
    return v.astype(float),g,n
def orient(im,m):
    """stroke direction of the paint, per pixel, and how sure"""
    L=cv2.GaussianBlur(im@np.array([.3,.59,.11],np.float32),(0,0),2.);gx=cv2.Sobel(L,cv2.CV_32F,1,0);gy=cv2.Sobel(L,cv2.CV_32F,0,1);s=16.;w=m.astype(np.float32);b=lambda a:cv2.GaussianBlur(a*w,(0,0),s);J1,J2,J3=b(gx*gx),b(gx*gy),b(gy*gy);t=.5*np.arctan2(2*J2,J1-J3)+np.pi/2;c=np.sqrt((J1-J3)**2+4*J2**2)/(J1+J3+1e-7);return np.cos(t).astype(np.float32),np.sin(t).astype(np.float32),c.astype(np.float32)
AX={'front':(np.array([1.,0,0]),np.array([0,1.,0])),'back':(np.array([-1.,0,0]),np.array([0,1.,0])),'left':(np.array([0,0,1.]),np.array([0,1.,0])),'right':(np.array([0,0,1.]),np.array([0,1.,0]))}
gn=lambda n:nz(gaussian_filter1d(n,1.5,axis=0))
class Field:
    def __init__(s):
        s.o={n:orient(IM[n],cv2.erode(hairmask(n),np.ones((9,9)))) for n in IM};s.dt={n:cv2.distanceTransform(hairmask(n),cv2.DIST_L2,5)/K for n in IM};s.hi,_=tint();s.dn={n:cv2.distanceTransform(1-hairmask(n),cv2.DIST_L2,5)/K for n in IM}
    def inside(s,p,N):
        o=np.ones(len(p),bool)
        for n,(d,px,_) in VIEW.items():
            if n=='back':continue
            i='front' if n=='front' else 'left-side';x,y=px(p);e=map_coordinates(s.dn[i],[y,x],order=1,mode='nearest');o&=~((N@d>.42)&(e>1.2))
        return o
    def dirs(s,p,N,prev):
        """p (n,3): blend of the pictures' strokes as 3D tangents, sign kept with prev"""
        D=np.zeros_like(p)
        for n,(d,px,_) in VIEW.items():
            i={'front':'front','back':'back'}.get(n,'left-side');x,y=px(p);g=lambda a:map_coordinates(a,[y,x],order=1,mode='nearest');cx,cy,c=[g(a) for a in s.o[i]];e=np.clip(g(s.dt[i])/3,0,1);w=np.clip(N@d,0,1)**2*e*(.15+c);a,b=AX[n];t=cx[:,None]*a+cy[:,None]*b;t=nz(t-N*(t*N).sum(1,keepdims=True));t*=np.sign((t*prev).sum(1,keepdims=True)+1e-9);D+=t*w[:,None]
        k=np.linalg.norm(D,axis=1,keepdims=True);return nz(D+prev*.12),k[:,0]
def sec(ang,ridge,ph):return 1+ridge*np.cos(3*ang+ph)
def tube(C,T,U,W,H,na,ridge=0.,ph=0.,tw=0.,flat=.55):
    """C path, T tangent, U up; W half width, H half height -> closed tapered tube, pointed tip"""
    S=np.cross(T,U);a=np.linspace(0,2*np.pi,na,endpoint=False);n=len(C);q=np.linspace(0,1,n)[:,None];r=sec(a[None],ridge,ph+tw*q);x=np.cos(a)[None]*r*W[:,None];y=np.sin(a)[None]*r*H[:,None];y=np.where(y<0,y*flat,y);V=C[:,None]+S[:,None]*x[...,None]+U[:,None]*y[...,None];v=V.reshape(-1,3);i=np.arange(n-1)[:,None]*na+np.arange(na)[None];j=np.arange(n-1)[:,None]*na+(np.arange(na)[None]+1)%na;f=np.concatenate([np.stack([i,j,i+na],-1).reshape(-1,3),np.stack([j,j+na,i+na],-1).reshape(-1,3)]);fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);cc=np.repeat(C,na,0)[f].mean(1)
    if (fn*(v[f].mean(1)-cc)).sum()<0:f=f[:,::-1]
    return v,f,(np.repeat(q[:,0],na),np.tile(a,n))
def rs_path(P,n):
    d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))];t=np.linspace(0,d[-1],n);return np.stack([PI(d+np.arange(len(d))*1e-6,P[:,k])(t) for k in range(3)],1)
PAL=np.array([[.16,.115,.108],[.30,.222,.205],[.44,.335,.30],[.63,.485,.415]])
SIG=[([(234,566),(224,522),(198,500),(162,504),(134,528)],5.6,2.6),([(213,570),(204,532),(180,520),(150,540),(134,574)],5.6,2.2),([(248,566),(260,522),(288,510),(320,534),(338,566)],5.6,2.4),([(268,568),(284,534),(306,542),(324,574),(330,606)],5.4,2.2),([(192,578),(172,548),(148,556),(128,588),(118,622)],5.4,2.),([(286,574),(300,556),(316,580),(326,618),(322,650)],5.,1.8),([(226,520),(216,488),(186,474),(146,482)],5.2,1.),([(248,520),(268,488),(300,482),(336,506)],5.2,1.),
  # the locks you'd recognise him by, read off the front picture (px in a 425 px tile)
 ([(238,492),(200,498),(163,522),(156,556),(178,586),(176,614)],5.4,3.8),([(240,503),(207,503),(186,524),(192,546),(214,552)],4.2,3.),([(248,498),(285,502),(308,535),(332,577),(366,600),(386,580)],5.,3.5),
 ([(250,515),(274,528),(288,568),(308,612),(338,640),(352,632)],4.6,3.),([(222,474),(150,480),(106,518),(74,556),(38,566),(24,544)],5.,3.),([(172,498),(116,540),(80,590),(46,640),(17,630)],4.8,3.),([(112,598),(80,640),(54,672),(34,664)],4.2,2.5),
 ([(244,468),(200,453),(150,462),(104,494),(84,488)],4.8,.4),([(236,482),(180,480),(136,512),(112,560),(128,610)],4.8,3.4),([(256,482),(300,492),(336,524),(360,560),(384,580)],4.8,.6),([(318,600),(342,650),(352,690),(334,724)],4.2,2.2),([(120,640),(92,690),(80,730),(96,762)],4.2,2.2)]
def locks(seed=3,lo=(8,5),shape=1.):
    rg=np.random.default_rng(seed);P,C,S,Cs=pickle.load(open('full.pkl','rb'));v,f,n=base(P,4.6);kd=cKDTree(v);F=Field();skin=cKDTree(P[0][0]);sk=P[0]
    out=[];near=lambda p:kd.query(p)[1]
    # cap: the same hull pulled in, plain dark paint
    cap=v-n*2.6
    out.append(('cap',cap,f,n,None,(cap,f)))
    face=lambda p:(p[:,2]<20)&(np.abs(p[:,0])<21)&(p[:,1]>-19)
    # seeds, spread evenly, two layers
    ar=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1);pi=rg.choice(len(f),9000,p=ar/ar.sum());pt=v[f[pi]].mean(1)
    ear=(np.abs(pt[:,0])>22)&(pt[:,1]>-7)&(pt[:,1]<16)&(pt[:,2]>22)&(pt[:,2]<50);ok=~ear&~face(pt)&(n[near(pt)][:,1]<.55);pt=pt[ok]
    def poisson(r):
        keep=[]
        for p in pt[rg.permutation(len(pt))]:
            if all(np.linalg.norm(p-q)>r*np.interp(p[1],[-55,-10,15],[.80,.92,.80]) for q in keep):keep.append(p)
        return np.array(keep)
    for layer,(r,L,W0,up) in enumerate(((10.5,(20,30),4.6,-.2),(11.5,(22,34),4.3,1.5))):
        q=poisson(r);m=len(q);N=n[near(q)];u_=np.clip((q[:,1]+58)/40,0,1);prev=np.c_[np.sign(q[:,0]-3)*(.35+np.abs(q[:,0]-3)/28)*(1-.75*u_),-.15+1.25*u_,.75*(1-.45*u_)*np.where(q[:,2]<60,1,.2)];prev=nz(prev-N*(prev*N).sum(1,keepdims=True));paths=[q];ns=[N];nstep=12;len_=rg.uniform(*L,m)*shape*np.interp(q[:,1],[-55,-30,0,20],[1.35,1.15,.85,.6]);p=q.copy();d,_=F.dirs(p,N,prev)
        for i in range(nstep):
            p=p+d*(len_/nstep)[:,None];j=near(p);N=n[j];h=((p-v[j])*N).sum(1);p=p-N*h[:,None]*.85;paths.append(p);ns.append(N);nd,_=F.dirs(p,N,d);d=nz(.6*d+.4*nd);d=nz(d-N*(d*N).sum(1,keepdims=True)*.8)
        X=np.stack(paths,1);Nn=np.stack(ns,1);t=np.linspace(0,1,nstep+1)
        jobs=[(X[a],Nn[a],None) for a in range(m)]
        if layer:
            fr=n[:,2]<.25;kf=cKDTree(v[fr][:,:2])
            for pp,w_,up_ in SIG:
                pp=np.array(pp,float);p2=np.c_[(pp[:,0]-212)/4.25,(pp[:,1]-425)/4.25-62.5];p2=rs_path(np.c_[p2,p2[:,0]*0],nstep+1)[:,:2];dd,i=kf.query(p2,k=6);z=v[fr][i][...,2].min(1);z=gaussian_filter1d(z,1.5);q3=np.c_[p2,z];jj=near(q3);jobs.append((q3,gn(n[jj]),(w_,up_)))
        for x_,nn,sig in jobs:
            c=x_.copy()
            if sig is None:
                k=F.inside(c,nn);k=int(np.argmax(~k)) if (~k).any() else len(c)
                if k<6:continue
                c=rs_path(c[:k],nstep+1);nn=nn[np.linspace(0,k-1,nstep+1).round().astype(int)]
            T=nz(np.gradient(c,axis=0));S_=nz(np.cross(T,nn));ph=rg.uniform(0,6.28);sg=rg.choice([-1,1]);amp=rg.uniform(.8,2.2);fl=rg.uniform(1.,7.) if layer else rg.uniform(.5,3.)
            u=np.clip((t-.70)/.30,0,1)
            if sig is None:c+=S_*(sg*amp*np.sin(t*rg.uniform(4.2,6.4)+ph)*t**.7)[:,None]+nn*(up-2.2*(1-t)**3+1.3*np.sin(np.pi*t)+fl*u**1.4)[:,None]+np.array([0,-1.,0])*(fl*.8*u**2.2)[:,None]
            else:c+=nn*(sig[1]*np.sin(np.pi*np.clip(t*.8+.12,0,1))**.7+.4)[:,None]
            if len(c)<4 or (np.linalg.norm(np.diff(c,axis=0),axis=1)<.2).any():continue
            # keep out of the face and the skull
            dd,j=skin.query(c);ins=((c-sk[0][j])*sk[2][j]).sum(1);c+=sk[2][j]*np.clip(1.4-ins,0,6)[:,None]*(dd<14)[:,None]
            w=W0*rg.uniform(.8,1.2) if sig is None else sig[0];prof=lambda t:np.interp(t,[0,.12,.38,.65,.85,1],[.55,.88,1.,.84,.48,.04])
            def mk(nl,na,rid):
                cc=rs_path(c,nl);tt=np.linspace(0,1,nl);T=nz(np.gradient(cc,axis=0));u=np.stack([np.interp(tt,t,nn[:,k]) for k in range(3)],1);u=nz(u-T*(u*T).sum(1,keepdims=True));return tube(cc,T,u,w*prof(tt),w*.52*prof(tt)**.8,na,rid,ph,sg*1.1)
            hv,hf,(ht,ha)=mk(34,30,.10);lv,lf,_=mk(lo[0],lo[1],0.)
            out.append(('lock%d'%layer,hv,hf,(ht,ha,ph,sg),x_,(lv,lf)))
    return out,F,(v,f,n)
def paint(o,F,b,rg=np.random.default_rng(5)):
    kind,v,f,x,path,_=o
    if kind=='cap':return np.tile(PAL[0]*1.25,(len(v),1))
    t,a,ph,sg=x;N=normals(v,f);j=cKDTree(b[0]).query(path)[1];Nb=b[2][j]
    # how bright the picture is along this lock
    al=np.zeros(len(path));W=al+1e-6
    for n,(d,px,_) in VIEW.items():
        i={'front':'front','back':'back'}.get(n,'left-side');xx,y=px(path);e=np.clip(map_coordinates(F.dt[i],[y,xx],order=1,mode='nearest')/3-.2,0,1);w=np.clip(Nb@d,0,1)**2*e;al+=samp(F.hi[i],xx,y).mean(-1)*w;W+=w
    br=np.where(W>.02,al/W,.24);br=np.interp(t,np.linspace(0,1,len(path)),gaussian_filter1d(br,2))
    st=np.zeros(len(v))
    for k,(fr,am) in enumerate(((3,.42),(8,.34),(15,.24))):st+=am*np.cos(fr*a+ph*(k+1)+sg*1.1*t*(1+.2*k)+rg.uniform(0,6))
    top=np.clip(np.sin(a),-1,1);band=np.exp(-((t-rg.uniform(.30,.42))/.15)**2)+.55*np.exp(-((t-.80)/.09)**2)
    l=1.02+(br-.27)*2.2+.85*np.sign(st)*np.abs(st)**.75*(.5+.5*top)+1.35*band*np.clip(top,0,1)-.75*np.clip(-top,0,1)-.35*np.clip(.16-t,0,1)/.16+rg.uniform(-.16,.16);l=l.clip(0,3);i=np.floor(l).astype(int).clip(0,2);u=(l-i)[:,None];return PAL[i]*(1-u)+PAL[i+1]*u
if __name__=='__main__':
    t0=time.time();o,F,b=locks();print(len(o),'locks',sum(len(x[5][1]) for x in o[1:]),'low tris',round(time.time()-t0));P,C,S,Cs=pickle.load(open('full.pkl','rb'))
    A=[[*x[:3],0] for x in P[:4]]+[[*x[:3],0] for _,x in S];g=C[:4]+Cs;V=[];FF=[];G=[];n0=0
    for x in o:c=paint(x,F,b);V.append(x[1]);FF.append(x[2]+n0);G.append(c);n0+=len(x[1])
    V=np.vstack(V);FF=np.vstack(FF);A.append([V,FF,normals(V,FF),0]);g.append(np.vstack(G))
    r=[render(A,g,y,(640,640),6.4,400,.45) for y in(0,-40,90,180)];Image.fromarray((np.hstack(r)*255).clip(0,255).astype(np.uint8)).save('../out/hv.png');print(round(time.time()-t0))

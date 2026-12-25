"""Samael Price's head: Cain's measured skull and paint pushed into a different, older man, then new hair, brows and beard. units as body.py (y down, -z front)"""
from kit import *
import trimesh
from skimage.measure import marching_cubes
g2=lambda d,w:np.exp(-(d/w)**2)
def adj(f,n):e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);A=sparse.coo_matrix((np.ones(len(e)*2,'f4'),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr();A.data[:]=1;return sparse.diags(1/np.asarray(A.sum(1)).ravel().clip(1))@A
def weld(v,f):q,i=np.unique(np.round(v,3),axis=0,return_inverse=True);i=i.ravel();g=i[f];return q,g[(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])],i
def heal(c,m,A,v,it=700):
    """fill masked paint from what surrounds it"""
    ok=~m;d,j=cKDTree(v[ok]).query(v[m],k=30,workers=-1);w=1/(d+.3)**1.2;c=c.copy();c[m]=(c[ok][j]*w[...,None]).sum(1)/w.sum(1)[:,None]
    for _ in range(it):n=A@c;c[m]=n[m]
    return c
def poly3(v,pts,s):
    """a line drawn on the front view, dropped onto the skin"""
    p=np.array(pts,float)*[s,1];t=np.linspace(0,1,len(p));tt=np.linspace(0,1,60);p=np.stack([PI(t,p[:,k])(tt) for k in(0,1)],1);fr=np.where(v[:,2]<34)[0];kd=cKDTree(v[fr][:,:2]);d,i=kd.query(p,k=8);z=np.where(d<2.,v[fr][i][...,2],99).min(1);return np.c_[p,z]
LINES=[ # points, depth, width, darkness (front view, his left side; mirrored)
 ([(9.4,7.2),(12.2,10.5),(13.6,14.5),(13.4,18)],1.0,1.0,.38),([(17.2,-8.4),(20,-10.2),(22,-12.4)],.30,.42,.22),([(17.4,-7.2),(20.4,-7.3),(22.6,-7.9)],.32,.42,.24),([(17.,-6.),(19.8,-4.6),(21.8,-3.4)],.28,.42,.20),
 ([(5.4,-4.6),(9.5,-2.6),(14.4,-3.4),(17,-5.4)],.20,.8,.09),([(0,-22.4),(6,-23.3),(12,-22.4),(16.5,-20.2)],.18,.7,.08),([(0,-26.2),(6,-27.),(12,-26),(15.5,-24.4)],.15,.7,.06),([(0,-29.8),(5,-30.4),(10,-29.8)],.0,.55,.0),
 ([(2.3,-16.4),(2.5,-14),(1.9,-11.6)],.12,.6,.07)]
import heads
from heads import cain,warp,lines,brow,out
WP=None
def bones():
    """Price: broad, deep-chested sort of face. wide jaw, wide-set hooded eyes, short full nose, full lower lip"""
    T={234:(3.4,0,0),132:(4.8,0,-1),58:(5.2,.4,-1.8),172:(5.0,-.2,-1.4),136:(4.5,-.6,-1.),150:(3.4,-1.0,-1.6),152:(0,-1.0,-2.3),199:(0,-.7,-2.5),175:(0,-.9,-2.6),127:(3.2,0,0),54:(2.6,.6,0),109:(1.2,.8,-1.9),10:(0,.9,-2.2),
     1:(0,-1.2,2.7),4:(0,-1.2,2.6),5:(0,-.8,2.2),195:(0,-.3,2.3),197:(0,0,2.2),6:(0,.2,1.9),168:(0,.2,1.2),2:(0,-1.0,1.7),129:(2.1,-.6,-.6),64:(2.3,-.8,-.6),48:(2.1,-.8,-.1),193:(1.3,0,.2),122:(1.6,0,.2),
     61:(2.4,-2.3,.8),0:(0,-.7,-.2),13:(0,-.5,-.1),14:(0,-.5,-.1),17:(0,-.2,-.9),33:(2.6,.9,.6),133:(1.5,0,-.2),159:(2.0,.6,-.3),145:(2.0,-.8,-.5),70:(3.0,.9,0),63:(2.6,-.2,.7),105:(2.2,-.9,1.6),66:(1.9,-.8,1.8),107:(1.5,-.4,1.7),50:(1.7,.2,-1.6),205:(2.3,-.3,-2.7),187:(3.6,0,-2.2),116:(2.4,.2,-.8)}
    K={'crown':(0,.8,0),'topL':(1.8,.6,0),'frontup':(0,.4,-2.2),'sideL':(2.4,0,0),'side2L':(2.4,0,0),'back':(0,0,-5.4),'occ':(0,0,-2.8),'neckL':(2.4,0,0),'nape':(0,0,-.6),'under':(0,-1.4,0)};return warp(T,K)
def skin0():
    """painted on Cain's bones, before the move"""
    q,g,A,N,c,eye=cain([.45,.285,.145]);ax=np.abs(q[:,0]);x,y,z=q.T;sg=np.sign(x);c=c*np.array([.995,.975,.95]);red=.12*g2(ax-14.5,5)*g2(y-2.,5)*(z<20)+.10*g2(x,4.5)*g2(y-3.2,3.6)*(z<6);c=c*(1-red[:,None]*np.array([.02,.24,.26]));c*=(1+.03*fbm(q,7,33))[:,None]
    ds,c=lines(q,c,[([(8.6,5.),(11.4,8.6),(12.8,12.6)],.42,1.2,.20),([(17.6,-8.4),(20,-9.7),(21.8,-11.2)],.12,.5,.13),([(17.8,-7.),(20.4,-6.6),(22.2,-6.2)],.12,.5,.13),([(6.4,-4.6),(10.4,-3.),(14.6,-4.4)],.14,.9,.13),([(-13,-22.2),(0,-23.6),(13,-22.2)],.10,.8,.07),([(-10,-26.6),(0,-27.6),(10,-26.6)],.08,.8,.05)])
    h,c=brow(q,c,[(4.6,-15.7),(9,-17.2),(13.6,-17.3),(17.8,-15.4),(20,-13.4)],[.20,.175,.16],[.60,.565,.52],1.55,.92,3,.14);ds+=h
    # ---- beard: short, silver, close to the jaw
    top=np.interp(ax,[0,5.6,7.5,10.5,13.5,16.5,19,21.5,24],[6.3,6.5,7.6,9.6,11.6,10.8,5.5,-4,-10]);top=top+.9*fbm(q,2.6,46);sd=np.clip((z-8)/10,0,1);top=top*(1-sd)+np.interp(z,[8,14,19,24,28],[10.,3,-6,-14,-16])*sd;b=np.clip((y-top)/3.2,0,1)*np.clip((31.5-z)/3.,0,1);b=np.where(y<-9,b*np.clip((y+17)/5,0,1),b)
    lip=((x/10.6)**2+((y-12.6)/(2.6+.5*(y>12.6)))**2);b*=np.clip((lip-1)*1.7,0,1);b*=1-.75*g2(ax-4.6,1.5)*g2(y-17.6,1.2)
    fr=np.clip((14-z)/8,0,1);u=np.where(ax>0,x,0)*fr*1.0+sg*(z*.95+.25*y)*(1-fr)+sg*fr*(y-14)*.22;st=.5*np.sin(u*4.3+2.2*fbm(q*[1,.25,1],5,41))+.35*np.sin(u*8.1+3*fbm(q*[1,.2,1],4,42))+.3*np.sin(u*2.1+y*.25);ch=g2(x,7)*np.clip((y-17)/4,0,1);ds+=b*(1.0+.7*ch+.30*st)*BEARD
    l=np.clip(.36+.32*st+.16*fbm(q,6,44)+.36*ch-.10*g2(y-9,3)*(ax<10)+.10*np.clip((z-16)/8,0,1),0,1)[:,None];bc=np.array([.20,.165,.145])*(1-l)+np.array([.80,.765,.71])*l;k=(np.clip(b*1.25,0,1)**1.3*.93)[:,None];c=c*(1-k)+bc*k
    return q,g,A,N,c,ds
BEARD=1.
def skin_():
    global WP
    q,g,A,N,c,ds=skin0();WP=bones();v=WP(q);Nv=out(v,normals(v,g));v=v+Nv*ds[:,None]
    return v,g,normals(v,g),np.clip(c,0,.97),A
def strands(v,rows,rg,W,na=22,nl=26,lo=(5,4),pal=None,flat=.6,hs=.5):pass
HP_=np.array([[.19,.175,.165],[.40,.375,.355],[.65,.62,.585],[.90,.87,.82]])
def hairpaint(t,a,ph,dark,rg,und=.8):
    st=sum(am*np.cos(fr*a+ph*(k+1)+1.4*t*(1+.2*k)+rg.uniform(0,6)) for k,(fr,am) in enumerate(((3,.42),(9,.36),(19,.34))));top=np.sin(a);bd=g2(t-rg.uniform(.25,.4),.16)+.5*g2(t-.78,.10);l=1.35-dark+.62*np.sign(st)*np.abs(st)**.75*(.5+.5*top)+.50*bd*np.clip(top,0,1)-und*np.clip(-top,0,1)+rg.uniform(-.18,.18);l=l.clip(0,2.999);i=l.astype(int);u=(l-i)[:,None];return HP_[i]*(1-u)+HP_[i+1]*u
PART=9.5
def wrap(P,R,off,n,h=.8):
    """one clean skin pulled tight over a pile of locks"""
    lo=P.min(0)-R*2-2;d=np.ceil((P.max(0)+R*2+2-lo)/h).astype(int);o=np.ones(d,bool);i=((P-lo)/h).round().astype(int);o[tuple(i.T)]=0;d1=ndimage.distance_transform_edt(o)*h;d2=ndimage.distance_transform_edt(d1<=R)*h;v,f,_,_=marching_cubes(gaussian_filter(d2.astype('f4'),.7),R+off);v=v*h+lo;m=trimesh.Trimesh(v,f,process=False);trimesh.smoothing.filter_taubin(m,.5,.53,6);v=np.asarray(m.vertices)
    c=sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(f)*2),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),(len(v),)*2),directed=False)[1];f=f[c[f[:,0]]==np.bincount(c).argmax()];w,g=cut(v,f,n,'hair');return w,g
def hair_(sk,close=True,seed=4):
    """swept back from a side part. out: entries"""
    v,f,N=sk[:3];rg=np.random.default_rng(seed);kd=cKDTree(v);o=[]
    line=lambda p:np.interp(np.abs(p[:,0]),[0,7,13,17,20,22],[-33.5,-33.,-29.5,-24,-17,-13])           # hairline height across the forehead
    burn=lambda p:(np.abs(p[:,0])>17)&(p[:,1]>-13)
    # a snug cap so no skin shows between the locks
    side=np.interp(v[:,2],[8,13,19,24,29,34,40,50],[-30,-23,-12,-5.5,-11.5,-7,9,15.]);on=np.where(v[:,2]<13,v[:,1]<line(v)-.4,v[:,1]<side);fm=on[f].all(1);u,i=np.unique(f[fm],return_inverse=True);cv=v[u]+N[u]*.7;cf=i.reshape(-1,3);cn=N[u];wv=.5+.5*np.sin(cv[:,0]*3+cv[:,1]*2);o.append(E('hair',cv,cf,cn,(lambda sv,b:b*(1-sv)+(HP_[1]*.4+HP_[2]*.6)*(.8+.3*wv[:,None])*sv)(np.clip((cv[:,1]+22)/8,0,1)[:,None],HP_[1]*(.55+.35*wv[:,None])+HP_[2]*(.10 if close else .30)),700 if close else 260,None,keep=True))
    def flow(p,n):
        s=np.where(p[:,0]>PART,1.,-1.);h=np.clip((-p[:,1]-14)/18,0,1);bk=np.clip((p[:,2]-38)/14,0,1)[:,None];d=np.c_[s*(.62*h+.05),-.35*h*(p[:,2]<12)+.42*(1-h),np.full(len(p),1.)];d=d*(1-bk)+np.array([0,1.,.15])*bk;d=d-n*(d*n).sum(1,keepdims=True);return nz(d)
    ar=np.linalg.norm(np.cross(cv[cf[:,1]]-cv[cf[:,0]],cv[cf[:,2]]-cv[cf[:,0]]),axis=1);pt=cv[cf[rg.choice(len(cf),9000,p=ar/ar.sum())]].mean(1)
    def pick(r,cand):
        k=[]
        for p in cand[rg.permutation(len(cand))]:
            if all(np.linalg.norm((p-q)*[1,1,.62])>r for q in k):k.append(p)
        return np.array(k)
    for layer,(r,L,W0,up) in enumerate(((5.0,(24,32),3.4,.9),(5.7,(28,42),2.9,2.0))):
        q=pick(r,pt)
        if layer:
            fx=np.linspace(-19,19,17);fr=np.c_[fx,line(np.c_[fx,fx])+.4];fz=v[:,2]<16;kz=cKDTree(v[fz][:,:2]);fr=np.c_[fr,v[fz][kz.query(fr)[1]][:,2]];q=np.vstack([fr,q])
        n=N[kd.query(q)[1]];p=q.copy();X=[p];Nn=[n];ns=10;ln=rg.uniform(*L,len(q))*np.interp(q[:,1],[-20,-8],[1.,.86]);d=flow(p,n)
        for _ in range(ns):
            p=p+d*(ln/ns)[:,None];j=kd.query(p)[1];n=N[j];h=((p-v[j])*n).sum(1);p=p-n*h[:,None];X.append(p);Nn.append(n);d=nz(.4*d+.6*flow(p,n))
        X=np.stack(X,1);Nn=np.stack(Nn,1);t=np.linspace(0,1,ns+1);front=np.zeros(len(q),bool)
        if layer:front[:17]=True
        for a in range(len(q)):
            c=X[a];nn=nz(gaussian_filter1d(Nn[a],1.2,axis=0));tall=np.clip((-q[a,1]-22)/12,0,1)*np.clip((30-q[a,2])/20,.2,1)
            c=c+nn*(up*(.55+.45*np.sin(np.pi*np.clip(t*.9+.08,0,1)))+(3.4 if front[a] else 1.6)*tall*np.sin(np.pi*np.clip(t*.8+.05,0,1))**.8-2.3*(1-t)**5)[:,None]
            sd_=nz(np.cross(nz(np.gradient(c,axis=0)),nn));c=c+sd_*(rg.uniform(-.9,.9)*np.sin(t*rg.uniform(3,5)+rg.uniform(0,6)))[:,None];w=W0*rg.uniform(.85,1.18)*np.interp(q[a,1],[-22,-6],[1.,.74]);pr=lambda t:np.interp(t,[0,.10,.40,.70,.90,1],[.30,.82,1.,.92,.66,.10])
            def mk(nl,na,rid,g=1.):cc=rs_path(c,nl);tt=np.linspace(0,1,nl);T=nz(np.gradient(cc,axis=0));U=np.stack([np.interp(tt,t,nn[:,k]) for k in range(3)],1);U=nz(U-T*(U*T).sum(1,keepdims=True));return tube(cc,T,U,g*w*pr(tt),g*w*.60*pr(tt)**.8,na,rid,a,.7)
            hv,hf,(ht,ha)=mk(30,26,.09);lv,lf,_=mk(6 if close else 4,5 if close else 3,0.,1.10 if close else 1.35);dk=.10*np.clip((-q[a,1]-18)/10,0,1)+(.30 if layer==0 else 0)-.36*np.clip((abs(q[a,0])-14)/6,0,1)*np.clip((q[a,1]+30)/8,0,1)+rg.choice([0,0,0,-.28])*(layer==1)
            if not close and layer==0 and a%2:continue
            o.append(E('hair',hv,hf,normals(hv,hf),hairpaint(ht,ha,a,dk-(0 if close else .12),rg,.6),0,(lv,lf)))
    hv=np.vstack([e['v'] for e in o[1:]]);hc=np.vstack([e['c'] for e in o[1:]]);hn=np.vstack([e['N'] for e in o[1:]]);hf=np.vstack([e['f']+k for e,k in zip(o[1:],np.cumsum([0]+[len(e['v']) for e in o[1:]]))]);allv=np.vstack([hv,cv]);sh=wrap(allv,3.,-.5,1500) if not close else wrap(allv,1.4,-.1,7600,.55)
    keepc=o[0];base=E('hair',np.vstack([hv,cv]),np.vstack([hf,cf+len(hv)]),np.vstack([hn,cn]),np.vstack([hc,keepc['c']]),0,sh,sig=1.2 if not close else .7,keep=False);o=[base]
    W=bones()
    for e in o:
        e['v']=W(e['v']);e['N']=out(e['v'],normals(e['v'],e['f']));e['f']=e['f']
        if e['lo'] is not None:e['lo']=(W(e['lo'][0]),e['lo'][1])
    return o
def ear_(P,i,k,lobe,flare,W):
    """each man gets his own: k = scale, lobe = how long it hangs, flare = how far it stands out"""
    v,f,N=P[i][:3];m=v.mean(0);sg=np.sign(m[0]);u=(v-m);u=u*np.array(k);u[:,1]+=lobe*np.clip(u[:,1]/6,0,2)**2;u[:,0]+=sg*flare*np.clip((u[:,2]+2)/8,0,1.6);v=W(u+m);return v,f,normals(v,f)
def head_(close=True):
    q,g,A,N,c,ds=skin0();v0=q+N*(ds*.0)[:,None];sk0=(q,g,normals(q,g),c,A);sk=skin_();W=WP;P,C,S,Cs=pickle.load(open('full.pkl','rb'));tone=np.array([.995,.975,.95]);L=[E('skin',*sk[:4],BUD['head']['skin'] if close else BUD['play']['skin'])]
    nv,nf,nN=P[1][:3];nv=nv.copy();nv[:,0]*=1.06;nv=W(nv);nc=np.clip(C[1]*tone,.42*np.array([1,.74,.60]),1);t=np.clip((P[1][0][:,2]-34)/6,0,1)[:,None]*np.clip((40-P[1][0][:,1])/6,0,1)[:,None];nc=nc*(1-t)+np.array([.70,.52,.42])*t;L.append(E('neck',nv,nf,normals(nv,nf),nc,500 if close else 130))
    for i in(2,3):v,f,N_=ear_(P,i,[1.05,1.06,1.22],1.0,.9,W);L.append(E('ear',v,f,N_,C[i]*tone,420 if close else 110))
    return L+hair_(sk0,close)
def look(L,yaws=(0,-40,-90),S=(760,640),k=9.,cy=330,li=.40,out='../out/vv.png'):
    A=[[e['v'],e['f'],e['N'],0] for e in L];g=[e['c'] for e in L];o=[render(A,g,y,S,k,cy,li) for y in yaws];Image.fromarray((np.hstack(o)*255).clip(0,255).astype(np.uint8)).save(out)
if __name__=='__main__':
    t0=time.time();L=head_();print(len(L),round(time.time()-t0));look(L,(0,-40,-90),(760,640),7.6,400);print(round(time.time()-t0))

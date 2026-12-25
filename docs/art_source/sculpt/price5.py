"""Samael Price, head 5: Cain's painter's face kept, older and harder, silver hair combed back in real locks, a trimmed beard made of hair"""
from face2 import *
SIL_=np.array([[.13,.12,.125],[.33,.315,.31],[.60,.58,.56],[.91,.89,.86]]);BRD=np.array([[.12,.105,.10],[.29,.265,.25],[.57,.545,.51],[.90,.875,.83]])
def bones5():
    T={152:(0,1.4,-1.8),199:(0,1.2,-1.6),175:(0,1.6,-1.8),150:(1.6,1.0,-.8),136:(2.4,.2,-.3),172:(2.6,-.4,0),58:(2.4,-.6,0),132:(1.6,0,0),234:(1.0,0,0),127:(.6,0,0),
     187:(-.9,0,1.7),205:(-.5,.3,2.0),50:(1.0,-.5,-1.1),116:(1.5,-.4,-.7),
     1:(0,1.9,-.5),4:(0,2.1,-.3),5:(0,1.2,-1.0),195:(0,.5,-1.7),197:(0,0,-1.6),6:(0,0,-.6),168:(0,.2,-.5),2:(0,1.3,.2),129:(.8,.3,.1),64:(.7,.5,.1),48:(.6,.4,0),
     33:(.6,1.0,.4),133:(0,.3,.4),159:(.1,.8,.7),145:(.1,.1,.6),105:(.3,.7,-1.3),63:(.6,.6,-1.0),70:(.9,1.0,-.4),66:(.1,.9,-1.4),107:(0,1.1,-1.1),
     61:(.9,-.5,.3),0:(0,.7,.4),17:(0,-.6,.5),13:(0,.1,.2),14:(0,.1,.2),10:(0,-1.6,-.2),109:(.6,-1.4,0),54:(.8,-.6,0)}
    K={'crown':(0,-1.0,0),'topL':(.8,-.6,0),'frontup':(0,-1.4,-.4),'sideL':(.8,0,0),'side2L':(.8,0,0),'neckL':(.8,0,0)};return warp(T,K)
OLD5=[([(7.4,3.6),(10.2,7.2),(12.6,11.4),(13.2,15.6)],.55,1.0,.34),([(17.6,-10.),(20.2,-11.4),(22.,-13.2)],.10,.42,.22),([(17.9,-9.),(20.6,-9.),(22.6,-9.4)],.10,.42,.22),([(17.6,-8.),(20.,-6.8),(21.8,-5.6)],.10,.42,.20),
 ([(6.2,-7.2),(9.6,-4.7),(14.,-5.2),(16.8,-7.6)],.26,.62,.24),([(5.8,-5.4),(9.8,-2.6),(14.6,-2.6)],.10,.55,.12),([(1.8,-19.4),(1.6,-17),(2.2,-14.8)],.22,.5,.24),([(-13.5,-23.8),(-6,-25.2),(0,-24.6),(6,-25.3),(13.5,-23.7)],.12,.55,.16),([(-13,-27.8),(-5,-29.),(1,-28.4),(7,-29.1),(13,-27.7)],.10,.55,.13),([(-11,-31.4),(-4,-32.4),(3,-32.),(10,-31.2)],.08,.55,.10)]
def skin5():
    q,g,A,N,c,eye=keep([.40,.25,.09],(1.0,.955,.915));ax=np.abs(q[:,0]);x,y,z=q.T
    c=planes(q,c,[((14.5,5.5,9),(4.2,5.6,9),-.38),((20,-16,14),(4,6,7),-.22),((15.5,-3.2,8),(5.,2.4,8),.20),((10.6,-13.6,5),(6.5,1.7,8),-.20),((5.4,-10,5),(2.,3.,6),-.26),((0,-6,-3),(1.5,7,6),.18),((0,-27,3),(9,5,8),.12),((10.5,-5.6,4),(4.6,1.4,6),-.16)])
    red=(.16*g2(ax-3.4,2.6)*g2(y-3.4,3.)*(z<8)+.10*g2(ax-14,4)*g2(y+1.5,3.6)*(z<16));c=c*(1-red[:,None]*np.array([0,.30,.34]));c*=(1+.05*fbm(q,4,33)+.03*fbm(q,1.6,34))[:,None]
    ds,c=lines(q,c,OLD5)
    h,c=brows(q,c,[(4.2,-16.6),(8.6,-18.4),(13.4,-19.0),(17.8,-17.2),(20.8,-14.6)],[.10,.09,.09],[.66,.64,.61],1.75,3,.55);ds+=h
    # under the beard: grey shadow that thins toward the cheek, so the hair has something to grow from
    top=np.interp(ax,[0,5.6,7.5,10.5,13.5,16.5,19,21.5,24],[8.0,8.2,9.0,11.2,13.6,13.2,8.0,-1.,-9]);top=top+1.0*fbm(q,2.2,46);sd=np.clip((z-9)/10,0,1);top=top*(1-sd)+np.interp(z,[8,14,19,24,30],[12.,6.,-1.,-10,-14])*sd
    b=np.clip((y-top)/5.,0,1)*np.clip((33-z)/3.,0,1);lip=((x/10.2)**2+((y-13.4)/(2.7+.5*(y>13.4)))**2);b*=np.clip((lip-1)*1.5,0,1);st=.5+.5*np.sin((ax*np.clip((16-z)/8,0,1)+z*.9*np.clip((z-6)/8,0,1))*6.+3*fbm(q*[1,.25,1],3,41))
    k=(np.clip(b*1.4,0,1)**.8*(.62+.30*st))[:,None];c=c*(1-k)+(BRD[1]*.75*(1-st[:,None])+BRD[2]*.72*st[:,None])*k;ds+=.35*b
    return q,g,A,N,c,ds,b
def hair5(sk,b,rg):
    v,f,N=sk[:3];o=[]
    line=lambda p:np.interp(np.abs(p[:,0]),[0,5,10,15,19,22],[-33.2,-34.6,-35.2,-30.5,-23.,-14.])
    side=np.interp(v[:,2],[8,13,17,21,25,40,45,54],[-34,-26,-16,-13.,-14.,-13.,4,15.]);on=np.where(v[:,2]<13,v[:,1]<line(v)-.2,v[:,1]<side)
    fm=on[f].all(1);u,i=np.unique(f[fm],return_inverse=True);cv=v[u]+N[u]*.5;cf=i.reshape(-1,3);w=(.5+.5*np.sin(cv[:,0]*2.6+cv[:,1]*1.6+2*fbm(cv,5,3)))[:,None];o.append(E('hair',cv,cf,N[u],SIL_[0]*(1-.5*w)+SIL_[1]*.5*w,300,None,keep=True))
    PT=7.5
    def flow(p,n):
        s=np.where(p[:,0]>PT,1.,-1.);h=np.clip((-p[:,1]-16)/18,0,1);bk=np.clip((p[:,2]-42)/12,0,1)[:,None];ov=np.clip((44-p[:,2])/6,0,1)*np.clip((p[:,1]+26)/8,0,1);d=np.c_[s*(.55*h+.05),-.30*h*(p[:,2]<14)+.50*(1-h)*(1-ov)-.10*ov,np.full(len(p),1.)];d=d*(1-bk)+np.array([0,1.,.05])*bk;return nz(d-n*(d*n).sum(1,keepdims=True))
    pt=onskin(v,f,on,7000,rg);und_=spread(pt,8.2,rg,(1,1,.7));o+=tufts(sk,und_,flow,rg.uniform(20,30,len(und_)),4.0*np.interp(und_[:,1],[-22,-4],[1.,.72]),1.3,SIL_,rg,(12,8) if CLOSE else (6,3),dk=.38)
    top=spread(pt[(pt[:,2]>9)],7.2 if CLOSE else 8.0,rg,(1,1,.62));tall=np.interp(top[:,1],[-36,-16],[3.4,1.9]);o+=tufts(sk,top,flow,rg.uniform(28,42,len(top))*np.interp(top[:,1],[-22,-4],[1.,.72]),3.7*rg.uniform(.55,1.25,len(top))*np.interp(top[:,1],[-22,-4],[1.,.70]),tall,SIL_,rg,(16,10) if CLOSE else (7,4),dk=rg.choice([0,0,-.15,.35],len(top)),curl=1.9)
    fx=np.array([-19.6,-17.4,-14.4,-12.2,-8.9,-6.6,-3.,-.4,3.4,5.6,8.6,11.6,13.6,16.9,19.4])+rg.uniform(-.5,.5,15);fr=np.c_[fx,line(np.c_[fx,fx])-.4-rg.uniform(0,2.2,len(fx))];fz=v[:,2]<18;kz=cKDTree(v[fz][:,:2]);fr=np.c_[fr,v[fz][kz.query(fr)[1]][:,2]];hgt=np.interp(np.abs(fx-1),[0,8,19],[6.8,5.6,2.2])*rg.uniform(.65,1.2,len(fx))
    o+=tufts(sk,fr,flow,rg.uniform(34,46,len(fr))*np.interp(np.abs(fx),[12,20],[1.,.8]),np.interp(np.abs(fx),[0,14,20],[4.0,3.7,3.0])*rg.uniform(.62,1.25,len(fr)),hgt,SIL_,rg,(20,12) if CLOSE else (8,4),(34,44),prof=(.50,.95,1.,.72,.04),curl=2.6)
    st_=np.vstack([fr+[0,-1,0],top]);st_=st_[rg.permutation(len(st_))[:(70 if CLOSE else 18)]]+rg.normal(0,1.2,(70 if CLOSE else 18,3))*[1,.4,1] if len(st_)>=70 or not CLOSE else st_+rg.normal(0,1.2,st_.shape)*[1,.4,1]
    o+=tufts(sk,st_,flow,rg.uniform(26,44,len(st_)),rg.uniform(.7,1.3,len(st_)),np.interp(st_[:,1],[-34,-14],[5.6,2.6])*rg.uniform(.8,1.2,len(st_)),SIL_,rg,(18,6) if CLOSE else (7,3),(30,16),dk=rg.choice([-.5,0,.5],len(st_)),curl=3.2,prof=(.5,1.,.9,.6,.03))
    return o
def beard5(sk,b,rg):
    """a trimmed beard: a thousand short hairs, lying down the jaw, over one low shell; a few loose locks break the outline"""
    v,f,N=sk[:3];x,y,z=v.T;ax=np.abs(x);o=[]
    def flow(p,n):
        s=np.sign(p[:,0]+1e-6);fr=np.clip((15-p[:,2])/9,0,1)[:,None];d=np.c_[-s*.20*np.clip((p[:,1]-14)/8,0,1),np.ones(len(p)),-.06*np.ones(len(p))]*fr+np.c_[0*s,np.ones(len(p)),-.55*np.ones(len(p))]*(1-fr);return nz(d-n*(d*n).sum(1,keepdims=True)*.85)
    def fm(p,n):s=np.sign(p[:,0]);k=np.clip((np.abs(p[:,0])-4.5)/6,0,1);d=np.c_[s*(1-.72*k),.40+.80*k,.10+.1*k];return nz(d-n*(d*n).sum(1,keepdims=True)*.8)
    P0=dict(lo=(4,3),hi=(14,12),prof=(.6,1.,.95,.55,.06),flat=.75,und=.5)
    q=spread(onskin(v,f,(b>.30)&(z<33),12000,rg),1.22,rg,(1,.55,1));bb=b[cKDTree(v).query(q)[1]];ch=g2(q[:,0],8.5)*np.clip((q[:,1]-14)/7,0,1);sd=np.clip((q[:,2]-12)/12,0,1);k=np.clip((bb-.3)/.6,.25,1)
    H=tufts(sk,q,flow,(6.2+5.4*ch-.4*sd)*(.6+.4*k)*rg.uniform(.8,1.25,len(q)),(.60+.14*ch)*rg.uniform(.8,1.2,len(q)),(.30+.55*k+1.6*ch)*rg.uniform(.7,1.3,len(q)),BRD,rg,dk=.22*sd-.40*ch+rg.choice([0,0,.4,-.25,.2],len(q))+.35*(1-k),curl=.5,**P0)
    m=[]
    for s in(1,-1):
        for _ in range(95):px=rg.uniform(.7,9.6);m.append((s*px,rg.uniform(6.0+.022*px*px,8.4+.030*px*px)))
    m=np.array(m);fz=np.where(z<14)[0];kz=cKDTree(v[fz][:,:2]);m=np.c_[m,v[fz][kz.query(m)[1]][:,2]]
    M_=tufts(sk,m,fm,rg.uniform(3.6,5.2,len(m)),rg.uniform(.65,.95,len(m)),rg.uniform(.5,1.5,len(m)),BRD,rg,dk=rg.choice([0,.35,-.2,.15],len(m)),curl=.35,**P0)
    def shell(T,n,r):
        hv=np.vstack([e['v'] for e in T]);hf=np.vstack([e['f']+k for e,k in zip(T,np.cumsum([0]+[len(e['v']) for e in T]))]);w,g=wrap2(hv,r,n);return E('hair',hv,hf,np.vstack([e['N'] for e in T]),np.vstack([e['c'] for e in T]),0,(w,g),sig=.5,scale=1.7,rough=.85)
    o.append(shell(H,9000 if CLOSE else 820,.62 if CLOSE else .9));o+=[shell([e for e in M_ if np.sign(e['v'][:,0].mean())==s],2200 if CLOSE else 150,.45 if CLOSE else .6) for s in(1,-1)]
    c=np.array([[s*a,b_] for s in(1,-1) for a,b_ in((.8,21.5),(1.9,20.),(3.2,21.),(4.4,19.4),(5.8,20.6),(7.2,18.8),(8.6,19.4),(10.,17.8),(11.4,17.4))]);c=np.c_[c,v[fz][kz.query(c)[1]][:,2]]
    o+=tufts(sk,c,flow,rg.uniform(8,12.5,len(c)),rg.uniform(.55,.95,len(c)),rg.uniform(1.4,2.5,len(c)),BRD,rg,(12,6) if CLOSE else (4,3),(20,18),dk=rg.choice([-.4,0,.3],len(c)),curl=1.1,prof=(.4,.9,1.,.62,.05));return o
def wrap2(P,R,n,h=.42):
    lo=P.min(0)-R*2-2;d=np.ceil((P.max(0)+R*2+2-lo)/h).astype(int);oc=np.ones(d,bool);oc[tuple(((P-lo)/h).round().astype(int).T)]=0;d1=ndimage.distance_transform_edt(oc)*h;d2=ndimage.distance_transform_edt(d1<=R)*h;v,f,_,_=marching_cubes(gaussian_filter(d2.astype('f4'),.7),R+.12);v=v*h+lo
    c=sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(f)*2),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),(len(v),)*2),directed=False)[1];f=f[c[f[:,0]]==np.bincount(c).argmax()];return cut(v,f,n,'hair')
CLOSE=False
def head5(seed=7,close=False):
    global CLOSE;CLOSE=close
    rg=np.random.default_rng(seed);q,g,A,N,c,ds,b=skin5();W=bones5();v=W(q);v=v+out(v,normals(v,g))*ds[:,None];Nv=normals(v,g);Nv=out(v,Nv);sk=(v,g,Nv);P,C,S,Cs=pickle.load(open('full.pkl','rb'));tone=np.array([1.0,.955,.915])
    L=[E('skin',v,g,Nv,np.clip(c,0,.97),7000 if close else 1750)]
    nv,nf,nN=P[1][:3];n0=nv.copy();nv=W(nv);nc=np.clip(C[1]*tone,.42*np.array([1,.74,.60]),1);t=np.clip((n0[:,2]-34)/6,0,1)[:,None]*np.clip((40-n0[:,1])/6,0,1)[:,None];nc=nc*(1-t)+np.array([.66,.48,.38])*t;L.append(E('neck',nv,nf,normals(nv,nf),nc,600 if close else 130))
    for i in(2,3):ev,ef,eN=ear_(P,i,[1.0,1.0,1.05],.8,.0,W);ev=ev-[np.sign(ev[:,0].mean())*1.2,0,1.6];L.append(E('ear',ev,ef,normals(ev,ef),C[i]*tone,900 if close else 150))
    qk=(v,g,Nv);line_=None
    # hairlines are measured on Cain's skull, so tell them which points those are
    return L+hair5w(q,qk,rg,W)+beard5w(q,qk,b,rg)
def _swap(L,f):return L
def hair5w(q,sk,rg,W):
    """grow on the unwarped skull, then move with it: the hairline stays where it was drawn"""
    g=sk[1];n=out(q,normals(q,g));o=hair5((q,g,n),None,rg)
    for e in o:
        e['v']=W(e['v']);e['N']=out(e['v'],normals(e['v'],e['f'])) if e['lo'] is None else normals(e['v'],e['f'])
        if e['lo'] is not None:e['lo']=(W(e['lo'][0]),e['lo'][1])
    return o
def beard5w(q,sk,b,rg):
    g=sk[1];n=out(q,normals(q,g));W=bones5();o=beard5((q,g,n),b,rg)
    for e in o:e['v']=W(e['v']);e['N']=normals(e['v'],e['f']);e['lo']=(W(e['lo'][0]),e['lo'][1])
    return o
def tris(L):
    r={}
    for e in L:r[e['k']]=r.get(e['k'],0)+(len(e['lo'][1]) if e['lo'] is not None else e['n'])
    return r
if __name__=='__main__':
    if len(sys.argv)>1:
        from pricebody import suit
        cl=sys.argv[1]=='close';L=head5(close=cl)+suit(cl)
        for e in L:e['proj']=False
        bake('price5c' if cl else 'price5',L,2048 if cl else 1024);sys.exit()
    L=head5();print(tris(L));look(L,(0,-30,-90),(700,680),9,360,out='/home/user/art/out/p5.png')
    i=Image.open('/home/user/art/out/p5.png').convert('RGB');i.thumbnail((1500,1500));i.save('/home/user/art/out/p5.jpg')

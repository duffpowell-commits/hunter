"""The seven heads, second go (Duff, Dec 24: "Yes, do the others"). python3 folk.py look <who>.. | bake <who> | close <who>
Everyone starts from Cain's painted face with the paint kept (face2.keep), then gets bones, age, hair and one thing that is only theirs."""
import cast as CA
from cast import *
from face2 import *
import price5 as P5
from price5 import wrap2
CLOSE=False
sst=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def TT(*D):
    o={}
    for d,k in D:
        for i,p in d.items():o[i]=tuple(np.array(o.get(i,(0,0,0)))+np.array(p)*k)
    return o
def person(T,K,iris,tone=(1,1,1),grey=0.,PL=(),LN=(),br=None,blush=.12,extra=None,mott=1.):
    q,g,A,N,c,eye=keep(iris,tone,grey);ax=np.abs(q[:,0]);x,y,z=q.T;c=planes(q,c,PL)
    red=blush*g2(ax-3.4,2.8)*g2(y-3.4,3.)*(z<8)+.8*blush*g2(ax-14,4.6)*g2(y+.5,4.)*(z<18);c=c*(1-red[:,None]*np.array([0,.32,.36]));c*=(1+mott*(.05*fbm(q,4,33)+.03*fbm(q,1.6,34)))[:,None];ds,c=lines(q,c,list(LN))
    if br:h,c=brows(q,c,br['pts'],br['dk'],br['lt'],br.get('w',1.6),br.get('seed',3),br.get('lift',.5));ds+=h
    if extra:c,d2=extra(q,c,ax,eye);ds+=d2
    W=warp(T,K);v=W(q);N0=out(v,normals(v,g));v=v+N0*ds[:,None];Nv=out(v,normals(v,g))
    return dict(q=q,g=g,N0=out(q,normals(q,g)),v=v,N=Nv,c=np.clip(c,0,.97),W=W,tone=np.array(tone),grey=grey)
def frame_(S_,neck=1.,ear=((1.,1.,1.05),.8,0.),tuck=1.2,n=1750,ears=True,nshade=None):
    P,C,S,Cs=pickle.load(open('full.pkl','rb'));W=S_['W'];dg=lambda a:(a*(1-S_['grey'])+a.mean(1,keepdims=True)*S_['grey'])*S_['tone'];L=[E('skin',S_['v'],S_['g'],S_['N'],S_['c'],7000 if CLOSE else n,rough=.66)]
    nv,nf,nN=P[1][:3];n0=nv.copy();nv=nv.copy();nv[:,0]*=neck;nv=W(nv);nc=np.clip(dg(C[1]),.42*np.array([1,.76,.63])*S_['tone'],1);t=np.clip((n0[:,2]-34)/6,0,1)[:,None]*np.clip((40-n0[:,1])/6,0,1)[:,None];nc=nc*(1-t)+dg(np.array([[.66,.48,.38]]))*t
    if nshade:nc=nshade(n0,nc)
    L.append(E('neck',nv,nf,normals(nv,nf),nc,600 if CLOSE else 140))
    if ears:
        for i in(2,3):ev,ef,eN=ear_(P,i,list(ear[0]),ear[1],ear[2],W);ev=ev-[np.sign(ev[:,0].mean())*tuck,0,1.6];L.append(E('ear',ev,ef,normals(ev,ef),dg(C[i]),900 if CLOSE else 150))
    return L
def scalp(q,c,h,pal,dirx=(1.,.2,.3),fine=5.,k=.9):
    """short hair painted on the skin, so a hairline never ends in a step. h 0..1 = how much hair"""
    u=q@np.array(dirx);st=.5+.5*np.sin(u*fine+3*fbm(q,3.,71));a=np.clip(h*1.6-.6*st*(1-h),0,1)*k;l=np.clip(.2+.6*st,0,1)[:,None];return c*(1-a[:,None])+(pal[0]*(1-l)+pal[1]*l)*a[:,None]
def LINE(p):return np.interp(np.abs(p[:,0]),[0,5,10,15,19,22],[-33.2,-34.6,-35.2,-30.5,-23.,-14.])
def region(v,line=LINE,side=([8,13,17,21,25,40,45,54],[-34,-26,-16,-13.,-14.,-13.,4,15.])):
    """signed: >0 inside the hair, in units"""
    fr=line(v)-v[:,1];sd=np.interp(v[:,2],*side)-v[:,1];t=sst(9,16,v[:,2]);return fr*(1-t)+sd*t
def mane(S_,rg,pal,flow,line=LINE,side=None,hgt=1.,und=(8.2,4.0,(20,30)),top=(7.2,8.0,3.7,(28,42)),front=((34,46),4.0,6.8),stray=(70,18),curl=1.,fx=None,flat=.6,capn=300,tall=None,bendf=None):
    """one head of hair: a dark cap, a layer under, a layer over, the front row, and strays"""
    q,g,N=S_['q'],S_['g'],S_['N0'];sk=(q,g,N);W=S_['W'];o=[];kw=dict(line=line);kw.update(dict(side=side) if side else {});r=region(q,**kw);on=r>.8
    fm=on[g].all(1);u,i=np.unique(g[fm],return_inverse=True);cv=q[u]+N[u]*.45;cf=i.reshape(-1,3);w=(.5+.5*np.sin(cv[:,0]*2.6+cv[:,1]*1.6+2*fbm(cv,5,3)))[:,None];o.append(E('hair',cv,cf,N[u],pal[0]*(1-.5*w)+pal[1]*.5*w,900 if CLOSE else capn,None,keep=True))
    pt=onskin(q,g,r>1.2,7000,rg);lo=lambda a,b:a if CLOSE else b
    if und:s=spread(pt,und[0],rg,(1,1,.7));o+=tufts(sk,s,flow,rg.uniform(*und[2],len(s)),und[1]*np.interp(s[:,1],[-22,-4],[1.,.72]),1.3*min(hgt,1.),pal,rg,lo((12,8),(6,3)),dk=.38,flat=flat,bend=bendf)
    if top:
        s=spread(pt[pt[:,2]>8],lo(top[0],top[1]),rg,(1,1,.62));tl=np.interp(s[:,1],[-36,-16],[3.4,1.9])*hgt;o+=tufts(sk,s,flow,rg.uniform(*top[3],len(s))*np.interp(s[:,1],[-22,-4],[1.,.72]),top[2]*rg.uniform(.55,1.25,len(s))*np.interp(s[:,1],[-22,-4],[1.,.70]),tl,pal,rg,lo((16,10),(7,4)),dk=rg.choice([0,0,-.15,.35],len(s)),curl=1.9*curl,flat=flat,bend=bendf)
    if fx is None:fx=np.array([-19.6,-17.4,-14.4,-12.2,-8.9,-6.6,-3.,-.4,3.4,5.6,8.6,11.6,13.6,16.9,19.4])
    fz=np.where(q[:,2]<18)[0];kz=cKDTree(q[fz][:,:2])
    if front:
        f_=fx+rg.uniform(-.5,.5,len(fx));fr=np.c_[f_,line(np.c_[f_,f_])-.2-rg.uniform(0,2.2,len(f_))];fr=np.c_[fr,q[fz][kz.query(fr)[1]][:,2]];h=np.interp(np.abs(f_-1),[0,8,19],[1,.83,.32])*front[2]*rg.uniform(.65,1.2,len(f_))
        o+=tufts(sk,fr,flow,rg.uniform(*front[0],len(fr))*np.interp(np.abs(f_),[12,20],[1.,.8]),np.interp(np.abs(f_),[0,14,20],[1.,.92,.72])*front[1]*rg.uniform(.62,1.25,len(fr)),h,pal,rg,lo((20,12),(8,4)),(34,44),prof=(.50,.95,1.,.72,.04),curl=2.6*curl,flat=flat,bend=bendf)
        # the temples and the front edge: short fine hairs, thinning out onto the skin
        n=lo(150,26);e=onskin(q,g,(np.abs(r)<1.3)&(q[:,2]<30)&(q[:,1]<-9),4000,rg);e=e[rg.permutation(len(e))[:n]]
        o+=tufts(sk,e,flow,rg.uniform(7,13,n)*lo(1.,1.25),rg.uniform(.45,.85,n)*lo(1.,1.7),rg.uniform(.4,1.2,n),pal,rg,lo((8,5),(4,3)),(18,14),dk=rg.choice([-.3,.1,.45],n),curl=.8*curl,prof=(.45,1.,.9,.5,.03),bend=bendf)
    if stray:
        n=lo(*stray);s=pt[rg.permutation(len(pt))[:n]];o+=tufts(sk,s,flow,rg.uniform(22,40,n),rg.uniform(.6,1.2,n),np.interp(s[:,1],[-34,-14],[5.4,2.6])*hgt*rg.uniform(.8,1.2,n),pal,rg,lo((18,6),(7,3)),(30,16),dk=rg.choice([-.5,0,.5],n),curl=3.2*curl,prof=(.5,1.,.9,.6,.03),bend=bendf)
    return moved(o,W)
def moved(o,W):
    for e in o:
        e['v']=W(e['v']);e['N']=out(e['v'],normals(e['v'],e['f'])) if e['lo'] is None else normals(e['v'],e['f'])
        if e['lo'] is not None:e['lo']=(W(e['lo'][0]),e['lo'][1])
    return o
def shell(T,n,r,**k):
    hv=np.vstack([e['v'] for e in T]);hf=np.vstack([e['f']+k_ for e,k_ in zip(T,np.cumsum([0]+[len(e['v']) for e in T]))]);w,g=wrap2(hv,r,n);return E('hair',hv,hf,np.vstack([e['N'] for e in T]),np.vstack([e['c'] for e in T]),0,(w,g),sig=.5,**{**dict(scale=1.7,rough=.85),**k})
def back(part=7.5,down=.5):
    def flow(p,n):
        s=np.where(p[:,0]>part,1.,-1.);h=np.clip((-p[:,1]-16)/18,0,1);bk=np.clip((p[:,2]-42)/12,0,1)[:,None];ov=np.clip((44-p[:,2])/6,0,1)*np.clip((p[:,1]+26)/8,0,1);d=np.c_[s*(.55*h+.05),-.30*h*(p[:,2]<14)+down*(1-h)*(1-ov)-.10*ov,np.full(len(p),1.)];d=d*(1-bk)+np.array([0,1.,.05])*bk;return nz(d-n*(d*n).sum(1,keepdims=True))
    return flow
def onface(q,p):fz=np.where(q[:,2]<20)[0];return np.c_[p,q[fz][cKDTree(q[fz][:,:2]).query(p)[1]][:,2]]
# ---------------------------------------------------------------- the people
SILV,BRD=P5.SIL_,P5.BRD
def price():
    rg=np.random.default_rng(7);P5.CLOSE=CLOSE;q,g,A,N,c,ds,b=P5.skin5();W=P5.bones5();r=region(q);c=scalp(q,c,sst(-3.2,1.6,r)*(q[:,1]<-9),SILV,k=.92);v=W(q);v=v+out(v,normals(v,g))*ds[:,None];S_=dict(q=q,g=g,N0=out(q,normals(q,g)),v=v,N=out(v,normals(v,g)),c=np.clip(c,0,.97),W=W,tone=np.array([1.,.955,.915]),grey=0.)
    return frame_(S_)+mane(S_,rg,SILV,back())+P5.beard5w(q,(v,g),b,rg)

def vesper():       # very old, long, bald; wax runs from his eyes. what is left of his hair is a white fringe at the back
    import vesperhead as VH
    rg=np.random.default_rng(12)
    def ex(q,c,ax,eye):
        x,y,z=q.T;d=np.zeros(len(q));pk=np.where((y<-19)&(z<46)&(ax>4))[0]
        for p in q[rg.choice(pk,13)]:rr=rg.uniform(.7,1.9);c=c*(1-.20*(np.clip(1.4-np.linalg.norm(q-p,axis=1)/rr+.3*fbm(q,1.6,36),0,1))[:,None]*np.array([.6,1.,1.15]))
        vein=np.exp(-(np.abs(y+24+2.2*np.sin(z*.35)+1.2*np.sin(z*.9))/.55)**2)*np.exp(-((z-20)/6)**2)*(ax>14);c=c*(1-.12*vein[:,None]*np.array([1.3,1.,.6]));d+=.35*vein
        d-=1.0*g2(ax-14.5,4.5)*g2(y-6.5,5.5)*heads.S_(26,14,z)+.8*g2(ax-20,4)*g2(y+15,7)*heads.S_(30,18,z);return c,d
    S_=person(TT(({**{234:(-2.6,1.0,.6),132:(-2.8,2.6,.8),58:(-2.8,4.4,.6),172:(-2.0,5.4,.4),136:(-1.2,6.2,.4),150:(-.2,6.8,.2),152:(0,7.4,-.4),199:(0,6.2,.3),175:(0,7.0,-.4),127:(-3.0,0,0),54:(-1.8,-3.4,0),109:(0,-4.0,-.4),10:(0,-4.2,-.4),1:(0,4.0,1.6),4:(0,3.9,1.3),5:(0,2.8,.3),195:(0,1.8,-.8),197:(0,1.0,-1.6),6:(0,.4,-1.3),168:(0,0,-1.0),2:(0,3.8,.9),129:(.5,3.6,.7),64:(.7,4.0,.7),48:(.6,3.9,.8),61:(.4,5.2,1.2),0:(0,4.9,1.5),13:(0,4.8,1.1),14:(0,4.8,1.1),17:(0,4.6,1.7),33:(-1.6,1.4,1.2),133:(-.9,.6,1.3),159:(-1.2,1.2,1.5),145:(-1.2,1.3,1.5),70:(-1.8,1.4,-.6),63:(-1.4,.6,-1.0),105:(-1.2,.1,-1.3),66:(-1.0,.4,-1.3),107:(-.8,.8,-1.0),50:(.1,1.0,-.2),205:(-1.8,2.8,3.5),187:(-2.8,3.2,3.0),116:(-.6,.6,-.6)}},1.)),
        {'crown':(0,-5.2,1.5),'topL':(.2,-5.6,1.),'frontup':(0,-5.2,-.2),'sideL':(-2.2,-2,0),'side2L':(-2.,0,1),'back':(0,-2.,3.6),'occ':(0,0,1.5),'neckL':(-2.2,0,0),'nape':(0,0,.6),'under':(0,4.6,0)},
        [.50,.58,.60],(1.06,1.0,.93),.34,[((14.5,6.5,10),(4.4,6.5,9),-.42),((20,-16,15),(4.4,7,8),-.32),((15.5,-3,8),(4.6,2.2,8),.24),((10.8,-13.8,5),(6.8,1.9,8),-.30),((10.6,-5.6,4),(5,1.5,6),-.26),((0,-6,-3),(1.4,7,6),.16),((4.6,-10,5),(2.,3.,6),-.24),((0,-28,3),(9,5,9),.14)],
        OLD5B,dict(pts=[(4.4,-15.4),(8.8,-17.2),(13.6,-17.4),(17.8,-15.4),(20.6,-12.6)],dk=[.42,.39,.36],lt=[.93,.91,.87],w=1.7,seed=8,lift=.8),.16,ex)
    v,N,c,q=S_['v'],S_['N'],S_['c'],S_['q']           # the wax, kept from his first head
    for p,w in((np.array([(-11.4,-7.4),(-12.,-3.4),(-12.3,1.),(-11.8,5.8),(-12.2,9.4)]),.58),(np.array([(9.0,-7.2),(9.4,-4.),(9.1,-.4)]),.46),(np.array([(12.8,-7.4),(13.2,-5.2),(13.,-2.8)]),.38)):
        P3=S_['W'](drop(q,p,1,70));P3=v[cKDTree(v).query(P3)[1]];d,i=cKDTree(P3).query(v,distance_upper_bound=5);d=np.where(np.isfinite(d),d,99);u=np.clip(i/69.,0,1);r=w*(.75+1.0*np.clip((u-.86)/.10,0,1)+.12*np.sin(u*14));h=np.sqrt(np.clip(1-(d/r)**2,0,1));v=v+N*(h*r*.9)[:,None];k=np.clip((r*1.05-d)/.22,0,1)[:,None]*.96;c=c*(1-k)+VH.WAX*np.clip(.80+.24*h,0,1)[:,None]*k;c*=(1-.28*g2(d-r*1.35,.32))[:,None]
    S_['v'],S_['c'],S_['N']=v,c,out(v,normals(v,S_['g']));L=frame_(S_,neck=.95,ear=((1.,1.16,1.06),1.4,1.0),tuck=.8,n=1950)
    # a thin fringe low round the back
    r=region(q,LINE,([8,18,26,34,42,54],[-60,-60,-40,-9,6,14.]))*(q[:,1]>-17)*(q[:,2]>30);pt=onskin(q,S_['g'],r>1.,4000,rg);s=pt[rg.permutation(len(pt))[:120 if CLOSE else 34]];pal=np.array([[.36,.34,.32],[.58,.56,.53],[.80,.78,.75],[.95,.94,.91]])
    def fl(p,n):d=np.c_[0*p[:,0],np.full(len(p),1.),np.full(len(p),.55)];return nz(d-n*(d*n).sum(1,keepdims=True))
    return L+moved(tufts((q,S_['g'],S_['N0']),s,fl,rg.uniform(9,18,len(s)),rg.uniform(.7,1.3,len(s))*(1 if CLOSE else 1.8),rg.uniform(.6,2.,len(s)),pal,rg,(12,6) if CLOSE else (5,3),(20,16),curl=1.6,prof=(.5,1.,.8,.5,.04)),S_['W'])
OLD5B=P5.OLD5+[([(9.2,16.4),(9.8,19.4),(9.0,22.8)],.30,.9,.22),([(11.4,-3.2),(14.6,-1.4),(17.4,-3.4)],.24,.7,.18),([(15.6,4.6),(16.6,8.4),(16.2,12.4)],.26,.8,.18),([(3.0,8.2),(3.2,10.),(2.9,11.6)],.10,.4,.14),([(6.,8.8),(6.4,10.4),(6.4,11.8)],.10,.4,.12)]
BLK=np.array([[.030,.026,.030],[.085,.075,.080],[.20,.18,.185],[.52,.50,.52]])
def gus():          # the bookmaker who laughs first: big, soft, slicked down; one gold eye
    rg=np.random.default_rng(5);HL=lambda p:np.interp(np.abs(p[:,0]),[0,6,11,15,19,22],[-31.5,-31.5,-34.5,-31.,-22.,-14.])
    def ex(q,c,ax,eye):
        x,y,z=q.T;ir=np.hypot(x-EYEC[0],y-EYEC[1]);k=(np.clip((2.4-ir)/.4,0,1)*np.clip((y+12.6)/.7,0,1)*(z<12))[:,None];c=c*(1-k)+np.array([1.,.70,.14])*(1.0-.60*g2(ir-2.2,.55)-.30*g2(y+12.2,1.3)+.35*g2(np.hypot(x-10.1,y+11.5),.55)-.10*np.sin(9*np.arctan2(y-EYEC[1],x-EYEC[0])))[:,None].clip(.08,1.25)*(1-.93*np.clip((1.-ir)/.25,0,1))[:,None]*k
        r=region(q,HL);c=scalp(q,c,sst(-2.4,1.2,r)*(y<-9),BLK,k=.94);b=np.clip((y-np.interp(ax,[0,7,14,20],[9,10,9,-2]))/7,0,1)*np.clip((30-z)/6,0,1)*np.clip((((x/10.6)**2+((y-13.4)/3.)**2)-1)*1.4,0,1);st=.75+.25*fbm(q,.9,91);c=c*(1-.24*(b*st)[:,None]*np.array([1.15,1.,.80]))
        return c,-.0*x
    S_=person(TT((BROAD['T'],.72),({61:(1.4,-1.6,.4),17:(0,-.6,0),1:(0,.4,-1.2),4:(0,.4,-1.),129:(.8,.4,0),33:(.2,.6,0),152:(0,.8,-.6),70:(.6,-.8,0),63:(.6,-1.,0)},1.)),{k:tuple(np.array(v)*.8) for k,v in BROAD['K'].items()},[.24,.15,.07],(1.05,.955,.90),0.,
        [((15,3.2,8),(5.2,4.6,9),.14),((12.4,8.6,7),(3.,5.4,8),-.26),((10.8,-13.8,5),(6.4,1.6,8),-.14),((10.6,-6.,4),(4.8,1.5,6),-.22),((0,24.5,6),(9,2.2,9),-.34),((0,-26,3),(10,6,9),.12),((0,3,-6),(3.4,3,5),.16)],
        [([(8.2,4.2),(11.6,7.4),(13.8,11.6),(14.,15.4)],.62,1.2,.34),([(17.6,-10.),(20.,-11.),(21.8,-12.4)],.10,.42,.18),([(17.8,-8.8),(20.4,-8.4),(22.4,-8.4)],.10,.42,.18),([(6.2,-7.2),(9.8,-4.4),(14.2,-4.8),(17,-7.4)],.42,.8,.22),([(-12,-22.6),(0,-23.8),(12,-22.6)],.10,.6,.10),([(3,22.6),(8,22.4),(13,19.6)],.34,1.2,.20),([(4,27.6),(9.5,26.6),(15,22.6)],.40,1.3,.22)],
        dict(pts=[(4.6,-16.2),(9,-18.6),(13.8,-19.6),(18.,-17.6),(20.8,-14.6)],dk=[.03,.025,.03],lt=[.22,.19,.18],w=1.75,seed=4,lift=.6),.34,ex)
    q=S_['q'];L=frame_(S_,neck=1.12,ear=((1.12,1.1,1.05),1.4,-.2),tuck=2.2)
    fl0=back(-11.,.35);fl=lambda p,n:fl0(p,n);pal=BLK
    L+=mane(S_,rg,pal,fl,HL,None,.55,(7.4,3.6,(24,34)),(6.0,6.8,2.9,(32,46)),((38,52),3.1,3.6),(60,16),.35,flat=.5)
    m=np.array([(s*rg.uniform(.6,10.),0.) for s in(1,-1) for _ in range(80 if CLOSE else 60)]);m[:,1]=9.2+.24*np.abs(m[:,0])-.012*m[:,0]**2+rg.uniform(-.55,.55,len(m));m=onface(q,m)
    def fm(p,n):d=np.c_[np.sign(p[:,0]),.34-.055*np.abs(p[:,0]),.06+.02*np.abs(p[:,0])];return nz(d-n*(d*n).sum(1,keepdims=True))
    M=tufts((q,S_['g'],S_['N0']),m,fm,rg.uniform(3.4,5.,len(m)),rg.uniform(.42,.62,len(m)),rg.uniform(.35,.8,len(m)),pal,rg,(4,3),(14,12),curl=.12,flat=.75,prof=(.6,1.,.95,.5,.06))
    return L+moved([shell([e for e in M if np.sign(e['v'][:,0].mean())==s],1500 if CLOSE else 110,.42 if CLOSE else .55) for s in(1,-1)],S_['W'])
def smoother(q,c,A,w,it=10):
    for _ in range(it):c=c*(1-w)+(A@c)*w
    return c
def ines():         # Lady Calder: long neck, high bones, half a porcelain mask that nothing holds on
    rg=np.random.default_rng(9);PA=np.array([[.035,.026,.034],[.10,.072,.085],[.235,.17,.19],[.50,.40,.43]]);HL=lambda p:np.interp(np.abs(p[:,0]),[0,4,9,14,18.5,22],[-32.5,-34.5,-35.,-31.,-22.,-12.])
    def ex(q,c,ax,eye):
        x,y,z=q.T;w=(.8*(~eye)*(z<30)*np.clip((y+14)/4,0,1)*np.clip((((x/9.6)**2+((y-13.4)/3.4)**2)-1)*2,0,1))[:,None];g=S0[1];c=smoother(q,c,adj(g,len(q)),w,26)
        lm=np.exp(-((x/8.6)**2+((y-13.5-.012*x*x)/2.45)**2)**2.2)*(z<9)*(1-.0*x);ln=g2(y-13.3-.006*x*x,.42)*(ax<8.6);hi_=g2(y-15.2,.7)*g2(x,3.4);cl=np.array([.50,.045,.085])*(1-.55*ln[:,None])*(1+.5*hi_[:,None]);c=c*(1-.88*lm[:,None])+cl*.88*lm[:,None]
        r=region(q,HL);c=scalp(q,c,sst(-1.6,1.4,r)*(y<-8),PA,k=.92);bk=np.exp(-(((ax-10.8)/7.6)**2+((y+10.6)/4.4)**2)**2)*(z<20);c=c*(1-.45*bk[:,None]*(~eye[:,None]));d=.30*np.exp(-((x/7.6)**2+((y-14.8)/1.7)**2)**2)*(z<9);bm=np.linalg.norm(q-q[np.argmin(((q-[8.6,18.6,3])**2).sum(1))],axis=1);c=c*(1-.8*np.clip((.75-bm)/.2,0,1))[:,None];return c,d
    global S0;S0=keep([.40,.33,.55]);S_=person(TT((FEM['T'],.85),({50:(1.4,-.8,-1.6),116:(1.2,-.6,-1.),152:(0,-.4,.2),199:(0,-.4,0),175:(0,-.6,0),205:(.3,0,.5),187:(.4,0,.2),136:(1.2,.4,0),172:(1.4,.4,0),150:(1.,0,0),1:(0,-.2,-.4),4:(0,-.2,-.6),61:(.6,-.2,0),17:(0,.4,-.8),0:(0,.2,-.6)},1.)),{'neckL':(-2.4,0,0),'crown':(0,-1.8,0),'sideL':(-.8,0,0)},[.46,.38,.62],(1.045,.985,.975),.16,
        [((15.2,-2.6,8),(4.6,2.4,8),.26),((14.2,5.6,9),(4.,5.4,9),-.24),((0,17.4,3),(4.6,1.1,6),-.18),((0,24,4),(5,2.6,6),.14),((0,-4,-3),(1.2,6,6),.22),((0,-27,3),(9,5,8),.14)],[([(8.4,4.6),(10.4,8.),(11.2,11.6)],.10,1.0,.10)],
        dict(pts=[(4.8,-16.6),(9.4,-19.4),(14.,-20.6),(18.2,-18.6),(21.,-15.)],dk=[.05,.035,.045],lt=[.20,.15,.17],w=.95,seed=3,lift=.25),.16,ex,.35)
    q=S_['q'];L=frame_(S_,neck=.95,ear=((.9,.92,.95),.2,-.4),tuck=1.6,nshade=lambda v,c:c*(1-0*c)+.0)
    B=np.array([0,-31,60.])
    def up(p,n):d=nz(B-p)*[1,1,1.]+np.c_[0*p[:,0],-.35*np.clip((p[:,1]+30)/20,0,1),0*p[:,0]];return nz(d-n*(d*n).sum(1,keepdims=True))
    SD=([8,13,17,21,25,34,40,46,54],[-34,-26,-15,-9.,-12.,-13.,-3,9,14.]);L+=mane(S_,rg,PA,up,HL,SD,.75,(7.6,3.4,(24,34)),(5.6,6.4,2.5,(34,50)),((44,58),3.0,4.6),(50,12),.45,flat=.55)
    T=[]                                             # the bun: thick locks wound round one another, and two that got loose
    for k in range(9):
        a=np.linspace(0,4.6,24)+rg.uniform(0,6.3);tl=rg.uniform(-.7,.7,2);R=rg.uniform(7.,10.5);p=np.c_[R*np.cos(a),R*.92*np.sin(a),rg.uniform(-3,5)+tl[0]*R*.35*np.cos(a)+tl[1]*R*.35*np.sin(a)]*[1,1,1]+B+[0,-1,5];T.append(lock_(p,4.0*rg.uniform(.75,1.15),PA,rg,(18,10) if CLOSE else (9,4)))
    W=S_['W']
    for s,(x0,z0),Ln in((1,(20.4,15),1.),(-1,(20.8,17),.72)):
        t=np.linspace(0,1,24);p=np.c_[s*(x0+1.8*np.sin(t*9)*t**.5+1.4*t),-19+46*Ln*t,z0-6*np.sin(t*2.6)+1.6*np.cos(t*9)*t];T.append(lock_(p,1.7,PA,rg,(24,8) if CLOSE else (12,3),prof=(.6,1,.9,.7,.05)))
    return L+moved(T,W)+ines_mask(W)
def lock_(p,w,pal,rg,lo=(12,5),hi=(60,40),prof=(.55,1.,1.,.9,.5),flat=.7):
    pr=lambda t:np.interp(t,[0,.15,.45,.78,1],prof);ph=rg.uniform(0,6.28)
    def mk(nl,na,rid):c=rs_path(p,nl);tt=np.linspace(0,1,nl);T,U=frame(c);return tube(c,T,U,w*pr(tt),w*flat*pr(tt),na,rid,ph,1.4,.9)
    hv,hf,(ht,ha)=mk(*hi,.07);lv,lf,_=mk(*lo,0.);st=sum(am*np.cos(fr*ha+ph*(k+1)+1.6*ht*(1+.2*k)) for k,(fr,am) in enumerate(((4,.4),(9,.36),(15,.32))));N=normals(hv,hf);tp=-N[:,1];l=(1.05+.8*np.sign(st)*np.abs(st)**.75*.7+.8*np.clip(tp,0,1)*g2(((ht*3)%1)-.5,.24)-.6*np.clip(-tp,0,1)).clip(0,2.999);i=l.astype(int);u=(l-i)[:,None];return E('hair',hv,hf,N,pal[i]*(1-u)+pal[i+1]*u,0,(lv,lf))
def ines_mask(W):
    low=lambda X:1.6+.030*X*X*(np.abs(X)<9)+np.where(np.abs(X)<9,0,2.43-.18*(np.abs(X)-9)*2.2);h=.42
    m=shell_mask('dfd6c8',lambda AX,X,Y,Z:np.minimum(np.minimum(np.hypot((AX-10.9)/6.6,(Y+10.5+.10*(AX-10.9))/2.9)*2.9-2.9,Y+25.5+.32*AX-9*np.exp(-((AX-15)/6.)**2)),-(Y-low(X))),z1=17,c=(0,-6,28.),r=(25.4,34.,37.4),th=1.0,h=h,n=5000 if CLOSE else 760,rough=.26,W=None,
        extra=lambda AX,X,Y,Z,o:np.maximum(np.maximum(np.abs(np.hypot((AX-10.9)/7.6,(Y+10.5+.10*(AX-10.9))/3.9)*3.9-3.9)-.34,np.abs(o)-1.7),Z-15))
    v=m['v'];x,y,z=v.T;ax=np.abs(x);c=m['c'];r=np.hypot((ax-10.9)/7.6,(y+10.5+.10*(ax-10.9))/3.9);gold=np.clip(1-np.abs(r-1)/.13,0,1);sc=np.clip(1-np.abs(np.hypot(ax-17.4,y+17.5)-(2.2+.9*np.arctan2(y+17.5,ax-17.4)/3.14))/.42,0,1)*(y<-13);sc=np.maximum(sc,np.clip(1-np.abs(ax-1.1-.5*np.sin(y*.9))/.35,0,1)*(y<-15));gold=np.maximum(gold,sc);cr=np.zeros(len(v))
    for pts in(((-6,-24),(-8,-20),(-7,-17.5),(-9.4,-15)),((13.5,-3),(16,-5.4),(17.6,-4.6),(20,-7))):
        P_=np.array(pts,float);t=np.linspace(0,1,len(P_));tt=np.linspace(0,1,60);L_=np.c_[np.interp(tt,t,P_[:,0]),np.interp(tt,t,P_[:,1])];cr=np.maximum(cr,np.clip(1-cKDTree(L_).query(v[:,:2])[0]/.24,0,1))
    c=c*(1-gold[:,None])+np.array([.80,.58,.22])*(.8+.3*fbm(v,3,5))[:,None]*gold[:,None];c=c*(1-.75*cr[:,None]);c=c*(1-.18*np.clip((ax-14)/8,0,1))[:,None];m['c']=np.clip(c,0,.97);m['v']=W(v);m['N']=out(m['v'],normals(m['v'],m['f']));return [m]
def ines_collar():
    """a stand-up collar, open at the front, so her neck sits in something"""
    ax,X,Y,Z,P=P3((-62,26,-40),(62,96,92),1.);a=np.arctan2(X,-(Z-40));u=np.clip((92-Y)/62,0,1);R=33+17*u+1.0*np.sin(a*14)*u;r=np.hypot(X,(Z-40)*.92);d=np.maximum(np.abs(r-R)*.85-.9,np.maximum(np.abs(Y-62+8*np.cos(a)*1.)-30,(.62+.42*u)*20-np.abs(a)*20));e=gear(d,ax,1.,C_('2a1b3c'),2600 if CLOSE else 420,W=near(['neck_01','spine_03']),seed=52,rough=.8);v=e['v'];top=np.clip((40-v[:,1])/3,0,1);e['c']=np.clip(e['c']*(1-top[:,None])+C_('b98f3e')*top[:,None],0,.95);return [e]
def hollis():       # Mother Hollis: soft, tired, kind until you look twice; grey hair coming out of the hood
    rg=np.random.default_rng(21);PA=np.array([[.22,.20,.18],[.42,.39,.35],[.66,.63,.57],[.88,.86,.80]]);HL=lambda p:np.interp(np.abs(p[:,0]),[0,4,9,14,18.5,22],[-31.5,-32.,-31.,-27.,-19.,-10.])
    def ex(q,c,ax,eye):
        x,y,z=q.T;w=(.7*(~eye)*(z<30)*np.clip((y-8)/4,0,1))[:,None];c=smoother(q,c,adj(S1[1],len(q)),w,8);r=region(q,HL);c=scalp(q,c,sst(-1.6,1.4,r)*(y<-8),PA,k=.9)
        lip=np.exp(-((x/8.4)**2+((y-13.4)/2.3)**2)**2)*(z<9);c=c*(1-.55*lip[:,None]*np.array([.10,.50,.42]));wr=np.sin(x*3.4+.6*np.sin(y))*np.exp(-((y-9.9)/1.7)**2)*(ax<8)*(z<9)+np.sin(x*3.+1)*np.exp(-((y-17.2)/1.5)**2)*(ax<7)*(z<9);c=c*(1-.13*np.clip(wr,0,1))[:,None];cn=np.clip(np.sin((ax-16)*1.5+(y-4)*.9+fbm(q,5,8)*2.),0,1)*np.exp(-(((ax-16.5)/4.)**2+((y-5)/7.)**2))*(z<22);c=c*(1-.12*cn)[:,None];return c,-.12*np.clip(wr,0,1)-.10*cn
    global S1;S1=keep([.5,.5,.3]);S_=person(TT((FEM['T'],.80),({152:(0,.6,-1.2),199:(0,.4,-.8),1:(0,2.0,.2),4:(0,2.2,0),5:(0,1.2,.4),2:(0,1.4,.4),129:(.2,.4,0),64:(.2,.4,0),48:(.2,.3,0),205:(1.6,1.6,-1.2),187:(1.8,1.8,-.8),172:(1.6,1.2,0),136:(1.8,1.2,0),61:(-.6,.8,.6),33:(.2,1.4,.6),159:(0,1.0,.4),145:(0,.6,.2),70:(.4,1.6,0),0:(0,.4,.1),17:(0,.2,.0)},1.)),{'neckL':(-2.,0,0)},[.42,.44,.22],(1.02,.965,.90),.26,
        [((14.5,5.5,9),(4.4,5.,9),-.20),((15,-1.8,8),(4.8,2.6,8),.16),((10.8,-13.6,5),(6.8,1.8,8),-.24),((10.6,-5.4,4),(5.2,1.7,6),-.32),((0,-26,3),(10,5,9),.10),((9.6,16,6),(2.4,4,6),-.22)],
        OLD5B+[([(6.6,-3.6),(10.8,-.6),(15.6,-1.4)],.40,.9,.22),([(9.6,14.6),(10.8,18.4),(10.2,22.4)],.36,1.0,.26),([(14.4,8),(15.8,13),(14.6,17.4)],.34,1.2,.20)],dict(pts=[(4.8,-14.8),(9,-16.),(13.8,-16.),(18,-14.),(20.4,-11.8)],dk=[.40,.37,.33],lt=[.84,.81,.75],w=1.15,seed=6,lift=.4),.30,ex)
    L=frame_(S_,neck=.92,ears=False);fz=S_['q'];fl0=back(1.5,.9)
    def fl(p,n):s=np.sign(p[:,0]-1.5);d=np.c_[s*(.9-.5*np.clip((p[:,1]+30)/16,0,1)),.35+1.0*np.clip((p[:,1]+32)/14,0,1),.25*np.ones(len(p))];return nz(d-n*(d*n).sum(1,keepdims=True))
    SD=([8,13,17,21,25,40,45,54],[-32,-24,-12,-4.,-2.,-4.,4,15.]);L+=mane(S_,rg,PA,fl,HL,SD,.6,None,None,((15,22),1.9,1.1),None,1.0,capn=160,fx=np.linspace(-9.5,9.5,17))
    q=S_['q'];T=[]
    for s,x0,y0,ln in((1,13.6,-26,33),(-1,14.4,-25,42),(1,15.4,-20,22),(-1,11.6,-28,24),(-1,15.4,-18,34)):
        t=np.linspace(0,1,24);p=np.c_[s*(x0+2.6*np.sin(np.pi*t)+1.1*np.sin(t*8+x0)*t),y0+ln*t,4+1.4*np.cos(t*5+x0)-4.*np.sin(np.pi*t)*.6];T.append(lock_(p,1.15,PA,rg,(20,8) if CLOSE else (8,3),prof=(.6,1,.85,.5,.04)))
    h=hood('4f452c',n=6500 if CLOSE else 1150);return L+moved(T,S_['W'])+[h]
RUST=np.array([[.16,.045,.018],[.38,.125,.040],[.70,.285,.085],[.97,.58,.24]])
def furfur():       # Furfur Kemp: starved, jug-eared, hair he cut himself, and a smile with too many teeth in it
    rg=np.random.default_rng(31);HL=lambda p:np.interp(p[:,0],[-22,-18,-13,-8,-3,3,8,13,18,22],[-13,-23,-31,-29.5,-33,-29,-33.5,-31,-24,-13.])
    def ex(q,c,ax,eye):
        x,y,z=q.T;r=region(q,HL);c=scalp(q,c,sst(-1.4,1.8,r)*(y<-9),RUST,k=.9);fk=np.zeros(len(q));pk=np.where((z<20)&(y>-7)&(y<8)&(ax>3))[0]
        for p in q[rg.choice(pk,70)]:fk=np.maximum(fk,np.clip(1.25-np.linalg.norm(q-p,axis=1)/rg.uniform(.25,.55),0,1)*rg.uniform(.35,.8))
        c=c*(1-.5*fk[:,None]*np.array([.35,.75,.95]));y0=13.6-.026*x*x;hw=13.;u=np.clip(1-(x/hw)**2,0,1);op=2.7*u**.55;ins=np.clip((op-np.abs(y-y0))/.28,0,1)*(z<16)*(ax<hw);tw=2.25*(1-.012*ax**1.25);t_=np.abs(((x+.4)/tw)%1-.5);gap=np.clip((t_-.40)/.05,0,1);mid=np.clip(1-np.abs(y-y0-.15*np.sin(x*1.4))/.26,0,1);tc=np.array([.90,.84,.64])*(1-.30*np.clip(np.abs(y-y0)/np.maximum(op,.1),0,1)[:,None])*(1-.28*np.clip((ax-6)/7,0,1))[:,None];tc=tc*(1-.82*np.maximum(gap,mid)[:,None]);rim_=g2(np.abs(y-y0)-op-.35,.5)*(ax<hw+1)*(z<16);c=c*(1-.55*rim_[:,None]*np.array([.35,1.,1.]));c=c*(1-ins[:,None])+tc*ins[:,None]
        d=ins*(.30-.8*np.maximum(gap,mid))+.55*rim_-.5*g2(np.hypot(ax-13.6,y-(13.6-.026*13.6**2)),1.6)*(z<18);return c,d
    S_=person(TT((LONG['T'],.95),({61:(3.4,-2.6,.8),187:(-.6,-1.2,.6),205:(.2,-1.6,-.8),50:(1.6,-1.2,-1.8),116:(1.4,-.8,-1.),33:(.6,-.4,0),159:(0,-1.2,0),145:(0,.9,0),70:(.6,-3.,0),63:(.4,-3.,0),105:(0,-1.6,-.6),107:(0,1.4,-1.4),66:(0,-.2,-1.),152:(0,.8,-1.8)},1.)),LONG['K'],[.92,.50,.08],(1.09,.955,.86),.0,
        [((14.6,6.,9),(3.6,5.4,9),-.44),((20,-15,14),(4,6,7),-.30),((14.8,-2.8,8),(4.4,2.2,8),.24),((10.8,-13.6,5),(6.8,2.2,8),-.30),((10.6,-5.6,4),(5.4,1.9,6),-.40),((0,-5,-3),(1.4,8,6),.18)],
        [([(8.8,3.4),(13.4,6.),(16.4,10.),(16.8,14.6)],.70,1.0,.42),([(17.6,-10.),(20.4,-11.8),(22.4,-13.8)],.14,.45,.24),([(17.9,-9.),(20.8,-9.),(22.8,-9.2)],.14,.45,.24),([(17.6,-8.),(20.,-6.6),(22,-5.)],.14,.45,.24),([(6.2,-7.2),(9.8,-4.2),(14.2,-4.6),(17,-7.4)],.34,.6,.28),([(1.8,-19.8),(1.4,-17),(2.4,-14.6)],.26,.5,.26),([(-13.5,-24.4),(-6,-26.4),(0,-25.2),(6,-26.6),(13.5,-24.4)],.18,.6,.20),([(-12,-28.4),(-4,-30.),(3,-29.),(12,-28.6)],.14,.6,.15),([(5,24.4),(8,25.6),(11,24.4)],.2,.8,.16)],
        dict(pts=[(4.2,-16.4),(8.4,-20.),(13.4,-22.4),(18.2,-21.),(21.6,-16.8)],dk=[.24,.07,.025],lt=[.92,.46,.16],w=2.0,seed=9,lift=1.0),.36,ex)
    q=S_['q'];L=frame_(S_,neck=.94,ear=((1.2,1.3,1.15),1.2,2.6),tuck=1.5)
    def wild(p,n):
        s=np.sign(p[:,0]);h=np.clip((-p[:,1]-14)/18,0,1);d=np.c_[s*(.65-.2*h)+.5*np.sin(p[:,2]*.55+p[:,1]*.4),-1.0*h+.10+.4*np.sin(p[:,0]*.5+1),.50+.35*np.cos(p[:,0]*.7)];return nz(d-n*(d*n).sum(1,keepdims=True)*.45)
    stick=lambda t,a:np.c_[0*t,-(2.+a%4*1.1)*t**2.2,0*t]
    return L+mane(S_,rg,RUST,wild,HL,([8,13,17,21,25,40,45,54],[-34,-26,-17,-15.,-16.,-15.,2,10.]),1.25,(7.6,3.6,(14,22)),(6.4,7.4,3.1,(16,30)),((16,30),3.4,5.4),(90,22),1.5,bendf=stick)
def rook():         # the foreman. the iron has been on so long the straps have worn grooves
    rg=np.random.default_rng(41)
    def ex(q,c,ax,eye):
        x,y,z=q.T;r=region(q);h=sst(-3.,3.5,r)*sst(6,-10,y)*sst(4,16,z)*(.55+.30*fbm(q,.8,95)+.10*fbm(q,5,96));c=c*(1-.62*np.clip(h,0,1)[:,None])+np.array([.17,.145,.13])*.62*np.clip(h,0,1)[:,None];d=np.zeros(len(q))
        for pts in(((-13,-34,20),(-9,-38,28),(-10,-39,38)),((14,-30,20),(17,-29,30),(15,-34,40)),((21,-8,30),(23,-2,34),(22,5,38))):
            P_=np.array(pts,float);tt=np.linspace(0,1,50);t=np.linspace(0,1,3);Lk=np.stack([np.interp(tt,t,P_[:,k]) for k in range(3)],1);Lk=q[cKDTree(q).query(Lk)[1]];e=cKDTree(Lk).query(q)[0];s=g2(e,.6);c=c*(1-.6*s[:,None])+np.array([.72,.42,.36])*.6*s[:,None];d-=.35*g2(e,.45)-.18*g2(e-1.1,.5)
        dirt=np.clip(.35+fbm(q,7,77),0,1)*np.clip((y-4)/10,0,1);c=c*(1-.35*dirt[:,None]);return c,d
    S_=person(TT((BROAD['T'],.9),({152:(0,1.6,-1.2),1:(0,-1,5.5),4:(0,-1,5.),5:(0,0,4.),195:(0,0,2.6),197:(0,0,1.4),2:(0,0,2.4),64:(0,0,1.4),129:(0,0,1.)},1.)),BROAD['K'],[.30,.34,.36],(.98,.87,.79),.14,[((10.8,-10.6,3),(8.5,5.5,9),-.45)],P5.OLD5,None,.10,ex);W=S_['W']
    L=frame_(S_,neck=1.24,ear=((1.15,1.05,1.),.6,-.6),tuck=.4);return L+rook_mask()
def rook_mask():
    n=lambda a,b:a if CLOSE else b
    bars=lambda AX,X,Y,Z:np.minimum(np.maximum(np.abs(AX-10.6)-6.2,np.abs(Y+9.6+.10*(AX-10.6))-1.55),np.maximum(np.minimum(np.minimum(np.abs(AX-2.6)-.95,np.abs(AX-6.9)-.95),np.abs(AX-11.2)-.95),np.abs(Y-12.5)-(5.6-.18*AX)))
    dent=[(-13,-22,7.,1.5),(9,2,6.,1.1),(-17,4,5.,1.2),(15,-26,5.,1.),(4,-31,5.,.8)]
    def ex(AX,X,Y,Z,o):
        ng=np.maximum(np.maximum(np.hypot(X/5.6,(Y+1.)/10.)*5.6-5.6+.30*(Y<4)*(4-Y)*.5,-(Z+14)),Z+3)
        k=sum(a*np.exp(-(((X-x)/r)**2+((Y-y)/r)**2)) for x,y,r,a in dent)*(Z<20);rib=lambda a,w,h:np.maximum(np.maximum(np.abs(a)-w,np.abs(o+k)-h),Z-22);d=rib(X,2.0,3.2);d=np.minimum(d,rib(Y+22.5-.02*X*X,2.2,3.0));d=np.minimum(d,np.maximum(rib(Y+13.6+.10*(AX-10.6),1.1,3.1),2.5-AX));d=np.minimum(d,np.maximum(np.maximum(np.abs(np.hypot(X/29.5,(Y+4)/37.)*33-31.6)-1.5,np.abs(o)-2.9),Z-23))
        for a,b in((0,-32),(0,-27),(0,-17.5),(0,-3),(6,-22),(12.,-20),(18.,-16.5),(16.6,8),(12,20),(21.,-4),(5,24)):
            for s in((1,) if a==0 else(1,-1)):zc=30.4-40.*np.sqrt(np.clip(1-(a/29.5)**2-((b+4)/37.)**2,0,1));d=np.minimum(d,np.sqrt((X-s*a)**2+(Y-b)**2+(Z-zc+(2.6 if a==0 or b in(-22,-20,-16.5) else 1.6))**2)-1.55)
        return smin(d,ng,2.)
    m=shell_mask('5d6066',bars,z1=24,r=(29.5,37,40.),c=(0,-4,30.4),th=1.8,extra=ex,h=.5,n=n(9000,1500),rough=.38);v=m['v'];x,y,z=v.T;c=m['c'];rust=np.clip(fbm(v,9,61)*.9+.30*np.clip((y-4)/16,0,1)+.05,0,1)*np.clip(.55+.5*fbm(v,2.2,62)+.25*fbm(v,.9,64),0,1);run=np.clip(1-np.abs(((np.abs(x)-10.6)/2.2))**2,0,1)*np.clip((y+8)/3,0,1)*np.clip((8-y)/9,0,1)*(z<16)*(.5+.5*np.sin(x*5));rust=np.maximum(rust,.65*run);c=c*(1-.8*rust[:,None])+np.array([.36,.17,.075])*(.8+.5*fbm(v,1.6,63))[:,None]*.8*rust[:,None]
    r=np.random.default_rng(3)
    for _ in range(26):p=v[r.integers(len(v))];d=nz(r.normal(size=3)*[1,1,.2]);q_=v-p;t=np.clip(q_@d,-r.uniform(1.5,5),r.uniform(1.5,5));e=np.linalg.norm(q_-t[:,None]*d,axis=1);k=np.clip(1-e/.22,0,1)[:,None]*.6;c=c*(1-k)+np.array([.78,.80,.84])*k
    m['c']=np.clip(c,0,.95);ax,X,Y,Z,P=P3((-42,-30,14),(42,18,80),.8);R=np.abs(np.hypot(X/30.6,(Z-30)/41.6)*34-33.)-1.2;st=np.maximum(R,np.maximum(np.abs(Y+15+(Z-20)*.05)-3.,20-Z));st=np.minimum(st,np.maximum(R,np.maximum(np.abs(Y-6+(Z-20)*.10)-2.6,20-Z)));bk=np.maximum(np.maximum(np.abs(np.abs(X)-29)-3.2,np.minimum(np.abs(Y+15.5)-4.6,np.abs(Y-5)-4.2)),np.maximum(np.abs(Z-27)-3.4,-(R-1.6)*0-9));return [m,gear(st,ax,.8,C_('38281d'),n(1800,260),seed=41)]
WHO5=dict(price=(price,lambda:PB_suit()),vesper=(vesper,lambda:vsuit(CLOSE)),gus=(gus,lambda:body_('gus')),ines=(ines,lambda:body_('ines')),hollis=(hollis,lambda:body_('hollis')),furfur=(furfur,lambda:body_('furfur')),rook=(rook,lambda:body_('rook')))
def body_(k):
    """the clothes from cast.py, without its head"""
    hold=CA.headof;cut_={'n':0};CA.headof=lambda *a,**b:([],lambda P:np.asarray(P,float));fs_=(CA.shell_mask,CA.gear,CA.hood);kill=E('x',np.zeros((3,3)),np.array([[0,1,2]]),np.zeros((3,3)),np.zeros((3,3)),1);kill['drop']=1
    CA.shell_mask=lambda *a,**b:dict(kill,v=np.zeros((3,3)),N=np.zeros((3,3)),c=np.zeros((3,3)),f=np.array([[0,1,2]]));CA.hood=lambda *a,**b:dict(kill)
    try:L=CA.WHO[k]()
    finally:CA.headof=hold;CA.shell_mask,CA.gear,CA.hood=fs_
    return [e for e in L if not e.get('drop') and not(e['k']=='robe' and e['v'][:,1].mean()<30)]
def PB_suit():return suit(CLOSE)
def whole(k,close):
    global CLOSE;CLOSE=close;h,b=WHO5[k];L=b()+h()
    for e in L:e['proj']=False
    return L
def cat_(ims,p,w=1500):o=Image.fromarray((np.hstack(ims)*255).clip(0,255).astype(np.uint8));o.thumbnail((w,w));o.save(p)
if __name__=='__main__':
    j=sys.argv[1]
    if j=='look':
        CLOSE=True
        for k in sys.argv[2:]:
            L=WHO5[k][0]();A=[[e['v'],e['f'],e['N'],0] for e in L];g=[e['c'] for e in L];cat_([render(A,g,y,(640,700),8.2,390,.40) for y in(0,-32,-90)],'/home/user/art/out/fk_%s.jpg'%k);print(k,P5.tris(L),flush=True)
    else:cl=j=='close';bake('n_'+sys.argv[2]+('_c' if cl else ''),whole(sys.argv[2],cl),2048 if cl else 1024)

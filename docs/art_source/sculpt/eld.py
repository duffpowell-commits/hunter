"""parts of the demon: sinew ribbons, feathers, eyes, mouths, gold arcs. units: 1 px of Vig's sheet, x = his left, y down, -z = front"""
from kit import *
DK,MD,LT,BZ=np.array([.070,.052,.056]),np.array([.192,.150,.166]),np.array([.325,.258,.268]),np.array([.66,.475,.365])
def ramp(l,p=(DK,MD,LT,BZ)):
    p=np.array(p);l=np.clip(l,0,len(p)-1.001);i=l.astype(int);u=(l-i)[:,None];return p[i]*(1-u)+p[i+1]*u
def ribbon(path,W,H,bones,up=None,hi=(70,30),lo=(12,5),seed=0,eyes=(),tone=0.,flat=.7,soft=0.,k='sinew',tw=0.,edge=1.,pw=5.):
    """flat-sided sinew with a raised spine and bright edges; path pts, W/H radii along it; eyes = [(t,size)]"""
    rg=np.random.default_rng(seed+1);p=np.array(path,float);nl=hi[0];c=rs_path(p,nl);t=np.linspace(0,1,nl);w=PI(np.linspace(0,1,len(W)),W)(t);h=PI(np.linspace(0,1,len(H)),H)(t);T,U=frame(c,up)
    if tw:S=np.cross(T,U);a=(tw*t)[:,None];U=U*np.cos(a)+S*np.sin(a)
    v,f,(q,a)=tube(c,T,U,w,h,hi[1],0,0,0,flat);n0=normals(v,f);s_=np.sin(a);x=np.cos(a);L=np.linalg.norm(np.diff(p,axis=0),axis=1).sum();ph=rg.uniform(0,6.28)
    rel=.13*np.cos(7*a+ph+3*q)+.10*np.cos(13*a+ph*2+5*q);rel+=.26*np.exp(-(x/.16)**2)*(s_>0);v=v+n0*(rel*np.repeat(np.minimum(w,h),hi[1]))[:,None];N=normals(v,f)
    st=.5*np.cos(7*a+ph+3*q)+.4*np.cos(17*a+ph*3+6*q)+.30*fbm(np.c_[a*2.2,q*L*.05,0*a],1.2,seed+3)+.45*np.exp(-(np.abs(((q*L/34+np.abs(x)*.8+ph)%1)-.5)/.05)**2)*np.clip((np.abs(x)-.15)*3,0,1)*(s_>0);l=.90+tone+.50*st+.40*s_+1.7*edge*np.exp(-((np.abs(x)-.98)/.10)**2)*(s_>-.35)+1.0*np.exp(-(x/.075)**2)*(s_>0)*edge-.5*np.exp(-((np.abs(x)-.78)/.10)**2)+.30*fbm(v,22,seed);col=ramp(l);hue=rg.uniform(-1,1);col=col*np.array([1+.07*hue,1,1-.08*hue])
    c2=rs_path(p,lo[0]);t2=np.linspace(0,1,lo[0]);T2,_=frame(c2,up);U2=np.stack([np.interp(t2,t,U[:,i]) for i in range(3)],1);U2=nz(U2-T2*(U2*T2).sum(1,keepdims=True));lv,lf,_=tube(c2,T2,U2,PI(np.linspace(0,1,len(W)),W)(t2),PI(np.linspace(0,1,len(H)),H)(t2),lo[1],0,0,0,flat)
    w_=near(bones,pw) if isinstance(bones,(list,tuple)) else bones;o=[E(k,v,f,N,col,0,(lv,lf),W=w_,proj=False,rough=.70,soft=soft,scale=.9)]
    for te,sz in eyes:
        i=int(te*(nl-1));o+=eye(c[i]+U[i]*h[i]*.80,U[i],T[i],abs(sz),abs(sz)*.62,w_,seed+i,sz<0)
    return o
def rigid(pt,bones,p=4.):
    """the whole piece rides on the weights of its root"""
    g=near(bones,p)
    def W(X,J):return np.repeat(g(M(np.array(pt,float)[None]),J),len(X),0)
    return W
def feather(root,d,L,w,W,up,bend=0.,seed=0,lo=(5,4),tone=0.,curl=0.,sharp=0):
    """one blade: spine, slanting barbs, torn tip"""
    rg=np.random.default_rng(seed+7);d=nz(np.array(d,float));up=np.array(up,float);up=nz(up-d*(up@d));s=np.cross(d,up);t=np.linspace(0,1,40);b=bend*L
    P=lambda t:np.array(root,float)+d*(L*t)[:,None]+s*(b*t**2)[:,None]-up*(curl*L*t**2)[:,None]
    wd=lambda t:w*(np.interp(t,[0,.06,.25,.45,.65,.85,1],[.22,.5,.95,1.,.74,.36,.02]) if sharp else np.interp(t,[0,.06,.25,.55,.80,.93,1],[.18,.42,.90,1.,.72,.34,.02]));c=P(t);T,U=frame(c,up);v,f,(q,a)=tube(c,T,U,wd(t),wd(t)*.10+.35,28,0,0,0,1.);x=np.cos(a)
    notch=np.clip(np.sin(q*rg.uniform(20,28)+rg.uniform(0,6)-np.abs(x)*3)*1.6-.55,0,1)*np.clip((np.abs(x)-.55)/.4,0,1)*(q>.2);cc=np.repeat(c,28,0);v=cc+(v-cc)*(1-.34*notch)[:,None];N=normals(v,f)
    barb=np.sin((q*L/w*3.0-np.abs(x)*2.6)*2.3+seed);l=.92+tone+.46*barb*np.clip(np.abs(x)*2,0,1)-.55*q*(1-.4*np.abs(x))+1.5*np.exp(-(x/.075)**2)*(1-.5*q)+.85*np.exp(-((np.abs(x)-1)/.085)**2)*(q>.1)+.12*fbm(v,30,seed);col=ramp(l,(DK*.85,MD*np.array([.90,.93,1.06]),LT*np.array([.88,.93,1.04]),BZ))
    t2=np.linspace(0,1,lo[0]);c2=P(t2);T2,U2=frame(c2,up);lv,lf,_=tube(c2,T2,U2,wd(t2)*1.04+.05,wd(t2)*.12+.45,lo[1],0,0,0,1.)
    return [E('feather',v,f,N,col,0,(lv,lf),W=W,proj=False,rough=.9,soft=0.,scale=.62,aomin=.25,sig=.8)]
def eye(c,n,ax,a,b,W,seed=0,glowing=False,lo=8):
    """almond eye with lids: a half length, b half height"""
    n=nz(np.array(n,float));ax=np.array(ax,float);ax=nz(ax-n*(ax@n));s=np.cross(n,ax);rr=np.linspace(0,1,22);th=np.linspace(0,2*np.pi,48,endpoint=False);R,A=np.meshgrid(rr,th,indexing='ij')
    X=np.cos(A);Y=np.sin(A);sh=np.abs(Y)**.9*np.sign(Y)*(1-.34*np.abs(X)**3);px=R*X*a*1.42;py=R*sh*b*1.42
    lid=R*1.42;dome=np.sqrt(np.clip(1-(lid/1.12)**2,0,1))*b*.62;rim=np.exp(-((lid-1.12)/.13)**2)*b*.40;fall=-np.clip(lid-1.2,0,1)*b*1.1;h=np.where(lid<1.0,dome,0)+rim+fall;V=np.array(c,float)+px[...,None]*ax+py[...,None]*s+h[...,None]*n;v=V.reshape(-1,3);m=len(th);i=np.arange(21)[:,None]*m+np.arange(m)[None];j=np.arange(21)[:,None]*m+(np.arange(m)[None]+1)%m;f=np.concatenate([np.stack([i,j,i+m],-1).reshape(-1,3),np.stack([j,j+m,i+m],-1).reshape(-1,3)]);N=normals(v,f)
    if (N@n).mean()<0:f=f[:,::-1];N=-N
    rg=np.random.default_rng(seed);gx,gy=rg.uniform(-.12,.12)*a,rg.uniform(-.08,.08)*b;x=px.ravel()-gx;y=py.ravel()-gy;d=np.hypot(x,y);ri=b*.62;l=lid.ravel();up_=np.clip(-(s[1])*py.ravel()/b,-1,1)
    GI=glowing;col=np.array([.70,.585,.435])*(1-.62*np.clip(l,0,1)**3)[:,None]*(1-.28*np.clip(up_,0,1))[:,None];ir=d<ri;t=(d/ri)[:,None];fi=(.82+.18*np.sin(np.arctan2(y,x)*22))[:,None];I=(np.array([.86,.62,.27])*(1-t)+np.array([.50,.27,.09])*t)*fi;I=(np.array([1.,.80,.38])*(1-t)+np.array([1.,.46,.10])*t) if GI else I;I=np.where(t>.88,np.array([.13,.07,.05]),I);col=np.where(ir[:,None],I,col);col=np.where((d<ri*.42)[:,None],np.array([.02,.012,.015]),col);hl=np.hypot(x+ri*.36,y*np.sign(-s[1] or 1)+ri*.36)<ri*.20;col=np.where(hl[:,None],np.array([.93,.90,.84]),col)
    li=np.clip((l-.94)/.05,0,1)[:,None];lc=ramp(.5+1.9*np.exp(-((l-1.13)/.075)**2)+.35*np.sin(A.ravel()*9+seed)*(l>1.15));col=col*(1-li)+lc*li
    t2=np.linspace(0,2*np.pi,lo,endpoint=False);X2,Y2=np.cos(t2),np.sin(t2);s2=np.abs(Y2)**.9*np.sign(Y2)*(1-.34*np.abs(X2)**3);C=np.array(c,float);P=[C+n*b*.66];
    for r,hh in((.72,.50),(1.16,.40),(1.44,-.12)):P+=[C+ax*(X2[i]*r*a)+s*(s2[i]*r*b)+n*hh*b for i in range(lo)]
    lf=[(0,1+i,1+(i+1)%lo) for i in range(lo)]
    for k in(0,1):
        for i in range(lo):a0,a1=1+k*lo+i,1+k*lo+(i+1)%lo;lf+=[(a0,a0+lo,a1),(a1,a0+lo,a1+lo)]
    return [E('eye',v,f,N,col,0,(np.array(P),np.array(lf)),W=W,proj=False,keep=True,rough=.35,soft=0.,scale=1.7,aomin=.72,sig=.5)]
def mouth(c,n,ax,a,b,W,nt=15,seed=0,tl=.62,close=True,bow=0.):
    """a hole full of teeth: lip ring, throat, fangs pointing in. bow bends it into a crescent"""
    n=nz(np.array(n,float));ax=np.array(ax,float);ax=nz(ax-n*(ax@n));s=np.cross(n,ax);c=np.array(c,float);rg=np.random.default_rng(seed);o=[]
    P=lambda th,r,h:c+(np.cos(th)*a*r)[...,None]*ax+(np.sin(th)*b*r*(1-.25*np.cos(th)**2)+bow*b*(np.cos(th)*r)**2)[...,None]*s+(h+0*th)[...,None]*n
    # lips
    th=np.linspace(0,2*np.pi,73);pa=P(th,1.10+0*th,b*.10+0*th);Tn=nz(np.gradient(pa,axis=0));Tn[0]=Tn[-1]=nz(Tn[0]+Tn[-1]);U=np.tile(n,(73,1));wl=b*(.20+.05*np.sin(th*3+seed));v,f,(q,an)=tube(pa,Tn,U,wl,wl*1.25,22,.06,seed,0,1.);N=normals(v,f);x=np.cos(an);l=.9+.5*np.sin(q*60+3*np.cos(an))*.6+.9*np.exp(-((np.sin(an)-.9)/.18)**2)+.3*np.cos(an*5);col=ramp(l)
    k=13 if close else 9;t2=np.linspace(0,2*np.pi,k);p2=P(t2,1.10+0*t2,b*.10+0*t2);T2=nz(np.gradient(p2,axis=0));T2[0]=T2[-1]=nz(T2[0]+T2[-1]);lv,lf,_=tube(p2,T2,np.tile(n,(k,1)),np.interp(t2,th,wl),np.interp(t2,th,wl)*1.25,5 if close else 4,0,0,0,1.);o.append(E('lip',v,f,N,col,0,(lv,lf),W=W,proj=False,rough=.55,soft=0.,scale=1.1,aomin=.4))
    # throat
    rr=np.linspace(0,1.06,12);A=np.linspace(0,2*np.pi,36,endpoint=False);R,Q=np.meshgrid(rr,A,indexing='ij');V=P(Q,R,-(1-(R/1.06)**2)*b*.75).reshape(-1,3);m=36;i=np.arange(11)[:,None]*m+np.arange(m)[None];j=np.arange(11)[:,None]*m+(np.arange(m)[None]+1)%m;f=np.concatenate([np.stack([i,j,i+m],-1).reshape(-1,3),np.stack([j,j+m,i+m],-1).reshape(-1,3)]);N=normals(V,f)
    if (N@n).mean()<0:f=f[:,::-1];N=-N
    r_=R.ravel();cl=np.array([.030,.012,.016])*(1-r_[:,None]**2)+np.array([.21,.085,.085])*r_[:,None]**2;cl=cl*(1+.35*np.sin(Q.ravel()*14))[:,None];g=8;A2=np.linspace(0,2*np.pi,g,endpoint=False);pv=np.vstack([P(np.array([0.]),np.array([0.]),np.array([-b*.75])),P(A2,.6+0*A2,-b*.5+0*A2),P(A2,1.06+0*A2,0*A2)]);pf=[(0,1+i,1+(i+1)%g) for i in range(g)]
    for i in range(g):a0,a1=1+i,1+(i+1)%g;pf+=[(a0,a0+g,a1),(a1,a0+g,a1+g)]
    o.append(E('throat',V,f,N,cl,0,(pv,np.array(pf)),W=W,proj=False,keep=True,rough=.8,soft=0.,scale=.6,aomin=.8))
    HV=[];LV=[]
    for i in range(nt*2):
        up=i<nt;u=(i%nt+.5)/nt;th=np.pi*(u*.90+.05)+(0 if up else np.pi);th=np.array([th]);L=b*tl*2*rg.uniform(.75,1.1)*(.45+.55*np.sin(np.pi*u))*(1 if up else .85);bs=P(th,np.array([1.02]),np.array([b*.16]))[0];mid=P(th,np.array([.55]),np.array([b*.12]))[0];dr=nz(mid-bs);tp=bs+dr*L*.62+n*b*.10;r=a*1.75/nt*.62
        for nn_,Q_ in(((22,12),HV),((3,4 if close else 3),LV)):v,f,(t,an),_,_=limb([bs-dr*r*.8,bs+dr*L*.28+n*b*.10,tp],[r,r*.72,.05*r],*nn_,1.,n);l=np.clip(1.1-1.0*np.exp(-(t/.30)**2)+.12*np.sin(an*2),0,1.1)[:,None];Q_.append((v,f,np.array([.27,.15,.11])*(1-l)+np.array([.68,.58,.43])*l))
    v,f,cc=join(HV);lv,lf,_=join(LV);o.append(E('tooth',v,f,normals(v,f),cc,0,(lv,lf),W=W,proj=False,keep=True,rough=.5,soft=0.,scale=1.,aomin=.6));return o
def arc(c,R,n,a0,a1,W,r=1.05,start=(0,-1,0),close=True):
    """thin gold ring, broken"""
    n=nz(np.array(n,float));u=np.array(start,float);u=nz(u-n*(u@n));s=np.cross(n,u);A=np.radians(np.linspace(a0,a1,60));p=np.array(c,float)+R*(np.cos(A)[:,None]*u+np.sin(A)[:,None]*s);v,f,(q,an),_,_=limb(p,[r*.3,r,r,r,r*.3],140,10,1.,n);N=normals(v,f);l=np.clip(.55+.45*np.sin(an+.6)+.2*np.sin(q*70),0,1)[:,None];m=12 if close else 8;lv,lf,_,_,_=limb(p[np.linspace(0,59,m).round().astype(int)],[r*.3,r,r,r,r*.3],m,3,1.,n);return [E('gold',v,f,N,np.array([.30,.19,.09])*(1-l)+np.array([.80,.60,.32])*l,0,(lv,lf),W=W,proj=False,keep=True,rough=.38,soft=0.,scale=.7,aomin=.7)]

# ---- second pass: solid shapes ----
def lobed(path,W,H,bones,n=3,turns=1.,amp=.17,tris=900,up=(0,0,-1.),seed=0,tone=0.,nl=170,na=110,eyes=(),pw=4.,scale=.85,k='mass'):
    """a solid limb twisted like rope: n lobes winding round it, bright on the crests, dark in the folds"""
    rg=np.random.default_rng(seed+5);p=np.array(path,float);c=rs_path(p,nl);t=np.linspace(0,1,nl);w=PI(np.linspace(0,1,len(W)),W)(t);h=PI(np.linspace(0,1,len(H)),H)(t);T,U=frame(c,up);S=np.cross(T,U);a=np.linspace(0,2*np.pi,na,endpoint=False);L=np.linalg.norm(np.diff(c,axis=0),axis=1).sum()
    A,Q=np.meshgrid(a,t);ph=n*A/2+np.pi*turns*Q*n/2+rg.uniform(0,3);cr=np.abs(np.sin(ph));lob=cr**.62;tip=np.clip(np.minimum(Q,1-Q)/.035,0,1)**.5
    f2=2.6*ph;fine=.5*np.cos(f2*2+3*np.sin(Q*7+seed))+.45*np.cos(f2*4.6+Q*9+2*np.sin(Q*13));r=(1-amp+amp*1.5*lob+(.034*fine))*tip.clip(.02)
    V=(c[:,None]+S[:,None]*(np.cos(A)*w[:,None]*r)[...,None]+U[:,None]*(np.sin(A)*h[:,None]*r)[...,None]);v=V.reshape(-1,3);i=np.arange(nl-1)[:,None]*na+np.arange(na)[None];j=np.arange(nl-1)[:,None]*na+(np.arange(na)[None]+1)%na;f=np.concatenate([np.stack([i,j,i+na],-1).reshape(-1,3),np.stack([j,j+na,i+na],-1).reshape(-1,3)])
    cc=np.repeat(c,na,0);N=normals(v,f)
    if (N*(v-cc)).sum()<0:f=f[:,::-1];N=-N
    cr=cr.ravel();g=(Q*L).ravel();x=np.abs(((ph.ravel()/np.pi)%1)-.5)*2                          # 0 on the crest, 1 in the fold
    vein=np.exp(-(np.abs(((g/30+x*.9+seed*.37)%1)-.5)/.045)**2)*np.clip((x-.12)*3,0,1)*np.clip((.8-x)*4,0,1);l=.42+tone+1.05*cr**1.5+.48*fine.ravel()+1.25*np.exp(-(x/.055)**2)+.95*vein-1.0*np.exp(-((x-1)/.12)**2)+.22*fbm(v,30,seed);col=ramp(l);W_=near(bones,pw) if isinstance(bones,(list,tuple)) else bones
    o=[E(k,v,f,N,col,tris,None,W=W_,proj=False,rough=.72,soft=0.,scale=scale,sig=1.2)]
    for te,an,sz in eyes:
        q=int(te*(nl-1));o+=[];b=int((an%360)/360*na);pt=V[q,b];nn=nz(pt-c[q]);o+=eye(pt+nn*abs(sz)*.10,nn,nz(T[q]+.55*np.cross(nn,T[q])),abs(sz),abs(sz)*.62,W_,seed+q,sz<0)
    return o
def wing(lead,dirs,L,nf,bones,face,seed=0,rows=((1.45,.34),(1.,.68),(1.,1.)),bow=.10,tone=0.,th=1.6,close=True,edge=True,eyes=(),W0=5.,pw=3.,cut_=.34,curl=.0,swirl=0.,toward=(0,1,0)):
    """one solid wing: a leading edge, three overlapping rows of feathers, a ragged pointed trailing edge. face = side it shows"""
    rg=np.random.default_rng(seed+11);nu,nv=max(200,nf*30),int(np.clip(np.max(L)/1.7,64,190));c=rs_path(np.array(lead,float),nu);u=np.linspace(0,1,nu);it=lambda A,q:np.stack([PI(np.linspace(0,1,len(A)),np.array(A,float)[:,i])(q) for i in range(3)],1);ln=lambda q:PI(np.linspace(0,1,len(L)),L)(q)
    jit=rg.uniform(.86,1.10,nf+1);fc=np.array(face,float);fc=fc if fc.ndim==2 else fc[None].repeat(2,0)
    _vt=np.linspace(0,1.2,241);_th=swirl*_vt**1.6;_ca=np.r_[0,np.cumsum((np.cos(_th)[1:]+np.cos(_th)[:-1])/2)*(_vt[1])];_sa=np.r_[0,np.cumsum((np.sin(_th)[1:]+np.sin(_th)[:-1])/2)*(_vt[1])]
    def surf(u_,v_):
        """points for u (n,), v (n,)"""
        D=nz(it(dirs,u_));C=it(c[np.linspace(0,nu-1,24).round().astype(int)],u_);F=nz(it(fc,u_));F=nz(F-D*(F*D).sum(1,keepdims=True));l=ln(u_);S=np.array(toward,float)[None]-0;S=S-D*(S*D).sum(1,keepdims=True)-F*(S*F).sum(1,keepdims=True);S=nz(S);ca,sa=np.interp(v_,_vt,_ca),np.interp(v_,_vt,_sa);return C+D*(l*ca)[:,None]+S*(l*sa)[:,None]+F*(l*bow*np.sin(np.pi*np.clip(v_,0,1.1)*.9)-l*curl*v_**2)[:,None],D,F
    def tipv(u_):f=u_*nf;i=np.clip(f.astype(int),0,nf-1);w=np.abs(f-i-.5)*2;return (1-cut_*w**1.35)*jit[i]
    Uu,Vv=np.meshgrid(u,np.linspace(0,1,nv),indexing='ij');uu=Uu.ravel();vv=Vv.ravel()*tipv(uu);P,D,F=surf(uu,vv)
    # which feather is on top here
    hgt=np.zeros(len(uu));l=np.full(len(uu),-9.);sh=np.zeros(len(uu));done=np.zeros(len(uu),bool)
    for k,(m,e) in enumerate(rows):
        n_=nf*m;f=uu*n_+(0. if e==1. else .5);i=np.floor(f);w=(f-i-.5)*2;end=(tipv(uu) if e==1. else e*(1-cut_*1.1*np.abs(w)**1.5)*(1+.10*np.sin(i*2.7+seed)));q=vv/end;on=(q<=1.0001)&~done;wl=ln(uu)*0+1.;barb=np.sin((vv*ln(uu)/7.-np.abs(w)*2.1)*2.4+i);thin=np.clip((np.clip(1-q,0,1)/.40)**.74/.42,0,1)
        s=.98+tone+.10*k*-1+.40*barb*np.clip(np.abs(w)*2.2,0,1)*np.clip(1.3-np.abs(w),0,1)+1.45*np.exp(-(w/.075)**2)*(1-.45*q)*thin+.9*np.exp(-((1-q)/.05)**2)*np.clip(np.abs(w)*3,0.2,1)+.95*np.exp(-((np.abs(w)-.96)/.09)**2)*(w>0)*thin-1.0*np.exp(-((np.abs(w)-1)/.16)**2)*(w<0)-.30*(1-q)+.16*np.sin(i*1.9+seed);l[on]=s[on];hgt[on]=((len(rows)-k)*1.5+.9*(1-np.abs(w)**2)+.5*np.exp(-(w/.10)**2))[on]
        below=(q>1)&~done;sh=np.where(below,np.maximum(sh,np.exp(-(q-1)/.10)),sh);done|=on
    l=l-1.05*sh*(l>-5)-.75*np.exp(-vv/.05);col=ramp(l,(DK*.85,MD*np.array([.92,.95,1.05]),LT*np.array([.92,.96,1.03]),BZ));o=[]
    i=np.arange(nu-1)[:,None]*nv+np.arange(nv-1)[None];f=np.concatenate([np.stack([i,i+1,i+nv],-1).reshape(-1,3),np.stack([i+1,i+nv+1,i+nv],-1).reshape(-1,3)])
    # low: one point at every tip and every notch, three rows deep
    m=2*nf+1;ul=np.linspace(0,1,m);vl=([0,.30,.56,.80,1.] if close else [0,.42,.75,1.]) if swirl else [0,.42,1.] if close else [0,1.];LU=np.repeat(ul,len(vl));LV=np.tile(vl,m)*np.repeat(tipv(np.clip(ul+1e-6*0,0,1))*np.where(np.arange(m)%2==1,1.03,1.0),len(vl));lp,_,lF=surf(LU,LV);r=len(vl);ii=np.arange(m-1)[:,None]*r+np.arange(r-1)[None];lf=np.concatenate([np.stack([ii,ii+1,ii+r],-1).reshape(-1,3),np.stack([ii+1,ii+r+1,ii+r],-1).reshape(-1,3)])
    kd=cKDTree(M(P));own=c[(uu*(nu-1)).round().astype(int)];nb=near(bones,pw) if isinstance(bones,(list,tuple)) else bones
    def Wt(X,J):return nb(M(own[kd.query(X)[1]]),J)
    for sd_ in(1,-1):
        v=P+F*(sd_*(th*.5+hgt*.55))[:,None] if sd_>0 else P-F*(th*.5+hgt*.40)[:,None];g=f;N=normals(v,g);
        if (N*F*sd_).sum()<0:g=g[:,::-1];N=-N
        w=lp+lF*(sd_*(th*.5+1.2));h=lf;nn=np.cross(w[h[:,1]]-w[h[:,0]],w[h[:,2]]-w[h[:,0]])
        if (nn*lF[h[:,0]]*sd_).sum()<0:h=h[:,::-1]
        o.append(E('wing',v,g,N,col*(1. if sd_>0 else .72),0,(w,h),W=Wt,proj=False,keep=True,rough=.88,soft=0.,scale=.62,aomin=.42,sig=1.7))
    if edge:
        t=np.linspace(0,1,9);cp=it(c[np.linspace(0,nu-1,24).round().astype(int)],t);Fe=nz(it(fc,t));o+=ribbon(cp+Fe*2.,np.array([.5,.85,1,1,.95,.8,.55,.08])*W0,np.array([.6,.9,1,1,.9,.8,.6,.1])*W0*.62,Wt,Fe,hi=(90,30),lo=(12,5) if close else (7,4),seed=seed,eyes=eyes,tone=.30,flat=.7,edge=.8)
    return o


# ---- third pass: eyes that read as eyes, mouths that read as mouths ----
def _face(n,dn):
    n=nz(np.array(n,float));d=np.array(dn,float);d=nz(d-n*(d@n));return n,d,np.cross(d,n)            # out, down, side
def _grid(nr,na):i=np.arange(nr-1)[:,None]*na+np.arange(na)[None];j=np.arange(nr-1)[:,None]*na+(np.arange(na)[None]+1)%na;return np.concatenate([np.stack([i,j,i+na],-1).reshape(-1,3),np.stack([j,j+na,i+na],-1).reshape(-1,3)])
def _flip(v,f,n):
    N=normals(v,f)
    if (N@n).mean()<0:f=f[:,::-1];N=-N
    return f,N
def geye(c,n,dn,a,b,W,close=True,look=(0.,.10),seed=0,roll=0.,open_=1.,iris=((1.,.70,.20),(.86,.30,.05))):
    """one big eye. a half width, b half height. pale ball, coloured iris, slit pupil, highlight, and a heavy dark lid all round"""
    n,d,s=_face(n,dn);R=np.radians(roll);s,d=s*np.cos(R)+d*np.sin(R),d*np.cos(R)-s*np.sin(R);c=np.array(c,float);o=[]
    ed=lambda x:np.clip(1-np.abs(x)**2.1,0,1)**.78                                       # almond, sharp corners
    U=lambda A:(np.cos(A),np.where(np.sin(A)<0,-1.,.86*1.)*ed(np.cos(A))*open_)
    A=np.linspace(0,2*np.pi,72,endpoint=False);rr=np.linspace(0,1.06,26);RR,AA=np.meshgrid(rr,A,indexing='ij');ux,uy_=U(AA);X=RR*ux*a;Y=RR*uy_*b;H=np.sqrt(np.clip(1-(X/(a*1.12))**2-(Y/(b*1.35))**2,0,1))*b*.80
    v=(c+X[...,None]*s+Y[...,None]*d+H[...,None]*n).reshape(-1,3);f,N=_flip(v,_grid(26,72),n);x,y=X.ravel(),Y.ravel()
    gx,gy=look[0]*a,look[1]*b;ri=b*.70;t=np.hypot(x-gx,y-gy)/ri;an=np.arctan2(y-gy,x-gx);col=np.tile([.86,.77,.60] if close else [.90,.80,.62],(len(v),1));e=RR.ravel();col*=(1-.50*np.clip((e-.62)/.44,0,1)**1.5)[:,None];col*=(1-.42*np.clip(-(y/b)-.38,0,1)/.62)[:,None]
    vn=np.clip(np.sin(an*13+3*np.sin(t*4+seed))-.80,0,.2)*5*np.clip((e-.55)*2.2,0,1)*(t>1.05);col=col*(1-.55*vn[:,None])+np.array([.60,.12,.08])*.55*vn[:,None]
    I0,I1=np.array(iris[0]),np.array(iris[1]);tt=np.clip(t,0,1)[:,None];I=(I0*(1-tt**1.3)+I1*tt**1.3)*(.86+.14*np.sin(an*26))[:,None];col=np.where(t[:,None]<1,I,col);k=np.clip(1-np.abs(t-1.)/.13,0,1)[:,None];col=col*(1-k)+np.array([.10,.035,.025])*k
    px=(x-gx)/(ri*.235);py=(y-gy)/(ri*.90);sl=np.abs(px)+np.abs(py)**1.7;k=np.clip((1.12-sl)/.16,0,1)[:,None];col=col*(1-k)+np.array([.012,.008,.010])*k;hl=np.hypot(x-gx+ri*.44,y-gy+ri*.46)/(ri*.235);k=np.clip((1.1-hl)/.2,0,1)[:,None];col=col*(1-k)+np.array([1.,1.,.96])*k
    na=14 if close else 10;A2=np.linspace(0,2*np.pi,na,endpoint=False);x2,y2=U(A2);q=lambda r,h:c+(r*x2*a)[:,None]*s+(r*y2*b)[:,None]*d+(np.sqrt(np.clip(1-(r*x2/1.12)**2-(r*y2/1.35)**2,0,1))*b*.80*h)[:,None]*n
    lv=np.vstack([c+n*b*.80,q(.6,1.),q(1.06,1.)]);lf=[(0,1+i,1+(i+1)%na) for i in range(na)]
    for i in range(na):a0,a1=1+i,1+(i+1)%na;lf+=[(a0,a0+na,a1),(a1,a0+na,a1+na)]
    o.append(E('eye',v,f,N,col,0,(lv,np.array(lf)),W=W,proj=False,keep=True,rough=.22,soft=0.,scale=2.6,aomin=.92,sig=.9))
    # lids: thick, near black inside, a pale worn crest; the top one hangs over
    nr=17;ps=np.linspace(0,1,nr);prof=[(1.00,.62),(1.02,.92),(1.14,1.16),(1.34,1.00),(1.60,.10),(1.62,-1.3),(1.30,-3.0)];pr=np.array(prof);pi_=np.linspace(0,1,len(pr));Rr=PI(pi_,pr[:,0]);Hh=PI(pi_,pr[:,1])
    def lid(A_,p):
        ux,uy2=U(A_);top=np.clip(-np.sin(A_),0,1);r=Rr(p);w=1+(r-1)*(1+.45*top)-.13*top*np.clip(1-p*3.5,0,1);xx=ux*a*(1+(w-1)*.62+np.clip((p-.12)/.35,0,1)*np.clip((1.02-p)/.45,0,1)*.42*np.abs(np.cos(A_))**7);yy=uy2*b*w+np.sign(uy2)*0;ed_=np.sin(A_)*(w-1)*b*.55*(1-ed(np.cos(A_)));base=np.sqrt(np.clip(1-(ux/1.12)**2-(uy2/1.35)**2,0,1))*b*.80;return c+xx[...,None]*s+(yy+ed_)[...,None]*d+(base*(1-p)**2*.98+Hh(p)*b*.42*(1+.50*top))[...,None]*n
    PP,AL=np.meshgrid(ps,A,indexing='ij');v=lid(AL,PP).reshape(-1,3);f,N=_flip(v,_grid(nr,72),n);p=PP.ravel();al=AL.ravel();l=.25+2.5*np.exp(-((p-.26)/.055)**2)+(.75+.55*np.sin(al*19+7*p+seed)+.5*np.sin(al*41-9*p))*np.clip((p-.20)*4,0,1)-.9*np.clip(p-.7,0,1);col=ramp(l);col=col*np.clip(.16+p*4.2,0,1)[:,None]
    q2=(0,.25,.52,1.);v2=np.vstack([lid(A2,np.full(na,z)) for z in q2]);o.append(E('lid',v,f,N,col,0,(v2,_grid(4,na)),W=W,proj=False,keep=True,rough=.6,soft=0.,scale=1.6,aomin=.5,sig=1.2));return o
def jaws(c,n,dn,a,b,W,close=True,seed=0,roll=0.,up=(.50,.42,.98,.55,.62,.55,1.0,.46,.40),lo=(.42,.80,.46,.50,.46,.86,.40),tongue=True,bow=0.):
    """an open mouth: dark lips, wet red gums, two separate rows of uneven teeth, a red throat and a tongue"""
    n,d,s=_face(n,dn);R=np.radians(roll);s,d=s*np.cos(R)+d*np.sin(R),d*np.cos(R)-s*np.sin(R);c=np.array(c,float);o=[];rg=np.random.default_rng(seed)
    ed=lambda x:np.clip(1-np.abs(x)**2.0,0,1)**.80
    def P(A_,r,h):
        x=np.cos(A_);sg=np.where(np.sin(A_)<0,-.80,1.08);return c+(x*a*r)[...,None]*s+((sg*ed(x)*r+bow*x**2+.20*np.sin(A_)*(r>1)*(r-1)*3)*b)[...,None]*d+(h*b-.34*b*x**2*1.)[...,None]*n
    A=np.linspace(0,2*np.pi,84,endpoint=False)
    # throat
    rr=np.linspace(0,1.02,22);RR,AA=np.meshgrid(rr,A,indexing='ij');v=P(AA,RR,-(1-RR**2.4)*.62).reshape(-1,3);f,N=_flip(v,_grid(22,84),n);e=RR.ravel();q=np.clip(e,0,1)[:,None]**1.7;col=np.array([.085,.010,.016])*(1-q)+np.array([.56,.105,.10])*q;rib=.5+.5*np.sin(e*26+.6*np.sin(AA.ravel()*3));col=col*(.80+.34*rib)[:,None]
    na=14 if close else 10;A2=np.linspace(0,2*np.pi,na,endpoint=False);pv=np.vstack([P(np.array([0.]),np.array([0.]),np.array([-.62])),P(A2,.62+0*A2,-.43+0*A2),P(A2,1.02+0*A2,0*A2)]);pf=[(0,1+i,1+(i+1)%na) for i in range(na)]
    for i in range(na):a0,a1=1+i,1+(i+1)%na;pf+=[(a0,a0+na,a1),(a1,a0+na,a1+na)]
    o.append(E('throat',v,f,N,col,0,(pv,np.array(pf)),W=W,proj=False,keep=True,rough=.40,soft=0.,scale=1.4,aomin=.9,sig=1.))
    # gum then lip: one ring profile each
    def ring(k,pro,paint,sc,rough,am,q2=(0,.45,1.),nr=15):
        pr=np.array(pro);z=np.linspace(0,1,len(pr));Rr,Hh=PI(z,pr[:,0]),PI(z,pr[:,1]);ps=np.linspace(0,1,nr);PP,AL=np.meshgrid(ps,A,indexing='ij');v=P(AL,Rr(PP),Hh(PP)).reshape(-1,3);f,N=_flip(v,_grid(nr,84),n);v2=np.vstack([P(A2,Rr(np.full(na,t)),Hh(np.full(na,t))) for t in q2]);o.append(E(k,v,f,N,paint(PP.ravel(),AL.ravel()),0,(v2,_grid(len(q2),na)),W=W,proj=False,keep=True,rough=rough,soft=0.,scale=sc,aomin=am,sig=1.))
    ring('gum',((.80,-.12),(.86,.10),(.95,.20),(1.03,.12)),lambda p,al:(np.array([.42,.10,.095] if close else [.50,.105,.10])*(1-p[:,None]*.35)+np.array([.36,.16,.14])*(np.exp(-((p-.42)/.13)**2)*(.6+.4*np.sin(al*9)))[:,None]),1.6,.35,.85)
    ring('lip',((.99,.10),(1.05,.34),(1.17,.44),(1.34,.16),(1.40,-.60),(1.18,-1.30)),lambda p,al:ramp(.30+2.4*np.exp(-((p-.32)/.075)**2)+(.7+.55*np.sin(al*21+6*p)+.5*np.sin(al*47-8*p))*np.clip((p-.25)*4,0,1)-.9*np.clip(p-.7,0,1))*np.clip(.30+p*3.,0,1)[:,None],1.2,.6,.5,(0,.30,.60,1.),23)
    # teeth
    HV=[];LV=[]
    def row_(Ls,top):
        m=len(Ls);xs=np.linspace(-.80,.80,m)
        for x,L in zip(xs,Ls):
            x=x+rg.uniform(-.025,.025);A_=np.array([np.arccos(np.clip(x,-1,1))*(-1 if top else 1)]);bs=P(A_,np.array([.93]),np.array([.16]))[0];ln=b*L*1.12*rg.uniform(.94,1.06);dr=nz(d*(1 if top else -1)*1.+s*(-x*.16+rg.uniform(-.05,.05))+n*.16);w=a*.80/m*(1.08 if L>.75 else .84);t0=bs-dr*w*.45
            for nn_,Q in(((24,16),HV),((3,5 if close else 4),LV)):
                v,f,(t,an),_,_=limb([t0,bs+dr*ln*.45+n*b*.09,bs+dr*ln-n*b*.05],[w*.92,w*.74,w*.05],*nn_,1.,n,.72);l=np.clip(t*3.4-.10,0,1)[:,None];cl=np.array([.46,.27,.16])*(1-l)+np.array([.86,.765,.575] if close else [.90,.81,.62])*l;sh=np.clip(np.cos(an),0,1)**2;cl=cl*(1-.34*sh)[:,None];Q.append((v,f,cl))
    row_(up,1);row_(lo,0);v,f,cc=join(HV);lv,lf,_=join(LV);o.append(E('tooth',v,f,normals(v,f),cc,0,(lv,lf),W=W,proj=False,keep=True,rough=.38,soft=0.,scale=2.2,aomin=.86,sig=.8))
    if tongue:
        p=[P(np.array([1.57]),np.array([z]),np.array([h]))[0] for z,h in((.10,-.52),(.42,-.26),(.74,-.02),(.92,.26))];p=np.array(p);w=a*.30;v,f,(t,an),_,_=limb(p,[w*.8,w,w*.92,w*.25],60,30,1.,n,.42);N=normals(v,f);l=np.clip(.55+.45*np.sin(an),0,1);cl=np.array([.40,.07,.08])*(1-l)[:,None]+np.array([.82,.27,.25])*l[:,None];gr=np.exp(-(np.cos(an)/.13)**2)*(np.sin(an)>0);cl=cl*(1-.45*gr)[:,None];lv,lf,_,_,_=limb(p,[w*.8,w,w*.92,w*.25],5 if close else 4,6 if close else 5,1.,n,.42);o.append(E('tongue',v,f,N,cl,0,(lv,lf),W=W,proj=False,keep=True,rough=.30,soft=0.,scale=1.3,aomin=.8,sig=.9))
    return o
def mount(root,c,n,dn,a,b,W,close=True,seed=0,tone=0.,back=1.,k='mass'):
    """the flesh a big eye or mouth grows out of: from deep in the body, flaring to the lips"""
    n,d,s=_face(n,dn);c=np.array(c,float);r0=np.array(root,float);p=[r0,r0*.5+(c-n*b*2.)*.5,c-n*b*1.5,c-n*b*1.02];return lobed(p,[a*.80,a*.98,a*1.14,a*1.16],[b*.95,b*1.08,b*1.18,b*1.20],W,5,.35,.13,700 if close else 260,up=d,seed=seed,tone=tone,nl=110,na=110,k=k)

"""The Pews: an ordinary city church at the door, wrong by the altar. Pieces are metres, Z up; +y is toward the camera side in game (-Z game = +... see place())."""
from rigbake import *; import rigbake as rb
from room3 import *; from mk import SP,tubeP
import kit2
kit2.SH['sh']=A([.07,.075,.10]); kit2.SH['top']=.16
g1=lambda x,a: np.exp(-(x/a)**2)
WOOD=('4a372c','2e2320'); WOOD2=('332822','1c1817')
def wd(ax,seed,bad=0.,grad=None):
    base=wood(WOOD[0],ax,seed,WOOD[1],r=.72)
    def f(c):
        o=base(c); col=o['c']; e=np.clip(c.cv*.6,0,1)*sst(.35,.6,fbm(c.P,14,3,seed+4)); col=mix(col,H('8d6c50'),e*.55)
        if bad: b=sst(.62-.30*bad,.80-.25*bad,fbm(c.P,7,4,seed+9)); col=mix(col,H('14110f'),b*.75*bad)
        o['c']=col; return o
    return f
WAX=lambda seed=0: (lambda c: (lambda n: dict(c=mix(H('5e5444'),H('b3a07c'),np.clip(n,0,1))*(.35+.65*c.ao)[:,None]*(1+.18*c.N[:,2:3]),r=.42))(fbm(c.P,18,3,seed)*.8+.25+c.cv*.15))
def bx(name,c,h,R,r,res,col):
    c,h=A(c,float),A(h,float); k=A([[a,b,d] for a in(-1,1) for b in(-1,1) for d in(-1,1)])*(h-r*.28); n=[max(1,int(round(h[0]*2/.7))),1,1]; Rr=np.eye(3) if R is None else R; V=k@Rr.T+c; q=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]; F=[t for a,b,d,e in q for t in((a,b,d),(a,d,e))]
    p=Part(name,lambda x: box(x,c,h,r,R),V.min(0)-.02,V.max(0)+.02,res,col,99,cve=.012); p.low=(V,F); return p
def pew(bad=0.,seed=0,L=1.25):
    """2.5 m wide, faces -y (to the altar)"""
    j=lambda p: p+(.018*bad)*np.stack([fbm(p,2.2,2,seed+20)-.5,fbm(p,2.4,2,seed+21)-.5,fbm(p,2.0,2,seed+22)-.5],1)*2
    end=[(-.30,.0),(-.30,.09),(-.24,.13),(-.225,.40),(-.27,.47),(-.24,.54),(-.12,.56),(.02,.60),(.095,.72),(.125,.92),(.10,1.00),(.12,1.06),(.18,1.075),(.235,1.03),(.235,.94),(.215,.80),(.20,.13),(.25,.09),(.25,.0)]
    def ends(p): q=j(p); x=np.abs(q[:,0])-L; d=poly2(q[:,1],q[:,2],end); a=extr(d,x,.034,.008); r=np.maximum(np.maximum(d+.045,.028-np.abs(x)),-9.); ring=np.maximum(np.abs(np.hypot(q[:,1]+.02,q[:,2]-.33)-.075)-.007,np.abs(x)-.040); return np.minimum(ss(a,np.maximum(d+.045,.026-np.abs(x)),.004),ring)
    def seat(p): q=j(p); return box(q-A([0,0,0]),(0,-.045,.435),(L,.215,.022),.010,rx(-.03))
    def back(p):
        q=j(p); R=rx(-.16); k=(q-A([0,.145,.74]))@R; d=box(k,(0,0,0),(L,.014,.30),.004); d=np.minimum(d,box(k,(0,-.002,.305),(L,.034,.028),.012)); d=np.minimum(d,box(k,(0,-.004,-.27),(L,.022,.030),.008)); u=((k[:,0]+L)/(2*L)*5)%1; d=np.minimum(d,np.maximum(box(k,(0,-.006,0),(L,.020,.30),.004),(.5-np.abs(u-.5))*2*L/5-.028)); 
        if bad: h=fbm(p,4,3,seed+5); d=np.maximum(d,-(np.maximum(np.abs(p[:,0]-.62)-.20-.25*(h-.5),np.abs(k[:,2]-.16-.5*(h-.5))-.11)))
        return d
    def rack(p): q=j(p); return np.min([box(q,(0,.245,.62),(L*.86,.045,.007),.003),box(q,(0,.286,.665),(L*.86,.006,.022),.003),box(q,(0,.205,.15),(L*.90,.06,.018),.012)],0)
    P=[Part('ends',ends,(-L-.06,-.33,-.01),(L+.06,.28,1.11),.0095,wd(2,seed+1,bad),1300),Part('seat',seat,(-L,-.30,.38),(L,.22,.49),.012,wd(0,seed+2,bad),160),Part('back',back,(-L,.0,.38),(L,.30,1.12),.0095,wd(0,seed+3,bad),2400),Part('rack',rack,(-L,.12,.10),(L,.32,.72),.0095,wd(0,seed+4,bad),240)]
    if not bad:
        R=rx(-.16); o=A([0,.145,.74]); w=lambda x,y,z: o+R@A([x,y,z]); m=lambda i: wd(0,seed+3+i,bad)
        P=[P[0],bx('seat',(0,-.045,.435),(L,.215,.022),rx(-.03),.010,.012,m(1)),bx('panel',w(0,0,0),(L,.014,.30),R,.003,.010,m(2)),bx('rail',w(0,-.002,.305),(L,.034,.028),R,.010,.010,m(3)),bx('low',w(0,-.004,-.27),(L,.022,.030),R,.006,.010,m(4)),bx('shelf',(0,.245,.62),(L*.86,.045,.008),None,.003,.006,m(5)),bx('lip',(0,.286,.665),(L*.86,.007,.022),None,.003,.005,m(6)),bx('kneel',(0,.205,.15),(L*.90,.06,.018),None,.008,.010,m(7))]+[bx('stile%d'%i,w(-L+2*L*i/5,-.004,0),(.030,.021,.29),R,.004,.007,wd(2,seed+20+i,bad)) for i in range(1,5)]
    rg=np.random.default_rng(seed); cs=['3a2426','23303a','3a2426','2f3328']
    for i in range(5 if not bad else 2): x=-.85+.42*i+rg.uniform(-.1,.1); t=rg.uniform(-.12,.12); P.append(pt('book%d'%i,lambda q: box(q,(0,0,.09),(.062,.016,.09),.004),(x,.258,.628),(.075,.03,-.01,.2),.006,paint(cs[i%4],None,.8,extra=lambda c,col: mix(col,H('9c8450'),sst(.004,.002,np.abs((c.P[:,2]-.80)))*.6)),70,t,rx(-.12)))
    if bad:      # wax has run over it
        def wax(p):
            q=j(p); n=fbm(p*A([1,1,.35]),9,3,seed+31); s=np.minimum(back(p),ends(p)); s=np.minimum(s,seat(p)); m=sst(.15,-.35,q[:,0]-.35+.6*(n-.5)); d=s-.020*m*(.4+n); dr=np.sin(q[:,0]*34+6*fbm(p,3,2,seed+8))*.5+.5; lo=.98-.62*dr*n; return np.maximum(d,np.maximum((lo-q[:,2])*.7,(q[:,0]-.55))) 
        P.append(Part('wax',wax,(-L-.09,-.30,.36),(.62,.34,1.15),.012,WAX(seed),1100))
    return P
def flag(bad=0.,seed=0,W=3.0):
    """floor of worn flagstones, tiles on all sides"""
    n=4; g=W/n
    def wrapP(p): return np.stack([np.cos(p[:,0]*2*np.pi/W),np.sin(p[:,0]*2*np.pi/W),np.cos(p[:,1]*2*np.pi/W),np.sin(p[:,1]*2*np.pi/W)],1)*W/(2*np.pi)
    def til(fn,p):       # cross-fade over the last third so the tile meets itself
        x,y=p[:,0]+W/2,p[:,1]+W/2; m=W/3; a=sst(W-m,W,x); b=sst(W-m,W,y); g=lambda i,j: fn(np.stack([x-i*W,y-j*W,x*0],1)); o=g(0,0); ia=np.nonzero(a>0)[0]; 
        s=lambda i,j,k: fn(np.stack([x[k]-i*W,y[k]-j*W,x[k]*0],1)); o=o.copy(); o[ia]=o[ia]*(1-a[ia])+s(1,0,ia)*a[ia]; ib=np.nonzero(b>0)[0]
        if len(ib): q=s(0,1,ib)*(1-a[ib])+s(1,1,ib)*a[ib]; o[ib]=o[ib]*(1-b[ib])+q*b[ib]
        return o
    def nz_(p,f,o,s): return til(lambda q: fbm(q,f,o,s),p)
    def crk(p,s,f,am): return til(lambda q: (lambda k: k[1]-k[0]+.30*sst(.52-am,.40-am,fbm(q,1.1,2,s+7)))(wor(q+.16*np.stack([fbm(q,3.,3,s+1)-.5,fbm(q,3.,3,s+2)-.5,q[:,0]*0],1)*A([1,1,0]),f,s)),p)
    def lay(x,y):
        r=np.floor((y+W/2)/g); off=(r%2)*.5*g*1.0; u=(x+W/2+off)/g*.8; k=np.floor(u); fx=(u-k)/.8*g; w=g/.8; fx=(u-k)*w; fy=(y+W/2)-r*g; e=np.minimum(np.minimum(fx,w-fx),np.minimum(fy,g-fy)); k=k%round(W/w) ; return e,(np.sin((k*12.99+(r%n)*78.23+seed))*43758.5)%1,fx-w/2,fy-g/2
    def hgt(x,y):
        p=np.stack([x,y,x*0],1); e,i,fx,fy=lay(x,y); h=-.010*sst(.012,.001,e)-.003*sst(.04,.0,e)+.006*(nz_(p,2.2,3,seed)-.5); h=h+(.003+.007*bad)*(i-.5)+(.008*bad)*((i*7%1-.5)*fx+(i*13%1-.5)*fy)
        cr=crk(p,seed+3,1.5 if bad else .8,.0 if bad else -.03); h=h-(.012 if bad else .005)*sst(.035 if bad else .016,.0,cr); return h
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; e,i,fx,fy=lay(x,y); n1=nz_(c.P,3.,4,seed+5); n2=nz_(c.P,14.,3,seed+6); b=mix(H('3d4147'),H('5b5c5e'),np.clip(.35*i+.9*(n1-.25),0,1)); b=b*(.86+.28*n2)[:,None]; b=mix(b,H('6f6e6b'),sst(.55,.75,nz_(c.P,1.6,3,seed+8))*.35); b=mix(b,H('17181c'),sst(.012,.002,e)*.85); b=mix(b,H('77756f'),sst(.026,.013,e)*sst(.008,.014,e)*sst(.4,.6,n2)*.45)
        cr=crk(c.P,seed+3,1.5 if bad else .8,.0 if bad else -.03); b=mix(b,H('111216'),sst(.040 if bad else .016,.004,cr)*.85)
        if bad: s=sst(.52,.68,nz_(c.P,1.5,4,seed+11)); b=mix(b,H('131113'),s*.80); w=sst(.60,.66,nz_(c.P,2.0,3,seed+15)); b=mix(b,H('8e7f63'),w*.55)
        return dict(c=b*(.45+.55*c.ao)[:,None],r=.78)
    def f(s_,t): x=(s_-.5)*W; y=(t-.5)*W; return np.stack([x,y,hgt(np.clip(x,-W/2+1e-4,W/2-1e-4),np.clip(y,-W/2+1e-4,W/2-1e-4))],1)
    p=SP('flag',f,4,4,col,flip=1); g_=lambda a_,b_: hgt((a_-.5)*W,(b_-.5)*W); pn=p.PN
    def PN(a_,b_,side=1.):
        P=f(a_,b_); e=.004/W; hx=(g_(np.clip(a_+e,0,1),b_)-g_(np.clip(a_-e,0,1),b_))/.008; hy=(g_(a_,np.clip(b_+e,0,1))-g_(a_,np.clip(b_-e,0,1)))/.008; return P,nz(np.stack([-hx,-hy,np.ones(len(a_))],1))
    p.PN=PN; m0=p.mesh
    def mesh(k=1): V,N,F,S=m0(k); V=V.copy(); V[:,2]=0 if k==1 else V[:,2]; N=np.tile(A([0,0,1.]),(len(V),1)) if k==1 else N; return V,N,F,S
    p.mesh=mesh; p.nocull=True; return [p]
def runner(bad=0.,seed=0,L=3.0,W=.68):
    def f(s,t): x=(s-.5)*2*W; y=(t-.5)*L; e=np.zeros(len(x)); return np.stack([x+.012*np.sin(y*2*np.pi/L*2+x*2),y,.012+.006*np.sin(y*2*np.pi/L*3+x*4)+.004*np.sin(x*14)*1.+.0*e],1)
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; th=.5+.5*np.sin(y*2*np.pi*150/L); n=fbm(c.P,9,4,seed)-.0; b=mix(H('1f2023'),H('2c2c2f'),n); path=np.exp(-(x/.30)**2)*(.6+.8*(fbm(c.P,4,3,seed+3)-.3)); b=mix(b,H('4a4844'),np.clip(path,0,1)*.55); b=b*(.88+.18*th)[:,None]; m=W-np.abs(x); b=mix(b,H('6b5a40'),(sst(.012,.006,np.abs(m-.085))+sst(.006,.002,np.abs(m-.115)))*.55*sst(.2,.5,n)); b=mix(b,H('151214'),sst(.03,.0,m)*.6)
        if bad: b=mix(b,H('0e0c0e'),sst(.45,.62,fbm(c.P,3,4,seed+6))*.8)
        return dict(c=b*(.5+.5*c.ao)[:,None],r=.98)
    p=SP('runner',f,8,16,col,thick=.012,flip=1); p.nocull=True; return [p]
def wall(kind='win',seed=0,W=3.5,Hh=4.6,bad=0.):
    """bay, room side faces +y"""
    arch=lambda x,z,w,z0,z1: np.where(z<z1,np.maximum(np.abs(x)-w,z0-z),np.hypot(x,(z-z1)*.72)-w)
    ww,z0,z1=.62,1.75,3.25
    def hole(p): return arch(p[:,0],p[:,2],ww,z0,z1)
    def plaster(p):
        n=fbm(p,3,4,seed); d=p[:,1]-.010*(n-.5)*2; pe=sst(.68-.12*bad,.70-.12*bad,fbm(p,1.7,4,seed+2)+.10*(p[:,2]/Hh-.5)-.3*(kind=='altar')*sst(1.3,.6,np.hypot(p[:,0],p[:,2]-2.8))); d=d+.014*pe
        if kind=='win': d=ss(d,-0*d+hole(p)*1.+0*n,.01) if False else np.maximum(d,-(hole(p)))
        if kind=='altar': d=d+0
        return np.maximum(d*.8,-p[:,1]-.25)
    def pcolr(c):
        x,y,z=c.P.T; n=fbm(c.P,3,4,seed); n2=fbm(c.P,22,3,seed+1); pe=sst(.68-.12*bad,.70-.12*bad,fbm(c.P,1.7,4,seed+2)+.10*(z/Hh-.5)-.3*(kind=='altar')*sst(1.3,.6,np.hypot(x,z-2.8))); b=mix(H('4c4d4e'),H('6d6b66'),np.clip(n*1.2-.1,0,1)); b=b*(.90+.2*n2)[:,None]; brick=np.minimum(np.abs(((z/.075)%1)-.5)*.075,np.abs((((x+(np.floor(z/.075)%2)*.11)/.22)%1)-.5)*.22); bk=mix(H('3c2f2b'),H('4e3b34'),fbm(c.P,12,2,seed+4)); bk=mix(H('2c2825'),mix(H('54413a'),H('6d5348'),fbm(c.P,12,2,seed+4)),sst(.003,.008,brick)); b=mix(b,bk,pe); b=mix(b,H('232326'),sst(1.9,3.9,z)*.35+sst(1.45,1.05,z)*.30); dr=sst(.55,.75,fbm(c.P*A([1,1,.10]),9,3,seed+5)); b=mix(b,H('2a2826'),dr*sst(.9,2.6,z)*.45*(.6+bad))
        if kind=='altar':       # the pale shape of a cross that used to hang here
            d=np.minimum(np.maximum(np.abs(x)-.085,np.abs(z-2.75)-.95),np.maximum(np.abs(z-3.10)-.085,np.abs(x)-.55)); b=mix(b,H('8c887f'),sst(.012,-.012,d+.02*(n2-.5))*.62*(1-pe)); b=mix(b,H('17161a'),np.exp(-np.maximum(d,0)/.10)*(d>0)*.60); 
            for k in((0,3.55),(0,2.0),(-.42,3.10),(.42,3.10)): b=mix(b,H('0c0b0d'),sst(.022,.012,np.hypot(x-k[0],z-k[1])))
        return dict(c=b*(.40+.60*c.ao)[:,None]*(1+.10*c.N[:,2:3]),r=.95)
    P=[Part('plaster',plaster,(-W/2,-.24,1.02),(W/2,.05,Hh),.050,pcolr,900 if kind=='win' else 300,de=.004,cve=.02)]
    def wains(p):
        x,y,z=p.T; u=((x+W/2)/(W/5))%1; e=np.minimum(u,1-u)*W/5; d=y-.035; pn=np.maximum(np.maximum(.075-e,.20-z),z-.92); d=np.where(True,d+.022*sst(.0,-.018,pn),d); d=np.minimum(d,np.maximum(np.abs(z-1.07)-.035,y-.075)); d=np.minimum(d,np.maximum(z-.13,y-.060)); return np.maximum(np.maximum(d*.75,z-1.105),-y-.05)
    P.append(Part('wains',wains,(-W/2,-.04,.0),(W/2,.10,1.13),.024,wd(2,seed+6,bad),700))
    if kind=='win':
        def frame(p): h=hole(p); a=np.maximum(np.abs(h-.03)-.055,np.abs(p[:,1]+.0)-.050); mb=np.maximum(np.maximum(np.abs(p[:,0])-.022,h),np.abs(p[:,1]+.13)-.03); b_=np.maximum(np.minimum(np.abs(p[:,2]-2.45),np.abs(p[:,2]-3.25))-.020,np.maximum(h,np.abs(p[:,1]+.13)-.028)); sill=box(p,(0,.03,z0-.05),(ww+.14,.10,.035),.012); return np.min([a,mb,b_,sill],0)
        P.append(Part('frame',frame,(-.85,-.20,z0-.12),(.85,.16,4.2),.020,paint('56554f','34343a',.9,seed=seed),1300))
        def glass(p): return np.maximum(np.abs(p[:,1]+.14)-.012,hole(p)-.03)
        def gcol(c):
            x,y,z=c.P.T; u,v=(x+z)/.17,(x-z)/.17; k=np.floor(u)*7+np.floor(v)*13+seed; r=(np.sin(k*12.9)*4375.5)%1; e=np.minimum(np.minimum(u%1,1-u%1),np.minimum(v%1,1-v%1))*.17; b=mix(H('1b2733'),H('43586b'),r); b=mix(b,H('6f8391'),(r>.86)*.8); cx=np.hypot(x*1.0,(z-2.72)*.62)/.42; fig=(cx<1)|((np.abs(x)<.30+.12*(2.45-z))&(z<2.5)); b=mix(b,mix(H('2b2430'),H('4a4252'),r),fig*.8); hd=np.hypot(x,(z-3.02)); b=mix(b,H('5c5a58'),(hd<.125)*.9); b=mix(b,H('08090b'),sst(.10,.05,hd)*bad*.98); halo=np.abs(hd-.19)<.022; b=mix(b,H('6a6758'),halo*.8); b=mix(b,H('07080a'),sst(.011,.006,e)); return dict(c=b,r=.35,e=0.)
        P.append(Part('glass',glass,(-.66,-.17,z0-.04),(.66,-.11,4.15),.02,gcol,160,de=.003))
    for p in P: p.nocull=False
    return P
def candles(n=11,seed=0,R=.34,tall=1.):
    rg=np.random.default_rng(seed); P=[]; pos=[]
    while len(pos)<n:
        a,r=rg.uniform(0,6.28),R*np.sqrt(rg.uniform(0,1)); q=(r*np.cos(a),r*np.sin(a))
        if all(np.hypot(q[0]-k[0],q[1]-k[1])>.062 for k in pos): pos.append(q)
    hs=[(.09+.26*rg.random()**1.6*(1.15-np.hypot(*q)/R*.7))*tall for q in pos]; rs=[rg.uniform(.020,.036) for _ in pos]
    def f(p):
        h2=np.hypot(p[:,0],p[:,1]); n_=fbm(p,6,3,seed); d=np.maximum((p[:,2]-.030*(1-(h2/(R*1.35))**2)*(1+1.0*(n_-.5)))*.6,h2-R*1.25+.16*(n_-.5)*2)
        for (x,y),h,r in zip(pos,hs,rs): e=cyl(p,(x,y,0),(x,y,h),r,.006); e=ss(e,ell(p,(x,y,h+.006),(r*.7,r*.7,.012)),.006); e=su(e,cone(p,(x+r*.9,y,h*.96),(x+r*1.15,y+.01,h*.45),.005,.008),.006); e=su(e,cone(p,(x-r*.6,y-r*.75,h*.93),(x-r*.8,y-r*.9,h*.25),.005,.009),.006); d=su(d,e,.022)
        return d*.85
    def col(c):
        o=WAX(seed)(c); g=np.zeros(c.n)
        for (x,y),h in zip(pos,hs): g=np.maximum(g,np.exp(-np.hypot(c.P[:,0]-x,c.P[:,1]-y)/.035)*sst(h-.11,h,c.P[:,2]))
        o['c']=mix(o['c'],H('e8b25a'),np.clip(g,0,1)*.85); o['e']=np.clip(g,0,1)*.6; return o
    P.append(Part('wax',f,(-R*1.5,-R*1.5,-.005),(R*1.5,R*1.5,.45*tall),.0100,col,200+130*n,de=.0015))
    for i,((x,y),h) in enumerate(zip(pos,hs)): fp=flameP('flame%d'%i,(x,y,h+.004),.062,.0115,('fff0c0','ffc860','e88a28'),1.); fp.tris=44; P.append(fp)
    return P
def altar():
    def tb(p): return np.min([box(p,(0,0,.90),(1.15,.36,.035),.010),box(p,(0,0,.45),(1.00,.27,.43),.01),box(p,(0,0,.05),(1.10,.34,.05),.012)],0)
    def panel(p): u=np.abs(((p[:,0]+1.0)/.5)%1-.5); return np.maximum(tb(p),-np.maximum(np.maximum(np.abs(p[:,0])-.95,.09-(.5-u)*.5),np.maximum(np.abs(p[:,2]-.46)-.27,.262-p[:,1])))
    def cloth(s,t): x=(s-.5)*2*.80; k=(t-.5)*2; a=np.abs(k); y=np.where(a<.55,k/.55*.375,np.sign(k)*(.378+.012*np.sin(x*21+k*2)*sst(.55,.9,a))); z=np.where(a<.55,.944,.944-(a-.55)*.95*(1+.10*np.sin(x*5)+.05*np.sin(x*13))); return np.stack([x,y,z],1)
    def cc(c):
        b=fbm(c.P,6,4,3); col=mix(H('6d675c'),H('918a7b'),b); t=c.S[:,1]; a=np.abs(t-.5)*2; col=mix(col,H('241d1b'),sst(.45,.65,fbm(c.P,5,4,8)+.35*sst(.6,1.,a)-.1)*.85); col=mix(col,H('a08850'),sst(.010,.004,np.abs(a-.90))*.7); return dict(c=col*(.35+.65*c.ao)[:,None]*(1+.15*c.N[:,2:3]),r=.95)
    return [Part('table',panel,(-1.17,-.38,0),(1.17,.38,.95),.013,wd(2,3,.6),900),SP('cloth',cloth,26,18,cc,thick=.008,flip=1)]
def doorstuff():      # ordinary things by the door: folding table, urn, cups, leaflets
    steel=metal('7b7f82','4a4d52',.45,.0,.4,2); P=[pt('top',lambda q: box(q,(0,0,.735),(.76,.36,.016),.010),(0,0,0),(.8,.4,.70,.77),.012,paint('8b8577','6d675b',.8,seed=4),120)]
    def legs(q): s=np.stack([np.abs(q[:,0]),np.abs(q[:,1]),q[:,2]],1); return np.min([chain(s,[(.62,.30,.0),(.60,.30,.72)],[.013,.013]),chain(s,[(.61,0,.18),(.61,.30,.18)],[.010,.010])],0)
    P.append(pt('legs',legs,(0,0,0),(.68,.34,-.01,.74),.0095,metal('4b4d50',None,.6,0,.5,3),420))
    urn=lambda q: np.min([np.maximum(ln(q[:,:2])-np.interp(q[:,2],[0,.02,.04,.30,.33,.36],[.105,.105,.095,.095,.10,.03]),np.maximum(-q[:,2],q[:,2]-.36)),box(q,(0,-.115,.075),(.013,.035,.013),.005),cyl(q,(0,0,.35),(0,0,.40),.016,.004)],0); P.append(pt('urn',urn,(-.42,.06,.752),(.12,.17,-.01,.42),.0075,steel,520))
    def cups(q): d=np.full(len(q),9.); 
    def cp(q):
        d=np.full(len(q),9.)
        for x,y,h in((0,0,.26),(.10,.03,.15),(.02,-.13,.095)): d=np.minimum(d,np.maximum(np.hypot(q[:,0]-x,q[:,1]-y)-(.036+.004*((q[:,2]/.022)%1)*(h>.1)+.01*q[:,2]),np.maximum(-q[:,2],q[:,2]-h)))
        return d
    P.append(pt('cups',cp,(-.13,.08,.752),(.16,.19,-.01,.28),.0065,paint('a8a294','7c776b',.9),420))
    P.append(pt('leaf',lambda q: np.min([box(q,(0,0,.012),(.075,.105,.012),.002),box(q,(.18,.03,.008),(.075,.105,.008),.002,rz(.25)),box(q,(.10,-.17,.004),(.105,.075,.004),.001,rz(-.3))],0),(.30,.06,.752),(.33,.28,-.01,.04),.0065,lambda c: paint('8d8a80','6d6a62',.95,extra=lambda cx,col: mix(col,H('2c2c30'),((np.sin(cx.P[:,1]*2*np.pi/.022)>.45)&(np.abs((cx.P[:,0]-.30))<.055)&(cx.N[:,2]>.7))*.6))(c),160))
    return P
def static(name,parts,res,ao=.45,rays=24,cullit=True):
    _=[setattr(p,'nocull',True) for p in parts] if not cullit else 0
    bake2(name,parts,res,ao=ao,floor=None,rays=rays); V,N,uv,F,tri,bar=[GEO[k] for k in('V','N','uv','F','tri','bar')]; T,w=tangents(V,N,uv,F)
    def st(path,nm,V,N,T,w,uv,F,o,ww,col,nmap,orm,jpg): pass
    rb._STATIC=True; finish(name,lambda n,P: {'root':np.ones(len(P))},res,res//2 if res>512 else res,hard=True)
KIT=dict(pew=lambda: (pew(0,1),1024),pewb=lambda: (pew(1.,2),1024),flag=lambda: (flag(0,1),1024),flagb=lambda: (flag(1.,2),1024),runner=lambda: (runner(0,1),512),runnerb=lambda: (runner(1,2),512),wall=lambda: (wall('win',1),1024),wallb=lambda: (wall('win',2,bad=1.),1024),wallc=lambda: (wall('altar',3,bad=.8),1024),candles=lambda: (candles(11,1),512),candles2=lambda: (candles(7,5,.24,.8),512),altar=lambda: (altar(),1024),door=lambda: (doorstuff(),512))
if __name__=='__main__':
    for k in sys.argv[1:]: P,r=KIT[k](); static('pw_'+k,P,r)

"""Five realms, one kit each: 3 m floor tiles, 3 m wall bays (a door-side one and a deep one), the solids the game already has, litter, pickups, weapons. python3 realms.py <piece>...   Standing pieces are seen from -y."""
from apt import *
def floorT(name,hgt,col,W=3.0):
    def f(s_,t): x=(s_-.5)*W; y=(t-.5)*W; return np.stack([x,y,hgt(np.clip(x,-W/2+1e-4,W/2-1e-4),np.clip(y,-W/2+1e-4,W/2-1e-4))],1)
    p=SP(name,f,4,4,col,flip=1); m0=p.mesh; g=lambda a,b: hgt((np.clip(a,0,1)-.5)*W,(np.clip(b,0,1)-.5)*W)
    def PN(a,b,side=1.): P=f(a,b); e=.004/W; return P,nz(np.stack([-(g(a+e,b)-g(a-e,b))/.008,-(g(a,b+e)-g(a,b-e))/.008,np.ones(len(a))],1))
    p.PN=PN
    def mesh(k=1): V,N,F,S=m0(k); V=V.copy(); V[:,2]=0 if k==1 else V[:,2]; N=np.tile(A([0,0,1.]),(len(V),1)) if k==1 else N; return V,N,F,S
    p.mesh=mesh; p.nocull=True; p.h=hgt; return [p]
def edge(fn,seed=2):
    """the tile where the ordinary floor gives way to the deep one: deep on the +y side"""
    a,b=fn(0)[0],fn(1)[0]
    def m(x,y): q=T4(np.stack([x,y*0,x*0],1)); q2=np.stack([np.cos(x*2*np.pi/3)*.48,np.sin(x*2*np.pi/3)*.48,y],1); e=y+1.5*(fbm(q2,2.2,4,seed)-.5)*np.clip(1.5-np.abs(y),0,1)*2.2; return sst(-.06,.06,e)
    def col(c): k=m(c.P[:,0],c.P[:,1]); A_,B_=a.col(c),b.col(c); return dict(c=mix(A_['c'],B_['c'],k),r=A_['r']*(1-k)+B_['r']*k)
    return floorT('fl',lambda x,y: (lambda k: a.h(x,y)*(1-k)+b.h(x,y)*k)(m(x,y)),col)
def T4(P,W=3.0,k=1.):       # a point that wraps, for noise with no seam
    a,b=P[:,0]*2*np.pi/W,P[:,1]*2*np.pi/W; r=W/(2*np.pi)*k; ca,sa,cb,sb=np.cos(a)*r,np.sin(a)*r,np.cos(b)*r,np.sin(b)*r; return np.stack([ca+.35*sb,sa+.31*cb,cb-.33*sa+.7*sb],1)
def grid(x,y,g,W=3.0): i,j=np.floor((x+W/2)/g),np.floor((y+W/2)/g); fx,fy=(x+W/2)-i*g,(y+W/2)-j*g; n=round(W/g); return np.minimum(np.minimum(fx,g-fx),np.minimum(fy,g-fy)),i%n,j%n
rnd=lambda i,j,s=0.: (np.sin(i*12.989+j*78.233+s*3.7)*43758.5453)%1
AOC=lambda c,b,k=.5: b*(k+(1-k)*c.ao)[:,None]
def wallbay(front,col,W=3.0,Hh=2.8,tris=500,res=.03,lo=-.14): return [Part('wall',lambda p: np.maximum(front(p),p[:,1]-.10),(-W/2,lo,0),(W/2,.12,Hh),res,col,tris,de=.004,cve=.02)]
def panels(p,W,n,z0,z1,m=.09,dep=.02): u=((p[:,0]+W/2)/(W/n))%1; e=np.minimum(u,1-u)*W/n; return dep*sst(m,m+.012,np.minimum(e,np.minimum(p[:,2]-z0,z1-p[:,2])))
def fall(k,c,n): return AOC(c,k)*(1+.10*c.N[:,2:3])
def lowwall(base,cap): return [Part('low',lambda p: np.minimum(box(p,(0,0,.27),(1.51,.29,.27),.01),box(p,(0,0,.56),(1.51,.32,.045),.012)),(-1.53,-.34,-.01),(1.53,.34,.62),.03,lambda c: (lambda k: dict(c=AOC(c,mix(base(c),H(cap)*(.7+.5*fbm(c.P,9,3,4))[:,None],k)),r=.8))(sst(.50,.515,c.P[:,2])),60)]
# ------------------------------------------------------------------ the Cellar Casino: a bar's cellar, then crimson
def cfloor(deep):
    def h(x,y): e,i,j=grid(x,y,.5 if not deep else .75); return -.004*sst(.007,.001,e) if not deep else x*0
    def col(c):
        q=T4(c.P); x,y=c.P[:,0],c.P[:,1]; n=fbm(q,3.2,4,3); n2=fbm(q,13,3,5)
        if not deep:
            e,i,j=grid(x,y,.5); b=mix(H('2b2326'),H('5a4a44'),((i+j)%2)); b=b*(.80+.25*rnd(i,j,1)+.25*(n2-.4))[:,None]; b=mix(b,H('17110f'),sst(.56,.72,n)*.7); b=mix(b,H('100c0c'),sst(.008,.002,e)*.9); return dict(c=AOC(c,b),r=.45)
        g=.75; e,i,j=grid(x,y,g); u,v=((x+1.5)%g)/g-.5,((y+1.5)%g)/g-.5; r=np.hypot(u,v); a=np.arctan2(v,u); b=mix(H('34121b'),H('561a27'),n); fl=np.abs(r-.24-.10*np.cos(a*4)); b=mix(b,H('9a6f35'),sst(.030,.016,fl)*.8); b=mix(b,H('7e1f30'),(r<.12)*.9); r2=np.hypot(np.abs(u)-.5,np.abs(v)-.5); b=mix(b,H('1c0c13'),sst(.20,.18,r2)*.8); b=mix(b,H('9a6f35'),sst(.020,.010,np.abs(r2-.19))*.7); b=mix(b,H('1a0b10'),sst(.58,.74,fbm(q,2.1,4,9))*.7); return dict(c=AOC(c,b*(.8+.35*n2)[:,None]),r=.97)
    return floorT('fl',h,col)
def cwall(deep):
    W=3.0
    if not deep:       # brick, a painted dado, a pipe run
        br=lambda p: np.minimum(np.abs(((p[:,2]/.085)%1)-.5)*-.085+.0425,(lambda u: np.minimum(u,1-u)*.25)(((p[:,0]+1.5)/.25+(np.floor(p[:,2]/.085)%2)*.5)%1))
        def fr(p): return -p[:,1]-.012*sst(.004,.010,br(p))-.010*(fbm(p,3,3,2)-.5)-.02*sst(.95,.93,p[:,2])
        def col(c): i,j=np.floor((c.P[:,0]+1.5)/.25+(np.floor(c.P[:,2]/.085)%2)*.5),np.floor(c.P[:,2]/.085); n=fbm(c.P,3,4,4); b=mix(H('4a3330'),H('7a5547'),np.clip(rnd(i%12,j)*.7+.4*(n-.3),0,1)); b=mix(b,H('2a2020'),sst(.010,.004,br(c.P))*.8); pa=sst(.94,.93,c.P[:,2])*sst(.70,.60,n); b=mix(b,mix(H('3d1a22'),H('59232c'),n),pa*.9); b=mix(b,H('c0a06a'),(np.abs(c.P[:,2]-.965)<.016)*.6); b=b*(1-.45*sst(1.7,2.8,c.P[:,2])-.35*sst(.3,0,c.P[:,2]))[:,None]; return dict(c=fall(b,c,n),r=.9)
        P=wallbay(fr,col,tris=520); st=metal('6d5a48','352a24',.55,.4,.7,3); return P+[tubeP('pp',[A((-1.5,-.10,2.30)),A((1.5,-.10,2.30))],[.055]*2,st,7,2),tubeP('pq',[A((-1.5,-.08,2.46)),A((.6,-.08,2.46)),A((.6,-.08,2.8))],[.03]*3,st,6,2)]
    def fr(p): x,z=p[:,0],p[:,2]; fo=.045*np.abs(np.sin(x*2*np.pi/.5*.5+.5*np.sin(z*1.3)))**.7+.012*np.sin(x*2*np.pi/.25+2*z); d=-p[:,1]-np.where(z>.62,fo+.02,.045-panels(p,3.0,4,.12,.56,.07)); return np.minimum(d*.6,np.maximum(np.abs(z-.64)-.030,-p[:,1]-.095))
    def col(c): x,z=c.P[:,0],c.P[:,2]; n=fbm(c.P*A([1,1,.25]),7,4,4); b=mix(H('3a0c18'),H('7c1c2e'),np.clip(n+c.cv*.2+.1,0,1)); b=np.where((z<.62)[:,None],mix(H('241418'),H('46292a'),fbm(c.P*A([1,1,.2]),12,3,6)),b); b=mix(b,H('b08040')*(.6+.6*n)[:,None],sst(.036,.030,np.abs(z-.64))*.9); b=mix(b,H('b08040'),(np.abs(z-2.62)<.03)*.6); b=b*(1-.55*sst(1.6,2.8,z))[:,None]; return dict(c=fall(b,c,n),r=.8)
    return wallbay(fr,col,tris=900,res=.026)
def neon():
    """crimson tube on the wall: a line, then the four suits. 2.4 m"""
    N=lambda c: dict(c=np.tile(H('ff5a6e'),(c.n,1)),r=.3); P=[tubeP('a',[A((-1.2,-.10,0)),A((-.55,-.10,0))],[.026]*2,N,6,2),tubeP('b',[A((.55,-.10,0)),A((1.2,-.10,0))],[.026]*2,N,6,2)]
    def loop(n,pts,x): P.append(tubeP(n,[A((x+a*.13,-.10,b*.15)) for a,b in pts+pts[:2]],[.017]*(len(pts)+2),N,5,2))
    loop('dia',[(0,1),(.8,0),(0,-1),(-.8,0)],-.33); t=np.linspace(0,6.28,11)[:-1]; loop('hea',[(1.0*np.sin(k)**3,(13*np.cos(k)-5*np.cos(2*k)-2*np.cos(3*k)-np.cos(4*k))/15) for k in t],-.11); loop('spa',[(1.0*np.sin(k)**3,-(13*np.cos(k)-5*np.cos(2*k)-2*np.cos(3*k)-np.cos(4*k))/15) for k in t],.11); loop('dib',[(0,1),(.8,0),(0,-1),(-.8,0)],.33); return P
def chips(pre,x,y,z,n,cc): return [pt(pre+'%d'%i,lambda q: cyl(q,(0,0,0),(0,0,.016*n[i]),.036,.002),(x+.085*i,y+.02*np.sin(i*3),z),(.04,.04,-.004,.016*n[i]+.004),.010,(lambda cl: (lambda c: dict(c=mix(H(cl)*(.6+.5*c.ao)[:,None],H('cdbfa2'),((np.sin(np.arctan2(c.N[:,1],c.N[:,0])*4)>.6)&(np.abs(c.N[:,2])<.5))*.8)*(1-.5*(np.abs(((c.P[:,2]-z)/.016)%1-.5)>.42))[:,None],r=.5)))(cc[i%len(cc)]),30) for i in range(len(n))]
def cards(pre,L): return [pt(pre+'%d'%i,lambda q: box(q,(0,0,.003),(.045,.063,.004),.001),(x,y,z),(.05,.068,-.004,.010),.009,(lambda red,x,y,w: (lambda c: (lambda q: dict(c=mix(H('cfc4aa')*(.75+.3*c.ao)[:,None],H('a11d28' if red else '1b181b'),(np.abs(q[:,0])*1.2+np.abs(q[:,1])<.026)|((np.abs(q[:,0]+.030)<.007)&(np.abs(q[:,1]-.045)<.010))),r=.6))((c.P-A((x,y,0)))@rz(w))))(i%2,x,y,w),12,w) for i,(x,y,z,w) in enumerate(L)]
def ctable(bad):
    """2.0 x 1.3 x .8 card table"""
    lg=lambda p: np.min([box(p,(0,0,.36),(.86,.50,.34),.02)-0*p[:,0],box(p,(0,0,.06),(.92,.56,.06),.01)],0)
    bodyc=wd2(('43262a','231317'),2,3,.5*bad); P=[Part('body',lambda p: lg(p)+panels(np.stack([p[:,0],p[:,1],p[:,2]],1),1.8,4,.16,.64,.05,.018),(-.94,-.58,0),(.94,.58,.72),.03,bodyc,260)]
    def top(p): d=box(p,(0,0,.755),(1.0,.65,.045),.03); return np.maximum(d,-box(p,(0,0,.80),(.90,.55,.012),.02))
    def tc(c):
        x,y,z=c.P.T; n=fbm(c.P,12,3,2); inr=(np.maximum(np.abs(x)-.90,np.abs(y)-.55)<0)&(c.N[:,2]>.5); b=mix(H('6b1626'),H('8f2234'),n); r=np.hypot(x,(y-.75)*1.2); b=mix(b,H('c9a25a'),(np.abs(r-.72)<.008)*.8); b=mix(b,H('c9a25a'),(np.abs(r-1.02)<.006)*.6); 
        for k in range(5): a=-.9+.45*k; cx,cy=.88*np.sin(a),.75-.88*np.cos(a)/1.2; b=mix(b,H('c9a25a'),(np.abs(np.maximum(np.abs(x-cx)-.055,np.abs(y-cy)-.075))<.005)*.8)
        if bad: b=mix(b,H('2b0a10'),sst(.55,.62,fbm(c.P,4,4,8))*.8)
        lt=mix(H('3a2018'),H('5e3626'),fbm(c.P,30,2,5)); return dict(c=AOC(c,np.where(inr[:,None],b,lt)),r=np.where(inr,.97,.45))
    P.append(Part('top',top,(-1.02,-.67,.70),(1.02,.67,.81),.020,tc,300)); P+=chips('ch',-.62,.36,.79,[5,8,3,6],['8c2430','2b2a30','a9853f']); P+=cards('cd',[(-.35,-.18,.79,.2),(-.27,-.16,.79,-.1),(.30,-.10,.79,.4),(.38,-.12,.79,.1),(.05,.22,.79,1.2)]+([(.6,.3,.79,2.),(.55,-.35,.79,.9)] if bad else []))
    P.append(pt('gl',lambda q: np.maximum(np.maximum(ln(q[:,:2])-.036,np.abs(q[:,2]-.045)-.045),.030-ln(q[:,:2])-(q[:,2]<.01)-(q[:,2]<.05)*(q[:,2]>.01)*1.),(.70,-.28,.79) if not bad else (.70,-.28,.826),(.04,.04,0,.095),.007,paint('8d5a24','c9a56a',.15),80,0,None if not bad else rx(1.571))); return P
def slot():
    """.8 x 1.0 x 1.5, faces -y"""
    red=paint('7a1626','3f0b14',.35,seed=3); gd=metal('b98f45','5c431f',.35,.5,.6,4)
    P=[Part('b',lambda p: np.maximum(np.minimum(box(p,(0,.05,.75),(.39,.44,.75),.05),box(p,(0,-.12,.34),(.39,.36,.34),.03)),-np.minimum(box(p,(0,-.42,.99),(.30,.12,.21),.02),box(p,(0,-.50,.24),(.26,.10,.10),.02))),(-.42,-.52,0),(.42,.52,1.53),.026,red,380)]
    def rc(c): x,z=c.P[:,0],c.P[:,2]; k=np.floor((x+.29)/.193); u=(x+.29)-k*.193-.097; b=H('cfc2a0')*(1-.75*np.abs((z-.99)/.21)**2.)[:,None]; r=np.hypot(u,(z-.99-.0*k)); s=np.where(k==1,np.abs(u)*1.4+np.abs(z-.99)<.075,r<.058); b=mix(b,H('b01c2c'),s*1.); b=mix(b,H('1c1416'),(np.abs(np.abs(u)-.092)<.010)*1.); return dict(c=b,r=.3)
    P.append(Part('reel',lambda p: box(p,(0,-.285,.99),(.30,.02,.21),.004),(-.32,-.32,.76),(.32,-.25,1.22),.03,rc,16)); P.append(Part('trim',lambda p: np.min([np.maximum(np.abs(np.maximum(np.abs(p[:,0])-.31,np.abs(p[:,2]-.99)-.22))-.018,np.abs(p[:,1]+.395)-.02),box(p,(0,-.46,.66),(.36,.05,.02),.008),box(p,(0,-.48,.125),(.28,.04,.018),.006)],0),(-.38,-.54,.08),(.38,-.36,1.25),.016,gd,260))
    P+=[tubeP('arm',[A((.41,-.05,.75)),A((.47,-.05,.80)),A((.47,-.10,1.12))],[.018]*3,gd,6,3),pt('kb',lambda q: ell(q,(0,0,0),(.045,.045,.045)),(.47,-.10,1.15),(.05,.05,-.05,.05),.014,paint('1d1518',None,.2),40),Part('crown',lambda p: np.maximum(np.maximum(np.abs(p[:,0])-.33+.3*np.maximum(p[:,2]-1.36,0),np.abs(p[:,2]-1.34)-.085),np.abs(p[:,1]+.395)-.018),(-.36,-.43,1.22),(.36,-.36,1.46),.016,lambda c: dict(c=np.tile(H('ff5a6e'),(c.n,1))*(.9+.1*np.sin(c.P[:,0]*60))[:,None],r=.3),40)]; return P
def vault():
    st=metal('5c5f66','2b2d32',.45,.5,.8,3); gd=metal('b98f45','5c431f',.35,.5,.6,4)
    return [Part('b',lambda p: np.minimum(box(p,(0,.02,.5),(.49,.46,.49),.02),box(p,(0,-.45,.5),(.41,.045,.40),.012)),(-.51,-.51,0),(.51,.5,1.01),.028,st,240),Part('w',lambda p: np.min([np.maximum(np.abs(np.hypot(p[:,0]-.0,p[:,2]-.52)-.13)-.014,np.abs(p[:,1]+.56)-.014)]+[np.maximum(np.maximum(np.abs((p[:,0])*np.cos(a)+(p[:,2]-.52)*np.sin(a))-.010,np.hypot(p[:,0],p[:,2]-.52)-.17),np.abs(p[:,1]+.56)-.010) for a in(0,1.047,2.094)]+[cyl(p,(0,-.58,.52),(0,-.47,.52),.035,.006),cyl(p,(.27,-.53,.70),(.27,-.48,.70),.05,.006)],0),(-.2,-.60,.32),(.34,-.46,.77),.012,gd,420),Part('hg',lambda p: np.min([cyl(p,(-.43,-.47,z),(-.43,-.47,z+.14),.035,.006) for z in(.18,.68)],0),(-.48,-.52,.16),(-.38,-.42,.84),.014,gd,60)]
def roul():
    """the wheel painted into the floor under Gus: 5.7 m across"""
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; r=np.hypot(x,y); a=np.arctan2(y,x)/(2*np.pi)*24; k=np.floor(a)%24; u=a%1; n=fbm(c.P,3,4,3); b=mix(H('2a1115'),H('3c1a1e'),n); w=(r>2.25)&(r<2.80); b=np.where(w[:,None],np.where(((k%2)==0)[:,None],H('8a1a2c'),H('1a1417'))*(.8+.4*n)[:,None],b); g=H('b98f45')*(.6+.6*fbm(c.P,9,3,5))[:,None]; b=mix(b,g,np.clip((np.abs(r-2.25)<.03)+(np.abs(r-2.80)<.035)+w*(np.minimum(u,1-u)*r*.26<.014)+(np.abs(r-.5)<.03)+(np.abs(np.abs(np.sin(a*np.pi/3))*r-0)<.030)*(r<1.6)*(r>.5)+(np.abs(r-1.6)<.02),0,1)*.9); b=mix(b,H('140a0c'),sst(.56,.72,fbm(c.P,1.6,4,8))*.6); return dict(c=b,r=.5)
    p=SP('ro',lambda s,t: np.stack([t*2.85*np.cos(s*2*np.pi),t*2.85*np.sin(s*2*np.pi),.008+0*s],1),28,4,col,flip=-1); p.nocull=True; return [p]
def cmess(): rg=np.random.default_rng(4); return cards('c',[(rg.uniform(-.7,.7),rg.uniform(-.7,.7),0.,rg.uniform(0,6)) for i in range(11)])+chips('a',-.3,.2,0,[1,3,1],['8c2430','2b2a30'])+chips('b',.35,-.35,0,[2,1],['a9853f'])+[pt('bt',bottle((0,0,0),.26,.038)[0].f,(.1,.5,.038),(.05,.05,0,.27),.009,paint('4a2a1a',None,.2),80,1.,rx(1.571))]
def cchips(): return chips('l',-.13,0,0,[4,7,5,2],['8c2430','2b2a30','c79a48'])+chips('m',-.09,.09,0,[6,3,8],['c79a48','8c2430'])
def coil(cc='a86a38',n=5,r=.17): t=np.linspace(0,2*np.pi*n,n*12); return [tubeP('w',[A(((r+.012*np.sin(k*1.7))*np.cos(k),(r+.012*np.cos(k*2.3))*np.sin(k),.02+.10*k/t[-1]+.008*np.sin(k*3))) for k in t],[.011]*len(t),metal(cc,None,.35,.5,.5,3),5,1)]
def cglass(): return [shards()[i] for i in range(len(shards()))]
def die():
    def col(c): a=np.abs(c.P-A([0,0,.15])); k=np.argmax(np.abs(c.N),1); q=c.P-A([0,0,.15]); u=np.where(k==0,q[:,1],q[:,0]); v=np.where(k==2,q[:,1],q[:,2]); d=np.minimum(np.hypot(np.abs(u)-.075,np.abs(v)-.075),np.where(k==1,9,np.hypot(u,v))); return dict(c=AOC(c,mix(H('b9ab8c')*(.8+.4*fbm(c.P,12,3,2))[:,None],H('7a1020'),sst(.030,.026,d))),r=.35)
    return [Part('d',lambda p: np.maximum(box(p,(0,0,.15),(.15,.15,.15),.03),(np.abs(p[:,0])+np.abs(p[:,1])+np.abs(p[:,2]-.15)-.40)*.6),(-.16,-.16,-.01),(.16,.16,.31),.014,col,90)]
def coin(): return [pt('coin',lambda q: np.minimum(cyl(q,(0,-.016,0),(0,.016,0),.215,.006),np.maximum(np.abs(np.hypot(q[:,0],q[:,2])-.185)-.012,np.abs(q[:,1])-.024)),(0,0,0),(.225,.03,-.225,.225),.012,metal('c89a3c','6d4c1c',.3,.6,.6,2),160)]
def duster(L=.35):
    gd=metal('c08f42','5a3c1a',.35,.5,.8,5); return [Part('d',lambda p: np.min([np.sqrt((np.hypot((p[:,0]),(p[:,2]-z))-.040)**2+p[:,1]**2)-.014 for z in(-.105,-.035,.035,.105)]+[cyl(p,(-.075,0,-.12),(-.075,0,.12),.016,.004)]+[cone(p,(.045,0,z),(.085,0,z),.014,.004) for z in(-.105,-.035,.035,.105)],0),(-.10,-.03,-.17),(.09,.03,.17),.0085,gd,520),Part('g',lambda p: np.maximum(np.hypot(p[:,0]+.02,p[:,2])-.055,np.abs(p[:,1]+.018)-.006),(-.08,-.03,-.06),(.04,-.005,.06),.009,lambda c: dict(c=mix(H('8a1a2c'),H('1a1417'),(np.sin(np.arctan2(c.P[:,2],c.P[:,0]+.02)*8)>0)*1.),r=.3),60)]
# ------------------------------------------------------------------ the Quarry: a building site at the gate, living rock below
EMB=lambda n: mix(H('b8400f'),H('ff9a3c'),n)
def crk_(P,s,f=1.5): q=T4(P); k=wor(q+.16*np.stack([fbm(q,3.,3,s+1)-.5,fbm(q,3.,3,s+2)-.5,fbm(q,3.,3,s+5)-.5],1),f,s); return k[1]-k[0]
def qfloor(deep):
    def h(x,y):
        P=np.stack([x,y,x*0],1); q=T4(P)
        if deep: return -.03*sst(.07,.0,crk_(P,7))+.02*(fbm(q,2,3,4)-.5)
        return .012*(fbm(q,9,3,2)-.5)
    def col(c):
        q=T4(c.P); x,y=c.P[:,0],c.P[:,1]; n=fbm(q,2.4,4,3); n2=fbm(q,15,3,5)
        if not deep:
            b=mix(H('3a322a'),H('6a5a48'),np.clip(n*1.2-.05,0,1))*(.72+.5*n2)[:,None]; b=mix(b,H('26201b'),sst(.60,.72,fbm(q,1.3,4,9))*.6); k=wor(q,9,8); b=mix(b,H('8a7d6c')*(.6+.5*n2)[:,None],sst(.22,.14,k[0])*sst(.45,.6,n)*.8); return dict(c=AOC(c,b),r=.95)
        k=crk_(c.P,7); b=mix(H('24201f'),H('4c4440'),np.clip(n*1.2-.05,0,1))*(.75+.45*n2)[:,None]; b=mix(b,H('0b0908'),sst(.10,.03,k)); hot=sst(.045,.010,k)*sst(.60,.72,fbm(q,1.0,3,11)); b=mix(b,EMB(sst(.03,.0,k)),hot); return dict(c=b,r=.9)
    return floorT('fl',h,col)
def qwall(deep):
    if not deep:        # corrugated site hoarding on posts
        def fr(p): return np.minimum((-p[:,1]-.022*np.sin(p[:,0]*2*np.pi/.125)*sst(.0,.04,np.abs(((p[:,0]+1.5)/1.5)%1-.5)*-1+.49))*.7,np.minimum(np.maximum(np.minimum(np.abs(p[:,2]-.35),np.abs(p[:,2]-1.95))-.045,-p[:,1]-.07),9))
        def col(c): x,z=c.P[:,0],c.P[:,2]; n=fbm(c.P*A([1,1,.3]),4,4,4); sh=np.floor((x+1.5)/1.5); b=mix(H('3f4a4c'),H('66706c'),np.clip(n+.12*sh,0,1)); b=mix(b,H('6d3c20'),sst(.52,.66,fbm(c.P*A([1,1,.5]),3,4,6)+.18*sst(.5,.0,z))*.85); b=mix(b,H('b58a2a'),(np.abs(z-1.35)<.17)*(((x+z)*4%1)<.5)*.65*(n<.62)); b=mix(b,H('191512'),(np.abs(z-1.35)<.17)*(((x+z)*4%1)>=.5)*.65*(n<.62)); return dict(c=fall(b*(1-.35*sst(1.6,2.4,z))[:,None],c,n),r=.8)
        return [Part('wall',lambda p: np.maximum(np.maximum(fr(p),p[:,1]-.05),p[:,2]-2.35),(-1.5,-.12,0),(1.5,.07,2.4),.022,col,900,de=.004,cve=.02)]
    def fr(p): n=fbm(p*A([1,1,1.3]),1.3,4,9); st=np.floor(p[:,2]/.9+n); d=-p[:,1]-.16*(n-.4)-.05*(st%2)-.06*(fbm(p,4,3,3)-.5); dr=np.abs(((p[:,0]+1.5)/.375)%1-.5)*.375; return np.maximum(d,-9)*.7+.018*sst(.02,.008,.1875-dr)*sst(.45,.55,n)
    def col(c): n=fbm(c.P,2.2,4,4); n2=fbm(c.P,12,3,5); z=c.P[:,2]; b=mix(H('2c2724'),H('655a51'),np.clip(n+c.cv*.25,0,1))*(.75+.45*n2)[:,None]; k=wor(c.P*A([1,0,.7]),1.4,5); g=k[1]-k[0]; hot=sst(.06,.012,g)*sst(1.7,.4,z+.8*(n-.5)); b=mix(b,EMB(sst(.03,0,g)),hot*sst(.40,.55,fbm(c.P,1.2,3,8))); b=b*(1-.55*sst(1.4,2.8,z))[:,None]; return dict(c=fall(b,c,n),r=.92)
    return [Part('wall',lambda p: np.maximum(fr(p),p[:,1]-.10),(-1.52,-.32,-.02),(1.52,.12,2.8),.04,col,700,de=.006,cve=.04)]
RK=lambda seed,hot=.0: (lambda c: (lambda n,n2,k: dict(c=mix(AOC(c,mix(H('3a332e'),H('857a6c'),np.clip(n+c.cv*.35-.05,0,1))*(.75+.45*n2)[:,None],.4)*(1+.15*c.N[:,2:3]),EMB(k*0+.4),hot*sst(.05,.012,k)*sst(.5,.6,fbm(c.P,1.2,2,seed+4))),r=.92))(fbm(c.P,2.6,4,seed),fbm(c.P,16,3,seed+1),(lambda w: w[1]-w[0])(wor(c.P,1.8,seed+2))))
def block(hx,hy,hz,seed,hot=0.):
    def f(p): n=fbm(p,2.2,3,seed); q=p+.05*(np.stack([fbm(p,1.7,3,seed+1),fbm(p,1.7,3,seed+2),fbm(p,1.7,3,seed+3)],1)-.5); d=box(q,(0,0,hz/2),(hx,hy,hz/2),.03); d=np.maximum(d,(np.abs(q[:,0])/hx+np.abs(q[:,1])/hy+q[:,2]/hz-2.62+.35*(n-.5))*.28); dr=np.minimum(np.hypot(((q[:,0]+9*hx)%.3)-.15,np.abs(q[:,1])-hy),9); return np.maximum(d,-(dr-.022))+.02*(fbm(p,7,3,seed+4)-.5)
    return [Part('b',f,(-hx-.06,-hy-.06,-.01),(hx+.06,hy+.06,hz+.06),.035,RK(seed,hot),520)]
def fissure():
    def col(c): x,y=c.P[:,0],c.P[:,1]; w=.26*(1-(x/1.65)**4)*(.6+.9*fbm(c.P,2.2,3,3)); d=np.abs(y-.10*np.sin(x*3))-w; n=fbm(c.P,6,3,4); b=mix(H('0c0908'),EMB(np.clip(-d*5,0,1)*(.4+.8*n)),sst(.02,-.05,d)); return dict(c=b,r=.9)
    def f(s,t): x=(s-.5)*3.4; y0=.05+.36*(1-(np.abs(s-.5)*2)**3)*(.75+.5*fbm(np.stack([x,t*0+np.sign(t-.5),t*0],1),2.5,3,6)); return np.stack([x,(t-.5)*2*y0,.010+0*s],1)
    p=SP('fi',f,14,4,col,flip=1); p.nocull=True; return [p]
def tracks():
    def col(c): x,y=c.P[:,0],c.P[:,1]; n=fbm(c.P,4,4,3); return dict(c=mix(H('2a241e'),H('4a4036'),np.clip(n*.8+.35*(np.sin((y+np.abs(x-np.round(x))*1.)*2*np.pi/.14)>.1),0,1)),r=.95)
    P=[]
    for s_ in(-1,1): p=SP('t%d'%s_,lambda a,t,s_=s_: (lambda y,w: np.stack([s_*.66+.35*np.sin(y*.5)+(a-.5)*w,y,.008+0*a],1))((t-.5)*7.0,.24*np.clip(np.minimum(t,1-t)*9,.05,1)),2,22,col,flip=1); p.nocull=True; P.append(p)
    return P
def qmess():
    P=[]; rg=np.random.default_rng(12)
    for i in range(11): x,y=rg.uniform(-.75,.75,2); s=rg.uniform(.04,.14); P.append(rock('rk%d'%i,(x,y,s*.4),(s,s*.8,s*.6),['6c6258','554c44'][i%2],i,40))
    P.append(pt('cone',lambda q: np.minimum(np.maximum(cone(q,(0,0,.0),(0,0,.40),.115,.022),-q[:,2]),box(q,(0,0,.012),(.16,.16,.012),.006)),(.3,.1,.03),(.18,.18,-.01,.45),.013,lambda c: dict(c=AOC(c,mix(H('a8461c')*(.6+.6*fbm(c.P,9,3,2))[:,None],H('b9b2a4'),((np.abs(((c.P-A((.3,.1,.03)))@rx(1.4))[:,2]-.24)<.04))*1.)),r=.7),130,.6,rx(1.4))); return P
def rubble(): return [rock('r%d'%i,(x,y,s*.5),(s,s*.85,s*.75),'6e645a',30+i,90) for i,(x,y,s) in enumerate(((-.2,.0,.27),(.22,.12,.22),(.12,-.24,.17),(-.34,.26,.12),(.42,-.1,.12)))]
RST=lambda s=3: metal('8a5638','3c2317',.75,.2,.7,s)
def rebar(n=6): return [tubeP('b%d'%i,[A((-.32+.03*(i%3),-.05+.035*(i%4),.018+.032*(i//4))),A((.34-.03*(i%2),-.02+.03*(i%4),.018+.032*(i//4)))],[.014]*2,RST(i),6,2) for i in range(n)]+[tubeP('ti',[A((0+.0*np.cos(t),.075*np.cos(t),.04+.05*np.sin(t))) for t in np.linspace(0,6.28,11)],[.006]*11,RST(8),5,1)]
def chisel(): return [pt('c',lambda q: np.minimum(cyl(q,(-.20,0,0),(.10,0,0),.018,.003),np.maximum(np.abs(q[:,2])-np.interp(q[:,0],[.08,.26],[.018,.002]),np.maximum(np.abs(q[:,1])-np.interp(q[:,0],[.08,.26],[.018,.045]),np.maximum(q[:,0]-.26,.08-q[:,0])))),(0,0,.022),(.28,.05,-.025,.025),.009,metal('8d9094','3e4146',.4,.5,.8,3),160,.4),pt('h',lambda q: cyl(q,(-.25,0,0),(-.19,0,0),.032,.008),(0,0,.022),(.27,.04,-.04,.04),.010,RST(2),40,.4)]
def chain_(): return [pt('lk%d'%i,lambda q,i=i: np.sqrt((np.sqrt((q[:,0] if i%2 else q[:,1])**2+np.maximum(np.abs(q[:,2])-.024,0)**2)-.024)**2+(q[:,1] if i%2 else q[:,0])**2)-.0095,(a+b)/2,(.042,.042,-.062,.062),.0095,RST(i%3),44,0.,aim(a,b,(0,0,1))) for i,(a,b) in enumerate((lambda q: [(A(q[k]),A(q[k+1])) for k in range(len(q)-1)])([((.24-.010*k)*np.cos(k*.42)*1.,(.24-.010*k)*np.sin(k*.42),.022+.010*(k%2)) for k in range(20)]))]
def sledge(L=1.1,head=False):
    hd=pt('hd',lambda q: np.maximum(box(q,(0,0,0),(.135,.055,.055),.012),(np.abs(q[:,1])+np.abs(q[:,2])-.088)*.7),(0,0,.0 if not head else .06),(.15,.07,-.07,.07),.012,metal('6a6c70','2a2b2e',.55,.4,.9,3),160)
    if head: return [hd,pt('st',lambda q: cyl(q,(0,0,0),(0,0,.16),.022,.004),(0,0,.05),(.03,.03,-.0,.18),.009,wd2(PINE,2,2),40)]
    hd=pt('hd',lambda q: np.maximum(box(q,(0,0,0),(.135,.055,.055),.012),(np.abs(q[:,1])+np.abs(q[:,2])-.088)*.7),(0,0,L/2-.06),(.15,.07,-.07,.07),.012,metal('6a6c70','2a2b2e',.55,.4,.9,3),160)
    return [Part('sh',lambda p: np.maximum(np.hypot(p[:,0]*.85,p[:,1])-.020-.006*sst(-.3,-.5,p[:,2]),np.abs(p[:,2])-L/2),(-.04,-.04,-L/2-.01),(.04,.04,L/2+.01),.011,wd2(PINE,2,3),110),hd]
def rod(L=1.0): return [Part('r',lambda p: np.maximum(np.hypot(p[:,0]-.03*np.sin(p[:,2]*3),p[:,1])-.019-.004*(np.sin(p[:,2]*2*np.pi/.03+np.arctan2(p[:,1],p[:,0]))>.4),np.abs(p[:,2])-L/2),(-.07,-.04,-L/2),(.07,.04,L/2),.008,RST(4),260),pt('t',lambda q: np.maximum(ln(q[:,:2])-.027,np.abs(q[:,2])-.10),(-.025,0,-L/2+.15),(.04,.04,-.11,.11),.010,paint('5a5144','2e2a24',.95),50)]
# ------------------------------------------------------------------ the Ballroom: a grand hotel, then its rot
def bfloor(deep):
    W=3.0; g=.5
    def lay(x,y): i=np.floor((x+W/2)/g); fx=(x+W/2)-i*g; s=np.where(i%2==0,1.,-1.); v=(y+W/2+s*(fx-g/2)*1.0)/.125; j=np.floor(v)%24; fy=v-np.floor(v); return np.minimum(np.minimum(fx,g-fx),np.minimum(fy,1-fy)*.125*.75),i%6,j,s
    def h(x,y): e,i,j,s=lay(x,y); return -.004*sst(.005,.001,e)+(.012*(rnd(i,j)-.5) if deep else 0.)
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; e,i,j,s=lay(x,y); q=T4(c.P); n=fbm(q,2.2,4,3); gr=fbm(np.stack([(x*1.+s*y*1.)*4+i*3,(x*-s+y)*30+j*5,x*0],1),1.,3,4); b=mix(H('34241d'),H('6e4c34'),np.clip(.15+.45*rnd(i,j,2)+.5*gr,0,1)); b=mix(b,H('120c0b'),sst(.006,.0015,e)*.9)
        if deep: r=sst(.46,.62,fbm(q,1.5,4,8)); b=mix(b,H('17111a'),r*.82); b=mix(b,H('54407a'),sst(.55,.75,fbm(q,3.4,4,12))*r*.28)
        else: b=mix(b,H('8d6a4a'),sst(.55,.7,n)*.25)
        return dict(c=AOC(c,b),r=.38 if not deep else .8)
    return floorT('fl',h,col)
def bwall(deep):
    ar=lambda x,z,w,a,b: np.where(z<b,np.maximum(np.abs(x)-w,a-z),np.hypot(x,z-b)-w)
    def pn(p): return np.minimum(np.abs(ar(p[:,0],p[:,2],.52,.95,1.85)),np.abs(np.maximum(np.abs(np.abs(p[:,0])-1.12)-.24,np.abs(p[:,2]-1.55)-.62)))
    def fr(p): z=p[:,2]; d=-p[:,1]-.022*sst(.030,.012,pn(p))-panels(p,3.0,3,.14,.62,.10,.016)*-1*(z<.7); d=np.minimum(d,np.maximum(np.abs(z-.76)-.035,-p[:,1]-.055)); d=np.minimum(d,np.maximum(z-.10,-p[:,1]-.04)); return np.minimum(d,np.maximum(np.abs(z-2.62)-.07,-p[:,1]-.08-.05*(z-2.62)))
    def col(c):
        x,z=c.P[:,0],c.P[:,2]; n=fbm(c.P,3,4,4); b=mix(H('57505c'),H('8a8086'),n); ins=(ar(x,z,.52,.95,1.85)<0)|(np.maximum(np.abs(np.abs(x)-1.12)-.24,np.abs(z-1.55)-.62)<0); dm=np.abs(((x*3.0+z*2.4)%1)-.5)+np.abs(((x*3.0-z*2.4)%1)-.5); b=np.where((ins&(z>.8))[:,None],mix(H('33283f'),H('4d3d60'),n)*(1+.25*(np.abs(dm-.5)<.06))[:,None],b); gl=sst(.032,.024,pn(c.P))*(z>.8)+(np.abs(z-.76)<.035)+(np.abs(z-2.62)<.03); b=mix(b,mix(H('6a4c22'),H('c29a52'),np.clip(n+c.cv*.3,0,1)),np.clip(gl,0,1)*.9)
        if deep: k=sst(.50,.66,fbm(c.P*A([1,1,.6]),1.6,4,9)+.10*sst(1.4,0,z)); b=mix(b,H('15101a'),k*.85); dr=sst(.55,.72,fbm(c.P*A([1,1,.10]),8,3,5)); b=mix(b,H('231a2e'),dr*.6)
        return dict(c=fall(b*(1-.45*sst(1.8,2.8,z))[:,None],c,n),r=.7)
    P=wallbay(fr,col,tris=760,res=.022)
    if not deep: gd=metal('b8934a','5a411d',.35,.5,.7,4); P+=[tubeP('sc%d'%s,[A((.80*s,-.03,1.5)),A((.80*s,-.13,1.45)),A((.80*s,-.15,1.58))],[.014]*3,gd,6,3) for s in(-1,1)]+[pt('cd%d'%s,lambda q: cyl(q,(0,0,0),(0,0,.12),.018,.004),(.80*s,-.15,1.58),(.025,.025,0,.13),.009,lambda c: dict(c=mix(H('b3a07c'),H('ffd98a'),sst(1.67,1.70,c.P[:,2])),r=.4),30) for s in(-1,1)]
    return P
def btable(bad):
    """1.8 x 1.6 x .8, a round table under a cloth"""
    def cl(s,t):
        a=s*2*np.pi; r=np.interp(t,[0,.40,.46,1.],[0,.76,.80,.88]); z=np.interp(t,[0,.40,.46,1.],[.80,.80,.785,.05]); fo=sst(.46,1.,t)*(.055*np.sin(a*11+2*np.sin(a*2))+.03*np.sin(a*5+1)); r=r+fo; return np.stack([r*np.cos(a)*1.04,r*np.sin(a)*.93,z+.0*s],1)
    def cc(c): n=fbm(c.P,4,4,3); r=np.hypot(c.P[:,0],c.P[:,1]); b=mix(H('5f5a66'),H('979098'),np.clip(n+c.cv*.2,0,1)); b=mix(b,H('4a2a4e'),sst(.58,.66,fbm(c.P,5,4,8))*(.8 if bad else .25)); b=mix(b,H('3a2e44'),sst(.35,.05,c.P[:,2])*(.75 if bad else .4)); return dict(c=AOC(c,b,.35),r=.95)
    p=SP('cloth',cl,40,8,cc,closed=True,flip=-1,ts=[0,.2,.38,.43,.47,.65,.85,1.]); P=[p]; gd=metal('b8934a','5a411d',.35,.5,.7,4); gl=paint('5d6a74','a9b6bd',.1)
    for i,(a,r) in enumerate(((.4,.52),(1.7,.55),(3.1,.5),(4.5,.56))): P.append(pt('pl%d'%i,lambda q: np.maximum(ln(q[:,:2])-.12,np.abs(q[:,2]-.008-.10*np.maximum(ln(q[:,:2])-.08,0))-.006),(r*np.cos(a),r*np.sin(a),.80),(.13,.13,-.004,.03),.012,paint('b5aba0','6f6660',.3,seed=i),50)); P.append(pt('gs%d'%i,lambda q: (ln(q[:,:2])-np.interp(q[:,2],[0,.006,.012,.085,.10,.13,.17],[.034,.034,.006,.006,.026,.036,.032]))*.6+np.where((q[:,2]<0)|(q[:,2]>.17),.03,0),((r-.05)*np.cos(a+.42),(r-.05)*np.sin(a+.42),.80 if not(bad and i%2) else .83),(.04,.04,0,.175),.008,gl,110,0,None if not(bad and i%2) else rx(1.571)))
    P.append(pt('cs',lambda q: np.minimum((ln(q[:,:2])-np.interp(q[:,2],[0,.02,.04,.20,.22,.24],[.075,.07,.018,.014,.034,.034]))*.7+np.where(q[:,2]<0,.03,0),np.maximum(ln(q[:,:2])-.017,np.abs(q[:,2]-.31)-.07)),(0,0,.80),(.08,.08,0,.40),.010,lambda c: (lambda z: dict(c=np.where((z<1.045)[:,None],gd(c)['c'],mix(H('b3a07c'),H('ffd98a'),sst(1.14,1.17,z))),r=.4))(c.P[:,2]),260)); return P
def brunner():
    def col(c): x,y=c.P[:,0],c.P[:,1]; n=fbm(T4(c.P),5,4,3); m=1.18-np.abs(x); b=mix(H('1d1823'),H('3a3044'),n); b=mix(b,H('9a7a48'),((np.abs(m-.12)<.012)|(np.abs(m-.17)<.006))*.8); u=np.abs(((y+1.5)/.75)%1-.5); d=np.hypot(x/.34,(u-.0)*1.6); b=mix(b,H('9a7a48'),(np.abs(d-.62)<.05)*.5); b=mix(b,H('5a4a70'),(d<.30)*.6); return dict(c=b*(.85+.2*np.sin(y*2*np.pi*150/3))[:,None],r=.98)
    p=SP('ru',lambda s,t: np.stack([(s-.5)*2.4,(t-.5)*3.0,.011+0*s],1),2,2,col,thick=.010,flip=1); p.nocull=True; return [p]
def medal():
    """where the chandelier came down"""
    gd=metal('b8934a','5a411d',.35,.5,.7,4); P=[]; tau=2*np.pi
    P.append(tubeP('ring',[A((.72*np.cos(t),.72*np.sin(t),.10+.06*np.cos(t-1))) for t in np.linspace(0,tau,25)],[.022]*25,gd,6,1)); P.append(tubeP('ri2',[A((.36*np.cos(t),.36*np.sin(t),.20+.05*np.cos(t-1))) for t in np.linspace(0,tau,17)],[.018]*17,gd,6,1))
    for k in range(8): a=tau*k/8; P.append(tubeP('am%d'%k,[A((.05*np.cos(a),.05*np.sin(a),.30)),A((.36*np.cos(a),.36*np.sin(a),.20+.05*np.cos(a-1))),A((.72*np.cos(a),.72*np.sin(a),.12+.06*np.cos(a-1)))],[.012]*3,gd,5,2))
    rg=np.random.default_rng(3)
    for i in range(26): a,r=rg.uniform(0,tau),rg.uniform(.25,1.05); P.append(pt('cr%d'%i,lambda q: (np.abs(q[:,0])+np.abs(q[:,1])*1.4+np.abs(q[:,2])*.7-.042)*.55,(r*np.cos(a),r*np.sin(a),.03),(.045,.035,-.06,.06),.012,lambda c: dict(c=mix(H('8f86b8'),H('f0eaff'),fbm(c.P,20,2,3)),r=.1),8,rg.uniform(0,6),rx(rg.uniform(.8,1.6))))
    return P
def mirror():
    gd=metal('a8843f','4c3718',.4,.5,.8,4); return [Part('f',lambda p: np.min([np.maximum(np.abs(np.maximum(np.abs(p[:,0])-.80,np.abs(p[:,2]-1.05)-.96))-.075,np.abs(p[:,1])-.05)-.012*np.sin(p[:,0]*26)*np.sin(p[:,2]*26),ell(p,(0,-.02,2.12),(.32,.06,.14)),box(p,(0,.02,.05),(.92,.14,.05),.01)],0),(-.96,-.16,0),(.96,.18,2.3),.024,gd,620)]
def glass():
    def col(c): x,z=c.P[:,0],c.P[:,2]; n=fbm(c.P,1.6,4,3); b=mix(H('3d3a55'),H('8b86b0'),np.clip(.25+.4*n+.35*((x+z*.6)%1.1<.22),0,1)); b=mix(b,H('1b1826'),sst(.55,.75,fbm(c.P,5,4,6))*.7*sst(.4,.8,np.abs(x)+.2*np.abs(z-1))); return dict(c=b,r=.08)
    return [Part('g',lambda p: box(p,(0,0,1.05),(.76,.012,.92),.002),(-.78,-.03,.1),(.78,.03,2.0),.015,col,14)]
def bmess():
    rg=np.random.default_rng(8); P=[pt('mk',lambda q: np.maximum(np.maximum(np.abs(ell(q,(0,0,0),(.115,.075,.075)))-.006,-q[:,2]),-np.min([ell(q,(s*.045,-.01,.06),(.024,.02,.06)) for s in(-1,1)],0)),(.2,.1,0),(.13,.09,0,.09),.009,paint('b9ae9a','6d6258',.4,seed=2),200,.7)]
    for i in range(3): x,y=rg.uniform(-.6,.6,2); P.append(pt('gs%d'%i,lambda q: (ln(q[:,:2])-np.interp(q[:,2],[0,.006,.012,.085,.10,.13,.17],[.034,.034,.006,.006,.026,.036,.032]))*.6+np.where((q[:,2]<0)|(q[:,2]>.17),.03,0),(x,y,.036),(.04,.04,0,.175),.008,paint('5d6a74','a9b6bd',.1),100,rg.uniform(0,6),rx(1.571)))
    for i in range(12): x,y=rg.uniform(-.75,.75,2); P.append(pt('pt%d'%i,lambda q: np.maximum(np.abs(q[:,2]-.008-.5*q[:,0]**2)-.005,np.hypot(q[:,0]*1.0,q[:,1]*1.5)-.045),(x,y,0),(.055,.04,-.0,.022),.009,paint('5a2f6a','35203f',.9,seed=i),12,rg.uniform(0,6)))
    return P
def crystal(): return [pt('c%d'%i,lambda q,s=s: (np.abs(q[:,0])+np.abs(q[:,1])*1.2+np.abs(q[:,2])*.55-.075*s)*.55,(x,y,.05*s),(.08*s,.07*s,-.15*s,.15*s),.012,lambda c: dict(c=mix(H('8f86b8'),H('f4efff'),fbm(c.P,16,2,3)),r=.08),10,i*1.3,rx(1.3)) for i,(x,y,s) in enumerate(((0,0,1.),(.14,.08,.8),(-.13,.06,.85),(.03,-.14,.7)))]
def blade(L=1.1,hilt=True):
    st=metal('b9bcc0','585c62',.25,.6,.6,3); gd=metal('b8934a','5a411d',.35,.5,.7,4); b0=-L/2+.24 if hilt else -L/2
    P=[Part('b',lambda p: np.maximum((np.abs(p[:,0])+np.abs(p[:,1])*2.2-np.interp(p[:,2],[b0,L/2-.12,L/2],[.022,.015,.0015]))*.45,np.maximum(b0-p[:,2],p[:,2]-L/2)),(-.03,-.02,b0),(.03,.02,L/2),.0075,st,140)]
    if hilt: P+=[Part('g',lambda p: np.min([np.maximum(np.abs(np.hypot(np.hypot(p[:,0],p[:,1]),(p[:,2]-b0+.05)*1.4)-.072)-.006,b0-.045-p[:,2]),cyl(p,(-.10,0,b0-.02),(.10,0,b0-.02),.008,.003),ell(p,(0,0,-L/2+.02),(.026,.026,.026))],0),(-.11,-.08,-L/2-.01),(.11,.08,b0+.05),.010,gd,320),Part('h',lambda p: cyl(p,(0,0,-L/2+.03),(0,0,b0-.02),.017+.002*np.sin(p[:,2]*300),.003),(-.03,-.03,-L/2+.03),(.03,.03,b0),.009,paint('2a1f30',None,.8),60)]
    return P
def bladeloot(): return [tubeP('b%d'%i,[A(a),A(b)],[.016,.004],metal('b9bcc0','585c62',.25,.6,.6,3),4,2,flat=.35) for i,(a,b) in enumerate((((-.30,-.05,.02),(.28,.03,.025)),((-.24,.12,.02),(.20,-.12,.045))))]+[pt('g',lambda q: np.maximum(np.abs(ell(q,(0,0,0),(.07,.07,.05)))-.006,-q[:,0]),(-.32,-.05,.05),(.08,.08,-.06,.06),.010,metal('b8934a','5a411d',.35,.5,.7,4),110)]
def cord(): t=np.linspace(0,2*np.pi*3,34); P=[tubeP('c',[A(((.10+.03*k/6.28)*np.cos(k),(.10+.03*k/6.28)*np.sin(k),.022+.012*np.sin(k*2.3))) for k in t]+[A((.30,.05,.02)),A((.36,.08,.02))],[.017]*36,paint('6b4f90','38284e',.8,seed=2),6,1)]; return P+[pt('ts',lambda q: np.maximum(np.abs(np.hypot(q[:,1],q[:,2])-0)-.012-.22*np.maximum(q[:,0],0),np.maximum(-q[:,0],q[:,0]-.10)),(.36,.08,.03),(.11,.04,-.04,.04),.010,paint('9a7a48','5a431f',.9),70,.4)]
def stick(L=.7):
    gd=metal('b8934a','5a411d',.35,.5,.8,6); pr=[(-L/2,.085),(-L/2+.02,.085),(-L/2+.045,.05),(-L/2+.07,.022),(-.12,.020),(-.10,.036),(-.07,.036),(-.05,.019),(.14,.017),(.16,.034),(.19,.020),(.23,.030),(.25,.055),(.27,.055),(.28,.020),(L/2,.018)]
    return [Part('s',lambda p: (np.hypot(p[:,0],p[:,1])-np.interp(p[:,2],[a for a,b in pr],[b for a,b in pr]))*.6+np.where(np.abs(p[:,2])>L/2,.02,0),(-.095,-.095,-L/2),(.095,.095,L/2),.010,lambda c: (lambda o,k: dict(c=mix(o['c'],H('b3a07c')*(.6+.4*c.ao)[:,None],k),r=.4))(gd(c),(c.P[:,2]>.285)*1.),420)]
# ------------------------------------------------------------------ the Nursery: a day care, then the hive
def comb(x,z,g=.17):
    a=np.stack([x/g,z/(g*1.732)],1); r1=a-np.round(a); r2=a-.5-np.round(a-.5); f=lambda r: np.maximum(np.abs(r[:,0]),np.abs(r[:,0])*.5+np.abs(r[:,1])*1.5); return g*(.5-np.minimum(f(r1),f(r2)))        # distance in from a cell's wall
WX=lambda n: mix(H('4a3c1c'),H('b08f45'),n)
def nfloor(deep):
    G=3.0/18
    def hx(x,y): return comb(x,y*(1.732*G*10)/3.0,G)
    def h(x,y): q=T4(np.stack([x,y,x*0],1)); m=sst(.42,.52,fbm(q,1.4,4,5)) if deep else 0; e,i,j=grid(x,y,.5); return -.003*sst(.006,.001,e)*(1-m)+m*(.030-.028*sst(.012,.03,hx(x,y)))
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; q=T4(c.P); e,i,j=grid(x,y,.5); n=fbm(q,2.6,4,3); n2=fbm(q,14,3,5); pal=np.stack([H('7f7a62'),H('6a7666'),H('8a7350'),H('6f6a5c')]); b=pal[(rnd(i,j,3)*4).astype(int)%4]*(.62+.35*n2+.15*n)[:,None]; b=mix(b,H('27251c'),sst(.007,.002,e)*.8); b=mix(b,H('2e2a1e'),sst(.56,.72,n)*.5)
        if deep: m=sst(.42,.52,fbm(q,1.4,4,5)); k=hx(x,y); w=WX(np.clip(.2+.8*n2,0,1)); w=mix(w,H('1f170a'),sst(.018,.05,k)*.85); w=mix(w,H('b7a83a'),sst(.60,.75,fbm(q,3,3,9))*sst(.02,.05,k)*.5); b=mix(b,w,m)
        return dict(c=AOC(c,b),r=.55)
    return floorT('fl',h,col)
def nwall(deep):
    def duck(x,z): u=((x+1.5)%.6)-.3; return np.minimum(np.hypot(u/1.35,z-1.10)-.068,np.minimum(np.hypot(u-.085,z-1.20)-.042,np.maximum(np.abs(z-1.195)-.012,np.abs(u-.14)-.030)))
    def m_(P): return sst(.44,.52,fbm(P*A([1,0,1]),1.3,4,7)+.16*sst(.6,2.6,P[:,2])-.04) if deep else 0*P[:,0]
    def fr(p): z=p[:,2]; d=-p[:,1]; d=np.minimum(d,np.maximum(np.abs(z-.88)-.035,-p[:,1]-.045)); d=np.minimum(d,np.maximum(z-.11,-p[:,1]-.03)); m=m_(p); return (d-m*(.13-.07*sst(.015,.05,comb(p[:,0],z)))) if deep else d
    def col(c):
        x,z=c.P[:,0],c.P[:,2]; n=fbm(c.P,3,4,4); st=((x+1.5)/.15%1)<.5; b=np.where((z<.88)[:,None],mix(H('5f6f63'),H('83907c'),n),mix(H('8a8064'),H('aa9c78'),n)*(1-.10*st)[:,None]); b=mix(b,H('c9b04a'),(duck(x,z)<0)*.8); b=mix(b,H('a85a2a'),((np.abs(z-1.195)<.012)&(np.abs(((x+1.5)%.6)-.44)<.030))*.8); b=mix(b,H('cfc4a4')*(.7+.4*n)[:,None],((np.abs(z-.88)<.036)|(z<.11))*.7); dr=sst(.55,.75,fbm(c.P*A([1,1,.10]),8,3,5)); b=mix(b,H('4d4628'),dr*(.65 if deep else .35))
        if deep: m=m_(c.P); k=comb(x,z); w=WX(np.clip(.15+.8*fbm(c.P,12,3,6)+c.cv*.2,0,1)); w=mix(w,H('1c1508'),sst(.02,.055,k)*.8); b=mix(b,w,m)
        return dict(c=fall(b*(1-.45*sst(1.7,2.8,z))[:,None],c,n),r=.7)
    return wallbay(fr,col,tris=2400 if deep else 120,res=.026,lo=-.20)
def crib(bad):
    """1.5 x 1.6 x .7, bars all round"""
    w=paint('a59b80','6a6350',.6,seed=3); P=[Part('r',lambda p: np.min([np.maximum(np.abs(np.maximum(np.abs(p[:,0])-.71,np.abs(p[:,1])-.76))-.028,np.abs(p[:,2]-z)-.03) for z in(.665,.17)]+[box(p,(a*.71,b*.76,.35),(.038,.038,.36),.01) for a in(-1,1) for b in(-1,1)],0),(-.77,-.82,-.01),(.77,.82,.73),.024,w,420),Part('m',lambda p: box(p,(0,0,.24),(.68,.73,.07),.03)+.008*np.sin(p[:,0]*24)*np.sin(p[:,1]*24),(-.7,-.75,.15),(.7,.75,.33),.04,paint('8d8a72','5c5a48',.95,seed=5),60)]
    for s in(-1,1):
        P+=[tubeP('x%d%d'%(s,i),[A((-.71+1.42*i/8,s*.76,.17)),A((-.71+1.42*i/8,s*.76,.66))],[.015]*2,w,5,1) for i in range(1,8)]+[tubeP('y%d%d'%(s,i),[A((s*.71,-.76+1.52*i/8,.17)),A((s*.71,-.76+1.52*i/8,.66))],[.015]*2,w,5,1) for i in range(1,8)]
    if bad: P+=[pt('eg%d'%i,lambda q: ell(q,(0,0,.10),(.10,.10,.14)),(x,y,.29),(.11,.11,-.05,.25),.022,lambda c: dict(c=AOC(c,mix(H('7a6a2c'),H('d8cf7a'),np.clip(fbm(c.P,9,3,4)*.7+c.N[:,2]*.35,0,1)),.4),r=.25),70) for i,(x,y) in enumerate(((-.35,-.3),(.1,-.42),(.42,-.1),(-.05,.05),(-.42,.25),(.25,.38),(-.1,.48)))]
    else: P.append(SP('bl',lambda s,t: (lambda x,y: np.stack([x,y,.335+.03*np.sin(x*9+y*5)*np.sin(y*8)],1))((s-.5)*1.1,-.1+(t-.5)*.9),8,6,paint('8a7a4a','5a4f30',.98,seed=7),thick=.014,flip=1))
    return P
def hive():
    """1.4 x 1.4 x 1.6 of wax and paper"""
    def f(p): z=p[:,2]; r=np.hypot(p[:,0],p[:,1]); a=np.arctan2(p[:,1],p[:,0]); w=np.interp(z,[0,.1,.5,1.1,1.45,1.6],[.72,.70,.62,.48,.28,.05]); w=w+.045*np.sin(z*26+a*1.0)*.6+.10*(fbm(p,2.2,3,4)-.5); k=comb(a*.55,z,.17); m=sst(.45,.55,fbm(p,1.6,3,7)); return (r-w+.05*m*sst(.02,.05,k))*.7
    def col(c): a=np.arctan2(c.P[:,1],c.P[:,0]); z=c.P[:,2]; n=fbm(c.P,9,3,3); b=WX(np.clip(.2+.6*n+.25*np.sin(z*26+a)*.6+c.cv*.2,0,1)); m=sst(.45,.55,fbm(c.P,1.6,3,7)); b=mix(b,H('171005'),m*sst(.02,.05,comb(a*.55,z,.17))*.85); return dict(c=AOC(c,b,.35),r=.6)
    return [Part('h',f,(-.85,-.85,-.01),(.85,.85,1.66),.035,col,1500)]
def pool():
    def col(c): x,y=c.P[:,0],c.P[:,1]; n=fbm(c.P,3,4,3); k=comb(x,y,.24); b=WX(np.clip(.25+.7*n,0,1)); b=mix(b,H('a89a2c'),sst(.03,.08,k)*sst(.45,.62,fbm(c.P,1.4,3,6))*.75); b=mix(b,H('1f170a'),sst(.028,.05,k)*sst(.60,.45,fbm(c.P,1.4,3,6))*.8); return dict(c=b,r=.3)
    p=SP('p',lambda s,t: (lambda a,r: np.stack([2.05*r*np.cos(a),1.55*r*np.sin(a),.022*(1-t**6)+.002],1))(s*2*np.pi,t*(.82+.32*fbm(np.stack([np.cos(s*2*np.pi),np.sin(s*2*np.pi),s*0],1),1.8,3,4))),26,4,col,flip=-1); p.nocull=True; return [p]
def nmess():
    rg=np.random.default_rng(9); P=[]
    for i in range(7): x,y=rg.uniform(-.65,.65,2); P.append(pt('bk%d'%i,lambda q: box(q,(0,0,.045),(.045,.045,.045),.007),(x,y,0),(.05,.05,0,.095),.016,(lambda cl: (lambda c: dict(c=AOC(c,mix(H(cl)*(.65+.5*fbm(c.P,12,3,2))[:,None],H('b9ab84'),(np.abs(c.N).max(1)>.9)*(np.abs(c.P[:,2]-.045)<.028)*(np.abs(c.N[:,2])<.5)*.6)),r=.6)))(['8a4a34','4c6a6c','9a8236','5f7050'][i%4]),24,rg.uniform(0,6)))
    P.append(pt('bear',lambda q: (np.min([ell(q,(0,0,.09),(.10,.13,.085)),ell(q,(0,-.17,.10),(.085,.08,.08))]+[ell(q,(s*.07,-.23,.13),(.032,.02,.032)) for s in(-1,1)]+[ell(q,(s*.13,-.05,.06),(.06,.04,.04)) for s in(-1,1)]+[ell(q,(s*.07,.15,.05),(.045,.085,.045)) for s in(-1,1)],0)+.012*(fbm(q,22,2,3)-.5))*.8,(.25,.2,0),(.22,.28,0,.20),.014,paint('7a5a38','4c3622',.98,seed=4),320,.8)); return P
def chitin(): return [pt('p%d'%i,lambda q: np.maximum(np.abs(ell(q,(0,0,-.06),(.20,.13,.12)))-.010-.004*np.sin(q[:,0]*70),-q[:,2]),(x,y,z),(.23,.16,0,.08),.014,paint('8c8436','3f3c18',.25,seed=i,extra=lambda c,col: mix(col,H('d6cf72'),np.clip(c.cv*.5,0,.6))),150,w) for i,(x,y,z,w) in enumerate(((0,0,.0,.2),(.10,.13,.02,1.3),(-.12,.08,.03,-.6)))]
def needle(): return [tubeP('n',[A((-.26,0,.02)),A((.10,.02,.03)),A((.28,.03,.03))],[.012,.010,.002],metal('b9bcc0','585c62',.25,.6,.6,3),6,3),pt('e',lambda q: tor(q,(0,0,0),.026,.008,2),(-.285,0,.02),(.04,.04,-.012,.012),.007,metal('b9bcc0','585c62',.25,.6,.6,3),90),tubeP('t',[A((-.285,0,.02)),A((-.34,.10,.015)),A((-.18,.16,.012)),A((-.02,.10,.012)),A((.10,.17,.012)),A((.24,.12,.012))],[.007]*6,paint('a83a2c',None,.9),5,5)]
def rattle(L=.42,z0=0.): return [pt('h',lambda q: ell(q,(0,0,0),(.085,.085,.095)),(0,0,L/2-.08+z0),(.095,.095,-.105,.105),.015,paint('b9a83e','6a5c1c',.35,seed=3,extra=lambda c,col: mix(col,H('7a2a50'),(np.abs(c.P[:,2]-(L/2-.08+z0))<.018)*.9)),180),pt('s',lambda q: np.minimum(cyl(q,(0,0,-L/2+.05),(0,0,L/2-.15),.017,.004),tor(q,(0,0,-L/2+.02),.036,.011,1)),(0,0,z0),(.05,.05,-L/2-.04,L/2-.1),.010,paint('8f8a62','56523a',.5),180)]
def flail(L=.9): return rattle(.55,-.17)+[pt('l%d'%i,lambda q,i=i: np.sqrt((np.sqrt((q[:,0] if i%2 else q[:,1])**2+np.maximum(np.abs(q[:,2])-.018,0)**2)-.020)**2+(q[:,1] if i%2 else q[:,0])**2)-.008,(0,0,.12+.055*i),(.034,.034,-.05,.05),.009,metal('85868a','3a3b40',.45,.5,.6,7),40) for i in range(4)]+[pt('b',lambda q: ell(q,(0,0,0),(.075,.075,.075))-.012*np.maximum(np.sin(q[:,0]*70)*np.sin(q[:,1]*70)*np.sin(q[:,2]*70),0),(0,0,.38),(.095,.095,-.095,.095),.013,paint('9a8f38','4d4718',.3,seed=6),220)]
def rail(L=.9): return [Part('r',lambda p: np.minimum(box(p,(0,0,0),(.020,.032,L/2),.008),np.min([cyl(p,(-.0,0,z),(.11,0,z+.02),.013,.003) for z in(.12,.24,.36)],0)),(-.03,-.04,-L/2),(.12,.04,L/2+.0),.012,paint('a59b80','6a6350',.6,seed=3,extra=lambda c,col: mix(col,H('5c3b22'),sst(.30,.40,c.P[:,2]+.2*fbm(c.P,12,3,2)-.1))),200)]
# ------------------------------------------------------------------ Price & Partners: a law office after hours, then what it's made of
def pfloor(deep):
    W=3.0
    def h(x,y): return -.002*sst(.005,.001,grid(x,y,.5 if not deep else 1.0)[0])
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; q=T4(c.P); n=fbm(q,2.4,4,3); n2=fbm(q,22,2,5)
        if not deep: e,i,j=grid(x,y,.5); ax=((i+j)%2)<.5; b=mix(H('2d333b'),H('454d57'),np.clip(.35*rnd(i,j)+.5*n+.18*np.where(ax,np.sin(x*2*np.pi/.03),np.sin(y*2*np.pi/.03)),0,1)); b=b*(.8+.35*n2)[:,None]; b=mix(b,H('14181d'),sst(.006,.002,e)*.7); return dict(c=AOC(c,b),r=.95)
        e,i,j=grid(x,y,1.0); q2=q+.35*np.stack([fbm(q,1.5,3,7)-.5,fbm(q,1.5,3,8)-.5,fbm(q,1.5,3,9)-.5],1); v=np.abs(fbm(q2,1.9,4,11)-.5); b=mix(H('0d0f13'),H('20252d'),n); b=mix(b,H('aab4c0'),sst(.012,.001,v)*.7*sst(.35,.6,n)); b=mix(b,H('5a6470'),sst(.05,.0,v)*.25); b=mix(b,H('050608'),sst(.006,.002,e)); return dict(c=AOC(c,b),r=.12)
    return floorT('fl',h,col)
def pwall(deep):
    if not deep:      # a night window over the city, a steel mullion, a radiator sill
        hole=lambda p: np.maximum(np.abs(p[:,0])-1.36,np.abs(p[:,2]-1.62)-.98)
        def fr(p): d=np.maximum(-p[:,1],-(np.maximum(hole(p),p[:,1]-.07))); d=np.minimum(d,np.maximum(np.minimum(np.abs(p[:,0]),np.abs(np.abs(p[:,0])-1.40))-.028,-p[:,1]-.03+0*d)); return np.minimum(d,box(p,(0,-.05,.60),(1.5,.09,.03),.006))
        def col(c):
            x,z=c.P[:,0],c.P[:,2]; n=fbm(c.P,3,3,4); b=mix(H('3c434c'),H('66707b'),n*.9); g=(hole(c.P)<-.005)&(c.P[:,1]>.03); hb=.9+.75*rnd(np.floor((x+1.5)/.27),1.,2.)+.25*rnd(np.floor((x+1.5)/.13),2.,5.); sky=mix(H('1c2634'),H('0b0f17'),sst(.8,2.5,z)); wi=(rnd(np.floor((x+1.5)/.045),np.floor(z/.06),1.)>.68)&(((x+1.5)/.045%1)<.6)&((z/.06%1)<.55); bd=mix(H('0c1017'),H('dce6f0'),wi*(.35+.65*rnd(np.floor((x+1.5)/.045),np.floor(z/.06),7.))); ct=np.where((z<hb)[:,None],bd,sky); b=np.where(g[:,None],ct,b); return dict(c=np.where(g[:,None],b,fall(b,c,n)),r=np.where(g,.1,.5))
        return wallbay(fr,col,tris=260,res=.03,lo=-.16)
    # drawers. all the way up, all with names on
    def dl(p): u=((p[:,0]+1.5)/.5)%1; v=(p[:,2]/.28)%1; return np.minimum(np.minimum(u,1-u)*.5,np.minimum(v,1-v)*.28)
    def fr(p): i,j=np.floor((p[:,0]+1.5)/.5),np.floor(p[:,2]/.28); o=0.; e=dl(p); d=-p[:,1]-o*sst(.012,.020,e)+.022*sst(.020,.012,e); u=((p[:,0]+1.5)/.5%1-.5)*.5; v=(p[:,2]/.28%1-.5)*.28; return np.minimum(d*.7,np.maximum(np.maximum(np.abs(u)-.07,np.abs(v+.045)-.014),-p[:,1]-o-.028)*.8)
    def col(c): i,j=np.floor((c.P[:,0]+1.5)/.5),np.floor(c.P[:,2]/.28); u=((c.P[:,0]+1.5)/.5%1-.5)*.5; v=(c.P[:,2]/.28%1-.5)*.28; n=fbm(c.P,4,4,4); b=mix(H('1b1f25'),H('3d444e'),np.clip(.5*rnd(i,j)+.6*n+c.cv*.2,0,1)); b=mix(b,H('050608'),sst(.018,.008,dl(c.P))*.8); lb=(np.abs(u)<.075)&(np.abs(v-.045)<.028)&(c.N[:,1]<-.5); b=mix(b,H('c3c8cc')*(1-.6*((np.sin(c.P[:,0]*300)>.2)&(np.abs(v-.045)<.010)))[:,None],lb*.9); b=mix(b,H('8d97a2'),((np.abs(u)<.07)&(np.abs(v+.045)<.014))*.8); return dict(c=fall(b*(1-.5*sst(1.6,2.8,c.P[:,2]))[:,None],c,n),r=.45)
    P=wallbay(fr,col,tris=900,res=.022,lo=-.18); X_=[-1.5,-.75,0,.75,1.5]; Z_=[0,.7,1.4,2.1,2.8]; V=[(x,.0,z) for z in Z_ for x in X_]+[(x,.10,2.8) for x in X_]; F=[t for j in range(4) for i in range(4) for a in [j*5+i] for t in((a,a+1,a+6),(a,a+6,a+5))]+[t for i in range(4) for a in [20+i] for t in((a,a+1,a+6),(a,a+6,a+5))]; P[0].low=(A(V,float),A(F)); return P
def desk():
    """3.6 x 1.0 x .9, his; seen from the front"""
    def f(p): d=np.minimum(box(p,(0,0,.86),(1.80,.50,.04),.012),box(p,(0,.03,.41),(1.70,.42,.41),.01)); return d+panels(p,3.4,4,.14,.74,.09,.02)*(np.abs(p[:,2]-.45)<.36)*(p[:,1]<-.3)
    P=[Part('d',f,(-1.82,-.52,0),(1.82,.52,.91),.024,wd2(('3a2620','17100e'),0,4),1100),Part('le',lambda p: box(p,(0,-.05,.903),(.62,.34,.006),.002),(-.64,-.42,.89),(.64,.32,.915),.03,paint('1c2a26','101815',.6,seed=3),14)]
    P+=[pt('pp%d'%i,lambda q,h=h: box(q,(0,0,h),(.11,.15,h),.002),(x,y,.90),(.12,.16,-.006,2*h+.008),.008,lambda c: dict(c=AOC(c,H('b9bec2')*(.75+.25*np.sin(c.P[:,2]*900))[:,None]*(1-.5*((np.sin(c.P[:,1]*260)>.4)&(c.N[:,2]>.7)))[:,None]),r=.9),70,w) for i,(x,y,h,w) in enumerate(((-1.35,0,.11,.1),(-1.05,.1,.05,-.2),(1.3,.05,.16,.05),(.1,-.1,.004,.1)))]
    gd=metal('b8934a','5a411d',.35,.5,.7,4); P+=[pt('ln',lambda q: np.minimum(cyl(q,(0,0,0),(0,0,.02),.08,.004),cyl(q,(0,0,0),(0,0,.30),.010,.002)),(.85,.12,.90),(.09,.09,0,.31),.010,gd,120),pt('sh',lambda q: np.maximum(np.abs(np.hypot(q[:,1],q[:,2])-.085)-.006,np.maximum(np.abs(q[:,0])-.18,-q[:,2]-.01)),(.85,.10,1.19),(.19,.10,-.02,.10),.011,lambda c: dict(c=mix(H('1f5a44'),H('7fd8a8'),np.clip(-c.N[:,2]*.8+.2,0,1)),r=.2),120),pt('pen',lambda q: cyl(q,(-.08,0,0),(.08,0,0),.007,.002),(.32,-.12,.915),(.09,.01,-.01,.01),.006,gd,20,.5)]; return P
def cab():
    """1.0 x 3.0 x 1.8 of filing cabinets, drawers face -x and +x"""
    def dl(p): u=((p[:,1]+1.5)/.6)%1; v=(p[:,2]/.45)%1; return np.minimum(np.minimum(u,1-u)*.6,np.minimum(v,1-v)*.45)
    def f(p): return np.minimum(box(p,(0,0,.9),(.48,1.49,.9),.008)+.016*sst(.022,.012,dl(p)),np.maximum(np.maximum(np.abs(((p[:,1]+1.5)/.6%1-.5)*.6)-.08,np.abs((p[:,2]/.45%1-.5)*.45+.06)-.015),np.abs(p[:,0])-.505))
    def col(c): j,k=np.floor((c.P[:,1]+1.5)/.6),np.floor(c.P[:,2]/.45); n=fbm(c.P,4,4,4); b=mix(H('3b434c'),H('6a757f'),np.clip(.35*rnd(j,k)+.7*n+c.cv*.2,0,1)); b=mix(b,H('0a0c0f'),sst(.020,.010,dl(c.P))*(np.abs(c.N[:,0])>.5)*.8); v=(c.P[:,2]/.45%1-.5)*.45; u=((c.P[:,1]+1.5)/.6%1-.5)*.6; b=mix(b,H('c9ced2'),((np.abs(u)<.07)&(np.abs(v-.06)<.03)&(np.abs(c.N[:,0])>.6))*.9); return dict(c=AOC(c,b),r=.4)
    P=[Part('c',f,(-.52,-1.52,0),(.52,1.52,1.82),.034,col,420)]; rg=np.random.default_rng(5)
    for i in range(6): P.append(pt('fx%d'%i,lambda q: box(q,(0,0,.14),(.17,.21,.14),.006),(rg.uniform(-.2,.2),-1.2+.45*i,1.80),(.18,.22,0,.29),.024,paint(['7d6a4a','6a5a42','8a8478'][i%3],None,.95,seed=i),24,rg.uniform(-.2,.2)))
    return P
def prunner():
    def col(c): x,y=c.P[:,0],c.P[:,1]; n=fbm(T4(c.P),6,4,3); m=.9-np.abs(x); b=mix(H('2b0f14'),H('4a1a21'),n); b=mix(b,H('8a8f96'),(np.abs(m-.09)<.010)*.7); return dict(c=b*(.86+.2*np.sin(y*2*np.pi*150/3))[:,None],r=.98)
    p=SP('ru',lambda s,t: np.stack([(s-.5)*1.8,(t-.5)*3.0,.011+0*s],1),2,2,col,thick=.010,flip=1); p.nocull=True; return [p]
def fine():
    """fine print: rings of tiny writing, r 1.9"""
    def col(c): x,y=c.P[:,0],c.P[:,1]; r=np.hypot(x,y); a=np.arctan2(y,x); k=np.floor(r/.16); u=a*np.maximum(k*.16+.08,.05)/.05; w=(rnd(np.floor(u),k,1)>.18)&((u%1)<.80)&(np.abs((r/.16)%1-.5)<.24)&(np.sin(u*17+k*5)>-.35); b=mix(H('0c0f13'),H('1d232b'),fbm(c.P,3,3,3)); b=mix(b,H('dce6f0'),w*sst(.10,.2,r)*.95); b=mix(b,H('dce6f0'),(np.abs(r-1.84)<.022)|(np.abs(r-1.76)<.007)); return dict(c=b,r=.5)
    p=SP('fp',lambda s,t: np.stack([t*1.9*np.cos(s*2*np.pi),t*1.9*np.sin(s*2*np.pi),.010+0*s],1),26,4,col,flip=-1); p.nocull=True; return [p]
def pmess():
    rg=np.random.default_rng(14); P=[]
    for i in range(12): x,y=rg.uniform(-.8,.8,2); P.append(pt('pg%d'%i,lambda q,i=i: np.maximum(np.maximum(np.abs(q[:,2]-.012-.012*np.abs(np.sin(q[:,0]*14+i)))-.004,np.abs(q[:,0])-.105),np.abs(q[:,1])-.148)*.75,(x,y,.002*i),(.11,.155,-.004,.034),.012,lambda c: dict(c=H('aab0b5')*(.7+.4*fbm(c.P,9,3,2))[:,None]*(1-.5*((np.sin(c.P[:,1]*260+c.P[:,0]*30)>.4)&(c.N[:,2]>.6)))[:,None],r=.95),24,rg.uniform(0,6)))
    return P
def opener(L=.4): st=metal('c2c8ce','5c636b',.2,.6,.6,3); return [Part('b',lambda p: np.maximum((np.abs(p[:,0])+np.abs(p[:,1])*2.4-np.interp(p[:,2],[-L/2+.12,0,L/2],[.020,.022,.001]))*.42,np.maximum(-L/2+.11-p[:,2],p[:,2]-L/2)),(-.03,-.015,-L/2+.1),(.03,.015,L/2),.0065,st,110),Part('h',lambda p: np.minimum(box(p,(0,0,-L/2+.06),(.015,.010,.06),.005),box(p,(0,0,-L/2+.12),(.034,.012,.008),.004)),(-.04,-.02,-L/2-.01),(.04,.02,-L/2+.14),.008,paint('1b1f25','4a525c',.2),90)]
def lampw(L=.8): st=metal('5a626c','272c33',.35,.5,.7,3); return [Part('s',lambda p: np.min([cyl(p,(0,0,-L/2),(0,0,-L/2+.035),.10,.008),cyl(p,(0,0,-L/2),(0,0,L/2-.18),.013,.003),ell(p,(0,0,L/2-.18),(.024,.024,.024))],0),(-.11,-.11,-L/2-.01),(.11,.11,L/2-.14),.012,st,220),Part('h',lambda p: (lambda r,z: np.maximum(np.abs(r-np.interp(z,[0,.17,.19],[.115,.040,.02]))*.8-.008,np.maximum(-z,z-.19)))(np.hypot(p[:,0],p[:,1]),L/2-.0-p[:,2]) if False else (lambda r,z: np.maximum(np.abs(r-np.interp(z,[0,.17,.19],[.115,.040,.02]))*.8-.008,np.maximum(-z,z-.19)))(np.hypot(p[:,0],p[:,1]),p[:,2]-L/2+.19),(-.13,-.13,L/2-.20),(.13,.13,L/2+.01),.012,paint('3e4751','1e2329',.3,seed=2),240)]
LOWS=lambda a,b: (lambda: (lowwall(lambda c: H(a)*(.7+.5*fbm(c.P,5,3,2))[:,None],b),256))
KITS=dict(casino=dict(floor=lambda: (cfloor(0),512),floorb=lambda: (cfloor(1),512),floore=lambda: (edge(cfloor),512),wall=lambda: (cwall(0),512),wallb=lambda: (cwall(1),512),low=lambda: (lowwall(lambda c: H('4a2e30')*(.7+.5*fbm(c.P,5,3,2))[:,None],'5e3a30'),256),neon=lambda: (neon(),256),table=lambda: (ctable(0),512),tableb=lambda: (ctable(1),512),slot=lambda: (slot(),512),vault=lambda: (vault(),512),roul=lambda: (roul(),1024),mess=lambda: (cmess(),256),chips=lambda: (cchips(),256),wire=lambda: (coil(),256),slot_glass=lambda: (shards(),256),duster=lambda: (duster(),256),die=lambda: (die(),256),coin=lambda: (coin(),256)),
    quarry=dict(floor=lambda: (qfloor(0),512),floorb=lambda: (qfloor(1),512),floore=lambda: (edge(qfloor),512),wall=lambda: (qwall(0),512),wallb=lambda: (qwall(1),512),low=LOWS('5a5048','6a5e54'),slab=lambda: (block(1.0,.8,1.1,3),512),slab2=lambda: (block(.9,.9,1.4,7),512),pillar=lambda: (block(.5,.5,3.0,11,1.),512),fissure=lambda: (fissure(),512),tracks=lambda: (tracks(),512),mess=lambda: (qmess(),256),rubble=lambda: (rubble(),256),rebar=lambda: (rebar(),256),chisel=lambda: (chisel(),256),chain=lambda: (chain_(),256),sledge_head=lambda: (sledge(head=True),256),sledge=lambda: (sledge(),256),rebar_rod=lambda: (rod(),256)),
    ballroom=dict(floor=lambda: (bfloor(0),512),floorb=lambda: (bfloor(1),512),floore=lambda: (edge(bfloor),512),wall=lambda: (bwall(0),512),wallb=lambda: (bwall(1),512),low=LOWS('4a4450','8a7040'),table=lambda: (btable(0),512),tableb=lambda: (btable(1),512),runner=lambda: (brunner(),512),chandelier=lambda: (medal(),512),mirror=lambda: (mirror(),256),glass=lambda: (glass(),256),mess=lambda: (bmess(),256),rapier_blade=lambda: (bladeloot(),256),chandelier_crystal=lambda: (crystal(),256),silk_cord=lambda: (cord(),256),rapier=lambda: (blade(),256),candlestick=lambda: (stick(),256)),
    nursery=dict(floor=lambda: (nfloor(0),512),floorb=lambda: (nfloor(1),512),floore=lambda: (edge(nfloor),512),wall=lambda: (nwall(0),512),wallb=lambda: (nwall(1),512),low=LOWS('6a7060','8f8664'),crib=lambda: (crib(0),256),cribb=lambda: (crib(1),256),hive=lambda: (hive(),512),pool=lambda: (pool(),512),mess=lambda: (nmess(),256),chitin_plate=lambda: (chitin(),256),needle=lambda: (needle(),256),rattle=lambda: (rattle(),256),rattle_flail=lambda: (flail(),256),crib_rail=lambda: (rail(),256)),
    price=dict(floor=lambda: (pfloor(0),512),floorb=lambda: (pfloor(1),512),floore=lambda: (edge(pfloor),512),wall=lambda: (pwall(0),512),wallb=lambda: (pwall(1),512),low=LOWS('3a424c','6a7580'),desk=lambda: (desk(),512),cabinet=lambda: (cab(),512),runner=lambda: (prunner(),256),fine=lambda: (fine(),1024),mess=lambda: (pmess(),256),letter_opener=lambda: (opener(),256),desk_lamp=lambda: (lampw(),256)))
if __name__=='__main__':
    import traceback
    kit=sys.argv[1]; os.makedirs('/home/user/work/out/'+kit,exist_ok=True)
    for k in sys.argv[2:]:
        try: P,r=KITS[kit][k](); static('%s_%s'%(kit,k),P,r)
        except Exception: print('ERR',k); traceback.print_exc(limit=4)

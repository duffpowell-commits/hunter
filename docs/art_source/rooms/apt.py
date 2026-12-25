"""Cain's place: a lonely, lived-in apartment. Same bake as the Pews. python3 apt.py <piece>...   (+y = the side you see when it stands against the far wall is -y: see place notes in data/rooms/lair.json)"""
from pews2 import *
OAK=('5d4430','33251c'); PINE=('7a5a3c','463222')
def wd2(pal,ax,seed,w=0.):
    base=wood(pal[0],ax,seed,pal[1],r=.75)
    def f(c):
        o=base(c); col=o['c']; e=np.clip(c.cv*.6,0,1)*sst(.35,.6,fbm(c.P,14,3,seed+4)); col=mix(col,H('a98358'),e*.5); o['c']=mix(col,H('1a1512'),sst(.60-.2*w,.8-.2*w,fbm(c.P,5,4,seed+9))*.5*w); return o
    return f
def boards(seed=0,W=2.8,n=16):
    """worn floorboards, 2.8 m square, tiles"""
    g=W/n
    def lay(x,y): k=np.floor((x+W/2)/g); fx=(x+W/2)-k*g; r=(np.sin(k*37.1+seed)*4375.5)%1; L=W/2; yy=(y+W/2+r*W)%W; j=np.floor(yy/L); fy=yy-j*L; e=np.minimum(np.minimum(fx,g-fx),np.minimum(fy,L-fy)*1.); return e,(np.sin((k*12.9+j*78.2+seed))*43758.5)%1,fx-g/2,k
    def hgt(x,y): e,i,fx,k=lay(x,y); return -.006*sst(.006,.0005,e)+.002*(i-.5)
    def col(c):
        x,y=c.P[:,0],c.P[:,1]; e,i,fx,k=lay(x,y); ph=2*np.pi*y/W; q=np.stack([x*1.,np.cos(ph)*.10,np.sin(ph)*.10],1); gr=fbm(q*A([46,9,9])+k[:,None]*3.1,1.,4,seed); gr2=fbm(q*A([12,5,5])+k[:,None]*7.7,1.,3,seed+2); b=mix(H('33281f'),H('66503a'),np.clip(.25+.6*gr+.30*(i-.5),0,1)); b=b*(.82+.34*gr2)[:,None]
        qx=np.stack([np.cos(2*np.pi*x/W),np.sin(2*np.pi*x/W),np.cos(ph),np.sin(ph)],1); w=fbm(np.stack([qx[:,0]+qx[:,2]*.7,qx[:,1]+qx[:,3]*.7,qx[:,2]-qx[:,1]],1)*.9,1.6,4,seed+5); b=mix(b,H('94785a'),sst(.52,.66,w)*.10); b=mix(b,H('241a14'),sst(.40,.30,w)*.14); b=mix(b,H('120d0a'),sst(.0085,.0015,e)*.9); return dict(c=b*(.5+.5*c.ao)[:,None],r=.72)
    def f(s_,t): x=(s_-.5)*W; y=(t-.5)*W; return np.stack([x,y,hgt(np.clip(x,-W/2+1e-4,W/2-1e-4),y)],1)
    p=SP('boards',f,4,4,col,flip=1); m0=p.mesh
    def PN(a_,b_,side=1.):
        P=f(a_,b_); e=.0025/W; g_=lambda a,b: hgt((a-.5)*W,(b-.5)*W); hx=(g_(np.clip(a_+e,0,1),b_)-g_(np.clip(a_-e,0,1),b_))/.005; return P,nz(np.stack([-hx,hx*0,np.ones(len(a_))],1))
    p.PN=PN
    def mesh(k=1): V,N,F,S=m0(k); V=V.copy(); V[:,2]=0 if k==1 else V[:,2]; N=np.tile(A([0,0,1.]),(len(V),1)) if k==1 else N; return V,N,F,S
    p.mesh=mesh; p.nocull=True; return [p]
def abay(kind='',seed=0,bad=0.,W=2.5,Hh=2.6):
    """apartment wall, seen from -y. tired green wallpaper over dark boards"""
    ww,z0,z1=.52,1.05,2.15
    hole=lambda p: np.maximum(np.abs(p[:,0])-ww,np.abs(p[:,2]-(z0+z1)/2)-(z1-z0)/2)
    def pl(p): d=-p[:,1]-.004*(fbm(p,2.5,3,seed)-.5); return np.maximum(np.maximum(d,-hole(p)) if kind=='win' else d,p[:,1]-.10)
    def pc(c):
        x,y,z=c.P.T; n=fbm(c.P,3,4,seed); u=(x/.25)%1; v=(z/.32+ (np.floor(x/.25)%2)*.5)%1; mot=np.minimum(np.hypot((u-.5)*.25,(v-.5)*.32)/.055,1.4); st=np.abs(u-.0)<.05; b=mix(H('55604f'),H('6d7560'),np.clip(n*1.2-.1,0,1)); b=mix(b,H('848668'),sst(1.0,.75,mot)*sst(.35,.55,mot)*.75); b=mix(b,H('454f44'),st*.45)
        pe=sst(.66-.16*bad,.68-.16*bad,fbm(c.P,1.6,4,seed+2)+.12*(z/Hh-.5)); ed=np.exp(-((fbm(c.P,1.6,4,seed+2)+.12*(z/Hh-.5)-(.665-.16*bad))/.012)**2); b=mix(b,mix(H('8c8470'),H('a49a82'),fbm(c.P,9,3,seed+3)),pe*.9); b=mix(b,H('2a2a22'),ed*.5); b=b*(1-.40*sst(.75,.45,fbm(c.P*A([1,1,.12]),8,3,seed+5))*0-.42*sst(.55,.75,fbm(c.P*A([1,1,.12]),8,3,seed+5))*(.4+bad))[:,None]; b=mix(b,H('20211c'),sst(1.9,2.6,z)*.45); return dict(c=b*(.42+.58*c.ao)[:,None],r=.95)
    P=[Part('paper',pl,(-W/2,-.03,.62),(W/2,.12,Hh),.05,pc,700 if kind=='win' else 60,de=.004,cve=.02)]
    def ws(p): x,y,z=p.T; u=((x+W/2)/(W/10))%1; e=np.minimum(u,1-u)*W/10; d=-y-.030+.010*sst(.012,.003,e); d=np.minimum(d,np.maximum(np.abs(z-.90)-.035,-y-.062)); d=np.minimum(d,np.maximum(z-.12,-y-.045)); return np.maximum(np.maximum(d*.8,z-.93),y-.05)
    P.append(Part('wains',ws,(-W/2,-.08,0),(W/2,.06,.95),.022,wd2(('4a382b','2b2019'),2,seed+6,bad),420))
    if kind=='win':
        def fr(p): h=hole(p); a=np.maximum(np.abs(h-.03)-.045,np.abs(p[:,1])-.045); m=np.maximum(np.minimum(np.abs(p[:,0]),np.abs(p[:,2]-1.60))-.018,np.maximum(h,np.abs(p[:,1]-.05)-.02)); return np.min([a,m,box(p,(0,-.05,z0-.05),(ww+.13,.09,.025),.01)],0)
        P.append(Part('frame',fr,(-.72,-.16,.92),(.72,.10,2.3),.016,paint('6d6656','474236',.8,seed=seed),420))
        def gc(c): x,y,z=c.P.T; n=fbm(np.stack([x*2,z*2.2,x*0],1),1.6,3,seed+8); b=mix(H('10151f'),H('263445'),n); bl=((np.floor(x/.045)*7+np.floor(z/.06)*13+seed)%5<1.4)&(z<1.75+.25*np.sin(np.floor(x/.17)*2.1)); b=mix(b,H('c98f45'),bl*(.35+.45*n)); return dict(c=b,r=.2)
        P.append(Part('glass',lambda p: np.maximum(np.abs(p[:,1]-.07)-.008,hole(p)-.02),(-.56,.05,z0-.03),(.56,.09,z1+.03),.02,gc,24,de=.003))
        def bl(p): k=((z1-p[:,2])/.052)%1; q=np.maximum(np.abs((k-.5)*.052+ (p[:,1]+.055)*.9)-.0035,np.abs(p[:,1]+.055)-.024); return np.maximum(np.maximum(q*.7,np.abs(p[:,0])-ww-.02),np.maximum(p[:,2]-z1,1.62-p[:,2]))
        P.append(Part('blind',bl,(-.56,-.09,1.60),(.56,-.02,2.18),.007,paint('8f8873','5f5a4a',.7,seed=seed+1),420))
    if kind=='door':      # the way out to the hunts: a closet door with light under it
        P.append(Part('door',lambda p: np.min([np.maximum(box(p,(0,-.02,1.02),(.42,.03,1.02),.006),-np.min([box(p,(0,-.06,zz),(.28,.022,hh),.008) for zz,hh in((.55,.32),(1.45,.42))],0)),np.maximum(np.abs(np.maximum(np.abs(p[:,0])-.49,p[:,2]-2.11))-.05,np.abs(p[:,1]+.02)-.05),ell(p,(.34,-.085,1.0),(.032,.032,.032))],0),(-.6,-.13,-.01),(.6,.05,2.2),.014,wd2(('4a2421','24100e'),2,seed+3,.7),620))
    for q in P: q.nocull=False
    return P
def cork():
    """trophy wall: a cork board in a shop frame, red string, pins. 2.6 wide, seen from -y, .3 deep"""
    P=[Part('body',lambda p: np.min([box(p,(0,.0,1.28),(1.30,.10,1.10),.01),box(p,(0,-.04,.10),(1.30,.12,.10),.01)],0),(-1.32,-.18,0),(1.32,.12,2.42),.03,wd2(OAK,0,3),160),Part('cork',lambda p: box(p,(0,-.105,1.30),(1.20,.012,1.0),.004),(-1.22,-.13,.28),(1.22,-.08,2.32),.03,lambda c: dict(c=mix(H('7a5636'),H('9c744b'),fbm(c.P,22,4,2))*(.6+.4*fbm(c.P,60,2,5))[:,None]*(.5+.5*c.ao)[:,None],r=.98),40)]
    rg=np.random.default_rng(5)
    for i in range(13): x,z=rg.uniform(-1.05,1.05),rg.uniform(.45,2.15); w,h=rg.uniform(.05,.11),rg.uniform(.06,.12); P.append(pt('nt%d'%i,lambda q,w=w,h=h: box(q,(0,0,0),(w,.008,h),.001),(x,-.122,z),(w+.006,.018,-h-.006,h+.006),.007,lambda c,i=i: dict(c=(H(['b5aa8c','8f8a78','a69a72'][i%3])*(.75+.3*fbm(c.P,30,2,i))[:,None])*(1-.55*((np.sin(c.P[:,2]*330)>.5)&(np.abs(c.N[:,1])>.6)))[:,None],r=.95),12,0,ry(rg.uniform(-.2,.2))))
    pts=[(-.9,1.9),(-.2,1.5),(.5,2.0),(.95,1.2),(.1,.8),(-.7,1.05),(-.2,1.5)]
    for i in range(6): a,b=A([pts[i][0],-.135,pts[i][1]]),A([pts[i+1][0],-.135,pts[i+1][1]]); lo,hi=np.minimum(a,b)-.01,np.maximum(a,b)+.01; P.append(Part('str%d'%i,lambda p,a=a,b=b: cone(p,a,b,.004,.004),lo,hi,.006,paint('9c1f22',None,.8),14))
    return P
def frame_(): return [pt('fr',lambda q: np.minimum(np.maximum(np.maximum(np.abs(q[:,0])-.30,np.abs(q[:,2])-.25),np.abs(q[:,1])-.028)+.0*q[:,0],9),(0,0,0),(.32,.045,-.27,.27),.009,lambda c: (lambda e: dict(c=mix(H('8a8172')*(.45+.4*fbm(c.P,9,3,2))[:,None]*(.6+.4*c.ao)[:,None],H('8a6a3a')*(.6+.6*fbm(c.P,20,3,4))[:,None],e),r=.6))(sst(.225,.232,np.maximum(np.abs(c.P[:,0])/.30*.27,np.abs(c.P[:,2])/.25*.27))),150)]
def bench():
    """workbench 1.5 x 2.0 x .9: vise, tools, a lamp, coffee"""
    P=[Part('top',lambda p: np.min([box(p,(0,0,.85),(.75,1.0,.045),.008)]+[box(p,(x*.64,y*.88,.41),(.05,.05,.41),.006) for x in(-1,1) for y in(-1,1)]+[box(p,(0,0,.22),(.66,.90,.02),.006)],0),(-.77,-1.02,0),(.77,1.02,.91),.024,wd2(PINE,1,7,.5),420)]
    ir=metal('565b61','2a2c30',.45,.4,.8,2); P.append(pt('vise',lambda q: np.min([box(q,(0,0,.05),(.09,.12,.05),.01),box(q,(-.06,0,.15),(.035,.13,.06),.01),box(q,(.07,0,.15),(.035,.13,.06),.01),cyl(q,(-.26,0,.10),(.1,0,.10),.016,.003),cyl(q,(-.25,-.10,.10),(-.25,.10,.10),.008,.002)],0),(-.42,-.55,.895),(.30,.16,0,.23),.010,ir,300))
    for i,(x,y,a) in enumerate(((.25,-.1,.3),(.35,.1,1.2),(.05,.25,-.4))): P.append(pt('tool%d'%i,lambda q,i=i: np.minimum(cyl(q,(-.13,0,.016),(.05,0,.016),.014,.003),box(q,(.09,0,.018),(.035,.03+.02*(i==0),.016),.004)),(x,y,.895),(.15,.06,0,.04),.007,[wd2(PINE,0,3),ir,metal('7a7d80',None,.4,.4,.5,4)][i],70,a))
    P+=crate((.35,.65,.895),(.17,.22,.09),'6d5138','cb',.15)
    P.append(pt('lamp',lambda q: np.min([cyl(q,(0,0,0),(0,0,.02),.09,.004),chain(q,[(0,0,.02),(-.05,0,.28),(.13,0,.46)],[.010,.010,.010]),np.maximum(np.abs(cone(q,(.10,0,.47),(.20,0,.38),.035,.085))-.004,(q@u_((1,0,-.9)))-u_((1,0,-.9))@A([.205,0,.375]))],0),(-.2,.35,.895),(.31,.11,0,.52),.009,metal('3f5a52','22302b',.45,.2,.6,6),340)); P+=[pt('bulb',lambda q: ell(q,(0,0,0),(.035,.035,.035)),(-.02,.35,1.27),(.04,.04,-.04,.04),.010,lambda c: dict(c=np.tile(H('ffe6a8'),(c.n,1)),r=.3),30)]
    P.append(pt('mug',lambda q: np.maximum(np.abs(ln(q[:,:2])-.036)-.005,np.abs(q[:,2]-.045)-.045),(.55,-.62,.895),(.045,.045,0,.095),.006,paint('8c4a3a','5a2c22',.5),90)); return P
def fridge():
    """two-door icebox, .7 deep (x) x 2.0 x 2.2, the doors face +x"""
    en=lambda s: paint('8f9c98','6d7a78',.45,seed=s,extra=lambda c,col: mix(mix(col,H('5a3a26'),sst(.62,.74,fbm(c.P,5,4,3)+.25*sst(.35,.0,c.P[:,2])+.10*(1-c.ao))),H('c0c8c2'),np.clip(c.cv,0,.4)))
    def f(p): d=box(p,(0,0,1.12),(.33,.99,1.06),.05); s=np.minimum(np.abs(p[:,1]),np.abs(p[:,2]-1.55)+9*(p[:,1]>9)); return np.maximum(d,-np.maximum(s-.012,.26-p[:,0]))
    P=[Part('body',f,(-.36,-1.02,0),(.37,1.02,2.22),.03,en(1),700),Part('feet',lambda p: np.min([box(p,(x*.25,y*.85,.03),(.04,.04,.04),.005) for x in(-1,1) for y in(-1,1)],0),(-.32,-.92,0),(.32,.92,.08),.016,metal('2c2e31',None,.6),60)]
    for y in(-.10,.10): 
        for z,h in((1.0,.26),(1.82,.14)): P.append(Part('hd%g%g'%(y,z),lambda p,y=y,z=z,h=h: np.minimum(box(p,(.385,y,z),(.014,.016,h),.006),np.minimum(box(p,(.36,y,z-h+.03),(.03,.012,.012),.003),box(p,(.36,y,z+h-.03),(.03,.012,.012),.003))),(.32,y-.03,z-h-.02),(.41,y+.03,z+h+.02),.010,metal('a7a9a6','5b5d5c',.3,.6,.6,3),70))
    rg=np.random.default_rng(2)
    for i in range(6): y,z=rg.uniform(-.8,.8),rg.uniform(.9,1.9); P.append(pt('mg%d'%i,lambda q: box(q,(0,0,0),(.008,.05,.065),.001),(.338,y,z),(.018,.058,-.074,.074),.007,paint(['b8ab86','9a4038','a99c7c'][i%3],None,.9,seed=i),12,0,rx(rg.uniform(-.2,.2))))
    return P
def boxes(): return [pt('bx',lambda q: np.minimum(box(q,(0,0,.18),(.215,.215,.18),.006),box(q,(.0,0,.372),(.20,.10,.004),.001,ry(.12))),(0,0,0),(.23,.23,0,.41),.012,paint('8d6f4c','6b5238',.95,seed=3,extra=lambda c,col: mix(mix(col,H('b6a37a'),(np.abs(c.P[:,0])<.03)*.7),H('3a2c1e'),((np.abs(np.abs(c.P[:,2]-.17)-.035)<.006)&(np.abs(c.P[:,0])<.12)&(np.abs(c.N[:,1])>.6))*.6)),60)]
def radios():
    """the voices: a tower of dead radios, .4 deep (x) x 1.4 x 2.3, fronts face -x"""
    P=[]; Y=[(0,-.0,.0,.68,.34,'4a3324'),(1,-.18,.68,.46,.24,'5c2f28'),(2,.40,.68,.26,.20,'37463f'),(3,.05,1.16,.56,.27,'4d3a2a'),(4,-.32,1.70,.30,.20,'2f3a40'),(5,.28,1.70,.30,.28,'5a4a34')]
    for i,y,z,w,h,c in Y:
        def f(q,w=w,h=h,i=i): d=box(q,(0,0,h),(.19,w,h),.03 if i%2 else .008); g=np.maximum(np.maximum(np.abs(q[:,1]+w*.36)-w*.48,np.abs(q[:,2]-h)-h*.70),q[:,0]+.175); d=np.maximum(d,-np.maximum(g,-.012-0*q[:,0])); return d
        P.append(pt('rd%d'%i,f,(0,y,z),(.20,w+.01,0,2*h+.01),.013,(lambda base,w,h: (lambda c: (lambda o,g: dict(o,c=mix(o['c'],H('b09a68')*(.35+.65*(np.abs(((c.P[:,1]/.024)%1)-.5)<.3))[:,None],g)))(base(c),((np.abs(c.P[:,1]-y+w*.36)<w*.47)&(np.abs(c.P[:,2]-z-h)<h*.69)&(c.P[:,0]<-.12))*1.)))(wd2((c,'1e1612'),1,i+3,.4),w,h),420))
        for k in range(2): P.append(pt('kn%d%d'%(i,k),lambda q: cyl(q,(-.03,0,0),(.01,0,0),.030,.006),(-.20,y+w*(.40+.32*k),z+h*.45),(.035,.034,-.034,.034),.009,metal('9c7c46','4c3a20',.4,.4,.5,i),26))
        P.append(pt('dl%d'%i,lambda q,h=h,w=w: box(q,(0,0,0),(.006,w*.30,h*.22),.004),(-.193,y+w*.58,z+h*1.35),(.01,w*.32,-h*.24,h*.24),.010,lambda c: dict(c=mix(H('f0b45a'),H('ffdf9a'),fbm(c.P,20,2,1))*(1-.75*(np.abs(((c.P[:,1]/.030)%1)-.5)<.10))[:,None],r=.3),14))
    P.append(Part('ant',lambda p: np.minimum(cone(p,(0,-.35,2.10),(-.05,-.62,2.62),.005,.003),cone(p,(0,-.30,2.10),(.02,.02,2.55),.005,.003)),(-.07,-.65,2.08),(.04,.04,2.64),.009,metal('a4a6a8',None,.3,.6,.3,4),40)); return P
def table():
    """the hunting table 2.0 x 1.0 x .86: a city map, pins and string, a lighter, an ashtray"""
    P=[Part('tb',lambda p: np.min([box(p,(0,0,.81),(1.0,.5,.03),.008),box(p,(0,0,.72),(.90,.42,.06),.006)]+[cone(p,(x*.88,y*.40,.75),(x*.92,y*.44,.0),.045,.026) for x in(-1,1) for y in(-1,1)],0),(-1.02,-.52,0),(1.02,.52,.85),.024,wd2(OAK,0,9,.4),340)]
    def mc_(c):
        x,y=c.P[:,0],c.P[:,1]; b=mix(H('9c8a62'),H('c2b184'),fbm(c.P,5,4,3)); q=(c.P@rz(.35)); g=np.minimum(np.abs(((q[:,0]/.115)%1)-.5)*.115,np.abs(((q[:,1]/.085)%1)-.5)*.085); b=mix(b,H('6d5f45'),sst(.0055,.003,np.abs(g-.0))*.8); rv=np.abs(y-.12*np.sin(x*4.5)-.06); b=mix(b,H('6f8a8c'),sst(.032,.026,rv)*.9)
        for i,(a,d) in enumerate(((-.62,.22),(-.25,-.24),(.12,.27),(.38,-.18),(.70,.16),(.62,-.30))): r=np.hypot(x-a,y-d); b=mix(b,H('9a1f1c'),((np.abs(r-.052)<.006)|((np.abs((x-a)-(y-d))<.005)&(r<.05)*(i<1)))*.9)
        return dict(c=b*(.75+.25*np.cos(x*18)*.3)[:,None]*(.5+.5*c.ao)[:,None],r=.95)
    P.append(SP('map',lambda s_,t: np.stack([(s_-.5)*1.70,(t-.5)*.86,.853+.0035*np.sin((s_-.5)*15+(t-.5)*4)],1),8,4,mc_,thick=.006,flip=1))
    for i,(a,d) in enumerate(((-.62,.22),(-.25,-.24),(.12,.27),(.38,-.18),(.70,.16),(.62,-.30))): P.append(pt('pin%d'%i,lambda q: np.minimum(ell(q,(0,0,.05),(.014,.014,.014)),cone(q,(0,0,0),(0,0,.045),.002,.003)),(a,d,.85),(.016,.016,0,.066),.006,paint('b3201e' if i else '2f6a4a',None,.3),26))
    P.append(pt('ash',lambda q: np.maximum(np.maximum(ln(q[:,:2])-.07,np.abs(q[:,2]-.016)-.016),.052-ln(q[:,:2])-(q[:,2]<.008)*1.),(-.80,-.33,.85),(.075,.075,0,.034),.007,paint('4a5a5e','2c383b',.2),70)); P+=book((.84,.30,.845),(.085,.11,.016),'2c3a30',.3,'bk'); return P
def cage():
    """iron cage: 1.4 (x) x 1.6 x 2.45, welded from bed frames and rebar. open to nobody"""
    ir=metal('5a4a40','2a201c',.75,.3,1.,8); x0,x1=-.70,.70
    P=[]; T=lambda n,q,r,sg=6: P.append(tubeP(n,[A(v) for v in q],[r]*len(q),ir,sg,2))
    for i in range(7): T('f%d'%i,[(x0,-.8+1.6*i/6,0),(x0,-.8+1.6*i/6,2.32)],.027)
    for s_ in(-1,1):
        for i in range(1,5): T('s%d%d'%(s_,i),[(x0+1.4*i/4,s_*.8,0),(x0+1.4*i/4,s_*.8,2.32)],.027)
    for z in(.06,1.2,2.32): T('r%g'%z,[(x1,-.8,z),(x0,-.8,z),(x0,-.8,z+.0001),(x0,.8,z),(x0,.8,z+.0001),(x1,.8,z)],.034)
    for i in range(1,5): T('t%d'%i,[(x0,-.8+1.6*i/5,2.34),(x1,-.8+1.6*i/5,2.34)],.024)
    lock=pt('lock',lambda q: np.min([box(q,(0,0,0),(.03,.055,.065),.012),np.maximum(tor(q,(0,0,.065),.038,.010,0),-q[:,2])],0),(x0-.05,.13,1.12),(.05,.07,-.08,.13),.009,metal('9a7a3c','4c3a1e',.4,.5,.7,2),160)
    return P+[lock]
def bed():
    """a mattress on the floor and a blanket he doesn't fold. 1.1 x 2.0"""
    f=lambda p: np.minimum(box(p,(0,0,.10),(.52,.97,.085),.05)+.006*np.sin(p[:,0]*28)*np.sin(p[:,1]*28),ell(p,(.02,.72,.215),(.33,.17,.075)))
    def bl(s_,t):
        x=(s_-.5)*1.30; y=-1.0+t*1.42+.10*np.sin(x*5)*t; p=np.stack([x,y,x*0],1); z=.222+.030*np.sin(x*9+3*fbm(p,2.5,3,4))*np.sin(y*5+2)+.02*fbm(p,7,3,8); z=np.where(np.abs(x)>.50,np.maximum(z-(np.abs(x)-.50)*1.5,.02),z); return np.stack([x*(1-.10*sst(.5,.65,np.abs(x))),y,z],1)
    return [Part('mat',f,(-.56,-1.0,0),(.56,1.0,.32),.026,paint('8a8474','5f5b50',.95,seed=2,extra=lambda c,col: mix(col,H('5a4a34'),sst(.6,.75,fbm(c.P,4,3,7))*.5)),500),SP('blk',bl,14,14,paint('3f4c5c','27303c',.98,seed=5,extra=lambda c,col: mix(col,H('7c3a34'),(np.abs(((c.P[:,1]/.24)%1)-.5)<.09)*.7)),thick=.014,flip=1)]
def basket():
    """Vig's corner: a wicker bed with his blanket, a dented bowl"""
    def w(p): r=np.hypot(p[:,0],p[:,1]*1.12); d=np.sqrt((r-.40)**2+((p[:,2]-.10)*.75)**2)-.075-.010*np.sin(np.arctan2(p[:,1],p[:,0])*26+np.floor(p[:,2]/.035)*3.1)*np.sin(p[:,2]*90); return np.minimum(d,np.maximum(r-.40,np.abs(p[:,2]-.03)-.03))*.8
    cu=lambda p: np.maximum(np.hypot(p[:,0],p[:,1]*1.12)-.35,np.abs(p[:,2]-.085-.03*fbm(p,6,3,3))-.035)
    return [Part('wk',w,(-.52,-.46,0),(.52,.46,.22),.016,paint('8a6238','553a20',.9,seed=4),760),Part('cu',cu,(-.37,-.34,.02),(.37,.34,.17),.018,paint('6e2a24','471a17',.98,seed=6,extra=lambda c,col: mix(col,H('9c8a68'),((np.abs(((c.P[:,0]/.14)%1)-.5)<.07)|(np.abs(((c.P[:,1]/.14)%1)-.5)<.07))*.45)),300),pt('bowl',lambda q: np.maximum(np.maximum(ln(q[:,:2])-.095+.2*(.06-q[:,2]),np.abs(q[:,2]-.032)-.032),-np.maximum(ln(q[:,:2])-.080,.012-q[:,2])),(.62,.16,0),(.11,.11,0,.07),.009,metal('9aa0a2','4a4e52',.3,.6,.7,5),160)]
def rug():
    def col(c): x,y=c.P[:,0],c.P[:,1]; n=fbm(c.P,7,4,3); m=np.minimum(1.1-np.abs(x),1.6-np.abs(y)); b=mix(H('5c2a26'),H('7a3a30'),n); dm=np.abs(((np.abs(x)+np.abs(y)*.8)/.36)%1-.5); b=mix(b,H('b08c54'),(dm<.10)*(m>.22)*.65); b=mix(b,H('27323a'),(np.abs(m-.15)<.055)*.9); b=mix(b,H('b08c54'),(np.abs(np.abs(m-.15)-.062)<.010)*.7); b=mix(b,H('3a2620'),sst(.56,.74,fbm(c.P,2.2,4,8))*.6); return dict(c=b*(.86+.2*np.sin(y*520))[:,None]*(.5+.5*c.ao)[:,None],r=.98)
    def f(s,t): x=(s-.5)*2.2; y=(t-.5)*3.2; return np.stack([x+.02*np.sin(y*3),y,.010+.004*np.sin(x*7+y*3)],1)
    p=SP('rug',f,6,8,col,thick=.012,flip=1); p.nocull=True; return [p]
def mess(k=0):
    """what piles up: 0 = bottles, takeout, laundry. 1 = case files, photos, worse"""
    rg=np.random.default_rng(20+k); P=[]
    if k==0:
        for i in range(5): x,y=rg.uniform(-.5,.5,2); P+= [pt('bt%d'%i,bottle((0,0,0),.24,.036)[0].f,(x,y,0 if i%3 else .036),(.04,.04,0,.25),.008,paint(['3f5f45','6a4424','4a5a60'][i%3],None,.25,seed=i),70,rg.uniform(0,6),None if i%3 else rx(1.571))]
        for i in range(2): x,y=rg.uniform(-.4,.4,2); P.append(pt('pz%d'%i,lambda q: box(q,(0,0,.022),(.19,.19,.022),.004),(x,y,.045*i),(.2,.2,0,.05),.014,paint('a08a68','7c6a4e',.95,seed=i,extra=lambda c,col: mix(col,H('8a2a22'),(np.hypot(c.P[:,0]-0,c.P[:,1])<9)*(fbm(c.P,6,2,2)>.6)*.5)),30,rg.uniform(0,3)))
        P.append(Part('cl',lambda p: (ell(p,(.35,-.45,.05),(.34,.24,.10))+.05*(fbm(p,6,4,9)-.5)+.02*np.sin(p[:,0]*30+p[:,1]*20))*.6,(-.1,-.8,0),(.8,-.1,.22),.018,paint('4a5260','2c323c',.98,seed=9),260))
    else:
        for i in range(9): x,y=rg.uniform(-.65,.65,2); w=rg.uniform(0,6.28); P.append(pt('fl%d'%i,lambda q,i=i: box(q,(0,0,.006),(.12,.16,.005),.001),(x,y,.003*i),(.125,.165,0,.02),.014,lambda c,i=i: dict(c=H(['a8915e','c4baa2','2c2a28','b5aa90'][i%4])*(.7+.4*fbm(c.P,12,3,i))[:,None]*(1-.5*((np.sin(c.P[:,1]*260)>.4)&(c.N[:,2]>.7)*(i%4!=2)))[:,None],r=.95),14,w))
        P+=crate((.30,.35,.0),(.24,.20,.15),'5c4632','bx',.3); P.append(Part('st',lambda p: np.maximum(np.abs(p[:,2]-.004)-.004,np.hypot(p[:,0]+.3,p[:,1]+.2)-.34-.14*(fbm(p,4,3,5)-.5)*2),(-.8,-.7,-.008),(.2,.3,.02),.008,lambda c: dict(c=np.tile(H('1f0f0d'),(c.n,1)),r=.25),80))
    return P
def hatch(): return [pt('ht',lambda q: np.minimum(np.maximum(box(q,(0,0,.012),(.44,.44,.012),.003),-(np.abs(((q[:,0]/.147)%1)-.5)*.147-.069)*1.*0-9),tor(q,(.30,0,.026),.045,.007,2)),(0,0,0),(.45,.45,0,.05),.012,wd2(('4f3b2a','2a1e16'),1,14,.6),90)]
def spikes():
    rg=np.random.default_rng(6); P=[]
    for i in range(9): a=i*2.4; r=.05+.035*i; h=rg.uniform(.22,.40); t=rg.uniform(-.3,.3,2); P.append(pt('sp%d'%i,lambda q,h=h: np.maximum((np.abs(q[:,0])*.9+np.abs(q[:,1])*2.2)-.075*(1-q[:,2]/h),np.maximum(-q[:,2],q[:,2]-h))*.45,(r*np.cos(a),r*np.sin(a),0),(.09,.05,0,h),.011,lambda c: dict(c=mix(H('5d7f8a'),H('b5cdd0'),np.clip(fbm(c.P,9,3,2)*.6+c.P[:,2]*1.6,0,1)),r=.12),26,rg.uniform(0,3),rx(t[0])@ry(t[1])))
    return P
def pit():
    """the way out: a circle burned into the boards, still hot at the edge"""
    def col(c): x,y=c.P[:,0],c.P[:,1]; r=np.hypot(x,y); a=np.arctan2(y,x); n=fbm(c.P,5,4,3); q=r+.10*(n-.5); b=mix(H('0a0607'),H('1d1210'),sst(.35,.62,q)); em=np.exp(-((q-.66)/.035)**2)*(.5+.7*fbm(c.P,16,3,5)); b=mix(b,H('f0702a'),np.clip(em,0,1)); b=mix(b,H('1a100c'),sst(.70,.76,q)*.9*sst(1.0,.8,q)); ln_=((np.abs(r-.84)<.012)|((np.abs(((a/6.283*7)%1)-.5)<.03)&(r>.70)&(r<.84))); b=mix(b,H('b9ab8c'),ln_*.8*(n>.35)); return dict(c=b,r=.9)
    p=SP('pit',lambda s,t: np.stack([(t*.92)*np.cos(s*2*np.pi),(t*.92)*np.sin(s*2*np.pi),.012+0*s],1),20,4,col,flip=-1); p.nocull=True; return [p]
def trophy(k):
    if k=='vesper': return [pt('col',lambda q: np.maximum(np.abs(np.hypot(q[:,0],q[:,2])-.13)-.008,np.abs(q[:,1]+.0)-.030)-.002,(0,0,0),(.15,.04,-.15,.15),.008,lambda c: dict(c=mix(H('e6dfcf'),H('7a1518'),sst(.55,.62,fbm(c.P,9,3,4)))*(.5+.5*c.ao)[:,None],r=.7),160)]
    if k=='gus': return [pt('coin',lambda q: np.minimum(cyl(q,(0,-.012,0),(0,.012,0),.135,.006),np.maximum(np.abs(np.hypot(q[:,0],q[:,2])-.115)-.008,np.abs(q[:,1])-.018)),(0,0,0),(.14,.025,-.14,.14),.008,metal('c89a3c','6d4c1c',.3,.6,.6,2),160)]
    if k=='rook': return [pt('mask',lambda q: np.maximum(np.maximum(np.abs(ell(q,(0,.05,0),(.13,.11,.17)))-.010,q[:,1]-.03),-np.min([box(q,(s*.05,-.05,.035),(.028,.08,.012),.004) for s in(-1,1)]+[box(q,(x*.022,-.05,-.075),(.006,.08,.035),.002) for x in(-2,-1,0,1,2)],0)),(0,0,0),(.15,.09,-.19,.19),.008,metal('5b5d61','2a241f',.55,.4,1.,3),420)]
    if k=='ines': return [pt('rap',lambda q: np.min([np.maximum(np.abs(q[:,0])-.012,np.abs(q[:,1])-.005)+np.where((q[:,2]<-.02)|(q[:,2]>.20+.03*np.sin(q[:,0]*200)),.05,0),np.abs(ell(q,(0,0,-.03),(.07,.05,.035)))-.005+np.where(q[:,2]>-.02,.03,0),cyl(q,(0,0,-.19),(0,0,-.05),.014,.003),ell(q,(0,0,-.20),(.022,.022,.022))],0),(0,0,0),(.08,.06,-.23,.25),.0065,metal('c9c6b8','6d6a60',.25,.6,.4,5),300)]
    return [pt('rat',lambda q: np.min([np.abs(ell(q,(0,0,.09),(.085,.07,.085)))-.006,cyl(q,(0,0,-.19),(0,0,.02),.014,.003),tor(q,(0,0,-.20),.034,.009,1)],0),(0,0,0),(.10,.08,-.25,.19),.0075,paint('b9b86a','6d6c34',.4,seed=3,extra=lambda c,col: mix(col,H('7a2a50'),(np.abs(c.P[:,2]-.09)<.018)*.9)),260)]
APT=dict(boards=lambda: (boards(1),1024),apt=lambda: (abay('',1),512),aptw=lambda: (abay('win',2),512),aptb=lambda: (abay('',5,1.),512),aptd=lambda: (abay('door',3,.4),512),cork=lambda: (cork(),512),frame=lambda: (frame_(),256),bench=lambda: (bench(),512),fridge=lambda: (fridge(),512),box=lambda: (boxes(),256),radios=lambda: (radios(),512),table=lambda: (table(),1024),cage=lambda: (cage(),512),bed=lambda: (bed(),512),basket=lambda: (basket(),256),rug=lambda: (rug(),512),mess=lambda: (mess(0),256),mess2=lambda: (mess(1),256),hatch=lambda: (hatch(),256),spikes=lambda: (spikes(),256),pit=lambda: (pit(),512),**{'trophy_'+k:(lambda k=k: (trophy(k),256)) for k in('vesper','gus','rook','ines','hollis')})
if __name__=='__main__':
    import traceback
    for k in sys.argv[1:]:
        try: P,r=APT[k](); static('pw_'+k,P,r)
        except Exception: print('ERR',k); traceback.print_exc(limit=3)

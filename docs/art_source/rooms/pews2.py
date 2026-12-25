"""What the real Pews needs beyond room.py's kit: the game's own solids (piers, crates, altar screen) and everything you pick up. Same paint, same bake. python3 pews2.py <piece>..."""
from room import *
STONE=lambda seed,bad=0.: (lambda c: (lambda n,n2,z: dict(c=(lambda b: mix(mix(b,H('17161a'),sst(.62-.2*bad,.80-.2*bad,fbm(c.P,2.2,4,seed+3))*.75),H('8d8472'),(sst(.62,.72,fbm(c.P*A([1,1,.25]),7,3,seed+6))*.55*bad)))(mix(H('474a50'),H('74736f'),np.clip(n*1.3-.2+c.cv*.10,0,1))*(.88+.24*n2)[:,None]*(.45+.55*c.ao)[:,None]*(1+.14*c.N[:,2:3])),r=.9))(fbm(c.P,3,4,seed),fbm(c.P,20,3,seed+1),c.P[:,2]))
def pier(bad=0.,seed=0):
    """1 x 1 x 3 m, the game's pillar. moulded foot and head, four courses of block, chips"""
    def f(p):
        q=p+.02*(np.stack([fbm(p,2.5,3,seed),fbm(p,2.5,3,seed+1),p[:,0]*0+.5],1)-.5); a=np.maximum(np.abs(q[:,0]),np.abs(q[:,1])); z=q[:,2]
        w=np.interp(z,[0,.16,.17,.26,.34,.36,2.50,2.54,2.62,2.70,2.72,2.86,2.88,3.0],[.50,.50,.47,.47,.41,.40,.38,.42,.43,.46,.49,.50,.50,.485])
        ch=(np.abs(q[:,0])+np.abs(q[:,1]))*.7071; d=np.maximum(a-w,(ch-(w*1.4142-.05)))*.8
        s=np.where((z>.40)&(z<2.46),np.abs(((z-.40)/.515)%1-.5),0); d=d+.012*sst(.470,.492,s); d=np.maximum(d,np.maximum(-z,z-3.0))
        n=fbm(p,3.2,4,seed+9); return np.maximum(d,-(np.maximum(.34-n,.0)*0+ (n-.30-.10*bad)*.5+ np.minimum(.46-ch*.62,.2)*.6)) if bad else d
    P=[Part('pier',f,(-.54,-.54,-.01),(.54,.54,3.02),.026,STONE(seed,bad),1500)]
    if bad:
        def wx(p): n=fbm(p*A([1,1,.4]),8,3,seed+30); a=np.maximum(np.abs(p[:,0]),np.abs(p[:,1])); lo=2.90-.55*(n**1.5)*(1.2+np.sin(np.arctan2(p[:,1],p[:,0])*9)); return np.maximum(np.maximum(np.maximum(a-.515,p[:,2]-3.03),lo-p[:,2])*.7,-(a-.44)*(p[:,2]<2.98)-.0) 
        P.append(Part('wax',wx,(-.55,-.55,2.2),(.55,.55,3.05),.018,WAX(seed),700))
    return P
def crates():
    """1.2 x 1.2 x 1.0 m: two hymnal crates under a third, books, one cold candle"""
    P=[]; c1=crate((-.30,.02,0),(.28,.56,.27),'5b4636','c1'); c2=crate((.31,.05,0),(.27,.52,.25),'4f3d31','c2',.05); c3=crate((-.10,-.06,.54),(.40,.36,.20),'5f4a38','c3',-.12); P+=c1+c2+c3
    rg=np.random.default_rng(4)
    for i,(x,y,z,w) in enumerate(((.36,.30,.50,.3),(.38,.28,.54,-.2),(.34,.31,.58,.5),(-.20,.02,.94,.2),(-.18,.03,.975,-.35),(.10,-.16,.94,.9))): P+=book((x,y,z),(.085,.12,.018),['4a2427','26323d','3c3a2c'][i%3],w,'b%d'%i)
    return P
def screen():
    """behind the altar: a black oak screen and a bare cross going up into the dark. 2.2 x .3 m foot, 4.2 m tall"""
    ar=lambda x,z,w,z0,z1: np.where(z<z1,np.maximum(np.abs(x)-w,z0-z),np.hypot(x,(z-z1)*.8)-w)
    def pan(p):
        d=box(p,(0,0,.86),(1.08,.11,.86),.01); d=np.minimum(d,box(p,(0,0,.09),(1.14,.15,.09),.015)); d=np.minimum(d,box(p,(0,0,1.74),(1.16,.16,.055),.015)); u=((p[:,0]+1.05)/.42)%1*.42-.21; a=np.maximum(ar(u,p[:,2]-.0,.145,.30,1.28),.075-p[:,1]); a=np.where(np.abs(p[:,0])<1.05,a,1.); return np.maximum(d,-a)
    def cross(p):
        q=p+.012*(np.stack([fbm(p,3,3,3),fbm(p,3,3,4),p[:,0]*0+.5],1)-.5); d=np.minimum(box(q,(0,0,2.98),(.095,.065,1.22),.012),box(q,(0,0,3.52),(.62,.065,.095),.012)); return d
    def wx(p): n=fbm(p*A([1,1,.35]),8,3,31); s=np.minimum(pan(p),cross(p)-.0); lo=1.60-.75*(np.sin(p[:,0]*21+5*n)*.5+.5)*n; m=np.exp(-(np.abs(p[:,0])/.75)**4); d=s-.030*(.4+n)*m; return np.maximum(np.maximum(d,(lo-p[:,2])*.7),p[:,2]-2.05-.35*n)
    return [Part('panel',pan,(-1.2,-.2,-.01),(1.2,.2,1.82),.016,wd(2,41,.7),1500),Part('cross',cross,(-.66,-.1,1.72),(.66,.1,4.23),.016,wd(2,47,.5),420),Part('wax',wx,(-1.25,-.24,.7),(1.25,.24,2.5),.016,WAX(5),1300)]
def plate():
    br=metal('a8843f','5c4522',.40,.5,.7,3)
    def f(q): r=ln(q[:,:2]); return np.maximum(np.maximum(q[:,2]-np.interp(r,[0,.24,.30,.36,.375],[.018,.018,.050,.072,.072]),np.interp(r,[0,.20,.30,.36,.375],[.0,.0,.030,.058,.064])-q[:,2])*.7,r-.375)
    P=[pt('plate',f,(0,0,0),(.39,.39,-.005,.085),.0080,br,900),pt('felt',lambda q: np.maximum(ln(q[:,:2])-.235,np.abs(q[:,2]-.018)-.004),(0,0,0),(.25,.25,.0,.04),.0100,paint('5a1218','3a0c12',.98,seed=2),120)]
    rg=np.random.default_rng(8)
    for i in range(9): a,r=rg.uniform(0,6.28),.20*np.sqrt(rg.random()); R=rx(rg.uniform(-.25,.25))@ry(rg.uniform(-.25,.25)); P.append(pt('coin%d'%i,lambda q: cyl(q,(0,0,-.004),(0,0,.004),.022+.006*(i%3==0),.002),(r*np.cos(a),r*np.sin(a),.032+.004*i%.02),(.03,.03,-.008,.008),.0040,metal(['b9964a','9a9c9e','8a5a34'][i%3],None,.4,.5,.4,i),34,0,R))
    for i,(x,y,w) in enumerate(((-.05,.07,.4),(.08,-.04,-.7),(-.09,-.08,1.4))): P.append(pt('bill%d'%i,lambda q: np.maximum(np.maximum(np.abs(q[:,2]-.018*np.sin(q[:,0]*38+i)-.006*np.sin(q[:,1]*60))-.0035,np.abs(q[:,0])-.080),np.abs(q[:,1])-.034)*.7,(x,y,.055+.008*i),(.085,.04,-.03,.03),.0050,paint('77866a','4e5b48',.95,seed=i),130,w))
    return P
def tapers():
    """loot: six cold tapers tied with a red ribbon"""
    P=[]; k=0
    for i,(x,z) in enumerate(((-.056,.030),(0,.030),(.056,.030),(-.028,.078),(.028,.078),(0,.124))):
        L=.24+.03*np.sin(i*2.3); P.append(pt('tp%d'%i,lambda q: np.minimum(cone(q,(0,-L,0),(0,L*.92,0),.027,.021),cone(q,(0,L*.9,0),(0,L*1.08,.004),.004,.003)),(x,.01*np.sin(i*4),z),(.032,.30,-.032,.032),.0060,lambda c: dict(c=mix(H('9c8a66'),H('d8c79c'),np.clip(fbm(c.P,14,3,i)*.9+.1,0,1))*(.45+.55*c.ao)[:,None]*(1+.2*c.N[:,2:3]),r=.5),110))
    P.append(pt('rib',lambda q: np.maximum(np.abs(np.hypot(q[:,0]*.92,(q[:,2]-.066)*.98)-.094)-.006,np.abs(q[:,1])-.028),(0,0,0),(.12,.035,-.04,.18),.0060,paint('7c1a20','4c0f16',.8,seed=4),260)); return P
def shards():
    """loot: a broken saint, red and blue glass still in its lead"""
    rg=np.random.default_rng(3); P=[]; cols=['6d8ea0','8c2a2e','3c5a78','b08c4a','5b7c8c','7a2430','8fa7b0','40586c']
    for i in range(8):
        a=i*2.4; r=.05+.022*i; n=rg.integers(3,6); th=np.sort(rg.uniform(0,6.28,n)); th=np.linspace(0,6.28,n,endpoint=False)+rg.uniform(-.35,.35,n); s=rg.uniform(.07,.125); pol=[(s*np.cos(t)*rg.uniform(.7,1.1),s*np.sin(t)*rg.uniform(.7,1.1)) for t in th]; R=rx(rg.uniform(-.32,.32))@ry(rg.uniform(-.32,.32)); cc=cols[i]
        g=lambda q,pol=pol: np.maximum(poly2(q[:,0],q[:,1],pol),np.abs(q[:,2])-.006)
        P.append(pt('sh%d'%i,g,(r*np.cos(a),r*np.sin(a),.035+.011*i),(.15,.15,-.01,.01),.0060,lambda c,cc=cc: dict(c=mix(H(cc)*.55,np.minimum(H(cc)*1.45,1),np.clip(fbm(c.P,16,3,2)*1.4-.2,0,1))*(.6+.4*c.ao)[:,None],r=.12),44,rg.uniform(0,6),R))
        if i%2==0: P.append(pt('ld%d'%i,lambda q,pol=pol: np.maximum(np.abs(poly2(q[:,0],q[:,1],pol))-.0065,np.abs(q[:,2])-.010),(r*np.cos(a),r*np.sin(a),.035+.011*i),(.15,.15,-.012,.012),.0060,paint('2b2c30','15161a',.6),150,0,R))
    return P
def censer():
    """loot: a brass censer on its side in a coil of chain"""
    br=metal('9c7a3c','4c3a20',.42,.5,.8,5); R=rx(1.15)
    def f(q): r=ln(q[:,:2]); z=q[:,2]; b=np.abs(r-np.interp(z,[-.13,-.11,-.08,-.02,.02,.09,.14,.17],[.05,.035,.075,.105,.105,.075,.03,.012]))-.006; b=np.maximum(b,np.abs(z-.02)-.15); a=np.arctan2(q[:,1],q[:,0]); h=np.maximum(np.abs(((a/6.283*8)%1)-.5)*.10-.022,np.abs(z-.065)-.020); return np.minimum(np.maximum(b,-h),np.maximum(np.abs(r-.110)-.008,np.abs(z-.012)-.010))
    P=[pt('cens',f,(-.02,.02,.105),(.13,.13,-.15,.19),.0070,br,900,.6,R)]
    pts=[(.10+.15*np.cos(t*1.0)*(1-.02*t),-.03+.13*np.sin(t),.012+.004*np.sin(t*3)) for t in np.linspace(0,8.6,34)]
    for i in range(len(pts)-1):
        a,b=A(pts[i]),A(pts[i+1]); m=(a+b)/2; Rm=aim(a,b,(0,0,1)); P.append(pt('lk%d'%i,lambda q,i=i: np.sqrt((np.sqrt((q[:,0] if i%2 else q[:,1])**2+(q[:,2]*.62)**2)-.013)**2+(q[:,1] if i%2 else q[:,0])**2)-.0046,m,(.022,.022,-.034,.034),.0045,metal('85868a','3a3b40',.45,.5,.6,7),30,0.,Rm))
    return P
def pipe(L=.9):
    """the first weapon: a length of cold water pipe, taped grip, a tee on the end. along z, centred"""
    st=metal('8c9096','3f444b',.38,.55,.9,3)
    def f(q): r=ln(q[:,:2]); z=q[:,2]; d=r-.034; th=np.where(z>L/2-.075,.0018*np.sin(z*1400*.25),0); d=np.maximum(d+th,np.abs(z)-L/2); cp=np.maximum(r-np.where(np.abs(z-(L/2-.115))<.036,.047,.0),np.abs(z-(L/2-.115))-.038); tee=np.maximum(np.hypot(q[:,1],z-(L/2-.115))-.036,np.abs(q[:,0]-.030)-.055); d=np.minimum(np.minimum(d,cp),tee); return np.maximum(d,-(np.maximum(r-.025,(L/2-.05)-np.abs(z))))
    return [Part('pipe',f,(-.06,-.06,-L/2-.01),(.10,.06,L/2+.01),.0075,st,760),pt('tape',lambda q: np.maximum(ln(q[:,:2])-.0385-.002*np.sin(q[:,2]*160+np.arctan2(q[:,1],q[:,0])),np.abs(q[:,2])-.10),(0,0,-L/2+.16),(.05,.05,-.11,.11),.0070,paint('22222a','121216',.95,seed=6),260)]
def litter(seed=0):
    """floor dressing you walk over: torn hymnals, plaster, one kicked candlestick"""
    rg=np.random.default_rng(seed); P=[]
    for i in range(5):
        x,y=rg.uniform(-.6,.6,2); w=rg.uniform(0,6.28); pg=['9a917c','8a8270'][i%2]; 
        P.append(pt('pg%d'%i,lambda q,i=i: np.maximum(np.maximum(np.abs(q[:,2]-.010-.012*np.abs(np.sin(q[:,0]*14+i))-.006*np.sin(q[:,1]*11+i))-.0035,np.abs(q[:,0])-.13),np.abs(q[:,1])-.095)*.75,(x,y,0),(.135,.10,-.01,.04),.0070,lambda c,pg=pg,i=i: (lambda q: dict(c=mix(mix(H(pg)*.72,H(pg),np.clip(fbm(c.P,9,3,i)*1.2,0,1)),H('35302c'),((np.sin(q[:,1]*2*np.pi/.019)>.35)&(np.abs(np.abs(q[:,0])-.065)<.048)&(np.abs(q[:,1])<.078)&(c.N[:,2]>.6))*.55)*(.5+.5*c.ao)[:,None],r=.95))((c.P-A((x,y,0)))@rz(w)),90,w))
    for i in range(9): x,y=rg.uniform(-.8,.8,2); s=rg.uniform(.025,.075); P.append(rock('rk%d'%i,(x,y,s*.35),(s,s*.8,s*.55),'6c6a66',i+seed,34))
    if seed==0: P.append(pt('stick',lambda q: (ln(q[:,:2])-np.interp(q[:,2],[0,.015,.03,.05,.10,.12,.14,.24,.26,.28,.30],[.075,.075,.045,.018,.016,.028,.016,.016,.034,.040,.040]))*.7+np.where((q[:,2]<0)|(q[:,2]>.30),.02,0),(.25,-.2,.062),(.08,.08,-.0,.30),.0070,metal('8d6f3a','43331d',.45,.5,.8,9),420,.8,rx(1.45)))
    return P
def low():
    """the near wall: a stone step 3.5 m long, .6 high, .6 deep. the camera looks over it"""
    def f(p): q=p+.02*(np.stack([fbm(p,2.2,3,5),fbm(p,2.2,3,6),fbm(p,2.2,3,7)],1)-.5); d=np.minimum(box(q,(0,0,.27),(1.76,.29,.27),.02),box(q,(0,0,.56),(1.76,.33,.045),.015)); s=np.abs(((p[:,0]+1.75)/.875)%1-.5); return d+.012*sst(.485,.496,s)*(p[:,2]<.5)
    return [Part('low',f,(-1.78,-.36,-.01),(1.78,.36,.63),.026,STONE(6,.3),420)]
def bay(k,s,bad=0.):
    P=wall(k,s,bad=bad)
    for q in P: q.tris={'plaster':2200 if k=='win' else 900,'wains':260,'frame':520,'glass':90}.get(q.name,q.tris)
    return P
def lite(P,k,only=()):
    for q in P:
        if hasattr(q,'tris') and (not only or q.name.startswith(only)): q.tris=max(20,int(q.tris*k))
    return P
KIT2=dict(wall=lambda: (bay('win',1),1024),wallb=lambda: (bay('win',2,1.),1024),wallc=lambda: (bay('altar',3,.8),1024),pewb=lambda: (lite(pew(1.,2),.52),1024),candles=lambda: (lite(candles(11,1),.55),512),candles2=lambda: (lite(candles(7,5,.24,.8),.55),512),crates2=lambda: (lite(crates(),.5),1024),screen2=lambda: (lite(screen(),.6),1024),low=lambda: (low(),512),pier=lambda: (pier(0,1),1024),pierb=lambda: (pier(1.,2),1024),crates=lambda: (crates(),1024),screen=lambda: (screen(),1024),plate=lambda: (plate(),512),tapers=lambda: (tapers(),256),shards=lambda: (shards(),256),censer=lambda: (censer(),256),pipe=lambda: (pipe(),256),litter=lambda: (litter(0),512),litter2=lambda: (litter(5),512))
if __name__=='__main__':
    for k in sys.argv[1:]: P,r=KIT2[k](); static('pw_'+k,P,r)

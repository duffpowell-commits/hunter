"""Cain, True demon. python3 demon.py body|head|play"""
from eld import *
PLAY=len(sys.argv)>1 and sys.argv[1]=='play'   # the light version is seen from high up and far off: bigger steps between light and dark
PT=lambda a,b:b if PLAY else a
TOR=['pelvis','spine_01','spine_02','spine_03'];CH=['spine_02','spine_03']
sd=lambda s:'_l' if s>0 else '_r'
ARM=lambda s:[b+sd(s) for b in('clavicle','upperarm','lowerarm','hand')];LEG=lambda s:['pelvis']+[b+sd(s) for b in('thigh','calf','foot')]
S_=lambda s:np.array([s*70.,101,50]);E_=lambda s:np.array([s*109.,uy(504),56]);H_=lambda s:np.array([s*151.5,uy(676),36.5])
T_=lambda s:np.array([s*37.,uy(755),33]);K_=lambda s:np.array([s*49.,uy(1105),38]);A_=lambda s:np.array([s*59.,uy(1412),54])
def bundle(ax,R,W,n,twist,bones,seed,H=None,ph0=0.,lo=(12,5),eyes=None,tone=0.,span=(0,1),jit=.25,out=None):
    """n sinews winding round an axis"""
    W=np.array(W)*.70;H=(W*.80 if H is None else H);twist=twist*1.45;rg=np.random.default_rng(seed);o=[];c=rs_path(np.array(ax,float),12);T,U=frame(c,(0,0,-1.));B=np.cross(T,U);t=np.linspace(0,1,12)
    for i in range(n):
        ph=ph0+2*np.pi*i/n+rg.uniform(-jit,jit);a=ph+twist*t+rg.uniform(-.3,.3)*np.sin(t*6+i);r=PI(np.linspace(0,1,len(R)),R)(t)*rg.uniform(.88,1.12);d=U*np.cos(a)[:,None]+B*np.sin(a)[:,None];p=c+d*r[:,None];w=np.array(W)*rg.uniform(.8,1.2);h=w*.62 if H is None else np.array(H)
        e=[] if not eyes else [(rg.uniform(.15,.85),w.max()*rg.uniform(.45,.75))] if rg.random()<eyes else []
        k=slice(int(span[0]*11),int(span[1]*11)+1);o+=ribbon(p[k],w,h,bones,d[k],lo=lo,seed=seed*17+i,eyes=e,tone=tone)
    return o
def fan(roots,dirs,L,w,bones,up,seed,n,lo=(5,4),bend=.10,curl=.05,tone=0.,skip=0,sharp=0):
    """a row of feathers between two root points, swinging from one direction to the other"""
    rg=np.random.default_rng(seed);R=np.array(roots,float);D=np.array(dirs,float);o=[]
    for i in range(n):
        u=(i+.5)/n;q=np.array([np.interp(u,np.linspace(0,1,len(R)),R[:,k]) for k in range(3)]);d=np.array([np.interp(u,np.linspace(0,1,len(D)),D[:,k]) for k in range(3)])+rg.normal(size=3)*.07;l=np.interp(u,np.linspace(0,1,len(L)),L)*rg.uniform(.85,1.12);q=q+rg.normal(size=3)*1.2
        o+=feather(q,d,l,w*rg.uniform(.85,1.15),rigid(q,bones),up,bend*rg.choice([-1,1])*rg.uniform(.3,1),seed*31+i,lo,tone+rg.uniform(-.15,.15),curl,sharp)
    return o
def head(close):
    """long bird-dragon skull, jaw hanging open"""
    from skimage.measure import marching_cubes
    h=.8;ax=[np.arange(-40,40.1,h),np.arange(-118,22,h),np.arange(-62,52,h)];P=np.stack(np.meshgrid(*ax,indexing='ij'),-1).astype(np.float32);Q=P.copy();Q[...,0]=np.abs(Q[...,0])
    el=lambda c,r:H2.ell(Q,c,r);co=lambda a,b,r1,r2:H2.cone(Q,a,b,r1,r2);sm=H2.smin
    d=el((0,-84,14),(17,14,22));d=sm(d,co((0,-84,-4),(0,-74,-34),12.5,7.),7);d=sm(d,co((0,-74,-34),(0,-62,-47),6.2,1.6),4)        # crown, beak
    d=sm(d,co((9,-92,-16),(21,-96,16),3.6,5.4),3.5);d=sm(d,co((21,-96,16),(30,-108,34),5.,1.),3)                                    # brow ridges
    d=sm(d,co((13,-74,-8),(21,-66,16),4.6,5.5),4);d=sm(d,co((21,-66,16),(24,-40,22),5.,3.4),4)                                       # cheek
    d=sm(d,co((4.5,-90,-26),(3.6,-99,-4),1.6,2.4),2.5);d=sm(d,co((0,-96,6),(0,-116,34),4.,.6),3)                                      # crest
    d=np.maximum(d,-el((12.5,-83,-15),(6.6,4.6,8.5)));d=np.maximum(d,-co((3.6,-77,-39),(4.6,-79,-32),1.2,1.7))                        # sockets, nostrils
    d=np.maximum(d,-el((0,-58,-14),(9.5,10,28)))                                                                                     # roof of the mouth
    j=co((21,-48,18),(13,-24,-8),4.4,4.);j=sm(j,co((13,-24,-8),(2.2,-2,-27),4.,3.4),3);j=sm(j,co((1,-3,-26),(0,14,-33),3.2,.6),2.5);j=sm(j,co((14,-26,-6),(25,-14,8),2.6,.5),2)
    d=sm(d,j,2.);v,f,_,_=marching_cubes(gaussian_filter(d.astype(np.float32),.7),0,spacing=(h,)*3);v=v+[a[0] for a in ax];f=f[:,::-1];m=trimesh.Trimesh(v,f,process=False);trimesh.smoothing.filter_taubin(m,.5,.53,6);v=np.asarray(m.vertices)
    if m.volume<0:f=f[:,::-1]
    N=normals(v,f);r=.24*np.sin(v[:,2]*.7+3*np.sin(v[:,1]*.2)+np.abs(v[:,0])*.6)+.7*fbm(v*np.array([1,1,.45]),7,2);v=v+N*(r*.7)[:,None];N=normals(v,f)
    _,_,A=lap(v,f);sm_=cKDTree(v);dd,i=sm_.query(v+N*2.4);cav=np.clip(((v[i]-v)*N).sum(1)/2.4,-1,1);crv=np.zeros(len(v));dd,i=sm_.query(v,k=24);crv=((v[i].mean(1)-v)*N).sum(1);crv=np.clip(crv/.28,-1.2,1.2)
    l=PT(1.42,2.1)+.45*r-1.0*crv+.35*fbm(v,16,9)-.35*np.clip(N[:,1],0,1);sock=np.exp(-(((np.abs(v[:,0])-12.5)/8)**2+((v[:,1]+83)/6.5)**2))*(v[:,2]<2);l-=1.6*sock;col=ramp(l);W=one('Head');o=[E('skull',v,f,N,col,2700 if close else 900,None,W=W,proj=False,rough=.62,soft=0.,scale=1.5,sig=.8)]
    # fangs
    HV=[];LV=[];rg=np.random.default_rng(1)
    def fang(b,t,r):
        for q,L in(((22,12),HV),((3,4 if close else 3),LV)):x,g,(tt,an),_,_=limb([b,(np.array(b)+t)/2+[0,0,-1.],t],[r,r*.75,.05],*q,1.,(0,0,-1.));l=np.clip(1.1-1.*np.exp(-(tt/.28)**2)+.1*np.sin(an*2),0,1.1)[:,None];L.append((x,g,np.array([.27,.15,.11])*(1-l)+np.array([.70,.60,.44])*l))
    for s in(1,-1):
        for i,u in enumerate(np.linspace(0,1,9)):b=np.array([s*np.interp(u,[0,.35,1],[1.8,7.6,15.5]),np.interp(u,[0,.3,1],[-60,-67,-65]),np.interp(u,[0,.35,1],[-46,-31,-2])]);L=np.interp(u,[0,.12,.3,1],[15,19,12,7])*rg.uniform(.85,1.1);fang(b,b+np.array([s*-.8,L,-1.5]),np.interp(u,[0,1],[2.1,1.5]))
        for i,u in enumerate(np.linspace(0,1,9)):b=np.array([s*np.interp(u,[0,.4,1],[2.2,9.,16.]),np.interp(u,[0,.4,1],[-3,-19,-38]),np.interp(u,[0,.4,1],[-29,-14,7])]);L=np.interp(u,[0,.15,1],[13,15,7])*rg.uniform(.85,1.1);fang(b,b+np.array([s*-1.5,-L*.9,-L*.35]),np.interp(u,[0,1],[1.9,1.4]))
    x,g,c=join(HV);a,b,_=join(LV);o.append(E('tooth',x,g,normals(x,g),c,0,(a,b),W=W,proj=False,keep=True,rough=.5,soft=0.,scale=1.3,aomin=.65))
    tp=[(0,-66,20),(0,-44,14),(0,-18,16),(0,12,26)];v,f,_,_,_=limb(tp,[14,17,15,10],50,24,1.,(0,0,-1.));N=normals(v,f);lv,lf,_,_,_=limb(tp,[14,17,15,10],6,7,1.,(0,0,-1.));o.append(E('core',v,f,N,np.array([.035,.014,.018])+np.array([.13,.045,.045])*np.clip(.4+.6*np.sin(v[:,1]*.55),0,1)[:,None],0,(lv,lf),W=W,proj=False,rough=.8,soft=0.,scale=.8,aomin=.6))
    # burning eyes in the sockets, throat, neck strings
    for s in(1,-1):o+=geye((s*11.8,-83,-15.5),(s*.36,-.42,-1),(s*-.30,1,-.1),9.2,6.6,W,close,(0,.05),int(3+s),0.,1.,((1.,.80,.30),(1.,.36,.06)))
    for s in(1,-1):
        o+=eye((s*25,-97,10),(s*.75,-.3,-.7),(.6,-.1*s,.7*s),5.,3.2,W,int(9+s))
        o+=arc((s*8,-70,34),62,(s*.25,.15,-1),-70 if s>0 else -30,55 if s>0 else 62,W,1.1,(s*.5,-1,0),close)
    o+=lobed([(0,-62,26),(0,-26,34),(0,14,40),(0,58,42)],[17,18,24,40],[17,18,22,28],['Head','neck_01','spine_03'],4,.8,.2,700 if close else 260,seed=77)
    SC=lambda x:(np.asarray(x,float)-[0,8,30])*1.42+[0,12,24]
    for e in o:
        if e['k']!='sinew':
            e['v']=SC(e['v'])
            if e['lo'] is not None:e['lo']=(SC(e['lo'][0]),e['lo'][1])
    Rt=rot_(PT(-14,-30),'x');TL=lambda x:(np.asarray(x,float)-[0,-6,40])@Rt.T+[0,-6,40];SK_N=len(o)
    for s in(1,-1):
        o+=wing([(s*14,-74,40),(s*24,-34,48),(s*42,18,54)],[(s*.8,.75,.35),(s*.95,.85,.3),(s*.9,1,.2)],[52,74,84],6 if close else 5,['Head','neck_01','spine_03'],(s*.35,-.2,-1),150+int(s),rows=((1.7,.5),(1.,1.)),close=close,W0=4.)
    # horns: two great pairs and a small one
    n=(260,18 if close else 9),(36,8 if close else 5)
    for s in(1,-1):
        for path,rad,rg_ in(([(14,-92,14),(44,-86,20),(82,-84,26),(112,-98,26),(120,-122,20),(104,-142,10),(80,-151,2)],[9.5,10.5,10.8,9.6,7.4,4.6,.3],15),([(20,-78,20),(58,-66,30),(108,-54,40),(152,-62,42),(172,-88,36),(166,-114,28),(148,-128,20)],[8.6,9.6,9.8,8.8,7.,4.4,.3],17),([(12,-98,22),(26,-118,34),(48,-132,40),(72,-134,40),(90,-122,36)],[5.,5.2,4.4,3.,.25],10)):
            v,f,N,c,lo=horn([(x*s*(1.0-.12*min(abs(x)/150,1))+s*3,y*1.10-9-abs(x)*.05,z) for x,y,z in path],np.array(rad)*1.12,rg_,*n,col=(PT(DK,DK*2.6),PT(np.array([.40,.285,.245]),np.array([.66,.50,.40])),PT(np.array([.80,.58,.42]),np.array([.95,.76,.56]))),seed=int(rg_+s));o.append(E('horn',v,f,N,c,0,lo,W=W,proj=False,rough=.6,soft=0.,scale=.95))
        for i,(a_,b_,c_) in enumerate((((18,-70,26),(34,-60,40),(50,-34,46)),((16,-88,30),(30,-96,52),(38,-88,74)),((20,-62,14),(38,-44,14),(44,-22,8)))):o+=ribbon([(x*s,y,z) for x,y,z in(a_,b_,c_)],[4.5,3.4,.2],[2.6,2,.2],W,(0,-1,-.3),seed=60+i+int(s)*9,lo=(6,4))
    for e in o:
        d=np.array([0,20.,-7.])
        if e['k']!='wing' and not(e['k']=='mass'):
            e['v']=TL(e['v'])+d;e['N']=e['N']@Rt.T;e['lo']=(TL(e['lo'][0])+d,e['lo'][1]) if e['lo'] is not None else None
    return o
def torso(close):
    o=[];lo=(12,5) if close else (7,4);n=lambda a,b:a if close else b;TN=TOR+['neck_01']
    o+=lobed([(0,28,42),(0,74,42),(0,124,42),(0,180,36),(0,232,33),(0,284,34),(0,330,36)],[34,60,54,36,35,48,26],[26,38,37,27,26,33,22],TN,4,1.15,.17,n(2300,900),seed=5,eyes=((.60,35,7),) if close else (),tone=PT(-.12,-.40))
    o+=bundle([(0,60,40),(0,130,42),(0,200,33),(0,290,34)],[46,50,35,42],[8,9,8,4],n(4,2),-2.0,TOR,6,lo=lo,tone=.45,H=[5,5.5,5,2.5])
    # chest: the mouth and its great eye, a big eye at the waist, a long mouth at the hip
    Q=(0,.74,-.67);up_=(0,-.64,-.77);o+=lobed([(-104,70,18),(-56,76,2),(0,80,-4),(56,76,2),(104,70,18)],[20,28,30,28,20],[18,24,25,24,18],CH,3,.6,.12,500 if close else 200,up=(0,-.6,-.8),seed=71,tone=PT(-.05,-.25))
    JM=dict(c=(14,82,-44),n=(.06,*up_[1:]));JE=dict(c=(-94,26,-20),n=(-.34,-.74,-.58));we=rigid((-80,50,16),['spine_03','clavicle'+sd(-1)],4);wj=rigid((20,80,10),CH,4)
    o+=mount((8,112,20),JM['c'],JM['n'],Q,68,42,wj,close,72)+jaws(JM['c'],JM['n'],Q,68,42,wj,close,3,-9.,(.46,.62,.42,1.0,.55,.50,.60,1.04,.44,.52),(.40,.78,.46,.55,.44,.52,.84,.42));o+=mount((-52,74,30),JE['c'],JE['n'],Q,33,23,we,close,73)+geye(JE['c'],JE['n'],Q,37,26,we,close,(.12,.12),21,16.)
    ww=rigid((0,196,20),['spine_01','spine_02'],4);o+=mount((0,216,26),(2,214,-14),(0,-.30,-1),(0,1,0),27,18,ww,close,74)+geye((2,214,-16),(0,-.30,-1),(0,1,0),29,19,ww,close,(0,.05),22,-14.)
    if close:o+=jaws((24,292,-14),(.22,-.10,-1),(-.4,1,0),30,19,rigid((20,290,20),['pelvis'],4),close,6,58.,(.5,.9,.55,.6,.9,.5),(.45,.7,.5,.7,.45),False)
    for s in(1,-1):
        B=['clavicle'+sd(s),'upperarm'+sd(s),'spine_03']
        # shoulders: three solid wings stacked front to back, each bigger than the last
        o+=wing([(s*16,48,2),(s*50,24,-6),(s*94,28,4),(s*140,68,20)],[(s*.55,1,-.05),(s*.50,1,-.12),(s*.85,1,-.05),(s*1.,.80,.05)],[50,84,118,98],n(7,5),B,(s*.15,-.25,-1),20+int(s),close=close,W0=9.,eyes=((.34,-13),(.70,8)) if close else ((.42,-19),),tone=PT(.16,.75))
        o+=wing([(s*10,40,14),(s*56,2,18),(s*112,4,30),(s*168,52,44)],[(s*.35,1,0),(s*.60,1,0),(s*.90,1,.02),(s*1.,.95,.05)],[96,140,180,146],n(8,6),B,(s*.15,-.25,-1),24+int(s),close=close,W0=9.5,eyes=((.47,9),(.72,-13)) if close else ((.70,-18),),tone=PT(-.06,.20))
        o+=wing([(s*6,48,72),(s*60,8,76),(s*124,14,74),(s*176,70,66)],[(s*.15,1,.10),(s*.42,1,.12),(s*.72,1,.10),(s*.85,1,.05)],[250,280,262,190],n(8,6),B,[(s*.10,-.1,1),(s*.45,-.1,1)],28+int(s),close=close,W0=8.,tone=-.28)
        o+=arc((s*62,84,-8),74,(s*.25,-.1,-1),(-150),70,near(CH,4),1.5,(0,-1,0),close);o+=arc((s*40,176,8),70,(s*.4,.2,-1),20 if s>0 else 60,190,near(['spine_02','spine_01'],4),1.4,(0,-1,0),close)
        # hips
        o+=wing([(s*10,262,2),(s*34,250,2),(s*56,276,22),(s*52,300,52)],[(s*.22,1,-.12),(s*.50,1,-.08),(s*.80,1,.05),(s*.6,1,.3)],[84,128,150,120],n(6,5),['pelvis','thigh'+sd(s)],[(s*.25,-.2,-1),(s*.6,-.2,-.8),(s*1,-.1,-.1)],34+int(s),close=close,W0=7.,eyes=((.45,8),) if close else (),tone=.12)
    o+=wing([(-58,40,84),(0,26,92),(58,40,84)],[(-.12,1,.10),(0,1,.12),(.12,1,.10)],[270,310,270],n(7,5),CH,(0,-.1,1),40,close=close,W0=7.,tone=-.05);return o
def arms(close):
    o=[];lo=(13,5) if close else (8,4);n=lambda a,b:a if close else b
    for s in(1,-1):
        ax=[S_(s)-[s*10,6,0],(S_(s)+E_(s))/2+[s*2,0,2],E_(s),(E_(s)+H_(s))/2+[s*2,0,2],H_(s)+[s*2,10,0]];fb=['lowerarm'+sd(s),'upperarm'+sd(s)]
        o+=lobed(ax,[27,24,19,18,12],[25,22,18,17,11],ARM(s),4,1.2,.19,n(900,330),seed=50+int(s),eyes=((.34,75,7),(.60,100,-9.5)) if close else ((.55,85,-11),),tone=PT(-.10,-.30),pw=5.)
        o+=wing([S_(s)+[s*20,20,14],E_(s)+[s*16,-4,14],(E_(s)+H_(s))/2+[s*14,0,14],H_(s)+[s*8,-8,12]],[(s*.60,1,.16),(s*.75,1,.18),(s*.70,1,.18),(s*.45,1,.12)],[112,138,124,80],n(7,5),fb,(s*.35,-.2,-1),56+int(s),close=close,W0=5.,tone=.05)
        o+=ribbon([E_(s)+[s*4,4,8],E_(s)+[s*26,-12,20],E_(s)+[s*42,-40,30]],[10,6.6,.2],[7,5,.2],fb,(s,0,0),seed=59+int(s),lo=(6,4),tone=.3)
        a=np.array([s*.34,1,-.10]);a/=np.linalg.norm(a);b=np.array([-s*.42,0,-1.]);b-=b@a*a;b/=np.linalg.norm(b);c=np.array([s,0,0.]);c-=c@a*a;c-=c@b*b;c/=np.linalg.norm(c);w=np.array([s*150.5,uy(672),44.]);pl_=lambda p:w+(p[0]*a+p[1]*b+p[2]*c)*1.14+np.array([s*1.,0,-8.])
        # a palm, then long thick fingers ending in hooked claws
        o+=lobed([H_(s)-a*8,H_(s)+a*18+c*s*1,H_(s)+a*46],[12,19,13],[11,13,8],['hand'+sd(s)],4,.25,.14,n(260,110),up=c*s,seed=66+int(s),nl=70,na=70)
        for i,(nm_,F_) in enumerate(list(zip(('index','middle','ring','pinky'),H2.FING))+[('thumb',None)]):
            ch=H2.chain(*F_[:5]) if F_ else [np.array(x,float) for x in((4,8.5,-2.6),(18.5,16.,-6.5),(31.,19.5,-8.6),(42.,20.5,-10.6))];p=np.array([pl_(x) for x in ch]);h=(p-w)@a;p=p+a*(np.clip(h-22,0,None)*.62)[:,None]+(b*(1.5-i)*.72 if F_ else b*.8)*np.clip(h-18,0,None)[:,None];fb=[f'{nm_}_0{k}{sd(s)}' for k in(1,2,3)]
            o+=ribbon([p[0]-a*10,p[0],p[1],p[2],p[3]],[7,8.,6.6,6.,4.6],[6.4,7.4,6.2,5.6,4.4],near(['hand'+sd(s)]+fb,6),c*s,seed=62+i+int(s)*7,lo=(9,5) if close else (6,4),flat=.95,tone=.2,hi=(80,26))
            d=nz(p[3]-p[2]);cl=[p[3]-d*4,p[3]+d*13+c*s*1.6,p[3]+d*36-c*s*6-b*4];v,f,(t,an),_,_=limb(cl,[5.2,3.9,.1],50,16,.9,c*s);lv,lf,_,_,_=limb(cl,[5.2,3.9,.1],4 if close else 3,4,.9,c*s);o.append(E('claw',v,f,normals(v,f),ramp(.6+1.2*np.sin(an)*.6+1.3*t+.3*np.sin(an*7)),0,(lv,lf),W=one(fb[2]),proj=False,rough=.45,soft=0.,scale=1.))
    return o
def legs_(close):
    o=[];lo=(13,5) if close else (8,4);n=lambda a,b:a if close else b
    for s in(1,-1):
        ax=[(s*18,276,34),T_(s)+[s*3,14,0],(T_(s)+K_(s))/2+[s*3,0,-3],K_(s),(K_(s)+A_(s))/2+[0,0,5],A_(s)+[0,0,-2],A_(s)+[0,24,-8]]
        o+=lobed(ax,[30,37,31,23,20,21,31],[29,34,29,22,20,21,30],LEG(s),4,1.5,.20,n(1500,560),seed=90+int(s),eyes=((.25,60,-13),(.47,120,7),(.70,85,10)) if close else ((.27,75,-17),),tone=PT(-.10,-.35),pw=5.)
        o+=wing([(T_(s)+K_(s))/2+[s*22,-26,10],K_(s)+[s*18,-14,14],(K_(s)+A_(s))/2+[s*14,0,16],A_(s)+[s*10,-26,14]],[(s*.62,1,.10),(s*.70,1,.15),(s*.62,1,.2),(s*.4,1,.2)],[146,166,126,56],n(7,5),['thigh'+sd(s),'calf'+sd(s)],(s*.35,-.2,-1),96+int(s),close=close,W0=5.,tone=.05)
        o+=wing([(T_(s)+K_(s))/2+[-s*10,10,34],K_(s)+[0,0,34],(K_(s)+A_(s))/2+[0,20,30]],[(-s*.1,1,.35),(0,1,.4),(0,1,.4)],[130,130,80],n(5,4),['thigh'+sd(s),'calf'+sd(s)],(0,-.2,1),99+int(s),close=close,W0=4.,rows=((1.6,.5),(1.,1.)))
        g=uy(1487);fb=['foot'+sd(s),'ball'+sd(s)]
        for i,(x,z,L) in enumerate(((-32,-34,1.),(-12,-58,1.15),(12,-62,1.15),(36,-42,1.),(44,2,.8),(-4,96,.8))):
            an=A_(s)+[s*x*.20,-22,(z-20)*.08];tip=np.array([A_(s)[0]+s*x*1.25,g-5.,z+2.]);kn=(an+tip)/2+np.array([0,-2.+8*(np.abs(z)<30),0]);m2=tip*.72+kn*.28+[0,-7.,0];o+=ribbon([an,an*.6+kn*.4+[0,6,0],kn+[0,6,0],m2,tip],[11,12.5,11,8.6,6.],[9,10,9.6,8.4,5.6],near(['calf'+sd(s)]+fb,4),(s*x*.02,-.5,-1 if z<20 else 1),seed=110+i+int(s)*9,lo=(9,5) if close else (6,4),flat=.9,tone=.2)
            d=nz(tip-m2);cl=[tip-d*3,tip+d*13+[0,-3,0],np.array([(tip+d*44*L)[0],g-.6,(tip+d*44*L)[2]])];v,f,(t,an_),_,_=limb(cl,[7.4,5.6,.1],50,16,.9,(0,-1,0));lv,lf,_,_,_=limb(cl,[7.4,5.6,.1],4 if close else 3,4,.9,(0,-1,0));o.append(E('claw',v,f,normals(v,f),ramp(.6+1.2*np.sin(an_)*.6+1.3*t+.3*np.sin(an_*7)),0,(lv,lf),W=one('ball'+sd(s) if z<20 else 'foot'+sd(s)),proj=False,rough=.45,soft=0.,scale=1.))
    return o
def build(job):
    c=job!='play';L=dict(head=head(c),rest=torso(c)+arms(c)+legs_(c));return L
if __name__=='__main__':
    job=sys.argv[1];L=build(job);A=L['head']+L['rest']
    if job=='play':bake('demon_play',A,1024)
    elif job=='head':bake('demon_head',L['head'],2048,A,2,2048)
    elif job=='count':print({k:sum(len(e['lo'][1]) if e['lo'] is not None else e['n'] for e in v) for k,v in L.items()},len(A));P=build('play');print('play',sum(len(e['lo'][1]) if e['lo'] is not None else e['n'] for e in P['head']+P['rest']))
    else:bake('demon',L['rest'],2048,A,2,2048)

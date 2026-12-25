"""Cain, Transition: horns, bared teeth, glowing cracks, sleeves shoved up, long hands. python3 transition.py close|play"""
from kit import *
YS,W0=12.8,8.4
def grin(v):
    x,y,z=v.T;fr=np.clip((30-z)/14,0,1);ax=np.abs(x);sg=np.sign(x);g=np.exp(-((ax-8.4)/5.5)**2-((y-YS)/6.5)**2)*fr;s=np.sqrt(np.clip(1-(x/W0)**2,0,1));o=v.copy()
    up=(y<=YS);o[:,0]+=sg*3.8*g;o[:,1]-=2.9*g;o[:,2]+=2.2*g
    o[:,1]-=up*(3.1*s+.6*np.clip(1-ax/20,0,1))*np.exp(-((YS-y)/6.)**2)*fr;o[:,2]+=up*.7*s*np.exp(-((YS-y)/3.5)**2)*fr
    j=np.clip((y-YS)/5,0,1)*fr;o[:,1]+=(~up)*(3.9*s*np.exp(-((y-YS)/8.)**2)*fr+2.6*j)
    # cheeks bunch and brows come down
    b=np.exp(-((ax-13)/5)**2-((y-2)/5)**2)*fr;o[:,2]-=1.3*b;o[:,1]-=.9*b
    w=np.exp(-((ax-6)/6)**2-((y+16)/4)**2)*fr;o[:,1]+=1.9*w;o[:,2]-=.9*w
    return o
def glow(base,d,w,q,seed,amt=1.):
    """cracks: white-hot thread, orange halo, scorched edge"""
    n=fbm(q,14,seed);w=w*(1+.22*n);on=np.clip((n+1.05)*2.2,0,1)*amt;core=np.clip(1.5-d/w.clip(.06),0,1)*on;halo=np.exp(-(d/(w*3.).clip(.2))**1.3)*on*.8;burn=np.exp(-(d/(w*7).clip(.4))**2)*on
    c=base*(1-.45*burn[:,None]);c=c*(1-.8*halo[:,None])+np.array([.80,.42,.22])*.8*halo[:,None];k=core[:,None];return c*(1-k)+np.array([1.,.70,.40])*k
def skin_tint(seed,s,sq,w,mask=None,k=.86):
    def T(q,nn,cc):
        cc=(cc*.80+cc.mean(1,keepdims=True)*.20)*np.array([k*.99,k*.96,k*.97]);d,_,_=cells(q+fbm(q,16,seed)[:,None]*1.2,s,seed,sq);m=1. if mask is None else mask(q);return glow(cc,d,w,q,seed,m)
    return T
def face_mask(q):
    x,y,z=q.T;ax=np.abs(x);side=np.clip((ax-7)/7,0,1);m=side*np.clip((y+16)/10,0,1)+np.clip((y-17)/6,0,1)+np.clip((-22-y)/5,0,1)*.9;eye=np.exp(-((ax-10.5)/7.5)**2-((y+9)/4.5)**2)*(z<16);mouth=np.exp(-(x/15)**2-((y-13)/6)**2)*(z<8);return np.clip(m,0,1)*(1-eye)*(1-mouth)
def amber(q,cc):
    fc=face_ctrl()
    for r in EYE:
        e=fc[r];ce=e.mean(0);dx=q[:,0]-ce[0];dy=q[:,1]-ce[1];d=np.hypot(dx,dy);ew=np.ptp(e[:,0])/2;eh=np.ptp(e[:,1])/2;ins=(np.hypot(dx/ew,dy/eh)<1.)&(q[:,2]<20);R=2.15
        i=ins&(d<R);t=(d[i]/R)[:,None];c=np.array([.92,.62,.26])*(1-t)+np.array([.72,.32,.10])*t;c=np.where(t<.34,np.array([.05,.02,.02]),c);c=np.where(t>.86,np.array([.25,.08,.03]),c);cc[i]=c;w_=ins&~(d<R);cc[w_]=cc[w_]*np.array([.92,.74,.62])
        so=np.exp(-((dx/ew/1.35)**2+((dy)/eh/2.1)**2)**1.5)*(q[:,2]<20)*(~ins);cc*=(1-.55*so)[:,None]
    return cc
E1=lambda s:np.array([s*109.,uy(504),57.]);W1=lambda s:np.array([s*150.,uy(664),42.])
QS=.40
def shove(v,inv=False):
    """sleeve pushed up the forearm"""
    o=v.copy()
    for s in(-1,1):
        a,b=E1(s),W1(s);d=b-a;L=np.linalg.norm(d);d/=L;p=o-a;q=(p@d)/L;r=p-(q*L)[:,None]*d;R=np.linalg.norm(r,axis=1);m=(o[:,0]*s>80)&(R<34)&(q>0)
        if inv:q2=np.where(q<QS*1.02,q/QS,q);k=1/(1+.16*np.clip(q/QS,0,1))
        else:q2=q*QS;k=1+.16*np.clip(q,0,1)
        o[m]=(a+(q2*L)[:,None]*d+r*k[:,None])[m]
    return o
def forearm(s,close):
    a,b=E1(s),W1(s)+np.array([s*.6,2,-3.]);m=(a+b)/2+np.array([s*3.,0,3.]);n=(200,48) if close else (90,30);path=[a-(b-a)*.02,a+(m-a)*.6,m+(b-m)*.25,b-(b-m)*.25,b+(b-a)*.05];rad=[17.6,18.4,15.9,12.3,7.6]
    v,f,(t,an),c,r=limb(path,rad,*n,.94,(s*.2,0,-1));N=normals(v,f);v=v+N*(1.1*np.sin(an*4+t*3)*np.clip(t*2,0,1)*.7+.9*fbm(v,14,int(s)+4))[:,None];N=normals(v,f);l=np.clip(.5+.30*fbm(v*np.array([1,.35,1]),7,3)+.25*np.sin(an*4+t*3),0,1)[:,None];col=np.array([.44,.315,.27])*(1-l)+np.array([.70,.53,.455])*l
    lv,lf,_,_,_=limb(path,rad,8 if close else 5,8 if close else 6,.94,(s*.2,0,-1));return E('hand',v,f,N,col,0,(lv,lf),proj=False,keep=True,body=False,tint=skin_tint(11+s,13.,(1,.5,1),.27),aomin=.45)
def hand_long(v,s):
    """fingers a fifth longer, from the knuckles on"""
    a=np.array([s*.34,1,-.10]);a/=np.linalg.norm(a);w=np.array([s*150.5,uy(672),44.]);h=(v-w)@a;k=np.clip((h-26)/10,0,1);return v+a*(k*(h-26)*.24)[:,None]
def claws(s,close=1):
    a=np.array([s*.34,1,-.10]);a/=np.linalg.norm(a);b=np.array([-s*.42,0,-1.]);b-=b@a*a;b/=np.linalg.norm(b);c=np.array([s,0,0.]);c-=c@a*a;c-=c@b*b;c/=np.linalg.norm(c);w=np.array([s*150.5,uy(672),44.]);pl_=lambda p:w+(p[0]*a+p[1]*b+p[2]*c)*1.14+np.array([s*1.,0,-8.]);o=[]
    for nm_,F_ in list(zip(('index','middle','ring','pinky'),H2.FING))+[('thumb',None)]:
        ch=H2.chain(*F_[:5]) if F_ else [np.array(x,float) for x in((4,8.5,-2.6),(18.5,16.,-6.5),(31.,19.5,-8.6),(42.,20.5,-10.6))]
        p=np.array([pl_(x) for x in ch]);p=hand_long(p,s);d=nz(p[3]-p[2]);up=c*s;r=2.9 if F_ else 3.1;path=[p[3]-d*4.5+up*.9,p[3]+d*2.+up*.8,p[3]+d*8.5-up*1.6]
        v,f,(t,an),_,_=limb(path,[r,r*.72,.1],40,16,.9,up);lv,lf,_,_,_=limb(path,[r,r*.72,.1],4 if close else 3,5 if close else 3,.9,up);l=np.clip(.35+.4*np.sin(an)+.3*t,0,1)[:,None];o.append(E('claw',v,f,normals(v,f),np.array([.09,.055,.05])*(1-l)+np.array([.42,.29,.24])*l,0,(lv,lf),W=one(f"{nm_}_03_{'l' if s>0 else 'r'}"),proj=False,rough=.55,soft=0.,scale=1.3))
    return o
def teeth(close=1):
    o=[];lipz=lambda x:np.interp(np.abs(x),[0,2,4,6,7.4,9],[-4.,-3.6,-3.,-1.,.6,3.]);rg=np.random.default_rng(4);V=[];LV=[]
    for up in(1,0):
        for i,x in enumerate(np.linspace(-7.9,7.9,13 if up else 12)):
            e=.02;a=grin(np.array([[x,YS-e if up else YS+.02,lipz(x)]]))[0];b=grin(np.array([[x,YS+.02 if up else YS-e,lipz(x)]]))[0];z=a[2]+1.5;gap=b[1]-a[1];sg=1;y0=a[1]-np.sign(gap)*1.6;ln=(abs(gap)*(.60 if up else .54)+1.6)*rg.uniform(.9,1.12)*(1.2 if (up and i in(3,9)) else 1.);tp=np.array([a[0]*.985,y0+np.sign(gap)*ln,z+.5]);bs=np.array([a[0],y0,z]);r=1.12*np.interp(abs(x),[0,8],[1,.78])*(1 if up else .92)
            for n,L in(((26,14),V),((3,4) if close else (2,3),LV)):v,f,(t,an),_,_=limb([bs,(bs+tp)/2+[0,0,-.35],tp],[r,r*1.02,.42],*n,1.,(0,0,-1),.75);l=np.clip(1-.85*np.exp(-(t/.30)**2)+.12*np.sin(an),0,1)[:,None];L.append((v,f,np.array([.26,.13,.09])*(1-l)+np.array([.72,.615,.455])*l*(1-.10*np.sin(an*3))[:,None]))
    v,f,c=join(V);lv,lf,_=join(LV);o.append(E('tooth',v,f,normals(v,f),c,0,(lv,lf),W=one('Head'),proj=False,keep=True,rough=.5,soft=0.,aomin=.62,scale=2.2))
    # dark behind the teeth
    g=np.array([(x,y) for y in np.linspace(0,1,9) for x in np.linspace(-1,1,13)]);xs=g[:,0]*12.;zz=lipz(xs)+4.2;P=np.c_[xs,2.+g[:,1]*21.,zz+2.*(np.abs(g[:,1]-.5)*2)**2*0];i=np.arange(8)[:,None]*13+np.arange(12)[None];f=np.concatenate([np.stack([i,i+1,i+13],-1).reshape(-1,3),np.stack([i+1,i+14,i+13],-1).reshape(-1,3)]);n=normals(P,f)
    if n[:,2].mean()>0:f=f[:,::-1];n=-n
    o.append(E('gum',P,f,n,np.tile([.10,.035,.035],(len(P),1)),0,(P,f),W=one('Head'),proj=False,keep=True,rough=.8,soft=0.,aomin=1.,scale=.5));return o
HP=[(17,-37,31),(28,-37,32),(41,-34,36),(52,-39,38),(57.5,-53,35),(53,-68,29),(46,-79,23),(47,-91,17)]
def horns(close,sc=1.):
    o=[]
    for s in(1,-1):
        v,f,N,c,lo=horn([(x*s,y,z) for x,y,z in HP],[9.4,9.2,8.6,7.4,5.8,4.,2.1,.15],13.,(300,20 if close else 11),(40,9 if close else 6),seed=2+s);d,_,_=cells(v,9.,5+s,(1,1,1));m=np.clip((-v[:,1]-36)/8,0,1);c=glow(c,d,.2,v,8+s,.45*np.clip((95+v[:,1])/45,0,1)*np.clip((v[:,0]*s-26)/8,0,1));o.append(E('horn',v,f,N,c,0,lo,W=one('Head'),proj=False,rough=.6,soft=0.,scale=1.15))
    return o
def build(job):
    close=job!='play';L=[]
    for e in human(job):
        k=e['k']
        if not close and k in('coat','jean','hand','hair') and e['n']:e['n']=int(e['n']*.8)
        if k=='skin':
            v0=e['v'];s0=v0[:,1]<=YS;f=e['f'];x=np.abs(v0[f][:,:,0]).max(1);cr=(s0[f].any(1)&~s0[f].all(1)&(x<W0-.25)&(v0[f][:,:,2].max(1)<6));f=f[~cr];v=grin(v0);e.update(v=v,f=f,N=normals(v,f),n=int(e['n']*1.12));ms=skin_tint(3,10.,(1,.8,1),.20,face_mask);base=e['c'];kd=cKDTree(v)
            e['tint']=lambda q,nn,cc:amber_(q,ms(q,nn,cc))
        elif k in('neck','ear'):e['tint']=skin_tint(6,12.,(1,.55,1),.27,(lambda q:np.clip((q[:,1]-8)/8,0,1)) if k=='neck' else (lambda q:np.zeros(len(q))))
        elif k=='hand':
            s=np.sign(e['v'][:,0].mean());v=hand_long(e['v'],s);e.update(v0=e['v'],v=v,N=normals(v,e['f']),unpaint=(lambda s:lambda X:X)(s),tint=skin_tint(11+s,11.,(1,.62,1),.25,lambda q:np.clip((uy(760)-q[:,1])/40,0.15,1)))
        elif k=='coat':v=shove(e['v']);e.update(v0=e['v'],v=v,N=normals(v,e['f']),unpaint=lambda X:shove(X,True))
        L.append(e)
    for s in(-1,1):L.append(forearm(s,close));L+=claws(s,close)
    return L+horns(close)+teeth(close)
def amber_(q,cc):return amber(q,cc)
HEADT=HEADK+('horn','tooth','gum')
if __name__=='__main__':
    job=sys.argv[1]
    if job=='play':bake('trans_play',build('play'),1024)
    else:
        L=build('close');H=job=='head';bake('trans_head' if H else 'trans',[e for e in L if (e['k'] in HEADT)==H],2048,L,3,2048 if H else 1024)

"""Vesper's clothes: a bone white robe with bell sleeves, black cassock under it, red cowl and stole, and a ring of real candles for when the fight turns"""
from pricebody import *
from vesperhead import vhead,WAX
from hand2 import ell
YR=np.array([44,58,75,100,135,175,215,260,330,420,520,600,646.])
RW,RF,RB=PI(YR,[53,63,70,72.5,70,64.5,62,65,71,79,88,95,99]),PI(YR,[16,7,0,-7,-10,-9.5,-9,-10,-13,-18,-24,-29,-32]),PI(YR,[64,72,79,83,80,74,70,73,79,87,96,103,107])
ROB,RED,BLK,GLD=map(np.array,([.700,.672,.605],[.335,.038,.045],[.075,.070,.075],[.70,.50,.20]))
def rad_(X,Y,Z,e=2.2):
    y=np.clip(Y[0,:,0],YR[0],YR[-1]);h=RW(y)[None,:,None];a=RF(y);b=RB(y);cz=((a+b)/2)[None,:,None];r=((b-a)/2)[None,:,None];D=((np.abs(X)/h)**e+(np.abs(Z-cz)/r)**e)**(1/e)-1;return D*np.minimum(h,r),np.arctan2(X/h,-(Z-cz)/r)
def pleat(th,Y):
    k=np.clip((Y-196)/330,0,1)**.8;w=.62*np.sin(9*th+.9*np.sin(Y*.011)+.6)+.38*np.sin(17*th+1.7+.7*np.sin(Y*.017));return k*(5.4*(1-.88*np.exp(-(np.abs(th)/.42)**2)))*w
SM=np.array([W1_[0]+3.,W1_[1]+7,W1_[2]+4.])
def sleeves(PP):
    d=nz(np.array(W1_)-np.array(E1_));dr=np.array([-d[1],d[0],0.])*np.array([1,1,1]);dr=dr if dr[1]>0 else -dr
    a=seg3(PP,S1,E1_,25.5,25,26.5,27);b=seg3(PP,E1_,SM+dr*5,25,33,27,38);return smin(a,b,7.),d,dr
def robe(h=1.35):
    ax,(X,Y,Z)=grid((-196,26,-48),(196,650,122),h);D,th=rad_(X,Y,Z);D=D-pleat(th,Y);AX=np.abs(X);PP=np.stack([AX,Y,Z],-1);sl,d,dr=sleeves(PP);D=smin(D,sl,8.);D=-smin(-D,-(top(X,Z,.36)-Y)*.9,5.)
    shell=np.maximum(D,-(D+3.4));shell=np.where((AX>80)&(Y<175),D,shell);e=SM+dr*5;o=(PP-e)@d;q=PP-e-o[...,None]*d;ri=np.linalg.norm(q,axis=-1);m=(AX>104)&(Y>170)&(Y<340);shell=np.where(m,np.maximum(np.maximum(sl,o+1.0-.10*(q@dr)),-np.maximum(np.maximum(sl+4.4,-(o+40)),0*o-9)),shell)
    shell=np.maximum(shell,Y-(641+2.2*np.sin(th*7)));shell=np.maximum(shell,-np.maximum(np.hypot(X/26,(Z-42)/27)*26-26,Y-80));return fin(shell,ax,h,7)
def under():
    """tight black sleeves inside the wide ones"""
    o=[]
    for s in(1,-1):
        m=np.array([s,1,1.]);a,b=np.array(E1_)*m,np.array(W1_)*m;u=nz(b-a);a=a+(b-a)*.80;v,f,(t,an),_,_=limb([a,(a+b)/2,b+u*2.],[10.5,11.6,12.0],70,40,1.,(0,0,-1.));N=normals(v,f);v=v+N*(.7*np.sin(t*40+an+2*fbm(v,14,7)))[:,None];N=normals(v,f);lv,lf,_,_,_=limb([a,(a+b)/2,b+u*2.],[10.5,11.6,12.2],4,8,1.,(0,0,-1.));c=BLK*(1+1.1*np.clip(np.sin(t*40+an+2*fbm(v,14,7)),0,1)+.4*fbm(v,6,8))[:,None];o.append(E('cuff',v,f,N,np.clip(c,0,.9),0,(lv,lf),W=robeW,proj=False,keep=True,rough=.8,soft=0.))
    return o
def cowl(h=1.0):
    """hood let down: a red capelet, two soft rolls round the neck, a sack of cloth behind"""
    ax,(X,Y,Z)=grid((-124,8,-34),(124,166,122),h);D,th=rad_(X,Y,Z);AX=np.abs(X);PP=np.stack([AX,Y,Z],-1);sl,_,_=sleeves(PP);D=smin(D,sl,8.);D=-smin(-D,-(top(X,Z,.36)-Y)*.9,5.);D=D-3.6-1.2*np.sin(th*11+.05*Y)*np.clip((Y-70)/40,0,1);ed=103+15*np.cos(th)**2*(np.cos(th)>0)+20*np.clip(-np.cos(th),0,1)-.16*AX
    cp=np.maximum(np.maximum(D,-(D+3.2)),Y-ed);cp=np.maximum(cp,-np.maximum(np.hypot(X/27,(Z-42)/28)*27-27,Y-90));ph=np.arctan2(X,-(Z-42));rh=np.hypot(X,(Z-42)*.98)
    def roll(R,y0,r,dip,sq,sd):yc=y0+dip*np.cos(ph)*(np.cos(ph)>0)-3*np.clip(-np.cos(ph),0,1);w=1.1*np.sin(ph*2+sd+Y*.16)+.8*np.sin(ph*3+sd*2+rh*.22);return np.hypot((rh-R),(Y-yc)*sq)-r-w
    cp=smin(cp,roll(30.5,41,7.4,13,.78,.5),3.);cp=smin(cp,roll(39,54,8.6,17,.85,2.),3.)
    bag=ell(PP-np.array([0,72,86.]),np.zeros(3),(34,40,14))+1.3*np.sin((Y-.020*AX*AX)*.19);cp=smin(cp,bag,7.);return fin(cp,ax,h,6)
def stole(h=1.0):
    ax,(X,Y,Z)=grid((-42,48,-52),(42,566,34),h);D,th=rad_(X,Y,Z);AX=np.abs(X);D=D-pleat(th,Y);xc=np.interp(Y[0,:,0],[48,74,110,215,566],[27,22,16.5,13.5,17])[None,:,None];wv=.9*np.sin(Y*.05+np.sign(X)*.8);b=np.abs(AX-xc-wv)-np.interp(Y[0,:,0],[74,215,566],[9.5,9.,12.])[None,:,None];d=np.maximum(np.maximum(D-5.6,-(D-1.4)),b);d=np.maximum(d,Y-(548+4*np.sign(X)));d=np.maximum(d,Z-32);return fin(d,ax,h,5)
def robeW(X,J):return X
def paint_robe(q,g,N,c):
    y=q[:,1];n=fbm(q*[1,.35,1],24,101);k=np.clip((y-560)/85+.35*n,0,1)[:,None]*.62;c=c*(1-k)+np.array([.235,.195,.155])*k;D,_=rad_(q[:,0].reshape(-1,1,1)*0+0,np.array([[[50.]]]),q[:,2].reshape(-1,1,1)*0)if False else(None,None);return c
def vsuit(close=True):
    n=lambda a,b:a if close else b;L=[];P,C,S,Cs=pickle.load(open('full.pkl','rb'))
    v,f=robe();q,g,N,c=cloth(v,f,'x',ROB,seed=11,hi=.30);c=paint_robe(q,g,N,c);ax=np.abs(q[:,0])
    yy=np.clip(q[:,1],YR[0],YR[-1]);cz=(RF(yy)+RB(yy))/2;inn=((N*np.c_[q[:,0],0*yy,q[:,2]-cz]).sum(1)<-6.)&(ax<RW(yy)+2)&(q[:,1]>210);c[inn]=c[inn]*.30
    d=nz(np.array(W1_)-np.array(E1_));a=np.array(E1_);t=(np.c_[ax,q[:,1:]]-a)@d;r=np.linalg.norm(np.c_[ax,q[:,1:]]-a-t[:,None]*d,axis=1);L_=np.linalg.norm(np.array(W1_)-a);band=(ax>100)&(t>L_-9)&(q[:,1]<340)
    ra=np.c_[ax,q[:,1:]]-a-t[:,None]*d;Nm=N*np.c_[np.sign(q[:,0]),np.ones(len(q)),np.ones(len(q))];ins=(ax>100)&(q[:,1]<340)&((ra*Nm).sum(1)<0)|((ax>100)&(q[:,1]<340)&(t<L_-14)&(t>L_-60)&(r<26)&((ra*Nm).sum(1)<.45*r));dp=np.clip((L_+2-t)/26,0,1);c=c*(1-(ins*(.35+.6*dp))[:,None])
    gd=np.clip(1-np.abs(t-(L_-1))/3.2,0,1)*band*np.clip((r-16)/4,0,1);gd=gd*0;c=c*(1-gd[:,None]*.9*(~ins)[:,None])+GLD*(.8+.3*np.sin(t*4+q[:,2]*1.2))[:,None]*gd[:,None]*.9*(~ins)[:,None]
    L.append(E('robe',q,g,N,np.clip(c,0,.96),n(9800,4900),keep=True,proj=False,W=robeW,rough=.92,scale=1.))
    v,f=cowl();q,g,N,c=cloth(v,f,'x',RED,seed=12,hi=.42);L.append(E('robe',q,g,N,c,n(3300,1300),proj=False,W=robeW,rough=.88))
    v,f=stole();q,g,N,c=cloth(v,f,'x',RED*1.05,seed=13,hi=.42);y=q[:,1];sg=np.sign(q[:,0]);xc=np.interp(y,[48,74,110,215,566],[27,22,16.5,13.5,17])+.9*np.sin(y*.05+sg*.8);u=np.abs(q[:,0])-xc;w=np.interp(y,[74,215,566],[9.5,9.,12.]);e=np.clip(1-np.abs(np.abs(u)-w+1.6)/.7,0,1)
    fl=np.maximum(np.clip(1-np.abs(np.hypot(u,(y-470)*.62)-5.2)/.8,0,1)*(np.abs(y-470)<12),np.clip(1-np.abs(u)/.95,0,1)*(np.abs(y-486)<15));bar=np.clip(1-np.abs(y-520)/1.6,0,1);gk=np.clip(e+fl+bar,0,1)*(y<521);c=c*(1-gk[:,None])+GLD*(.95+.2*fbm(q,4,14))[:,None]*gk[:,None];fr=np.clip((y-521)/2,0,1);s_n=.5+.5*np.sin(u*4.2);c=c*(1-fr[:,None])+(GLD*(.30+.85*s_n)[:,None])*fr[:,None];L.append(E('robe',q,g,N,np.clip(c,0,.95),n(1500,520),proj=False,W=robeW,rough=.8,keep=True,scale=1.3))
    L+=under()
    for s in(1,-1):                       # a gold-stitched hem that closes each sleeve
        d_=nz(np.array(W1_)-np.array(E1_));n1=np.array([d_[1],-d_[0],0]);n1/=np.linalg.norm(n1);n2=np.cross(d_,n1);dr=-n1 if n1[1]<0 else n1;e0=SM+dr*5;th=np.linspace(0,2*np.pi,65);R_=lambda k:np.stack([(e0+n1*32.3*np.cos(a)+n2*37.3*np.sin(a)+d_*(.0+.10*(n1*32.3*np.cos(a))@dr))*[s,1,1] for a in np.linspace(0,2*np.pi,k)]);v,f,(t,an),_,_=limb(R_(65),[3.5]*5,200,16,1.,d_*[s,1,1]);lv,lf,_,_,_=limb(R_(65),[3.7]*5,29 if close else 17,5 if close else 4,1.,d_*[s,1,1]);c=GLD*(.72+.30*np.sin(t*260)+.30*np.sin(an))[:,None];L.append(E('cuff',v,f,normals(v,f),np.clip(c,0,.9),0,(lv,lf),W=robeW,proj=False,keep=True,rough=.55,soft=0.))
    for (k,x),c0 in zip(S,Cs):
        if k=='shoe':
            v,f,N=x[:3];kp=v[:,1]>uy(1420);f=f[kp[f].all(1)];u_,i_=np.unique(f,return_inverse=True);v,N,f=v[u_],N[u_],i_.reshape(-1,3);l=np.clip(.4+.5*np.clip(-N[:,1],0,1)+.2*fbm(v,9,80),0,1)[:,None];L.append(E('shoe',v,f,N,np.array([.035,.03,.03])*(1-l)+np.array([.17,.145,.135])*l,n(600,220),proj=False,rough=.5))
        if k=='hand':v,f,N=x[:3];c=np.clip(c0*np.array([.96,.95,.97]),0,1);c=c*.76+c.mean(1,keepdims=True)*.24;L.append(E('hand',v,f,N,c,n(1450,620),proj=False))
    return L
def halo(close=True):
    """eleven church candles on an iron ring, tipped back so it reads from above. flames glow by themselves"""
    L=[];rg=np.random.default_rng(9);c0=np.array([0,-54,66.]);R=66.;ti=np.radians(38);u=np.array([1.,0,0]);w=np.array([0,-np.cos(ti),np.sin(ti)])
    th=np.linspace(0,2*np.pi,97);path=c0+R*(np.cos(th)[:,None]*u+np.sin(th)[:,None]*w)
    def tube_(path,r,na,ln,la,col,**o):
        v,f,(t,an),_,_=limb(path,r,len(path)*2,na,1.,nz(np.cross(u,w)));lv,lf,_,_,_=limb(path[::max(1,len(path)//ln)] if len(path)>12 else path,[1.0*x for x in r],ln,la,1.,nz(np.cross(u,w)));L.append(E('halo',v,f,normals(v,f),np.clip(col(v,t,an),0,.96),0,(lv,lf),W=one('Head'),proj=False,keep=True,soft=0.,**o))
    iron=lambda v,t,an:np.array([.30,.215,.10])*(.8+.55*np.sin(an)+.25*fbm(v,5,3))[:,None]
    tube_(path,[1.5]*5,12,36,4,iron,rough=.4);tube_(c0+(path-c0)*.80,[.8]*5,8,24,3,iron,rough=.4)
    for i in range(11):
        a=np.pi/2+2*np.pi*i/11;p=c0+R*(np.cos(a)*u+np.sin(a)*w);hh=rg.uniform(17,30)*(1.15 if i==0 else 1);r=rg.uniform(4.2,5.3);up=np.array([0,-1.,0])
        v,f,(t,an),_,_=limb([p-up*1.5,p+up*.5,p+up*hh*.5,p+up*hh],[r*1.5,r*1.18,r,r*.96],60,26,1.,(0,0,-1.));N=normals(v,f);dr=np.clip(.5+.5*np.sin(an*3+rg.uniform(0,6))+.5*np.sin(an*5+rg.uniform(0,6)),0,1);on=np.clip((dr-.45)*3,0,1)*np.clip((t-(.15+.7*(1-dr)))*8,0,1);v=v+N*(on*.75)[:,None];cc=WAX*(.60+.32*t+.14*on)[:,None];cc=cc*(1-.0*t[:,None])+np.array([.30,.10,.0])*np.clip((t-.62)/.38,0,1)[:,None]*.25
        lv,lf,_,_,_=limb([p-up*1.5,p+up*hh*.5,p+up*hh],[r*1.5,r*1.03,r],3,6,1.,(0,0,-1.));tp=p+up*(hh-.4);lv=np.vstack([lv,[tp]]);k=len(lv)-7;lf=np.vstack([lf,[(k+j,k+(j+1)%6,len(lv)-1) for j in range(6)]]);v=np.vstack([v,[tp]]);m=len(v)-27;f=np.vstack([f,[(m+j,m+(j+1)%26,len(v)-1) for j in range(26)]]);cc=np.vstack([cc,[[.98,.80,.50]]]);L.append(E('halo',v,f,normals(v,f),np.clip(cc,0,.96),0,(lv,lf),W=one('Head'),proj=False,keep=True,rough=.6,soft=.8))
        q=p+up*(hh+1.);fl=[q,q+up*4.4,q+up*10.+np.array([.6,0,.4]),q+up*19.+np.array([rg.uniform(-1,1),0,.6])];v,f,(t,an),_,_=limb(fl,[1.,3.6,2.6,.05],30,14,1.,(0,0,-1.));lv,lf,_,_,_=limb(fl,[1.,3.9,2.8,.05],5,5,1.,(0,0,-1.));cc=np.array([1.,.70,.30])*(1-t[:,None])+np.array([.98,.40,.08])*t[:,None];L.append(E('halo',v,f,normals(v,f),cc,0,(lv,lf),W=one('Head'),proj=False,keep=True,soft=0.,scale=1.4))
    return L
if __name__=='__main__':
    from pricehead import look
    t0=time.time();L=vsuit();print([(e['k'],len(e['f'])) for e in L][:5],round(time.time()-t0));H=[e for e in vhead() if e['k']!='hair'];A=halo();look(L+H,(0,-40,-90,180),(860,480),1.18,80,.42);print(round(time.time()-t0));look(L[1:3]+H+A,(0,-50),(760,760),4.4,340,.42,out='../out/nk.png')

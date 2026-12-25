"""Everyone else in The Devil You Owe, on the game's 65 bones and Cain's bone lengths. python3 cast.py <who>|look <who>...  -> ../drop/out/cast_<who>.glb
Same method as Price and Vesper: Cain's own painted face moved into other people (heads.py), clothes modelled as solids. No horns on anyone (Duff, Dec 21)."""
from vesperbody import *
import vesperbody as VB,pricebody as PB,pricehead as PH,heads
from heads import cain,warp,lines,brow,out
from pricehead import ear_,hair_
C_=lambda s:np.array([int(s[i:i+2],16)/255 for i in(0,2,4)])**1.0
X0=lambda lo,hi,h:grid(lo,hi,h)
def gear(D,ax,h,col,n,W=one('Head'),rough=.8,hi=.4,seed=21,it=6,kind='x',keep=True,scale=1.4,line=None):
    v,f=fin(D.astype('f4'),ax,h,it);q,g,N,c=cloth(v,f,kind,np.array(col,float),seed=seed,hi=hi,line=line);return E('robe',q,g,N,c,n,proj=False,W=W,rough=rough,keep=keep,scale=scale)
sbox=lambda P,c,b,r=1.:(lambda q:np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(q.max(-1),0)-r)(np.abs(P-np.array(c,float))-np.array(b,float)+r)
# ---------------------------------------------------------------- heads
def headof(T={},K={},iris=(.4,.3,.2),tone=(1,1,1),grey=0.,br=((.2,.17,.15),(.42,.36,.3)),bw=1.5,LN=(),hair=None,ear=((1.05,1.06,1.1),.9,.8),blush=.12,shade=None,neck=1.,part=9.5,bald=False,n=1900):
    q,g,A,N,c,eye=cain(list(iris));ax=np.abs(q[:,0]);x,y,z=q.T;tone=np.array(tone);dg=lambda a:(a*(1-grey)+a.mean(1,keepdims=True)*grey)*tone
    c=dg(c);red=blush*g2(ax-14.5,5)*g2(y-2.,5)*(z<20)+.8*blush*g2(x,4.5)*g2(y-3.2,3.6)*(z<6);c=c*(1-red[:,None]*np.array([.02,.24,.26]));c*=(1+.03*fbm(q,7,33))[:,None];ds,c=lines(q,c,list(LN))
    if br:h,c=brow(q,c,[(4.6,-15.4),(9,-16.8),(13.6,-16.9),(17.8,-15.),(20,-13.)],list(br[0]),list(br[1]),bw,.92,3,.14);ds+=h
    if shade:c=shade(q,c,ax,eye)
    W=warp(T,K);v=W(q);v=v+out(v,normals(v,g))*ds[:,None];P,C,S,Cs=pickle.load(open('full.pkl','rb'));L=[E('skin',v,g,normals(v,g),np.clip(c,0,.97),n,rough=.66)]
    nv,nf,nN=P[1][:3];n0=nv.copy();nv=nv.copy();nv[:,0]*=neck;nv=W(nv);nc=np.clip(dg(C[1]),.42*np.array([1,.78,.66])*tone,1);t=np.clip((n0[:,2]-34)/6,0,1)[:,None]*np.clip((40-n0[:,1])/6,0,1)[:,None];nc=nc*(1-t)+dg(np.array([[.70,.52,.42]]))*t;L.append(E('neck',nv,nf,normals(nv,nf),nc,130))
    for i in(2,3):ev,ef,eN=ear_(P,i,list(ear[0]),ear[1],ear[2],W);L.append(E('ear',ev,ef,eN,dg(C[i]),110))
    if hair is not None:
        o1,o2,o3=PH.bones,PH.HP_,PH.PART;PH.bones=lambda:W;PH.HP_=np.array(hair,float);PH.PART=part;L+=hair_((q,g,normals(q,g),c,A),False);PH.bones,PH.HP_,PH.PART=o1,o2,o3
    return L,W
HR=dict(black=[[.045,.04,.045],[.10,.09,.095],[.20,.18,.18],[.40,.37,.36]],brown=[[.09,.06,.045],[.20,.135,.095],[.34,.235,.16],[.55,.41,.29]],grey=[[.17,.165,.16],[.34,.33,.32],[.55,.54,.52],[.80,.79,.76]],rust=[[.20,.07,.03],[.42,.16,.06],[.68,.30,.11],[.92,.55,.24]],sand=[[.20,.15,.10],[.40,.30,.19],[.62,.49,.32],[.82,.70,.50]])
BROAD=dict(T={234:(4.4,0,0),132:(7.4,1.,-1),58:(8.4,1.8,-2.),172:(8.0,2.,-1.6),136:(7.,2.2,-1.4),150:(5.4,2.,-1.8),152:(0,2.,-2.4),199:(0,1.6,-2.6),175:(0,2.,-2.8),127:(3.2,0,0),1:(0,-.4,3.4),4:(0,-.4,3.2),5:(0,-.2,2.6),129:(2.8,-.2,-.6),64:(3.,-.2,-.6),48:(2.8,-.2,0),61:(2.6,-.6,.4),50:(3.,.6,-2.),205:(4.2,1.2,-3.6),187:(6.6,1.6,-2.8),116:(3.2,.4,-1.)},K={'sideL':(3.,0,0),'side2L':(3.4,0,0),'back':(0,0,-3.),'neckL':(6.,0,0),'under':(0,1.6,-2)})
LONG=dict(T={234:(-2.4,.6,.4),132:(-3.,1.6,.6),58:(-3.2,2.6,.6),172:(-2.8,3.4,.4),136:(-2.2,4.2,.2),150:(-1.2,4.6,0),152:(0,5.2,-.8),199:(0,4.4,0),175:(0,5.,-.6),127:(-2.4,0,0),54:(-1.4,-2,0),109:(0,-2.4,0),10:(0,-2.4,0),1:(0,2.6,-1.2),4:(0,2.6,-1.4),5:(0,2.,-1.2),2:(0,2.4,0),61:(-.6,2.8,.4),0:(0,2.8,.2),13:(0,2.8,0),14:(0,2.8,0),17:(0,3.,.2),50:(-1.,.6,1.6),205:(-2.6,1.6,2.8),187:(-3.4,2.,2.)},K={'crown':(0,-3,0),'topL':(-.6,-3,0),'frontup':(0,-3,0),'sideL':(-2,0,0),'side2L':(-2,0,0),'under':(0,3,0),'neckL':(-2.4,0,0)})
FEM=dict(T={234:(-1.6,0,0),132:(-3.6,-.6,.2),58:(-4.8,-1.2,.4),172:(-4.8,-1.4,.4),136:(-4.2,-1.8,.6),150:(-3.2,-2.,.8),152:(0,-2.2,.8),199:(0,-1.8,1.2),175:(0,-2.,1.),1:(0,-1.2,1.6),4:(0,-1.3,1.4),5:(0,-.8,1.2),195:(0,-.2,1.),2:(0,-1.,.8),129:(-1.2,-.6,.2),64:(-1.4,-.8,.2),48:(-1.2,-.8,.2),61:(-.6,-.8,.2),0:(0,-1.,-.8),13:(0,-.6,-.6),14:(0,-.6,-.6),17:(0,-.4,-1.),33:(1.,-.6,0),159:(.4,-1.2,-.2),145:(.4,.5,-.2),70:(.4,-2.,.6),63:(.2,-2.2,1.),105:(.2,-2.,1.6),66:(0,-1.4,1.6),107:(0,-1.,1.6),50:(1.2,-.4,-1.),205:(-1.2,-.4,1.2),187:(-2.8,-.2,.8)},K={'neckL':(-4.4,0,0),'crown':(0,-1.4,0)})
OLD=[([(8.0,5.4),(10.8,9.),(12.,13.4),(11.6,17.4)],.7,1.3,.30),([(17.4,-8.2),(20,-9.4),(21.6,-10.8)],.26,.6,.19),([(6.2,-4.8),(10.4,-2.8),(15.,-4.4)],.55,1.1,.26),([(-13.5,-20.6),(-6,-22.),(0,-21.4),(6,-22.1),(13.5,-20.4)],.30,.9,.17),([(-13,-24.8),(-5,-26.),(1,-25.4),(7,-26.1),(13,-24.6)],.26,.9,.15)]
MID=[([(8.6,5.),(11.4,8.6),(12.8,12.6)],.42,1.2,.20),([(6.4,-4.6),(10.4,-3.),(14.6,-4.4)],.18,.9,.15),([(-13,-22.2),(0,-23.6),(13,-22.2)],.10,.8,.08)]
def smooth_face(q,c,ax,eye):k=np.exp(-(((ax-10.6)/6.4)**2+((q[:,1]+8.8)/3.6)**2)**2)*(q[:,2]<18);return c*(1-.75*k[:,None])
# ---------------------------------------------------------------- clothes
W0={k:getattr(PB,k) for k in('JW','JF','JB')};R0={k:getattr(VB,k) for k in('RW','RF','RB')}
def build(wd=1.,front=0.,back=0.):
    """wider and deeper in the coat, for big men"""
    PB.JW=lambda y:W0['JW'](y)*wd;PB.JF=lambda y:W0['JF'](y)-front*g2(y-215,75);PB.JB=lambda y:W0['JB'](y)+back
def dress_(coat,vest,shirt,tie,trs,shoe=None,drop=('sq','btn'),fn=None,glove=None,skin=None,notie=False):
    PB.CAM[:]=C_(coat);PB.VST[:]=C_(vest);PB.SHT[:]=C_(shirt);PB.TIE[:]=C_(tie);PB.TRS[:]=C_(trs);L=[e for e in suit(False) if e['k'] not in drop]
    if notie:L=[e for e in L if not(e['k']=='tee' and e.get('rough')==.55)]
    for e in L:
        if e['k']=='coat':m=np.abs(e['c']-PB.TIE*.8).max(1)<1e-3;e['c'][m]=PB.CAM*.30
        if e['k']=='shoe' and shoe:e['c']=np.clip(e['c'].mean(1,keepdims=True)*C_(shoe)*3.,0,.95)
        if e['k']=='hand' and glove:e['c']=np.clip(C_(glove)*(.6+.9*e['c'].mean(1,keepdims=True)),0,.95)
        if e['k']=='hand' and skin is not None:e['c']=np.clip((e['c']*(1-skin[1])+e['c'].mean(1,keepdims=True)*skin[1])*np.array(skin[0]),0,.95)
        if fn and e['k'] in('coat','jean'):e['c']=np.clip(fn(e['k'],e['v'],e['N'],e['c']),0,.95)
    return L
def gown(rob,red,skirt=1.,waist=0.,bust=0.,drop_cowl=False,drop_stole=True,stole=None):
    VB.ROB[:]=C_(rob);VB.RED[:]=C_(red);k=lambda y:np.exp(-((y-222)/42)**2)
    VB.RW=lambda y:R0['RW'](y)*(1-waist*k(y))*(1+(skirt-1)*np.clip((y-260)/250,0,1));VB.RF=lambda y:R0['RF'](y)+waist*22*k(y)-bust*g2(y-128,30)-(skirt-1)*40*np.clip((y-260)/250,0,1);VB.RB=lambda y:R0['RB'](y)-waist*16*k(y)+(skirt-1)*50*np.clip((y-260)/250,0,1)
    L=vsuit(False);r=[e for e in L if e['k']=='robe'];kill=([1] if drop_cowl else [])+([2] if drop_stole else []);L=[e for e in L if not any(e is r[i] for i in kill)];VB.RW,VB.RF,VB.RB=R0['RW'],R0['RF'],R0['RB'];return L
def pin(k,v,N,c):
    if k!='coat':return c*(1+.35*(np.abs(((np.abs(v[:,0])/6.2)%1)-.5)<.07)[:,None])
    ax=np.abs(v[:,0]);u=ax/6.2;return c*(1+.55*((np.abs((u%1)-.5)<.07)&(ax<84))[:,None])
# ---------------------------------------------------------------- hats, hoods, masks
H0=np.array([0,-12,27.])
def P3(lo,hi,h):ax,(X,Y,Z)=grid(lo,hi,h);return ax,X,Y,Z,np.stack([X,Y,Z],-1)
def cap(col,peak=True,crown=0.,h=.9,n=420,seed=31,W=None):
    ax,X,Y,Z,P=P3((-36,-62,-36),(36,-4,66),h);d=ell(P,np.array([0,-22,28.]),(26.5+crown,25+crown*.6,33+crown));d=np.maximum(d,Y+17+(Z-28)*.10);d=np.maximum(d,-(d+99));b=np.abs(Y+18.5+(Z-28)*.10)-2.6;d=np.minimum(d,np.maximum(ell(P,np.array([0,-20,28.]),(27.8,40,34.4)),b))
    if peak:d=np.minimum(d,np.maximum(np.maximum(np.hypot(X/21.,(Z-4)/27.)*21-21,Z-6),np.abs(Y+17.5+(Z-2)*.22+X*X*.010)-1.5))
    e=gear(d,ax,h,C_(col),n,seed=seed);e['v']=W(e['v']) if W else e['v'];return e
def hood(col,h=1.1,n=900,deep=1.,seed=33):
    """pulled up, face in shadow"""
    ax,X,Y,Z,P=P3((-48,-60,-34),(48,66,84),h);o=ell(P,np.array([0,-10,30.]),(31,40,40));o=smin(o,ell(P,np.array([0,34,40.]),(38,30,36)),12.);o=o+1.1*np.sin(Y*.22+np.abs(X)*.12);i=o+4.2;d=np.maximum(o,-i);op=np.hypot(X/19.5,(Y+6)/(29.))*20-20;d=np.maximum(d,-np.maximum(op,Z-26));d=np.maximum(d,Y-60);d=np.maximum(d,-np.maximum(np.maximum(35-Y,np.hypot(X/27,(Z-42)/28)*27-27),-9.));return gear(d,ax,h,C_(col),n,W=near(['Head','neck_01','spine_03']),seed=seed)
def scarf(col,h=.9,n=420):ax,X,Y,Z,P=P3((-34,0,-22),(34,58,74),h);r=np.hypot(X/25.5,(Z-34)/(33.))*28;t=r-28+1.1*np.sin(Y*.5+X*.10);d=np.maximum(np.abs(t)-3.2,np.maximum(3+.16*(Z)-Y+3*np.cos(X*.1),Y-50));return gear(d,ax,h,C_(col),n,W=near(['Head','neck_01']),seed=35)
def shell_mask(col,holes,z1=20.,r=(24.6,33.5,36.5),c=(0,-6,29.),th=1.5,h=.6,n=520,rough=.5,extra=None,seed=36,W=None,line=None):
    ax,X,Y,Z,P=P3((-32,-50,-24),(32,36,34),h);o=ell(P,np.array(c,float),r)-1.2*g2(X,4.2)*np.clip((Y+14)/14,0,1)*np.clip((6-Y)/3,0,1)*2.2;d=np.maximum(np.abs(o)-th,Z-z1);AX=np.abs(X);d=np.maximum(d,-holes(AX,X,Y,Z));
    if extra is not None:d=np.minimum(d,extra(AX,X,Y,Z,o))
    e=gear(d,ax,h,C_(col),n,rough=rough,seed=seed,line=line);e['v']=W(e['v']) if W else e['v'];return e
EYES=lambda AX,X,Y,Z,a=6.2,b=2.4:np.hypot((AX-10.4)/a,(Y+8.8)/b)*b-b
def apron(col,h=1.1,n=700,lo=96,hi=470):
    ax,(X,Y,Z)=grid((-60,60,-62),(60,hi+8,40),h);D,th=rad_(X,Y,Z);D=D-pleat(th,Y);AX=np.abs(X);w=np.where(Y<222,30-.0*Y,30+.13*(Y-222));d=np.maximum(np.maximum(D-4.2,-(D-1.2)),AX-w);d=np.maximum(d,np.maximum(Y-hi,lo-Y));d=np.maximum(d,Z-26);st=np.maximum(np.maximum(D-4.6,-(D-1.2)),np.maximum(np.abs(Y-222)-5,Z-30));d=np.minimum(d,st);return gear(d,ax,h,C_(col),n,W=robeW,seed=37,rough=.9)
def tubeE(path,r,col,W,na=8,nl=14,rough=.4):v,f,(t,an),_,_=limb(path,r,nl*3,na*2,1.);lv,lf,_,_,_=limb(path,r,nl,na,1.);return E('case',v,f,normals(v,f),np.clip(np.array(col)*(.8+.4*np.sin(an))[:,None],0,.95),0,(lv,lf),W=W,proj=False,keep=True,rough=rough,soft=0.,scale=1.4)
def goggles(col,glass,y=-9.,up=0.):
    ax,X,Y,Z,P=P3((-30,-34,-18),(30,8,60),.7);AX=np.abs(X);c=np.array([10.4,y-up,-1.]);R=np.hypot(AX-10.4,Y-(y-up));fz=ell(P,np.array([0,-6,29.]),(23.4,33,35.));d=np.maximum(np.abs(R-7.2)-1.7,np.maximum(fz-5.,-fz-1.));st=np.maximum(np.maximum(np.abs(np.hypot(X/23.6,(Z-29)/34.)*27-27.8)-1.1,np.abs(Y-(y-up)+(Z-10)*.10)-2.6),-(AX-17));d=np.minimum(d,st);L=[gear(d,ax,.7,C_(col),420,seed=39,rough=.5)];g=np.maximum(R-6.6,np.abs(fz-2.4)-.8);L.append(gear(g,ax,.7,C_(glass),60,seed=40,rough=.12));return L
def belly():pass
# ---------------------------------------------------------------- the people
def gus():      # Gus Malloy: the bookmaker who laughs first. give-away: one gold eye
    build(1.13,15.,3.);L=dress_('5e1424','2a1216','cfc4ae','c79a48','241a1e',shoe='30201c',drop=('sq',))
    def sh(q,c,ax,eye):
        ir=np.hypot(q[:,0]-10.35,q[:,1]+8.75);k=(np.clip((2.5-ir)/.3,0,1)*(q[:,2]<9))[:,None];c=c*(1-k)+np.array([1.,.74,.16])*k;m=np.exp(-((ax-5.4)/5.2)**2*1.-((q[:,1]-8.4-.10*ax)/1.15)**2)*(q[:,2]<8);return c*(1-.85*m[:,None])+np.array([.10,.06,.05])*.85*m[:,None]
    H,W=headof(**BROAD,iris=(.35,.22,.1),tone=(1.03,.95,.90),LN=MID,hair=HR['black'],blush=.30,shade=sh,neck=1.12);build();return L+H
def rook():     # the quarry's foreman. never speaks. the iron mask never comes off
    build(1.16,4.,6.);L=dress_('4c4238','5b4c3a','6f675c','3a332c','3b3a3c',shoe='3a2f26',glove='6a4a30',notie=True,fn=lambda k,v,N,c:c*(1-.30*np.clip(fbm(v,22,70)+.1,0,1))[:,None]*(1-.35*np.clip((v[:,1]-430)/200,0,1))[:,None]+np.array([.36,.33,.29])*(.45*np.clip((v[:,1]-430)/200,0,1)*np.clip(fbm(v,9,71)+.4,0,1))[:,None])
    H,W=headof(**BROAD,tone=(.9,.84,.78),grey=.2,br=None,neck=1.25);bars=lambda AX,X,Y,Z:np.minimum(np.maximum(np.abs(AX-10.4)-6.,np.abs(Y+8.8)-1.7),np.maximum(np.minimum(np.abs(AX-3.)-1.,np.abs(AX-9.)-1.),np.abs(Y-12)-5.))
    riv=lambda AX,X,Y,Z,o:np.minimum(np.maximum(np.maximum(np.abs(X)-2.2,np.abs(o)-3.2),Z-20),np.maximum(np.maximum(np.abs(Y+21)-2.4,np.abs(o)-3.0),Z-20))
    M_=shell_mask('585b61',bars,z1=24,r=(29.5,37,39),c=(0,-4,30.),th=1.9,extra=riv,n=760,rough=.42);bd=lambda a:None;build()
    ax,X,Y,Z,P=P3((-40,-20,-20),(40,-8,78),.8);st=np.maximum(np.abs(np.hypot(X/31,(Z-30)/42.)*34-33)-1.3,np.maximum(np.abs(Y+14)-3.,20-Z));return L+H+[M_,gear(st,ax,.8,C_('2d221a'),140,seed=41)]
def ines():     # Lady Ines Calder. give-away: her mask has no ribbon
    L=gown('35234a','6f6088',skirt=1.22,waist=.24,bust=5.);H,W=headof(**FEM,iris=(.45,.35,.62),tone=(1.02,.99,.985),grey=.18,br=((.08,.06,.07),(.2,.15,.16)),bw=1.0,hair=HR['black'],blush=.18,neck=.80,part=0.,shade=lambda q,c,ax,eye:(lambda l:c*(1-.8*l)+np.array([.42,.045,.09])*.8*l)((np.exp(-((q[:,0]/8.4)**2+((q[:,1]-12.8)/2.5)**2)**2)*(q[:,2]<9))[:,None]))
    m=shell_mask('d8d0c4',lambda AX,X,Y,Z:np.minimum(EYES(AX,X,Y,Z),Y+20.5+.25*AX),z1=16,c=(0,-6,28.),r=(25.4,34.,37.2),th=1.2,h=.55,n=480,rough=.3,W=W);k=(m['v'][:,1]<1.5);kf=k[m['f']].all(1);u,i=np.unique(m['f'][kf],return_inverse=True);m.update(v=m['v'][u],N=m['N'][u],c=m['c'][u],f=i.reshape(-1,3))
    ax,X,Y,Z,P=P3((-24,-62,30),(24,-10,84),.9);bun=gear(ell(P,np.array([0,-34,60.]),(15,15,14))+1.2*np.sin(np.arctan2(Y+34,X)*5+Z*.2),ax,.9,np.array(HR['black'][1]),260,seed=43,hi=.9);return L+H+[m,bun]
def hollis():   # Mother Hollis. give-away: the shawl moves when she doesn't
    L=gown('5c5838','4a4028',skirt=1.05);H,W=headof(T={**FEM['T'],152:(0,.6,-2.2),199:(0,.4,-1.6),1:(0,1.2,-1.2),4:(0,1.4,-1.6),5:(0,.4,-1.),205:(-2.,.6,2.6),61:(-1.2,.4,1.2)},K=FEM['K'],iris=(.62,.60,.30),tone=(.99,.97,.88),grey=.34,br=((.5,.48,.44),(.80,.78,.72)),bw=.9,LN=OLD,blush=.26,neck=.82,part=0.);L=[e for e in L]+[apron('a39a7c')]
    ax,X,Y,Z,P=P3((-62,40,40),(62,190,140),1.3);hump=gear(np.maximum(ell(P,np.array([0,104,84.]),(52,46,38))+1.6*np.sin(Y*.13+np.abs(X)*.06),-9*np.ones_like(X)),ax,1.3,C_('4a4028'),420,W=near(['spine_02','spine_03']),seed=44);return L+H+[hood('4f452c'),hump]
def loan_shark():
    build(1.08,5.,2.);L=dress_('454b54','2f343b','b9bcc0','6a1822','3a3f47',shoe='26262a',fn=pin,drop=('btn',));H,W=headof(**BROAD,iris=(.05,.05,.06),tone=(.86,.92,.98),grey=.55,br=((.2,.21,.23),(.35,.36,.38)),bw=1.0,LN=MID,blush=.02,neck=1.2);build();return L+H
def dealer():
    L=dress_('1f1a1e','1f1a1e','c9c0ae','1a1518','1e1a1e',shoe='1c181a',drop=('sq',),fn=lambda k,v,N,c:np.where((np.abs(v[:,0])>84)[:,None],np.clip(c*0+C_('b9b09e')*(.55+3.6*c.mean(1,keepdims=True)),0,.92),c*np.array([1.9,.7,.95])) if k=='coat' else c);H,W=headof(**LONG,iris=(.3,.2,.25),tone=(1.,.96,.95),grey=.25,hair=HR['brown'],LN=MID);ax,X,Y,Z,P=P3((-34,-34,-44),(34,-8,66),.9);AX=np.abs(X)
    band=np.maximum(np.abs(np.hypot(X/23.8,(Z-28)/33.)*28-28.4)-1.2,np.abs(Y+22+(Z-28)*.06)-2.8);v=gear(np.maximum(np.maximum(np.hypot(X/23.,(Z-6)/34.)*23-23,Z-6),np.abs(Y+18.5+(Z-2)*.25+X*X*.010)-1.2),ax,.9,C_('2f7a58'),180,seed=45,rough=.25);return L+H+[gear(band,ax,.9,C_('17201c'),180,seed=46),v]
def chiseler():
    L=dress_('8a6a48','6a5238','8f8674','6b5a40','50473e',shoe='4a3a2c',glove='7a6a52',notie=True,fn=lambda k,v,N,c:c*(1-.35*np.clip(fbm(v,14,72),0,1))[:,None]+np.array([.42,.39,.34])*(.30*np.clip(fbm(v,18,73)+.2,0,1))[:,None]);H,W=headof(**LONG,tone=(.92,.86,.80),LN=OLD,hair=None,blush=.2);h=cap('b98a2a',True,2.5,n=460);return L+H+[h]+goggles('3a2f26','5f6f78')+[scarf('5e4a3a')]
def duelist():
    L=dress_('b7aebb','5d4d70','d6cfd4','2e2438','2d2734',shoe='201c26',glove='c9c2c8',drop=('btn',));H,W=headof(tone=(1.,.97,.97),grey=.3,hair=HR['black'],br=None);m=shell_mask('dcd4c8',lambda AX,X,Y,Z:np.minimum(EYES(AX,X,Y,Z),np.maximum(np.abs(X)-5.5,np.abs(Y-13.5-.02*X*X)-.8)),z1=17,r=(23.8,33.5,35.6),th=1.2,h=.55,n=560,rough=.3,line=None);m['c']=np.clip(m['c']*(1-.8*np.exp(-(((np.abs(m['v'][:,0])-10.4)/8.)**2+((m['v'][:,1]+8.8)/4.4)**2)**3))[:,None],0,1);return L+H+[m]
def nanny():
    L=gown('56604f','6a7360',drop_cowl=True);H,W=headof(**FEM,iris=(.05,.05,.04),tone=(.96,.95,.84),grey=.45,br=None,hair=HR['grey'],blush=0.,neck=.86,part=0.,shade=smooth_face);ax,X,Y,Z,P=P3((-32,-66,-6),(32,-22,56),.9);c=np.maximum(np.maximum(np.abs(np.hypot(X/25,(Z-26)/30.)*27-27)-1.4,np.abs(Y+37+.010*X*X)-7.5),Z-38);return L+H+[apron('a9a58c',lo=80,hi=540),gear(c,ax,.9,C_('b9b59c'),240,seed=47)]
def clerk():
    L=dress_('7a828c','6a727c','c9cdd1','2c3038','4a515a',shoe='24262a');H,W=headof(**LONG,iris=(.5,.56,.62),tone=(1.,.99,.99),grey=.45,hair=HR['sand'],blush=.04,LN=MID);ax,X,Y,Z,P=P3((-28,-18,-16),(28,2,46),.55);AX=np.abs(X);fz=ell(P,np.array([0,-6,29.]),(23.,33,34.6));R=np.hypot(AX-10.4,Y+8.6);d=np.maximum(np.abs(R-6.6)-.7,np.abs(fz-3.2)-.9);d=np.minimum(d,np.maximum(np.maximum(AX-4,np.abs(Y+9.6)-.6),np.abs(fz-3.2)-.8));d=np.minimum(d,np.maximum(np.maximum(np.abs(np.hypot(X/23.,(Z-29)/34.6)*27-27.6)-.6,np.abs(Y+10)-.8),np.maximum(17-AX,Z-44)));return L+H+[gear(d,ax,.55,C_('1c1f24'),360,seed=48,rough=.3)]
def security():
    build(1.13,3.,4.);L=dress_('242b36','1d232c','8f99a5','12161c','20262f',shoe='16181c',drop=('sq',));H,W=headof(**BROAD,tone=(.92,.84,.78),LN=MID,blush=.08,neck=1.25);build();return L+H+[cap('1a202a',True,3.,n=460)]+goggles('0e1013','1a2430')
def raider():
    L=dress_('3a302c','2c2624','5a4c44','3a1a1a','332c2a',shoe='2a221e',glove='2e2420',notie=True,fn=lambda k,v,N,c:c*(1-.30*np.clip(fbm(v,16,74),0,1))[:,None]);H,W=headof(tone=(.86,.78,.72),grey=.2,LN=MID,shade=lambda q,c,ax,eye:c*.62);return L+H+[hood('3a2a26'),scarf('7a1f1f')]
def furfur():   # Furfur Kemp. loud suit, bad haircut, never stops smiling
    L=dress_('7c3c1e','6b2a4a','d3b98a','2c5a56','7a3a1a',shoe='5a2a1a',drop=(),fn=lambda k,v,N,c:c*(1+.22*((np.abs(((v[:,0]*(1 if k=='coat' else 1)+v[:,1]*0)/13%1)-.5)<.12)|(np.abs((v[:,1]/13%1)-.5)<.12))[:,None]));H,W=headof(T={**LONG['T'],61:(3.6,-.4,.8),17:(0,3.4,0),187:(-1.,-1.,-.4),205:(0,-1.2,-1.4)},K=LONG['K'],iris=(.95,.55,.1),tone=(1.05,.93,.84),br=((.40,.15,.05),(.85,.45,.18)),bw=2.1,LN=MID,hair=HR['rust'],blush=.35,ear=((1.1,1.25,1.1),1.4,2.6),part=-20.,shade=lambda q,c,ax,eye:(lambda m:c*(1-m)+np.where((np.abs((q[:,0]/2.6)%1-.5)<.40)[:,None],np.array([.86,.80,.62]),np.array([.20,.05,.04]))*m)((np.clip(1.4-np.hypot(q[:,0]/9.4,(q[:,1]-13.8+.022*q[:,0]**2)/2.7),0,.4)/.4*(q[:,2]<9))[:,None]));return L+H
def stone(v,f,kind,n,W=None,seed=3,s=26.,hot=.0,rough=.95):
    """a skin of split rock: plates, deep joints, chipped edges"""
    q,g,_=weld(v,f);A=adj(g,len(q));N=normals(q,g);d,_,ix=cells(q,s,seed);d2,_,_=cells(q,s*.42,seed+4);t=ix[:,0]%7/7.;q=q+N*(3.4*np.clip(d/3.2,0,1)+2.6*t+.9*np.clip(d2/1.4,0,1)-3.+1.3*fbm(q,18,seed+2))[:,None];q=q+.35*(A@q-q);N=normals(q,g)
    l=np.clip(.34+.30*t+.30*fbm(q,9,seed+5)+.25*np.clip(-N[:,1],-1,1)+.16*np.clip(1-np.abs(d-3.4)/1.2,0,1),0,1)[:,None];c=C_('38332e')*(1-l)+C_('9a8d7c')*l;c=c*(1-.55*np.clip(1-d2/.9,0,1))[:,None];k=np.clip(1-d/2.0,0,1);c=c*(1-.85*k)[:,None];e=(k*np.clip(fbm(q,34,seed+9)*2.2-.5+hot,0,1))[:,None];c=c*(1-e)+np.array([1.,.46,.12])*e
    return E(kind,q,g,N,np.clip(c,0,.97),n,proj=False,W=W,rough=rough,keep=True)
def stone_brute():   # Rook's crew: what the quarry gives back when a man goes missing
    h=1.7;ax,(X,Y,Z)=grid((-190,14,-50),(190,300,124),h);AX=np.abs(X);PP=np.stack([AX,Y,Z],-1);PB.JW=lambda y:W0['JW'](y)*1.20;PB.JF=lambda y:W0['JF'](y)-9;PB.JB=lambda y:W0['JB'](y)+12;D=tor(X,Y,Z);build();D=-smin(-D,-(top(X,Z)-6-Y)*.9,8.);D=np.maximum(D,(Y-268)*.8+.010*(AX-40)**2*0);D=smin(D,seg3(PP,S1,E1_,34,29,36,31),10.);D=smin(D,seg3(PP,E1_,W1_,29,27,31,28),8.);D=smin(D,ell(PP-np.array([78,86,46.]),np.zeros(3),(36,33,38)),10.);D=smin(D,ell(PP-np.array([0,70,66.]),np.zeros(3),(60,40,42)),12.);D=np.maximum(D,-np.maximum(np.hypot(X/22,(Z-40)/24)*22-22,Y-60)*1.);v,f=fin(D,ax,h,4);L=[stone(v,f,'coat',3000,W=coatW)]
    v,f=pants(1.6);v=v.copy();cx=np.sign(v[:,0])*44;v[:,0]=cx+(v[:,0]-cx)*1.18;v[:,2]=38+(v[:,2]-38)*1.18;L.append(stone(v,f,'jean',1500,seed=5,s=24))
    ax,X,Y,Z,P=P3((-40,-52,-24),(40,50,76),1.);AX=np.abs(X);d=ell(P,np.array([0,-6,28.]),(27,30,33));d=smin(d,ell(P,np.array([0,24,34.]),(24,26,26)),10.);d=smin(d,sbox(np.stack([AX,Y,Z],-1),(9,-15,2.),(12,4.5,7),2.),4.);d=np.maximum(d,-ell(np.stack([AX,Y,Z],-1),np.array([10.,-6.5,-3.]),(6,3.4,7)));v,f=fin(d,ax,1.,4);L.append(stone(v,f,'robe',900,W=near(['Head','neck_01']),seed=8,s=17,hot=.1))
    P_,C,S,Cs=pickle.load(open('full.pkl','rb'))
    for (k,x),c0 in zip(S,Cs):
        if k=='hand':e=stone(x[0],x[1],'hand',620,seed=11,s=9);e['v']=x[0]+x[2]*1.2;e['N']=x[2];e['f']=x[1];l=c0.mean(1,keepdims=True);e['c']=np.clip((C_('38332e')*(1-l)+C_('a09280')*l)*(.8+.4*fbm(x[0],6,60))[:,None],0,.95);L.append(e)
        if k=='shoe':v,f,N=x[:3];l=np.clip(.35+.4*np.clip(-N[:,1],0,1)+.3*fbm(v,8,80),0,1)[:,None];L.append(E('shoe',v,f,N,C_('2c2824')*(1-l)+C_('83786a')*l,330,proj=False,rough=.95))
    return L
WHO={k:globals()[k] for k in('gus','rook','ines','hollis','loan_shark','dealer','chiseler','duelist','nanny','clerk','security','raider','furfur','stone_brute')}
def done(k):
    L=WHO[k]()
    for e in L:e['proj']=False
    return L
if __name__=='__main__':
    if sys.argv[1]=='look':
        for k in sys.argv[2:]:t0=time.time();L=done(k);PH.look(L,(0,-40),(800,430),1.14,315,.42,out='../out/ca_%s.png'%k);print(k,round(time.time()-t0),sum(e['n'] or len(e['lo'][1]) for e in L),flush=True)
    else:bake('cast_'+sys.argv[1],done(sys.argv[1]),1024)

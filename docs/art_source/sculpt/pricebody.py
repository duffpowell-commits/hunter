"""Price's clothes: honey camel three-piece, cream shirt, oxblood tie, brown oxfords. modelled as solids, in Cain's bind pose"""
from kit import *
from pricehead import weld,adj,g2
import trimesh
smax=lambda a,b,k:-smin(-a,-b,k)
CAM,VST,SHT,TIE,TRS=map(np.array,([.500,.375,.255],[.405,.295,.195],[.800,.765,.690],[.300,.055,.070],[.470,.350,.238]))
def P2(p):
    """signed distance to a front-view polygon in units: + inside"""
    im=np.zeros((2400,2400),np.uint8);q=(np.array(p,float)+[200,20])*6;cv2.fillPoly(im,[(q*16).round().astype(np.int32)],1,cv2.LINE_8,4);d=(cv2.distanceTransform(im,cv2.DIST_L2,5)-cv2.distanceTransform(1-im,cv2.DIST_L2,5))/6;return cv2.GaussianBlur(d,(0,0),2)
def at(d,X,Y):return map_coordinates(d,[(Y.ravel()+20)*6,(X.ravel()+200)*6],order=1,mode='nearest').reshape(X.shape)
mir=lambda p:[(-x,y) for x,y in p][::-1]
YK=np.array([44,58,75,100,135,175,215,255,290,322.])
JW,JF,JB=PI(YK,[62,72,79,82,80,74,69.5,74,79.5,82]),PI(YK,[16,6,-3,-11,-15,-14.5,-12,-12,-11.5,-10]),PI(YK,[66,75,84,89,88,81,74,79,85,87])
def tor(X,Y,Z,g=0.,e=2.35):
    y=np.clip(Y[0,:,0],YK[0],YK[-1]);h=JW(y);a=JF(y);b=JB(y);cz=(a+b)/2;r=(b-a)/2;D=((np.abs(X)/(h+g)[None,:,None])**e+(np.abs(Z-cz[None,:,None])/(r+g)[None,:,None])**e)**(1/e)-1;return D*np.minimum(h,r)[None,:,None]
def top(X,Z,sl=.34):return 37+np.clip(np.abs(X)-17,0,None)*sl+((Z-46)/34)**2*6+22*np.clip((42-Z)/18,0,1)*np.clip((26-np.abs(X))/8,0,1)
# front opening and lapels, his left side (+x)
EDGE=[(18,40),(20,58),(20,95),(14.5,140),(6.5,186),(3.5,204),(7,222),(13,252),(21,286),(33,330)]
OPEN_=EDGE+mir(EDGE)
LAPEL=[(20,60),(28,66),(36,77),(50,70),(49,92),(41,126),(27,162),(6.5,199),(6,186),(14,140),(19.5,95)]
COLL=[(17,26),(26,28),(34,40),(41,54),(44,67),(35,75),(28,65),(20,59),(18,40)]
COLB=[(0,26),(24,28),(33,38),(41,50),(38,59),(0,57)]
COLB=COLB+[(-x,y) for x,y in COLB[::-1]]
FLAP_=[(40,262),(72,257),(74,270),(42,276)];BRST=[(34,121),(56,117),(57,122.5),(35,126.5)]
def grid(lo,hi,h):ax=[np.arange(a,b,h) for a,b in zip(lo,hi)];return ax,np.meshgrid(*[a.astype(np.float32) for a in ax],indexing='ij')
def fin(D,ax,h,it=8):v,f=mc(D,ax,h,it);m=trimesh.Trimesh(v,f,process=False);f=f if m.volume>0 else f[:,::-1];return v,f
S1,E1_,W1_=(68,96,54),(109,uy(504),57),(149.5,uy(660),43)
def jacket(h=1.0):
    ax,(X,Y,Z)=grid((-176,12,-34),(176,326,104),h);D=tor(X,Y,Z);AX=np.abs(X);PP=np.stack([AX,Y,Z],-1)
    sl=smin(seg3(PP,S1,E1_,26.5,20.5,28,22.5),seg3(PP,E1_,W1_,20.5,15.6,22.5,16.6),6.);D=smin(D,sl,9.);D=-smin(-D,-(top(X,Z)-Y)*.9,5.)
    D+=2.6*g2(AX-81,3.6)*np.clip((Y-122)/12,0,1)*np.clip((200-Y)/20,0,1)*0
    # tailoring: waist suppression pulls to the one button; vents at the back
    nz_=np.clip((Z-32)/22,-1,1)
    shell=np.maximum(D,-(D+3.));shell=np.where(AX>84,D,shell);op=at(P2(OPEN_),X,Y);shell=np.maximum(shell,np.where(Z<34,op,-9.))
    o=(PP-np.array(W1_))@nz(np.array(W1_)-np.array(E1_));ri=np.linalg.norm((PP-np.array(W1_))-o[...,None]*nz(np.array(W1_)-np.array(E1_)),axis=-1);m=(AX>112)&(Y>190);shell=np.where(m,np.maximum(np.maximum(shell,o),-np.maximum(ri-12.2,-(o+15))),shell)
    shell=np.maximum(shell,Y-(319+.0*X+1.5*np.clip(-nz_,0,1)));shell=np.maximum(shell,np.where((Z>50)&(Y>262),1.1+.035*(Y-262)-np.abs(AX-40),-9))
    shell=np.maximum(shell,-np.maximum(np.hypot(X/26,(Z-42)/27)*26-26,Y-80))
    fr=Z<30
    d=at(P2(COLB),AX,Y);pt=smax(np.maximum(D-3.0,-(D+1.2)),-d+.3,.8);shell=np.where(Z>30,np.minimum(shell,pt),shell)
    for p,t in((LAPEL,3.0),(COLL,3.8),(FLAP_,2.0),(BRST,1.1)):
        d=at(P2(p),AX if p is not BRST else X,Y);pt=smax(np.maximum(D-t,-(D+1.2)),-d+.3,.8);shell=np.where(fr,np.minimum(shell,pt),shell)
    # collar runs round the back of the neck
    rr=np.hypot(X/25.5,(Z-43)/27)*26;yc=42.5+.0*X+7*np.clip((40-Z)/25,0,1);cb=np.maximum(np.abs(rr-26.3-np.clip(Y-40,0,30)*.42)-1.9,np.maximum(yc-9-Y,Y-(yc+13)));shell=np.where(Z>34,np.minimum(shell,cb),shell)
    v,f=fin(shell,ax,h);return v,f
def vest(h=1.0):
    ax,(X,Y,Z)=grid((-90,40,-30),(90,300,100),h);AX=np.abs(X);D=tor(X,Y,Z)+4.4;D=-smin(-D,-(top(X,Z)+5-Y)*.9,5.);V_=[(0,142),(16,98),(24,52),(24,20),(-24,20),(-24,52),(-16,98)];s=np.maximum(D,-(D+2.6));s=np.maximum(s,np.where(Z<36,at(P2(V_),X,Y),-9));yh=258+13*g2(AX-14,10)-4*np.clip(AX/60,0,1);s=np.maximum(s,Y-yh);s=np.maximum(s,np.where((Z<20)&(Y>244),(Y-244)*.55-AX,-9));s=np.maximum(s,np.where(Z>60,Y-262,-9));ov=np.where((Z<20)&(X>-2.6)&(Y>139),np.maximum(np.maximum(D-1.0,-(D+1)),-(X+2.6)),9);s=np.minimum(s,np.maximum(ov,Y-yh));s=np.maximum(s,-np.maximum(np.hypot(X/25,(Z-42)/26)*25-25,Y-80));s=np.maximum(s,np.maximum(AX-60,Z-34));return fin(s,ax,h)
def shirt(h=.9):
    ax,(X,Y,Z)=grid((-44,36,-26),(44,175,36),h);AX=np.abs(X);D=tor(X,Y,Z)+8.2;D=-smin(-D,-(43+.32*np.clip(AX-20,0,None)+.0*Z-Y)*.9,4.);D=np.maximum(D,Y-172);D=np.maximum(D,np.maximum(np.maximum(AX-38,Z-30),(43+1.5*np.clip(AX-19,0,None)-Y)*.6));D=np.maximum(D,-(D+5));v,f=fin(D,ax,h);return v,f
def scollar(h=.55):
    """stand band and two pointed leaves"""
    ax,(X,Y,Z)=grid((-34,24,-4),(34,82,74),h);AX=np.abs(X);r=np.hypot(X/23.4,(Z-39.5)/25.4)*24;yt=np.interp(Z,[8,20,60,70],[47,43,35,34.]);band_=np.maximum(np.abs(r-24.3)-1.4,np.maximum(yt-Y,Y-(yt+17)));L=[(1.2,46.5),(8,43),(20,38),(27,46),(23,64),(16,75),(6,57)];d=at(P2(L),AX,Y);out=24.4+np.clip(Y-yt,0,40)*.17+1.5;leaf=np.maximum(np.abs(r-out)-1.35,np.where(Z<40,-d+.2,np.maximum(yt-.5-Y,Y-(yt+13))));b=np.minimum(band_,leaf);b=np.where((Z<20)&(AX<1.1),np.maximum(b,1.1-AX),b);return fin(b,ax,h,5)
def tie(h=.6):
    ax,(X,Y,Z)=grid((-16,40,-30),(16,176,30),h);yf=np.clip(Y,46,172);zs=np.interp(yf[0,:,0],[46,58,66,80,100,140,172],[12.,9.,3.,-.5,-4.5,-9.,-9.5])[None,:,None];w=np.interp(Y[0,:,0],[46,50,60,64,70,100,172],[4.6,7.6,5.2,4.6,5.4,8.,12])[None,:,None];kn=np.interp(Y[0,:,0],[48,54,62,65],[1,1.6,1.3,0.])[None,:,None];q=((np.abs(X)/w)**3+(np.abs(Z-(zs-1.5-1.6*kn))/(1.7+2.2*kn))**2)**(1/2.4)-1;D=q*2.2;D=np.maximum(D,46.5-Y);D=np.maximum(D,Y-172);D+=.8*g2(Y-64.5,1.4)*(np.abs(X)>2.5)+.55*g2(X,1.1)*np.clip((Y-64)/3,0,1)*np.clip((92-Y)/20,0,1);return fin(D,ax,h,5)
def pants(h=1.1):
    ax,(X,Y,Z)=grid((-92,226,-22),(92,650,96),h);AX=np.abs(X);D=None;ys=Y[0,:,0];K1=[(226,33),(290,36.5),(330,38.5),(400,42),(473,47),(560,52.5),(620,56.5),(650,58)];cx_=np.interp(ys,*zip(*K1))[None,:,None];rx_=np.interp(ys,[226,270,300,340,400,473,560,620,650],[33,35,35.5,35,32,27.5,25,25.5,27])[None,:,None];cz_=np.interp(ys,[226,290,400,473,560,620,650],[32,34,34,36,43,46,45])[None,:,None];rz_=np.interp(ys,[226,270,300,340,400,473,560,620,650],[33,36.5,37,37,33.5,28.5,27,29,32])[None,:,None];u=np.abs(AX-cx_)/rx_;w=np.abs(Z-cz_)/rz_;e=2.05;q=((u**e+w**e)**(1/e)-1)*np.minimum(rx_,rz_)
    cr=g2(AX-cx_-1.5,2.0)*(np.clip((cz_-Z)/18,0,1)+.8*np.clip((Z-cz_)/18,0,1))*np.clip((Y-262)/40,0,1);D=q-1.9*cr;D=np.where(X*0+AX<1.2,np.maximum(D,np.where(Y>300,1.2-AX,-9)),D);hem=640+(Z-20)*.10;D=np.maximum(D,Y-hem);D=np.maximum(D,227-Y);D=np.maximum(D,-np.where(Y>hem-22,D+2.6,9.));return fin(D,ax,h)
def folds(v,N,k):
    """cloth: soft creases where it bends, drag lines toward what pulls it"""
    ax=np.abs(v[:,0]);y,z=v[:,1],v[:,2];s=np.sign(v[:,0]);d=np.zeros(len(v))
    if k=='coat':
        a=nz(np.array(E1_)-np.array(S1));t=((np.c_[ax,y,z]-np.array(S1))@a)/np.linalg.norm(np.array(E1_)-np.array(S1));b=nz(np.array(W1_)-np.array(E1_));t2=((np.c_[ax,y,z]-np.array(E1_))@b)/np.linalg.norm(np.array(W1_)-np.array(E1_));arm=np.clip((ax-84)/8,0,1)
        w=fbm(v,26,61);d+=arm*(1.0*g2(t-1.,.30)*np.sin(t*34+3.2*w+z*.10)+.75*g2(t2-.95,.26)*np.sin(t2*30+3*w-z*.12)+.4*np.sin(t*13+4*w+z*.09)*np.clip(t,0,1)*np.clip(1.2-t,0,1))
        fr=(z<30);bx,by=ax-3,y-204;rr=np.hypot(bx,by);th=np.arctan2(by,bx+1e-3);d+=(1-arm)*fr*.8*np.sin(th*7+1.5*w)*np.exp(-rr/52)*np.clip((rr-8)/10,0,1);d+=(1-arm)*(~fr)*.42*np.sin((y+.55*ax)*.21+2.6*w)*g2(y-215,46);d+=.9*g2(ax-80,9)*np.clip((y-92)/16,0,1)*g2(y-122,34)*np.sin((y*.8+z*.5)*.33+2*w);d+=.8*w*(1-arm)*np.clip((y-250)/40,0,1)
    if k=='jean':
        w=fbm(v,30,62);d+=.6*g2(y-306,24)*np.sin((y-.9*ax)*.24+2*w)*(z<40)+.65*g2(y-470,30)*np.sin(y*.26+2.6*w+s*.4*z*.1)*np.clip((z-20)/20,.25,1)+1.2*np.clip((y-585)/40,0,1)*np.sin(y*.23+1.8*w+z*.05)+.7*w
    if k in('vest',):w=fbm(v,22,63);d+=.7*np.sin((y+.5*ax)*.22+2.4*w)*g2(y-225,34)+.35*w
    if k=='shirt':w=fbm(v,16,64);d+=.8*np.sin((ax*.8+y*.25)*.33+2*w)*.6
    return d
def cloth(v,f,k,base,A=None,line=None,hi=.34,seed=0):
    """displace, then hand-paint: light on the crests, warm dark in the creases, visible brush"""
    q,g,_=weld(v,f);A=adj(g,len(q));N=normals(q,g);q=q+N*folds(q,N,k)[:,None];
    for _ in range(2):q=q+.5*(A@q-q)
    N=normals(q,g);n1=N.copy()
    for _ in range(10):n1=n1+.6*(A@n1-n1)
    x1=q.copy()
    for _ in range(26):x1=x1+.6*(A@x1-x1)
    cv_=((q-x1)*N).sum(1);x2=x1.copy()
    for _ in range(70):x2=x2+.6*(A@x2-x2)
    cw=((q-x2)*N).sum(1);l=.55*np.clip(cv_/.42,-1.4,1.2)+.55*np.clip(cw/1.5,-1.4,1.2)-.20*np.clip(N[:,1],-1,1)*1.2;br=.55*fbm(q*[1,.45,1],15,seed+70)+.45*fbm(q*[1.,.30,1.],5,seed+71);l+=.17*br
    if line is not None:l-=line(q)
    dk=np.clip(-l,0,1.6)[:,None];lt=np.clip(l,0,1.4)[:,None];c=base*(1-.46*dk*np.array([.88,1.02,1.12]))+(np.minimum(base*1.30+.07,1)-base)*lt*hi*1.6;return q,g,N,np.clip(c,0,.97)
def coatW(X,J):
    """as Cain's coat, but the chest stays with the ribs instead of folding when the arms come down"""
    return X
def suit(close=True):
    n=lambda a,b:a if close else b;L=[];P,C,S,Cs=pickle.load(open('full.pkl','rb'));tone=np.array([.985,.915,.85])
    dl,dc,df,do_=[P2(p) for p in(LAPEL,COLL,FLAP_,OPEN_)];db=P2(BRST)
    def seams(q):ax=np.abs(q[:,0]);fr=np.clip((26-q[:,2])/8,0,1);o=np.zeros(len(q))
    def jl(q):
        ax=np.abs(q[:,0]);y=q[:,1];fr=np.clip((26-q[:,2])/8,0,1);o=0
        for d,w,x in((dl,.95,ax),(dc,.95,ax),(df,.8,ax),(db,.8,q[:,0])):e=at(d,x,y);o=o+fr*(.95*g2(e+.9,w)+.28*g2(e-2.2,.45))
        e=at(do_,q[:,0],y);o=o+fr*.28*g2(e+2.4,.45);bk=np.clip((q[:,2]-60)/8,0,1);o=o+bk*.55*g2(q[:,0],.55)*(ax<85);o=o+.5*g2(ax-80-.05*np.abs(q[:,2]-40),1.0)*np.clip((150-y)/20,0,1)*(y>50);return o
    v,f=jacket();jl0=jl;dk_=P2(COLB)
    def jl(q):o=jl0(q);b=np.clip((q[:,2]-32)/8,0,1);e=at(dk_,np.abs(q[:,0]),q[:,1]);return o+b*(.95*g2(e+.9,.95)+.28*g2(e-2.2,.45))
    q_,g_,N_,c_=cloth(v,f,'coat',CAM,line=jl,seed=1);yy=np.clip(q_[:,1],YK[0],YK[-1]);h_,a_,b_=JW(yy),JF(yy),JB(yy);cz=(a_+b_)/2;rad=nz(np.c_[q_[:,0]/h_**2,0*yy,(q_[:,2]-cz)/((b_-a_)/2)**2]);dd=((np.abs(q_[:,0])/h_)**2.35+(np.abs(q_[:,2]-cz)/((b_-a_)/2))**2.35)**(1/2.35);inn=((N_*rad).sum(1)<-.25)&(dd<1.01)&(np.abs(q_[:,0])<84);c_[inn]=TIE*.8;L.append(E('coat',q_,g_,N_,c_,n(6400,2350),proj=False,W=coatW))
    v,f=vest();L.append(E('tee',*cloth(v,f,'vest',VST,line=lambda q:(q[:,2]<20)*(.8*g2(q[:,0]+2.6,.7)*(q[:,1]>139)+.5*g2(np.abs(q[:,0])-31,.6)*g2(q[:,1]-232,14)*0),seed=2),n(1000,330),proj=False,keep=True))
    v,f=shirt();L.append(E('tee',*cloth(v,f,'shirt',SHT,hi=.2,seed=3),n(240,80),proj=False,keep=True))
    v,f=scollar();L.append(E('collar',*cloth(v,f,'x',SHT*1.04,hi=.2,seed=4),n(760,260),proj=False,keep=True,scale=1.4))
    v,f=tie();q,g,N,c=cloth(v,f,'x',TIE,seed=5,hi=.4);st=((q[:,0]*.7+q[:,1]*.7)%9)<1.5;c=np.where((st&(q[:,1]>66))[:,None],c*.35+np.array([.72,.54,.28])*.65,c);L.append(E('tee',q,g,N,c,n(320,110),proj=False,keep=True,rough=.55,scale=1.6))
    v,f=pants();cx=lambda y:np.interp(y,[226,290,330,400,473,560,620,650],[33,36.5,38.5,42,47,52.5,56.5,58]);L.append(E('jean',*cloth(v,f,'jean',TRS,line=lambda q:-.20*g2(np.abs(q[:,0])-cx(q[:,1])-1.5,.9)*(q[:,2]<34)*np.clip((q[:,1]-300)/40,0,1)+.6*g2(np.abs(q[:,0])-cx(q[:,1])-27,.7)*0,seed=6),n(2600,980),proj=False,dent=333.,dentd=7.))
    for (k,x),c0 in zip(S,Cs):
        if k=='shoe':
            v,f,N=x[:3];kp=v[:,1]>uy(1418)+(v[:,2]<18)*-60;f=f[kp[f].all(1)];u_,i_=np.unique(f,return_inverse=True);v,N,f=v[u_],N[u_],i_.reshape(-1,3);bt=v[:,1].max();so=np.clip((v[:,1]-(bt-10.5))/1.2,0,1)[:,None];fr=np.clip((20-v[:,2])/40,0,1);l=np.clip(.45+.45*np.clip(-N[:,1],0,1)+.22*fbm(v,9,80)+.25*fr*np.clip(-N[:,1],0,1),0,1)[:,None];up=np.array([.17,.075,.045])*(1-l)+np.array([.50,.265,.145])*l;up=up*(1-.5*g2(v[:,2]+2,1.0)*(v[:,1]<bt-12))[:,None];sc=np.array([.13,.085,.06])*(1+.25*fbm(v,5,81))[:,None];L.append(E('shoe',v,f,N,up*(1-so)+sc*so,n(850,330),proj=False,rough=.42))
        if k=='hand':v,f,N=x[:3];L.append(E('hand',v,f,N,np.clip(c0*tone*[1.0,1.0,1.0],0,1),n(1450,620),proj=False))
    d=nz(np.array(W1_)-np.array(E1_))
    for s in(1,-1):                       # cuffs with a gold link
        m=np.array([s,1,1.]);w=np.array(W1_)*m;u=d*m;v,f,(t,an),_,_=limb([w-u*10,w-u*2,w+u*5.6],[13.,13.1,13.4],30,60,1.,(0,0,-1.));N=normals(v,f);lv,lf,_,_,_=limb([w-u*10,w-u*2,w+u*5.6],[13.,13.1,13.4],3,10 if close else 7,1.,(0,0,-1.));c=SHT*(.86+.12*np.sin(an*2)+.10*fbm(v,6,90))[:,None]*(1-.35*np.clip(1-t*2,0,1))[:,None];L.append(E('cuff',v,f,N,np.clip(c,0,.95),0,(lv,lf),W=near(['lowerarm'+('_l' if s>0 else '_r')]),proj=False,keep=True,rough=.85,soft=0.))
    zf=lambda x,y,g:float(((lambda h,a,b:(a+b)/2-((b-a)/2+g)*max(1-(abs(x)/(h+g))**2.35,0)**(1/2.35))(JW(y),JF(y),JB(y))))
    def button(x,y,g,r,col,ks='tee'):
        c=np.array([x,y,zf(x,y,g)]);n0=nz(np.array([x*.012,0,-1.]));v,f,(t,an),_,_=limb([c-n0*.3,c+n0*.9,c+n0*1.3],[r,r,r*.62],8,18,1.,(0,-1,0));lv,lf,_,_,_=limb([c-n0*.3,c+n0*1.2],[r,r*.8],2,6,1.,(0,-1,0));cp=np.vstack([v,[c+n0*1.0]]);k=len(v)-18;f=np.vstack([f,[(k+i,k+(i+1)%18,len(v)) for i in range(18)]]);lc=np.vstack([lv,[c+n0*1.15]]);lf=np.vstack([lf,[(6+i,6+(i+1)%6,12) for i in range(6)]]);v=cp;dd=np.linalg.norm(v-c,axis=1)/r;cc=col*(1.15-.55*np.clip(dd,0,1)+.35*g2(dd-.95,.15))[:,None];L.append(E('btn',v,f,normals(v,f),np.clip(cc,0,.95),0,(lc,lf),W=near(['spine_01','spine_02','spine_03','pelvis']),proj=False,keep=True,rough=.35,soft=0.,scale=1.5,aomin=.6))
    hn=np.array([.36,.21,.115])
    for y in(152,172,192,212,232):button(0,y,-3.2,1.9,hn)
    button(9.5,208,1.6,2.7,hn)
    for i,(x0,h0,w0) in enumerate(((40,10,4.2),(46.5,13,4.4),(52.5,8.5,3.8))):b=np.array([x0,121.,zf(x0,121.,1.2)-.6]);tp=b+[1.4*(i-1),-h0,1.2];v,f,(tt,an),_,_=limb([b+[0,4,0],b,(b+tp)/2+[0,0,-1.2],tp],[w0*.9,w0,w0*.8,.2],30,16,.6,(0,0,-1.),.4);lv,lf,_,_,_=limb([b+[0,4,0],b,(b+tp)/2+[0,0,-1.2],tp],[w0*.9,w0,w0*.8,.2],4,4,.6,(0,0,-1.),.4);L.append(E('sq',v,f,normals(v,f),np.clip(TIE*1.15*(.75+.4*np.sin(an*3+i)+.3*tt)[:,None],0,.9),0,(lv,lf),W=coatW,proj=False,keep=True,rough=.6,soft=0.,scale=1.4,aomin=.6))
    return L
def box_case():
    """tan leather briefcase in his right hand, hung from the fingers"""
    d=np.array([-.34,1,-.10]);d/=np.linalg.norm(d);b=np.array([.42,0,-1.]);b-=b@d*d;b/=np.linalg.norm(b);t_=np.cross(d,b);w=np.array([-150.5,uy(672),44.])+np.array([-1.,0,-8.]);g=w+d*49*1.14+t_*0
    h=.9;ax,(X,Y,Z)=grid((-84,-14,-24),(84,132,24),h);q=np.stack([np.abs(X)-74,np.abs(Y-66)-50,np.abs(Z)-(11.5+3.*np.clip((Y-20)/90,0,1))],-1);r=5.;D=np.linalg.norm(np.maximum(q+r,0),axis=-1)+np.minimum((q+r).max(-1),0)-r
    D=np.minimum(D,np.maximum(np.maximum(np.abs(X)-75.2,np.abs(Y-46)-1.6),np.abs(Z)-15.6));fl=np.maximum(np.maximum(np.abs(X)-73.5,np.maximum(15-Y,Y-62)),np.maximum(np.abs(Z)-16.6,-np.abs(Z)));fl=np.where(Z<0,fl,9);D=np.minimum(D,fl)
    v,f=fin(D,ax,h,5);q_,f,_=weld(v,f);N=normals(q_,f);x,y,z=q_.T;brd=.45+.28*np.clip(-N[:,1],-1,1)+.10*fbm(q_,20,91)+.12*fbm(q_,5,92);ed=np.exp(-((np.minimum(74-np.abs(x),50-np.abs(y-66))-3.5)/.6)**2);l=np.clip(brd-.35*ed,0,1)[:,None];c=np.array([.165,.075,.045])*(1-l)+np.array([.47,.245,.125])*l
    R=lambda p:g+p[:,:1]*b+p[:,1:2]*d+p[:,2:]*t_;L=[]
    def ent(v,f,c,n=0,lo=None,**o):
        v=R(np.asarray(v,float));N=normals(v,f)
        if ((v-v.mean(0))*N).sum()<0:f=f[:,::-1];N=-N
        if lo:lo=(R(np.asarray(lo[0],float)),lo[1])
        L.append(E('case',v,f,N,np.clip(c,0,.95),n,lo,W=one('hand_r'),proj=False,keep=True,soft=0.,**o))
    ent(q_,f,c,420,rough=.5);p=[(-20,17,0),(-19,3,0),(-10,-2,0),(10,-2,0),(19,3,0),(20,17,0)];v,f,(t,an),_,_=limb(p,[3.]*6,60,16,1.,(0,0,-1.));lv,lf,_,_,_=limb(p,[3.2]*6,9,5,1.,(0,0,-1.));ent(v,f,np.array([.26,.13,.075])*(1+.3*np.sin(an))[:,None],0,(lv,lf),rough=.5)
    for s in(-1,1):
        p=[(s*42-6,60,-17.),(s*42+6,60,-17.)];v,f,(t,an),_,_=limb(p,[5.,5.],8,12,.4,(0,0,-1.));lv,lf,_,_,_=limb(p,[5.,5.],2,4,.4,(0,0,-1.));ent(v,f,np.array([.80,.60,.27])*(.75+.35*np.sin(an))[:,None],0,(lv,lf),rough=.3)
    return L
if __name__=='__main__':
    from pricehead import look
    t0=time.time();L=suit();print(len(L),[(e['k'],len(e['f'])) for e in L][:9],round(time.time()-t0));look(L,(0,-40,-90,180),(860,480),1.22,30,.42);print(round(time.time()-t0))

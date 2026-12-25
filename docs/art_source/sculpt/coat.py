"""the jacket, tee: rounded sections measured off the three pictures, folds read off the paint. units = head units (2.563 mm)"""
from parts import *
from scipy.interpolate import PchipInterpolator as PI
ux=lambda x:(np.asarray(x,float)-511.5)*.4967                 # original front picture px -> units
uy=lambda y:np.asarray(y,float)*.4967-75.2
uz=lambda x:(np.asarray(x,float)-488)*.493+32.6               # original side picture px -> depth
def bodyimgs():
    return {n:np.asarray(Image.open(SP+n+'_body.png').convert('RGB'),np.float32)/255 for n in IM}
def B(px):return lambda X:(px(X)[0]+520,px(X)[1])
Y_=np.array([262,285,310,345,400,470,540,600,700,800,876]);YU=uy(Y_)
HW=np.array([152,162,172,168,157,147,143,143,158,178,189])*.4967
ZF=uz([455,441,427,415,395,381,373,371,367,363,361]);ZB=uz([570,588,600,609,614,612,600,588,599,615,626])
hw_,zf_,zb_=PI(YU,HW),PI(YU,ZF),PI(YU,ZB)
def seg3(P,a,b,ra,rb,da,db):
    """sleeve: flattened cone, r across the picture, d through it"""
    a,b=np.array(a,float),np.array(b,float);v=b-a;t=np.clip(((P-a)@v)/(v@v),0,1);q=P-a-t[...,None]*v;ax=v/np.linalg.norm(v);n1=np.array([ax[1],-ax[0],0]);n1/=np.linalg.norm(n1);n2=np.cross(ax,n1)
    r=ra+(rb-ra)*t;d=da+(db-da)*t;m=np.minimum(r,d);u=q@n1/r;w=q@n2/d;o=q@ax/m;return (np.sqrt(u*u+w*w+o*o)-1)*m
smin=lambda a,b,k:(lambda h:b*(1-h)+a*h-k*h*(1-h))(np.clip(.5+.5*(b-a)/k,0,1))
def poly(p,soft=1.):
    im=np.zeros((2280,2280),np.uint8);p=np.c_[ux(np.array(p)[:,0]),uy(np.array(p)[:,1])];cv2.fillPoly(im,[((p+[190,20])*6*16).round().astype(np.int32)],1,cv2.LINE_8,4);d=cv2.distanceTransform(im,cv2.DIST_L2,5)-cv2.distanceTransform(1-im,cv2.DIST_L2,5);d=cv2.GaussianBlur(d,(0,0),3);return d/6
def pl(d,X,Y):return map_coordinates(d,[(Y.ravel()+20)*6,(X.ravel()+190)*6],order=1,mode='nearest').reshape(X.shape)
OPEN=[(462,258),(470,292),(478,420),(474,550),(462,690),(430,900),(596,900),(572,690),(556,550),(556,420),(562,292),(572,258)]
LAP=[[(463,297),(360,362),(474,549),(480,430)],[(573,297),(668,360),(555,549),(552,430)]]
FLAP=[[(355,697),(428,697),(429,731),(386,744),(350,735)],[(599,697),(672,697),(677,735),(642,746),(602,732)]]
def torso(X,Y,Z,grow=0.):
    y=Y[0,:,0];h=hw_(np.clip(y,YU[0],YU[-1]));a=zf_(np.clip(y,YU[0],YU[-1]));b=zb_(np.clip(y,YU[0],YU[-1]));cz=(a+b)/2;r=(b-a)/2;e=2.35
    # shoulders roll off: depth of the section narrows at the sides near the top
    D=((np.abs(X)/(h+grow)[None,:,None])**e+(np.abs(Z-cz[None,:,None])/(r+grow)[None,:,None])**e)**(1/e)-1;return D*np.minimum(h,r)[None,:,None]
def edgefade(m):
    d=cv2.distanceTransform((m>.5).astype(np.uint8),cv2.DIST_L2,5)/K;t=np.clip((d-1.5)/6,0,1);return (t*t*(3-2*t)).astype(np.float32)
def build(h=.8,ymax=365,bimg=None):
    from skimage.measure import marching_cubes
    ax=[np.arange(-182,182.1,h),np.arange(28,ymax,h),np.arange(-42,112,h)];X,Y,Z=np.meshgrid(*[a.astype(np.float32) for a in ax],indexing='ij');P=np.stack([X,Y,Z],-1);bi=bimg or bodyimgs();G=lambda im,ab:map_coordinates(im,[ab[1].ravel(),ab[0].ravel()],order=1,mode='nearest').reshape(X.shape)
    def rel(n,s1,s2,a):
        L=bi[n]@np.array([.3,.59,.11],np.float32);m=(np.abs(bi[n]-228/255.).max(-1)>.05).astype(np.float32);b=lambda s:cv2.GaussianBlur(L*m,(0,0),s)/cv2.GaussianBlur(m,(0,0),s).clip(1e-2);return np.clip((b(s1)-b(s2))/a,-1,1)*edgefade(m)
    T_=torso(X,Y,Z);D=T_
    for s in(-1,1):
        S1,E1,W1=(s*68,uy(352),56),(s*109,uy(504),57),(s*150,uy(664),42);sl=smin(seg3(P,S1,E1,27,22,26,23),seg3(P,E1,W1,23,17.5,23,18),6);D=smin(D,sl,12.)
    yt=36+np.clip(np.abs(X)-16,0,None)*.50+((Z-48)/34)**2*6+26*np.clip((44-Z)/16,0,1)*np.clip((66-np.abs(X))/42,0,1);D=-smin(-D,-(yt-Y)*.85,5.)
    D=D+6.*np.clip((86-Y)/16,0,1)*np.clip((50-Z)/14,0,1)*np.clip((np.abs(X)-30)/16,0,1)      # room for the collar to lie on
    nz=np.clip((Z-28)/22,-1,1);wf=np.clip(-nz,0,1)+.02;wb=np.clip(nz,0,1)+.02;R=(G(rel('front',10,46,.035),B(f_px)(P))*wf+G(rel('back',10,46,.03),B(b_px)(P))*wb)/(wf+wb)
    D=D-(.75+.75*np.clip((np.abs(X)-70)/20,0,1))*R
    shell=np.maximum(D,-(D+3.6));shell=np.where(np.abs(X)>82,D,shell)      # sleeves stay solid down to the cuff
    # cuff mouth and hem open
    for s in(-1,1):
        a=np.array([s*150,uy(664),42.]);v=a-np.array([s*110,uy(497),57.]);v/=np.linalg.norm(v);o=(P-a)@v;q=np.linalg.norm((P-a)-o[...,None]*v,axis=-1);shell=np.maximum(shell,-np.maximum(np.maximum(q-13.5,-(o+16)),-1e3+0*o));shell=np.where((np.abs(X-a[0])<40)&(Y>uy(560)),np.maximum(shell,o-2.),shell)
        cu=np.maximum(np.maximum(-(o+20),o-2),q-(20.3));shell=np.where((np.abs(X-a[0])<45)&(q<24)&(o>-24),np.minimum(shell,np.maximum(cu,-np.maximum(q-13.5,-(o+16)))),shell)
    op=pl(poly(OPEN),X,Y);shell=np.maximum(shell,np.where(Z<34,op,-9))
    shell=np.maximum(shell,Y-(uy(876)+.0*X))
    vent=np.where((Z>60)&(Y>uy(787)),1.4*(Y-uy(787))/44+.3-np.abs(X),-9);shell=np.maximum(shell,vent)
    # neck hole
    shell=np.maximum(shell,-np.maximum(np.hypot(X/27,(Z-40)/27)*27-27,Y-uy(420)))
    for p,t in[(q,3.0) for q in LAP]+[(q,1.9) for q in FLAP]:
        m=pl(poly(p),X,Y);pt=np.maximum(np.maximum(D-t,-(D+1)),-m+.4);shell=np.where(Z<32,np.minimum(shell,pt),shell)
    
    def sq(F):
        import trimesh
        v,f,a,b=marching_cubes(gaussian_filter(F.astype(np.float32),.8),0,spacing=(h,)*3);m=trimesh.Trimesh(v,f,process=False);trimesh.smoothing.filter_taubin(m,.5,.53,8);return np.asarray(m.vertices),f,a,b
    v,f,_,_=sq(np.where((X==X[0,0,0])|(X==X[-1,0,0]),5,shell));v=v+[a[0] for a in ax];coat=(v,f[:,::-1])
    # tee
    Dt=torso(X,Y,Z)+7.;Dt=Dt-1.0*G(rel('front',6,40,.05),B(f_px)(P))
    zn=np.interp(Y[0,:,0],[uy(255),uy(285),uy(330),uy(420)],[13.,2.,-6.,-60])[None,:,None]
    Dt=np.maximum(Dt,(46.5+19.7*((1+np.cos(np.arctan2(X/23,(38-Z)/25)))/2)**1.5*np.clip(np.hypot(X/23,(38-Z)/25),0,1))-Y);Dt=np.maximum(Dt,Y-uy(690));Dt=np.maximum(Dt,np.abs(X)-46)
    v,f,_,_=sq(Dt);tee=(v+[a[0] for a in ax],f[:,::-1]);return coat,tee
def band():
    """ribbed neck of the tee"""
    t=np.linspace(0,2*np.pi,241)[:,None];q=np.linspace(0,2*np.pi,25)[None];cx,cz=23.3*np.sin(t),37-24.6*np.cos(t)-1.2*np.cos(t);y=46+19.7*((1+np.cos(t))/2)**1.5;a=1.15*np.cos(q);b=2.5*np.sin(q);b=np.sign(b)*np.abs(b/2.5)**.7*2.5
    return OH.grid(np.stack([cx+a*np.sin(t),y+b,cz-a*np.cos(t)-.25*b*np.cos(t)*0],-1))
def collar():
    """fall collar: ruled between the fold at the neck and the outer edge, both traced off the pictures"""
    A=np.array([(0,22,64),(11,22.4,62.5),(19,24,58),(23,29,47),(24.5,38,33),(24,50,20),(22.8,61,10),(21.6,70,3.0)],float);Bp=np.array([(0,45.5,75.5),(30,47,75),(54,52.5,67.5),(68,57,54),(70.2,58.8,43),(66.4,65.5,33),(68.5,70.5,27),(74.2,78.,19.5)],float)
    u=np.linspace(0,1,8);U=np.linspace(0,1,150);a=PI(u,A)(U);b=PI(u,Bp)(U);V=np.linspace(0,1,46)[None,:,None];S=a[:,None]*(1-V)+b[:,None]*V
    out=np.array([0,-1.,0])*7*np.sin(np.pi*V)**.8*(1-U[:,None,None]**2);S=S+out                      # belly of the fall
    # stand: back down inside the neck
    st=np.linspace(1,0,12)[1:][None,:,None]*0+np.linspace(.08,1,11)[::-1][None,:,None];c=a.copy();c=c*np.array([.93,1,1])+np.c_[0*U,17*(1-U)**.7,-2+2.5*U];I=a[:,None]*(1-st)+c[:,None]*st;S=np.concatenate([I,S],1)
    n=np.gradient(S,axis=0),np.gradient(S,axis=1);N=np.cross(n[0],n[1]);N/=np.linalg.norm(N,axis=-1,keepdims=True).clip(1e-6);N[0]=N[1]*[0,1,1];N/=np.linalg.norm(N,axis=-1,keepdims=True).clip(1e-6)
    N*=-np.sign(N[40,-10,1]) if N[40,-10,1]>0 else 1
    o=[]
    top,bot=S+N*1.1,S-N*1.1;h,w=S.shape[:2];ring=np.concatenate([top,bot[:,::-1]],1);ring=np.concatenate([ring,ring[:,:1]],1);v,f=OH.grid(ring)
    k=h*0;e=(h-1)*ring.shape[1];n_=ring.shape[1]-1;cap=[]
    for i in range(w-1):cap+=[(e+i,e+i+1,e+n_-2-i),(e+i,e+n_-2-i,e+n_-1-i)]
    f=np.vstack([f,cap]);v2=v*[-1,1,1];V_=np.vstack([v,v2]);F_=np.vstack([f,f[:,::-1]+len(v)]);return V_,F_

def clothmaps(bi):
    """each picture with everything that isn't jacket (or tee) filled from the nearest jacket (or tee)"""
    J={};Tm={};one=np.ones((5680,2704),np.float32);yy,xx=np.mgrid[0:5680,0:2704].astype(np.float32);cy=lambda y:CY+uy(y)*K
    for n in IM:
        im=cv2.resize(bi[n],(1352,2840),interpolation=cv2.INTER_AREA);c=cv2.GaussianBlur(im,(0,0),1);fg=np.abs(c-228/255.).max(-1)>.06;skin=(c[...,0]-c[...,2]>.15)&(c[...,0]>.42);skin=cv2.morphologyEx(skin.astype(np.uint8),cv2.MORPH_OPEN,np.ones((9,9)))>0;Y=yy[::2,::2];X=xx[::2,::2]
        off=DY if n=='left-side' else 0;m=fg&~skin&(Y>cy(205)+off)&(Y<cy(874)+off)
        if n=='front':
            op=pl(poly(OPEN),(X-520-CX)/K,(Y-CY)/K);t=fg&~skin&(op>1.)&(Y>cy(272))&(Y<cy(688));m&=(op<-.6);m&=~((np.abs(X-520-CX)<21*K)&(Y<cy(262)))
            tm=fill(im,cv2.erode(t.astype(np.uint8),np.ones((5,5)))>0)
        elif n=='left-side':m&=(X-520-Z0)/K>-30;Xz=(X-520-Z0)/K;Yy=(Y-CY-DY)/K;m&=~((Xz<uz(466))&(Yy>uy(682))&(Yy<uy(748)));m&=(Yy>19+.0*Xz)&((Yy>47-.62*(Xz-21))|(Xz>62))&~((Xz<uz(388)+0*Xz)&(Yy>uy(470)))
        J[n]=(fill(im,cv2.erode(m.astype(np.uint8),np.ones((7,7)))>0),one[::2,::2])
    mf=J['front'][0][700:1500,300:560].reshape(-1,3).mean(0)
    for n in('left-side','back'):
        q=J[n][0];r=(q[700:1500,560:800] if n=='left-side' else q[700:1500,400:950]).reshape(-1,3).mean(0);print(n,'jacket tint',(mf/r).round(3));J[n]=(q*(mf/r),J[n][1])
    T1=(tm,J['front'][1]);return J,{n:T1 for n in IM}
def bodydepth(P,k=1.8):
    S=(760,760);o={}
    for n,(d,_,_) in VIEW.items():
        z=np.full(S,1e9)
        for v,f in P:a={'front':v[:,0],'back':-v[:,0],'left':v[:,2],'right':v[:,2]}[n];z=np.minimum(z,raster(np.c_[a*k+380,v[:,1]*k+100,-(v@d)],np.zeros((len(v),1)),f,S[1],S[0])[0])
        o[n]=z
    return o,k
def paintb(X,N,dm,imgs,only=None,p=3.):
    dm,k=dm;C=np.zeros((len(X),3));W=np.zeros(len(X))
    for n,(d,px,_) in VIEW.items():
        a={'front':X[:,0],'back':-X[:,0],'left':X[:,2],'right':X[:,2]}[n];zz=dm[n][np.clip((X[:,1]*k+100).round().astype(int),0,759),np.clip((a*k+380).round().astype(int),0,759)];vis=np.exp(-np.clip(-(X@d)-zz-2.2,0,None)*.7);w=np.clip(N@d,0,1)**p*vis+1e-5*np.clip(N@d+1.01,0,None)
        if only and n not in only:w=w*1e-4
        if n in('left','right'):w=w*.8
        x,y=B(px)(X);C+=samp(imgs[{'front':'front','back':'back'}.get(n,'left-side')][0],x/2,y/2)*w[:,None];W+=w
    return C/W[:,None]

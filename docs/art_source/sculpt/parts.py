from head3d import *
import head3d as A
yd=lambda d,side=0:(d*1.05+130-CY-(DY if side else 0))/K
zd=lambda d:((d-1333)*1.05+420-Z0)/K
xd=lambda d:((d-0)*1.05+500-CX)/K
def profile2():
    py,pz=profile();pz=pz.copy();f=[(60,1530),(105,1484),(150,1474),(200,1459),(232,1449)];y0=np.array([yd(a,1) for a,_ in f]);z0=np.array([zd(b) for _,b in f]);m=py<y0[-1];pz[m]=np.interp(py[m],y0,z0);return py,pz
A.profile=profile2
def face_ctrl():
    V=face();c=V[[int(i) for i in range(468)]]
    lo=V[:,1]>16;t=np.clip((V[:,1]-16)/(V[152,1]-16),0,1.05)
    y2=yd(541)-V[152,1];V[:,1]+=y2*t**1.3
    py,pz=profile2();
    for i in(152,175,199):V[i,2]=np.interp(V[i,1]-.4,py,pz)+(.9 if i==152 else 0)
    for i in(148,377,176,400):V[i,2]=V[152,2]+(1.6 if i in(148,377) else 3.4)
    up=[78,191,80,81,82,13,312,311,310,415,308];lw=[78,95,88,178,87,14,317,402,318,324,308]
    for a,b in zip(up,lw):m=(V[a]+V[b])/2;V[a]=m;V[b]=m
    return V
EYE=([33,246,161,160,159,158,157,173,133,155,154,153,145,144,163,7],[263,466,388,387,386,385,384,398,362,382,381,380,374,373,390,249])
def head_mesh(n=4):
    V=face_ctrl();OH.C=np.array([0,-14.5,27.]);OH.RR=np.array([24.2,29.5,32.])
    mp={b:a for a,b in zip([191,80,81,82,13,312,311,310,415],[95,88,178,87,14,317,402,318,324])}
    F=[tuple(mp.get(int(i),int(i)) for i in f) for f in T];F=[f for f in F if len(set(f))==3 and set(f) not in({49,64,129},{279,294,358})];N=len(V);E=[]
    # eyes: a gently domed patch the picture is painted on
    for r in EYE:
        c=V[r].mean(0)+[0,0,-.75];E.append(c);k=N+len(E)-1;F+=[(r[i],r[(i+1)%16],k) for i in range(16)]
    V=np.vstack([V,E]);tt=OH.T;OH.T=np.array(F);W,G=OH.skull(V);OH.T=tt;import trimesh
    # close pinholes the landmark mesh leaves
    from collections import Counter
    e=Counter(tuple(sorted(x)) for f in G for x in((f[0],f[1]),(f[1],f[2]),(f[2],f[0])));b=[k for k,c in e.items() if c==1];nx={}
    for a_,c_ in b:nx.setdefault(a_,[]).append(c_);nx.setdefault(c_,[]).append(a_)
    print('open edges',len(b),b[:12]);seen=set();add=[]
    for s0 in nx:
        if s0 in seen:continue
        L=[s0];seen.add(s0)
        while True:
            n_=[x for x in nx[L[-1]] if x not in seen]
            if not n_:break
            L.append(n_[0]);seen.add(n_[0])
        if 3<=len(L)<=8:add+=[(L[0],L[i],L[i+1]) for i in range(1,len(L)-1)]
    if add:G=np.vstack([G,add])
    tm=trimesh.Trimesh(W,G,process=False);trimesh.repair.fix_winding(tm);G=np.asarray(tm.faces);N_=normals(W,G);G=G if ((W-OH.C)*N_).sum()>0 else G[:,::-1]
    for _ in range(n):W,G=loop(W,G)
    return W,G
def neck():
    y=np.linspace(4,yd(860),150);th=np.linspace(0,2*np.pi,241);Y,TH=np.meshgrid(y,th,indexing='ij')
    from scipy.interpolate import PchipInterpolator as PI_;itp=lambda x,a,b:PI_(np.array(a,float),np.array(b,float))(np.clip(x,a[0],a[-1]))
    hw=itp(y,[yd(420),yd(520),yd(600),yd(660),yd(720),yd(780),yd(860)],[18.6,19.3,19.4,20.4,24.6,30.,34.])
    zf=itp(y,[yd(480),yd(560,1),yd(600,1),yd(640,1),yd(700,1),yd(780),yd(860)],[27.,17.5,zd(1597),zd(1607),18.6,16.5,18.]);zb=np.interp(y,[4,yd(520),yd(860)],[45,46,52])
    a=(TH+np.pi)%(2*np.pi)-np.pi;zc=(zf+zb)/2;rz=(zb-zf)/2;U=np.clip((Y-yd(520))/(yd(790)-yd(520)),0,1);g=lambda c,w:np.exp(-((a-c)/w)**2/2);r=np.ones_like(TH)
    for s in(-1,1):c=s*(1.35-1.1*U);r+=.055*g(c,.14)*np.clip(U*4,0,1)-.035*g(c-s*.32,.16)
    r+=.035*np.exp(-((Y-yd(632))/3.4)**2)*g(0,.18)
    return OH.grid(np.stack([hw[:,None]*np.sin(TH)*r,Y,zc[:,None]-rz[:,None]*np.cos(TH)*r],-1))
def ears():
    o=[]
    for s in(-1,1):
        V,F=OH.ear(s);c=np.array([s*27.,V[:,1].mean(),V[:,2].mean()]);V=V-V.mean(0)
        V=V*[.85,1.03,.92]+[s*22.4,(yd(250,1)+yd(402,1))/2,(zd(1712)+zd(1812))/2];o.append((V,F))
    return o
def hairmask(n):
    im=cv2.GaussianBlur(IM[n],(0,0),2);L=im@np.array([.3,.59,.11],np.float32);m=((L<.505)&(SIL[n]>0)).astype(np.uint8)
    y=np.arange(m.shape[0])[:,None]
    if n=='front':m[(y>130+495*1.05)[:,0]]=0
    elif n=='left-side':m[(y>130+512*1.05)[:,0]]=0;m[:,:0]=0
    else:m[(y>690)[:,0]]=0
    m=cv2.morphologyEx(m,cv2.MORPH_OPEN,cv2.getStructuringElement(2,(9,9)));k,l,s,c=cv2.connectedComponentsWithStats(m);i=1+s[1:,4].argmax();m=(l==i).astype(np.uint8);m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,cv2.getStructuringElement(2,(13,13)));return m
def hairvol():
    """hair as a solid: rounded hull through the three outlines, curl relief read off the paint, loose tips standing out"""
    from skimage.measure import marching_cubes
    h=.34;ax=[np.arange(-48,48,h),np.arange(-62,30,h),np.arange(-20,94,h)];Y=ax[1]
    ex={}
    for n in IM:
        m=hairmask(n);fl=np.zeros_like(m)
        for i in np.where(m.any(1))[0]:x=np.where(m[i])[0];fl[i,x[0]:x[-1]+1]=1
        b=cv2.morphologyEx(fl if n!='left-side' else m,cv2.MORPH_OPEN,cv2.getStructuringElement(2,(75,75)));ex[n]=(m,b)
    def ext(m,py):
        o=[]
        for y in py:
            r=m[int(np.clip(y,0,m.shape[0]-1))];x=np.where(r)[0];o.append((x[0],x[-1]) if len(x) else (np.nan,np.nan))
        o=np.array(o,float)
        for k in(0,1):
            g=np.isfinite(o[:,k]);i=np.arange(len(o));o[:,k]=np.interp(i,i[g],o[g,k]);
        return o
    f=ext(ex['front'][1],CY+Y*K);sd=ext(ex['left-side'][1],CY+DY+Y*K);bk=ext(ex['back'][1],CY+BY+Y*K)
    sm=lambda a:gaussian_filter1d(a,3/h,mode='nearest')
    xl=(f[:,0]-CX)/K;xr=(f[:,1]-CX)/K;bl=-(bk[:,1]-(1664-CX+BX))/K;br=-(bk[:,0]-(1664-CX+BX))/K;xl=sm((xl+bl)/2);xr=sm((xr+br)/2);zf=sm((sd[:,0]-Z0)/K);zb=sm((sd[:,1]-Z0)/K)
    ytop=(np.where(ex['front'][1].any(1))[0][0]-CY)/K;ybot=(np.where(ex['back'][1].any(1))[0][-1]-CY-BY)/K
    X,YY,ZZ=np.meshgrid(*ax,indexing='ij');cx=(xl+xr)/2;rx_=(xr-xl)/2;cz=(zf+zb)/2;rz=(zb-zf)/2
    # round the crown and the bottom edge
    t=np.clip((Y-ytop)/9.,0,1);rnd=np.sqrt(np.clip(1-(1-t)**2,0,1));rx_=rx_*np.where(Y<ytop+9,np.maximum(rnd,.05),1);rz=rz*np.where(Y<ytop+9,np.maximum(rnd,.05),1)
    e=2.25;d=((np.abs(X-cx[None,:,None])/rx_[None,:,None].clip(.5))**e+(np.abs(ZZ-cz[None,:,None])/rz[None,:,None].clip(.5))**e)**(1/e);D=(d-1)*np.minimum(rx_,rz)[None,:,None]
    D=np.maximum(D,ytop-YY);D=np.maximum(D,YY-ybot)
    # relief: bright curls stand up, dark gaps sink
    def relief(n):
        L=IM[n]@np.array([.3,.59,.11],np.float32);m=ex[n][0].astype(np.float32);b=lambda s:cv2.GaussianBlur(L*m,(0,0),s)/cv2.GaussianBlur(m,(0,0),s).clip(1e-2);r=b(3.5)-b(30);return np.clip(r/.055,-1.3,1.3)*m
    P=np.stack([X,YY,ZZ],-1);q=lambda im,a,b_:map_coordinates(im,[b_.ravel(),a.ravel()],order=1,mode='nearest').reshape(X.shape)
    nx=(X-cx[None,:,None])/rx_[None,:,None].clip(1)**2;nz_=(ZZ-cz[None,:,None])/rz[None,:,None].clip(1)**2;ln=np.hypot(nx,nz_)+1e-6;nx/=ln;nz_/=ln
    top=np.clip((ytop+14-YY)/14,0,1);wf=np.clip(-nz_,0,1)**2+.15*top;ws=np.clip(np.abs(nx),0,1)**2+.35*top;wb=np.clip(nz_,0,1)**2;w=wf+ws+wb+1e-6
    near=np.abs(D)<4;R=np.zeros_like(D)
    fx,fy=f_px(P);sx,sy=s_px(P);bx,by=b_px(P);R=(q(relief('front'),fx,fy)*wf+q(relief('left-side'),sx,sy)*ws+q(relief('back'),bx,by)*wb)/w
    D=D+1.9-1.55*R
    # open the face: whatever the front or side picture shows as skin is cut away
    blur=lambda m:(cv2.GaussianBlur(m.astype(np.float32),(0,0),3)-.5)*2
    mf=q(blur(ex['front'][0]),fx,fy);ms=q(blur(ex['left-side'][0]),sx,sy)
    D=np.where((ZZ<22)&(YY>-50),np.maximum(D,-mf*4),D);D=np.where((np.abs(X)>9)&(YY>-50)&(ZZ<44),np.maximum(D,-ms*4),D)
    # loose tips
    rs=np.random.default_rng(2)
    for n in IM:
        m,b=ex[n];H,W_=m.shape;hull=np.zeros((H,W_),np.uint8)
        for k,y in enumerate(Y):
            if y<ytop or y>ybot:continue
            if n=='left-side':a0,a1=Z0+(cz[k]-rz[k])*K,Z0+(cz[k]+rz[k])*K;py=CY+DY+y*K
            else:
                a0,a1=CX+(cx[k]-rx_[k])*K,CX+(cx[k]+rx_[k])*K;py=CY+y*K
                if n=='back':a0,a1=1664+BX-a1,1664+BX-a0
            a0+=1.4*K;a1-=1.4*K
            hull[int(py):int(py+h*K)+2,int(a0):int(a1)]=1
        d_out=cv2.distanceTransform(1-hull,cv2.DIST_L2,5)/K;tip=((m>0)&(d_out>1.1)).astype(np.uint8)
        if n=='front':tip[int(CY-4*K):,int(CX-26*K):int(CX+26*K)]=0
        k,l,s,c=cv2.connectedComponentsWithStats(tip);good=np.zeros(k,bool);good[1:]=s[1:,4]>60;tip=good[l].astype(np.uint8)
        u=cv2.dilate(tip,cv2.getStructuringElement(2,(55,55)))&(m>0).astype(np.uint8)&(d_out<9).astype(np.uint8);k,l,s,c=cv2.connectedComponentsWithStats(u);off=np.zeros(k);off[1:]=rs.uniform(-1,1,k-1)
        O=cv2.GaussianBlur(cv2.dilate((off[l]+3*(l>0)).astype(np.float32),np.ones((25,25)))-3,(0,0),4);yy,xx=np.mgrid[0:H,0:W_]/K;O=O+.35*np.sin(xx*.5+yy*.7)
        dt=cv2.distanceTransform(u,cv2.DIST_L2,5)/K;outer=np.where(u>0,np.sqrt(dt*2.2).clip(0,1.35),-.7).astype(np.float32);outer=cv2.GaussianBlur(outer,(0,0),1.1)
        if n=='left-side':a,b_=sx,sy;xo=q(O.astype(np.float32),a,b_)*10;pos=X-np.where(ZZ<6,-7.6+.15*xo,xo)
        else:a,b_=(fx,fy) if n=='front' else (bx,by);pos=ZZ-(cz[None,:,None]+(-6 if n=='front' else 9)+q(O.astype(np.float32),a,b_)*5)
        D=np.minimum(D,np.abs(pos)-q(outer,a,b_))
        if n in('front','back'):      # the same loose locks again at three-quarter turns, so he isn't smooth between the pictures
            for yw in((-42,38) if n=='front' else (-33,47)):
                a_=np.radians(yw);dx,dz=np.cos(a_),np.sin(a_);s_=(X-cx[None,:,None])*dx+(ZZ-cz[None,:,None])*dz;t_=-(X-cx[None,:,None])*dz+(ZZ-cz[None,:,None])*dx
                ext_=((np.abs(rx_*dx))**1.8+(np.abs(rz*dz))**1.8)**(1/1.8);s2=s_*(rx_/ext_.clip(1))[None,:,None];px=CX+(cx[None,:,None]+s2)*K if n=='front' else 1664+BX-(CX+(cx[None,:,None]+s2)*K)
                pz=t_-(yw*.09)-q(O.astype(np.float32),px,CY+YY*K)*4;L_=np.abs(pz)-q(outer,px,CY+YY*K);L_=np.where(((YY>-16)&(ZZ<26))|((ZZ<9)&(YY>-46)),9,L_);D=np.minimum(D,L_)
    D=gaussian_filter(D.astype(np.float32),.8)
    v,fc,_,_=marching_cubes(D,0,spacing=(h,h,h));v=v+[ax[0][0],ax[1][0],ax[2][0]]
    import scipy.sparse as sp;g=sp.csgraph.connected_components(sp.coo_matrix((np.ones(len(fc)*2),(np.r_[fc[:,0],fc[:,1]],np.r_[fc[:,1],fc[:,2]])),(len(v),)*2),directed=False)[1];c=np.bincount(g);fc=fc[g[fc[:,0]]==c.argmax()]
    return v,fc[:,::-1]
def tint():
    """bring side and back paint to the front picture's colours, hair to hair and skin to skin"""
    M={n:hairmask(n)>0 for n in IM};mf=IM['front'][M['front']].mean(0);o={}
    for n in IM:o[n]=IM[n]*(mf/IM[n][M[n]].mean(0) if n!='front' else 1)
    sk=IM['front'][int(CY+4*K):int(CY+14*K),int(CX-14*K):int(CX-6*K)].reshape(-1,3).mean(0);y=int(CY+DY+6*K);ss=IM['left-side'][y-30:y+40,int(Z0+17*K):int(Z0+26*K)].reshape(-1,3).mean(0);print('skin front/side',sk.round(2),ss.round(2))
    return o,IM['left-side']*(sk/ss)
VIEW={'front':(np.array([0,0,-1.]),f_px,1),'left':(np.array([1.,0,0]),s_px,1),'right':(np.array([-1.,0,0]),s_px,1),'back':(np.array([0,0,1.]),b_px,1)}
def depthmaps(P,S=700,k=4.):
    o={}
    for n,(d,_,_) in VIEW.items():
        z=np.full((S,S),1e9)
        for v,f in P:
            a={'front':v[:,0],'back':-v[:,0],'left':v[:,2],'right':v[:,2]}[n];dep=-(v@d);z=np.minimum(z,raster(np.c_[a*k+S/2,v[:,1]*k+S/2,dep],np.zeros((len(v),1)),f,S,S)[0])
        o[n]=(z,k,S)
    return o
def paintw(X,N,dm,kind,imgs):
    """colour of surface points from the three pictures. kind: 0 skin 1 hair 2 cloth"""
    C=np.zeros((len(X),3));W=np.zeros(len(X))
    for n,(d,px,_) in VIEW.items():
        z,k,S=dm[n];a={'front':X[:,0],'back':-X[:,0],'left':X[:,2],'right':X[:,2]}[n];zz=z[np.clip((X[:,1]*k+S/2).round().astype(int),0,S-1),np.clip((a*k+S/2).round().astype(int),0,S-1)]
        vis=np.exp(-np.clip(-(X@d)-zz-(1.5 if kind==1 else .8),0,None)*1.2);c=np.clip(N@d,0,1);w=(c**(4 if kind==0 else 2.5))*vis
        if kind==0 and n in('left','right'):w=w*(.03+.97*np.clip((np.abs(X[:,0])-11)/6,0,1)*np.clip((X[:,2]-4)/6,0,1))
        if kind==0 and n=='back':w=w*np.clip((X[:,2]-34)/6,0,1)+1e-9
        if kind==0 and n=='front':w=w+1e-4
        if kind==3:w=w*({'left':1,'right':1}.get(n,.02))
        w=w+1e-5*np.clip(N@d+1,0,1)
        key={'front':'front','back':'back'}.get(n,'left-side');x,y=px(X);im,msk=imgs[key];w=w*(.02+samp(msk[...,None],x,y)[:,0]);C+=samp(im,x,y)*w[:,None];W+=w
    return C/W[:,None]
def assemble():
    hd,nk,er=head_mesh(4),neck(),ears();hr=hairvol();P=[(hd,0),(nk,0),(er[0],3),(er[1],3),(hr,1)];o=[]
    for (v,f),k in P:
        N=normals(v,f);c=np.array([0,30,30.]) if v is nk[0] else v.mean(0)
        if v is er[0][0] or v is er[1][0]:c=np.array([0,v[:,1].mean(),v[:,2].mean()])
        if ((v-c)*N).sum()<0:N=-N;f=f[:,::-1]
        o.append([v,f,N,k])
    return o
def fill(im,m):
    from scipy.ndimage import distance_transform_edt as edt
    i=edt(~m,return_distances=False,return_indices=True);o=im[i[0],i[1]];b=cv2.GaussianBlur(o,(0,0),6);w=cv2.GaussianBlur((~m).astype(np.float32),(0,0),3)[...,None];return o*(1-w)+b*w
def colours(P):
    dm=depthmaps([(v,f) for v,f,_,_ in P]);hi,sk=tint();one=np.ones((1664,1664),np.float32)
    him={n:(fill(hi[n],(cv2.erode(hairmask(n),np.ones((15,15)))>0)&(cv2.dilate((cv2.GaussianBlur(IM[n],(0,0),1).min(-1)>.60).astype(np.uint8),np.ones((13,13)))==0)&~((IM[n].mean(-1)>.30)&(cv2.GaussianBlur(IM[n],(0,0),2)[...,0]-cv2.GaussianBlur(IM[n],(0,0),2)[...,2]<.075))),one) for n in IM};sim={}
    for n in IM:
        im=(sk if n=='left-side' else IM[n]).copy();c=cv2.GaussianBlur(im,(0,0),1.5);skin=(c[...,0]-c[...,2]>.085)&(c[...,0]>.36)
        yy,xx=np.mgrid[0:1664,0:1664]
        if n=='front':
            skin|=(np.abs(xx-CX)<18*K)&(yy>CY-19*K)&(yy<CY+22*K);h=(hairmask(n)>0)&~((np.abs(xx-CX)<18*K)&(yy>CY-18.6*K));skin&=(yy<CY+60*K)&((np.abs(xx-CX)<np.where(yy<CY+40*K,19.,21.5)*K)|(yy<CY+12*K))&(np.abs(xx-CX)<27*K)&((c[...,0]>.45)|(yy<CY+22*K))&((yy>CY-18.3*K)|(c[...,0]>.60));skin&=~(cv2.dilate(h.astype(np.uint8),np.ones((7,7)))>0)
            jy=yy>CY+15*K
        elif n=='left-side':
            skin|=(xx>Z0+1*K)&(xx<Z0+24*K)&(yy>CY+DY-19*K)&(yy<CY+DY+20*K)&(SIL[n]>0);skin&=(xx<Z0+58*K)&(SIL[n]>0)&(yy<CY+DY+44*K)&((yy-CY-DY)/K<56-.55*(xx-Z0)/K);jy=yy>CY+DY+17*K
        else:sim[n]=(np.ones_like(im)*IM['front'][int(CY+8*K),int(CX-12*K)],one);continue
        # the drawn jaw outline is not skin
        L=c@np.array([.3,.59,.11],np.float32);bh=cv2.morphologyEx(L,cv2.MORPH_BLACKHAT,cv2.getStructuringElement(2,(41,41)));skin&=~(jy&(cv2.dilate((bh>.045).astype(np.uint8),np.ones((9,9)))>0))
        skin=cv2.erode(skin.astype(np.uint8),np.ones((7,7)))>0;o_=fill(im,skin)
        if n=='front':      # the forelock hides that half of the forehead in the picture: borrow the open half
            L_=[336,296,334,293,300,285,295,282,283,276,9,151,337,299,333];S_=q[L_][:,:2].astype(np.float32);D_=q[[int(mir[i]) for i in L_]][:,:2].astype(np.float32);A_,_=cv2.estimateAffine2D(S_,D_,method=cv2.LMEDS);br=cv2.warpAffine(o_,A_,(1664,1664));up=cv2.warpAffine(o_,np.float32([[-1,0,2*CX],[0,1,3.6*K]]),(1664,1664))
            lo=q[[46,53,52,65,55]][:,:2];xs_=np.arange(1664);yb=np.interp(xs_,lo[:,0],lo[:,1]);lim=(yb[None]-yy)/K;side=np.clip((-.6-(xx-CX)/K)/2.5,0,1);w1=(np.clip(lim/1.1+1.7,0,1)*side)[...,None].astype(np.float32);w2=(np.clip((-19.8-(yy-CY)/K)/1.5,0,1)*side)[...,None].astype(np.float32);o_=o_*(1-w1)+br*w1;o_=o_*(1-w2)+up*w2
        sim[n]=(o_,one)
    Image.fromarray((np.hstack([sim['front'][0],sim['left-side'][0],him['front'][0]])*255).clip(0,255).astype(np.uint8)).resize((2100,700)).save('m.png')
    C=[paintw(v,N,dm,k,him if k==1 else sim) for v,f,N,k in P]
    from scipy.spatial import cKDTree
    hv,hn=P[0][0],P[0][2];nv=P[1][0];jaw=(hv[:,1]>8)&(hv[:,2]<44);t_=cKDTree(hv[jaw]);d,_=t_.query(nv);below=np.clip((nv[:,1]-6)/8,0,1);s_=np.exp(-(d/5.5)**1.3)*below;C[1]=C[1]*(1-s_[:,None]*np.array([.46,.52,.52]))
    e=np.clip((hn[:,1]-.42)/.5,0,1)*np.clip((hv[:,1]-9)/6,0,1)*np.clip((46-hv[:,2])/8,0,1);C[0]=C[0]*(1-e[:,None]*np.array([.38,.44,.44]));return C
def render(P,C,yaw,S=(900,900),k=8.,cy=430,light=.45,cx=None):
    H,W=S;zb=np.full((H,W),1e9);im=np.ones((H,W,3))*.89;R=ry(yaw);L=np.array([-.45,-.55,-.7]);L/=np.linalg.norm(L)
    for (v,f,N,_),c in zip(P,C):
        X=(v-[0,0,24])@R.T*[k,k,k]+[W/2 if cx is None else cx,cy,0];z,o=raster(X,np.c_[N@R.T,c],f,W,H);n=o[...,:3];n=n/np.linalg.norm(n,axis=-1,keepdims=True).clip(1e-6);s=1-light+light*(n@L*.6+.55).clip(0,1.15)*1.25;m=z<zb;zb[m]=z[m];im[m]=(o[...,3:]*s[...,None])[m]
    return im.clip(0,1)
if __name__=='__main__':
    import pickle;P=assemble();C=colours(P);pickle.dump((P,C),open('head.pkl','wb'))
    o=[render(P,C,y,(1000,900),9,480,.32) for y in(0,-40,-90,40,140,180)];Image.fromarray((np.vstack([np.hstack(o[:3]),np.hstack(o[3:])])*255).astype(np.uint8)).resize((1890,1400)).save('hv.png')

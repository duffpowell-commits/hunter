"""hands, jeans, shoes and the full-length jacket, measured off the three pictures. stages: python3 body.py coat|legs|hands|join"""
from coat import *
import pickle,sys,time,trimesh
from skimage.measure import marching_cubes
OX=520;HALF=2
def outw(v,f):
    m=trimesh.Trimesh(v,f,process=False)
    if m.volume<0:f=f[:,::-1]
    return [v,f,normals(v,f)]
def outline(bi):
    """leg edges per row, from the pictures' own outlines"""
    o={}
    yo=np.arange(894,1488,2)
    for n in IM:
        off=DY if n=='left-side' else 0;im=cv2.GaussianBlur(bi[n],(0,0),2);m=(np.abs(im-228/255.).max(-1)>.05);R=[]
        for y in uy(yo):
            r=m[int(np.clip(CY+off+y*K,0,5679))];d=np.diff(np.r_[0,r.astype(int),0]);a,b=np.where(d==1)[0],np.where(d==-1)[0];s=[(p,q) for p,q in zip(a,b) if q-p>60];R.append(s)
        o[n]=R
    F=[];S=[]
    for a,b in zip(o['front'],o['left-side']):
        a=[((p-OX-CX)/K,(q-OX-CX)/K) for p,q in a];l=[t for t in a if t[0]+t[1]<0];r=[t for t in a if t[0]+t[1]>=0]
        if len(a)==1:l=[(a[0][0],-1.)];r=[(1.,a[0][1])]
        l=l[-1] if l else (np.nan,)*2;r=r[0] if r else (np.nan,)*2;F.append((*l,*r));S.append(((b[0][0]-OX-Z0)/K,(b[-1][1]-OX-Z0)/K) if b else (np.nan,)*2)
    return uy(yo),np.array(F),np.array(S)
def mc(D,ax,h,it=8):
    v,f,_,_=marching_cubes(gaussian_filter(D.astype(np.float32),.8),0,spacing=(h,)*3);m=trimesh.Trimesh(v,f,process=False);trimesh.smoothing.filter_taubin(m,.5,.53,it);return np.asarray(m.vertices)+[a[0] for a in ax],f[:,::-1]
def relief(bi,n,s1,s2,a):
    L=bi[n]@np.array([.3,.59,.11],np.float32);m=(np.abs(bi[n]-228/255.).max(-1)>.05).astype(np.float32);b=lambda s:cv2.GaussianBlur(L*m,(0,0),s)/cv2.GaussianBlur(m,(0,0),s).clip(1e-2);return np.clip((b(s1)-b(s2))/a,-1,1)*edgefade(m)
def legs(bi,h=.9):
    yy,F,S=outline(bi);y_h=uy(1418);k=yy<uy(1412);fill1=lambda v:np.interp(yy,yy[np.isfinite(v)],v[np.isfinite(v)]);F=np.stack([fill1(F[:,i]) for i in range(4)],1);S=np.stack([fill1(S[:,i]) for i in range(2)],1);sm=lambda v:gaussian_filter1d(v,3)
    ax=[np.arange(-98,98.1,h),np.arange(uy(660),uy(1450),h),np.arange(-32,90,h)];Y=ax[1];X,YY,ZZ=np.meshgrid(*[a.astype(np.float32) for a in ax],indexing='ij')
    zf=np.interp(Y,yy[k],sm(S[k,0]));zb=np.interp(Y,yy[k],sm(S[k,1]));top=np.clip((uy(900)-Y)/(uy(900)-uy(700)),0,1);zf=zf*(1-top)+uz(398)*top;zb=zb*(1-top)+uz(580)*top
    G=lambda im,ab:map_coordinates(im,[ab[1].ravel(),ab[0].ravel()],order=1,mode='nearest').reshape(X.shape);P=np.stack([X,YY,ZZ],-1);D=None
    for i,(a,b) in enumerate(((0,1),(2,3))):
        lo=np.interp(Y,yy[k],sm(F[k,a]));hi=np.interp(Y,yy[k],sm(F[k,b]));sg=-1 if i==0 else 1
        out_=(lo if i==0 else hi);inn=(hi if i==0 else lo);out_=out_*(1-top)+sg*60*top;inn=np.where(Y<uy(890),sg*(-7+7.6*np.clip((Y-uy(858))/(uy(888)-uy(858)),0,1)),inn);c=(out_+inn)/2;r=np.abs(out_-inn)/2;d=(zb-zf)/2;cz=(zb+zf)/2;e=2.2
        q=((np.abs(X-c[None,:,None])/r[None,:,None])**e+(np.abs(ZZ-cz[None,:,None])/d[None,:,None])**e)**(1/e);q=(q-1)*np.minimum(r,d)[None,:,None];D=q if D is None else smin(D,q,3.)
    nz=np.clip((ZZ-30)/22,-1,1);wf=np.clip(-nz,0,1)+.02;wb=np.clip(nz,0,1)+.02
    D=D-1.7*(G(relief(bi,'front',9,44,.045),B(f_px)(P))*wf+G(relief(bi,'back',9,44,.04),B(b_px)(P))*wb)/(wf+wb)-.9*G(relief(bi,'left-side',9,44,.045),B(s_px)(P))*(np.abs(nz)<.7)
    hem=uy(1396)+(ZZ-uz(443))/(uz(575)-uz(443))*(uy(1437)-uy(1396));D=np.maximum(D,YY-hem);D=np.maximum(D,uy(668)-YY)
    inner=np.where(YY>hem-26,D+3.4,9.);D=np.maximum(D,-inner)                       # open cuffs over the shoes
    return outw(*mc(D,ax,h)),(yy,F,S)
def shoes(bi,h=.6):
    """one shoe per foot: side picture gives the height along the foot, front picture the width"""
    im=cv2.GaussianBlur(bi['left-side'],(0,0),2);m=(np.abs(im-228/255.).max(-1)>.05);zs=np.arange(uz(350),uz(578),.5);c=(OX+Z0+zs*K).astype(int);y0,y1=int(CY+DY+uy(1396)*K),int(CY+DY+uy(1495)*K);t=np.array([(np.argmax(m[y0:y1,x])+y0-CY-DY)/K if m[y0:y1,x].any() else np.nan for x in c]);b=np.array([(y1-1-np.argmax(m[y0:y1,x][::-1])-CY-DY)/K if m[y0:y1,x].any() else np.nan for x in c]);g=np.isfinite(t);zs,t,b=zs[g],t[g],b[g]
    ank=uy(1388);z_=(zs-zs[0])/(zs[-1]-zs[0]);t=np.where(z_>.40,np.interp(z_,[.40,.55,1.],[uy(1402),ank-4,ank-2]),t);t=gaussian_filter1d(t,2);bt=np.nanmax(b)
    w=np.interp(z_,[0,.02,.07,.16,.32,.5,.72,.9,.975,1],[2,10,17,22.3,24.2,21.5,18.6,18.2,13.5,4]);w=gaussian_filter1d(w,2)
    o=[]
    for s,cx,tw in((-1,ux(387),.10),(1,ux(637),-.10)):
        ax=[np.arange(-31,31.1,h),np.arange(ank-6,bt+3,h),np.arange(zs[0]-4,zs[-1]+5,h)];X,Y,Z=np.meshgrid(*[a.astype(np.float32) for a in ax],indexing='ij');W=np.interp(ax[2],zs,w,left=.5,right=.5)[None,None];T_=np.interp(ax[2],zs,t)[None,None]
        en=np.maximum(zs[0]-Z,Z-zs[-1]);ys=bt-11.5
        # sole: straight wall, a lip wider than the upper
        ds=np.maximum(np.maximum(np.abs(X)-(W+.9),en),np.maximum(ys-Y,Y-bt));ds=ds+.0
        u=np.clip((ys-Y)/(ys-T_).clip(3),0,1.4);Wu=(W-1.3)*np.sqrt(np.clip(1-(u*.86)**2.6,0.02,1));du=np.maximum(np.abs(X)-Wu,np.maximum(T_-Y,en+1.5));hi=np.clip((uy(1452)-Y)/22,0,1);du=np.maximum(du,np.maximum(np.abs(X)-(W-1.3-6.*hi),np.where(Z>zs[-1]-60,Z-(zs[-1]-2-9.5*hi),-9)));du=np.maximum(du,Y-ys-2)
        toe=np.where(Z<zs[0]+20,np.maximum(Y-(ys+2),(np.hypot(np.hypot(X/1.15,(Z-(zs[0]+21))),(Y-ys)*1.15)-20.5)),99);cap=np.maximum(toe-.6,T_-.5-Y);D=np.minimum(ds,np.minimum(du,np.maximum(cap,en+.5)))
        for i in range(5):                                           # laces
            zl=uz(396+i*13);yl=np.interp(zl,zs,t);D=np.minimum(D,np.maximum(np.hypot(Y-(yl+ (np.abs(X)/12)**2*3.2)+.2,Z-zl-(np.abs(X)*.25 if i%2 else -np.abs(X)*.25))-1.25,np.abs(X)-12))
        v,f=mc(D,ax,h,5);a_=tw;zc=uz(560);x_=v[:,0];zz=v[:,2]-zc;v=np.c_[cx+x_*np.cos(a_)+zz*np.sin(a_)*1+ -zz*0,v[:,1],zc-x_*np.sin(a_)+zz*np.cos(a_)];v[:,0]-=np.sin(a_)*(uz(400)-zc)*.6;o.append(outw(v,f))
    return o
def hands():
    import hand2 as hand
    o=[]
    for q in(-1,1):
        v,f,nl,rd=hand.place(q,np.array([q*150.5,uy(672),44.]),(q*.34,1,-.10),(-q*.42,.0,-1));c=np.array([q*150.5,uy(672),44.]);v=c+(v-c)*1.14;v[:,0]+=q*1.;v[:,2]-=8.;o.append([*outw(v,f),nl,rd])
    return o
def maps(bi):
    """jeans, shoes and skin paint: each picture with everything else filled from the nearest right pixel"""
    out={k:{} for k in('jean','shoe','skin')};yy,xx=np.mgrid[0:2840,0:1352].astype(np.float32);yy*=2;xx*=2
    for n in IM:
        off=DY if n=='left-side' else 0;im=cv2.resize(bi[n],(1352,2840),interpolation=cv2.INTER_AREA);b=cv2.GaussianBlur(im,(0,0),4);ch=b[...,0]-b[...,2];fg=np.abs(cv2.GaussianBlur(im,(0,0),1)-228/255.).max(-1)>.06;Yu=(yy-CY-off)/K;er=lambda m,k:cv2.erode(m.astype(np.uint8),np.ones((k,k)))>0
        skin=fg&(ch>.13)&(b[...,0]>.42)&(Yu>uy(660))&(Yu<uy(845));j=fg&(Yu>uy(884))&(Yu<uy(1442))&(ch<.052)
        if n=='front':op=pl(poly(OPEN),(xx-OX-CX)/K,Yu);j|=fg&(op>2)&(Yu>uy(694))&(Yu<uy(884))&(ch<.07)
        j=cv2.morphologyEx(j.astype(np.uint8),cv2.MORPH_OPEN,np.ones((9,9)));s=fg&(Yu>uy(1396))&~(cv2.dilate(j,np.ones((5,5)))>0)
        out['jean'][n]=(fill(im,er(j,7)),1);out['shoe'][n]=(fill(im,er(s,7)),1);out['skin'][n]=(fill(im,er(skin,5)),1)
    f=out['jean']['front'][0][1300:2000,350:520].reshape(-1,3).mean(0)
    for n in('left-side','back'):
        a=out['jean'][n][0][1300:2000,(500 if n=='left-side' else 350):(560 if n=='left-side' else 520)].reshape(-1,3).mean(0);g=f/a;print(n,'jean tint',g.round(2));out['jean'][n]=(out['jean'][n][0]*np.minimum(g,1.10),1)
    return out
def dark(C,X,N,dm):
    """nothing in the pictures sees it: inside of the coat, trouser legs"""
    d_,k=dm;s=np.zeros(len(X))
    for n,(d,px,_) in VIEW.items():
        a={'front':X[:,0],'back':-X[:,0],'left':X[:,2],'right':X[:,2]}[n];z=d_[n][np.clip((X[:,1]*k+100).round().astype(int),0,759),np.clip((a*k+380).round().astype(int),0,759)];s=np.maximum(s,np.clip(N@d,0,1)*np.exp(-np.clip(-(X@d)-z-2.5,0,None)*.5))
    y=np.clip(X[:,1],YU[0],YU[-1]);cz=(zf_(y)+zb_(y))/2;R_=np.c_[X[:,0]*.45,0*y,X[:,2]-cz];R_/=np.linalg.norm(R_,axis=1,keepdims=True).clip(1e-6);out=((N*R_).sum(1)>.0)&(np.abs(X[:,0])<hw_(y)+6)&(X[:,1]>95);s=np.where(out,1,s)
    w=(1-np.clip(s*4,0,1))[:,None];return C*(1-w)+np.array([.20,.165,.145])*w
if __name__=='__main__':
    t0=time.time();st=sys.argv[1];bi=bodyimgs()
    if st=='coat':
        c,te=build(.9,uy(884),bi);pickle.dump([outw(*c),outw(*te)],open('b_coat.pkl','wb'))
    if st=='legs':
        L,(yy,F,S)=legs(bi);sh=shoes(bi);pickle.dump([L]+sh,open('b_legs.pkl','wb'));print('leg width',np.nanmean(F[50:200],0).round(1),'side',S[100].round(1))
    if st=='hands':pickle.dump(hands(),open('b_hands.pkl','wb'))
    print(st,round(time.time()-t0))

    if st=='join':
        co=pickle.load(open('b_coat.pkl','rb'));l=pickle.load(open('b_legs.pkl','rb'));h=pickle.load(open('b_hands.pkl','rb'));P,C=pickle.load(open('head.pkl','rb'));cl=outw(*collar());bd=outw(*band())
        S=[('coat',co[0]),('tee',co[1]),('collar',cl),('band',bd),('jean',l[0]),('shoe',l[1]),('shoe',l[2]),('hand',h[0][:3]),('hand',h[1][:3])]
        dm=bodydepth([(x[0],x[1]) for x in P]+[(x[0],x[1]) for _,x in S]);J,Tm=clothmaps(bi);M=maps(bi);Cs=[]
        for i,(n,x) in enumerate(S):
            v,f,N=x
            if n in('coat','collar'):c=paintb(v,N,dm,J,p=3. if n=='coat' else 2.);c=dark(c,v,N,dm)
            elif n in('tee','band'):c=paintb(v,N,dm,Tm,('front',))
            elif n=='jean':c=paintb(v,N,dm,M['jean'],p=3.)
            elif n=='shoe':c=paintb(v,N,dm,M['shoe'],p=2.)
            else:c=paintb(v,N,dm,M['skin'],p=2.5)
            Cs.append(c)
        pickle.dump((P,C,S,Cs),open('full.pkl','wb'));Image.fromarray((np.hstack([M[q][n][0] for q in M for n in IM])*255).clip(0,255).astype(np.uint8)).resize((2000,467)).save('m.png');print('join',round(time.time()-t0))

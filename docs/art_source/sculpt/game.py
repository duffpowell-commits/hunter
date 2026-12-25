"""python3 game.py body|head|play  -> /home/user/work/drop/out/cain*.glb  (cut, unwrap, bake paint + normals + shade, 65-bone weights, Cain's own bone lengths)"""
import sys,os,json,time;sys.path[:0]=['/home/user/work/drop','/home/user/work/cast']
from body import *
import hand2 as H2,fast_simplification as fs,xatlas,glb,skel2 as SK,importlib.util
from scipy.spatial import cKDTree;from scipy import ndimage,sparse
sp_=importlib.util.spec_from_file_location('fitm','/home/user/work/drop/fit.py');
s_=.0025635;YF=uy(1488.5);ZM=36.
M=lambda X:np.stack([X[...,0]*s_,(YF-X[...,1])*s_,(ZM-X[...,2])*s_],-1)
D3=lambda N:N*np.array([1.,-1.,-1.])
nz=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-12)
def joints():
    J=dict(pelvis=(0,uy(712),32),spine_01=(0,uy(610),30),spine_02=(0,uy(500),32),spine_03=(0,uy(385),37),neck_01=(0,60,45),Head=(0,24,38),clavicle_l=(8,88,36),upperarm_l=(70,101,50),lowerarm_l=(109,uy(504),56),hand_l=(151.5,uy(676),36.5),thigh_l=(37,uy(755),33),calf_l=(49,uy(1105),38),foot_l=(59,uy(1412),54),ball_l=(62.5,uy(1468),2),ball_leaf_l=(63,uy(1470),-30))
    a=np.array([.34,1,-.10]);a/=np.linalg.norm(a);b=np.array([-.42,0,-1.]);b-=b@a*a;b/=np.linalg.norm(b);c=np.array([1,0,0.]);c-=c@a*a;c-=c@b*b;c/=np.linalg.norm(c);w=np.array([150.5,uy(672),44.])
    pl=lambda p:w+(p[0]*a+p[1]*b+p[2]*c)*1.14+np.array([1.,0,-8.])
    for n,F in zip(('index','middle','ring','pinky'),H2.FING):
        for i,p in enumerate(H2.chain(*F[:5])):J[f'{n}_0{i+1}{"_leaf" if i==3 else ""}_l']=pl(p)
    for i,p in enumerate(((4,8.5,-2.6),(18.5,16.,-6.5),(31.,19.5,-8.6),(42.,20.5,-10.6))):J[f'thumb_0{i+1}{"_leaf" if i==3 else ""}_l']=pl(p)
    J={k:M(np.array(v,float)) for k,v in J.items()}
    for k in list(J):
        if k.endswith('_l'):J[k[:-2]+'_r']=J[k]*[-1,1,1]
    J['root']=np.zeros(3);return J
def bindpose():
    J=joints();O=SK.apose(60);N=O.copy();ch={};nm=SK.names;prefer={'pelvis':'spine_01','spine_03':'neck_01','hand_l':'middle_01_l','hand_r':'middle_01_r','root':None}
    for i in range(65):
        if SK.PAR[i]>=0:ch.setdefault(SK.PAR[i],[]).append(i)
    miss=[n for n in nm if n not in J];assert not miss,miss
    for i,n in enumerate(nm):
        N[i][:3,3]=J[n];c=prefer.get(n,'');c=nm.index(c) if c else (ch[i][0] if i in ch and c=='' else None)
        if n in('root','pelvis'):continue
        if n.startswith(('foot','ball')):N[i][:3,:3]=SK.REST[i][:3,:3];continue
        if c is None:N[i][:3,:3]=(N[SK.PAR[i]][:3,:3]@np.linalg.inv(O[SK.PAR[i]][:3,:3]))@O[i][:3,:3];continue
        a=nz(O[c][:3,3]-O[i][:3,3]);b=nz(J[nm[c]]-J[n]);v=np.cross(a,b);w=a@b;K_=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]);N[i][:3,:3]=(np.eye(3)+K_+K_@K_/(1+w))@O[i][:3,:3]
    off={}
    for i,n in enumerate(nm):
        if SK.PAR[i]>=0:p=N[SK.PAR[i]];off[n]=np.linalg.inv(p[:3,:3])@(N[i][:3,3]-p[:3,3])
    return N,off,J
OK={'coat':('spine','clavicle','upperarm','lowerarm','pelvis','thigh'),'tee':('spine','pelvis'),'collar':('spine_03','neck'),'band':('spine_03','neck'),'jean':('pelvis','spine_01','thigh','calf'),'shoe':('foot','ball'),'hand':('hand','index','middle','ring','pinky','thumb','lowerarm'),'skin':('Head',),'hair':('Head',),'ear':('Head',),'neck':('Head','neck','spine_03')}
def seg(P,a,b):v=b-a;t=np.clip(((P-a)@v)/max(v@v,1e-9),0,1);return np.linalg.norm(P-a-t[:,None]*v,axis=1)
def weights(kind,V,F,N,J):
    nm=SK.names;W=np.zeros((len(V),65));R=dict(spine_01=.10,spine_02=.10,spine_03=.12,pelvis=.10,clavicle=.05,upperarm=.055,lowerarm=.045,thigh=.09,calf=.07,neck_01=.05,Head=.07);nxt={'pelvis':'spine_01','spine_01':'spine_02','spine_02':'spine_03','spine_03':'neck_01','neck_01':'Head'}
    for i,n in enumerate(nm):
        if n=='root' or 'leaf' in n and kind!='hand' or not n.startswith(OK[kind]) or 'leaf' in n:continue
        if n=='Head':b=J[n]+[0,.15,0]
        elif n in nxt:b=J[nxt[n]]
        elif n.startswith('hand'):b=J['middle_01'+n[4:]]*.75+J[n]*.25
        else:
            c=[k for k in range(65) if SK.PAR[k]==i];b=J[nm[c[0]]] if c else J[n]+[0,0,.05]
        if n.startswith('clavicle'):b=J['upperarm'+n[8:]]*.75+J[n]*.25
        d=seg(V,J[n],b)-next((r for k,r in R.items() if n.startswith(k)),.008);sg=1 if n.endswith('_l') else -1 if n.endswith('_r') else 0
        if sg:d=d+np.clip(-V[:,0]*sg,0,None)*4
        W[:,i]=1/np.clip(d,.003,None)**(4. if kind=='hand' else 3.2)
    if kind=='coat':
        y=V[:,1];py=J['pelvis'][1];arm=np.clip((np.abs(V[:,0])-(.215+.0*y))/.03,0,1);k=np.clip((py+.05-y)/.10,0,1)*(1-arm);t=np.clip((py-.02-y)/.24,0,1)*.94;l=np.clip(V[:,0]/.12*.5+.5,0,1);Q=np.zeros_like(W);Q[:,SK.IX['pelvis']]=1-t;Q[:,SK.IX['thigh_l']]=t*l;Q[:,SK.IX['thigh_r']]=t*(1-l)
        for n in('thigh_l','thigh_r'):W[:,SK.IX[n]]=0
        W/=W.sum(1,keepdims=True);W=W*(1-k[:,None])+Q*k[:,None]
    W/=W.sum(1,keepdims=True)
    q,inv=np.unique(np.round(V,4),axis=0,return_inverse=True);inv=inv.ravel();f=inv[F];n=len(q);e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);A=sparse.coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr();A.data[:]=1;A=sparse.diags(1/np.asarray(A.sum(1)).ravel().clip(1))@A;w=np.zeros((n,65));w[inv]=W
    for _ in range(2 if kind=='hand' else 6):w=.5*w+.5*(A@w)
    return w[inv]
def smoothN(V,F):
    q,inv=np.unique(np.round(V,5),axis=0,return_inverse=True);inv=inv.ravel();c=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);n=np.zeros_like(q)
    for k in range(3):np.add.at(n,inv[F[:,k]],c)
    return nz(n)[inv]
def tangents(V,N,uv,F):
    e1=V[F[:,1]]-V[F[:,0]];e2=V[F[:,2]]-V[F[:,0]];d1=uv[F[:,1]]-uv[F[:,0]];d2=uv[F[:,2]]-uv[F[:,0]];r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1];r=np.where(np.abs(r)<1e-14,1e-14,r)[:,None];T=(e1*d2[:,1:]-e2*d1[:,1:])/r;Bt=(e2*d1[:,:1]-e1*d2[:,:1])/r;t=np.zeros_like(V);b=np.zeros_like(V)
    for k in range(3):np.add.at(t,F[:,k],nz(T));np.add.at(b,F[:,k],nz(Bt))
    t=nz(t-N*(t*N).sum(1,keepdims=True)+1e-9);return t,np.where((np.cross(N,t)*b).sum(1)<0,-1.,1.)
def rays(V,F):
    from embreex import rtcore_scene as rs;from embreex.mesh_construction import TriangleMesh
    sc=rs.EmbreeScene();TriangleMesh(sc,V[F].astype('f4'));return lambda P,D,dist:np.asarray(sc.run(P.astype('f4'),D.astype('f4'),dists=np.full(len(P),dist,'f4'),query='OCCLUDED'))!=-1
def stretch(v,kind):
    """keep triangles where the eye looks: eyes, nose, mouth"""
    q=v.copy()
    if kind=='skin':
        for c,r,g in(((-11,-9,4),6,1.5),((11,-9,4),6,1.5),((0,10.5,2),8,1.2),((0,2,-3),7,1.0)):d=v-np.array(c,float);q+=d*(g*np.exp(-(np.linalg.norm(d,axis=1)/r)**2))[:,None]
    return q
def cut(v,f,n,kind):
    u,i=np.unique(np.round(v,3),axis=0,return_inverse=True);f=i.ravel()[f];f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])];v=u.astype(float)
    if len(f)<=n:return v,f
    q=stretch(v,kind);V,F=fs.simplify(q.astype('f4'),f.astype('i4'),target_reduction=1-n/len(f),agg=4)
    if len(F)>n*1.1:V,F=fs.simplify(q.astype('f4'),f.astype('i4'),target_reduction=1-n/len(f),agg=8)
    if kind=='skin':d,i=cKDTree(q).query(V,k=4);k=1/np.maximum(d,1e-6)**2;V=(v[i]*k[...,None]).sum(1)/k.sum(1)[:,None]
    return np.asarray(V,float),np.asarray(F,np.int64)
def calm(v,f,it,a=.5,b=-.53):
    q,inv=np.unique(np.round(v,3),axis=0,return_inverse=True);inv=inv.ravel();g=inv[f];n=len(q);e=np.vstack([g[:,[0,1]],g[:,[1,2]],g[:,[2,0]]]);A=sparse.coo_matrix((np.ones(len(e)*2,'f4'),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr();A.data[:]=1;A=sparse.diags(1/np.asarray(A.sum(1)).ravel().clip(1))@A;q=q.astype('f4')
    for i in range(it):
        for k in(a,b):q=q+k*(A@q-q)
    return q[inv].astype(float)
def hairpaint(v,c):
    L=c.mean(1);sat=c[:,0]-c[:,2];bad=(sat<.055)&(L>.30)|(L>.60);t=cKDTree(v[~bad][::3]);d,i=t.query(v[bad],k=12,workers=-1);c=c.copy();c[bad]=c[~bad][::3][i].mean(1);print('hair paint fixed',round(bad.mean(),3));return c
def locks(v,N,c):
    """where all three pictures only graze the hair, borrow curls from the middle of the back and side pictures"""
    hi,_=tint();cf=np.zeros(len(v));W=cf+1e-6;al=np.zeros((len(v),3));Wa=cf+1e-6;s_=np.array([.62,.5,.62])
    for n,(d,px,_) in VIEW.items():
        i={'front':'front','back':'back'}.get(n,'left-side');dt=cv2.distanceTransform(hairmask(i),cv2.DIST_L2,5)/K;w=np.clip(N@d,0,1)**2;x,y=px(v);e=map_coordinates(dt,[y,x],order=1,mode='nearest');cf+=w*np.clip((e-1.)/4.,0,1);W+=w
        if n!='front':ce=np.array([0,-24.,50.]);x,y=px(ce+(v-ce)*s_);w=np.clip(N@d,0,1)+.02;al+=samp(hi[i],x,y)*w[:,None];Wa+=w
    cf=(cf/W)[:,None];cf=np.clip(cf*1.5-.1,0,1);al/=Wa[:,None];print('hair borrowed',round(float((cf<.5).mean()),2),al.mean(0).round(2),c.mean(0).round(2));al*=c.mean(0)/al.mean(0);return c*cf+al*(1-cf)
def parts():
    P,C,S,Cs=pickle.load(open('full.pkl','rb'));C[4]=locks(P[4][0],P[4][2],hairpaint(P[4][0],C[4]));K_=['skin','neck','ear','ear','hair'];return [(K_[i],*P[i][:3],C[i]) for i in range(5)]+[(n,*x[:3],c) for (n,x),c in zip(S,Cs)]
BUD=dict(body=dict(coat=6700,tee=650,collar=1000,band=300,jean=2700,shoe=850,hand=1450),head=dict(skin=4500,neck=500,ear=420,hair=12800),play=dict(coat=2220,tee=200,collar=380,band=140,jean=1000,shoe=330,hand=620,skin=1300,neck=130,ear=110,hair=2500))
SCALE=dict(skin=1.9,ear=1.3,hair=1.0,neck=1.0,hand=1.35,collar=1.15)
HC=40
if __name__=='__main__':
    t0=time.time();job=sys.argv[1];res=1024 if job=='play' else 2048;bud=BUD[job];A=parts();lg=lambda *a:print(*a,round(time.time()-t0),flush=True)
    # cheap solid for hiding and shading tests
    lo=[cut(v,f,14000 if k in('hair','coat') else 5000,k) for k,v,f,N,c in A];lv=np.vstack([v for v,_ in lo]);o=np.cumsum([0]+[len(v) for v,_ in lo]);lf=np.vstack([f+a for (_,f),a in zip(lo,o)]);hit=rays(lv,lf);lg('solid',len(lf))
    G=[];rg=np.random.default_rng(3);at=xatlas.Atlas()
    for (k,v,f,N,c) in A:
        if k not in bud:continue
        tgt=bud[k];w,g=cut(calm(v,f,HC) if k=='hair' else v,f,int(tgt*(1.0 if k not in('skin','tee','hair','coat','jean') else 1.35 if k!='hair' else 1.1)),k)
        # nothing can ever see it: drop (one ring of margin)
        n=nz(np.cross(w[g[:,1]]-w[g[:,0]],w[g[:,2]]-w[g[:,0]]));n=n*np.sign((n*N[cKDTree(v).query(w[g].mean(1))[1]]).sum(1))[:,None];see=np.zeros(len(g),bool)
        for _ in range(70):b=rg.dirichlet((1.2,)*3,len(g));p=(w[g]*b[...,None]).sum(1)+n*1.3;d=nz(nz(rg.normal(size=p.shape))+n*1.02);see|=~hit(p,d,400.)
        vk=np.zeros(len(w),bool);vk[g[see]]=1;keep=vk[g].any(1)|(k in('band','tee'));g=g[keep];u,i=np.unique(g,return_inverse=True);w=w[u];g=i.reshape(-1,3)
        if len(g)>tgt:w,g=cut(w,g,tgt,k)
        x=M(w);sn=smoothN(x,g);ref=D3(N)[cKDTree(v).query(w)[1]]
        if (sn*ref).sum()<0:g=g[:,::-1];sn=-sn
        G.append((k,w,g,sn,(v,N,c)));at.add_mesh((x*SCALE.get(k,1.)).astype('f4'),g.astype('u4'),sn.astype('f4'));lg(k,len(g))
    po=xatlas.PackOptions();po.resolution=res;po.padding=3 if res>1500 else 2;po.bruteForce=False;co=xatlas.ChartOptions();co.max_iterations=2;at.generate(co,po);lg('uv',at.width,at.height,at.chart_count)
    V=[];Nn=[];U=[];F=[];KI=[];SR=[];o=0;asp=max(at.width,at.height)
    for i,(k,w,g,sn,src) in enumerate(G):
        vm,ix,uv=at[i];uv=uv*np.array([at.width,at.height])/asp;V.append(w[vm]);Nn.append(sn[vm]);U.append(uv);F.append(ix.astype(np.int64)+o);KI.append(np.full(len(ix),i));o+=len(vm)
    V=np.vstack(V);Nn=np.vstack(Nn);U=np.vstack(U);F=np.vstack(F);KI=np.concatenate(KI);X=M(V);T,tw=tangents(X,Nn,U,F)
    buf=np.zeros((res,res,11));tri=-np.ones((res,res));z,b=raster(np.c_[U*res-.5,np.zeros(len(U))][F].reshape(-1,3),np.c_[V,Nn,T,tw][F].reshape(-1,10),np.arange(len(F)*3).reshape(-1,3),res,res);_,ti=raster(np.c_[U*res-.5,np.zeros(len(U))][F].reshape(-1,3),np.repeat(KI,3)[:,None].astype(float),np.arange(len(F)*3).reshape(-1,3),res,res);on=z<1e8;ys,xs=np.where(on);pt=b[on];pk=np.round(ti[on][:,0]).astype(int);lg('texels',len(pt),round(on.mean(),2))
    bi=bodyimgs();dm=bodydepth([(a[1],a[2]) for a in A]);Jm,Tm=clothmaps(bi);MM=maps(bi) if job!='head' else None
    col=np.zeros((len(pt),3));hn=np.zeros((len(pt),3));mat=np.zeros((len(pt),2));P_=pt[:,:3]
    for i,(k,w,g,sn,(v,N,c)) in enumerate(G):
        s=np.where(pk==i)[0];q=P_[s];ln=pt[s,3:6]*[1,-1,-1];kd=cKDTree(v);d,j=kd.query(q,k=6,workers=-1)
        # surfaces are thin: only trust neighbours that face the same way
        al=(N[j]*ln[:,None]).sum(-1);wt=np.exp(-(d/ (.55 if k in('skin','hair','ear') else 1.1))**2)*np.clip(al+.15,0,1)+1e-9/(1+d);wt/=wt.sum(1,keepdims=True);nn=nz((N[j]*wt[...,None]).sum(1));qq=(v[j]*wt[...,None]).sum(1);cc=(c[j]*wt[...,None]).sum(1);X_=q-nn*((q-qq)*nn).sum(1,keepdims=True)
        if k in('coat','collar'):cc=dark(paintb(X_,nn,dm,Jm,p=3. if k=='coat' else 2.),X_,nn,dm)
        
        if k=='coat':
            fl=np.maximum(*[pl(poly(p),X_[:,0],X_[:,1]) for p in FLAP]);u=np.clip((fl+5)/4,0,1)*np.clip((-nn[:,2]-.02)/.15,0,1)*(X_[:,2]<40);cc=cc*(1-u[:,None])+paintb(X_,nn,dm,Jm,('front',))*u[:,None]
        elif k in('tee','band'):cc=paintb(X_,nn,dm,Tm,('front',))
        elif k=='jean':cc=paintb(X_,nn,dm,MM['jean'],p=3.)
        elif k=='shoe':cc=paintb(X_,nn,dm,MM['shoe'],p=2.)
        elif k=='hand':cc=paintb(X_,nn,dm,MM['skin'],p=2.5)
        cc=cc*np.array([.91,.99,1.02]) if k=='hair' else cc;col[s]=cc;hn[s]=nn;sk=k in('skin','neck','ear','hand');rough=dict(coat=.66,collar=.66,shoe=.78,hair=.74).get(k,.9 if not sk else .66);bl=np.full(len(s),1. if sk else .76 if k=='hair' else 0.)
        if k=='skin':
            fc=face_ctrl()
            for r in EYE:
                e=fc[r];ce=e.mean(0);dd=np.hypot((q[:,0]-ce[0])/(np.ptp(e[:,0])/2),(q[:,1]-ce[1])/(np.ptp(e[:,1])/2));bl=np.where((dd<.95)&(q[:,2]<20),.5,bl)
        mat[s]=np.c_[np.full(len(s),rough),bl]
    lg('paint');n3=D3(hn);ao=np.zeros(len(pt));sub=np.arange(len(pt)) if res<1500 else np.arange(0,len(pt),3)
    for _ in range(28):d=nz(nz(rg.normal(size=(len(sub),3)))+hn[sub]*1.02);ao[sub]+=~hit(P_[sub]+hn[sub]*2.2,d,70.)
    if len(sub)<len(pt):_,j=cKDTree(P_[sub]).query(P_,k=4,workers=-1);ao=ao[sub][j].mean(1)
    ao=np.clip(ao/28*1.18,0,1);ao=np.where(np.isin(pk,[i for i,g_ in enumerate(G) if g_[0] in('band','tee')]),np.maximum(ao,.6),ao);col=col*(.62+.38*ao[:,None]**.8);lg('shade')
    ln=nz(pt[:,3:6]);t=nz(pt[:,6:9]-ln*(pt[:,6:9]*ln).sum(1,keepdims=True));bt=np.cross(ln,t)*np.sign(pt[:,9:10]);tn=np.stack([(n3*t).sum(1),(n3*bt).sum(1),np.maximum((n3*ln).sum(1),.3)],1);tn=nz(tn)
    ii=ndimage.distance_transform_edt(~on,return_distances=False,return_indices=True)
    def tex(x,sz):a=np.zeros((res,res,3));a[on]=x;a=a[ii[0],ii[1]];return Image.fromarray((a.clip(0,1)*255+.5).astype(np.uint8)).resize((sz,sz),Image.LANCZOS)
    N65,off,J=bindpose();W=np.zeros((len(V),65));vi=np.zeros(len(V),int);vi[F]=KI[:,None]
    ij=np.isin(vi,[i for i,g_ in enumerate(G) if g_[0]=='jean']);t_=np.clip((uy(876)+14-V[:,1])/26,0,1)*ij;t_=t_*t_*(3-2*t_);X=X-Nn*np.array([1,0,1.])*(8.*s_*t_)[:,None]
    ib_=np.isin(vi,[i for i,g_ in enumerate(G) if g_[0]=='band']);X=X.copy();X[:,0]*=1+.085*np.clip(np.abs(V[:,0])/20,0,1)*ib_
    for i,(k,*_) in enumerate(G):
        s=np.where(vi==i)[0];m=-np.ones(len(V),int);m[s]=np.arange(len(s));W[s]=weights(k,X[s],m[F[KI==i]],N65,J)
    oi=np.argsort(-W,1)[:,:4];ww=np.take_along_axis(W,oi,1);ww/=ww.sum(1,keepdims=True)
    src=open('/home/user/work/drop/fit.py').read();a=src.index("def write(");e=src.index("src_coat={}");ns=dict(np=np,json=json,struct=__import__('struct'),io=__import__('io'),S=SK);exec(src[a:e],ns)
    for n,q in off.items():
        nd=SK.j['nodes'][SK.sk[SK.IX[n]]];nd.pop('matrix',None) if 'matrix' in nd else None;nd['translation']=[float(x) for x in q]
    nm={'body':'cain','head':'cain_head','play':'cain_play'}[job];os.makedirs('/home/user/work/drop/out',exist_ok=True);p='/home/user/work/drop/out/'+nm+'.glb'
    ns['write'](p,nm,X,Nn,T,tw,U,F,oi,ww,tex(col,res),tex(tn*.5+.5,res if res<1500 else 1024 if job=='body' else 2048),tex(np.c_[ao,mat],res//2),N65)
    json.dump({n:[float(x) for x in q] for n,q in off.items()},open('/home/user/work/drop/out/bones.json','w'));lg(nm,len(F),'triangles',len(V),'points',round(os.path.getsize(p)/1e6,2),'MB')

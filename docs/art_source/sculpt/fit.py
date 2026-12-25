"""python3 fit.py in.glb out_name [--joints j.json]  ->  out/<name>.glb (30k, 2048) and out/<name>_play.glb (10k, 1024), on the game's 65 bones"""
import sys,os,json,struct,io,time,numpy as np,cv2;import mesh,check,skel2 as S,fast_simplification as fs,xatlas,trimesh
from scipy.spatial import cKDTree;from scipy import ndimage,sparse
from PIL import Image
nz=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-12)
# joints read off Duff's front and side pictures (metres, his left = +x)
J0=dict(pelvis=(0,.95,-.02),spine_01=(0,1.07,0),spine_02=(0,1.19,0),spine_03=(0,1.33,-.01),neck_01=(0,1.545,-.02),Head=(0,1.625,.005),clavicle_l=(.02,1.50,.03),upperarm_l=(.185,1.495,-.035),lowerarm_l=(.318,1.262,-.045),hand_l=(.388,1.02,-.01),thigh_l=(.085,.93,0),calf_l=(.122,.50,.0),foot_l=(.142,.10,-.04),ball_l=(.150,.02,.09))
def bind(J,down):
    O=S.apose(down);n=S.names;P={k:np.array(v,float) for k,v in J.items()}
    for k in list(P):
        if k.endswith('_l'):P[k[:-2]+'_r']=P[k]*[-1,1,1]
    N=O.copy();
    for i,b in enumerate(n):
        if b in P:N[i][:3,3]=P[b]
        elif S.PAR[i]>=0:N[i][:3,3]=N[S.PAR[i]][:3,3]+(O[i][:3,3]-O[S.PAR[i]][:3,3])
    return N
def seg(P,a,b):
    v=b-a;t=np.clip(((P-a)@v)/max(v@v,1e-9),0,1);return np.linalg.norm(P-a-t[:,None]*v,axis=1)
def weights(V,F,N,coat=None):
    j={n:N[i][:3,3] for i,n in enumerate(S.names)};up=np.array([0,1.,0]);W=np.zeros((len(V),65));D={}
    D['pelvis']=seg(V,j['pelvis'],j['spine_01'])-.09
    for a,b,r in(('spine_01','spine_02',.09),('spine_02','spine_03',.10),('spine_03','neck_01',.11),('neck_01','Head',.04)):D[a]=seg(V,j[a],j[b])-r
    D['Head']=seg(V,j['Head']+up*.03,j['Head']+up*.17)-.07
    for s in('_l','_r'):
        D['clavicle'+s]=seg(V,j['clavicle'+s],j['upperarm'+s]*.8+j['clavicle'+s]*.2)-.03
        h=j['hand'+s]+nz(j['hand'+s]-j['lowerarm'+s])*.17
        for a,b,r in(('upperarm',j['lowerarm'+s],.05),('lowerarm',j['hand'+s],.04),('hand',h,.03)):D[a+s]=seg(V,j[a+s],b)-r
        for a,b,r in(('thigh',j['calf'+s],.08),('calf',j['foot'+s],.06),('foot',j['ball'+s],.03),('ball',j['ball'+s]+np.array([0,0,.09]),.03)):D[a+s]=seg(V,j[a+s],b)-r
    # left stays left, arms stay out of the body
    for n,d in D.items():
        sg=1 if n.endswith('_l') else -1 if n.endswith('_r') else 0
        if sg:d=d+np.clip(-V[:,0]*sg,0,None)*(6 if 'thigh' in n or 'calf' in n or 'foot' in n or 'ball' in n else 3)
        W[:,S.IX[n]]=1/np.clip(d,.004,None)**3.2
    # skirt of the coat follows the hips first, the thighs second
    if coat is not None:
        k=coat[:,None];sk=np.zeros_like(W);y=V[:,1];t=np.clip((j['pelvis'][1]+.02-y)/.30,0,1)*.62;l=np.clip(V[:,0]/.10*.5+.5,0,1)
        sk[:,S.IX['pelvis']]=1-t;sk[:,S.IX['thigh_l']]=t*l;sk[:,S.IX['thigh_r']]=t*(1-l);W=W/W.sum(1,keepdims=True)*(1-k)+sk*k
    W/=W.sum(1,keepdims=True)
    # even them out along the surface (welded, so seams don't split)
    q,inv=np.unique(np.round(V,4),axis=0,return_inverse=True);inv=inv.ravel();f=inv[F];n=len(q);e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);A=sparse.coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr();A.data[:]=1;A=sparse.diags(1/np.asarray(A.sum(1)).ravel().clip(1))@A
    w=np.zeros((n,65));w[inv]=W
    for _ in range(10):w=.5*w+.5*(A@w)
    W=w[inv];o=np.argsort(-W,1)[:,:4];x=np.take_along_axis(W,o,1);return o,x/x.sum(1,keepdims=True)
def coatmask(m,V,F,yp=.95):
    """1 on the coat's skirt: brown leather below the belt, outside the jeans"""
    c=mesh.colour(m,np.arange(len(F)),np.full((len(F),3),1/3.));cv=np.zeros((len(V),3));n=np.zeros(len(V))
    for k in range(3):np.add.at(cv,F[:,k],c);np.add.at(n,F[:,k],1)
    cv/=n[:,None].clip(1);r=np.clip((cv[:,0]-cv[:,2]-.055)/.035,0,1);return r*np.clip((yp+.06-V[:,1])/.10,0,1)*np.clip((V[:,1]-.50)/.05,0,1)*(np.abs(V[:,0])<.30)
def tangents(V,N,uv,F):
    e1=V[F[:,1]]-V[F[:,0]];e2=V[F[:,2]]-V[F[:,0]];d1=uv[F[:,1]]-uv[F[:,0]];d2=uv[F[:,2]]-uv[F[:,0]];r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1];r=np.where(np.abs(r)<1e-14,1e-14,r)[:,None];T=(e1*d2[:,1:]-e2*d1[:,1:])/r;Bt=(e2*d1[:,:1]-e1*d2[:,:1])/r;t=np.zeros_like(V);b=np.zeros_like(V)
    for k in range(3):np.add.at(t,F[:,k],nz(T));np.add.at(b,F[:,k],nz(Bt))
    t=nz(t-N*(t*N).sum(1,keepdims=True)+1e-9);w=np.where((np.cross(N,t)*b).sum(1)<0,-1.,1.);return t,w
def smoothN(V,F):
    q,inv=np.unique(np.round(V,5),axis=0,return_inverse=True);inv=inv.ravel();c=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);n=np.zeros_like(q)
    for k in range(3):np.add.at(n,inv[F[:,k]],c)
    return nz(n)[inv]
def build(m,V,F0,name,tris,res,N65,src):
    q,inv=np.unique(np.round(V,5),axis=0,return_inverse=True);f=inv.ravel()[F0];f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])]
    v,f=fs.simplify(q.astype('f4'),f.astype('i4'),target_reduction=max(0,1-tris/len(f)),agg=4) if len(f)>tris else (q,f)
    v=v.astype(float);f=f.astype(np.int64);n=smoothN(v,f);vm,ix,uv=xatlas.parametrize(v.astype('f4'),f.astype('u4'),n.astype('f4'));v=v[vm];n=n[vm];f=ix.astype(np.int64)
    T,w=tangents(v,n,uv,f);from rast import raster
    P=np.c_[uv*res-.5,np.zeros(len(uv))];z,o=raster(P,np.c_[v,n,T,w],f,res,res);on=z<1e8;p=o[on];nn=nz(p[:,3:6])
    pts,col,sn,orm=src;d,i=cKDTree(np.c_[pts,sn*.02]).query(np.c_[p[:,:3],nn*.02],k=3,workers=-1);k=1/np.maximum(d,1e-4)**2;k/=k.sum(1,keepdims=True)
    C=(col[i]*k[...,None]).sum(1);R=(orm[i]*k[...,None]).sum(1);sN=nz((sn[i]*k[...,None]).sum(1));t=nz(p[:,6:9]-nn*(p[:,6:9]*nn).sum(1,keepdims=True));b=np.cross(nn,t)*np.sign(p[:,9:10]);tn=np.stack([(sN*t).sum(1),(sN*b).sum(1),np.maximum((sN*nn).sum(1),.25)],1);tn=nz(tn)
    ii=ndimage.distance_transform_edt(~on,return_distances=False,return_indices=True)
    def tex(x,sz):a=np.zeros((res,res,3));a[on]=x;a=a[ii[0],ii[1]];return Image.fromarray((a.clip(0,1)*255+.5).astype(np.uint8)).resize((sz,sz),Image.LANCZOS)
    g,x=weights(v,f,N65,None);cm=np.zeros(len(v));kd,ki=src_coat['t'].query(v);cm=src_coat['c'][ki];g,x=weights(v,f,N65,cm)
    write(f'out/{name}.glb',name,v,n,T,w,uv,f,g,x,tex(C,res),tex(tn*.5+.5,res//2),tex(R,res//2),N65);print(name,len(f),'triangles',len(v),'points',res,'texture',round(os.path.getsize(f'out/{name}.glb')/1e6,2),'MB')
def write(path,name,V,N,T,w,uv,F,o,ww,col,nm,orm,bind_):
    src=S.j;bf=bytearray();bv=[];ac=[]
    def pad():
        while len(bf)%4:bf.append(0)
    def add(x,ct,ty,target=None,mm=False):
        pad();d=x.tobytes();bv.append(dict(buffer=0,byteOffset=len(bf),byteLength=len(d),**({'target':target} if target else {})));bf.extend(d);a=dict(bufferView=len(bv)-1,componentType=ct,count=len(x),type=ty)
        if mm:a.update(min=x.min(0).tolist(),max=x.max(0).tolist())
        ac.append(a);return len(ac)-1
    f4=lambda x:np.ascontiguousarray(x).astype('<f4');at=dict(POSITION=add(f4(V),5126,'VEC3',34962,True),NORMAL=add(f4(N),5126,'VEC3',34962),TANGENT=add(f4(np.c_[T,w]),5126,'VEC4',34962),TEXCOORD_0=add(f4(uv),5126,'VEC2',34962),JOINTS_0=add(o.astype('u1'),5121,'VEC4',34962),WEIGHTS_0=add(f4(ww),5126,'VEC4',34962));idx=add(F.astype('<u4').reshape(-1),5125,'SCALAR',34963);ib=add(f4(np.linalg.inv(bind_).transpose(0,2,1).reshape(-1,16)),5126,'MAT4');ims=[]
    for k,im in enumerate((col,nm,orm)):
        b=io.BytesIO();im.save(b,'PNG' if k==1 else 'JPEG',**({} if k==1 else dict(quality=93,subsampling=0)));pad();bv.append(dict(buffer=0,byteOffset=len(bf),byteLength=len(b.getvalue())));bf.extend(b.getvalue());ims.append(dict(bufferView=len(bv)-1,mimeType='image/png' if k==1 else 'image/jpeg'))
    nodes=[dict(name='Armature',children=[1,66])]
    for k in range(65):
        s=src['nodes'][S.sk[k]];n={q:s[q] for q in('name','translation','rotation','scale','matrix') if q in s};ch=[1+q for q in range(65) if S.PAR[q]==k]
        if ch:n['children']=ch
        nodes.append(n)
    nodes.append(dict(name=name,mesh=0,skin=0));pad()
    G=dict(asset=dict(version='2.0',generator='hunter fit'),scene=0,scenes=[dict(nodes=[0])],nodes=nodes,meshes=[dict(name=name,primitives=[dict(attributes=at,indices=idx,material=0)])],skins=[dict(joints=list(range(1,66)),inverseBindMatrices=ib,skeleton=1)],materials=[dict(name=name,pbrMetallicRoughness=dict(baseColorTexture=dict(index=0),metallicRoughnessTexture=dict(index=2),metallicFactor=0.),normalTexture=dict(index=1))],textures=[dict(source=i,sampler=0) for i in range(3)],samplers=[dict(magFilter=9729,minFilter=9987)],images=ims,accessors=ac,bufferViews=bv,buffers=[dict(byteLength=len(bf))])
    J=json.dumps(G).encode();J+=b' '*(-len(J)%4);open(path,'wb').write(struct.pack('<III',0x46546c67,2,28+len(J)+len(bf))+struct.pack('<II',len(J),0x4e4f534a)+J+struct.pack('<II',len(bf),0x4e4942)+bytes(bf))
src_coat={}
if __name__=='__main__':
    t0=time.time();p,name=sys.argv[1:3];os.makedirs('out',exist_ok=True);m=mesh.load(p);V,yaw,_=check.orient(m);F=m['F'];m['V']=V
    o=json.load(open(sys.argv[4])) if len(sys.argv)>4 else {};J={**J0,**o.get('joints',{})};N65=bind(J,o.get('down',60))
    # crumbs out
    q,inv=np.unique(np.round(V,5),axis=0,return_inverse=True);f=inv.ravel()[F];l=sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(f)*2),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),(len(q),len(q))),directed=False)[1][f[:,0]];c=np.bincount(l);keep=c[l]>o.get('crumb',.0004)*len(F);print('crumbs removed',(~keep).sum());m['F']=F=F[keep];m['M']=m['M'][keep]
    P,fi,b=mesh.sample(m,3_000_000);col=mesh.colour(m,fi,b);sn=smoothN(V,F);n=nz((sn[F[fi]]*b[...,None]).sum(1))
    mm=[dict(t,col=t['orm']) for t in m['mats']];orm=mesh.colour(dict(m,mats=mm),fi,b) if any(t['orm'] for t in m['mats']) else np.tile([1,.72,0],(len(P),1))
    if any(t['nrm'] for t in m['mats']):
        T,w=tangents(V,sn,m['U'],F);x=mesh.colour(dict(m,mats=[dict(t,col=t['nrm']) for t in m['mats']]),fi,b)*2-1;t_=nz((T[F[fi]]*b[...,None]).sum(1));bt=np.cross(n,t_)*w[F[fi,0]][:,None];n2=nz(t_*x[:,:1]-bt*x[:,1:2]*o.get('gy',-1)*1+n*x[:,2:3]);n=n2
    src=(P,col,n,orm);cm=coatmask(m,V,F,J['pelvis'][1]);src_coat.update(t=cKDTree(V),c=cm);print('coat skirt points',int((cm>.5).sum()))
    build(m,V,F,name,30000,2048,N65,src);build(m,V,F,name+'_play',10000,1024,N65,src);print('seconds',round(time.time()-t0))

"""read any GLB as one textured triangle soup, Y up"""
import numpy as np,glb,io
from PIL import Image
def load(p):
    j,B=glb.load(p);G=glb.globs(j);V=[];F=[];U=[];M=[];n=0;skinned=bool(j.get('skins'))
    req=j.get('extensionsRequired',[])
    for i,nd in enumerate(j['nodes']):
        if 'mesh' not in nd or i not in G:continue
        T=np.eye(4) if 'skin' in nd else G[i]
        for pr in j['meshes'][nd['mesh']]['primitives']:
            if pr.get('mode',4)!=4:continue
            a=pr['attributes'];v=glb.acc(j,B,a['POSITION']).astype(float);v=v@T[:3,:3].T+T[:3,3]
            f=glb.acc(j,B,pr['indices']).reshape(-1,3).astype(np.int64) if 'indices' in pr else np.arange(len(v)).reshape(-1,3)
            if np.linalg.det(T[:3,:3])<0:f=f[:,::-1]
            u=glb.acc(j,B,a['TEXCOORD_0']).astype(float) if 'TEXCOORD_0' in a else np.zeros((len(v),2))
            V.append(v);F.append(f+n);U.append(u);M.append(np.full(len(f),pr.get('material',-1)));n+=len(v)
    def img(ti):
        if ti is None:return None
        t=j['textures'][ti['index']];s=t.get('source',t.get('extensions',{}).get('EXT_texture_webp',{}).get('source'));im=j['images'][s];bv=j['bufferViews'][im['bufferView']];o=bv.get('byteOffset',0);return Image.open(io.BytesIO(B[o:o+bv['byteLength']])).convert('RGB')
    mats=[]
    for m in j.get('materials',[]):
        p_=m.get('pbrMetallicRoughness',{});mats.append(dict(name=m.get('name'),col=img(p_.get('baseColorTexture')),orm=img(p_.get('metallicRoughnessTexture')),nrm=img(m.get('normalTexture')),emi=img(m.get('emissiveTexture')),fac=p_.get('baseColorFactor',[1,1,1,1])))
    return dict(V=np.vstack(V),F=np.vstack(F),U=np.vstack(U),M=np.concatenate(M),mats=mats,j=j,skinned=skinned,req=req)
def colour(m,fi,b):
    """albedo (sRGB 0..1) at barycentric b on faces fi"""
    uv=(m['U'][m['F'][fi]]*b[:,:,None]).sum(1);o=np.full((len(fi),3),.5)
    for k,t in enumerate(m['mats'] or []):
        s=m['M'][fi]==k
        if not s.any():continue
        if t['col'] is None:o[s]=np.array(t['fac'][:3])**(1/2.2);continue
        a=np.asarray(t['col'],np.float32)/255;h,w=a.shape[:2];x=(uv[s,0]%1)*w-.5;y=(uv[s,1]%1)*h-.5;x0=np.floor(x).astype(int);y0=np.floor(y).astype(int);fx=(x-x0)[:,None];fy=(y-y0)[:,None];g=lambda yy,xx:a[yy%h,xx%w]
        o[s]=(g(y0,x0)*(1-fx)+g(y0,x0+1)*fx)*(1-fy)+(g(y0+1,x0)*(1-fx)+g(y0+1,x0+1)*fx)*fy
    return o
def sample(m,n,seed=0):
    r=np.random.default_rng(seed);t=m['V'][m['F']];ar=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1);fi=np.sort(r.choice(len(ar),n,p=ar/ar.sum()));b=r.dirichlet((1,1,1),n);return (t[fi]*b[:,:,None]).sum(1),fi,b

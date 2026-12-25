import json,struct,numpy as np
def load(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); o=20+n; m=struct.unpack('<I',b[o:o+4])[0]; return j,b[o+8:o+8+m]
CT={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}; NC=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
def acc(j,B,i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n=NC[a['type']]; dt=np.dtype(CT[a['componentType']]); o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',dt.itemsize*n)
    if st==dt.itemsize*n: x=np.frombuffer(B,dt,a['count']*n,o).reshape(-1,n)
    else: x=np.stack([np.frombuffer(B,dt,n,o+k*st) for k in range(a['count'])])
    return x
def mat(n):
    if 'matrix' in n: return np.array(n['matrix'],float).reshape(4,4).T
    M=np.eye(4); x,y,z,w=n.get('rotation',[0,0,0,1]); s=n.get('scale',[1,1,1]); R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]); M[:3,:3]=R*np.array(s); M[:3,3]=n.get('translation',[0,0,0]); return M
def globs(j):
    G={}
    def go(i,P): G[i]=P@mat(j['nodes'][i]); [go(c,G[i]) for c in j['nodes'][i].get('children',[])]
    for r in j['scenes'][0]['nodes']: go(r,np.eye(4))
    return G

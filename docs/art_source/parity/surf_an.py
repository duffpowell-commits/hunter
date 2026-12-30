import json,numpy as np,sys
D='/home/user/work/ckpt/surf/s_%04d.var'
def load(k):
    d=json.load(open(D%k)); o={}
    for w in d:
        V=[];T=[];N=[];off=0
        for p in d[w]:
            v=np.array(p['v'],float).reshape(-1,3); i=np.array(p['i']).reshape(-1,3)+off
            n=len(v); nb=len(p['b'])//n; b=np.array(p['b']).reshape(n,nb); ww=np.array(p['w'],float).reshape(n,nb)
            top=b[np.arange(n),ww.argmax(1)]
            N+= [p['names'][int(t)] for t in top]; V.append(v);T.append(i);off+=n
        o[w]=(np.concatenate(V),np.concatenate(T),np.array(N),[p['name'] for p in d[w]])
    return o
def wind(P,V,T):
    a=V[T[:,0]][None]-P[:,None];b=V[T[:,1]][None]-P[:,None];c=V[T[:,2]][None]-P[:,None]
    la,lb,lc=[np.linalg.norm(x,axis=2) for x in(a,b,c)]
    det=np.einsum('ijk,ijk->ij',a,np.cross(b,c))
    den=la*lb*lc+np.einsum('ijk,ijk->ij',a,b)*lc+np.einsum('ijk,ijk->ij',b,c)*la+np.einsum('ijk,ijk->ij',c,a)*lb
    return (2*np.arctan2(det,den)).sum(1)/(4*np.pi)
def dist(P,V,T):
    # point to triangle, sampled barycentric projection
    A,B,C=V[T[:,0]],V[T[:,1]],V[T[:,2]]; best=np.full(len(P),9.)
    ab,ac=B-A,C-A
    for k,p in enumerate(P):
        ap=p-A;d1=(ab*ap).sum(1);d2=(ac*ap).sum(1);aa=(ab*ab).sum(1);cc=(ac*ac).sum(1);bc=(ab*ac).sum(1)
        den=np.maximum(aa*cc-bc*bc,1e-14);v=(cc*d1-bc*d2)/den;w=(aa*d2-bc*d1)/den
        q=A+ab*v[:,None]+ac*w[:,None];ins=(v>=0)&(w>=0)&(v+w<=1);m=np.where(ins,np.linalg.norm(p-q,axis=1),9)
        for X,E in((A,ab),(A,ac),(B,C-B)):
            t=np.clip(((p-X)*E).sum(1)/np.maximum((E*E).sum(1),1e-14),0,1);m=np.minimum(m,np.linalg.norm(p-X-E*t[:,None],axis=1))
        best[k]=m.min()
    return best
if __name__=='__main__':
    o=load(56); print({w:(len(o[w][0]),len(o[w][1]),o[w][3],sorted(set(o[w][2]))[:60]) for w in o})

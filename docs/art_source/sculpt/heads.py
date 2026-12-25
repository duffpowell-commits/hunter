"""two other men in Cain's style. Cain's face was measured off Duff's painted pictures, so its forms and skin paint are natural; nothing here is built from formulas any more.
Points on the face are moved to where another man has them, and the whole head (paint, lids, lips, ears, hair) follows smoothly."""
from kit import *
from parts import face_ctrl
g2=lambda d,w:np.exp(-(d/w)**2);S_=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def adj(f,n):e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);A=sparse.coo_matrix((np.ones(len(e)*2,'f4'),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr();A.data[:]=1;return sparse.diags(1/np.asarray(A.sum(1)).ravel().clip(1))@A
def weld(v,f):q,i=np.unique(np.round(v,3),axis=0,return_inverse=True);i=i.ravel();g=i[f];return q,g[(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])],i
def heal(c,m,A,v,it=260):
    ok=~m;d,j=cKDTree(v[ok]).query(v[m],k=30,workers=-1);w=1/(d+.3)**1.2;c=c.copy();c[m]=(c[ok][j]*w[...,None]).sum(1)/w.sum(1)[:,None]
    for _ in range(it):n=A@c;c[m]=n[m]
    return c
def out(v,N):return N if (N*(v-[0,-14,27])).sum()>0 else -N
def drop(v,pts,s,n=60):
    p=np.array(pts,float)*[s,1];t=np.linspace(0,1,len(p));tt=np.linspace(0,1,n);q=np.stack([PI(t,p[:,k])(tt) for k in(0,1)],1);fr=np.where(v[:,2]<34)[0];d,i=cKDTree(v[fr][:,:2]).query(q,k=8);return np.c_[q,np.where(d<2.,v[fr][i][...,2],99).min(1)]
def cain(iris):
    """Cain's bare skin: brows, stubble, moles and hair shadows painted out. everything else stays his painter's"""
    P,C,S,Cs=pickle.load(open('full.pkl','rb'));v,f=P[0][:2];q,g,inv=weld(v,f);c=np.zeros((len(q),3));n=np.zeros(len(q));np.add.at(c,inv,C[0]);np.add.at(n,inv,1);c/=n[:,None];A=adj(g,len(q));N=normals(q,g)
    if (N*(q-[0,-14,27])).sum()<0:g=g[:,::-1];N=-N
    ax=np.abs(q[:,0]);x,y,z=q.T;L=c.mean(1);eye=((((ax-10.6)/7.0)**2+((y+8.9)/3.9)**2)<1)&(z<18)
    m=(z>21)|((ax>16.5)&(y<8)&(z>9))|((y<-14.6)&(y>-24)&(ax>1.6)&(ax<22))|(y<-21.)|((ax<5.5)&(y<-11.5)&(y>-26))|((np.abs(ax-15.6)<2.6)&(np.abs(y+.4)<1.7))|((L<.50)&(y<-15)&(z<24))|((y>14)&(ax>9.5)&(z>4))|((ax<7)&(y>19));m&=~eye;m|=(y<-15.4)&(z<24)&(L<.60)
    base=np.array([.80,.615,.52]);c=heal(c,m,A,q);far=np.clip((z-17)/10,0,1)[:,None]*.85;c=c*(1-far)+base*far;top=np.clip((-22-y)/8,0,1)[:,None]*.6;c=c*(1-top)+base*top
    for _ in range(3):cc=A@c;k=(m&~eye)[:,None]*1.;c=c*(1-k)+cc*k
    fh=np.clip((-15.5-y)/2.,0,1)*np.clip((24-z)/6,0,1);c=c*(1-.72*fh[:,None])+np.array([.835,.640,.545])*(1-.10*np.clip((ax-12)/9,0,1))[:,None]*.72*fh[:,None]
    ir=np.hypot(ax-10.35,y+8.75);k=np.clip((2.35-ir)/.3,0,1)*np.clip((ir-.85)/.25,0,1)*(z<9);c=c*(1-.66*k[:,None])+np.array(iris)*.66*k[:,None]
    so=(1.0*g2(ax-4.5,3.2)*g2(y+12.6,3.2)+.8*g2(ax-10.8,9)*g2(y+14.2,3.4))*(z<24)*np.clip(((((ax-10.6)/7.2)**2+((y+8.9)/3.7)**2)-1)*2.5,0,1);so=np.clip(so*.75,0,.6)[:,None];c=c*(1-so)+np.array([.75,.555,.465])*so
    for _ in range(6):cc=A@c;k=(~eye&(z<26)&(y<-2)&(y>-30))[:,None]*1.;c=c*(1-k)+cc*k
    return q,g,A,N,c,eye
SKULL={'crown':(0,-40,27),'sideL':(-22,-26,30),'side2L':(-21.5,-12,44),'back':(0,-22,58),'occ':(0,0,52),'frontup':(0,-34,10),'topL':(-13,-37,24),'neckL':(-19,12,40),'nape':(0,14,46),'under':(0,24,22)}
def warp(T,K):
    """T: {landmark: (outward, down, back)} for his right side, mirrored; K: the same for the skull points"""
    V=face_ctrl();src=[];dst=[]
    mirr={10:10,152:152,199:199,175:175,1:1,4:4,5:5,195:195,197:197,6:6,168:168,2:2,0:0,13:13,14:14,17:17,109:338,54:284,127:356,234:454,132:361,58:288,172:397,136:365,150:379,129:358,64:294,48:278,193:417,122:351,61:291,33:263,133:362,159:386,145:374,70:300,63:293,105:334,66:296,107:336,50:280,205:425,116:345,187:411}
    for i,j in mirr.items():
        d=T.get(i,(0,0,0));src.append(V[i]);dst.append(np.array([-d[0] if i!=j else 0,d[1],d[2]]))
        if i!=j:src.append(V[j]);dst.append(np.array([d[0],d[1],d[2]]))
    for n,p in SKULL.items():
        d=K.get(n,(0,0,0));src.append(np.array(p,float));dst.append(np.array([-d[0],d[1],d[2]]))
        if n.endswith('L'):src.append(np.array(p,float)*[-1,1,1]);dst.append(np.array(d,float))
    for y in(44,60,80):
        for a in np.linspace(0,2*np.pi,8,endpoint=False):src.append(np.array([22*np.sin(a),y,34-20*np.cos(a)]));dst.append(np.zeros(3))
    X=np.array(src);D=np.array(dst);n=len(X);k=lambda a,b:np.sqrt(((a[:,None]-b[None])**2).sum(-1)+1.5);Kx=k(X,X)-np.eye(n)*.25;B=np.c_[np.ones(n),X/30];M_=np.block([[Kx,B],[B.T,np.zeros((4,4))]]);w=np.linalg.solve(M_,np.vstack([D,np.zeros((4,3))]))
    def W(P):
        P=np.asarray(P,float);o=np.empty_like(P)
        for a in range(0,len(P),20000):p=P[a:a+20000];o[a:a+20000]=p+(k(p,X)@w[:n]+np.c_[np.ones(len(p)),p/30]@w[n:])*np.clip((58-p[:,1:2])/26,0,1)
        return o
    return W
def lines(q,c,LN):
    """quiet lines: mostly paint, barely cut"""
    ds=np.zeros(len(q))
    for pts,dp,w,dk in LN:
        two=pts[0][0]>0
        for s in((1,-1) if two else (1,)):
            d,i=cKDTree(drop(q,pts,s)).query(q,distance_upper_bound=9);d=np.where(np.isfinite(d),d,99);t=np.clip(i/59.,0,1);en=np.sin(np.pi*np.clip(t*.92+.04,0,1))**.7;ds+=en*(-dp*g2(d,w)+.35*dp*g2(d-w*2.2,w*1.3));c=c*(1-en*dk*g2(d,w*.9)[:,None].T*np.array([[.85],[1.05],[1.1]])).T*(1+en*dk*.22*g2(d-w*2.3,w*1.2))[:,None]
    return ds,c
def brow(q,c,pts,dark,light,w=1.5,amt=.92,seed=3,lift=.35):
    """painted brow: short strokes that follow the arch"""
    h=np.zeros(len(q));rg=np.random.default_rng(seed)
    for s in(1,-1):
        B=drop(q,pts,s,90);d,i=cKDTree(B).query(q,distance_upper_bound=6);d=np.where(np.isfinite(d),d,99);t=np.clip(i/89.,0,1);wd=w*np.interp(t,[0,.12,.45,.8,1],[.55,1.,1.05,.7,.25]);u=(q[:,1]-B[np.clip(i,0,89),1]);st=np.clip(.5+.36*np.sin((t*118+s*u*(1.9-1.2*t)*2.4)+3.2*fbm(q,2.4,seed+int(s)))+.30*fbm(q*[1,.5,1],.9,seed+7),0,1);k=np.clip((wd-d)/(.55*wd),0,1)*np.interp(t,[0,.1,.9,1],[.55,1,1,.4])*(.62+.38*st);l=np.clip(.25+.75*st*(.7+.5*fbm(q,2.,seed+5)),0,1)[:,None];k_=(k*amt)[:,None];c=c*(1-k_)+(np.array(dark)*(1-l)+np.array(light)*l)*k_;h+=lift*k*(.5+.5*st)
    return h,c

import numpy as np
from skimage.measure import marching_cubes
def smin(a,b,k):h=np.clip(.5+.5*(b-a)/k,0,1);return b*(1-h)+a*h-k*h*(1-h)
def cone(P,a,b,r1,r2):
    a,b=np.array(a,float),np.array(b,float);v=b-a;t=np.clip(((P-a)@v)/(v@v),0,1);return np.linalg.norm(P-a-t[...,None]*v,axis=-1)-(r1+(r2-r1)*t)
def ell(P,c,r):
    q=(P-np.array(c,float))/np.array(r,float);k=np.linalg.norm(q,axis=-1);return (k-1)*min(r)*(.6+.4*np.clip(k,0,1))
FING=[(34.,10.6,(15,9.2,7.),(17,35,55),2.5,3.75),(35.5,3.5,(16.5,10.4,7.4),(19,39,59),0,3.85),(34.,-3.3,(15.2,9.8,7.3),(20,41,61),-1.5,3.65),(30.5,-10.2,(12.,7.2,6.4),(19,39,57),-4,3.15)]
def chain(a0,b0,L,ang,fan):
    p=np.array([a0,b0,-.3]);out=[p]
    for l,g in zip(L,ang):
        g=np.radians(g);f=np.radians(fan);p=p+l*np.array([np.cos(g)*np.cos(f),np.cos(g)*np.sin(f),-np.sin(g)]);out.append(p)
    return out
def sdf(P):
    # a down the hand, b toward the thumb, c out through the back of the hand
    q=np.abs(P-np.array([18.,.3,0.]))-np.array([14.8,10.2,2.0])
    t=np.clip((P[...,0]-2)/32,0,1);q[...,1]=np.abs(P[...,1]-.4)-(4.6+4.9*t**.75);q[...,2]=np.abs(P[...,2]-.018*(P[...,1]**2)*-1-.4)-(1.9-.9*t)
    d=np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(q.max(-1),0)-4.1
    w=np.stack([P[...,1]/8.0,P[...,2]/6.0],-1);wr=(np.linalg.norm(w,axis=-1)-1)*6.0+.34*np.clip(P[...,0]+1,0,None);wr=np.maximum(wr,-P[...,0]-13)
    d=smin(d,wr,5.)
    d=smin(d,ell(P,(13,7.5,-3.8),(12,6,4.6)),4);d=smin(d,ell(P,(15,-7.6,-3.2),(13,4.8,4.)),4)
    f=None
    for a0,b0,L,ang,fan,r in FING:
        c=chain(a0,b0,L,ang,fan);g=cone(P,c[0]-np.array([6,0,.4]),c[0],r*1.02,r*1.05)
        for i,(r1,r2) in enumerate(((1.05,.93),(.96,.85),(.87,.70))):g=smin(g,cone(P,c[i],c[i+1],r*r1,r*r2),1.3)
        g=smin(g,ell(P,(c[1]+c[2])/2+[0,0,-r*.25],(L[1]*.40,r*.82,r*.84)),.8)              # finger pads
        g=smin(g,np.linalg.norm(P-(c[0]+np.array([-.5,0,r*.42])),axis=-1)-r*.78,2.2)          # knuckle, soft
        f=g if f is None else smin(f,g,.25)
    d=smin(d,f,2.4)
    T=[np.array(x,float) for x in((4,8.5,-2.6),(18.5,16.,-6.5),(31.,19.5,-8.6),(42.,20.5,-10.6))]
    th=smin(cone(P,T[0],T[1],5.4,4.7),cone(P,T[1],T[2],4.5,3.9),1.);th=smin(th,cone(P,T[2],T[3],3.9,3.0),.5)
    web=ell(P,(20,11.5,-3.6),(8,5,2.6));d=smin(d,smin(th,web,3.),3.6)
    return d
def build(st=.55):
    lo,hi=np.array([-16,-19,-34.]),np.array([72,29,11.]);ax=[np.arange(a,b,st) for a,b in zip(lo,hi)]
    P=np.stack(np.meshgrid(*ax,indexing='ij'),-1).astype(np.float32);D=np.concatenate([sdf(p) for p in np.array_split(P,8)])
    v,f,n,_=marching_cubes(D,0,spacing=(st,)*3);v=v+lo
    # paint marks: nails (1), knuckles/joints redness (2)
    nail=np.zeros(len(v));red=np.zeros(len(v))
    segs=[(chain(*F[:5]),F[5]) for F in FING]+[([np.array(x,float) for x in((4,8.5,-2.6),(18.5,16.,-6.5),(31.,19.5,-8.6),(42.,20.5,-10.6))],3.1)]
    for c,r in segs:
        dd=c[3]-c[2];l=np.linalg.norm(dd);dd/=l;up=np.array([0,0,1.])-dd[2]*dd;up/=np.linalg.norm(up)
        if r==3.1:up=np.array([.1,.55,.8]);up-=up@dd*dd;up/=np.linalg.norm(up)
        sd=np.cross(dd,up);q=v-(c[2]+dd*l*.80);x,y,z=q@dd,q@sd,q@up
        e=np.sqrt((x/2.9)**2+(y/(r*.66))**2);nail=np.maximum(nail,np.clip((1.12-e)*4,0,1)*(z>0))
        for k in(0,1,2):red=np.maximum(red,np.exp(-(np.linalg.norm(v-c[k]-up*r*.6,axis=1)/(r*.95))**2)*(((v-c[k])@up)>0))
        red=np.maximum(red,.8*np.exp(-(np.linalg.norm(v-c[3],axis=1)/(r*1.2))**2))
    return v,f,nail,red
_c=None
def place(side,wrist,down,front):
    """side +1 image-right. head units: x right, y down, z back."""
    global _c
    if _c is None:_c=build()
    v,f,nail,red=_c;a=np.array(down,float);a/=np.linalg.norm(a);b=np.array(front,float);b-=b@a*a;b/=np.linalg.norm(b);c=np.array([side,0,0.]);c-=c@a*a;c-=c@b*b;c/=np.linalg.norm(c)
    return np.array(wrist)+v[:,:1]*a+v[:,1:2]*b+v[:,2:]*c,f,nail,red

"""The Pews' congregation: ordinary people, dipped in candle wax. python3 flock.py zealot|choir|look -> ../drop/out/flock_*.glb
zealot = a man in his Sunday suit with a red sash, eyes sealed over. choir = a singer in a wine red robe with a bone yoke, mouth open. No horns (Duff, Dec 21). Same 65 bones and Cain's bone lengths."""
from vesperbody import *
from vesperhead import sheet,front_line
import vesperbody as VB,pricebody as PB
def waxhead(mouth,seed=3):
    P,C,S,Cs=pickle.load(open('full.pkl','rb'));v,f=P[0][:2];q,g,_=weld(v,f);A=adj(g,len(q));N=normals(q,g)
    if (N*(q-[0,-14,27])).sum()<0:g=g[:,::-1]
    x,y,z=q.T;w=(.92*np.clip((26-y)/8,0,1))[:,None]
    m=(z<22)&(y>-20)&(y<24)&(np.abs(x)<19);q=sheet(q,m,A)
    for _ in range(260):q=q+w*.7*(A@q-q)
    x,y,z=q.T;ax=np.abs(x);fr=np.clip((26-z)/12,0,1)
    q[:,2]+=(3.4*np.exp(-(((ax-9.6)/5.6)**2+((y+8.)/4.6)**2)))*fr;q[:,2]-=(3.6*np.exp(-(ax/4.2)**2-((y-3)/8.)**2))*fr      # where eyes and nose were
    if mouth:q[:,2]+=9.*np.exp(-((x/5.6)**2+((y-19.)/7.6)**2)**2)*fr;q[:,1]+=2.0*np.clip((y-20)/8,0,1)
    else:q[:,2]-=1.0*g2(ax,8)*g2(y-18,3)*fr
    N=normals(q,g);N=N if (N*(q-[0,-14,27])).sum()>0 else -N;x,y,z=q.T;ax=np.abs(x);an=np.arctan2(x,-(z-34))
    # poured from the top: thick on the crown, running into drips
    dr=.5+.5*np.sin(an*7+1.3*np.sin(an*3+seed)+seed);dr=dr**2.2;lo=17+22*dr;k=np.clip((lo-y)/3.,0,1);rim_=np.exp(-((lo-y-1.5)/2.6)**2)*dr;hole=np.exp(-((x/5.4)**2+((y-19.5)/7.4)**2)**3)*fr*(1 if mouth else 0)
    q=q+N*((1.5+2.2*k+2.4*rim_+.9*fbm(q,9,31+seed))*(1-hole))[:,None]
    for _ in range(3):q=q+.5*(A@q-q)
    N=normals(q,g);N=N if (N*(q-[0,-14,27])).sum()>0 else -N;x1=q.copy()
    for _ in range(30):x1=x1+.6*(A@x1-x1)
    l=np.clip(((q-x1)*N).sum(1)/.9,-1.2,1.);sk=np.array([.50,.40,.34]);c=sk*(1-k)[:,None]*.9+np.array([.90,.87,.78])*k[:,None];c=c*(1-.36*np.clip(-l,0,1)-.10*(1-k))[:,None]+np.array([.10,.09,.06])*np.clip(l,0,1)[:,None];c*=(.90+.20*fbm(q,14,41))[:,None]
    ey=np.exp(-(((np.abs(q[:,0])-9.6)/5.)**2+((q[:,1]+8.)/3.6)**2)**1.5)*fr;c*=(1-.55*ey)[:,None]                      # the shape of eyes under it
    if mouth:c=c*(1-.96*hole)[:,None]+np.array([.05,.012,.012])*hole[:,None]
    L=[E('skin',q,g,N,np.clip(c,0,.95),1250,rough=.42,soft=.35,W=one('Head'))]
    nv,nf,nN=P[1][:3];L.append(E('neck',nv,nf,nN,np.clip(np.tile(sk*.95,(len(nv),1))*(.8+.4*fbm(nv,8,50))[:,None],0,1),130));return L
def sash(h=1.1):
    ax,(X,Y,Z)=grid((-92,36,-30),(92,300,106),h);D=tor(X,Y,Z);D=-smin(-D,-(top(X,Z)-Y)*.9,5.);t=Y-(158+1.12*X);b=np.abs(t)*.67-13.5-1.2*np.sin(X*.10);d=np.maximum(np.maximum(D-5.2,-(D-.2)),b);kn=ell(np.stack([X,Y,Z],-1)-np.array([72,238,26.]),np.zeros(3),(11,13,12))+.8*np.sin(X*.5);tl=np.maximum(np.maximum(np.abs(X-76-.10*(Y-240))-8.,np.abs(Z-20-.05*(Y-240)-2.*np.sin(Y*.09))-2.),np.maximum(240-Y,Y-296));d=smin(d,kn,4.);d=np.minimum(d,tl);return fin(d,ax,h,5)
RED2=np.array([.46,.050,.055]);GREY=np.array([.445,.440,.430])
def dip(L):
    """hands that have been in the wax to the wrist"""
    for e in L:
        if e['k']=='hand':v=e['v'];n=fbm(v,5,60);e['c']=np.clip(WAX*(.70+.30*n)[:,None],0,.95);e['rough']=.42;e['soft']=.35;e['n']=520
        if e['k']=='cuff' and 'aomin' not in e:pass
    return L
def zealot():
    PB.CAM[:]=GREY;PB.VST[:]=GREY*.82;PB.TRS[:]=GREY*.80;PB.TIE[:]=np.array([.08,.08,.09]);PB.SHT[:]=np.array([.66,.64,.58]);L=[e for e in suit(False) if e['k'] not in('sq','btn')]
    for e in L:
        if e['k']=='shoe':e['c']=e['c'].mean(1,keepdims=True)*np.array([.42,.40,.40])
    v,f=sash();q,g,N,c=cloth(v,f,'x',RED2,seed=15,hi=.4);L.append(E('robe',q,g,N,c,620,proj=False,W=coatW,rough=.8,keep=True,scale=1.2));L=dip(L)+waxhead(False)
    for e in L:e['proj']=False
    return L
def choir():
    VB.ROB[:]=[.300,.040,.070];VB.RED[:]=[.690,.655,.575];L=vsuit(False);L=dip([e for e in L])+waxhead(True,5)
    for e in L:
        e['proj']=False
        if e['n']:e['n']=int(e['n']*.82)
    return L
if __name__=='__main__':
    j=sys.argv[1];t0=time.time()
    if j=='look':
        from pricehead import look
        for n,fn in(('z',zealot),('c',choir)):
            if len(sys.argv)<3 or n in sys.argv[2]:L=fn();print(n,round(time.time()-t0));look(L,(0,-40,-90,180),(560,820),1.18,320,.42,out='../out/fl_%s.png'%n);print(round(time.time()-t0))
    else:bake('flock_'+j,dict(zealot=zealot,choir=choir)[j](),1024)

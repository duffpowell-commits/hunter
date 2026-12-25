"""python3 check.py cain.glb  ->  PASS / FIX (I can fix it here) / STOP (needs a new try)"""
import sys,os,numpy as np,cv2
import mesh;from rast import raster
from PIL import Image
D='/mnt/project-files/hunter/cain-restart/';H=1.85
def views():
    o={}
    for n in('front','left-side','back'):
        a=np.asarray(Image.open(D+f'for-3d-{n}.png').convert('RGB')).astype(int);m=np.abs(a-228).max(-1)>14;m=cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((7,7)));o[n]=(cv2.resize(m,(768,768),interpolation=cv2.INTER_AREA)>0,cv2.resize(a.astype(np.uint8),(768,768),interpolation=cv2.INTER_AREA))
    return o
YAW={'front':0,'left-side':-90,'back':180}
def turn(V,d):a=np.radians(d);return V@np.array([[np.cos(a),0,-np.sin(a)],[0,1,0],[np.sin(a),0,np.cos(a)]]).T
def shot(m,V,d,S=768):
    k=700*S/768/H;X=turn(V,-d);P=np.c_[X[:,0]*k+S/2,734*S/768-X[:,1]*k,-X[:,2]*k]
    fc=mesh.colour(m,np.arange(len(m['F'])),np.full((len(m['F']),3),1/3.));F=m['F'];z,o=raster(P[F].reshape(-1,3),np.repeat(fc,3,0),np.arange(len(F)*3).reshape(-1,3),S,S);return z<1e8,o
def norm(V):
    V=V.copy();V[:,1]-=V[:,1].min();V*=H/np.ptp(V[:,1]);b=V[V[:,1]<.12];V[:,0]-=(b[:,0].min()+b[:,0].max())/2;V[:,2]-=np.median(V[(V[:,1]>.9)&(V[:,1]<1.1)&(np.abs(V[:,0])<.15),2]);return V
def iou(a,b):
    best=0
    for dx in range(-60,61,3):best=max(best,(np.roll(a,dx,1)&b).sum()/(np.roll(a,dx,1)|b).sum())
    return best
def orient(m):
    vw=views();V=m['V'];e=np.ptp(V,axis=0)
    if e[2]>e[1]*1.3 and e[2]>e[0]:V=V[:,[0,2,1]]*[1,1,-1]
    V=norm(V);s=[]
    for d in(0,90,180,270):
        a,c=shot(m,turn(V,d),0);b,cb=vw['front'];o=a&b;s.append(iou(a,b)-(np.abs(c[o]*255-cb[o]).mean()/255 if o.any() else 1))
    return norm(turn(V,[0,90,180,270][int(np.argmax(s))])),[0,90,180,270][int(np.argmax(s))],vw
def main(p):
    m=mesh.load(p);R=[];say=lambda s,n,t:R.append((s,n,t));raw=np.ptp(m['V'],axis=0);V,yaw,vw=orient(m);m['V']=V;F=m['F'];mb=os.path.getsize(p)/1e6
    say('STOP' if m['req'] else 'PASS','File',f'{mb:.1f} MB'+(f', needs {m["req"]}' if m['req'] else ', plain GLB'))
    say('PASS' if abs(raw[1]-H)<.02 and yaw==0 else 'FIX','Size and facing',f'came in {raw[1]:.2f} units tall, turned {yaw} degrees; set to {H} m, facing front')
    n=len(F);say('PASS' if n>=25000 else 'STOP','Detail to work from',f'{n:,} triangles (want 25,000 or more; I cut it to 30,000 close up and 10,000 in play)')
    tx=[t['col'].size for t in m['mats'] if t['col']];say('PASS' if tx and max(t[0] for t in tx)>=2048 else 'STOP','Color texture',f'{tx or "none"} (want 2048 or bigger)')
    # shape against the three pictures
    for k in('front','left-side','back'):
        q=iou(shot(m,V,YAW[k])[0],vw[k][0]);say('PASS' if q>.88 else 'FIX' if q>.80 else 'STOP',f'Outline, {k}',f'{q*100:.0f}% overlap with your picture (want 88)')
    # arms
    P,fi,b=mesh.sample(dict(V=V,F=F),300000)
    ang=[]
    for g in(-1,1):
        L=[]
        for y in np.arange(.98,1.30,.03):
            x=np.sort((P[np.abs(P[:,1]-y)<.01][:,0]*g));d=np.diff(x);q=np.where((d>.012)&(x[1:]>.12))[0]
            if len(q):L.append((x[q[-1]+1:].mean(),y))
        L=np.array(L);ang.append(np.degrees(np.arctan(-1/np.polyfit(L[:,1],L[:,0],1)[0])) if len(L)>3 else 0)
    say('PASS' if all(35<a<75 for a in ang) else 'STOP','A-pose',f'arms {ang[0]:.0f} and {ang[1]:.0f} degrees below level (want 35 to 75)')
    def gaps(y,h=.012):
        s=P[np.abs(P[:,1]-y)<h][:,0];s=np.sort(s);g=np.diff(s);return int((g>.02).sum()),s
    g=[gaps(y)[0] for y in(1.05,1.0,.95)];say('PASS' if min(g)>=2 else 'STOP','Arms clear of the coat',f'{min(g)} clear gaps at wrist height (want 2)')
    g=max(gaps(y)[0] for y in(.45,.40,.30));say('PASS' if g>=1 else 'STOP','Legs apart',f'{g} gap between the legs')
    # coat hem: look up from between the hem and the legs
    hem=None;wd=[np.ptp(P[(np.abs(P[:,1]-y)<.008)&(np.abs(P[:,0])<.33)][:,2]) for y in np.arange(.60,.95,.01)];d=np.diff(wd);k=int(np.argmax(d));hem=.60+.01*(k+1)
    import trimesh;t=trimesh.Trimesh(V,F,process=False);O=[];r=np.random.default_rng(1)
    O=np.c_[r.uniform(-.24,.24,4000),np.full(4000,hem-.06),r.uniform(-.17,.17,4000)];loc,ri,_=t.ray.intersects_location(O,np.tile([0,1.,0],(4000,1)),multiple_hits=False);dep=loc[:,1]-hem;dep=dep[dep>-.05];deep=float((dep>.06).mean()) if len(dep) else 0
    say('PASS' if deep>.25 else 'FIX','Coat hem',f'hem at {hem:.2f} m; {deep*100:.0f}% of the inside is open more than 6 cm up (want 25, or I cut the hem open myself)')
    w_=trimesh.Trimesh(V,F,process=True);w_.merge_vertices(merge_tex=True,merge_norm=True);cc=trimesh.graph.connected_components(w_.face_adjacency,nodes=np.arange(len(w_.faces)));big=max(len(c) for c in cc);sm=sum(len(c) for c in cc if len(c)<big*.01)
    say('PASS' if sm<n*.02 else 'FIX','Loose bits',f'{len(cc)} pieces, {sm:,} triangles in crumbs (I remove crumbs)')
    say('PASS' if m['skinned'] else 'FIX','Rig','has its own bones, replaced by the game skeleton' if m['skinned'] else 'no bones, I add the game skeleton (65 bones)')
    for s,n_,t_ in R:print(f'{s:5}{n_:26}{t_}')
    v='STOP' if any(r[0]=='STOP' for r in R) else 'READY';print('RESULT',v);return m
if __name__=='__main__':main(sys.argv[1])

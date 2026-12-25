from pricehead import *
import time
t0=time.time();L=head_();print('head',time.time()-t0)
look(L,(0,-40,-90),(760,640),9,330,out='/home/user/art/out/p0.png')
P,C,S,Cs=pickle.load(open('full.pkl','rb'));print([len(p[0]) for p in P],[len(p[1]) for p in P])
o=[render([[*p[:3],0] for p in P],C,y,(760,640),9,330,.40) for y in(0,-40,-90)];Image.fromarray((np.hstack(o)*255).clip(0,255).astype(np.uint8)).save('/home/user/art/out/c0.png')
print(time.time()-t0)

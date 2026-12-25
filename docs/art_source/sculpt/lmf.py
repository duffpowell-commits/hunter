import sys,os;sys.path.insert(0,'/home/user/work/redraw');os.chdir('/home/user/work/redraw')
import numpy as np,lm
from PIL import Image,ImageDraw
S='/home/user/work/cast/'
def fit(img,cx,cy,ss,rots=(-6,0,6)):
    lm.sheet=img;R=[]
    for s in ss:
        for r in np.radians(rots):
            for d in(-s*.05,0,s*.05):
                f,q=lm.run(cx,cy+d,s,r);R.append((max(f),q))
    R.sort(key=lambda r:-r[0]);P=np.array([r[1] for r in R[:8]]);P[:,:,2]-=P[:,:,2].mean(1,keepdims=True);print('score',round(R[0][0],1),'spread',P.std(0).mean(0).round(2));return np.median(P,0)
f=Image.open(S+'front_head.png').convert('RGB');q=fit(f,832,480,(420,480,540,600));np.save(S+'lm_front.npy',q)
o=f.copy();d=ImageDraw.Draw(o)
for x,y,_ in q:d.ellipse((x-3,y-3,x+3,y+3),fill=(0,255,120))
a=Image.new('RGB',(2100,1000));a.paste(f.crop((500,130,1200,1130)).resize((700,1000)),(0,0));a.paste(o.crop((500,130,1200,1130)),(700,0));a.paste(Image.open(S+'left-side_head.png').crop((420,130,1120,1130)),(1400,0));a.save(S+'v.png')

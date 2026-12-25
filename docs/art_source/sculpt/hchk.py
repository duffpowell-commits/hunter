from clay import *
from picz import picz
P,Q=allp();h=Q[-2:];sh=Q[5:7];o=[]
def crop(n,y,k,cx,cy,S,parts,hs):
    # same framing for the picture and the model: cx,cy in picture units
    im=np.asarray(Image.open(SP+n+'_body.png').convert('RGB'),np.float32)/255;s=k/K;ox={'front':OX+CX,'left-side':OX+Z0,'back':OX+1664-CX}[n];oy=CY+(DY if n=='left-side' else 0);p=cv2.warpAffine(im,np.float32([[s,0,S/2-(ox+cx*K)*s],[0,s,S/2-(oy+cy*K)*s]]),(S,S),flags=cv2.INTER_AREA)
    r=render([[*x[:3],0] for x in parts],[np.tile([.8,.7,.62],(len(x[0]),1)) for x in parts],y,(S,S),k,S/2-cy*k,.8,cx=S/2-(cx-(24 if n=='left-side' else 0))*k);a=np.abs(r-.89).max(-1)>.03;return [p,r,p*.6+np.dstack([a*.4,a*0.,a*0.])]
o=[np.hstack(crop('front',0,5,-152,300,520,h,0)+crop('left-side',90,5,33,300,520,[h[1]],0)),np.hstack(crop('front',0,4,-62,630,520,sh+[Q[4]],0)+crop('left-side',90,4,20,630,520,[sh[1],Q[4]],0))]
Image.fromarray((np.vstack(o)*255).clip(0,255).astype(np.uint8)).resize((2184,728)).save('v2.png')

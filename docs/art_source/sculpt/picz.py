from coat import *
def picz(n,k,H,W,cy):
    im=np.asarray(Image.open(SP+n+'_body.png').convert('RGB'),np.float32)/255;s=k/K;im=cv2.resize(im,None,fx=s,fy=s,interpolation=cv2.INTER_AREA if s<1 else cv2.INTER_CUBIC);cx={'front':(CX+520),'left-side':(Z0+520)+24*K,'back':(1664-CX+BX+520)}[n]*s;y=(CY+(DY if n=='left-side' else 0))*s;return cv2.warpAffine(im,np.float32([[1,0,W/2-cx],[0,1,cy-y]]),(W,H),borderValue=(.89,.89,.89))

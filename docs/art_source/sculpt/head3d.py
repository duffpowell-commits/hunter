import sys,os;sys.path.insert(0,'/home/user/work/redraw');_c=os.getcwd();os.chdir('/home/user/work/redraw')
import numpy as np,cv2
import surf,head as OH
from surf import T,mir,loop,raster,normals,ry,rx,Z as OZ
os.chdir(_c)
from PIL import Image
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import map_coordinates,gaussian_filter,gaussian_filter1d
SP='/home/user/work/cast/';K=7.76
IM={n:np.asarray(Image.open(SP+n+'_head.png').convert('RGB'),np.float32)/255 for n in('front','left-side','back')}
q=np.load(SP+'lm_front.npy');same=(mir==np.arange(468))
CX=((q[:,0]+q[mir,0])/2).mean();CY=(q[10,1]+q[152,1])/2;DY=20.;Z0=579.
def f_px(X):return CX+X[...,0]*K,CY+X[...,1]*K
def s_px(X):return Z0+X[...,2]*K,CY+DY+X[...,1]*K
def b_px(X):return 1664-CX+0*X[...,0]+(-X[...,0])*K+BX,CY+BY+X[...,1]*K
BX,BY=0.,0.
def samp(im,x,y):return np.stack([map_coordinates(im[...,c],[y,x],order=1,mode='nearest') for c in range(im.shape[2])],-1)
bgmask=lambda im:(np.abs(im-228/255.).max(-1)>.055).astype(np.uint8)
SIL={}
for n in IM:
    m=bgmask(cv2.GaussianBlur(IM[n],(0,0),1.5));m=cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((5,5)));k,l,s,_=cv2.connectedComponentsWithStats(m);SIL[n]=(l==1+s[1:,4].argmax())
def profile():
    """front edge of the face in the side picture, as z(y)"""
    m=SIL['left-side'];ys=np.arange(m.shape[0]);x=np.array([np.argmax(r) if r.any() else 0 for r in m]);return (ys-CY-DY)/K,(x-Z0)/K
def face():
    """468 points: x,y straight off the front picture, depth tied to the side picture"""
    V=np.c_[(q[:,0]-CX)/K,(q[:,1]-CY)/K,q[:,2]/K]
    V=(V+V[mir]*[-1,1,1])/2 if 0 else V
    V[:,2]-=V[1,2]
    py,pz=profile();P=lambda y:np.interp(y,py,pz)
    mid=[151,9,8,168,6,197,195,5,4,1,19,94,2,164,0,11,12,13,14,15,16,17,18,200,199,175]
    pp=np.array([(V[i,1],P(V[i,1])) for i in mid]);
    c=lambda px:(px*1.05+420-Z0)/K
    side={33:c(212),133:c(176),61:c(168),129:c(147),234:c(345),172:c(325),50:c(222),70:c(196),105:c(142),107:c(124),152:P(V[152,1]-1.2)+1.6,58:c(352),136:c(290),150:c(240),149:c(200),148:c(163),46:c(200),117:c(212),205:c(196),187:c(238),123:c(262),127:c(330),162:c(306),21:c(272),54:c(232),103:c(190),67:c(160),109:c(147),10:c(143),108:c(136),69:c(150),104:c(176),68:c(208),71:c(250),63:c(165),66:c(130),55:c(130),65:c(145),52:c(162),53:c(182),48:c(128),64:c(143),98:c(127),97:c(118),40:c(128),37:c(114),91:c(135),84:c(120),145:c(182),159:c(180)}
    I,D=[],[]
    for i,y in zip(mid,pp):I.append(i);D.append(y[1])
    for i,z in side.items():
        I.append(i);D.append(z)
        if mir[i]!=i:I.append(mir[i]);D.append(z)
    I=np.array(I);D=np.array(D);dz=D-V[I,2];V[:,2]+=RBFInterpolator(V[I,:2]+np.random.default_rng(0).normal(0,1e-3,(len(I),2)),dz,kernel='thin_plate_spline',smoothing=1.5)(V[:,:2])
    return V
if __name__=='__main__':
    V=face();py,pz=profile()
    F=surf.orient(V,T);W,G=V,F
    for _ in range(3):W,G=loop(W,G)
    o=[]
    for yaw in(0,-40,-90):
        X=W@ry(yaw).T*[9,9,9]+[{0:330,-40:420,-90:560}[yaw],330,0];N=normals(X,G);z,n=raster(X,N,G,700,700);l=np.array([-.45,-.55,-.7]);l/=np.linalg.norm(l);s=(n@l*.5+.5).clip(0,1)**1.6;im=np.where(z<1e8,s*255,30)
        if yaw==-90:
            m=(py>-32)&(py<38)
            for y,zz in zip(py[m],pz[m]):
                a,b=int(560-zz*9),int(330+y*9)
                if 0<a<699 and 0<b<699:im[b,a:a+2]=255
        o.append(im)
    Image.fromarray(np.hstack(o).astype(np.uint8)).save(SP+'v.png')

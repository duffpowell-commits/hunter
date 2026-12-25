import torch,sys,numpy as np,time
from torch import nn
import torch.nn.functional as F
from PIL import Image
class RDB(nn.Module):
    def __init__(s,n=64,g=32):
        super().__init__()
        for i in range(5):setattr(s,f'conv{i+1}',nn.Conv2d(n+i*g,g if i<4 else n,3,1,1))
    def forward(s,x):
        L=[x]
        for i in range(4):L.append(F.leaky_relu(getattr(s,f'conv{i+1}')(torch.cat(L,1)),.2))
        return s.conv5(torch.cat(L,1))*.2+x
class RRDB(nn.Module):
    def __init__(s):super().__init__();s.rdb1=RDB();s.rdb2=RDB();s.rdb3=RDB()
    def forward(s,x):return s.rdb3(s.rdb2(s.rdb1(x)))*.2+x
class Net(nn.Module):
    def __init__(s,nb):
        super().__init__();s.conv_first=nn.Conv2d(3,64,3,1,1);s.body=nn.Sequential(*[RRDB() for _ in range(nb)])
        for k in('conv_body','conv_up1','conv_up2','conv_hr'):setattr(s,k,nn.Conv2d(64,64,3,1,1))
        s.conv_last=nn.Conv2d(64,3,3,1,1)
    def forward(s,x):
        f=s.conv_first(x);f=f+s.conv_body(s.body(f));a=lambda t:F.leaky_relu(t,.2)
        f=a(s.conv_up1(F.interpolate(f,scale_factor=2)));f=a(s.conv_up2(F.interpolate(f,scale_factor=2)));return s.conv_last(a(s.conv_hr(f)))
def run(im,w,nb,tile=128,pad=12):
    n=Net(nb);d=torch.load(w,map_location='cpu',weights_only=True);n.load_state_dict(d.get('params_ema',d.get('params')));n.eval()
    x=torch.from_numpy(np.asarray(im.convert('RGB'),np.float32)/255).permute(2,0,1)[None];H,W=x.shape[2:];o=torch.zeros(1,3,H*4,W*4)
    with torch.inference_mode():
        for y in range(0,H,tile):
            for q in range(0,W,tile):
                y0,x0=max(0,y-pad),max(0,q-pad);y1,x1=min(H,y+tile+pad),min(W,q+tile+pad);r=n(x[:,:,y0:y1,x0:x1]);h,w_=min(tile,H-y),min(tile,W-q)
                o[:,:,y*4:(y+h)*4,q*4:(q+w_)*4]=r[:,:,(y-y0)*4:(y-y0+h)*4,(q-x0)*4:(q-x0+w_)*4]
    return Image.fromarray((o[0].permute(1,2,0).clamp(0,1).numpy()*255).round().astype(np.uint8))
if __name__=='__main__':
    im=Image.open('sheet.png').convert('RGB').crop((262,70,540,840));print(im.size);t=time.time()
    run(im,f'models/{sys.argv[1]}.pth',int(sys.argv[2])).save(f'up_{sys.argv[1]}.png');print(time.time()-t)

from PIL import Image,ImageDraw,ImageFont
import numpy as np
D='/mnt/project-files/hunter/cain-restart/';ft=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',30) if __import__('os').path.exists('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf') else ImageFont.truetype(__import__('matplotlib').get_data_path()+'/fonts/ttf/DejaVuSans-Bold.ttf',30)
H=1000
def box(im,bg):
    a=np.asarray(im.convert('RGB')).astype(int);m=np.abs(a-np.array(bg)).max(-1)>16;y=np.where(m.sum(1)>3)[0];x=np.where(m.sum(0)>3)[0];return x[0],y[0],x[-1],y[-1]
def norm(im,w):
    bg=np.asarray(im.convert('RGB'))[5,5];b=box(im,bg);s=(H-70)/(b[3]-b[1]);im=im.convert('RGB').resize((int(im.width*s),int(im.height*s)),Image.LANCZOS);cx=(b[0]+b[2])/2*s;o=Image.new('RGB',(w,H),tuple(int(v) for v in bg));o.paste(im,(int(w/2-cx),int(35-b[1]*s)));return o
c=[]
for t,r,g,w in(('front','for-3d-front.png','bd_front.png',620),('his left','for-3d-left-side.png','bd_left.png',420),('back','for-3d-back.png','bd_back.png',620)):
    c+=[('Your picture',norm(Image.open(D+r),w)),('3D, '+t,norm(Image.open('out/'+g),w))]
W=sum(i.width+6 for _,i in c)-6;o=Image.new('RGB',(W,H+50),(20,18,18));d=ImageDraw.Draw(o);x=0
for t,i in c:o.paste(i,(x,50));d.text((x+12,7),t,font=ft,fill=(235,225,210));x+=i.width+6
o.save('out/sheet1.png');o.convert('RGB').save('out/cain-3d-body-beside-your-pictures.jpg',quality=92);print(o.size)

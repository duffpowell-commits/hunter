from cmpb import *
from PIL import ImageDraw,ImageFont
def picz(n,k,H,W,cy):
    im=np.asarray(Image.open(SP+n+'_body.png').convert('RGB'),np.float32)/255;s=k/K;im=cv2.resize(im,None,fx=s,fy=s,interpolation=cv2.INTER_AREA if s<1 else cv2.INTER_CUBIC);cx={'front':(CX+520),'left-side':(Z0+520)+24*K,'back':(1664-CX+BX+520)}[n]*s;y=(CY+(DY if n=='left-side' else 0))*s;return cv2.warpAffine(im,np.float32([[1,0,W/2-cx],[0,1,cy-y]]),(W,H),borderValue=(.89,.89,.89))
if __name__=='__main__':
    f=ImageFont.truetype(__import__('matplotlib').get_data_path()+'/fonts/ttf/DejaVuSans-Bold.ttf',26)
    def sheet(cells,H,W,k,cy,out,cols):
        rows=-(-len(cells)//cols);o=Image.new('RGB',(cols*(W+8)-8,rows*(H+48)),(20,18,18));d=ImageDraw.Draw(o)
        for i,(t,n,y) in enumerate(cells):
            a=picz(n,k,H,W,cy) if n else cv2.resize(render(A,g,y,(H*2,W*2),k*2,cy*2,.30),(W,H),interpolation=cv2.INTER_AREA);x0,y0=(i%cols)*(W+8),(i//cols)*(H+48);o.paste(Image.fromarray((a*255).clip(0,255).astype(np.uint8)),(x0,y0+44));d.text((x0+10,y0+7),t,font=f,fill=(235,225,210))
        o.save(out)
    sheet([('Your picture','front',0),('3D model','',0),('Your picture','left-side',0),('3D model','',90)],900,640,4.4,275,'s1.png',4)
    sheet([('3D, front','',0),('3D, turned','',40),('3D, his left','',90),('3D, turned','',-40),('3D, his right','',-90),('3D, back','',180)],860,760,6.0,385,'s2.png',3)
    sheet([('3D, front','',0),('3D, turned','',-40),('3D, his left','',90)],900,760,9.5,330,'s3.png',3)

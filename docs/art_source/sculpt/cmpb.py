from bust import *
P,C,Q,C2=pickle.load(open('bust.pkl','rb'));A=P+Q;g=C+C2
k=3.88;H,W=960,860                     # 2 px of the picture per... picture x4 is 7.76 px a unit, so half size
def pic(n):
    im=np.asarray(Image.open(SP+n+'_body.png').convert('RGB'),np.float32)/255;im=cv2.resize(im,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA)
    cx={'front':(CX+520)/2,'left-side':(Z0+520)/2+24*k,'back':(1664-CX+BX+520)/2}[n];cy=(CY+(DY if n=='left-side' else 0))/2;M=np.float32([[1,0,W/2-cx],[0,1,250-cy]]);return cv2.warpAffine(im,M,(W,H),borderValue=(.89,.89,.89))
o=[]
for n,y in(('front',0),('left-side',90),('back',180)):
    if not os.path.exists(SP+n+'_body.png'):continue
    r=render(A,g,y,(H,W),k,250,.36);p=pic(n);a=(np.abs(r-.89).max(-1)>.04);b=(np.abs(p-.89).max(-1)>.06);o.append((p,r,np.dstack([a*1.,b*1.,a*0.])))
    m=np.s_[:int(250+140*k)];print(n,'overlap to mid chest',round((a[m]&b[m]).sum()/(a[m]|b[m]).sum(),3))
z=[render(A,g,y,(760,760),7.5,-140,.3,cx=c_) for y,c_ in((90,560),(60,480),(0,250))];Image.fromarray((np.hstack(z)*255).clip(0,255).astype(np.uint8)).save('v2.png')
Image.fromarray((np.vstack([np.hstack(x) for x in o])*255).clip(0,255).astype(np.uint8)).save('ov.png')

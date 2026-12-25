from coat import *
import pickle,time,trimesh
def outw(v,f,flip=None):
    m=trimesh.Trimesh(v,f,process=False);
    if m.volume<0:f=f[:,::-1]
    return v,f,normals(v,f)
if __name__=='__main__':
    t=time.time();
    if os.path.exists('head.pkl') and os.path.getmtime('head.pkl')>os.path.getmtime('parts.py'):P,C=pickle.load(open('head.pkl','rb'))
    else:P=assemble();C=colours(P);pickle.dump((P,C),open('head.pkl','wb'))
    print('head',time.time()-t)
    bi={n:np.asarray(Image.open(SP+n+('_body.png' if os.path.exists(SP+n+'_body.png') else '_head.png')).convert('RGB'),np.float32)/255 for n in IM}
    for n in bi:
        if bi[n].shape[1]==1664:im=np.ones((5680,2704,3),np.float32)*228/255;im[:1664,520:2184]=bi[n];bi[n]=im
    c,te=build(.9,uy(560),bi);co=collar();print('coat',time.time()-t,len(c[0]),len(te[0]))
    bd=band();Q=[[*outw(*c),2],[*outw(*te),4],[*outw(*co),2],[*outw(*bd),4]];pickle.dump((P,C,Q),open('bust.pkl','wb'))
    J,Tm=clothmaps(bi);dm=bodydepth([(x[0],x[1]) for x in P+Q]);C2=[paintb(Q[0][0],Q[0][2],dm,J),paintb(Q[1][0],Q[1][2],dm,Tm,('front',)),paintb(Q[2][0],Q[2][2],dm,J,p=2.),paintb(Q[3][0],Q[3][2],dm,Tm,('front',))]
    Image.fromarray((np.hstack([J[n][0] for n in IM]+[Tm['front'][0]])*255).clip(0,255).astype(np.uint8)).resize((1600,840)).save('m.png')
    pickle.dump((P,C,Q,C2),open('bust.pkl','wb'));A=P+Q;g=C+C2
    o=[render(A,g,y,(1000,900),3.6,240,.42) for y in(0,-40,-90,180)];Image.fromarray((np.hstack(o)*255).astype(np.uint8)).resize((2400,667)).save('v.png')

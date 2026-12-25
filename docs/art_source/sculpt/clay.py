from body import *
from picz import picz
def allp():
    c=pickle.load(open('b_coat.pkl','rb'));l=pickle.load(open('b_legs.pkl','rb'));h=pickle.load(open('b_hands.pkl','rb'));P,_=pickle.load(open('head.pkl','rb'));co=outw(*collar());bd=outw(*band())
    return P,[*c,co,bd,*l,*[x[:3] for x in h]]
if __name__=='__main__':
    P,Q=allp();cols=[[.62,.5,.42],[.6,.6,.65],[.7,.5,.35],[.4,.6,.4],[.45,.5,.62],[.7,.55,.4],[.7,.55,.4],[.85,.68,.58],[.85,.68,.58]];A=[[*x[:3],0] for x in P]+[[*x,0] for x in Q];g=[np.tile([.8,.72,.66],(len(x[0]),1)) for x in P]+[np.tile(q,(len(x[0]),1)) for x,q in zip(Q,cols)]
    k=2.;H,W=1520,760;o=[]
    for n,y in(('front',0),('left-side',90),('back',180)):
        r=render(A,g,y,(H,W),k,150,.75);p=picz(n,k,H,W,150);a=np.abs(r-.89).max(-1)>.04;b=np.abs(p-.89).max(-1)>.05;print(n,'overlap',round((a&b).sum()/(a|b).sum(),3));o+=[r,np.dstack([a*1.,b*1.,a*0.])]
    o.append(render(A,g,40,(H,W),k,150,.75));Image.fromarray((np.hstack(o)*255).clip(0,255).astype(np.uint8)).resize((2660,760)).save('v.png')

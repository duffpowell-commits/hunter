from body import *
from picz import picz
def load():
    P,C,S,Cs=pickle.load(open('full.pkl','rb'));return [[*x[:3],0] for x in P]+[[*x[:3],0] for _,x in S],C+Cs
if __name__=='__main__':
    A,g=load();k=2.;H,W=1520,760;o=[]
    for n,y in(('front',0),('left-side',90),('back',180)):
        r=render(A,g,y,(H,W),k,150,.32);p=picz(n,k,H,W,150);a=np.abs(r-.89).max(-1)>.04;b=np.abs(p-.89).max(-1)>.05;print(n,'overlap',round((a&b).sum()/(a|b).sum(),3));o+=[p,r]
    Image.fromarray((np.hstack(o)*255).clip(0,255).astype(np.uint8)).resize((2850,950),Image.LANCZOS).save('v.png')

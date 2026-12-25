from pricehead import *
import heads
P,C,S,Cs=pickle.load(open('full.pkl','rb'))
def show(A,g,out,yaws=(0,-40,-90),S=(620,640),k=9.,cy=330,li=.40):
    o=[render(A,g,y,S,k,cy,li) for y in yaws];Image.fromarray((np.hstack(o)*255).clip(0,255).astype(np.uint8)).save(out)
if __name__=='__main__':
    a=[[*p[:3],0] for p in P[:4]];show(a,C[:4],'/home/user/art/out/s0.png')
    q,g,A,N,c,eye=cain([.3,.3,.3]);show([[q,g,normals(q,g),0]],[c],'/home/user/art/out/s1.png')

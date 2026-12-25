from body import *
P,C,S,Cs=pickle.load(open('full.pkl','rb'));print([ (len(x[0]),len(x[1])) for x in P])
A=[[*x[:3],0] for x in P]+[[*x[:3],0] for _,x in S];g=C+Cs
o=[render(A,g,y,(640,640),5.2,330,.3) for y in(0,-30,90)]
Image.fromarray((np.hstack(o)*255).clip(0,255).astype(np.uint8)).save('../out/hv.png')

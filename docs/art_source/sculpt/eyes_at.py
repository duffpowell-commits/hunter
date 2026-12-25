from pricehead import *
P,C,S,Cs=pickle.load(open('full.pkl','rb'));v=P[0][0];c=C[0].mean(1)
for s in(1,-1):
    m=(np.abs(v[:,0]*s-10.6)<4)&(np.abs(v[:,1]+10)<3.2)&(v[:,2]<16)&(c<.16);print(s,m.sum(),v[m].mean(0),np.ptp(v[m],0))
    m=(np.abs(v[:,0]*s-10.9)<7)&(np.abs(v[:,1]+10)<4)&(v[:,2]<16)&(c>.62);print(v[m].mean(0))

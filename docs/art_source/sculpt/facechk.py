from kit import *
P,C,S,Cs=pickle.load(open('full.pkl','rb'));q=face_ctrl();q=np.asarray(q);print(q.shape)
for i in(61,78,191,80,81,82,13,312,311,310,415,308,291,14,17,0,152,1,4,133,33):print(i,q[i].round(1))
print([ (n,EYE[n]) if isinstance(EYE,dict) else n for n in EYE][:3])
v=P[0][0];print(v.min(0),v.max(0));m=(abs(v[:,0])<2)&(v[:,2]<8);o=np.argsort(v[m][:,1]);w=v[m][o];print(w[::200].round(1)[:40])

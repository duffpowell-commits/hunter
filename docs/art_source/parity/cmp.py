import re,sys
import math
def load(f):
    out=[]
    for l in open(f):
        p=l.rstrip('\n').split(' ',1)
        if p[1].strip()!='-': out.append(p[1])
    return out
a,b=load(sys.argv[1]),load(sys.argv[2])
print(len(a),len(b))
i=next((i for i,(x,y) in enumerate(zip(a,b)) if x!=y),None)
print('first diff',i)
if i is not None:
    for k in range(max(0,i-1),i+3): print('A',k,a[k]);print('B',k,b[k])
def tok(s): return s.split()
mx=(0,);nd=0;ev=[]
for k,(x,y) in enumerate(zip(a,b)):
    if x==y: continue
    nd+=1
    ta,tb=tok(x),tok(y)
    if len(ta)!=len(tb): ev.append(('len',k)); continue
    for u,v in zip(ta,tb):
        if ',' in u and ',' in v:
            d=math.dist([float(q) for q in u.split(',')],[float(q) for q in v.split(',')])
            if d>mx[0]: mx=(d,k,x[:200],y[:200])
        elif u!=v: ev.append((k,u,v))
print('ticks differing',nd,'max',mx); print(len(ev),ev[:10])

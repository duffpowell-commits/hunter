"""Cain, Emotional break: the shape comes apart. python3 brk.py body|play|count"""
from demon import *
SW=[ # path on the sheet, width, feather length, eyes, how far forward
 ([(1500,85),(1420,18),(1300,18),(1218,64),(1178,150),(1200,215)],24,70,[(.36,12),(.60,12)],-14),([(1372,190),(1392,92),(1460,40),(1530,44),(1556,98)],19,46,[(.40,9)],-44),
 ([(1548,140),(1440,132),(1350,134),(1268,210),(1200,300),(1158,392)],34,128,[(.36,17),(.62,13),(.80,12)],-40),([(1566,124),(1468,124),(1388,176),(1374,250),(1450,304),(1550,322),(1648,362)],27,84,[(.76,10),(.88,8)],-54),
 ([(1486,40),(1580,10),(1645,80),(1656,190),(1600,276)],24,96,[(.42,12),(.66,11)],-6),([(1392,226),(1310,280),(1238,372),(1176,480),(1146,610)],37,170,[(.20,11),(.40,14),(.62,10)],-22),
 ([(1500,214),(1590,176),(1650,232),(1662,350)],23,120,[(.38,12),(.62,10)],-14),([(1318,372),(1430,414),(1530,478),(1606,566),(1656,690)],35,120,[(.52,15),(.72,13)],-46),
 ([(1512,540),(1404,622),(1300,664),(1204,694),(1128,742)],32,82,[(.32,17),(.60,10)],-44),([(1452,560),(1520,656),(1592,726),(1672,796)],28,70,[(.45,10),(.70,8)],-26),
 ([(1440,716),(1352,768),(1246,790),(1132,812)],27,52,[(.55,14)],-34),([(1420,716),(1512,770),(1600,800),(1680,812)],25,48,[(.42,14)],-36),
 ([(1540,410),(1622,446),(1656,540),(1644,650)],24,112,[(.45,10)],0),([(1376,462),(1284,502),(1220,574),(1176,668)],26,108,[(.40,12),(.64,8)],-10)]
COL=['pelvis','spine_01','spine_02','spine_03','neck_01','Head']
_sx=PI([-140,-60,20,112,226,344,440,520,600,670],[44,50,14,2,44,8,22,48,18,0])
def cx(y):y=np.asarray(y,float);return np.stack([_sx(np.clip(y,-140,670)),y,34+16*np.cos(y/75.)],-1)
def held(B):
    """wings stay joined: near the spine they ride the spine, only the far ends follow the arms and legs"""
    a_,b_=near(COL,4),near(B,3.)
    def W(X,J):y=np.interp(X[:,1],np.linspace(-.2,2.4,60),[M(cx(z)[None])[0,0]*1. for z in np.interp(np.linspace(-.2,2.4,60),*YM)]);g=np.clip((np.abs(X[:,0]-y)-.12)/.42,0,1)[:,None]*.62;return a_(X,J)*(1-g)+b_(X,J)*g
    return W
RAD=lambda y:np.interp(y,[-120,-40,70,190,330,450,560,660],[120,175,205,190,125,130,205,270])
def bones_for(y,s):
    if y<150:return ['spine_03','clavicle'+sd(s),'upperarm'+sd(s),'neck_01'] if y>-20 else ['Head','neck_01','clavicle'+sd(s),'upperarm'+sd(s)]
    if y<300:return ['spine_01','spine_02','lowerarm'+sd(s),'pelvis']
    return ['pelvis','thigh'+sd(s),'calf'+sd(s)]
def build(job):
    c=job!='play';n=lambda a,b:a if c else b;lo=(12,5) if c else (7,4);rg=np.random.default_rng(12);o=[]
    # one dark twisting spine, thick enough that nothing shows through
    ax=[cx(y) for y in np.linspace(-118,650,15)];o+=lobed(ax,[40,66,74,74,70,62,66,68,60,52,54,62,72,84,96],[20,40,52,58,56,50,52,56,50,44,44,50,60,72,84],COL,5,2.3,.24,n(3200,1100),seed=301,tone=PT(-.22,-.45),nl=330,na=140,scale=.75)
    o+=bundle([cx(y) for y in(-90,20,130,250,370,480,620)],[58,80,74,76,60,62,98],np.array([9,14,13,14,11,12,14])/.7,n(4,2),3.4,COL,302,lo=(20,5) if c else (12,4),tone=.42,H=[5,7,7,7,6,6,7])
    # great sweeping blades, traced off Vig's drawing, then turned round the column so he has every side
    def turn_(p,d,mir=1):q=np.asarray(p,float).copy();q[...,0]*=mir;x,z=q[...,0].copy(),q[...,2]-34;a_=np.radians(d);q[...,0]=x*np.cos(a_)+z*np.sin(a_);q[...,2]=34-x*np.sin(a_)+z*np.cos(a_);return q
    CUT={0:.60,2:.62,3:.92,4:.50,5:.56,6:.62,7:.66,8:.80,9:.85};BIG=(0,2,3,4,5,6,7,8,9,10,11);sets=[(0,1.,BIG,.12)]+([(180,1.,(0,2,3,5,7,8,9),-.16),(92,.80,(2,5,7,8),-.08),(-92,.80,(3,6,7,9),-.08)] if c else [(180,1.,(2,3,5,7,8,9),-.16),(92,.8,(5,8),-.08),(-92,.8,(7,9),-.08)])
    for deg,sc,idx,tn in sets:
        for k in idx:
            px,w,fl,ey,zz=SW[k];p=np.array(px,float)-[1405,156];jt=1 if deg==0 else rg.uniform(.92,1.08);p[:,0]*=sc*jt;p=rs_path(np.c_[p,0*p[:,0]],41)[:int(40*CUT.get(k,1.))+1];p=rs_path(p,9)[:,:2];t=np.linspace(0,1,9);z=zz-20-14*np.sin(np.pi*t)+44*t**2;P=turn_(np.c_[p[:,0],p[:,1]+(0 if deg==0 else rg.uniform(-24,24)),z],deg);P[:,1]=np.minimum(P[:,1],652);fr_=nz(turn_(np.array([[0,0,33.]]),deg)[0]-[0,0,34]);P=P+(cx(P[0,1])+fr_*24-P[0])[None]*np.array([1,.55,.22,.06,0,0,0,0,0])[:,None]
            if abs(deg)==92 and P[-1,2]<34:continue
            fr=turn_(np.array([[0,0,33.]]),deg)[0]-[0,0,34];y=P[4,1];side=1 if P[6,0]>0 else -1;B=held(bones_for(y,side));tg=nz(np.gradient(P,axis=0));ov=nz((P[-1]-cx(P[-1,1]))*np.array([1,0,1.]));ground=k in(10,11,8,9);q=np.linspace(0,1,9)[:,None]
            cr=nz(np.cross(tg,fr[None]*[1,0,1.]));cr*=np.sign((cr*(np.array([0,1.,0])-ov*.7)).sum(1,keepdims=True));D=(np.array([0,1.,0])*(.80-.30*q)+ov*(.25+.95*q**1.2)+tg*.15) if not ground else tg*.62+ov*(.30+.30*q)+cr*.30+np.array([0,1.,0])*(.40-.22*q);face=np.array([fr[0],-.28,fr[2]]);LL=fl*np.interp(np.linspace(0,1,6),[0,.25,.55,.8,1],[.45,1.05,1.70,2.05,2.15])
            if ground:LL=np.minimum(LL,1.25*np.maximum(656-np.interp(np.linspace(0,1,6),t,P[:,1]),14)/np.maximum(np.interp(np.linspace(0,1,6),t,nz(D)[:,1]),.12))
            ey=[((.56,.84)[j_],e2[1]) for j_,e2 in enumerate(ey[:2])] if k not in(8,9,10,11) else ey;e_=[(a_,b_*PT(1.,1.35)*(1.15 if j else 1.25)*(-1 if j==(k%2) or PLAY else 1)) for j,(a_,b_) in enumerate(ey)][:2 if c else 1];o+=wing(P,D[[0,2,4,6,8]],LL,n(10,9) if fl>75 else n(8,6),B,face,310+k+int(deg),tone=tn+PT(.12,.42 if deg==0 else .10)+.05*rg.uniform(-1,1),close=c,W0=w*.40,eyes=e_ if deg==0 or c else (),bow=.11,cut_=.46,rows=((1.3,.27),(1.,.54),(1.,1.)),swirl=1.55 if not ground else .7,toward=tuple(np.array([0,.55,0])-ov) if not ground else tuple(np.array([0,-1.,0])+ov*.3))
    # crest: long wings thrown up over the top, curling back down
    for sg,z0,sd,L_ in((-1,30,601,1.),(1,48,602,.85)):
        o+=wing([cx(-70)+[0,0,z0-20],cx(-70)+[sg*34,-74,z0],cx(-70)+[sg*104,-112,z0+6],cx(-70)+[sg*176,-92,z0+4],cx(-70)+[sg*214,-34,z0-4]],[(sg*.15,1,.05),(sg*.35,.95,0),(sg*.75,.7,0),(sg*1.,.45,0),(sg*.75,1,0)],[70*L_,120*L_,150*L_,140*L_,95*L_],n(9,7),COL,(0,-.35,-1),sd,close=c,W0=9.,tone=PT(.10,.25),bow=.11,cut_=.46,rows=((1.3,.27),(1.,.54),(1.,1.)),swirl=1.7,toward=(-sg,.5,0),eyes=((.45,11),(.72,9)) if c else ())
    # two great mouths and two great eyes, tipped up to face whoever is looking down at him; Vig's smaller ones only up close
    Q=(0,.74,-.67)
    def put(kind,p,n,a,b,roll,sd,**k):
        root=cx(p[1]+30)+[0,0,-6];w_=rigid(cx(p[1]+20),COL,4);return mount(root,p,n,Q if n[1]<-.45 else (0,1,0),a,b,w_,c,sd,PT(-.05,-.20))+(jaws(p,n,Q if n[1]<-.45 else (0,1,0),a,b,w_,c,sd,roll,**k) if kind=='m' else geye(p,n,Q if n[1]<-.45 else (0,1,0),a,b,w_,c,(.05,.08),sd,roll))
    o+=put('m',(52,-64,-62),(.12,-.66,-.74),78,50,-10,501)+put('e',(-78,4,-98),(-.28,-.62,-.74),52,35,10,502)+put('m',(-16,190,-124),(-.12,-.48,-.87),58,35,16,503,up=(.5,.95,.5,.6,.55,.98,.5),lo=(.45,.8,.5,.75,.45))+put('e',(66,312,-104),(.30,-.50,-.82),38,25,-20,504)
    if c:
        o+=put('m',(46,452,-90),(.2,-.2,-1),44,27,64,505,up=(.5,.9,.55,.9,.5),lo=(.45,.75,.45),tongue=False)+put('m',(0,90,130),(-.1,-.1,1),56,32,14,506)+put('e',(10,250,122),(0,-.1,1),34,22,-10,507)
        for i,(x,y,z,a,s_) in enumerate(((58,96,-96,15,-.3),(-52,250,-80,14,.3),(34,560,-92,17,.2))):o+=eye((x,y,z),(x*.008,-.15,-1),(1,s_,0),a,a*.62,near(COL,4),420+i)
    for i,(y,R2,nn_,a0,a1) in enumerate(((-60,92,(.3,.4,-1),-120,60),(-20,140,(-.3,.2,-1),40,210),(90,120,(.2,-.5,-1),-60,130),(210,150,(-.2,.5,-1),-160,20),(400,110,(.4,.5,-1),0,190),(560,160,(-.1,.9,-1),-100,90))):o+=[] if not c and i in(0,1,2,5) else arc(cx(y),R2,nn_,a0,a1,near(['spine_02','spine_03','spine_01'] if y<300 else ['pelvis'],3),1.6,(0,-1,.2),c)
    return o
YM=(np.array([M(np.array([[0,z,0.]]))[0,1] for z in np.linspace(900,-160,60)]),np.linspace(900,-160,60))
if __name__=='__main__':
    job=sys.argv[1]
    if job=='count':
        for q in('close','play'):
            A=build(q);d={}
            for e in A:d[e['k']]=d.get(e['k'],0)+(len(e['lo'][1]) if e['lo'] is not None else e['n'])
            print(q,sum(d.values()),d)
    elif job=='play':bake('break_play',build('play'),1024)
    else:bake('break',build('close'),4096 if len(sys.argv)>2 else 2048,None,2,2048)
